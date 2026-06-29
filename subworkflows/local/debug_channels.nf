workflow DEBUG_CHANNELS {

    take:
    reads_ch
    bam_ch
    cram_ch
    fastq_to_bam_ch
    cram_to_bam_ch
    bam_to_fastq_ch
    bam_all_ch
    fastq_all_ch
    mt_bam_ch
    mt_fastq_ch

    main:

    /*
    This subworkflow prints channel contents only when called by main.nf.
    It does not modify any data
    */

    reads_ch.view { meta, reads ->
        "INPUT/CANONICAL FASTQ: ${meta.id}; assay_type=${meta.assay_type}; reads=${reads}"
    }

    bam_ch.view { meta, bam, bai ->
        "INPUT BAM: ${meta.id}; bam=${bam}; bai=${bai}"
    }

    cram_ch.view { meta, cram, crai ->
        "INPUT CRAM: ${meta.id}; cram=${cram}; crai=${crai}"
    }

    fastq_to_bam_ch.view { meta, bam, bai ->
        "CONVERTED FASTQ->BAM: ${meta.id}; bam=${bam}; bai=${bai}"
    }

    cram_to_bam_ch.view { meta, bam, bai ->
        "CONVERTED CRAM->BAM: ${meta.id}; bam=${bam}; bai=${bai}"
    }

    bam_to_fastq_ch.view { meta, reads ->
        "CONVERTED BAM/CRAM->FASTQ: ${meta.id}; reads=${reads}"
    }

    bam_all_ch.view { meta, bam, bai ->
        "FINAL BAM: ${meta.id}; assay_type=${meta.assay_type}; has_mt=${meta.has_mt}; bam=${bam}; bai=${bai}"
    }

    fastq_all_ch.view { meta, reads ->
        "FINAL FASTQ: ${meta.id}; assay_type=${meta.assay_type}; reads=${reads}"
    }

    mt_bam_ch.view { meta, mt_bam, mt_bai ->
        "FINAL MT-BAM: ${meta.id}; mt_bam=${mt_bam}; mt_bai=${mt_bai}"
    }

    mt_fastq_ch.view { meta, reads ->
        "FINAL MT-FASTQ: ${meta.id}; assay_type=${meta.assay_type}; reads=${reads}"
    }
}
