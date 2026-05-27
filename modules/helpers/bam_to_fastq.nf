#!/usr/bin/env nextflow

nextflow.enable.dsl = 2


process BAM_TO_FASTQ {
    
    tag { meta.id }

    publishDir "${params.out_dir}/fastq_from_bam", mode: "copy", pattern: "*_R*.fastq"

    input:
    tuple val(meta), path(bam), path(bai)

    output:
    tuple val(meta), path ("*_R*.fastq"), emit: reads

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
            samtools: "$(samtools --version | head -n 1)"
    END_VERSIONS
    """

}