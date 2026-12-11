## NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated PacBio HiFi
## long-read germline alignment and variant calling (`pbrun pacbio_germline`)
## with automatic FASTA index generation when omitted.

version 1.1

import "../../../modules/1.1/pb-pacbio-germline/pb-pacbio-germline.wdl" as pb_pacbio_germline_mod
import "../../../modules/1.1/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_pacbio_germline {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "End-to-end NVIDIA Clara Parabricks PacBio HiFi long-read germline alignment and variant calling pipeline (WDL 1.1) that conditionally builds a missing reference FASTA index (.fai) before running GPU-accelerated minimap2 and DeepVariant."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.1/pb-pacbio-germline/pb-pacbio-germline.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      vcf: "Output germline variant calls in VCF (.vcf.gz) or gVCF (.g.vcf.gz) format.",
      built_fasta_fai: "FASTA index (.fai) file generated when reference_fasta_fai was omitted."
    }
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Optional pre-built reference genome FASTA index (.fai) file; automatically built with samtools faidx if omitted."
    reads_fq: "Optional input PacBio FASTQ/FASTQ.GZ file (mutually exclusive with reads_bam)."
    reads_bam: "Optional input PacBio BAM/CRAM file (mutually exclusive with reads_fq)."
    minimap2_index: "Optional pre-built minimap2 minimizer index (.mmi) file to reduce indexing time."
    interval_file: "Optional array of interval files (.bed, .interval_list, .intervals, .list, .picard) restricting analysis regions."
    output_prefix: "Prefix for output filenames."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    gvcf: "Set to true to generate gVCF output (.g.vcf.gz) with --gvcf instead of VCF (.vcf.gz) (default: false)."
    extra_args: "Optional array of additional command-line arguments passed to pbrun pacbio_germline."
    cpu_cores: "Number of CPU cores allocated for the Parabricks pacbio_germline task (default: 8)."
    memory_gb: "Memory allocated for the Parabricks pacbio_germline task in GB (default: 32)."
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus (default: 1)."
    gpu_enabled: "Whether GPU acceleration is requested in the runtime environment (default: true)."
    docker_image: "Container image URI providing NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
    faidx_cpu_cores: "Number of CPU cores allocated for conditional samtools faidx indexing (default: 2)."
    faidx_memory_gb: "Memory in GB allocated for conditional samtools faidx indexing (default: 4)."
  }

  input {
    File reference_fasta
    File? reference_fasta_fai
    File? reads_fq
    File? reads_bam
    File? minimap2_index
    Array[File]? interval_file
    String output_prefix
    String output_fmt = "bam"
    Boolean gvcf = false
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
    Int faidx_cpu_cores = 2
    Int faidx_memory_gb = 4
  }

  if (!defined(reference_fasta_fai)) {
    call samtools_faidx_mod.samtools_faidx {
      input:
        reference_fasta = reference_fasta,
        cpu_cores = faidx_cpu_cores,
        memory_gb = faidx_memory_gb
    }
  }

  File resolved_fasta_fai = select_first([reference_fasta_fai, samtools_faidx.fasta_fai])

  call pb_pacbio_germline_mod.pacbio_germline {
    input:
      reference_fasta = reference_fasta,
      reference_fasta_fai = resolved_fasta_fai,
      reads_fq = reads_fq,
      reads_bam = reads_bam,
      minimap2_index = minimap2_index,
      interval_file = interval_file,
      output_prefix = output_prefix,
      output_fmt = output_fmt,
      gvcf = gvcf,
      extra_args = extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = docker_image
  }

  output {
    File bam = pacbio_germline.bam
    File bai = pacbio_germline.bai
    File vcf = pacbio_germline.vcf
    File? built_fasta_fai = samtools_faidx.fasta_fai
  }
}
