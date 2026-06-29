include { MITOHPC_SINGLE } from '../../modules/mt/mitohpc_single'
include { MITOHPC_ALL }    from '../../modules/mt/mitohpc_all'

def asBool(value, defaultValue = false) {
    if (value == null) {
        return defaultValue
    }
    if (value instanceof Boolean) {
        return value
    }
    return ['true', '1', 'yes', 'y'].contains(value.toString().trim().toLowerCase())
}

workflow RUN_MITOHPC {

    take:
    bam_all_ch

    main:

    /*
    MitoHPC expects WGS-like BAM input because copy-number related calculations
    depend on nuclear/autosomal coverage.

    Supported modes:
        single:
            Run MitoHPC independently per sample.

        batch:
            Collect all accepted BAMs and run the native multi-sample mode.
    */
    def auto_bam_qc = asBool(params.auto_bam_qc)
    def mitohpc_mode = (params.mitohpc_mode ?: 'single').toString().toLowerCase()
    
    def skip_ch = channel.empty()

    if (params.mitohpc_mode == 'single') {
        def mitohpc_run_ch = auto_bam_qc
            ? bam_all_ch.filter { meta, bam, bai -> meta.assay_type == 'wgs' }
            : bam_all_ch

        def mitohpc_skip_ch = auto_bam_qc
            ? bam_all_ch
                .filter { meta, bam, bai -> meta.assay_type != 'wgs' }
                .map { meta, bam, bai ->
                    tuple(meta.id, 'MitoHPC', "requires WGS/autosomal coverage; detected assay_type=${meta.assay_type}")
                }
            : channel.empty()

        mitohpc_skip_ch.view { sample, tool, reason ->
            "SKIPPED ${tool}: ${sample} - ${reason}"
        }

        skip_ch = skip_ch.mix(mitohpc_skip_ch)

        MITOHPC_SINGLE(mitohpc_run_ch)

    } else if (params.mitohpc_mode == 'batch') {
        def mitohpc_batch_ch = params.auto_bam_qc
            ? bam_all_ch.filter { meta, bam, bai -> meta.assay_type == 'wgs' }
            : bam_all_ch

        def mitohpc_batch_skip_ch = params.auto_bam_qc
            ? bam_all_ch
                .filter { meta, bam, bai -> meta.assay_type != 'wgs' }
                .map { meta, bam, bai ->
                    tuple(meta.id, 'MitoHPC_batch', "requires WGS/autosomal coverage; detected assay_type=${meta.assay_type}")
                }
            : channel.empty()

        mitohpc_batch_skip_ch.view { sample, tool, reason ->
            "SKIPPED ${tool}: ${sample} - ${reason}"
        }

        skip_ch = skip_ch.mix(mitohpc_batch_skip_ch)

        def mitohpc_batch_bams_ch = mitohpc_batch_ch
            .map { meta, bam, bai -> bam }
            .collect()

        MITOHPC_ALL(mitohpc_batch_bams_ch)

    } else {
        error "Unsupported params.mitohpc_mode='${params.mitohpc_mode}'. Allowed values: single, batch"
    }

    emit:
    skips = skip_ch
}
