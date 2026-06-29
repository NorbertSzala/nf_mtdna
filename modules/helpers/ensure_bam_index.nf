#!/usr/bin/env nextflow

/*
 * Creates a local BAM copy and generates a matching BAI index.
 *
 * This process should be used only for BAM inputs that do not already have
 * an available BAI index. BAMs with existing indexes should bypass this process.
 */

process ENSURE_BAM_INDEX {
    tag { meta.id }

    label 'process_io'

    publishDir "${params.out_dir}/intermediate/indexed_bam",
        mode: params.intermediate_publish_mode,
        pattern: "*.bam*",
        enabled: params.publish_intermediates

    publishDir "${params.out_dir}/pipeline_info",
        mode: "copy",
        pattern: "versions.yml"

    input:
    tuple val(meta), path(bam)

    output:
    tuple val(meta), path("${meta.id}.bam"), path("${meta.id}.bam.bai"), emit: bam
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    cp -L ${bam} ${meta.id}.bam

    samtools index \\
        -@ ${task.cpus} \\
        ${meta.id}.bam

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        samtools: "\$(samtools --version | head -n 1)"
    END_VERSIONS
    """
}