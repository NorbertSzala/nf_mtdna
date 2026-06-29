# Configuration

This workflow uses several config files from `conf/`. Each file controls a separate part of the workflow.

## Core parameters

| Parameter         | Description                                                                                  |
| ----------------- | -------------------------------------------------------------------------------------------- |
| `--input`         | Samplesheet CSV file.                                                                        |
| `--out_dir`       | Output directory.                                                                            |
| `--giab38`        | Full genome reference FASTA. Required for FASTQ mapping, CRAM conversion and selected tools. |
| `--rCRS`          | Mitochondrial reference FASTA.                                                               |
| `--validate_only` | Validate input and stop before conversion/tool execution.                                    |
| `--debug`         | Print selected channel contents. Useful for routing checks.                                  |

## Tool switches

Use these parameters to select tools:

| Parameter                      | Description                              |
| ------------------------------ | ---------------------------------------- |
| `--run_mitopore`               | Run MitoPore.                            |
| `--run_mitosalt`               | Run MitoSAlt.                            |
| `--run_mity`                   | Run MITY.                                |
| `--run_mitohpc`                | Run MitoHPC.                             |
| `--mitohpc_mode single\|batch` | Select per-sample or batch MitoHPC mode. |
| `--run_mitoanalyzer`           | Run mitoAnalyzer.                        |
| `--run_mtdna_server_2`         | Run embedded mtDNA-server-2.             |


## Config files in `conf/`

### `base.config`

Defines default execution resources for the pipeline.

It sets:

- executor,
- default `cpus`, `memory`, `time`,
- `errorStrategy`,
- `maxRetries`,
- process labels such as `process_single`, `process_low`, `process_medium`, `process_high`, `process_io`, `process_batch`.

Most important settings:

- `process_high` — used by heavier mapping or tool processes;
- `process_io` — used by BAM/CRAM conversion and indexing;
- `memory`, `cpus`, `time` — adjust these for large WGS input.

Use this file when changing general resources for the whole workflow.

### `docker.config`

Defines Docker execution defaults.

Recommended portable content:

```groovy
docker {
    enabled = true
    runOptions = ''
}
```

runOption parameter will be overwritten by `conf/local.config`.

### `local.config`

Contains machine-specific paths. This file should be created by each user and should not be committed if it contains real local paths.

Typical values:

- `params.datadir`,
- `params.ref_genome_dir`,
- `params.giab38`,
- `params.rCRS`,
- `params.input`,
- `params.out_dir`,
- `docker.runOptions`.


### `mitopore.config`

Controls MitoPore routing and MitoPore substeps.

Most important parameters:

| Parameter                     |                      Default | Meaning                                                                    |
| ----------------------------- | ---------------------------: | -------------------------------------------------------------------------- |
| `mitopore_input_policy`       |                `assay_aware` | How FASTQ input is selected for MitoPore.                                  |
| `mitopore_data_type`          |                   `illumina` | Passed to upstream MitoPore scripts. Allowed: `illumina`, `nanopore`.      |
| `mitopore_run_snv`            |                      `false` | Run MitoPore SNV script. Disabled by default for Illumina.                 |
| `mitopore_run_indel`          |                       `true` | Run MitoPore INDEL script.                                                 |
| `mitopore_allow_illumina_snv` |                      `false` | Explicitly allow Illumina SNV despite upstream limitation.                 |
| `mitopore_direct_assays`      | `['mt_enriched', 'mt_only']` | Assay types passed directly to MitoPore after FASTQ preparation.           |
| `mitopore_extract_assays`     |                    `['wgs']` | Assay types routed through MT extraction before MitoPore.                  |
| `mitopore_indel_optional`     |                        false | If true, failed INDEL step does not fail the process; logs are still saved |



Input policy:

- `assay_aware` — route samples by `assay_type`; recommended default;
- `mtdna` — extract MT reads for all compatible samples before MitoPore;
- `raw_fastq` — use only original FASTQ samples;
- `all_fastq` — use all available FASTQ representations.

For Illumina data, recommended settings are:

```groovy
mitopore_data_type = 'illumina'
mitopore_run_snv = false
mitopore_run_indel = true
```

### `modules.config`

Assigns container images to processes.

Use this file when changing tool containers or replacing local containers with public images.

Important examples:

- `FASTQ_TO_BAM` uses `local/bwa_samtools:0.1.0`;
- `MITOSALT` uses `local/mitosalt:1.1.1`;
- `MITOANALYZER` uses `local/mitoanalyzer:0.1.0`;
- mtDNA-server-2 processes use `quay.io/genepi/mtdna-server-2:v2.1.16`.

Containers with `local/...` names must be built before running the workflow.

### `mtdnaserver2.config`

Contains parameters for embedded mtDNA-server-2.

Most important parameters:

| Parameter                          | Meaning                               |
| ---------------------------------- | ------------------------------------- |
| `mtdnaserver_reference`            | mtDNA reference mode, usually `rcrs`. |
| `mtdnaserver_mode`                 | mtDNA-server-2 calling mode.          |
| `mtdnaserver_detection_limit`      | Minimal heteroplasmy level.           |
| `mtdnaserver_mapQ`                 | Minimal mapping quality.              |
| `mtdnaserver_baseQ`                | Minimal base quality.                 |
| `mtdnaserver_alignQ`               | Minimal alignment quality.            |
| `mtdnaserver_min_mean_coverage`    | Minimal mean coverage.                |
| `mtdnaserver_subsampling`          | Subsampling mode.                     |
| `mtdnaserver_subsampling_coverage` | Target subsampling coverage.          |


### `qc.config`

Controls validation, debug mode and optional automatic assay classification.

Most important parameters:

| Parameter                     | Meaning                                                       |
| ----------------------------- | ------------------------------------------------------------- |
| `validate_only`               | Stop after samplesheet validation.                            |
| `debug`                       | Print selected channels.                                      |
| `auto_bam_qc`                 | Classify BAMs and check if they contain MT/autosomal reads.   |
| `auto_fastq_qc`               | Classify FASTQ samples with `assay_type=unknown`.             |
| `fail_on_bam_qc`              | Fail if BAM QC finds incompatible data.                       |
| `min_mt_reads`                | Minimal MT reads required to mark MT signal as present.       |
| `min_autosomal_reads_for_wgs` | Minimal autosomal reads required for WGS-like classification. |
| `fastq_qc_reference`          | Full genome reference used for FASTQ classification.          |


### `resources.config`

Overrides resources for selected processes.

Common processes to tune:

- `FASTQ_TO_BAM`,
- `MITOPORE`,
- `MITOANALYZER`,
- `MUTECT2` inside mtDNA-server-2.

Use this file when large WGS samples require more memory, CPU or runtime.

### `test.config`

Defines a test profile.

This profile can enable several tools and debug mode. It is useful for integration testing, but it should not be used when debugging one tool in isolation.

For one-tool tests, prefer:

```bash
-profile docker -c conf/local.config
```

and explicitly set every `--run_*` parameter.

### `tools.config`

Defines default tool switches and tool-level modes.

Important parameters:

- `run_mitopore`,
- `run_mitosalt`,
- `run_mity`,
- `run_mitohpc`,
- `run_mitoanalyzer`,
- `run_mtdna_server_2`,
- `mitohpc_mode`,
- `mitosalt_config`,
- `mitosalt_genome`.

By default, tool switches should be `false`. Select tools explicitly in the command line or in a profile.

## Profiles

### Docker profile

```bash
-profile docker
```

Runs processes inside Docker containers.

### Test profile

```bash
-profile docker,test
```

Runs the predefined test profile. This may enable many tools at once. Use with care for debugging.

## Runtime reports

Nextflow runtime reports are written to:

```text
<out_dir>/pipeline_info/trace.txt
<out_dir>/pipeline_info/timeline.html
<out_dir>/pipeline_info/report.html
<out_dir>/pipeline_info/dag.html
```
