include { PREPARE_MITOPORE_FASTQ } from '../../modules/helpers/prepare_mitopore_fastq'
include { MITOPORE }               from '../../modules/mt/mitopore'

def asBool(value, defaultValue = false) {
    if (value == null) {
        return defaultValue
    }
    if (value instanceof Boolean) {
        return value
    }
    return ['true', '1', 'yes', 'y'].contains(value.toString().trim().toLowerCase())
}


workflow RUN_MITOPORE {

    take:
    reads_ch
    fastq_all_ch
    mt_fastq_ch

    main:

    /*
    MitoPore always receives one FASTQ file per sample after
    PREPARE_MITOPORE_FASTQ.

    Source FASTQ selection depends on params.mitopore_input_policy:

        assay_aware:
            mt_enriched/mt_only samples use original FASTQ directly.
            wgs samples use MT-BAM -> FASTQ.
            unknown samples are skipped with a report row.

        mtdna:
            Always use MT-BAM -> FASTQ.

        raw_fastq:
            Use only original FASTQ samples from the samplesheet.

        all_fastq:
            Use original FASTQ plus FASTQ generated from BAM/CRAM.
    */
    def skip_ch = channel.empty()
    def mitopore_source_ch = channel.empty()
    debug = asBool(params.debug)

    if (params.mitopore_input_policy == 'assay_aware') {
        def mitopore_direct_fastq_ch = reads_ch
            .filter { meta, reads ->
                meta.assay_type in params.mitopore_direct_assays
            }

        def mitopore_wgs_fastq_to_mt_ch = mt_fastq_ch
            .filter { meta, reads ->
                meta.assay_type in params.mitopore_extract_assays
            }

        def mitopore_unknown_ch = reads_ch
            .filter { meta, reads ->
                meta.assay_type == 'unknown'
            }
            .map { meta, reads ->
                tuple(meta.id, 'MitoPore', 'assay_type is unknown; set assay_type or enable --auto_fastq_qc true')
            }

        mitopore_unknown_ch.view { sample, tool, reason ->
            "SKIPPED ${tool}: ${sample} - ${reason}"
        }

        skip_ch = skip_ch.mix(mitopore_unknown_ch)
        mitopore_source_ch = mitopore_direct_fastq_ch.mix(mitopore_wgs_fastq_to_mt_ch)

    } else if (params.mitopore_input_policy == 'mtdna') {
        mitopore_source_ch = mt_fastq_ch

    } else if (params.mitopore_input_policy == 'raw_fastq') {
        mitopore_source_ch = reads_ch

    } else if (params.mitopore_input_policy == 'all_fastq') {
        mitopore_source_ch = fastq_all_ch

    } else {
        error "Unsupported params.mitopore_input_policy='${params.mitopore_input_policy}'. Allowed values: assay_aware, mtdna, raw_fastq, all_fastq"
    }

    if (debug) {
        mitopore_source_ch.view { meta, reads ->
            "MITOPORE_SOURCE: sample=${meta.id}; assay_type=${meta.assay_type}; input_type=${meta.input_type}; reads=${reads}"
        }
    }

    def mitopore_fastq_ch = PREPARE_MITOPORE_FASTQ(mitopore_source_ch).fastq
    def mitopore_results_ch = MITOPORE(mitopore_fastq_ch).results

    emit:
    results = mitopore_results_ch
    skips   = skip_ch
}
