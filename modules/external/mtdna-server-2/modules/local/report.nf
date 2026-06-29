process REPORT {

    label 'process_medium'
    
    publishDir "${params.mtdnaserver_output_reports}", mode: 'copy'

    input:
    path report
    path variants
    path haplogroups
    path haplocheck
    path statistics
    path mapping
    path excluded

    output:
    file "*.html" 

    script:
    """
    set -euo pipefail
    
    echo -e "Parameter\tValue" > params.mtdnaserver_txt
    echo -e "Version\t${workflow.manifest.version}" >> params.mtdnaserver_txt
    echo -e "Job\t${params.mtdnaserver_project}" >> params.mtdnaserver_txt
    echo -e "Date\t${params.mtdnaserver_project_date}" >> params.mtdnaserver_txt  
    echo -e "Repository\t${params.mtdnaserver_github}" >> params.mtdnaserver_txt
    echo -e "Variant Caller\t${params.mtdnaserver_mode}" >> params.mtdnaserver_txt
    echo -e "Detection Limit\t${params.mtdnaserver_detection_limit}" >> params.mtdnaserver_txt
    echo -e "Reference\t${params.mtdnaserver_reference}" >> params.mtdnaserver_txt
    echo -e "Base Quality\t${params.mtdnaserver_baseQ}" >> params.mtdnaserver_txt
    echo -e "Map Quality\t${params.mtdnaserver_mapQ}" >> params.mtdnaserver_txt
    echo -e "Alignment Quality\t${params.mtdnaserver_alignQ}" >> params.mtdnaserver_txt  
    echo -e "Mutserve\t\${MUTSERVE_VERSION}" >> params.mtdnaserver_txt 
    echo -e "Haplocheck\t\${HAPLOCHECK_VERSION}" >> params.mtdnaserver_txt 
    echo -e "Haplogrep\t\${HAPLOGREP_VERSION}" >> params.mtdnaserver_txt 

    Rscript -e "require('rmarkdown'); render('${report}',
    params = list(
        pipeline_parameters = 'params.mtdnaserver_txt',
        variants = '${variants}',
        haplogroups = '${haplogroups}',
        haplocheck = '${haplocheck}',
        statistics = '${statistics}',
        mapping = '${mapping}',
        excluded_samples = '${excluded}'

    ),
    knit_root_dir='\$PWD', output_file='\$PWD/report.html')"
    """

}