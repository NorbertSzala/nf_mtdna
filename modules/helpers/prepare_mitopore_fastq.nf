#!/usr/bin/env nextflow

/*
This module focuses on merging R1 and R2 fastq files into one using seqtk tool. 
The `cat R1.fastq R2.fastq > merged.fastq` is improper becaouse it disturb an order of reads.
*/

process PREPARE_MITOPORE_FASTQ  {
    tag { meta.id }

    label 'process_low'

    input:
        tuple val(meta), path(reads)

    output:
        tuple val(meta), path("${meta.id}.fastq"), emit: fastq
        path "versions.yml", emit: versions
    
    script:
        def read_files = reads instanceof List? reads: [reads]
        if (read_files.size() == 2) {
        """
        set -euo pipefail

        # Mitopore illumina-indel internally uses BWA-mem with -p
        # Therefore paired-end reads must be provided as interleaved FASTQ,
        # not as simple concatenation of R1 followed by R2.

        seqtk mergepe ${read_files[0]} ${read_files[1]} > ${meta.id}.fastq

        cat <<-END_VERSIONS > versions.yml
        "${task.process}":
            seqtk: "\$(seqtk 2>&1 | head -n 1 || true)"
        END_VERSIONS
        """
        } else if (read_files.size() == 1) {
            """
            set -euo pipefail

            # MITOPORE expects FASTQ input inside the fastq/ directory.
            # Decompress if needed; otherwise copy as plain FASTQ.
            zcat -f ${read_files[0]} > ${meta.id}.fastq

            cat <<-END_VERSIONS > versions.yml
            "${task.process}":
                seqtk: "not_used_single_fastq_input"
            END_VERSIONS
            """
        } else {
            error "PREPARE_MITOPORE_FASTQ expects either 1 FASTQ file or 2 paired-end FASTQ files for sample: ${meta.id}"
        }
}