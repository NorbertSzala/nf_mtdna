process MUTECT2 {

    tag { bam_file.baseName }

    label 'process_unstable'

    input:
    path bam_file
    path reference
    path fasta_index_files
    path detected_contig_file
    val method

    output:
    tuple path("*.vcf.gz"), path("*.vcf.gz.tbi"), val(method), emit: mutect2_ch

    script:
    def prefix = bam_file.baseName
    def avail_mem = 1024
    if (task.memory) {
        avail_mem = (task.memory.mega * 0.8).intValue()
    }

    """
    set -euo pipefail

    detected_contig=\$(awk 'NR==1 {print \$1}' ${detected_contig_file} | tr -d '\\r\\n')

    samtools index ${bam_file}

    gatk --java-options "-Xmx${avail_mem}M -XX:-UsePerfData" \\
        Mutect2 \\
        -R ${reference} \\
        -L "\${detected_contig}" \\
        --min-base-quality-score ${params.mtdnaserver_baseQ} \\
        -callable-depth 6 \\
        --native-pair-hmm-threads ${task.cpus} \\
        --max-reads-per-alignment-start 0 \\
        --tmp-dir . \\
        -I ${bam_file} \\
        -O raw.vcf.gz

    gatk --java-options "-Xmx${avail_mem}M -XX:-UsePerfData" \\
        FilterMutectCalls \\
        -R ${reference} \\
        --min-reads-per-strand 2 \\
        -V raw.vcf.gz \\
        --tmp-dir . \\
        -O ${prefix}.vcf.gz

    bcftools norm \\
        -m-any \\
        -f ${reference} \\
        -o ${prefix}.norm.vcf.gz -Oz \\
        ${prefix}.vcf.gz

    bcftools view \\
        -i 'FORMAT/AF>=${params.mtdnaserver_detection_limit}' \\
        -o ${prefix}.vcf.gz -Oz \\
        ${prefix}.norm.vcf.gz

    tabix -f ${prefix}.vcf.gz

    rm ${prefix}.norm.vcf.gz
    rm raw.vcf.gz
    """
}