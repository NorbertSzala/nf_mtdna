#!/usr/bin/env nextflow

/*
FASTQ_QC_CLASSIFY(
    reads_ch: tuple(meta: Map, reads: List[Path]),
    classifier_script: Path
) -> {
    reads: tuple(meta_json: Path, reads: List[Path]),
    qc: tuple(meta: Map, qc_tsv: Path),
    versions: Path
}

This helper is used only for FASTQ samples with assay_type=unknown when
params.auto_fastq_qc = true.

It samples a fraction of FASTQ reads, maps them to a full human reference,
counts mitochondrial and autosomal reads, and updates the sample metadata with:

    detected_assay_type
    assay_type
    mt_reads
    autosomal_reads
    mt_percent_total
    mt_percent_auto_plus_mt

The updated metadata is returned as JSON and parsed back into a Nextflow meta Map in main.nf.
*/


process FASTQ_QC_CLASSIFY {

    tag { meta.id }

    label 'process_medium'

    publishDir "${params.out_dir}/qc/fastq", mode: 'copy', pattern: "*.fastq_qc.tsv"

    input:
    tuple val(meta), path(reads)
    path classifier_script

    output:
    tuple path("${meta.id}.meta.json"), path(reads), emit: reads
    tuple val(meta), path("${meta.id}.fastq_qc.tsv"), emit: qc
    path "versions.yml", emit: versions

    script:
    def read_files = reads instanceof List ? reads : [reads]
    def read_args = read_files
        .collect { fastq_file -> fastq_file.toString() }
        .join(' ')

    """
    set -euo pipefail

    cat > ${meta.id}.input_meta.json <<'EOF'
    ${groovy.json.JsonOutput.toJson(meta)}
    EOF

    python3 ${classifier_script} \\
        --meta-json ${meta.id}.input_meta.json \\
        --fastq ${read_args} \\
        --reference ${params.fastq_qc_reference} \\
        --fraction ${params.fastq_qc_fraction} \\
        --min-reads ${params.fastq_qc_min_reads} \\
        --mt-enriched-threshold ${params.fastq_qc_mt_enriched_threshold} \\
        --mt-only-threshold ${params.fastq_qc_mt_only_threshold} \\
        --wgs-threshold ${params.fastq_qc_wgs_threshold} \\
        --threads ${task.cpus} \\
        --out-prefix ${meta.id}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        bwa: "\$(bwa 2>&1 | head -n 1 || true)"
        samtools: "\$(samtools --version | head -n 1)"
        seqtk: "\$(seqtk 2>&1 | head -n 1 || true)"
    END_VERSIONS
    """
}