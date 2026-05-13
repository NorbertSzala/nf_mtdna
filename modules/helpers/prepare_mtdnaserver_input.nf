#!/usr/bin/env nextflow

nextflow.enable.dsl = 2

process PREPARE_MTDNASERVER_INPUT {
    tag "$meta.id"

    publishDir "${params.out_dir}/mtdnaserver/input", mode: "copy"

    input:
    tuple val(meta), path(bam), path(bai)

    output:
    path("${meta.id}.bam"), emit: bam
    
    script:
    """
    set -euo pipefail

    cp -L ${bam} ${meta.id}.bam
    cp -L ${bam} ${meta.id}.bam.bai
    """
}
