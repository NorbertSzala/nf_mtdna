FROM mambaorg/micromamba:1.5.8

USER root

ENV DEBIAN_FRONTEND=noninteractive
ENV MAMBA_DOCKERFILE_ACTIVATE=1
ENV PATH=/opt/conda/bin:${PATH}

RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    gcc \
    g++ \
    make \
    git \
    wget \
    unzip \
    curl \
    ca-certificates \
    perl \
    procps \
    && update-ca-certificates \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*


# Install MitoSAlt dependencies.
RUN micromamba install -y -n base \
    -c conda-forge \
    -c bioconda \
    python=3.10 \
    samtools \
    bedtools \
    hisat2 \
    last \
    sambamba \
    ucsc-bedgraphtobigwig \
    ucsc-fatotwobit \
    ucsc-fasize \
    ucsc-fasomerecords \
    bbmap \
    r-base=4.3.3 \
    r-plotrix \
    r-rcolorbrewer \
    bioconductor-biostrings \
    perl \
    zlib \
    && micromamba clean --all --yes

WORKDIR /opt/

#NOTE: This command does not work due to SSL permissions
# download and unpack mitosalt
# RUN curl -k -L --fail \
#         -o /opt/mitosalt.zip \
#         https://sourceforge.net/projects/mitosalt/files/MitoSAlt_1.1.1.zip/download \
#     && unzip /opt/mitosalt.zip -d /opt \
#     && rm /opt/mitosalt.zip

# Download manually on your local computer and place into: nf_mtdna/tools
COPY assets/mitosalt/mitosalt.zip /opt

RUN unzip /opt/mitosalt.zip -d  /opt \
    && rm /opt/mitosalt.zip

# MitoSAlt expects this directory structure.
WORKDIR /opt/MitoSAlt_1.1.1/

RUN mkdir -p bam bin bw genome indel log plot tab

# MitoSAlt expects "lastsp", while modern LAST provides "last-split".
RUN ln -sf /opt/conda/bin/last-split /opt/conda/bin/lastsp


# # Install old R packages into MitoSAlt-local bin directory,
# RUN wget -O plotrix_3.7-3.tar.gz \
#         https://cran.r-project.org/src/contrib/Archive/plotrix/plotrix_3.7-3.tar.gz \
#     && wget -O RColorBrewer_1.0-5.tar.gz \
#         https://cran.r-project.org/src/contrib/Archive/RColorBrewer/RColorBrewer_1.0-5.tar.gz \
#     && mkdir -p /opt/MitoSAlt_1.1.1/bin/Rlibs \
#     && R CMD INSTALL -l /opt/MitoSAlt_1.1.1/bin/Rlibs plotrix_3.7-3.tar.gz \
#     && R CMD INSTALL -l /opt/MitoSAlt_1.1.1/bin/Rlibs RColorBrewer_1.0-5.tar.gz \
#     && rm plotrix_3.7-3.tar.gz RColorBrewer_1.0-5.tar.gz

# Make R find the local packages by default.
# ENV R_LIBS=/opt/MitoSAlt_1.1.1/bin/Rlibs:/opt/conda/lib/R/library

RUN chmod +x /opt/MitoSAlt_1.1.1/MitoSAlt1.1.1.pl \
    && chmod +x /opt/MitoSAlt_1.1.1/MitoSAlt_SE1.1.1.pl \
    && ln -sf /opt/MitoSAlt_1.1.1/MitoSAlt1.1.1.pl /usr/local/bin/MitoSAlt.pl \
    && ln -sf /opt/MitoSAlt_1.1.1/MitoSAlt_SE1.1.1.pl /usr/local/bin/MitoSAlt_SE.pl

# Basic sanity checks.
RUN which samtools \
    && which bedtools \
    && which hisat2 \
    && which hisat2-build \
    && which lastal \
    && which lastdb \
    && which lastsp \
    && which maf-convert \
    && which sambamba \
    && which bedGraphToBigWig \
    && which faSize \
    && which faSomeRecords \
    && which reformat.sh \
    && which perl \
    && which R \
    && test -s /opt/MitoSAlt_1.1.1/MitoSAlt1.1.1.pl \
    && test -s /opt/MitoSAlt_1.1.1/delplot.R \
    && Rscript -e 'library(plotrix); library(RColorBrewer); library(Biostrings); cat("R packages OK\n")'
WORKDIR /data

CMD ["bash"]