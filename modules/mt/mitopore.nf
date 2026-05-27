#!/usr/bin/env nextflow

// Mitopore requires R1 and R2 merged into single .fastq file. Allows processing of fastq.gz.
// Mitopore uses fastq files so it does not matter if your contigs have MT or chrM (in .bam file)

nextflow.enable.dsl = 2
process MITOPORE {

    tag { meta.id }

    label 'process_high'

    publishDir {"${params.out_dir}/mitopore" }, mode: "copy", pattern: "results_*"

    input:
    tuple val(meta), path(reads)
        
    output:
    tuple val(meta), path("results_*"), emit: results
    path "versions.yml", emit: versions

    
    script:
    def read_files = reads instanceof List ? reads : [reads]
    def fastq_files = read_files.collect { fq -> "${fq}" }.join(' ')

    """
    set -euo pipefail

    # Create structure required by MITOPORE
    mkdir -p mitopore_work/fastq

    # Merge R1 and R2 files into single fastq
    cat ${fastq_files} > mitopore_work/fastq/${meta.id}.fastq


    INPUT_DIR="\$PWD/mitopore_work"

    # SNV calling
    python /home/ag-rossi/projects/mitopore_workflow/mitopore_local/mitopore_snv.py \\
        "\$INPUT_DIR" \\
        illumina

    # INDEL detection
    python /home/ag-rossi/projects/mitopore_workflow/mitopore_local/mitopore_indel.py \\
        "\$INPUT_DIR" \\
        illumina
    
    
    # rename output directory for cleaner publishing
    mv mitopore_work results_${meta.id}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mitopore_container: "thachdt4/mitopore_local:latest"
        python: "\$(python --version 2>&1)"
    END_VERSIONS


    """

}

