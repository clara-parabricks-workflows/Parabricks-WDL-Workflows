version 1.2

task deepsomatic {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Calls somatic SNVs and indels from tumor (and optional matched normal) aligned reads using NVIDIA Clara Parabricks GPU-accelerated DeepSomatic"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-deepsomatic/pb-deepsomatic.wdl"
    outputs: {
      vcf: "Output VCF file containing called somatic variants"
    }
    topic: "genomics,oncology,dna_polymorphism"
    species: "human,eukaryote"
    operation: "variant_calling"
    input_sample_required: "tumor_bam:nucleic_acid_sequence_alignment:bam|cram"
    input_sample_optional: "tumor_bai:data_index:bai|crai,normal_bam:nucleic_acid_sequence_alignment:bam|cram,normal_bai:data_index:bai|crai,interval_file:genomic_intervals:bed"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "pb_model_file:data:binary_format"
    output_sample: "vcf:sequence_variations:vcf"
    output_reference: "none"
  }

  parameter_meta {
    tumor_bam: "Input aligned tumor BAM or CRAM file for somatic variant calling"
    tumor_bai: "Optional index file (.bai or .crai) for tumor_bam"
    normal_bam: "Optional aligned matched normal BAM or CRAM file for tumor-normal somatic variant calling"
    normal_bai: "Optional index file (.bai or .crai) for normal_bam"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    mode: "Sequencing platform operating mode passed to --mode (shortread, pacbio, or ont)"
    interval_file: "Optional array of BED interval files passed to --interval-file"
    pb_model_file: "Optional custom Parabricks DeepSomatic model file passed to --pb-model-file"
    output_prefix: "Prefix for the output somatic VCF file"
    extra_args: "Optional additional command-line arguments passed to pbrun deepsomatic"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File tumor_bam
    File? tumor_bai
    File? normal_bam
    File? normal_bai
    File reference_fasta
    File reference_fasta_fai
    String mode = "shortread"
    Array[File]? interval_file
    File? pb_model_file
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
      pbrun deepsomatic
      --ref "inputs/ref/~{ref_name}"
      --in-tumor-bam "inputs/tumor/~{tumor_bam_name}"
      --mode "~{mode}"
      --out-variants "~{output_prefix}.vcf"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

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

    pb_model_path="~{select_first([pb_model_file, ''])}"
    if [[ -n "${pb_model_path}" ]]; then
      cmd+=(--pb-model-file "${pb_model_path}")
    fi

    for iv in "${interval_files[@]}"; do
      cmd+=(--interval-file "${iv}")
    done

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File vcf = "~{output_prefix}.vcf"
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
