include { MITOSALT } from '../../modules/mt/mitosalt'

workflow RUN_MITOSALT {

    take:
    fastq_all_ch

    main:

    /*
    MitoSAlt uses FASTQ input and a human configuration file.

    fastq_all_ch may contain:
        - original FASTQ samples;
        - FASTQ generated from BAM;
        - FASTQ generated from CRAM via CRAM -> BAM -> FASTQ.
    */
    MITOSALT(
        fastq_all_ch,
        file(params.mitosalt_config, checkIfExists: true)
    )
}
