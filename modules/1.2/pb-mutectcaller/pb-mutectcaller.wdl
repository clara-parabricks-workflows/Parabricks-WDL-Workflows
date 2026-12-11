version 1.2

task mutectcaller {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Calls somatic SNVs and indels from tumor-only or tumor-normal aligned reads using NVIDIA Clara Parabricks GPU-accelerated MutectCaller (Mutect2)"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-mutectcaller/pb-mutectcaller.wdl"
    outputs: {
      vcf: "Output VCF file containing called somatic mutations",
      vcf_stats: "Optional Mutect2 statistics file (<output_prefix>.vcf.stats) generated alongside the VCF"
    }
    topic: "genomics,oncology,dna_polymorphism"
    species: "human,eukaryote"
    operation: "variant_calling"
    input_sample_required: "tumor_bam:nucleic_acid_sequence_alignment:bam|cram"
    input_sample_optional: "tumor_bai:data_index:bai|crai,tumor_recal:quality_report:textual_format,normal_bam:nucleic_acid_sequence_alignment:bam|cram,normal_bai:data_index:bai|crai,normal_recal:quality_report:textual_format,interval_file:genomic_intervals:bed,mutect_f1r2_tar_gz:quality_report:tar_format"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "pon:sequence_variations:vcf,pon_tbi:data_index:pon|tbi,mutect_germline_resource:sequence_variations:vcf,mutect_alleles:sequence_variations:vcf"
    output_sample: "vcf:sequence_variations:vcf,vcf_stats:quality_report:textual_format"
    output_reference: "none"
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    tumor_bam: "Input aligned tumor BAM or CRAM file"
    tumor_bai: "Optional index file (.bai or .crai) for tumor_bam"
    tumor_name: "Tumor sample name matching the SM tag in tumor_bam"
    tumor_recal: "Optional tumor BQSR recalibration report passed to --in-tumor-recal-file"
    normal_bam: "Optional aligned matched normal BAM or CRAM file"
    normal_bai: "Optional index file (.bai or .crai) for normal_bam"
    normal_name: "Optional normal sample name matching the SM tag in normal_bam"
    normal_recal: "Optional normal BQSR recalibration report passed to --in-normal-recal-file"
    interval_file: "Optional array of interval files (BED, Picard interval_list, or GATK intervals) passed to --interval-file"
    pon: "Optional Panel of Normals bgzipped VCF (.vcf.gz) passed to --pon (requires prepon .pon index alongside)"
    pon_tbi: "Optional index file (.pon from pbrun prepon, or .tbi) placed alongside pon"
    mutect_germline_resource: "Optional germline resource bgzipped VCF (.vcf.gz) passed to --mutect-germline-resource"
    mutect_f1r2_tar_gz: "Optional F1R2 tar.gz file path passed to --mutect-f1r2-tar-gz"
    mutect_alleles: "Optional force-calling alleles bgzipped VCF (.vcf.gz) passed to --mutect-alleles"
    output_prefix: "Prefix for output somatic VCF and statistics files"
    extra_args: "Optional additional command-line arguments passed to pbrun mutectcaller"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File reference_fasta
    File reference_fasta_fai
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

  String ref_name = basename(reference_fasta)
  String tumor_bam_name = basename(tumor_bam)

  command <<<
    set -eo pipefail

    mkdir -p inputs/ref inputs/tumor
    ln -sf "~{reference_fasta}" "inputs/ref/~{ref_name}"
    ln -sf "~{reference_fasta_fai}" "inputs/ref/~{ref_name}.fai"
    ln -sf "~{tumor_bam}" "inputs/tumor/~{tumor_bam_name}"

    tumor_bai_path="~{select_first([tumor_bai, ''])}"
    if [[ -n "${tumor_bai_path}" ]]; then
      if [[ "${tumor_bai_path}" == *.crai ]]; then
        ln -sf "${tumor_bai_path}" "inputs/tumor/~{tumor_bam_name}.crai"
      else
        ln -sf "${tumor_bai_path}" "inputs/tumor/~{tumor_bam_name}.bai"
      fi
    fi

    interval_files=(~{sep(" ", quote(select_first([interval_file, []])))})
    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun mutectcaller
      --ref "inputs/ref/~{ref_name}"
      --in-tumor-bam "inputs/tumor/~{tumor_bam_name}"
      --tumor-name "~{tumor_name}"
      --out-vcf "~{output_prefix}.vcf"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    tumor_recal_path="~{select_first([tumor_recal, ''])}"
    if [[ -n "${tumor_recal_path}" ]]; then
      cmd+=(--in-tumor-recal-file "${tumor_recal_path}")
    fi

    normal_bam_path="~{select_first([normal_bam, ''])}"
    if [[ -n "${normal_bam_path}" ]]; then
      mkdir -p inputs/normal
      normal_bam_name=$(basename "${normal_bam_path}")
      ln -sf "${normal_bam_path}" "inputs/normal/${normal_bam_name}"
      normal_bai_path="~{select_first([normal_bai, ''])}"
      if [[ -n "${normal_bai_path}" ]]; then
        if [[ "${normal_bai_path}" == *.crai ]]; then
          ln -sf "${normal_bai_path}" "inputs/normal/${normal_bam_name}.crai"
        else
          ln -sf "${normal_bai_path}" "inputs/normal/${normal_bam_name}.bai"
        fi
      fi
      cmd+=(--in-normal-bam "inputs/normal/${normal_bam_name}")
    fi

    normal_name_val="~{select_first([normal_name, ''])}"
    if [[ -n "${normal_name_val}" ]]; then
      cmd+=(--normal-name "${normal_name_val}")
    fi

    normal_recal_path="~{select_first([normal_recal, ''])}"
    if [[ -n "${normal_recal_path}" ]]; then
      cmd+=(--in-normal-recal-file "${normal_recal_path}")
    fi

    pon_path="~{select_first([pon, ''])}"
    if [[ -n "${pon_path}" ]]; then
      mkdir -p inputs/pon
      pon_name=$(basename "${pon_path}")
      ln -sf "${pon_path}" "inputs/pon/${pon_name}"
      pon_idx_path="~{select_first([pon_tbi, ''])}"
      if [[ -n "${pon_idx_path}" ]]; then
        pon_idx_name=$(basename "${pon_idx_path}")
        ln -sf "${pon_idx_path}" "inputs/pon/${pon_idx_name}"
      fi
      cmd+=(--pon "inputs/pon/${pon_name}")
    fi

    germline_path="~{select_first([mutect_germline_resource, ''])}"
    if [[ -n "${germline_path}" ]]; then
      cmd+=(--mutect-germline-resource "${germline_path}")
    fi

    f1r2_path="~{select_first([mutect_f1r2_tar_gz, ''])}"
    if [[ -n "${f1r2_path}" ]]; then
      cmd+=(--mutect-f1r2-tar-gz "${f1r2_path}")
    fi

    alleles_path="~{select_first([mutect_alleles, ''])}"
    if [[ -n "${alleles_path}" ]]; then
      cmd+=(--mutect-alleles "${alleles_path}")
    fi

    for iv in "${interval_files[@]}"; do
      cmd+=(--interval-file "${iv}")
    done

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File vcf = "~{output_prefix}.vcf"
    File? vcf_stats = if length(glob("~{output_prefix}.vcf.stats")) > 0 then glob("~{output_prefix}.vcf.stats")[0] else None
  }

  requirements {
    container: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
    gpu: gpu_enabled
  }

  hints {
    gpu: num_gpus
  }
}
