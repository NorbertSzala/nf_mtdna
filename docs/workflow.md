# Workflow logic

The workflow converts different input types into canonical channels. Downstream tool subworkflows receive only these canonical channels.

## Main stages

```text
PREPARE_RAW_INPUTS
    validate samplesheet
    parse FASTQ/BAM/CRAM rows

PREPARE_CANONICAL_INPUTS
    create FASTQ, BAM, MT-BAM and MT-FASTQ representations when needed

RUN_MTDNA_TOOLS
    send canonical channels to selected tools
```

## Raw channels

```text
reads_input_ch:
    tuple(meta, reads)

bam_input_ch:
    tuple(meta, bam, bai_candidate)

cram_input_ch:
    tuple(meta, cram, crai_candidate)
```

`meta` is a map built from the samplesheet. It contains at least:

```text
id
input_type
assay_type
```

## Canonical channels

```text
reads:
    tuple(meta, reads)

fastq_all:
    tuple(meta, reads)

bam_all:
    tuple(meta, bam, bai)

mt_bam:
    tuple(meta, mt_bam, mt_bai)

mt_fastq:
    tuple(meta, reads)

bam_with_mt_bam:
    tuple(meta, bam, bai, mt_bam, mt_bai)
```

## Basic data flow

```text
FASTQ input
    ├──> reads / fastq_all ----------------------> FASTQ-based tools
    └──> FASTQ_TO_BAM -> bam_all ----------------> BAM-based tools

BAM input
    ├──> ENSURE_BAM_INDEX if needed -> bam_all --> BAM-based tools
    └──> BAM_TO_FASTQ when FASTQ is required ----> FASTQ-based tools

CRAM input
    └──> CRAM_TO_BAM -> bam_all -----------------> BAM-based tools
                       └──> BAM_TO_FASTQ --------> FASTQ-based tools

BAM input requiring mtDNA-only reads
    └──> EXTRACT_MTDNA_FROM_BAM -> mt_bam
                                  └──> MT_BAM_TO_FASTQ -> mt_fastq
```

## Tool input requirements

| Tool | Required input |
| --- | --- |
| MitoPore | FASTQ selected by `mitopore_input_policy`. In `assay_aware` mode: direct FASTQ for `mt_enriched`/`mt_only`, MT-extracted FASTQ for `wgs`. |
| MitoSAlt | Paired FASTQ and rendered MitoSAlt config. |
| MITY | BAM + BAI. |
| MitoHPC | BAM + BAI. Whole-genome BAM is preferred. |
| mitoAnalyzer | Whole BAM + MT-BAM + reference FASTA. |
| mtDNA-server-2 | Prepared BAM files from `bam_all`. |

## `assay_aware` MitoPore routing

Recommended mode:

```groovy
mitopore_input_policy = 'assay_aware'
```

Routing:

```text
FASTQ + assay_type=mt_enriched/mt_only
    └──> PREPARE_MITOPORE_FASTQ -> MITOPORE

FASTQ + assay_type=wgs
    └──> FASTQ_TO_BAM -> EXTRACT_MTDNA_FROM_BAM -> MT_BAM_TO_FASTQ
        └──> PREPARE_MITOPORE_FASTQ -> MITOPORE

BAM/CRAM + assay_type=wgs
    └──> canonical BAM -> EXTRACT_MTDNA_FROM_BAM -> MT_BAM_TO_FASTQ
        └──> PREPARE_MITOPORE_FASTQ -> MITOPORE

FASTQ + assay_type=unknown + --auto_fastq_qc true
    └──> FASTQ_QC_CLASSIFY -> detected assay_type -> assay-aware routing
```

Benefits:

- avoids unnecessary whole-BAM to FASTQ conversion for mtDNA-enriched FASTQ;
- extracts MT reads from WGS input before MitoPore;
- reduces disk usage for large WGS files;
- makes routing easier to debug because it depends on `assay_type`.

## Optional QC routing

### FASTQ QC

If enabled:

```bash
--auto_fastq_qc true
```

FASTQ samples with `assay_type=unknown` are sampled, mapped to the full reference and classified as WGS-like, mtDNA-enriched or mtDNA-only.

### BAM QC

If enabled:

```bash
--auto_bam_qc true
```

BAM files are checked for mitochondrial and autosomal reads. Tool-specific subworkflows can skip incompatible samples and report them in `tool_compatibility_skips.tsv`.

## Validation-only mode

```bash
--validate_only true
```

This stops the workflow after samplesheet validation and row parsing. It should not start conversion processes or analysis tools.

## Debug mode

```bash
--debug true
```

Prints selected channels after canonical input preparation. Use this mode to check whether samples are routed as expected.
