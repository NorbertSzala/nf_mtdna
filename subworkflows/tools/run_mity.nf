include { MITY } from '../../modules/mt/mity'

def asBool(value, defaultValue = false) {
    if (value == null) {
        return defaultValue
    }
    if (value instanceof Boolean) {
        return value
    }
    return ['true', '1', 'yes', 'y'].contains(value.toString().trim().toLowerCase())
}

workflow RUN_MITY {

    take:
    bam_all_ch

    main:

    /*
    MITY calls mitochondrial SNV/INDEL variants from BAM input.

    With --auto_bam_qc true:
        keep only BAMs where BAM_QC detected mitochondrial reads.

    With --auto_bam_qc false:
        trust user input and run all received BAMs.
    */
    def auto_bam_qc = asBool(params.auto_bam_qc)

    def mity_run_ch = auto_bam_qc
        ? bam_all_ch.filter { meta, bam, bai -> meta.has_mt == true }
        : bam_all_ch

    def mity_skip_ch = auto_bam_qc
        ? bam_all_ch
            .filter { meta, bam, bai -> meta.has_mt != true }
            .map { meta, bam, bai ->
                tuple(meta.id, 'MITY', 'requires mitochondrial reads; no MT/chrM reads detected')
            }
        : channel.empty()

    mity_skip_ch.view { sample, tool, reason ->
        "SKIPPED ${tool}: ${sample} - ${reason}"
    }

    MITY(mity_run_ch)

    emit:
    skips = mity_skip_ch
}
