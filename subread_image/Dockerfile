FROM quay.io/biocontainers/samtools:1.22.1--h96c455f_0 AS samtools_stage

# --------------------------
# Stage 2: Base STAR container
# --------------------------
FROM quay.io/biocontainers/subread:2.1.1--h577a1d6_0

# --------------------------
# 1. Copy Samtools from stage 1
# --------------------------
COPY --from=samtools_stage /usr/local/bin/samtools /usr/local/bin/samtools

# Copy the entire lib directory to ensure all dependencies are included
COPY --from=samtools_stage /usr/local/lib/ /usr/local/lib/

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