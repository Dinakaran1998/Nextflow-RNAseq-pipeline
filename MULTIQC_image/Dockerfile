# --------------------------
# Base image
# --------------------------
FROM python:3.11-slim

# --------------------------
# Set environment
# --------------------------
ENV DEBIAN_FRONTEND=noninteractive
ENV PATH="/usr/local/bin:${PATH}"

# --------------------------
# Install system dependencies
# --------------------------
RUN apt-get update && \
    apt-get install -y wget unzip curl build-essential && \
    rm -rf /var/lib/apt/lists/*

# --------------------------
# Install AWS CLI v2
# --------------------------
RUN wget "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -O /tmp/awscliv2.zip && \
    unzip /tmp/awscliv2.zip -d /tmp && \
    /tmp/aws/install && \
    rm -rf /tmp/aws /tmp/awscliv2.zip

# --------------------------
# Install MultiQC via pip
# --------------------------
RUN pip install --no-cache-dir multiqc

# --------------------------
# Verify installations
# --------------------------
RUN multiqc --version && aws --version

# --------------------------
# Set workdir
# --------------------------
WORKDIR /data

# Default entry
ENTRYPOINT ["multiqc"]
