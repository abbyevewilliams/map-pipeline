
# Run mapdamage2

rule mapdamage2:
    input:
        ref=config["reference_genome"],
        bam="results/dedup/{sample}.bam",
    output:
        log="results/mapdamage/{sample}/Runtime_log.txt",  # output folder is infered from this file, so it needs to be the same folder for all output files
        GtoA3p="results/mapdamage/{sample}/3pGtoA_freq.txt",
        CtoT5p="results/mapdamage/{sample}/5pCtoT_freq.txt",
        dnacomp="results/mapdamage/{sample}/dnacomp.txt",
        frag_misincorp="results/mapdamage/{sample}/Fragmisincorporation_plot.pdf",
        len="results/mapdamage/{sample}/Length_plot.pdf",
        lg_dist="results/mapdamage/{sample}/lgdistribution.txt",
        misincorp="results/mapdamage/{sample}/misincorporation.txt",
        rescaled_bam="results/mapdamage/{sample}/{sample}.rescaled.bam"
    log:
        "results/logs/mapdamage/{sample}.log"
    params:
        extra="--rescale"
    wrapper:
        "v9.19.4/bio/mapdamage2"

# Index rescaled bam file
rule samtools_index_rescaled:
    input:
        "results/mapdamage/{sample}/{sample}.rescaled.bam"
    output:
        "results/mapdamage/{sample}/{sample}.rescaled.bam.bai"
    log:
        "results/logs/samtools_index_rescaled/{sample}.log"
    wrapper:
        "v9.19.5/bio/samtools/index"