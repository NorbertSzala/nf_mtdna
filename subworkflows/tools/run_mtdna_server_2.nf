include { PREPARE_MTDNASERVER_INPUT } from '../../modules/helpers/prepare_mtdnaserver_input'
include { MTDNA_SERVER_2 }            from '../../modules/external/mtdna-server-2/workflows/mtdna_server_2_embedded'

def asBool(value, defaultValue = false) {
    if (value == null) {
        return defaultValue
    }
    if (value instanceof Boolean) {
        return value
    }
    return ['true', '1', 'yes', 'y'].contains(value.toString().trim().toLowerCase())
}

workflow RUN_MTDNA_SERVER_2 {

    take:
    bam_all_ch

    main:

    /*
    mtDNA-server-2 requires BAM files with mitochondrial reads.

    PREPARE_MTDNASERVER_INPUT adapts nf_mtdna tuples:
        tuple(meta, bam, bai)

    into the simpler BAM-only channel expected by the embedded mtDNA-server-2
    workflow.
    */

    def auto_bam_qc = asBool(params.auto_bam_qc)

    def mtdna_server_run_ch = auto_bam_qc
        ? bam_all_ch.filter { meta, bam, bai -> meta.has_mt == true }
        : bam_all_ch

    def mtdna_server_skip_ch = auto_bam_qc
        ? bam_all_ch
            .filter { meta, bam, bai -> meta.has_mt != true }
            .map { meta, bam, bai ->
                tuple(meta.id, 'mtDNA-server-2', 'requires mitochondrial reads; no MT/chrM reads detected')
            }
        : channel.empty()

    mtdna_server_skip_ch.view { sample, tool, reason ->
        "SKIPPED ${tool}: ${sample} - ${reason}"
    }

    def mtdnaserver_input = PREPARE_MTDNASERVER_INPUT(mtdna_server_run_ch)
    MTDNA_SERVER_2(mtdnaserver_input.bam)

    emit:
    skips = mtdna_server_skip_ch
}
