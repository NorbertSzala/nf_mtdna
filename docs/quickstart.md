# Quickstart

This document shows the minimal steps required to validate input and run selected tools.

## 1. Requirements

Required software:

```bash
nextflow -version
docker --version
```

Required references:

```text
GRCh38/hs38DH-compatible FASTA
FASTA index: <reference>.fai
BWA index: <reference>.bwt, <reference>.pac, <reference>.ann, <reference>.amb, <reference>.sa
mtDNA FASTA, for example rCRS or another mitochondrial reference
```

BAM and CRAM inputs should use a reference compatible with the configured full-genome reference.

## 2. Prepare local config

Create a local config file:

```bash
cp conf/local.example.config conf/local.config
```

Edit paths in `conf/local.config`:

```groovy
params {
    datadir = '/path/to/input_data'
    ref_genome_dir = '/path/to/references'

    giab38 = "${params.ref_genome_dir}/giab38.fa"
    rCRS = "${params.ref_genome_dir}/mt.fa"

    input = "${projectDir}/assets/samplesheet.csv"
    out_dir = "${projectDir}/results/local_test"
}

docker {
    runOptions = '-v /path/to/input_data:/path/to/input_data -v /path/to/references:/path/to/references'
}
```

Do not commit `conf/local.config` if it contains real local paths.

## 3. Build local containers

Run from the repository root:

```bash
docker build \
  -t local/bwa_samtools:0.1.0 \
  -f containers/helpers/bwa_samtools.Dockerfile .

docker build \
  -t local/mitoanalyzer:0.1.0 \
  -f containers/mt/mitoAnalyzer/Dockerfile .

docker build \
  -t local/mitosalt:1.1.1 \
  -f containers/mt/mitosalt/Dockerfile .
```

Verify images:

```bash
docker image ls | grep -E 'local/bwa_samtools|local/mitoanalyzer|local/mitosalt'
```

## 4. Prepare samplesheet

Use a local samplesheet, for example `assets/samplesheet.csv`.

Minimal format:

```csv
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
sample_fastq,fastq,mt_enriched,/path/to/R1.fastq.gz,/path/to/R2.fastq.gz,,,,,
sample_bam,bam,wgs,,,/path/to/sample.bam,,,
sample_cram,cram,wgs,,,,,/path/to/sample.cram,
```

`bai` and `crai` can be empty. If a `bai` or `crai` path is provided, the file must exist.

## 5. Validate input only

```bash
nextflow run main.nf \
  -profile docker \
  -c conf/local.config \
  --input assets/samplesheet.csv \
  --validate_only true
```

Expected result: samplesheet validation succeeds and no analysis tool is started.

## 6. Run MitoPore only

Recommended for Illumina paired-end data:

```bash
nextflow run main.nf \
  -profile docker \
  -c conf/local.config \
  --input assets/samplesheet.csv \
  --out_dir results/mitopore_test \
  --run_mitopore true \
  --mitopore_input_policy assay_aware \
  --mitopore_data_type illumina \
  --mitopore_run_snv false \
  --mitopore_run_indel true \
  --run_mitosalt false \
  --run_mity false \
  --run_mitohpc false \
  --run_mitoanalyzer false \
  --run_mtdna_server_2 false
```

For Illumina input, MitoPore SNV mode is disabled by default because the upstream SNV script uses a Nanopore-oriented minimap2 mode.

## 7. Run MitoSAlt only

```bash
nextflow run main.nf \
  -profile docker \
  -c conf/local.config \
  --input assets/samplesheet.csv \
  --out_dir results/mitosalt_test \
  --run_mitosalt true \
  --run_mitopore false \
  --run_mity false \
  --run_mitohpc false \
  --run_mitoanalyzer false \
  --run_mtdna_server_2 false
```

MitoSAlt uses paired FASTQ input. Its per-sample config should be rendered according to `assay_type`.

## 8. Run BAM-based tools

```bash
nextflow run main.nf \
  -profile docker \
  -c conf/local.config \
  --input assets/samplesheet.csv \
  --out_dir results/bam_tools \
  --run_mity true \
  --run_mtdna_server_2 true \
  --run_mitohpc true \
  --run_mitoanalyzer true \
  --run_mitopore false \
  --run_mitosalt false
```

BAM-based tools need BAM input directly or BAM generated from FASTQ/CRAM. If the BAM index is missing, the workflow can create it.

## 9. Run tests

Quick tests:

```bash
bash tests/run_break_tests.sh quick
```

Integration tests using local data:

```bash
DATA_DIR=/path/to/test_data bash tests/run_break_tests.sh all
```
