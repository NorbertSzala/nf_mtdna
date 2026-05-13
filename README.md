# nf-mtdna

Nextflow DSL2 pipeline for mitochondrial DNA analysis from paired-end FASTQ files.

## Current modules

- MITOPORE SNV calling
- MITOPORE INDEL detection (beta)

## Input

Paired-end FASTQ files:

```text
sample.1.fastq
sample.2.fastq
```

## Example:

nextflow run main.nf \
  -profile docker \
  --reads '/path/to/data/sample.{1,2}.fastq' \
  --out_dir './results' \
  -resume



## Notes

MITOPORE expects one FASTQ file per sample. For paired-end Illumina input, this pipeline concatenates R1 and R2 into a single FASTQ before running MITOPORE.