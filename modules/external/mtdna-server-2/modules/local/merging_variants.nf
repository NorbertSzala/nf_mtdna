// process MERGING_VARIANTS {

//     tag "merging_variants"

//     input:
//     path variants_txt
//     val mode
//     path variant_merger_java

//     output:
//     path("variants.txt"), emit: txt_summarized_ch

//     script:
//     """
//     set -euo pipefail

//     csvtk concat \\
//         -t ${variants_txt} \\
//         -T -o variants.concat.txt \\
//         --num-cpus ${task.cpus}
    
//     csvtk sort \\
//         -t variants.concat.txt \\
//         -k ID:N -k Pos:n -k Ref:N -k Type:nr  -k Variant:N \\
//         -T -o variants.sorted.txt \\
//         --num-cpus ${task.cpus}

//     if [[ "${mode}" == "fusion" ]]; then
//         /opt/jbang/bin/jbang VariantMerger.java \\
//             variants.sorted.txt \\
//             --output variants.txt
//     else
//         mv variants.sorted.txt variants.txt
//     fi
//     """
// }


process MERGING_VARIANTS {

    tag "merging_variants"
    
    label 'process_single'

    input:
    path variants_txt
    val mode

    output:
    path("variants.txt"), emit: txt_summarized_ch

    script:
    """
    set -euo pipefail

    csvtk concat \\
        -t ${variants_txt} \\
        -T -o variants.concat.txt \\
        --num-cpus ${task.cpus}
    
    csvtk sort \\
        -t variants.concat.txt \\
        -k ID:N -k Pos:n -k Ref:N -k Type:nr -k Variant:N \\
        -T -o variants.sorted.txt \\
        --num-cpus ${task.cpus}

    if [[ "${mode}" == "fusion" ]]; then
        java -jar /opt/VariantMerger.jar \\
            variants.sorted.txt \\
            --output variants.txt
    else
        mv variants.sorted.txt variants.txt
    fi
    """
}