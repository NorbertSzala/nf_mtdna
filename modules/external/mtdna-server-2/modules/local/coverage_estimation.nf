// process COVERAGE_ESTIMATION {

//     tag "coverage_estimation"

//     input:
//     path variants_txt
//     path coverage_estimation_java

//     output:
//     path("variants.txt"), emit: variants_verified_ch

//     script:
//     """
//     set -euo pipefail

//     echo "PATH=\$PATH"
//     which jbank || true

//     /opt/jbang/bin/jbang ${coverage_estimation_java} \\
//         --input ${variants_txt} \\
//         --output variants.verified.txt
    
//     mv variants.verified.txt variants.txt     
//     """
// }


process COVERAGE_ESTIMATION {

    tag "coverage_estimation"

    label 'process_single'
    
    input:
    path variants_txt

    output:
    path("variants.txt"), emit: variants_verified_ch

    script:
    """
    set -euo pipefail

    java -jar /opt/CoverageEstimation.jar \\
        --input ${variants_txt} \\
        --output variants.verified.txt

    mv variants.verified.txt variants.txt
    """
}