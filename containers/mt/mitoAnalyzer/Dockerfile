FROM ubuntu:22.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update && apt-get install -y \
    build-essential \
    g++ \
    gcc \
    make \
    git \
    wget \
    unzip \
    perl \
    samtools \
    zlib1g-dev \
    libbz2-dev \
    liblzma-dev \
    libcurl4-openssl-dev \
    ca-certificates \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt

# Download mitoanalyzer
RUN git clone https://github.com/HSGU-NIA/mitoAnalyzer.git /opt/mitoAnalyzer

WORKDIR /opt/mitoAnalyzer


# Prepare expected structure
RUN mkdir -p fastMitoCalc mitoCaller && \
    if [ -f fastMitoCalc.zip ]; then unzip fastMitoCalc.zip -d fastMitoCalc; fi && \
    if [ -f mitoCaller_noRef.zip ]; then unzip mitoCaller_noRef.zip -d mitoCaller; fi && \
    rm -rf images tutorials mitoCalc2.0.zip __MACOSX || true

    # Build fastMitoCalc BaseCoverage
WORKDIR /opt/mitoAnalyzer/fastMitoCalc
RUN g++ BaseCoverage.cpp -o BaseCoverage



# ---------------------------------------------
# --- Replace/fix libStatGen for mitoCaller ---
# ---------------------------------------------

WORKDIR /opt/mitoAnalyzer/mitoCaller

RUN rm -rf libStatGen && \
    git clone https://github.com/statgen/libStatGen.git libStatGen && \
    grep -Rl "Werror" libStatGen | xargs -r sed -i 's/-Werror//g' && \
    sed -i 's|^COMPFLAGS =.*|& -Wno-error=deprecated -Wno-error=overloaded-virtual -Wno-error=uninitialized|' libStatGen/Makefiles/Makefile.include

# Build libStatGen
WORKDIR /opt/mitoAnalyzer/mitoCaller/libStatGen
RUN make clean || true && \
    make CXXFLAGS="-std=gnu++11" CFLAGS="-O4 -pipe -Wall"

# Build mitoCaller
WORKDIR /opt/mitoAnalyzer/mitoCaller/mitoCaller
RUN make clean || true && \
    make CXXFLAGS="-std=gnu++11" CFLAGS="-O4 -pipe -Wall"

ENV PATH="/opt/mitoAnalyzer/fastMitoCalc:/opt/mitoAnalyzer/mitoCaller/mitoCaller/bin:${PATH}"

WORKDIR /data


# docker build -t local/mitoanalyzer:0.1.0 -f containers/mt/mitoAnalyzer/Dockerfile .

# check:
# docker run --rm local/mitoanalyzer:0.1.0 bash -lc 'ls -lh /opt/mitoAnalyzer/fastMitoCalc/BaseCoverage ls -lh /opt/mitoAnalyzer/mitoCaller/mitoCaller/bin/mitoCaller /opt/mitoAnalyzer/mitoCaller/mitoCaller/bin/mitoCaller --help | head'