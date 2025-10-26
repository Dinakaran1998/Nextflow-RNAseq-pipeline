

# 🧬 RNA-seq  Pipeline (Nextflow + STAR + featureCounts + AWS Batch + EFS)

A **Nextflow-based RNA-seq workflow** for aligning reads with **STAR** and quantifying gene expression with **featureCounts**, fully containerized and running on **AWS Batch** with **EFS-mounted STAR index**.

---

## 📖 Overview

This pipeline:

1. Aligns paired-end or single-end RNA-seq reads to **GRCh38** using **STAR**.
2. Generates **sorted BAM** files and BAM indices.
3. Counts reads per gene using **featureCounts**.
4. Supports **AWS Batch** execution with **EFS-mounted genome indices**.
5. Fully containerized with **custom STAR and Subread images** including **AWS CLI**.

---

## 🔹 Key Components

| Component     | Container / Version   | Notes                                                    |
| ------------- | --------------------- | -------------------------------------------------------- |
| STAR          | Custom STAR image     | Includes AWS CLI, samtools, libz dependencies            |
| featureCounts | Custom Subread image  | Includes AWS CLI, samtools                               |
| AWS Batch     | Managed EC2           | Mounts EFS for genome indices                            |
| EFS           | NFS-based file system | Stores STAR genome index accessible to all compute nodes |

---

## ⚙️ Prerequisites

1. AWS CLI configured: `aws configure`
2. Nextflow installed: `nextflow -version`
3. Pipeline files ready: `main.nf`, `rna.config`
4. S3 bucket for **inputs, outputs, workdir**
5. **VPC** with subnets & security groups
6. EC2 **key pair** (for optional debugging)

---

## 1️⃣ Prepare Reference Files

Download GRCh38 genome and GTF:

```bash
wget ftp://ftp.ensembl.org/pub/release-108/fasta/homo_sapiens/dna/Homo_sapiens.GRCh38.dna.primary_assembly.fa.gz
wget ftp://ftp.ensembl.org/pub/release-108/gtf/homo_sapiens/Homo_sapiens.GRCh38.108.gtf.gz

gunzip Homo_sapiens.GRCh38.dna.primary_assembly.fa.gz
gunzip Homo_sapiens.GRCh38.108.gtf.gz
```

---

## 2️⃣ Generate STAR Genome Index

```bash
mkdir -p /refs/star_index

STAR --runThreadN 8 \
     --runMode genomeGenerate \
     --genomeDir /refs/star_index \
     --genomeFastaFiles Homo_sapiens.GRCh38.dna.primary_assembly.fa \
     --sjdbGTFfile Homo_sapiens.GRCh38.108.gtf \
     --sjdbOverhang 99
```

> Adjust `--sjdbOverhang` to `read_length - 1`.

Upload index to EFS:

```bash
sudo mount -t efs fs-0ff9eb0110afda57f:/ /mnt/efs
aws s3 cp s3://your-bucket/star_index/ /mnt/efs/ --recursive
```

---

## 3️⃣ Multi-Stage Docker Images

**Problem**: Public STAR/Subread images lack **AWS CLI** and some libraries.

**Solution**: Multi-stage Docker build.

### STAR Image (`star/Dockerfile`)

```dockerfile
# Stage 1: Samtools helper
FROM quay.io/biocontainers/samtools:1.22.1--h96c455f_0 AS samtools_stage

# Stage 2: STAR base
FROM quay.io/biocontainers/star:2.7.11b--h5ca1c30_7

# Copy samtools binary & libs
COPY --from=samtools_stage /usr/local/bin/samtools /usr/local/bin/samtools
COPY --from=samtools_stage /usr/local/lib/ /usr/local/lib/

# Install libz manually
RUN wget http://archive.ubuntu.com/ubuntu/pool/main/z/zlib/zlib1g_1.2.11.dfsg-2ubuntu1.5_amd64.deb && \
    ar x zlib1g_1.2.11.dfsg-2ubuntu1.5_amd64.deb && \
    tar -xf data.tar.xz && cp -r lib/x86_64-linux-gnu/* /lib/ && \
    rm -rf *.deb *.tar.xz control.tar.gz debian-binary

# Install AWS CLI v2
RUN wget "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -O awscliv2.zip && \
    unzip awscliv2.zip && ./aws/install && rm -rf awscliv2.zip aws/

# Verify AWS CLI
RUN aws --version
```

### Subread Image (`subread/Dockerfile`)

Same logic: start from `quay.io/biocontainers/subread`, copy samtools, install libz + AWS CLI.

---

## 4️⃣ AWS Batch Profile (`rna.config`)

```groovy
profiles {
    awsbatch {
        process.executor = 'awsbatch'
        process.queue    = 'nextflow8'

        process.cpus    = 8
        process.memory  = '100.GB'
        process.time    = '4h'
        process.stageInMode = 'skip'
        process.stageOutMode = 'copy'

        workDir = 's3://aws-batch-input-bioinformatics/transcriptomics/work'

        params.reads     = "s3://aws-batch-input-bioinformatics/transcriptomics/data/*_{1,2}.fastq.gz"
        params.starIndex = "/mnt/efs/star_index"
        params.gtf       = "s3://aws-batch-input-bioinformatics/transcriptomics/Homo_sapiens.GRCh38.108.gtf"
        params.outdir    = "s3://aws-batch-input-bioinformatics/transcriptomics/results/"

        aws.region = 'us-east-1'
        aws.batch.volumes = ['/mnt/efs:/mnt/efs:rw']
    }
}
```

> **Important**: Ensure **Nextflow cpus ≤ EC2 instance vCPUs**; otherwise jobs remain pending.

---

## 5️⃣ Nextflow Pipeline (`main.nf`)

* **STAR_ALIGN**: aligns reads → sorted BAM
* **FEATURE_COUNTS**: counts reads using Subread
* Handles paired-end or single-end automatically
* Outputs: `results/counts/<sample>_gene_counts.txt`

---

## 6️⃣ Run Pipeline

```bash
nextflow run main.nf -profile awsbatch -c rna.config -resume
```

---

## 7️⃣ Troubleshooting

| Error                     | Cause                     | Fix                                                 |
| ------------------------- | ------------------------- | --------------------------------------------------- |
| `aws: command not found`  | Container lacks AWS CLI   | Use multi-stage Docker image with AWS CLI installed |
| `No space left on device` | Instance storage full     | Use EFS or bigger instance                          |
| `Job Pending`             | Nextflow cpus > EC2 vCPUs | Match process cpus to instance type                 |
| `Can't stage files`       | EFS not mounted           | Check launch template user data for MIME script     |

---

## 8️⃣ References

* [Nextflow Documentation](https://www.nextflow.io/docs/latest/index.html)
* [STAR Manual](https://github.com/alexdobin/STAR)
* [featureCounts Manual](http://bioinf.wehi.edu.au/featureCounts/)
* [AWS Batch + EFS Guide](https://docs.aws.amazon.com/batch/latest/userguide/efs-volumes.html)


---

## 📘 Key Learnings & Best Practices: Nextflow + AWS Batch + EFS

### 1️⃣ Container Isolation Matters

* **Nextflow processes run inside containers**, completely isolated from the host.
* Commands like `STAR` may not require AWS, but **Nextflow stages files to/from S3**, which does require `aws` CLI inside the container.
* Minimal containers (e.g., BusyBox-based or minimal Debian) often **lack basic utilities** (`wget`, `curl`) or AWS CLI.
* ✅ **Solution:** Use **multi-stage Docker builds** to install only what you need in the final runtime image.

---

### 2️⃣ Multi-Stage Docker Builds

* Allows using one image for **building/downloading dependencies** and another for the **final runtime**.
* Only essential binaries and libraries are copied, keeping the image **small, secure, and clean**.
* Example:

  1. Stage 1: Ubuntu → download AWS CLI, samtools, or zlib.
  2. Stage 2: STAR container → copy only binaries and libs from stage 1.

---

### 3️⃣ CPU Settings in Nextflow vs AWS Batch

| Setting                       | Description                                                 |
| ----------------------------- | ----------------------------------------------------------- |
| **Compute environment vCPUs** | Max CPUs available per instance (e.g., m5.xlarge → 4 vCPUs) |
| **Nextflow process cpus**     | Number of CPUs requested per job (`process { cpus = 8 }`)   |

**Important rules:**

* `Nextflow cpus ≤ EC2 vCPUs` ✅ → Job runs normally.
* `Nextflow cpus > EC2 vCPUs` ❌ → Job remains PENDING indefinitely.
* Mismatch can **cause jobs to get stuck in Runnable/Pending**.

**Tips:**

1. Match **Nextflow CPU request** with **instance vCPUs**.
2. Increase instance size if you need more CPUs (e.g., `m5.2xlarge` for 8 vCPUs).
3. Use smaller CPU requests if scaling is limited.

---

### 4️⃣ EFS Mount & File Access

* **EFS allows multiple AWS Batch nodes** to share large files (e.g., STAR genome index).
* Ensure proper **launch template with user-data script** to mount EFS automatically.
* Verify access inside the container:

```bash
ls -la /mnt/efs/star_index/genomeParameters.txt
```

* Prevents common issues like **“Can't stage file /mnt/efs”**.

---

### 5️⃣ General Tips for AWS Batch + Nextflow

* Use **S3 for inputs/outputs** and **EFS for large reference files**.
* Include **AWS CLI** in all containers that stage files from S3.
* Minimal images may lack required libraries → **multi-stage builds are essential**.
* Always monitor **CPU & memory requests** to avoid pending jobs.

---
