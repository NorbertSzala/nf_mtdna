include { MITOANALYZER } from '../../modules/mt/mitoanalyzer'

def asBool(value, defaultValue = false) {
    if (value == null) {
        return defaultValue
    }
    if (value instanceof Boolean) {
        return value
    }
    return ['true', '1', 'yes', 'y'].contains(value.toString().trim().toLowerCase())
}

workflow RUN_MITOANALYZER {

    take:
    bam_with_mt_bam_ch

    main:
    /*
    The current MitoAnalyzer wrapper requires both whole BAM and mtDNA-only
    BAM. Because fastMitoCalc estimates mtDNA copy number using autosomal
    coverage, automatic routing keeps only samples classified as WGS.

    With --auto_bam_qc true:
        keep only samples classified as assay_type == 'wgs'.

    With --auto_bam_qc false:
        trust user input and run all received samples.
    */

    def auto_bam_qc = asBool(params.auto_bam_qc)

    def mitoanalyzer_run_ch = auto_bam_qc
        ? bam_with_mt_bam_ch.filter { meta, bam, bai, mt_bam, mt_bai -> meta.assay_type == 'wgs' }
        : bam_with_mt_bam_ch

    def mitoanalyzer_skip_ch = auto_bam_qc
        ? bam_with_mt_bam_ch
            .filter { meta, bam, bai, mt_bam, mt_bai -> meta.assay_type != 'wgs' }
            .map { meta, bam, bai, mt_bam, mt_bai ->
                tuple(meta.id, 'MitoAnalyzer', "requires WGS/autosomal coverage; detected assay_type=${meta.assay_type}")
            }
        : channel.empty()

    mitoanalyzer_skip_ch.view { sample, tool, reason ->
        "SKIPPED ${tool}: ${sample} - ${reason}"
    }

    MITOANALYZER(
        mitoanalyzer_run_ch,
        file(params.giab38, checkIfExists: true)
    )

    emit:
    skips = mitoanalyzer_skip_ch
}
