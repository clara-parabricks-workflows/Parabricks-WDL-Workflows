## NVIDIA Clara Parabricks WDL 1.2 pipeline for GPU-accelerated bisulfite
## sequencing (methylation) alignment (`pbrun fq2bam_meth`) with automatic
## FASTA and bwa-meth index generation when omitted.

version 1.2

import "../../../modules/1.2/bwameth-index/bwameth-index.wdl" as bwameth_index_mod
import "../../../modules/1.2/pb-fq2bam-meth/pb-fq2bam-meth.wdl" as pb_fq2bam_meth_mod
import "../../../modules/1.2/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_fq2bam_meth {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "End-to-end NVIDIA Clara Parabricks fq2bam_meth pipeline (WDL 1.2) that conditionally builds missing reference FASTA (.fai) and bwa-meth index files before running GPU-accelerated bisulfite sequencing alignment, sorting, duplicate marking, and optional methylation metrics or BQSR."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.2/pb-fq2bam-meth/pb-fq2bam-meth.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted methylation-aware BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      meth_metrics_file: "Optional methylation metrics file generated when meth_metrics is true.",
      bqsr_table: "Optional Base Quality Score Recalibration (BQSR) report table generated when known_sites are provided.",
      built_fasta_fai: "FASTA index (.fai) file generated when reference_fasta_fai was omitted.",
      built_bwameth_index_tar: "bwa-meth index tarball generated when no pre-built bwa-meth index (bwameth_index_dir, bwameth_index_files, or bwameth_index_tar) was provided."
    }
  }

  parameter_meta {
    reads: "Array of BS-Seq FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)."
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Optional pre-built reference genome FASTA index (.fai) file; automatically built with samtools faidx if omitted."
    bwameth_index_tar: "Optional pre-built tarball containing bwa-meth index files (.bwameth.c2t and .bwameth.c2t.{amb,ann,bwt,pac,sa}); automatically built with bwameth-index if no pre-built bwa-meth index is provided."
    bwameth_index_files: "Optional array of pre-built local bwa-meth index files (.bwameth.c2t and .bwameth.c2t.{amb,ann,bwt,pac,sa}); avoids tarball extraction and takes precedence over bwameth_index_tar."
    bwameth_index_dir: "Optional directory containing pre-built local bwa-meth index files (.bwameth.c2t and .bwameth.c2t.{amb,ann,bwt,pac,sa}); avoids tarball extraction and takes precedence over bwameth_index_files and bwameth_index_tar."
    interval_file: "Optional array of interval files (.bed, .interval_list, .intervals, .list, .picard) restricting BQSR regions."
    known_sites: "Optional array of known variant sites VCF/VCF.GZ files for Base Quality Score Recalibration (BQSR)."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    single_ended: "Set to true if input reads are single-ended (default: false)."
    meth_metrics: "Set to true to output methylation metrics via --out-meth-metrics (default: false)."
    output_prefix: "Prefix for output filenames."
    extra_args: "Optional array of additional command-line arguments passed to pbrun fq2bam_meth."
    cpu_cores: "Number of CPU cores allocated for the Parabricks fq2bam_meth task (default: 8)."
    memory_gb: "Memory allocated for the Parabricks fq2bam_meth task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
    bwameth_index_cpu_cores: "Number of CPU cores allocated for conditional bwa-meth index generation (default: 4)."
    bwameth_index_memory_gb: "Memory in GB allocated for conditional bwa-meth index generation (default: 8)."
    faidx_cpu_cores: "Number of CPU cores allocated for conditional samtools faidx indexing (default: 2)."
    faidx_memory_gb: "Memory in GB allocated for conditional samtools faidx indexing (default: 4)."
  }

  input {
    Array[File] reads
    File reference_fasta
    File? reference_fasta_fai
    File? bwameth_index_tar
    Array[File]? bwameth_index_files
    Directory? bwameth_index_dir
    Array[File]? interval_file
    Array[File]? known_sites
    String output_fmt = "bam"
    Boolean single_ended = false
    Boolean meth_metrics = false
    String output_prefix
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
    Int bwameth_index_cpu_cores = 4
    Int bwameth_index_memory_gb = 8
    Int faidx_cpu_cores = 2
    Int faidx_memory_gb = 4
  }

  Array[File] bwameth_index_file_list = select_first([bwameth_index_files, []])
  Boolean has_prebuilt_bwameth_index = defined(bwameth_index_dir) || length(bwameth_index_file_list) > 0 || defined(bwameth_index_tar)

  if (!defined(reference_fasta_fai)) {
    call samtools_faidx_mod.samtools_faidx {
      reference_fasta = reference_fasta,
      cpu_cores = faidx_cpu_cores,
      memory_gb = faidx_memory_gb
    }
  }

  if (!has_prebuilt_bwameth_index) {
    call bwameth_index_mod.bwameth_index {
      reference_fasta = reference_fasta,
      cpu_cores = bwameth_index_cpu_cores,
      memory_gb = bwameth_index_memory_gb
    }
  }

  File resolved_fasta_fai = select_first([reference_fasta_fai, samtools_faidx.fasta_fai])
  File? resolved_bwameth_index_tar = if defined(bwameth_index_tar) then bwameth_index_tar else bwameth_index.bwameth_index_tar

  call pb_fq2bam_meth_mod.fq2bam_meth {
    reads = reads,
    reference_fasta = reference_fasta,
    reference_fasta_fai = resolved_fasta_fai,
    bwameth_index_tar = resolved_bwameth_index_tar,
    bwameth_index_files = bwameth_index_files,
    bwameth_index_dir = bwameth_index_dir,
    interval_file = interval_file,
    known_sites = known_sites,
    output_fmt = output_fmt,
    single_ended = single_ended,
    meth_metrics = meth_metrics,
    output_prefix = output_prefix,
    extra_args = extra_args,
    cpu_cores = cpu_cores,
    memory_gb = memory_gb,
    num_gpus = num_gpus,
    gpu_enabled = gpu_enabled,
    docker_image = docker_image
  }

  output {
    File bam = fq2bam_meth.bam
    File bai = fq2bam_meth.bai
    File? meth_metrics_file = fq2bam_meth.meth_metrics_file
    File? bqsr_table = fq2bam_meth.bqsr_table
    File? built_fasta_fai = samtools_faidx.fasta_fai
    File? built_bwameth_index_tar = bwameth_index.bwameth_index_tar
  }
}
