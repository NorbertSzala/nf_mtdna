#!/usr/bin/env nextflow

nextflow.enable.dsl = 2

process MITOANALYZER {

    tag { meta.id }

    label 'process_high'

    publishDir {"${params.out_dir}/mitoAnalyzer/${meta.id}" }, mode: "copy"

    // adjust input to two inputs - bam and mt_bam
    input:
    tuple val(meta), path(bam), path(bai), path(mt_bam), path(mt_bai)
    path(reference)


    output:
    tuple val(meta), path("mitoAnalyzer_output"), emit: results
    path "versions.yml", emit: version

    script:

    """
    set -euo pipefail

    mkdir -p mitoAnalyzer_output/fastMitoCalc
    mkdir -p mitoAnalyzer_output/mitoCaller

    # --- fastMitoCalc - Full WGS BAM ---
    perl /opt/mitoAnalyzer/fastMitoCalc/fastMitoCalc.pl \\
        -f ${bam} \\
        -w mitoAnalyzer_output/fastMitoCalc \\
        -p /opt/mitoAnalyzer/fastMitoCalc/BaseCoverage \\
        -g 38 \\
        -i \\
        -d



    # --- mitoCaller - mtDNA-only BAM ---

    # mitoCaller creates a binary FASTA cache next to the reference.
    # Use a local writable copy in the process workdir to avoid permission
    # errors when the original reference directory is read-only.
    install -m 0644 "${reference}" reference.fa

    /opt/mitoAnalyzer/mitoCaller/mitoCaller/bin/mitoCaller \\
        -b ${mt_bam} \\
        -r reference.fa \\
        -m \\
        -v mitoAnalyzer_output/mitoCaller/${meta.id}.mitoCaller.vcf

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mitoAnalyzer: "local docker build"
        fastMitoCalc: "included"
        mitoCaller: "included"
    END_VERSIONS
    """
}