#!/usr/bin/env nextflow

process CRAM_TO_BAM {
    tag { meta.id }

    label 'process_io'

    publishDir "${params.out_dir}/intermediate/bam_from_cram",
        mode: params.intermediate_publish_mode,
        pattern: "*.bam*",
        enabled: params.publish_intermediates

    publishDir "${params.out_dir}/pipeline_info",
        mode: "copy",
        pattern: "versions.yml"

    input:
    tuple val(meta), path(cram), val(crai_candidate)

    output:
    tuple val(meta), path("${meta.id}.bam"), path("${meta.id}.bam.bai"), emit: bam
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    samtools view \\
        -@ ${task.cpus} \\
        -b \\
        -T ${params.giab38} \\
        ${cram} \\
        > ${meta.id}.bam

    samtools index \\
        -@ ${task.cpus} \\
        ${meta.id}.bam

    cat <<-END_VERSIONS > versions.yml
        "${task.process}":
            samtools: "\$(samtools --version | head -n 1)"
    END_VERSIONS

    """
}