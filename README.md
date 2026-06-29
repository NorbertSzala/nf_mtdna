# nf_mtdna

Nextflow DSL2 workflow for integrated human mitochondrial DNA analysis from FASTQ, BAM and CRAM input.

The workflow prepares input data into common FASTQ, BAM and mitochondrial-BAM representations and runs selected mtDNA analysis tools.

## Supported input types

Input is provided through a CSV samplesheet:

```bash
--input samplesheet.csv
```

Supported input types:

- paired-end FASTQ (`.fastq`, `.fq`, `.fastq.gz`, `.fq.gz`),
- BAM,
- CRAM.

BAM and CRAM files should be aligned to a GRCh38/hs38DH-compatible reference. BAM index (`.bai`) and CRAM index (`.crai`) can be provided, but they are optional in the samplesheet. If a BAM index is missing and a downstream tool needs it, the workflow can create it.

The samplesheet must include `assay_type`. This value describes the biological input type and is used for routing:

- `wgs` — whole-genome data,
- `mt_enriched` — mtDNA-enriched data,
- `mt_only` — mitochondrial-only data,
- `unknown` — use only when automatic QC/classification is enabled or when routing is not assay-dependent.

## Main tools

- [MitoPore](https://github.com/thachnguyen/mitopore_workflow)
- [MitoSAlt](https://sourceforge.net/projects/mitosalt/)
- [MITY](https://github.com/KCCG/mity)
- [MitoHPC](https://github.com/dpuiu/MitoHPC)
- [mitoAnalyzer](https://github.com/HSGU-NIA/mitoAnalyzer)
- [mtDNA-server-2](https://github.com/genepi/mtdna-server-2), embedded as an adapted subworkflow

## Repository structure

```text
main.nf                  Main DSL2 workflow
nextflow.config          Main Nextflow configuration and profiles
conf/                    Runtime configuration files
modules/helpers/         Input validation, QC and format conversion modules
modules/mt/              mtDNA analysis tool wrappers
modules/external/        Embedded external workflows
subworkflows/            Local and tool-level workflow logic
bin/                     Helper Python scripts
assets/                  Example sheets and small configuration files
docs/                    User and developer documentation
containers/              Dockerfiles for locally built images
```

## Required local setup

Before running the workflow on a new machine edit `conf/local.config` and set local paths to references, input data and Docker mounts. 

Typical local settings:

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

## Build local Docker images

Some tools use local images. Build them from the repository root:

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

## Quick validation

```bash
nextflow run main.nf \
  -profile docker \
  -c conf/local.config \
  --input assets/samplesheet.csv \
  --validate_only true
```

## Test Run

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
  --run_mtdna_server_2 false \
  --auto_bam_qc true \
  -resume
```

## Full run on the main samplesheet

```bash
nextflow run main.nf \
  -profile docker \
  --input assets/samplesheet.csv \
  --out_dir results/full_run \
  --giab38 /ngs/norbert/giab/giab38.fa \
  --rCRS /ngs/norbert/giab/mt.fa \
  --run_mity true \
  --run_mitosalt true \
  --run_mitopore true \
  --run_mitohpc true \
  --run_mitoanalyzer true \
  --run_mtdna_server_2 true \
  --mitopore_input_policy assay_aware \
  --mitopore_data_type illumina \
  --mitopore_run_snv false \
  --mitopore_run_indel true \
  --mitopore_indel_optional true \
  --auto_fastq_qc true \
  --auto_bam_qc true \
  -resume
```

## Documentation

| File                                           | Purpose                                                     |
| ---------------------------------------------- | ----------------------------------------------------------- |
| [docs/quickstart.md](docs/quickstart.md)       | Minimal setup and example commands.                         |
| [docs/input.md](docs/input.md)                 | Samplesheet format and input rules.                         |
| [docs/workflow.md](docs/workflow.md)           | Data-flow and routing logic.                                |
| [docs/modules.md](docs/modules.md)             | Helper modules, tool modules and subworkflows.              |
| [docs/configuration.md](docs/configuration.md) | Config files and important parameters.                      |
| [docs/containers.md](docs/containers.md)       | Container images and local build commands.                  |
| [docs/outputs.md](docs/outputs.md)             | Output directory layout and result interpretation.          |
