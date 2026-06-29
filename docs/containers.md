# Containers

The workflow uses Docker containers for reproducible execution. Some images are public. Some must be built locally because the upstream tool does not provide a ready-to-use image or needs dependency fixes.

## Local images

Build from the repository root:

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

## Public images used by modules

| Process                            | Image                                               |
| ---------------------------------- | --------------------------------------------------- |
| `BAM_TO_FASTQ` / `MT_BAM_TO_FASTQ` | `quay.io/biocontainers/samtools:1.23.1--ha83d96e_0` |
| `PREPARE_MITOPORE_FASTQ`           | `staphb/seqtk:1.5`                                  |
| `MITY`                             | `drmjc/mity:2.0.1`                                  |
| `MITOPORE`                         | `thachdt4/mitopore_local:latest`                    |
| `MITOHPC_SINGLE` / `MITOHPC_ALL`   | `dpuiu1/mitohpc`                                    |
| `MTDNA_SERVER_2:*`                 | `quay.io/genepi/mtdna-server-2:v2.1.16`             |

`thachdt4/mitopore_local:latest` is used because the upstream Docker image does not provide a more precise stable tag.

## Verify local images

```bash
docker run --rm local/bwa_samtools:0.1.0 samtools --version

docker run --rm local/mitoanalyzer:0.1.0 \
  bash -lc 'test -x /opt/mitoAnalyzer/fastMitoCalc/BaseCoverage'

docker run --rm local/mitosalt:1.1.1 \
  bash -lc 'Rscript -e "library(plotrix); library(RColorBrewer); library(Biostrings)"'
```
