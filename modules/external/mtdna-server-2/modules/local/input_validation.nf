process INPUT_VALIDATION {

    publishDir "${params.mtdnaserver_output_auxiliary}", mode: 'copy',pattern: '*s.txt'

    label 'process_single'

    input:
    path bams_ch
    path statistics
    path mapping

    output:
    path("sample_statistics.txt"), emit: summarized_ch
    path("sample_mappings.txt"), emit: mapping_ch
    path("excluded_samples.txt"), emit: excluded_ch
    path("contig.txt"), emit: contig_ch
    path("*.bam"), includeInputs: true, emit: validated_files

    script:
    """
    set -euo pipefail
    
    set +e   
    csvtk concat \
        -t ${statistics} \
        -T -o sample_statistics.txt \
        --num-cpus ${task.cpus}
    
    csvtk concat \
        -t ${mapping} \
        -T -o sample_mappings.txt \
        --num-cpus ${task.cpus}
    
    java -jar /opt/mutserve/mutserve.jar stats \
        --input sample_statistics.txt \
        --mapping sample_mappings.txt \
        --detection-limit ${params.mtdnaserver_detection_limit}  \
        --reference ${params.mtdnaserver_reference}  \
        --baseQ ${params.mtdnaserver_baseQ}\
        --mapQ ${params.mtdnaserver_mapQ} \
        --alignQ ${params.mtdnaserver_alignQ} \
        --output-excluded-samples excluded_samples.txt \
        --output-contig contig.txt \
        --report validation_report.txt \
        --min-mean-depth ${params.mtdnaserver_min_mean_coverage} \
        --min-mean-base-quality ${params.mtdnaserver_min_mean_base_quality} \
        --tool ${params.mtdnaserver_mode}
    exit_code_a=\$?

    # delete excluded_samples from BAM input channel directly
    awk -v q='"' '{print "rm " q \$1 q }' excluded_samples.txt | sh

    cat validation_report.txt
    exit \$exit_code_a
    """
}