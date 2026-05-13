process ANNOTATE {

    publishDir "${params.mtdnaserver_pubDir}", mode: 'copy'

    input:
    path variants_ch
    path reference
    path annotation

    output:
    path ("${variants_ch.baseName}.annotated.txt"), emit: variants_ann_ch

    script:
    """
    java -jar /opt/mutserve/mutserve.jar \
        annotate \
        --input ${variants_ch} \
        --output ${variants_ch.baseName}.annotated.txt \
        --annotation ${annotation}
    """
}
