/*
 * Embedded version for nf_mtdna.
 * This workflow receives BAM files from the parent workflow instead of reading params.mtdnaserver_files.
 */

// ---------------------------------------------------------------

include { INDEX_CREATION } from '../modules/local/index_creation'
include { CALCULATE_STATISTICS } from '../modules/local/calculate_statistics'
include { INPUT_VALIDATION } from '../modules/local/input_validation'
include { QUALITY_CONTROL } from '../modules/local/quality_control'
include { MUTSERVE } from '../modules/local/mutserve'
include { MUTECT2 } from '../modules/local/mutect2'
include { FILTER_VARIANTS } from '../modules/local/filter_variants'
include { MERGING_VARIANTS } from '../modules/local/merging_variants'
include { VCF_MERGE } from '../modules/local/vcf_merge'
include { ANNOTATE } from '../modules/local/annotate'
include { HAPLOGROUPS_CONTAMINATION } from '../modules/local/haplogroups_contamination'
include { COVERAGE_ESTIMATION } from '../modules/local/coverage_estimation'
include { REPORT } from '../modules/local/report'
include { SUBSAMPLING } from '../modules/local/subsampling'
include { SAMPLE_REPORT } from '../modules/local/sample_report'

// ---------------------------------------------------------------


workflow MTDNA_SERVER_2 {

    take:
    bams_ch

    main:


    // ---------------------------------------------------------------
    println "Welcome to ${params.service.name} ${workflow.manifest.version}"
    println "(c) ${workflow.manifest.author}"

    println "This is embedded version of original mtDNA-server-2 nextflow pipeline, adjusted to holistic mtDNA analyze pipeline."

    // ---------------------------------------------------------------

    def mtdna_server_dir = "${projectDir}/modules/external/mtdna-server-2"

    // // output directory used by original mtDNA-server-2 modules
    // if (params.mtdnaserver_output_reports == null || params.mtdnaserver_output_auxiliary == null) {
    //     params.mtdnaserver_output_reports = params.mtdnaserver_pubDir
    //     params.mtdnaserver_output_auxiliary = params.mtdnaserver_pubDir
    // }

    // ---------------------------------------------------------------

    report_file_ch = file("${mtdna_server_dir}/reports/report.Rmd", checkIfExists:true)
    sample_report_file_ch = file("${mtdna_server_dir}/reports/sample.Rmd", checkIfExists:true)
    bams_ch.ifEmpty {
        println "::error:: No Bam input file detected for mtDNA-server-2."
        exit 1
    }

    if (params.mtdnaserver_reference == null) {
        params.mtdnaserver_reference = 'rcrs'
    }

    if (params.mtdnaserver_mode == null) {
        params.mtdnaserver_mode = 'fusion'
    }

    if (params.mtdnaserver_coverage_estimation == null) {
        params.mtdnaserver_coverage_estimation = 'on'
    }

    if(params.mtdnaserver_reference.equals("rcrs")){
        ref_file_mutserve = file("${mtdna_server_dir}/files/rcrs_mutserve.fasta", checkIfExists: true)
        annotation_file= file("${mtdna_server_dir}/files/rCRS_annotation.txt", checkIfExists: true)
    } else {
        exit 1, "Reference ${params.mtdnaserver_reference} not supported"
    }

    if (params.mtdnaserver_subsampling == null) {
        params.mtdnaserver_subsampling = 'off'
    }

    if (params.mtdnaserver_subsampling_coverage == null) {
        params.mtdnaserver_subsampling_coverage = 2000
    }

    if (params.mtdnaserver_subsampling.equals("on")) {
        SUBSAMPLING(
            bams_ch,
            params.mtdnaserver_subsampling_coverage
        )
        bams_ch = SUBSAMPLING.out.subsampled_bam_ch
    }

    CALCULATE_STATISTICS(
        bams_ch
    )

    INPUT_VALIDATION(
        CALCULATE_STATISTICS.out.fixed_file.collect(),
        CALCULATE_STATISTICS.out.stats_ch.collect(),
        CALCULATE_STATISTICS.out.mapping_ch.collect()
    )

    detected_contig_ch = INPUT_VALIDATION.out.contig_ch

    INDEX_CREATION(
        ref_file_mutserve,
        detected_contig_ch
    )

    QUALITY_CONTROL(
        CALCULATE_STATISTICS.out.fastqc_ch.collect()
    )

    haplogrep_ch = file("${mtdna_server_dir}/files/haplogroups.txt")
    contamination_ch = file("${mtdna_server_dir}/files/haplocheck.txt")

    validated_files = INPUT_VALIDATION.out.validated_files.flatten()

    if (params.mtdnaserver_mode == 'mutserve') {

        MUTSERVE(
            validated_files,
            ref_file_mutserve,
            "mutserve_single"
        )

        vcf_ch = MUTSERVE.out.mutserve_ch
        file_count =  MUTSERVE.out.mutserve_ch.count()
    } 

    else if (params.mtdnaserver_mode == 'mutect2') {

        MUTECT2(
            validated_files,
            INDEX_CREATION.out.ref_ch,
            INDEX_CREATION.out.fasta_index_ch,
            detected_contig_ch,
            "mutect2_single"
        )

        vcf_ch = MUTECT2.out.mutect2_ch
        file_count =  MUTECT2.out.mutect2_ch.count()
    }

    else if (params.mtdnaserver_mode == 'fusion') {

        MUTSERVE(
            validated_files,
            ref_file_mutserve,
            "mutserve_fusion"
        )

        MUTECT2(
            validated_files,
            INDEX_CREATION.out.ref_ch,
            INDEX_CREATION.out.fasta_index_ch,
            detected_contig_ch,
            "mutect2_fusion"
        )
        
        vcf_ch = MUTSERVE.out.mutserve_ch.concat(MUTECT2.out.mutect2_ch)
        file_count =  MUTSERVE.out.mutserve_ch.count()
    }

    FILTER_VARIANTS (
        vcf_ch
    )

    // without docker
    // variant_merger_java = file("${projectDir}/modules/external/mtdna-server-2/bin/VariantMerger.java", checkIfExists: true)
    // MERGING_VARIANTS(
    //     FILTER_VARIANTS.out.combined_methods_ch.collect(),
    //     params.mtdnaserver_mode, variant_merger_java
    // )
    


    // with docker
    MERGING_VARIANTS(
        FILTER_VARIANTS.out.combined_methods_ch.collect(),
        params.mtdnaserver_mode
    )

    variants_txt_ch = MERGING_VARIANTS.out.txt_summarized_ch   


    if (params.mtdnaserver_mode != 'mutect2') {

        variants_vcf_ch = vcf_ch
            .filter { vcf_tuple -> vcf_tuple[2].contains("mutserve") }
            .collect { vcf_tuple -> vcf_tuple[0] }

        variants_vcf_idx_ch = vcf_ch
            .filter { vcf_tuple -> vcf_tuple[2].contains("mutserve") }
            .collect { vcf_tuple -> vcf_tuple[1] }

        VCF_MERGE (
            variants_vcf_ch,
            variants_vcf_idx_ch,
            file_count
        )

        HAPLOGROUPS_CONTAMINATION (
            VCF_MERGE.out.vcf_merged_ch
        )
        haplogrep_ch = HAPLOGROUPS_CONTAMINATION.out.haplogroups_ch
        contamination_ch =  HAPLOGROUPS_CONTAMINATION.out.contamination_txt_ch
    }


    // coverage_estimation_java = file("${projectDir}/modules/external/mtdna-server-2/bin/CoverageEstimation.java", checkIfExists: true)

    if (params.mtdnaserver_coverage_estimation == "on" && params.mtdnaserver_mode != "mutect2") {
        COVERAGE_ESTIMATION(
            variants_txt_ch
        )
        variants_for_annotation_ch = COVERAGE_ESTIMATION.out.variants_verified_ch
    } else {
        variants_for_annotation_ch = variants_txt_ch
    }


    ANNOTATE(
        variants_for_annotation_ch,
        ref_file_mutserve,
        annotation_file
    )

    REPORT(
        report_file_ch,
        variants_for_annotation_ch,
        haplogrep_ch,
        contamination_ch,
        INPUT_VALIDATION.out.summarized_ch,
        INPUT_VALIDATION.out.mapping_ch,
        INPUT_VALIDATION.out.excluded_ch
    )

    bams_filenames = bams_ch
        .map {bam_file -> tuple(bam_file.name, file(bam_file)) }

    samples = INPUT_VALIDATION.out.mapping_ch
        .splitCsv(header: true, sep: '\t')
        .map { row -> tuple(row.Filename, row.Sample) }
        .join(bams_filenames)


    SAMPLE_REPORT(
        sample_report_file_ch,
        variants_for_annotation_ch,
        haplogrep_ch,
        contamination_ch,
        INPUT_VALIDATION.out.summarized_ch,
        INPUT_VALIDATION.out.mapping_ch,
        INPUT_VALIDATION.out.excluded_ch,
        samples
    )
}