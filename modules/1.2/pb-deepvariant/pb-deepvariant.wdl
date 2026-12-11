version 1.2

task deepvariant {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Calls germline SNVs and indels from aligned reads using NVIDIA Clara Parabricks GPU-accelerated DeepVariant"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-deepvariant/pb-deepvariant.wdl"
    outputs: {
      vcf: "Output VCF (or gVCF when gvcf is true) file containing called germline variants"
    }
    topic: "genomics,dna_polymorphism"
    species: "human,eukaryote"
    operation: "variant_calling"
    input_sample_required: "in_bam:nucleic_acid_sequence_alignment:bam|cram"
    input_sample_optional: "in_bai:data_index:bai|crai,interval_file:genomic_intervals:bed,proposed_variants:sequence_variations:vcf"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "pb_model_file:data:binary_format"
    output_sample: "vcf:sequence_variations:vcf|gvcf"
    output_reference: "none"
  }

  parameter_meta {
    in_bam: "Input aligned BAM or CRAM file for variant calling"
    in_bai: "Optional index file (.bai or .crai) for the input BAM/CRAM"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    interval_file: "Optional array of BED interval files passed to --interval-file"
    pb_model_file: "Optional custom Parabricks DeepVariant model file passed to --pb-model-file"
    proposed_variants: "Optional bgzipped VCF (.vcf.gz) of proposed variants passed to --proposed-variants"
    gvcf: "Whether to emit variant calls in gVCF format (--gvcf), writing <output_prefix>.g.vcf.gz instead of <output_prefix>.vcf"
    output_prefix: "Prefix for output variant files"
    extra_args: "Optional additional command-line arguments passed to pbrun deepvariant"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File in_bam
    File? in_bai
    File reference_fasta
    File reference_fasta_fai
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
  }

  String ref_name = basename(reference_fasta)
  String bam_name = basename(in_bam)
  String out_variants = if gvcf then "~{output_prefix}.g.vcf.gz" else "~{output_prefix}.vcf"

  command <<<
    set -eo pipefail

    mkdir -p inputs
    ln -sf "~{reference_fasta}" "inputs/~{ref_name}"
    ln -sf "~{reference_fasta_fai}" "inputs/~{ref_name}.fai"
    ln -sf "~{in_bam}" "inputs/~{bam_name}"

    in_bai_path="~{select_first([in_bai, ''])}"
    if [[ -n "${in_bai_path}" ]]; then
      if [[ "${in_bai_path}" == *.crai ]]; then
        ln -sf "${in_bai_path}" "inputs/~{bam_name}.crai"
      else
        ln -sf "${in_bai_path}" "inputs/~{bam_name}.bai"
      fi
    fi

    interval_files=(~{sep(" ", quote(select_first([interval_file, []])))})
    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun deepvariant
      --ref "inputs/~{ref_name}"
      --in-bam "inputs/~{bam_name}"
      --out-variants "~{out_variants}"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    if [[ "~{gvcf}" == "true" ]]; then
      cmd+=(--gvcf)
    fi

    pb_model_path="~{select_first([pb_model_file, ''])}"
    if [[ -n "${pb_model_path}" ]]; then
      cmd+=(--pb-model-file "${pb_model_path}")
    fi

    proposed_variants_path="~{select_first([proposed_variants, ''])}"
    if [[ -n "${proposed_variants_path}" ]]; then
      cmd+=(--proposed-variants "${proposed_variants_path}")
    fi

    for iv in "${interval_files[@]}"; do
      cmd+=(--interval-file "${iv}")
    done

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File vcf = out_variants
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
