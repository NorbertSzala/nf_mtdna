#!/usr/bin/env nextflow

nextflow.enable.dsl = 2

// include { MITOANALYZER } from './modules/local/mitoAnalyzer'
include { MITOPORE } from './modules/local/mitopore'

workflow {

    // Import FASTQ pairs

    reads_ch = channel
        .fromFilePairs(params.reads)
        .map { sample_id, reads -> tuple([id: sample_id], reads)}

    reads_ch.view { meta, reads -> "Sample: ${meta.id}; reads: ${reads}" }

    if (params.run_mitopore) {
        MITOPORE(reads_ch)
    }
}
