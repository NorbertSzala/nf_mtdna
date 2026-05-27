#!/usr/bin/env nextflow

// This step adapts the upstream tuple format:
//     tuple(meta, bam, bai)
// to the input format expected by the embedded mtDNA-server-2 workflow:
//     bam
//
// The original mtDNA-server-2 workflow operates on BAM files directly.
// Keeping this adapter is simpler and safer than modifying all downstream
// mtDNA-server-2 modules to handle nf_mtdna-specific tuples.

nextflow.enable.dsl = 2

process PREPARE_MTDNASERVER_INPUT {
    tag { meta.id }

    publishDir "${params.out_dir}/mtdnaserver/input", mode: "copy"

    input:
    tuple val(meta), path(bam, name: "input.bam"), path(bai, name: "input.bam.bai")

    output:
    path("${meta.id}.bam"), emit: bam
    
    script:
    """
    set -euo pipefail


    cp -L input.bam ${meta.id}.bam
    cp -L input.bam.bai ${meta.id}.bam.bai
    """
}
