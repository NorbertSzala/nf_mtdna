#!/usr/bin/env nextflow


process BAM_TO_FASTQ {
    
    tag { meta.id }

    label 'process_io'
    
    publishDir "${params.out_dir}/intermediate/fastq_from_bam", mode: params.intermediate_publish_mode, pattern: "*_R*.fastq", enabled: params.publish_intermediates
    publishDir "${params.out_dir}/pipeline_info/", mode: "copy", pattern: "versions.yml"


    input:
    tuple val(meta), path(bam)

    output:
    tuple val(meta), path ("*_R*.fastq"), emit: reads
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail


    # Group reads by query name and convert BAM to paired FASTQ  - Faster sorting than samtools sort -n
    samtools collate \
        -@ ${task.cpus} \
        -O \
        ${bam} \
        | samtools fastq \
        -@ ${task.cpus} \
        -1 ${meta.id}_R1.fastq \
        -2 ${meta.id}_R2.fastq \
        -0 /dev/null \
        -s /dev/null \
        -n \
        -
    cat <<-END_VERSIONS > versions.yml
        "${task.process}":
            samtools: "\$(samtools --version | head -n 1)"
    END_VERSIONS
    """

}