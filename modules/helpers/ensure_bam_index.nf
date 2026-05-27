#!/usr/bin/env nextflow

// script checks if .bai exists in given location. If not, creates index

process ENSURE_BAM_INDEX {
    tag { meta.id }

    publishDir "${params.out_dir}/indexed_bam", mode: "copy", pattern: "*.bam"


    input:
    tuple val(meta), path(bam)

    output:
    tuple val(meta), path("${meta.id}.bam"), path ("${meta.id}.bam.bai"), emit: bam

    script:
    """
    set -euo pipefail

    cp -L ${bam} ${meta.id}.bam

    samtools index \\
        -@ ${task.cpus} \\
        ${meta.id}.bam   

    cat <<-END_VERSIONS > versions.yml
        "${task.process}":
            samtools: "$(samtools --version | head -n 1)"
    END_VERSIONS
    """
}