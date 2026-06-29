include { FASTQ_QC_CLASSIFY }       from '../../modules/helpers/fastq_qc_classify'
include { FASTQ_TO_BAM }            from '../../modules/helpers/fastq_to_bam'
include { CRAM_TO_BAM }             from '../../modules/helpers/cram_to_bam'
include { BAM_TO_FASTQ }            from '../../modules/helpers/bam_to_fastq'
include { BAM_TO_FASTQ as MT_BAM_TO_FASTQ } from '../../modules/helpers/bam_to_fastq'
include { BAM_QC }                  from '../../modules/helpers/bam_qc'
include { EXTRACT_MTDNA_FROM_BAM }  from '../../modules/helpers/extract_mtdna_from_bam'
include { ENSURE_BAM_INDEX }        from '../../modules/helpers/ensure_bam_index'

/*
 * Convert Nextflow parameters to real booleans.
 *
 * This is needed because command-line values such as:
 *   --run_mitosalt false
 *
 * may be interpreted as the string "false". In Groovy, a non-empty string
 * is truthy, so `if (params.run_mitosalt)` may incorrectly behave as true.
 */
def asBool(value) {
    if (value == null) {
        return false
    }

    if (value instanceof Boolean) {
        return value
    }

    return ['true', '1', 'yes', 'y'].contains(
        value.toString().trim().toLowerCase()
    )
}

workflow PREPARE_CANONICAL_INPUTS {

    take:
    reads_input_ch
    bam_input_ch
    cram_input_ch
    fastq_qc_script
    bam_qc_script

    main:

    def run_mitoanalyzer = asBool(params.run_mitoanalyzer)
    def run_mitohpc = asBool(params.run_mitohpc)
    def run_mitopore = asBool(params.run_mitopore)
    def run_mitosalt = asBool(params.run_mitosalt)
    def run_mity = asBool(params.run_mity)
    def run_mtdna_server_2 = asBool(params.run_mtdna_server_2)

    def auto_fastq_qc = asBool(params.auto_fastq_qc)
    def auto_bam_qc = asBool(params.auto_bam_qc)
    
    def mitopore_input_policy = (params.mitopore_input_policy ?: 'assay_aware').toString()

    def mitopore_extract_assays_param = params.mitopore_extract_assays ?: ['wgs']

    def mitopore_extract_assays = mitopore_extract_assays_param instanceof List
        ? mitopore_extract_assays_param.collect { it.toString().toLowerCase() }
        : mitopore_extract_assays_param.toString().split(',').collect { it.trim().toLowerCase() }
    /*
    This subworkflow converts raw input channels into canonical representations.

    Raw input channels:
        reads_input_ch:
            tuple(meta, reads)

        bam_input_ch:
            tuple(meta, bam, bai)

        cram_input_ch:
            tuple(meta, cram, crai)

    Canonical output channels:
        reads:
            FASTQ input after optional FASTQ QC/classification.

        fastq_all:
            All FASTQ representations needed by FASTQ-based tools.

        bam_all:
            All BAM representations needed by BAM-based tools.

        mt_bam:
            Mitochondrial-only BAM extracted from canonical BAM.

        mt_fastq:
            FASTQ generated from mt_bam when required by MitoPore.

        bam_with_mt_bam:
            Joined whole-BAM + MT-BAM tuples required by mitoanalyzer.
    */

    def reads_ch = reads_input_ch

    /*
    Optional FASTQ classification.

    Only samples with assay_type == 'unknown' are classified. Samples with a
    declared assay_type in the samplesheet are kept unchanged.
    */
    if (auto_fastq_qc) {
        def reads_known_assay_ch = reads_ch.filter { meta, reads ->
            meta.assay_type != 'unknown'
        }

        def reads_unknown_assay_ch = reads_ch.filter { meta, reads ->
            meta.assay_type == 'unknown'
        }

        def fastq_qc_results = FASTQ_QC_CLASSIFY(
            reads_unknown_assay_ch,
            fastq_qc_script
        )

        def reads_classified_ch = fastq_qc_results.reads.map { meta_json, reads ->
            def meta = new groovy.json.JsonSlurper().parse(meta_json.toFile()) as Map
            tuple(meta, reads)
        }

        reads_ch = reads_known_assay_ch.mix(reads_classified_ch)
    }

    /*
    Decide which intermediate representations are needed.

    This is intentionally centralized here. Downstream tool subworkflows should
    not recreate FASTQ/BAM/MT-BAM conversion decisions.
    */
    def mitopore_legacy_raw_fastq =
        run_mitopore && mitopore_input_policy in ['raw_fastq', 'all_fastq']

    def mitopore_legacy_mt_bam =
        run_mitopore && mitopore_input_policy == 'mtdna'

    def mitopore_assay_aware =
        run_mitopore && mitopore_input_policy == 'assay_aware'

    def need_fastq =
        mitopore_legacy_raw_fastq || mitopore_assay_aware || run_mitosalt

    def need_bam =
        run_mitoanalyzer ||
        run_mitohpc ||
        run_mity ||
        run_mtdna_server_2 ||
        mitopore_legacy_mt_bam ||
        mitopore_assay_aware

    /*
    In assay-aware MitoPore mode, MT-BAM is enabled globally because the workflow
    cannot cheaply know at this point whether WGS samples are present. This can
    create extra intermediates, but keeps routing deterministic.
    */
    def need_mt_bam =
        run_mitoanalyzer || mitopore_legacy_mt_bam || mitopore_assay_aware

    /*
    CRAM must become BAM before it can be used directly or converted to FASTQ.
    */
    def need_any_bam = need_bam || need_fastq || need_mt_bam

    /*
    * Input BAM index handling.
    *
    * raw.bam has shape:
    *     tuple(meta, bam, bai_candidate)
    *
    * bai_candidate is a string:
    *     - user-provided BAI path, or
    *     - conventional <bam>.bai path.
    *
    * If the candidate exists, reuse it.
    * If it does not exist and BAM-based processing is needed, generate a new BAI.
    */
    def need_indexed_input_bam = need_bam || need_mt_bam

    def bam_with_existing_index_ch = need_indexed_input_bam
        ? bam_input_ch
            .filter { meta, bam, bai_candidate ->
                bai_candidate && file(bai_candidate).exists()
            }
            .map { meta, bam, bai_candidate ->
                tuple(meta, bam, file(bai_candidate, checkIfExists: true))
            }
        : channel.empty()

    def bam_without_index_ch = need_indexed_input_bam
        ? bam_input_ch
            .filter { meta, bam, bai_candidate ->
                !bai_candidate || !file(bai_candidate).exists()
            }
            .map { meta, bam, bai_candidate ->
                tuple(meta, bam)
            }
        : channel.empty()

    def ensured_bam_out = ENSURE_BAM_INDEX(bam_without_index_ch)
    def bam_input_indexed_ch = need_indexed_input_bam
        ? bam_with_existing_index_ch.mix(ensured_bam_out.bam)
        : channel.empty()
        

    def reads_for_bam_ch

    if (run_mitopore && mitopore_input_policy == 'assay_aware'
        && !run_mitoanalyzer
        && !run_mitohpc
        && !run_mity
        && !run_mtdna_server_2) {

        /*
        * If only MitoPore assay-aware is enabled:
        *   - WGS FASTQ must be mapped to BAM and MT-extracted.
        *   - mt_enriched/mt_only FASTQ is used directly and should not be mapped.
        */
        reads_for_bam_ch = reads_ch.filter { meta, reads ->
            meta.assay_type in mitopore_extract_assays
        }

    } else {
        /*
        * General case:
        * BAM-based tools require BAM representation for all FASTQ inputs.
        */
        reads_for_bam_ch = (need_bam || need_mt_bam)
            ? reads_ch
            : channel.empty()
    }

    /*
    CRAM -> BAM whenever BAM is needed directly or as an intermediate for FASTQ.
    */
    def cram_for_bam_ch = need_any_bam
        ? cram_input_ch
        : channel.empty()

    /*
    * BAM -> FASTQ does not require BAI.
    * Therefore raw BAM inputs are passed as tuple(meta, bam), without forcing index creation.
    */
    def bam_input_for_fastq_ch = need_fastq
        ? bam_input_ch.map { meta, bam, bai_candidate -> tuple(meta,bam)}
        : channel.empty()

    /*
    Convert FASTQ and CRAM into BAM when required.
    */
    def fastq_to_bam_out = FASTQ_TO_BAM(reads_for_bam_ch)
    def fastq_to_bam_ch = fastq_to_bam_out.bam

    def cram_to_bam_out = CRAM_TO_BAM(cram_for_bam_ch)
    def cram_to_bam_ch = cram_to_bam_out.bam

    /*
    Build raw canonical BAM channel before optional BAM QC.

    Contains:
        - original BAM inputs;
        - FASTQ converted to BAM;
        - CRAM converted to BAM.
    */
    def bam_all_raw_ch = (need_bam || need_mt_bam)
        ? bam_input_indexed_ch
            .mix(fastq_to_bam_ch)
            .mix(cram_to_bam_ch)
        : channel.empty()

    /*
    Optional BAM QC.

    When enabled, BAM_QC emits metadata JSON. This JSON is parsed back into a
    Nextflow meta map so downstream routing can use fields such as:
        assay_type, has_mt, has_autosomes, mt_reads, mt_fraction.
    */
    def bam_all_ch
    def bam_qc_ch

    if (auto_bam_qc) {
        def bam_qc_results = BAM_QC(
            bam_all_raw_ch,
            bam_qc_script
        )

        bam_all_ch = bam_qc_results.bam.map { old_meta, meta_json, bam, bai ->
            def qc_meta_raw = new groovy.json.JsonSlurper().parse(meta_json.toFile()) as Map

            /*
            * Use LinkedHashMap to avoid Groovy/Nextflow issues with JsonSlurper LazyMap.
            * Preserve original metadata from the samplesheet and overlay QC-derived fields.
            */
            def meta = new LinkedHashMap(old_meta)
            meta.putAll(qc_meta_raw)

            /*
            * Make sure sample identifier is always present.
            * bam_qc.py may use 'sample' instead of 'id'.
            */
            meta['id'] = (
                qc_meta_raw['id'] ?:
                qc_meta_raw['sample'] ?:
                old_meta['id'] ?:
                old_meta['sample']
            ).toString()

            /*
            * Use QC-final assay type for downstream routing, but keep declared values
            * available if bam_qc.py emits them.
            */
            meta['assay_type'] = (
                qc_meta_raw['final_assay_type'] ?:
                qc_meta_raw['assay_type'] ?:
                old_meta['assay_type'] ?:
                'unknown'
            ).toString()

            tuple(meta, bam, bai)
        }

        bam_qc_ch = bam_qc_results.qc
    } else {
        bam_all_ch = bam_all_raw_ch
        bam_qc_ch = channel.empty()
    }

    /*
    BAM/CRAM -> FASTQ path.

    Do not include FASTQ_TO_BAM output here. Otherwise original FASTQ would be
    converted FASTQ -> BAM -> FASTQ unnecessarily.
    */
    def cram_bam_for_fastq_ch = cram_to_bam_ch.map { meta, bam, bai ->
        tuple(meta, bam)
    }

    def bam_for_fastq_ch = need_fastq
        ? bam_input_for_fastq_ch.mix(cram_bam_for_fastq_ch)
        : channel.empty()

    def bam_to_fastq_out = BAM_TO_FASTQ(bam_for_fastq_ch)
    def bam_to_fastq_ch = bam_to_fastq_out.reads

    /*
    Final FASTQ channel for FASTQ-based tools.

    Contains original FASTQ plus FASTQ recovered from BAM/CRAM inputs.
    */
    def fastq_all_ch = need_fastq
        ? reads_ch.mix(bam_to_fastq_ch)
        : channel.empty()


    /*
    Build MT-BAM input channel.

    MT-BAM is required for:
    - mitoAnalyzer;
    - MitoPore mtdna mode;
    - MitoPore assay_aware mode, but only for WGS-like samples.
    */
    def mt_bam_input_ch

    if (run_mitoanalyzer) {
        /*
        * mitoAnalyzer requires whole BAM + MT BAM.
        * Therefore all canonical BAMs must go through MT extraction.
        */
        mt_bam_input_ch = bam_all_ch

    } else if (run_mitopore && mitopore_input_policy == 'mtdna') {
        /*
        * Explicit MitoPore mtdna mode extracts MT reads for all BAM-capable samples.
        */
        mt_bam_input_ch = bam_all_ch

    } else if (run_mitopore && mitopore_input_policy == 'assay_aware') {
        /*
        * Assay-aware MitoPore:
        *   wgs -> extract MT reads
        *   mt_enriched/mt_only -> use original FASTQ directly
        */
        mt_bam_input_ch = bam_all_ch.filter { meta, bam, bai ->
            meta.assay_type in mitopore_extract_assays
        }

    } else {
        mt_bam_input_ch = channel.empty()
    }

    /*
    Extract mitochondrial BAM when required.
    */
    def mt_bam_out = EXTRACT_MTDNA_FROM_BAM(mt_bam_input_ch)
    def mt_bam_ch = mt_bam_out.bam

    /*
    MT-BAM -> FASTQ for MitoPore modes that expect mitochondrial-only FASTQ.
    */
    def mitopore_needs_mt_fastq =
        run_mitopore &&
        mitopore_input_policy in ['mtdna', 'assay_aware']

    def mt_bam_for_fastq_ch = mt_bam_ch.map { meta, mt_bam, mt_bai ->
        tuple(meta, mt_bam)
    }

    def mt_bam_fastq_ch = MT_BAM_TO_FASTQ(
        mitopore_needs_mt_fastq ? mt_bam_for_fastq_ch : channel.empty()
    ).reads

    /*
    Join whole BAM with MT-BAM for mitoAnalyzer.

    The join key is meta.id. The final output removes the technical join key and
    restores the expected tuple:
        tuple(meta, bam, bai, mt_bam, mt_bai)
    */
    def bam_with_mt_bam_ch = run_mitoanalyzer
        ? bam_all_ch
            .map { meta, bam, bai -> tuple(meta.id, meta, bam, bai) }
            .join(
                mt_bam_ch.map { meta, mt_bam, mt_bai ->
                    tuple(meta.id, mt_bam, mt_bai)
                }
            )
            .map { sample_id, meta, bam, bai, mt_bam, mt_bai ->
                tuple(meta, bam, bai, mt_bam, mt_bai)
            }
        : channel.empty()

    emit:
    reads           = reads_ch
    fastq_all       = fastq_all_ch
    bam_all         = bam_all_ch
    mt_bam          = mt_bam_ch
    mt_fastq        = mt_bam_fastq_ch
    bam_with_mt_bam = bam_with_mt_bam_ch

    fastq_to_bam    = fastq_to_bam_ch
    cram_to_bam     = cram_to_bam_ch
    bam_to_fastq    = bam_to_fastq_ch
    bam_qc          = bam_qc_ch
}
