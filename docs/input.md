# Input samplesheet

The workflow reads one CSV file passed with:

```bash
--input samplesheet.csv
```

Use CSV with a header. Empty columns are allowed, but the full header should be present.

## Required header

```csv
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
```

## Columns

| Column       |                Required | Description                                                                                 |
| ------------ | ----------------------: | ------------------------------------------------------------------------------------------- |
| `sample`     |                     yes | Short unique sample ID. Used in output names.                                               |
| `input_type` |                     yes | One of `fastq`, `fq`, `bam`, `cram`.                                                        |
| `assay_type` |    strongly recommended | One of `wgs`, `mt_enriched`, `mt_only`, `unknown`. Used for routing and optional QC.        |
| `fastq_1`    |         for FASTQ input | R1 FASTQ path. Can be gzipped or plain text.                                                |
| `fastq_2`    |         for FASTQ input | R2 FASTQ path. Can be gzipped or plain text.                                                |
| `bam`        |           for BAM input | Input BAM path.                                                                             |
| `bai`        |  optional for BAM input | BAM index. If empty, the workflow can generate one when needed. If provided, it must exist. |
| `cram`       |          for CRAM input | Input CRAM path.                                                                            |
| `crai`       | optional for CRAM input | CRAM index. If provided, it must exist.                                                     |

## Sample ID rules

Allowed characters:

```text
A-Z a-z 0-9 _ . -
```

Do not use spaces, brackets, slashes or shell-special characters. Sample IDs are used in filenames and command-line arguments.

## Input examples

```csv
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
fastq_mt,fastq,mt_enriched,/data/fastq_mt_R1.fastq.gz,/data/fastq_mt_R2.fastq.gz,,,,,
wgs_bam,bam,wgs,,,/data/wgs.bam,,,
wgs_cram,cram,wgs,,,,,/data/wgs.cram,
```

## `assay_type`

`assay_type` describes the biological content of the input file, not only the file format.

| Value         | Meaning                                                                                   | Typical routing                                                                        |
| ------------- | ----------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------- |
| `wgs`         | Whole-genome sequencing input. Contains nuclear and mitochondrial reads.                  | Extract MT reads before MitoPore assay-aware mode; keep whole BAM for WGS-based tools. |
| `mt_enriched` | mtDNA-enriched input. Mostly mitochondrial reads, but may still contain off-target reads. | Use FASTQ directly for MitoPore; MitoSAlt config should use enriched settings.         |
| `mt_only`     | Mitochondrial-only input.                                                                 | Use FASTQ directly for MitoPore; not suitable for tools requiring autosomal coverage.  |
| `unknown`     | User does not know the assay type.                                                        | Use automatic QC/classification if enabled, otherwise routing may be conservative.     |

## FASTQ rules

For `input_type=fastq`:

- both `fastq_1` and `fastq_2` are required;
- R1 and R2 must be different files;
- gzipped and uncompressed FASTQ files are accepted;
- paired-end FASTQ is converted to interleaved FASTQ when required by MitoPore.

## BAM rules

For `input_type=bam`:

- `bam` is required;
- `bai` is optional;
- if `bai` is empty, the workflow can create an index with `ENSURE_BAM_INDEX`;
- if `bai` is provided, the file must exist;
- for MT extraction, BAM must contain either `MT` or `chrM` contig name.

## CRAM rules

For `input_type=cram`:

- `cram` is required;
- `crai` is optional;
- CRAM conversion requires the configured full reference FASTA, usually `params.giab38`;
- if a `crai` path is provided, it must exist.

## Validation

The samplesheet is validated before downstream analysis by:

```text
bin/validate_samplesheet.py
modules/helpers/validate_samplesheet.nf
```

Validation checks:

- required columns and values;
- unique sample IDs;
- allowed sample ID characters;
- supported input types;
- supported `assay_type` values;
- required file paths for selected input type;
- existence of provided input files;
- provided index paths, if present.