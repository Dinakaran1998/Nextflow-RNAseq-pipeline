# --------------------------
# Stage 1: Get Samtools binary
# --------------------------
#The first stage must be named: AS samtools_stage
#Then the second stage can reference it via:
#COPY --from=samtools_stage /usr/local/bin/samtools /usr/local/bin/samtools
#Now Docker knows that samtools_stage is the previous stage and will copy the binary.

FROM quay.io/biocontainers/samtools:1.22.1--h96c455f_0 AS samtools_stage

# --------------------------
# Stage 2: Base STAR container
# --------------------------
FROM quay.io/biocontainers/star:2.7.11b--h5ca1c30_7

# --------------------------
# 1. Copy Samtools from stage 1
# --------------------------
COPY --from=samtools_stage /usr/local/bin/samtools /usr/local/bin/samtools

# First, download and install libz manually
RUN wget http://archive.ubuntu.com/ubuntu/pool/main/z/zlib/zlib1g_1.2.11.dfsg-2ubuntu1.5_amd64.deb && \
    ar x zlib1g_1.2.11.dfsg-2ubuntu1.5_amd64.deb && \
    tar -xf data.tar.xz && \
    cp -r lib/x86_64-linux-gnu/* /lib/ && \
    rm -rf zlib1g_1.2.11.dfsg-2ubuntu1.5_amd64.deb data.tar.xz control.tar.gz debian-binary

# Now install AWS CLI
RUN wget "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -O "awscliv2.zip" && \
    unzip awscliv2.zip && \
    ./aws/install && \
    rm -rf awscliv2.zip aws/

# Verify AWS CLI works
RUN aws --version