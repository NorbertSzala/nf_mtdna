#!/usr/bin/env nextflow

nextflow.enable.dsl = 2


// Be carefull. MitoHPC requires HS38D reference, what is probably the most similiar to used GIAB38 with one major difference - giab uses MT as mitochondrail chromosome characterisation, but HS38DH requires chrM

process MITOHPC_ALL {

    tag { "mitohpc_merged" }

    label 'process_high'

    publishDir {"${params.out_dir}/MitoHPC/merged" }, mode: 'copy'

    input:
    path bams

    output:
    path "out", emit: results
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    mkdir -p bams fastq out


    # Prepare all BAM files for one MitoHPC batch run.
    for bam in ${bams}; do
        sample=\$(basename "\$bam" .bam)

        samtools view -H "\$bam" > "\${sample}.header.original.sam"

        awk 'BEGIN{OFS="\\t"}
        /^@SQ/{
            for(i=1;i<=NF;i++){
                if(\$i == "SN:MT"){
                    \$i = "SN:chrM"
                }
                else if(\$i == "SN:X"){
                    \$i = "SN:chrX"
                }
                else if(\$i == "SN:Y"){
                    \$i = "SN:chrY"
                }
                else if(\$i ~ /^SN:[0-9]+\$/){
                    sub(/^SN:/,"SN:chr",\$i)
                }
            }
        }
        {print}' "\${sample}.header.original.sam" > "\${sample}.header.chr.sam"

        samtools reheader "\${sample}.header.chr.sam" "\$bam" \\
            | samtools sort -@ ${task.cpus} -o "bams/\${sample}.bam"

        samtools index -@ ${task.cpus} "bams/\${sample}.bam"
        samtools idxstats "bams/\${sample}.bam" > "bams/\${sample}.bam.idxstats"

        if ! samtools idxstats "bams/\${sample}.bam" | cut -f1 | grep -qx "chrM"; then
            echo "ERROR: chrM contig not found after reheadering for sample: \${sample}" >&2
            samtools idxstats "bams/\${sample}.bam" >&2
            exit 1
        fi

        echo "bams/\${sample}.bam" >> in.txt
    done

    export HP_ADIR="bams"
    export HP_ODIR="out"
    export HP_IN="in.txt"

    mitohpc.sh

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        mitohpc_container: "dpuiu1/mitohpc"
    END_VERSIONS
    """
}