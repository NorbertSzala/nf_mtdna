# Test data

This directory contains tiny synthetic datasets used for smoke tests and routing checks in `nf_mtdna`.

The test data are intentionally small. They are not biologically meaningful and must not be used for benchmarking variant calling accuracy. Their purpose is to verify that the workflow correctly handles FASTQ, BAM and CRAM inputs and routes samples according to mitochondrial/autosomal signal.

## Directory structure

```text
tests/
├── data/
│   ├── reference/
│   │   ├── tiny.fa
│   │   ├── tiny.fa.fai
│   │   └── BWA index files
│   ├── fastq/
│   │   ├── tiny_wgs_R1.fastq.gz
│   │   ├── tiny_wgs_R2.fastq.gz
│   │   ├── tiny_mt_only_R1.fastq.gz
│   │   └── tiny_mt_only_R2.fastq.gz
│   ├── bam/
│   │   ├── tiny_wgs.bam
│   │   ├── tiny_wgs.bam.bai
│   │   ├── tiny_mt_only.bam
│   │   └── tiny_mt_only.bam.bai
│   └── cram/
│       ├── tiny_wgs.cram
│       ├── tiny_wgs.cram.crai
│       ├── tiny_mt_only.cram
│       └── tiny_mt_only.cram.crai
└── smoke/
    └── samplesheet_mixed.csv
```

## Test reference

The synthetic reference contains two contigs:

```text
chr1  autosomal-like contig
MT    mitochondrial-like contig
```

The reference is deliberately minimal but keeps the contig naming expected by the workflow:

```text
chr1 = nuclear/autosomal signal
MT   = mitochondrial signal
```

## Dataset types

### `tiny_wgs`

Represents a WGS-like sample.

Expected signal:

```text
chr1 mapped reads > 0
MT mapped reads   > 0
autosomal reads   > mitochondrial reads
```

Use this sample to check whether WGS-compatible tools are routed correctly.

### `tiny_mt_only`

Represents a mitochondrial-only sample.

Expected signal:

```text
chr1 mapped reads = 0 or close to 0
MT mapped reads   > 0
MT fraction       high
```

Use this sample to check whether tools requiring WGS/autosomal background are skipped or rejected.

### Optional: `tiny_mt_enriched`

Represents a mitochondrial-enriched sample.

Expected signal:

```text
chr1 mapped reads > 0
MT mapped reads   > 0
MT fraction       higher than WGS but lower than mt-only
```

This is useful for testing MitoSAlt-style routing and assay-aware behavior.

## How the data were generated

1. A small artificial reference was generated with two contigs: `chr1` and `MT`.
2. Synthetic paired-end reads were sampled from selected positions on these contigs.
3. Reads were written as gzipped paired FASTQ files.
4. FASTQ files were aligned to `tiny.fa` using `bwa mem`.
5. BAM files were sorted and indexed using `samtools sort` and `samtools index`.
6. CRAM files were created from BAM using `samtools view -C -T tiny.fa`.

## Validation commands

Check FASTQ record counts:

```bash
zcat tests/data/fastq/tiny_wgs_R1.fastq.gz | awk 'END {print NR/4}'
zcat tests/data/fastq/tiny_wgs_R2.fastq.gz | awk 'END {print NR/4}'

zcat tests/data/fastq/tiny_mt_only_R1.fastq.gz | awk 'END {print NR/4}'
zcat tests/data/fastq/tiny_mt_only_R2.fastq.gz | awk 'END {print NR/4}'
```

R1 and R2 counts must be identical for each sample.

Check BAM integrity:

```bash
samtools quickcheck -v tests/data/bam/tiny_wgs.bam
samtools quickcheck -v tests/data/bam/tiny_mt_only.bam
```

Check CRAM integrity:

```bash
samtools quickcheck -v tests/data/cram/tiny_wgs.cram
samtools quickcheck -v tests/data/cram/tiny_mt_only.cram
```

Check mapping signal:

```bash
samtools idxstats tests/data/bam/tiny_wgs.bam
samtools idxstats tests/data/bam/tiny_mt_only.bam
```

Expected pattern:

```text
tiny_wgs.bam:
  chr1 mapped reads > 0
  MT   mapped reads > 0

tiny_mt_only.bam:
  chr1 mapped reads = 0 or close to 0
  MT   mapped reads > 0
```

Check CRAM readability against the reference:

```bash
samtools view -T tests/data/reference/tiny.fa -c tests/data/cram/tiny_wgs.cram
samtools view -T tests/data/reference/tiny.fa -c tests/data/cram/tiny_mt_only.cram
```

Both commands should return a positive read count.

## QC classification checks

Run BAM QC with low thresholds suitable for tiny data:

```bash
python3 bin/bam_qc.py \
  --sample tiny_wgs \
  --bam tests/data/bam/tiny_wgs.bam \
  --declared-assay-type unknown \
  --min-mt-reads 1 \
  --min-autosomal-reads-for-wgs 1 \
  --min-mt-fraction-for-mt-only 0.95 \
  --out-tsv /tmp/tiny_wgs.bam_qc.tsv \
  --out-meta /tmp/tiny_wgs.meta.json

python3 bin/bam_qc.py \
  --sample tiny_mt_only \
  --bam tests/data/bam/tiny_mt_only.bam \
  --declared-assay-type unknown \
  --min-mt-reads 1 \
  --min-autosomal-reads-for-wgs 1 \
  --min-mt-fraction-for-mt-only 0.95 \
  --out-tsv /tmp/tiny_mt_only.bam_qc.tsv \
  --out-meta /tmp/tiny_mt_only.meta.json
```

Expected results:

```text
tiny_wgs      detected_assay_type = wgs
tiny_mt_only  detected_assay_type = mt_only
```

For FASTQ QC, use full sampling and low minimum read threshold:

```bash
python3 bin/fastq_qc_classify.py \
  --meta-json tests/smoke/tiny_wgs.meta.json \
  --fastq tests/data/fastq/tiny_wgs_R1.fastq.gz tests/data/fastq/tiny_wgs_R2.fastq.gz \
  --reference tests/data/reference/tiny.fa \
  --fraction 0.99 \
  --min-reads 1 \
  --mt-enriched-threshold 20 \
  --mt-only-threshold 80 \
  --wgs-threshold 2 \
  --threads 2 \
  --out-prefix /tmp/tiny_wgs

python3 bin/fastq_qc_classify.py \
  --meta-json tests/smoke/tiny_mt_only.meta.json \
  --fastq tests/data/fastq/tiny_mt_only_R1.fastq.gz tests/data/fastq/tiny_mt_only_R2.fastq.gz \
  --reference tests/data/reference/tiny.fa \
  --fraction 0.99 \
  --min-reads 1 \
  --mt-enriched-threshold 20 \
  --mt-only-threshold 80 \
  --wgs-threshold 2 \
  --threads 2 \
  --out-prefix /tmp/tiny_mt_only
```

Expected results:

```text
tiny_wgs      detected_assay_type = wgs
tiny_mt_only  detected_assay_type = mt_only
```

## Smoke test

Run a minimal workflow check:

```bash
nextflow run main.nf \
  -profile docker,test \
  --input tests/smoke/samplesheet_mixed.csv \
  --out_dir results/smoke \
  --run_mity true \
  --run_mitopore false \
  --run_mitosalt false \
  --run_mitohpc false \
  --run_mitoanalyzer false \
  --run_mtdna_server_2 false
```

The goal is not to validate biological output, but to confirm that:

```text
FASTQ input is accepted
BAM input is accepted
CRAM input is accepted
indices are handled correctly
routing does not silently drop samples
minimal output files are produced
```

## Manual regression tests

Run quick static and validator tests:

```bash
bash tests/run_break_tests.sh quick
```

Run full routing tests using local integration data:

```bash
bash tests/run_break_tests.sh all #TODO: do it
```

The `all` mode requires real local data paths defined by `DATA_DIR`.
