#!/usr/bin/env nextflow


// !NOTE! 
// MitoHPC requires HS38D reference, what is probably the most similiar to
// used GIAB38 with one major difference - giab uses MT as mitochondrail
// chromosome characterisation, but HS38DH requires chrM

process MITOHPC_SINGLE {
    // Estimates mitochondrial DNA copy number and heteroplasmy levels from WGS
    
    tag { meta.id }

    label 'process_medium'

    publishDir {"${params.out_dir}/MitoHPC/${meta.id}" }, mode: 'copy'

    input:
    tuple val(meta), path(bam), path(bai)

    output:
    tuple val(meta), path("out"), emit: results
    path "versions.yml", emit: versions

    script:
    """
    set -euo pipefail

    mkdir -p bams fastq out

    # Convert contig names to chr-style required by hs38DH/MitoHPC Docker.
    # Examples:
    #   1  -> chr1
    #   MT -> chrM

    samtools view -H ${bam} > header.original.sam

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
    {print}' header.original.sam > header.chr.sam


    samtools reheader header.chr.sam ${bam} > bams/${meta.id}.bam
    samtools index -@ ${task.cpus} bams/${meta.id}.bam


    samtools idxstats bams/${meta.id}.bam > bams/${meta.id}.bam.idxstats

    if ! samtools idxstats bams/${meta.id}.bam | cut -f1 | grep -qx "chrM"; then
        echo "ERROR: chrM contig not found after reheadering." >&2
        samtools idxstats bams/${meta.id}.bam >&2
        exit 1
    fi

    echo "bams/${meta.id}.bam" > in.txt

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