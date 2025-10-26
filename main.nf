#!/usr/bin/env nextflow
nextflow.enable.dsl=2

params.cpus = 8
params.mem  = "100.GB"

read_pairs_ch = Channel.fromFilePairs(params.reads)
star_index_ch = Channel.value(file(params.starIndex))
gtf_ch        = Channel.value(file(params.gtf))

process STAR_ALIGN {
    tag { sample_id }
    cpus params.cpus
    memory params.mem
    container '539323004046.dkr.ecr.us-east-1.amazonaws.com/star:latest'

    input:
    tuple val(sample_id), path(reads)
    val starIndex

    output:
    tuple val(sample_id), path("${sample_id}.sorted.bam"), path("${sample_id}.sorted.bam.bai")

    script:
    """
    # Test EFS access
    echo "Testing EFS access..."
    ls -la /mnt/efs/star_index/genomeParameters.txt
    
    STAR --runThreadN ${task.cpus} \
         --genomeDir /mnt/efs/star_index \
         --readFilesIn ${reads.join(' ')} \
         --readFilesCommand zcat \
         --outSAMtype BAM SortedByCoordinate \
         --quantMode GeneCounts \
         --outFileNamePrefix ${sample_id}.

    mv ${sample_id}.Aligned.sortedByCoord.out.bam ${sample_id}.sorted.bam
    samtools index ${sample_id}.sorted.bam
    """
}


process FEATURE_COUNTS {
    container '539323004046.dkr.ecr.us-east-1.amazonaws.com/subread:latest'
    cpus 4
    memory "8.GB"
    publishDir "${params.outdir}/counts", mode: 'copy'

    input:
    tuple val(sample_id), path(bam), path(bai)
    path gtf

    output:
    path "${sample_id}_gene_counts.txt"

    script:
    """
    # Detect if BAM is paired-end
    paired_count=\$(samtools view -c -f 1 ${bam})
    
    if [ \$paired_count -gt 0 ]; then
        echo "Paired-end BAM detected"
        featureCounts -T ${task.cpus} -p --countReadPairs -a ${gtf} -o ${sample_id}_gene_counts.txt ${bam}
    else
        echo "Single-end BAM detected"
        featureCounts -T ${task.cpus} -a ${gtf} -o ${sample_id}_gene_counts.txt ${bam}
    fi
    """
}


workflow {
    star_out_ch = STAR_ALIGN(read_pairs_ch, star_index_ch)
    counts_ch   = FEATURE_COUNTS(star_out_ch, gtf_ch)
}


