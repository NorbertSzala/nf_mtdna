#!/usr/bin/env nextflow

nextflow.enable.dsl = 2


// ---------------------------------------------------------------------
include { BAM_TO_FASTQ } from './modules/helpers/bam_to_fastq'
include { FASTQ_TO_BAM } from './modules/helpers/fastq_to_bam'
include { ENSURE_BAM_INDEX } from './modules/helpers/ensure_bam_index'
include { EXTRACT_MTDNA_FROM_BAM } from './modules/helpers/extract_mtdna_from_bam'
include { PREPARE_MTDNASERVER_INPUT } from './modules/helpers/prepare_mtdnaserver_input'

include { MITOPORE } from './modules/mt/mitopore'
include { MTDNA_SERVER_2 } from './modules/external/mtdna-server-2/workflows/mtdna_server_2_embedded'
include { MITY } from './modules/mt/mity'
include { MITOANALYZER } from './modules/mt/mitoAnalyzer'
include { MITOHPC_SINGLE } from './modules/mt/MitoHPC_single'
include { MITOHPC_ALL } from './modules/mt/MitoHPC_all'
include { MITOSALT } from './modules/mt/mitosalt'




// check if given files exist
def requireFile(path, sample, label) {
    if (!path) {
        error "Missing ${label} path for sample ${sample}"
    }

    def f = file(path)

    if (!f.exists()) {
        error "Missing ${label} file for sample ${sample}: ${path}"
    }

    return f
}


// At this moment this pipeline serves only GRCH reference. HG will be added in the future

// ---------------------------------------------------------------------
workflow {

    // -----------------------------------------------
    // --- Read and validate input file with paths ---
    // -----------------------------------------------
    
    def required_cols = ['sample', 'input_type']
    /*
     * Import FASTQ pairs or .BAM files from samplesheet.csv
     */
    input_ch = channel
        .fromPath(params.input, checkIfExists: true)
        .splitCsv(header: true)
        .map { row ->
            required_cols.each { col ->
                if (!row.containsKey(col) || !row[col]) {
                    error "Missing required column/value '${col}' in samplesheet row: ${row}"
                }
            }
            row
        }

    // read input .fastq pairs
    reads_ch = input_ch
        .filter {row -> row.input_type?.trim()?.toLowerCase() in ['fastq', 'fq'] } //if input type in samplesheets is fastq, pass
        .map {row ->

        if (row.fastq_1 == row.fastq_2) {
            error "FASTQ R1 and R2 are identical for sample ${row.sample}: ${row.fastq_1}"
        }

        if (!row.fastq_1 || !row.fastq_2) {
            error "FASTQ input requires fastq_1 and fastq_2 for sample ${row.sample}"
        }

        tuple( 

            [id: row.sample],
            [
                requireFile(row.fastq_1, row.sample, 'FASTQ R1'),
                requireFile(row.fastq_2, row.sample, 'FASTQ R2')
            ]
        )} // map means change shape of input row into tuple


    // read input .bam file
    bam_ch = input_ch
        .filter {row -> row.input_type?.trim()?.toLowerCase() == 'bam' }
        .map { row ->
            def bai_from_bam = row.bai ? row.bai : "${row.bam}.bai"

            if (!row.bam) {
                error "BAM input requires bam path for sample ${row.sample}"
            }

            tuple(
                [id: row.sample],
                requireFile(row.bam, row.sample, 'BAM'),
                requireFile(bai_from_bam, row.sample, 'BAI')
            )
        }

    // TODO: first check what tools serve cram
    // cram_ch = input_ch
    //     .filter { row -> row.input_type?.trim()?.toLowerCase() == 'cram' }
    //     .map {row ->
    //         def crai_from_cram = row.crai ? row.crai : "${row.cram}.crai"

    //         tuple(
    //             [id: row.sample],
    //             requireFile(row.cram, row.sample, 'CRAM'),
    //             requireFile(crai_from_cram, row.sample, 'CRAI')
    //         )
    //     }

    if (params.validate_only) {
        input_ch.view { row -> "VALID SAMPLE: ${row.sample}" }
        return
    }


    // ------------------------
    // --- Input conversion ---
    // ------------------------
    

    // Convert missing formats. Bam -> fastq and fastq -> bam
    converted_reads_ch = BAM_TO_FASTQ(bam_ch)
    converted_bam_ch = FASTQ_TO_BAM(reads_ch) 

    // keep both FASTQ and BAM available
    /*
    * Canonical input channels:
    *
    * fastq_all_ch:
    *   tuple val(meta), path(reads)
    *
    * bam_all_ch:
    *   tuple val(meta), path(bam), path(bai)
    *
    */
    
    // Merge input files into single channel
    fastq_all_ch = reads_ch.mix(converted_reads_ch)
    bam_all_ch = bam_ch.mix(converted_bam_ch)

    // Extract mitochondrial data from BAM file (easier than extracting from fastq)
    mt_bam_ch = EXTRACT_MTDNA_FROM_BAM(bam_all_ch)
    // mt_fastq_ch = BAM_TO_FASTQ(mt_bam_ch)

    mt_bam_fastq_joined_ch = bam_all_ch
        .map { meta, bam, bai -> tuple(meta.id, meta, bam, bai) }
        .join(
            mt_bam_ch.map { meta, mt_bam, mt_bai -> tuple (meta.id, mt_bam, mt_bai) }
        )
        .map { sample_id, meta, bam, bai, mt_bam, mt_bai -> tuple(meta, bam, bai, mt_bam, mt_bai) }


    // create channel with all bams merged. Can be used in MitoHPC running to speed up execution and produce aggregated results.
    all_bams_in_one_ch = bam_all_ch
        .map { meta, bam, bai -> bam }
        .collect()


    

    // ------------------------
    // --- Debuging options ---
    // ------------------------
    
    // debugging only
    if (params.debug) {
        fastq_all_ch.view { meta, reads ->  
            "FASTQ sample: ${meta.id}; reads: ${reads}"
        }
        bam_all_ch.view { meta, bam, bai ->
            "BAM sample: ${meta.id}, bam: ${bam}, bai: ${bai} "}
    }
    
        if (params.debug) {
    reads_ch.view { meta, reads ->
        "INPUT FASTQ: ${meta.id}; reads: ${reads}"
    }

    bam_ch.view { meta, bam, bai ->
        "INPUT BAM: ${meta.id}; bam: ${bam}; bai: ${bai}"
    }

    converted_reads_ch.view { meta, reads ->
        "CONVERTED BAM->FASTQ: ${meta.id}; reads: ${reads}"
    }

    converted_bam_ch.view { meta, bam, bai ->
        "CONVERTED FASTQ->BAM: ${meta.id}; bam: ${bam}; bai: ${bai}"
    }
    }



    // ---------------------
    // --- Running tools ---
    // ---------------------
    

    // this step requires two inputs - whole bam and mt_bam
    if (params.run_mitoAnalyzer) {
        MITOANALYZER(mt_bam_fastq_joined_ch),
        file(params.giab38, checkIfExists: true)
    }
    
    if (params.run_MitoHPC) {
        MITOHPC_SINGLE(bam_all_ch)
    }

    if (params.run_MitoHPC) {
        MITOHPC_ALL(all_bams_in_one_ch)
    }

    // if (params.run_MitoHPC) {
    //     MITOHPC_ALL(all_bams_in_one_ch)
    // }

    // if (params.run_mitopore) {
    //     MITOPORE(fastq_all_ch)
    // }

    if (params.run_mity) {
        MITY(bam_all_ch)
    }

    if (params.run_mitosalt) {
        MITOSALT(fastq_all_ch,
            file(params.mitosalt_config, checkIfExists: true))
    }

    if (params.run_mtdna_server_2) {
        mtdnaserver_bams_ch = PREPARE_MTDNASERVER_INPUT(bam_all_ch)
        MTDNA_SERVER_2(mtdnaserver_bams_ch)
    }

//#TODO: Check what tools can serve multi-file input
}
