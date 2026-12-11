version 1.1

import "../../../modules/1.1/pb-mutectcaller/pb-mutectcaller.wdl" as pb_mutectcaller_mod
import "../../../modules/1.1/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_mutectcaller {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "End-to-end somatic variant calling pipeline using NVIDIA Clara Parabricks MutectCaller (Mutect2) with optional automatic reference FASTA indexing via samtools faidx"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.1/pb-mutectcaller/pb-mutectcaller.wdl"
    outputs: {
      vcf: "Output VCF file containing called somatic mutations",
      vcf_stats: "Optional Mutect2 statistics file generated alongside the VCF"
    }
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "Optional pre-built FASTA index (.fai) file; generated automatically via samtools faidx if omitted"
    tumor_bam: "Input aligned tumor BAM or CRAM file"
    tumor_bai: "Optional index file (.bai or .crai) for tumor_bam"
    tumor_name: "Tumor sample name matching the SM tag in tumor_bam"
    tumor_recal: "Optional tumor BQSR recalibration report passed to --in-tumor-recal-file"
    normal_bam: "Optional aligned matched normal BAM or CRAM file"
    normal_bai: "Optional index file (.bai or .crai) for normal_bam"
    normal_name: "Optional normal sample name matching the SM tag in normal_bam"
    normal_recal: "Optional normal BQSR recalibration report passed to --in-normal-recal-file"
    interval_file: "Optional array of interval files (BED, Picard interval_list, or GATK intervals) passed to --interval-file"
    pon: "Optional Panel of Normals bgzipped VCF (.vcf.gz) passed to --pon"
    pon_tbi: "Optional index file (.pon from pbrun prepon, or .tbi) placed alongside pon"
    mutect_germline_resource: "Optional germline resource bgzipped VCF (.vcf.gz) passed to --mutect-germline-resource"
    mutect_f1r2_tar_gz: "Optional F1R2 tar.gz file path passed to --mutect-f1r2-tar-gz"
    mutect_alleles: "Optional force-calling alleles bgzipped VCF (.vcf.gz) passed to --mutect-alleles"
    output_prefix: "Prefix for output somatic VCF and statistics files"
    extra_args: "Optional additional command-line arguments passed to pbrun mutectcaller"
    cpu_cores: "Number of CPU cores allocated for MutectCaller"
    memory_gb: "Memory allocated for MutectCaller in GB"
    num_gpus: "Number of GPUs allocated for MutectCaller and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for MutectCaller"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File reference_fasta
    File? reference_fasta_fai
    File tumor_bam
    File? tumor_bai
    String tumor_name
    File? tumor_recal
    File? normal_bam
    File? normal_bai
    String? normal_name
    File? normal_recal
    Array[File]? interval_file
    File? pon
    File? pon_tbi
    File? mutect_germline_resource
    File? mutect_f1r2_tar_gz
    File? mutect_alleles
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

  call pb_mutectcaller_mod.mutectcaller {
    input:
      reference_fasta = reference_fasta,
      reference_fasta_fai = resolved_reference_fasta_fai,
      tumor_bam = tumor_bam,
      tumor_bai = tumor_bai,
      tumor_name = tumor_name,
      tumor_recal = tumor_recal,
      normal_bam = normal_bam,
      normal_bai = normal_bai,
      normal_name = normal_name,
      normal_recal = normal_recal,
      interval_file = interval_file,
      pon = pon,
      pon_tbi = pon_tbi,
      mutect_germline_resource = mutect_germline_resource,
      mutect_f1r2_tar_gz = mutect_f1r2_tar_gz,
      mutect_alleles = mutect_alleles,
      output_prefix = output_prefix,
      extra_args = extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = docker_image
  }

  output {
    File vcf = mutectcaller.vcf
    File? vcf_stats = mutectcaller.vcf_stats
  }
}
