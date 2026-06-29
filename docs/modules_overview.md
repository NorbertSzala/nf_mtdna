# Modules overview

This file is kept as a short overview. Detailed module signatures are described in [modules.md](modules.md).

## Main groups

```text
subworkflows/local/
    prepare_raw_inputs.nf
    prepare_canonical_inputs.nf
    run_mtdna_tools.nf
    debug_channels.nf

subworkflows/tools/
    run_mitopore.nf
    run_mitosalt.nf
    run_mity.nf
    run_mitohpc.nf
    run_mitoanalyzer.nf
    run_mtdna_server_2.nf

modules/helpers/
    validation, QC, indexing and format conversion

modules/mt/
    wrappers for external mtDNA tools

modules/external/
    embedded adapted external workflows
```

## Short description

| Area                        | Responsibility                                                      |
| --------------------------- | ------------------------------------------------------------------- |
| Raw input preparation       | Validate samplesheet and create raw FASTQ/BAM/CRAM channels.        |
| Canonical input preparation | Create FASTQ, BAM, MT-BAM and MT-FASTQ representations as needed.   |
| Tool dispatch               | Run only selected tools and collect skip reports.                   |
| Helper modules              | Validation, QC, indexing, conversion and input adapters.            |
| mtDNA modules               | Wrappers around MitoPore, MitoSAlt, MITY, MitoHPC and mitoAnalyzer. |
| Embedded external workflow  | Adapted mtDNA-server-2 workflow.                                    |

## Design rule

The workflow should prepare file formats once in `PREPARE_CANONICAL_INPUTS`. Tool-specific subworkflows should not recreate heavy conversions independently.
