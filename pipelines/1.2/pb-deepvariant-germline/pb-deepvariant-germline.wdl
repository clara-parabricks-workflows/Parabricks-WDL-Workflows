## NVIDIA Clara Parabricks WDL 1.2 pipeline for GPU-accelerated end-to-end
## germline variant calling (BWA-MEM + GATK preprocessing + DeepVariant) using
## `pbrun deepvariant_germline` with automatic FASTA and BWA index generation
## when omitted.

version 1.2

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-bwa/ww-bwa.wdl" as ww_bwa
import "../../../modules/1.2/pb-deepvariant-germline/pb-deepvariant-germline.wdl" as pb_deepvariant_germline_mod
import "../../../modules/1.2/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_deepvariant_germline {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "End-to-end NVIDIA Clara Parabricks deepvariant_germline pipeline (WDL 1.2) that conditionally builds missing reference FASTA (.fai) and BWA index files before running GPU-accelerated BWA-MEM alignment, duplicate marking, optional BQSR, and DeepVariant germline variant calling."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.2/pb-deepvariant-germline/pb-deepvariant-germline.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted, duplicate-marked BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      vcf: "Output germline variant calls in VCF (.vcf.gz) or gVCF (.g.vcf.gz) format.",
      bqsr_table: "Optional Base Quality Score Recalibration (BQSR) report table generated when known_sites are provided.",
      duplicate_metrics_file: "Optional duplicate metrics file generated when duplicate_metrics is true.",
      qc_metrics_dir: "Optional QC metrics directory generated via pbrun collectmultiplemetrics when qc_metrics is true.",
      built_fasta_fai: "FASTA index (.fai) file generated when reference_fasta_fai was omitted.",
      built_bwa_index_tar: "BWA index tarball generated when no pre-built BWA index (bwa_index_dir, bwa_index_files, or bwa_index_tar) was provided."
    }
  }

  parameter_meta {
    reads: "Array of FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)."
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Optional pre-built reference genome FASTA index (.fai) file; automatically built with samtools faidx if omitted."
    bwa_index_tar: "Optional pre-built tarball containing BWA index files (.amb, .ann, .bwt, .pac, .sa); automatically built with WILDS ww-bwa if no pre-built BWA index is provided."
    bwa_index_files: "Optional array of pre-built local BWA index files (.amb, .ann, .bwt, .pac, .sa); avoids tarball extraction and takes precedence over bwa_index_tar."
    bwa_index_dir: "Optional directory containing pre-built local BWA index files (.amb, .ann, .bwt, .pac, .sa); avoids tarball extraction and takes precedence over bwa_index_files and bwa_index_tar."
    known_sites: "Optional array of known variant sites VCF/VCF.GZ files for Base Quality Score Recalibration (BQSR)."
    interval_file: "Optional array of interval files (.bed, .interval_list, .intervals, .list, .picard) restricting analysis regions."
    qc_metrics: "Set to true to run pbrun collectmultiplemetrics on the output BAM and output the QC metrics directory (default: false)."
    duplicate_metrics: "Set to true to output duplicate marking metrics (default: false)."
    gvcf: "Set to true to generate gVCF output (.g.vcf.gz) with --gvcf instead of VCF (.vcf.gz) (default: false)."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    single_ended: "Set to true if input reads are single-ended (default: false)."
    output_prefix: "Prefix for output filenames."
    extra_args: "Optional array of additional command-line arguments passed to pbrun deepvariant_germline."
    cpu_cores: "Number of CPU cores allocated for the Parabricks deepvariant_germline task (default: 8)."
    memory_gb: "Memory allocated for the Parabricks deepvariant_germline task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
    bwa_index_cpu_cores: "Number of CPU cores allocated for conditional BWA index generation (default: 8)."
    bwa_index_memory_gb: "Memory in GB allocated for conditional BWA index generation (default: 32)."
    faidx_cpu_cores: "Number of CPU cores allocated for conditional samtools faidx indexing (default: 2)."
    faidx_memory_gb: "Memory in GB allocated for conditional samtools faidx indexing (default: 4)."
  }

  input {
    Array[File] reads
    File reference_fasta
    File? reference_fasta_fai
    File? bwa_index_tar
    Array[File]? bwa_index_files
    Directory? bwa_index_dir
    Array[File]? known_sites
    Array[File]? interval_file
    Boolean qc_metrics = false
    Boolean duplicate_metrics = false
    Boolean gvcf = false
    String output_fmt = "bam"
    Boolean single_ended = false
    String output_prefix
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
    Int bwa_index_cpu_cores = 8
    Int bwa_index_memory_gb = 32
    Int faidx_cpu_cores = 2
    Int faidx_memory_gb = 4
  }

  Array[File] bwa_index_file_list = select_first([bwa_index_files, []])
  Boolean has_prebuilt_bwa_index = defined(bwa_index_dir) || length(bwa_index_file_list) > 0 || defined(bwa_index_tar)

  if (!defined(reference_fasta_fai)) {
    call samtools_faidx_mod.samtools_faidx {
      reference_fasta = reference_fasta,
      cpu_cores = faidx_cpu_cores,
      memory_gb = faidx_memory_gb
    }
  }

  if (!has_prebuilt_bwa_index) {
    call ww_bwa.bwa_index {
      reference_fasta = reference_fasta,
      cpu_cores = bwa_index_cpu_cores,
      memory_gb = bwa_index_memory_gb
    }
  }

  File resolved_fasta_fai = select_first([reference_fasta_fai, samtools_faidx.fasta_fai])
  File? resolved_bwa_index_tar = if defined(bwa_index_tar) then bwa_index_tar else bwa_index.bwa_index_tar

  call pb_deepvariant_germline_mod.deepvariant_germline {
    reads = reads,
    reference_fasta = reference_fasta,
    reference_fasta_fai = resolved_fasta_fai,
    bwa_index_tar = resolved_bwa_index_tar,
    bwa_index_files = bwa_index_files,
    bwa_index_dir = bwa_index_dir,
    known_sites = known_sites,
    interval_file = interval_file,
    qc_metrics = qc_metrics,
    duplicate_metrics = duplicate_metrics,
    gvcf = gvcf,
    output_fmt = output_fmt,
    single_ended = single_ended,
    output_prefix = output_prefix,
    extra_args = extra_args,
    cpu_cores = cpu_cores,
    memory_gb = memory_gb,
    num_gpus = num_gpus,
    gpu_enabled = gpu_enabled,
    docker_image = docker_image
  }

  output {
    File bam = deepvariant_germline.bam
    File bai = deepvariant_germline.bai
    File vcf = deepvariant_germline.vcf
    File? bqsr_table = deepvariant_germline.bqsr_table
    File? duplicate_metrics_file = deepvariant_germline.duplicate_metrics_file
    Directory? qc_metrics_dir = deepvariant_germline.qc_metrics_dir
    File? built_fasta_fai = samtools_faidx.fasta_fai
    File? built_bwa_index_tar = bwa_index.bwa_index_tar
  }
}
