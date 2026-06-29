include { VALIDATE_SAMPLESHEET } from '../../modules/helpers/validate_samplesheet'

/*
requireFile(path, sample, label) -> Path
---------------------------------------
Small local helper used only while parsing the samplesheet.

Arguments:
    path:
        File path from the samplesheet.
    sample:
        Sample ID used only for readable error messages.
    label:
        Human-readable file type, e.g. FASTQ R1, BAM, BAI, CRAM, CRAI.

Returns:
    A Nextflow Path object checked for existence.
*/
def requireFile(path, sample, label) {
    if (!path) {
        error "Missing ${label} path for sample ${sample}"
    }

    return file(path, checkIfExists: true)
}

/*
makeMeta(row) -> Map
--------------------
Creates the standard metadata map used by all sample-level channels.
*/
def makeMeta(row) {
    def assay = row.assay_type ? row.assay_type.toLowerCase() : 'unknown'

    return [
        id                 : row.sample,
        input_type         : row.input_type,
        assay_type         : assay,
        declared_assay_type: assay,
        detected_assay_type: 'not_checked'
    ]
}

workflow PREPARE_RAW_INPUTS {

    take:
    samplesheet
    validator_script

    main:

    /*
    1. Validate the samplesheet before parsing.

    VALIDATE_SAMPLESHEET emits a normalized validated CSV. All downstream parsing
    uses this validated copy instead of reading params.input directly.
    */
    def validated_samplesheet_ch = VALIDATE_SAMPLESHEET(
        samplesheet,
        validator_script
    ).samplesheet

    /*
    2. Parse rows and normalize simple textual fields.

    Required columns:
        sample
        input_type

    input_type is converted to lowercase so the workflow accepts FASTQ/fastq,
    BAM/bam, CRAM/cram consistently after validation.
    */
    def required_cols = ['sample', 'input_type']

    def rows_ch = validated_samplesheet_ch
        .splitCsv(header: true)
        .map { row ->
            row.collectEntries { key, value ->
                def cleaned = value instanceof String ? value.trim() : value

                if (key == 'input_type' && cleaned) {
                    cleaned = cleaned.toLowerCase()
                }

                [(key): cleaned]
            }
        }
        .map { row ->
            required_cols.each { col ->
                if (!row.containsKey(col) || !row[col]) {
                    error "Missing required column/value '${col}' in samplesheet row: ${row}"
                }
            }
            row
        }

    /*
    3. FASTQ rows.

    Input row:
        sample,input_type,fastq_1,fastq_2[,assay_type]

    Output channel:
        tuple(meta, reads)

    reads is a two-element list [R1, R2]. The explicit R1 != R2 check catches a
    common samplesheet mistake early.
    */
    def reads_ch = rows_ch
        .filter { row -> row.input_type in ['fastq', 'fq'] }
        .map { row ->
            if (!row.fastq_1 || !row.fastq_2) {
                error "FASTQ input requires fastq_1 and fastq_2 for sample ${row.sample}"
            }

            if (row.fastq_1 == row.fastq_2) {
                error "FASTQ R1 and R2 are identical for sample ${row.sample}: ${row.fastq_1}"
            }

            tuple(
                makeMeta(row),
                [
                    requireFile(row.fastq_1, row.sample, 'FASTQ R1'),
                    requireFile(row.fastq_2, row.sample, 'FASTQ R2')
                ]
            )
        }

    /*
    4. BAM rows.

    Input row:
        sample,input_type,bam[,bai][,assay_type]

    If bai is empty, the workflow expects the common default index path:
        <bam>.bai

    Output channel:
        tuple(meta, bam, bai)
    */
    def bam_ch = rows_ch
        .filter { row -> row.input_type == 'bam' }
        .map { row ->
            if (!row.bam) {
                error "BAM input requires bam path for sample ${row.sample}"
            }

            /*
            * BAI candidate is stored as a string, not as a checked path.
            *
            * Logic:
            *   - if user provided bai, use that candidate;
            *   - otherwise try the conventional <bam>.bai path;
            *   - if the candidate exists, PREPARE_CANONICAL_INPUTS will use it;
            *   - if it does not exist, ENSURE_BAM_INDEX will generate a new index.
            */
            def bai_candidate = row.bai ? row.bai : "${row.bam}.bai"

            tuple(
                makeMeta(row),
                requireFile(row.bam, row.sample, 'BAM'),
                bai_candidate
            )
        }

    /*
    5. CRAM rows.

    Input row:
        sample,input_type,cram[,crai][,assay_type]

    If crai is empty, the workflow expects:
        <cram>.crai

    Output channel:
        tuple(meta, cram, crai)
    */
    def cram_ch = rows_ch
        .filter { row -> row.input_type == 'cram' }
        .map { row ->
            if (!row.cram) {
                error "CRAM input requires cram path for sample ${row.sample}"
            }

            /*
            * CRAI is kept only as metadata/candidate.
            * Full CRAM -> BAM conversion does not need random access.
            */
            def crai_candidate = row.crai ? row.crai : "${row.cram}.crai"

            tuple(
                makeMeta(row),
                requireFile(row.cram, row.sample, 'CRAM'),
                crai_candidate
            )
        }

    emit:
    rows  = rows_ch
    reads = reads_ch
    bam   = bam_ch
    cram  = cram_ch
}
