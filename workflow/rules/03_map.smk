# Get mapping method

BWA_MEM2 = config["bwa_method"]=="mem2"
BWA_ALN = config["bwa_method"]=="aln"

if not (BWA_MEM2 or BWA_ALN):
    raise ValueError(
            f"Expected either 'mem2' or 'aln'"
    )

# Index reference
if BWA_MEM2:
    rule bwa_index:
        input:
            ref=config["reference_genome"]
        output:
            multiext(config["reference_genome"], ".0123", ".amb", ".ann", ".bwt.2bit.64", ".pac")
        log:
            "results/logs/bwa_index/index.log"
        wrapper:
            "v7.2.0/bio/bwa-mem2/index"
if BWA_ALN:
    rule bwa_index_aln:
        input:
            ref=config["reference_genome"]
        output:
            idx=multiext(config["reference_genome"], ".amb", ".ann", ".bwt", ".pac", ".sa"),
        log:
            "results/logs/bwa_index_aln/{genome}.{alg}.log",
        wrapper:
            "v5.10.0/bio/bwa/index"

# Run mapping

if BWA_MEM2:
    # First deal with PE reads
    rule bwa_mem2_pe:
            input:
                reads=lambda wc: [
                    f"results/trimmed/{wc.sample}/{wc.flowcell}_{wc.lane}_1.fastq.gz",
                    f"results/trimmed/{wc.sample}/{wc.flowcell}_{wc.lane}_2.fastq.gz"
                    ] if TRIM_READS else [
                        get_fastq(wc.sample, wc.flowcell, wc.lane, "1"),
                        get_fastq(wc.sample, wc.flowcell, wc.lane, "2")
                    ],
                idx=multiext(config["reference_genome"], ".amb", ".ann", ".bwt.2bit.64", ".pac", ".0123")
            output:
                "results/mapped/{sample}/{flowcell}_{lane}_paired.bam"
            log:
                "results/logs/bwa_mem2_pe/{sample}/{flowcell}_{lane}.log"
            params:
                sort="samtools",
                extra=lambda wc: (
                    f"-R '@RG\\tID:{wc.sample}.{wc.flowcell}.{wc.lane}.PE"
                    f"\\tSM:{wc.sample}"
                    f"\\tPL:ILLUMINA"
                    f"\\tLB:{wc.sample}_lib1"
                    f"\\tPU:{wc.flowcell}.{wc.lane}'"
                )
            wrapper:
                "v9.19.5/bio/bwa-mem2/mem"
    # Now deal with any collapsed reads
    rule bwa_mem2_collapsed:
            input:
                reads=lambda wc: (f"results/trimmed/{wc.sample}/{wc.flowcell}_{wc.lane}_U.fastq.gz" 
                    if TRIM_READS else 
                    get_fastq(wc.sample, wc.flowcell, wc.lane, "U")),
                idx=multiext(config["reference_genome"], ".amb", ".ann", ".bwt.2bit.64", ".pac", ".0123")
            output:
                "results/mapped/{sample}/{flowcell}_{lane}_U.bam"
            log:
                "results/logs/bwa_mem2_collapsed/{sample}/{flowcell}_{lane}.log"
            params:
                sort="samtools",
                extra=lambda wc: (
                    f"-R '@RG\\tID:{wc.sample}.{wc.flowcell}.{wc.lane}.collapsed"
                    f"\\tSM:{wc.sample}"
                    f"\\tPL:ILLUMINA"
                    f"\\tLB:{wc.sample}_lib1"
                    f"\\tPU:{wc.flowcell}.{wc.lane}'"
                )
            wrapper:
                "v9.19.5/bio/bwa-mem2/mem"

if BWA_ALN:
    # Generate .sai files for individual reads (1, 2 or U)
    rule bwa_aln:
        input:
            fastq=lambda wc: (
                f"results/trimmed/{wc.sample}/{wc.flowcell}_{wc.lane}_{wc.read}.fastq.gz"
                if TRIM_READS else
                get_fastq(wc.sample, wc.flowcell, wc.lane, wc.read)
            ),
            idx=multiext(config["reference_genome"],
                         ".amb", ".ann", ".bwt", ".pac", ".sa")
        output:
            temp("results/sai/{sample}/{flowcell}_{lane}_{read}.sai")
        params:
            extra=config["bwa_aln"]["extra"]
        log:
            "results/logs/bwa_aln/{sample}/{flowcell}_{lane}_{read}.log"
        threads: 8
        wrapper:
            "v9.4.2/bio/bwa/aln"

    # Map collapsed reads
    rule bwa_samse:
        input:
            fastq=lambda wc: (
                f"results/trimmed/{wc.sample}/{wc.flowcell}_{wc.lane}_U.fastq.gz"
                if TRIM_READS else
                get_fastq(wc.sample, wc.flowcell, wc.lane, "U")
            ),
            sai="results/sai/{sample}/{flowcell}_{lane}_U.sai",
            idx=multiext(config["reference_genome"],
                         ".amb", ".ann", ".bwt", ".pac", ".sa")
        output:
            "results/mapped/{sample}/{flowcell}_{lane}_U.bam"
        params:
            sort="samtools",
            extra=lambda wc: (
                f"-r '@RG\\tID:{wc.sample}.{wc.flowcell}.{wc.lane}.collapsed"
                f"\\tSM:{wc.sample}"
                f"\\tPL:ILLUMINA"
                f"\\tLB:{wc.sample}_lib1"
                f"\\tPU:{wc.flowcell}.{wc.lane}'"
            )
        log:
            "results/logs/bwa_samse/{sample}/{flowcell}_{lane}.log"
        wrapper:
            "v9.19.5/bio/bwa/samse"

    # Map paired-end reads
    rule bwa_sampe:
        input:
            fastq=lambda wc: [
                f"results/trimmed/{wc.sample}/{wc.flowcell}_{wc.lane}_1.fastq.gz",
                f"results/trimmed/{wc.sample}/{wc.flowcell}_{wc.lane}_2.fastq.gz"
            ] if TRIM_READS else [
                get_fastq(wc.sample, wc.flowcell, wc.lane, "1"),
                get_fastq(wc.sample, wc.flowcell, wc.lane, "2")
            ],
            idx=multiext(config["reference_genome"],
                         ".amb", ".ann", ".bwt", ".pac", ".sa"),
            sai=[
                "results/sai/{sample}/{flowcell}_{lane}_1.sai",
                "results/sai/{sample}/{flowcell}_{lane}_2.sai"
            ]
        output:
            "results/mapped/{sample}/{flowcell}_{lane}_paired.bam"
        params:
            sort="samtools",
            extra=lambda wc: (
                f"-r '@RG\\tID:{wc.sample}.{wc.flowcell}.{wc.lane}.paired"
                f"\\tSM:{wc.sample}"
                f"\\tPL:ILLUMINA"
                f"\\tLB:{wc.sample}_lib1"
                f"\\tPU:{wc.flowcell}.{wc.lane}'"
            )
        log:
            "results/logs/bwa_sampe/{sample}/{flowcell}_{lane}.log"
        wrapper:
            "v9.19.5/bio/bwa/sampe"

# Helper function for finding all BAMs associated with a particular sample

def get_dedup_input(wc):

    rows = samples.loc[
        samples["sample_id"] == wc.sample
    ]

    bams = []

    for row in rows.itertuples():

        prefix = (
            f"results/mapped/{wc.sample}/{row.flowcell}_{row.lane}"
        )

        if row.read1 and row.read2:
            bams.append(f"{prefix}_paired.bam")

        if row.readU:
            bams.append(f"{prefix}_U.bam")

    return bams