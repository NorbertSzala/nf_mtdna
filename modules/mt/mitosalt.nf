#!/usr/bin/env nextflow

nextflow.enable.dsl = 2

process MITOSALT {

    tag { meta.id }

    label 'process_high'

    publishDir {"${params.out_dir}/mitosalt/${meta.id}" }, mode: "copy"

    input:
    tuple val(meta), path(reads)
    path config
<<<<<<< HEAD
    path genome_dir, name: "genome"
=======
>>>>>>> feature/nf-mtdna-pipeline-validation

    output:
    tuple val(meta), path('mitosalt_output'), emit: results
    path 'versions.yml', emit: versions

    script:
    def r1 = reads[0]
    def r2 = reads[1]

    """
    set -euo pipefail

    mkdir -p bam bw indel log plot tab

    # Use local copy of the config in the process workdir
<<<<<<< HEAD
    cp -L ${config} config_human.txt


    # Mtiosalt requires regular fastq files. If they are gzipped, decompress them
    
    if [[ "${r1}" == *.gz ]]; then
        gzip -cd "${r1}" > {meta.id}_R1.fastq
    else
        ln -sf "${r1}" ${meta.id}_R1.fastq
    fi

    if [[ "${r2}" == *.gz ]]; then
        gzip -cd "${r2}" > {meta.id}_R2.fastq
    else
        ln -sf "${r2}" ${meta.id}_R2.fastq
    fi
    
    perl /opt/MitoSAlt_1.1.1/MitoSAlt1.1.1.pl \\
        config_human.txt \\
        ${meta.id}_R1.fastq \\
        ${meta.id}_R2.fastq \\
=======
    cp -L ${config} input_config_human.txt


    # Mtiosalt requires regular fastq files. If they are gzipped, decompress them
    if [[ "${r1}" == *.gz ]]; then
        gzip -cd "${r1}" > input_R1.fastq
    else
        cp -L "${r1}" input_R1.fastq
    fi

    if [[ "${r2}" == *.gz ]]; then
        gzip -cd "${r2}" > input_R2.fastq
    else
        cp -L "${r2}" input_R2.fastq
    fi

    # Basic sanity check before running MitoSAlt.
    test -s input_R1.fastq
    test -s input_R2.fastq

    perl /opt/MitoSAlt_1.1.1/MitoSAlt1.1.1.pl \\
        input_config_human.txt \\
        input_R1.fastq \\
        input_R2.fastq \\
>>>>>>> feature/nf-mtdna-pipeline-validation
        ${meta.id}

    mkdir -p mitosalt_output

    for d in bam bw indel log plot tab; do
        if [[ -d "\$d" ]]; then
            cp -a "\$d" mitosalt_output/
        fi
    done

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mitosalt: "1.1.1"
        container: "local/mitosalt:1.1.1"
    END_VERSIONS
    """
<<<<<<< HEAD
}
=======
}

// #TODO: W zaleznosci od uzytego inputu dodaj obsluge enriched/nu_mt/o_mt. Dla fastq z pełnego genomu: enriched = no, nu_mt = yes, o_mt = yes. Dla fastq z mtdna: enriched = yes, nu_mt = no, o_mt = yes
>>>>>>> feature/nf-mtdna-pipeline-validation
