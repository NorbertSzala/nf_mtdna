#!/usr/bin/env nextflow

// Mity requires R1 and R2 merged into single .fastq file


nextflow.enable.dsl = 2

process MITY {

    tag "$meta.id"

    publishDir "$params.out_dir/mity/${meta.id}", mode: "copy"


    input:
    tuple val(meta), path(reads)

    output:
    tuple val(meta), path("mity"), emit: results


    script:
    """
    set -euo pipefail
    """




}