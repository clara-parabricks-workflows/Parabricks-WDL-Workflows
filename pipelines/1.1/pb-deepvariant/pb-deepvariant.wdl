## NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated DeepVariant
## germline variant calling (`pbrun deepvariant`) with automatic FASTA index
## generation when omitted.

version 1.1

import "../../../modules/1.1/pb-deepvariant/pb-deepvariant.wdl" as pb_deepvariant_mod
import "../../../modules/1.1/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_deepvariant {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "End-to-end NVIDIA Clara Parabricks DeepVariant germline variant calling pipeline (WDL 1.1) that conditionally builds a missing reference FASTA index (.fai) before running GPU-accelerated DeepVariant."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.1/pb-deepvariant/pb-deepvariant.wdl"
    outputs: {
      vcf: "Output VCF (or gVCF when gvcf is true) file containing called germline variants.",
      built_fasta_fai: "FASTA index (.fai) file generated when reference_fasta_fai was omitted."
    }
  }

  parameter_meta {
    in_bam: "Input aligned BAM or CRAM file for variant calling."
    in_bai: "Optional index file (.bai or .crai) for the input BAM/CRAM."
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Optional pre-built reference genome FASTA index (.fai) file; automatically built with samtools faidx if omitted."
    interval_file: "Optional array of BED interval files passed to --interval-file."
    pb_model_file: "Optional custom Parabricks DeepVariant model file passed to --pb-model-file."
    proposed_variants: "Optional bgzipped VCF (.vcf.gz) of proposed variants passed to --proposed-variants."
    gvcf: "Whether to emit variant calls in gVCF format (--gvcf), writing <output_prefix>.g.vcf.gz instead of <output_prefix>.vcf (default: false)."
    output_prefix: "Prefix for output variant files."
    extra_args: "Optional additional command-line arguments passed to pbrun deepvariant."
    cpu_cores: "Number of CPU cores allocated for the Parabricks deepvariant task (default: 8)."
    memory_gb: "Memory allocated for the Parabricks deepvariant task in GB (default: 32)."
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus (default: 1)."
    gpu_enabled: "Whether GPU acceleration is requested in the runtime environment (default: true)."
    docker_image: "Container image URI providing NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
    faidx_cpu_cores: "Number of CPU cores allocated for conditional samtools faidx indexing (default: 2)."
    faidx_memory_gb: "Memory in GB allocated for conditional samtools faidx indexing (default: 4)."
  }

  input {
    File in_bam
    File? in_bai
    File reference_fasta
    File? reference_fasta_fai
    Array[File]? interval_file
    File? pb_model_file
    File? proposed_variants
    Boolean gvcf = false
    String output_prefix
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

  call pb_deepvariant_mod.deepvariant {
    input:
      in_bam = in_bam,
      in_bai = in_bai,
      reference_fasta = reference_fasta,
      reference_fasta_fai = resolved_fasta_fai,
      interval_file = interval_file,
      pb_model_file = pb_model_file,
      proposed_variants = proposed_variants,
      gvcf = gvcf,
      output_prefix = output_prefix,
      extra_args = extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = docker_image
  }

  output {
    File vcf = deepvariant.vcf
    File? built_fasta_fai = samtools_faidx.fasta_fai
  }
}
