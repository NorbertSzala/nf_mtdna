#!/usr/bin/env nextflow

nextflow.enable.dsl = 2

/*
================================================================================
nf_mtdna
================================================================================

----------------------------------
Main Goals of this file:
1. Validate and parse the samplesheet.
2. Convert user input into canonical FASTQ/BAM/MT-BAM representations.
3. Optionally print debug information about channels.
4. Run selected mtDNA tools.
----------------------------------


----------------------------------
Test run:
nextflow run main.nf   -profile docker,test   -resume
----------------------------------



Integrated mitochondrial DNA analysis workflow.

High-level data flow
----------------------------------

FASTQ input:
    reads_ch
        ├──> FASTQ-based tools
        └──> FASTQ_TO_BAM -> BAM-based tools

BAM input:
    bam_ch
        ├──> BAM-based tools
        └──> BAM_TO_FASTQ -> FASTQ-based tools

CRAM input:
    cram_ch
        └──> CRAM_TO_BAM
                ├──> BAM-based tools
                └──> BAM_TO_FASTQ -> FASTQ-based tools


Optional BAM QC / automatic routing
-----------------------------------
When --auto_bam_qc parameter is true, all canonical BAM inputs are checked with
BAM_QC after FASTQ/CRAM conversion. BAM_QC creates a per-sample QC report and
updates the metadata map with fields such as:

    assay_type
    declared_assay_type
    detected_assay_type
    has_mt
    has_autosomes
    mt_reads
    mt_fraction

The updated metadata is then used to route samples away from tools that require
WGS/autosomal coverage or mitochondrial reads. When --auto_bam_qc false, the
workflow does not perform automatic input classification and runs tools on the
available data provided by user.
*/

include { PREPARE_RAW_INPUTS }       from './subworkflows/local/prepare_raw_inputs'
include { PREPARE_CANONICAL_INPUTS } from './subworkflows/local/prepare_canonical_inputs'
include { DEBUG_CHANNELS }           from './subworkflows/local/debug_channels'
include { RUN_MTDNA_TOOLS }          from './subworkflows/local/run_mtdna_tools'

def asBool(value, defaultValue = false) {
    if (value == null) {
        return defaultValue
    }
    if (value instanceof Boolean) {
        return value
    }
    return ['true', '1', 'yes', 'y'].contains(value.toString().trim().toLowerCase())
}

workflow {

    println "Welcome to ${workflow.manifest.name} ${workflow.manifest.version}"
    println "(c) ${workflow.manifest.author}"

    // validate booleans as input
    def validate_only = asBool(params.validate_only, false)

    def debug = asBool(params.debug, false)

    // Check if at least one argument is given
    def any_tool_selected =
        asBool(params.run_mitoanalyzer) ||
        asBool(params.run_mitohpc) ||
        asBool(params.run_mitopore) ||
        asBool(params.run_mitosalt) ||
        asBool(params.run_mity) ||
        asBool(params.run_mtdna_server_2)

    if (!validate_only && !any_tool_selected) {
        error "No mtDNA tool selected. Enable at least one --run_* parameter or use --validate_only true."
    }


    /*
    PREPARE_RAW_INPUTS
    ------------------
    Input:
        samplesheet:
            CSV file specified by params.input
        validator_script:
            Python script used by VALIDATE_SAMPLESHEET.

    Output:
        raw.rows:
            Cleaned samplesheet rows after validation.
        raw.reads:
            Raw FASTQ samples as tuple(meta, reads).
        raw.bam:
            Raw BAM samples as tuple(meta, bam, bai).
        raw.cram:
            Raw CRAM samples as tuple(meta, cram, crai).
    */
    def raw = PREPARE_RAW_INPUTS(
        file(params.input, checkIfExists: true),
        file("${workflow.projectDir}/bin/validate_samplesheet.py", checkIfExists: true)
    )

    /*
    Validation-only mode stops after checking the samplesheet.
    This keeps --validate_only fast and prevents launching conversion/tool jobs.
    */
    if (validate_only) {
        raw.rows.view { row -> "VALID SAMPLE: ${row.sample}" }
    } else {

        /*
        PREPARE_CANONICAL_INPUTS
        ------------------------
        Converts user-provided FASTQ/BAM/CRAM inputs into the representations needed
        by downstream tools:

            canonical.reads:
                FASTQ input after optional FASTQ QC/classification.
            canonical.fastq_all:
                FASTQ from original FASTQ plus BAM/CRAM-derived FASTQ when needed.
            canonical.bam_all:
                BAM from original BAM plus FASTQ/CRAM-derived BAM when needed.
            canonical.mt_bam:
                Mitochondrial-only BAM extracted from canonical BAM when needed.
            canonical.mt_fastq:
                FASTQ generated from mitochondrial-only BAM, mainly for MitoPore.
            canonical.bam_with_mt_bam:
                Joined whole BAM + mitochondrial BAM, required by MitoAnalyzer.
        */
        def canonical = PREPARE_CANONICAL_INPUTS(
            raw.reads,
            raw.bam,
            raw.cram,
            file("${workflow.projectDir}/bin/fastq_qc_classify.py", checkIfExists: true),
            file("${workflow.projectDir}/bin/bam_qc.py", checkIfExists: true)
        )

        /*
        Optional channel inspection. Use canonical.reads instead of raw.reads so that
        automatic FASTQ classification, when enabled, is visible in printed metadata.
        */
        if (debug) {
            DEBUG_CHANNELS(
                canonical.reads,
                raw.bam,
                raw.cram,
                canonical.fastq_to_bam,
                canonical.cram_to_bam,
                canonical.bam_to_fastq,
                canonical.bam_all,
                canonical.fastq_all,
                canonical.mt_bam,
                canonical.mt_fastq
            )
        }

        /*
        Run selected tools. The tool dispatcher receives only canonical channels.
        */
        RUN_MTDNA_TOOLS(
            canonical.bam_all,
            canonical.fastq_all,
            canonical.mt_fastq,
            canonical.bam_with_mt_bam,
            canonical.reads
        )
    }
}
