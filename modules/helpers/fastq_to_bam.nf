#!/usr/bin/env nextflow


// script converting .bam to .fastq and mapping to proper reference (GRCH38 or HG38). Output: R1 and R2 (then mitopore will merge them into single fastq file)

process FASTQ_TO_BAM {
    
    tag { meta.id }

    publishDir "${params.out_dir}/intermediate/bam_from_fastq",
        mode: params.intermediate_publish_mode,
        pattern: "*.bam*",
        enabled: params.publish_intermediates

    publishDir "${params.out_dir}/pipeline_info",
        mode: "copy",
        pattern: "versions.yml"

    label 'process_high'

    input:
    tuple val(meta), path(reads)

    // output:
    // tuple val(meta), path("*.bam"), path("*.bam.bai"), emit: bam

    output:
    tuple val(meta), path("${meta.id}.bam"), path("${meta.id}.bam.bai"), emit: bam
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    # Check if BWA indices exist
    if [[ ! -f "${params.giab38}.bwt" ]]; then
        echo "ERROR: BWA index not found for ${params.giab38}" >&2
        exit 1
    fi

    bwa mem \\
        -t ${task.cpus} \\
        -R "@RG\\tID:${meta.id}\\tSM:${meta.id}\\tPL:ILLUMINA\\tLB:${meta.id}\\tPU:${meta.id}" \\
        ${params.giab38} \\
        ${reads[0]} \\
        ${reads[1]} \\
    | samtools sort \\
        -@ ${task.cpus} \\
        -o ${meta.id}.bam

    samtools index \\
        -@ ${task.cpus} \\
        ${meta.id}.bam

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        bwa: "\$(bwa 2>&1 | grep -m1 Version || true)"
        samtools: "\$(samtools --version | head -n 1)"
    END_VERSIONS

    """

}