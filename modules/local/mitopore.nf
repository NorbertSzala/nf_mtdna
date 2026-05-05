#!/usr/bin/env nextflow

// Mitopore requires R1 and R2 merged into single .fastq file

nextflow.enable.dsl = 2
process MITOPORE {
    debug true

    tag "$meta.id"

    publishDir "${params.out_dir}/mitopore/${meta.id}", mode: "copy"

    input:
    tuple val(meta), path(reads)
        
    output:
    tuple val(meta), path("mitopore_input"), emit: results
    
    script:
    def read_files = reads instanceof List ? reads : [reads]
    def fastq_files = read_files.collect { fq -> "${fq}" }.join(' ')

    """
    set -euo pipefail

    # Create structure required by MITOPORE
    mkdir -p mitopore_input/fastq

    # Merge R1 and R2 files into single fastq
    cat ${fastq_files} > mitopore_input/fastq/${meta.id}.fastq

    INPUT_DIR="\$PWD/mitopore_input"

    # SNV calling
    python /home/ag-rossi/projects/mitopore_workflow/mitopore_local/mitopore_snv.py \
        "\$INPUT_DIR" \
        illumina

    # INDEL detection
    python /home/ag-rossi/projects/mitopore_workflow/mitopore_local/mitopore_indel.py \
        "\$INPUT_DIR" \
        illumina
    """

}

