include { RUN_MITOANALYZER }   from '../tools/run_mitoanalyzer'
include { RUN_MITOHPC }        from '../tools/run_mitohpc'
include { RUN_MITOPORE }       from '../tools/run_mitopore'
include { RUN_MITY }           from '../tools/run_mity'
include { RUN_MITOSALT }       from '../tools/run_mitosalt'
include { RUN_MTDNA_SERVER_2 } from '../tools/run_mtdna_server_2'

include { REPORT_TOOL_SKIPS }  from '../../modules/helpers/report_tool_skips'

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

workflow RUN_MTDNA_TOOLS {

    take:
    bam_all_ch
    fastq_all_ch
    mt_fastq_ch
    bam_with_mt_bam_ch
    reads_ch

    main:

    def run_mitoanalyzer = asBool(params.run_mitoanalyzer)
    def run_mitohpc = asBool(params.run_mitohpc)
    def run_mitopore = asBool(params.run_mitopore)
    def run_mitosalt = asBool(params.run_mitosalt)
    def run_mity = asBool(params.run_mity)
    def run_mtdna_server_2 = asBool(params.run_mtdna_server_2)

    def auto_bam_qc = asBool(params.auto_bam_qc)
    def auto_fastq_qc = asBool(params.auto_fastq_qc)

    /*
    This subworkflow dispatches canonical channels to selected tools.

    It should not perform FASTQ/BAM/CRAM conversion. All such conversions belong
    to PREPARE_CANONICAL_INPUTS.

    skip_report_ch collects tuples:
        tuple(sample_id, tool_name, reason)

    These tuples are produced only by routing rules, not by failed processes.
    */
    def skip_report_ch = channel.empty()

    if (run_mitoanalyzer) {
        def mitoAnalyzer_out = RUN_MITOANALYZER(bam_with_mt_bam_ch)
        skip_report_ch = skip_report_ch.mix(mitoAnalyzer_out.skips)
    }

    if (run_mitohpc) {
        def mitohpc_out = RUN_MITOHPC(bam_all_ch)
        skip_report_ch = skip_report_ch.mix(mitohpc_out.skips)
    }

    if (run_mitopore) {
        def mitopore_out = RUN_MITOPORE(
            reads_ch,
            fastq_all_ch,
            mt_fastq_ch
        )
        skip_report_ch = skip_report_ch.mix(mitopore_out.skips)
    }

    if (run_mity) {
        def mity_out = RUN_MITY(bam_all_ch)
        skip_report_ch = skip_report_ch.mix(mity_out.skips)
    }

    if (run_mitosalt) {
        RUN_MITOSALT(fastq_all_ch)
    }

    if (run_mtdna_server_2) {
        def mtdna_server_out = RUN_MTDNA_SERVER_2(bam_all_ch)
        skip_report_ch = skip_report_ch.mix(mtdna_server_out.skips)
    }

    /*
    Write a single skip report when any automatic routing feature may have
    produced skip rows. The process also handles an empty list cleanly.
    */
    if (auto_bam_qc || auto_fastq_qc || run_mitopore) {
        REPORT_TOOL_SKIPS(skip_report_ch.collect())
    }

    emit:
    skips = skip_report_ch
}
