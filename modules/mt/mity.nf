#!/usr/bin/env nextflow



nextflow.enable.dsl = 2

process MITY {

    tag { meta.id }

    label 'process_high'

    publishDir {"${params.out_dir}/mity/${meta.id}" }, mode: "copy"

    input:
    tuple val(meta), path(bam), path(bai)

    output:
    tuple val(meta), path("mity_output"), emit: results
    path "versions.yml", emit: versions


    script:
    """
    set -euo pipefail

    mkdir -p mity_output

    mity runall \\
        --prefix ${meta.id} \\
        --output-dir mity_output \\
        ${bam}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mity_container: "drmjc/mity:latest"
    END_VERSIONS
    """




}