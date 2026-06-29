/*
Optional automatic BAM quality-control and input classification.

When params.auto_bam_qc is true:
    - BAM_QC runs `samtools quickcheck` and `samtools idxstats`;
    - per-sample TSV reports are written to qc/bam/;
    - BAM_QC emits metadata JSON for each BAM;
    - JSON metadata is converted back to a standard Nextflow meta Map;
    - downstream routing can use fields such as assay_type, has_mt,
        has_autosomes and detected_assay_type.

When params.auto_bam_qc is false:
    - BAM_QC is skipped;
    - original metadata from the samplesheet is preserved;
    - no automatic tool-level filtering is applied.

This process should be used only when params.auto_bam_qc = true.
*/
process BAM_QC {

    tag { meta.id }

    label 'process_low'

    publishDir "${params.out_dir}/qc/bam", mode: "copy", pattern: "*.bam_qc.tsv"
    publishDir "${params.out_dir}/qc/bam", mode: "copy", pattern: "*.versions.yml"

    input:
    tuple val(meta), path(bam), path(bai)
    path bam_qc_script

    output:
    tuple val(meta), path("${meta.id}.meta.json"), path(bam), path(bai), emit: bam
    tuple val(meta), path("${meta.id}.bam_qc.tsv"), emit: qc
    path "${meta.id}.versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    python3 ${bam_qc_script} \\
        --sample '${meta.id}' \\
        --bam '${bam}' \\
        --declared-assay-type '${meta.assay_type ?: "unknown"}'  \\
        --min-mt-reads ${params.min_mt_reads} \\
        --min-autosomal-reads-for-wgs ${params.min_autosomal_reads_for_wgs} \\
        --min-mt-fraction-for-mt-only ${params.min_mt_fraction_for_mt_only} \\
        --min-mt-fraction-for-mt-enriched ${params.min_mt_fraction_for_mt_enriched} \\
        --out-tsv '${meta.id}.bam_qc.tsv' \\
        --out-meta '${meta.id}.meta.json'

    cat <<-END_VERSIONS > ${meta.id}.versions.yml
    "${task.process}":
        python: "$(python3 --version 2>&1)"
        samtools: "$(samtools --version | head -n 1)"
    END_VERSIONS
    """
}