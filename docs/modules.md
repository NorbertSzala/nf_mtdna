# Modules

This document describes internal modules and subworkflows. It is not a complete user manual for each external tool.

## Local subworkflows

| Subworkflow                | Input                          | Purpose                                                       |
| -------------------------- | ------------------------------ | ------------------------------------------------------------- |
| `PREPARE_RAW_INPUTS`       | samplesheet + validator script | Validate CSV and split rows into raw FASTQ/BAM/CRAM channels. |
| `PREPARE_CANONICAL_INPUTS` | raw FASTQ/BAM/CRAM channels    | Create canonical FASTQ, BAM, MT-BAM and MT-FASTQ channels.    |
| `RUN_MTDNA_TOOLS`          | canonical channels             | Dispatch selected channels to selected mtDNA tools.           |
| `DEBUG_CHANNELS`           | selected channels              | Print routing/debug information when `--debug true`.          |

## Tool subworkflows

| Subworkflow          | Purpose                                                                                        |
| -------------------- | ---------------------------------------------------------------------------------------------- |
| `RUN_MITOPORE`       | Selects MitoPore input according to `mitopore_input_policy`, prepares FASTQ and runs MitoPore. |
| `RUN_MITOSALT`       | Runs MitoSAlt on FASTQ input with a MitoSAlt config.                                           |
| `RUN_MITY`           | Filters BAM input when QC is enabled and runs MITY.                                            |
| `RUN_MITOHPC`        | Runs MitoHPC in single-sample or batch mode.                                                   |
| `RUN_MITOANALYZER`   | Runs mitoAnalyzer on whole-BAM + MT-BAM tuples.                                                |
| `RUN_MTDNA_SERVER_2` | Prepares BAM input and runs embedded mtDNA-server-2.                                           |

## Helper modules

| Module                         | Signature                                                                      | Purpose                                                                                                                 |
| ------------------------------ | ------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------- |
| `validate_samplesheet.nf`      | `VALIDATE_SAMPLESHEET(samplesheet, validator) -> samplesheet, report`          | Runs `bin/validate_samplesheet.py` before creating channels.                                                            |
| `fastq_to_bam.nf`              | `FASTQ_TO_BAM(tuple(meta, reads)) -> tuple(meta, bam, bai)`                    | Maps paired FASTQ to full reference with BWA and creates sorted/indexed BAM.                                            |
| `cram_to_bam.nf`               | `CRAM_TO_BAM(tuple(meta, cram, crai_candidate)) -> tuple(meta, bam, bai)`      | Converts CRAM to BAM and creates BAI.                                                                                   |
| `ensure_bam_index.nf`          | `ENSURE_BAM_INDEX(tuple(meta, bam)) -> tuple(meta, bam, bai)`                  | Creates a BAM index when no valid BAI is available.                                                                     |
| `bam_to_fastq.nf`              | `BAM_TO_FASTQ(tuple(meta, bam)) -> tuple(meta, reads)`                         | Converts BAM to paired FASTQ using `samtools collate` and `samtools fastq`.                                             |
| `extract_mtdna_from_bam.nf`    | `EXTRACT_MTDNA_FROM_BAM(tuple(meta, bam, bai)) -> tuple(meta, mt_bam, mt_bai)` | Extracts reads from `MT` or `chrM` and indexes the result.                                                              |
| `prepare_mitopore_fastq.nf`    | `PREPARE_MITOPORE_FASTQ(tuple(meta, reads)) -> tuple(meta, fastq)`             | Creates one FASTQ file for MitoPore. For Illumina paired-end data it creates an interleaved FASTQ with `seqtk mergepe`. |
| `prepare_mtdnaserver_input.nf` | `PREPARE_MTDNASERVER_INPUT(tuple(meta, bam, bai)) -> bam`                      | Adapts nf_mtdna BAM tuples to the embedded mtDNA-server-2 input format.                                                 |
| `bam_qc.nf`                    | `BAM_QC(tuple(meta, bam, bai), script) -> updated bam tuple, qc`               | Counts MT/autosomal signal and updates metadata.                                                                        |
| `fastq_qc_classify.nf`         | `FASTQ_QC_CLASSIFY(tuple(meta, reads), script) -> updated reads tuple, qc`     | Samples FASTQ, maps reads and classifies unknown assay type.                                                            |
| `report_tool_skips.nf`         | `REPORT_TOOL_SKIPS(skip rows) -> tool_compatibility_skips.tsv`                 | Collects skipped sample/tool combinations.                                                                              |

## mtDNA tool modules

| Module              | Input                                   | Main purpose                                          |
| ------------------- | --------------------------------------- | ----------------------------------------------------- |
| `mitopore.nf`       | `tuple(meta, fastq)`                    | Runs MitoPore from one FASTQ file per sample.         |
| `mitosalt.nf`       | `tuple(meta, paired_fastq)`, config     | Runs MitoSAlt for large mtDNA deletions/duplications. |
| `mity.nf`           | `tuple(meta, bam, bai)`                 | Runs `mity runall` for mtDNA SNV/INDEL calling.       |
| `mitohpc_single.nf` | `tuple(meta, bam, bai)`                 | Runs per-sample mitohpc.                              |
| `mitohpc_all.nf`    | collected BAM files                     | Runs native multi-sample mitohpc batch mode.          |
| `mitoAnalyzer.nf`   | `tuple(meta, bam, bai, mt_bam, mt_bai)` | Runs `fastMitoCalc` and `mitoCaller`.                 |
