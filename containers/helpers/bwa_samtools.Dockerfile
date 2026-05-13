FROM mambaorg/micromamba:2.6.0-debian12-slim

USER root

RUN micromamba install -y -n base \
    -c conda-forge \
    -c bioconda \
    bwa=0.7.8 \
    samtools=1.23.1 \
    procps-ng \
    && micromamba clean -a -y


ENV PATH="/opt/conda/bin:$PATH"

# docker build \
#   -t local/bwa_samtools:0.1.0 \
#   -f containers/helpers/bwa_samtools.Dockerfile \
#   .