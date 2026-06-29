#!/usr/bin/env nextflow

/*
 * Extract mitochondrial BAM from whole-genome BAM.
 * Some tools require this step

 * Input:
 *   tuple val(meta), path(bam), path(bai)
 *
 * Output:
 *   tuple val(meta), path("mt_*.bam"), path("mt_*.bam.bai")
 */

process EXTRACT_MTDNA_FROM_BAM {

    tag { meta.id }

    label 'process_io'

    publishDir { "${params.out_dir}/intermediate/extracted_mtDNA/${meta.id}" },
        mode: params.intermediate_publish_mode,
        pattern: "*.bam*",
        enabled: params.publish_intermediates

    publishDir "${params.out_dir}/pipeline_info",
        mode: "copy",
        pattern: "versions.yml"
        
    input:
    tuple val(meta), path(bam), path(bai)

    output:
    tuple val(meta), path("mt_${meta.id}.bam"), path("mt_${meta.id}.bam.bai"), emit: bam
    path "versions.yml", emit: versions
    
    script:
    """
    set -euo pipefail

    # detects mitochondrial contig name in BAM header/index
    if samtools idxstats ${bam} | cut -f1 | grep --quiet --line-regexp "MT"; then
        mt_contig="MT"
    elif samtools idxstats ${bam} | cut -f1 | grep --quiet --line-regexp "chrM"; then
        mt_contig='chrM'
    else
        echo "ERROR: No mitochondrial contig founf in ${bam}. Expected: one of: MT, chrM." >&2
        samtools idxstats ${bam} >&2
        exit 1
    fi

    echo "Using mitochondrial contig: \${mt_contig}" >&2

    samtools view \\
        -@ ${task.cpus} \\
        -b \\
        -h \\
        -F 4 \\
        -o mt_${meta.id}.bam \\
        ${bam} \\
        "\${mt_contig}"

    samtools index \\
        -@ ${task.cpus} \\
        mt_${meta.id}.bam

    cat <<-END_VERSIONS > versions.yml
        "${task.process}":
            samtools: "\$(samtools --version | head -n 1)"
    END_VERSIONS

    """
}