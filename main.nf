#!/usr/bin/env nextflow

nextflow.enable.dsl = 2


// ---------------------------------------------------------------------

// include { MITOANALYZER } from './modules/mt/mitoAnalyzer'
include { MITOPORE } from './modules/mt/mitopore'
include { PREPARE_MTDNASERVER_INPUT } from './modules/helpers/prepare_mtdnaserver_input'
include { MTDNA_SERVER_2 } from './modules/external/mtdna-server-2/workflows/mtdna_server_2_embedded'
include { BAM_TO_FASTQ } from './modules/helpers/bam_to_fastq'
include { FASTQ_TO_BAM } from './modules/helpers/fastq_to_bam'
include {ENSURE_BAM_INDEX} from './modules/helpers/ensure_bam_index'

// ---------------------------------------------------------------------


// check if given files exist
def requireFile(path, sample, label) {
    if (!path) {
        error "Missing ${label} path for sample ${sample}"
    }

    def f = file(path)

    if (!f.exists()) {
        error "Missing ${label} file fo sample ${sample}: ${path}"
    }

    return f
}



// At this moment this pipeline serves only GRCH reference. HG will be added in the future

workflow {

    /*
     * Import FASTQ pairs or .BAM files from samplesheet.csv
     */
    input_ch = channel
        .fromPath(params.input, checkIfExists: true)
        .splitCsv(header: true) // emits row by row as maps/objects


    // read input .fastq pairs
    reads_ch = input_ch
        .filter {row -> row.input_type?.trim()?.toLowerCase() in ['fastq', 'fq'] } //if input type in samplesheets is fastq, pass
        .map {row ->

        if (row.fastq_1 == row.fastq_2) {
            error "FASTQ R1 and R2 are identical for sample ${row.sample}: ${row.fastq_1}"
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

            tuple(
                [id: row.sample],
                requireFile(row.bam, row.sample, 'BAM'),
                requireFile(bai_from_bam, row.sample, 'BAI')
            )
        }

    // TODO: first check what tools serve cram
    // cram_ch = input_ch
    //     .filter { row -> row.input_type?.trim()?.toLoweCase() == 'cram' }
    //     .map {row ->
    //         def crai_from_cram = row.crai ? row.crai : "${row.cram}.crai"

    //         tuple(
    //             [id: row.sample],
    //             requireFile(row.cram, row.sample, 'CRAM'),
    //             requireFile(crai_from_cram, row.sample, 'CRAI')
    //         )
    //     }

    // Convert missing formats
    converted_reads_ch = BAM_TO_FASTQ(bam_ch)
    converted_bam_ch = FASTQ_TO_BAM(reads_ch) 

    // keep both FASTQ and BAM available
    fastq_all_ch = reads_ch.mix(converted_reads_ch)
    bam_all_ch = bam_ch.mix(converted_bam_ch)

    // test if conversion was succesfull

    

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

    // if (params.run_mitoAnalyzer) {
    //     MITOANALYZER(bam_all_ch)
    // }
    
    // if (params.run_MitoHPC) {
    //     MITOHPC(bam_all_ch)
    // }

    if (params.run_mitopore) {
        MITOPORE(fastq_all_ch)
    }

    // if (params.run_mitosalt) {
    //     MITOSALT(bam_all_ch)
    // }

    // if (params.run_mity) {
    //     MITY(bam_all_ch)
    // }

    if (params.run_mtdna_server_2) {
        mtdnaserver_bams_ch = PREPARE_MTDNASERVER_INPUT(bam_all_ch)
        MTDNA_SERVER_2(mtdnaserver_bams_ch)
    }


}
