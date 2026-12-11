version 1.1

import "../../../modules/1.1/pb-minimap2/pb-minimap2.wdl" as pb_minimap2_mod
import "../../../modules/1.1/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_minimap2 {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "End-to-end long-read alignment pipeline using NVIDIA Clara Parabricks GPU-accelerated minimap2 with optional automatic reference FASTA indexing via samtools faidx and optional pre-built minimap2 index support"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.1/pb-minimap2/pb-minimap2.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted BAM or CRAM file",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file",
      bqsr_table: "Optional Base Quality Score Recalibration (BQSR) report table generated when known_sites are provided"
    }
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "Optional pre-built FASTA index (.fai) file; generated automatically via samtools faidx if omitted"
    minimap2_index: "Optional pre-built minimap2 minimizer index (.mmi) file to reduce indexing time"
    reads_fq: "Optional input FASTQ file (.fastq or .fastq.gz) for alignment (provide either reads_fq or reads_bam)"
    reads_bam: "Optional input BAM or CRAM file for alignment (provide either reads_fq or reads_bam)"
    interval_file: "Optional array of interval files restricting BQSR regions"
    known_sites: "Optional array of known variant sites VCF/VCF.GZ files for Base Quality Score Recalibration (BQSR)"
    output_fmt: "Output alignment format: 'bam' or 'cram'"
    output_prefix: "Prefix for output filenames"
    extra_args: "Optional array of additional command-line arguments passed to pbrun minimap2 (e.g., --preset map-hifi)"
    cpu_cores: "Number of CPU cores allocated for minimap2"
    memory_gb: "Memory allocated for minimap2 in GB"
    num_gpus: "Number of GPUs allocated for minimap2 and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for minimap2"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File reference_fasta
    File? reference_fasta_fai
    File? minimap2_index
    File? reads_fq
    File? reads_bam
    Array[File]? interval_file
    Array[File]? known_sites
    String output_fmt = "bam"
    String output_prefix
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  if (!defined(reference_fasta_fai)) {
    call samtools_faidx_mod.samtools_faidx {
      input:
        reference_fasta = reference_fasta
    }
  }

  File resolved_reference_fasta_fai = select_first([reference_fasta_fai, samtools_faidx.fasta_fai])

  call pb_minimap2_mod.minimap2 {
    input:
      reference_fasta = reference_fasta,
      reference_fasta_fai = resolved_reference_fasta_fai,
      minimap2_index = minimap2_index,
      reads_fq = reads_fq,
      reads_bam = reads_bam,
      interval_file = interval_file,
      known_sites = known_sites,
      output_fmt = output_fmt,
      output_prefix = output_prefix,
      extra_args = extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = docker_image
  }

  output {
    File bam = minimap2.bam
    File bai = minimap2.bai
    File? bqsr_table = minimap2.bqsr_table
  }
}
