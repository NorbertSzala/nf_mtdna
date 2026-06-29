#!/usr/bin/env nextflow

// This step adapts the upstream tuple format:
//     tuple(meta, bam, bai)
// to the input format expected by the embedded mtDNA-server-2 workflow:
//     bam
//
// The original mtDNA-server-2 workflow operates on BAM files directly.
// Keeping this adapter is simpler and safer than modifying all downstream
// mtDNA-server-2 modules to handle nf_mtdna-specific tuples.


process PREPARE_MTDNASERVER_INPUT {
    tag { meta.id }

    label 'process_single'

    publishDir "${params.mtdnaserver_pubDir}/input", mode: "symlink"

    input:
    tuple val(meta), path(bam, name: "input.bam"), path(bai, name: "input.bam.bai")

    output:
    path("${meta.id}.bam"), emit: bam
    
        script:
    """
    set -euo pipefail

    ln -s input.bam ${meta.id}.bam
    ln -s input.bam.bai ${meta.id}.bam.bai
    """
}
