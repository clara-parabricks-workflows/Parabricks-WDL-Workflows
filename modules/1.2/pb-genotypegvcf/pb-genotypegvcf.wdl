version 1.2

task genotypegvcf {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Performs accelerated joint genotyping to convert a GVCF into a VCF file using NVIDIA Clara Parabricks genotypegvcf"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-genotypegvcf/pb-genotypegvcf.wdl"
    outputs: {
      vcf: "Genotyped VCF file generated from the input GVCF"
    }
    topic: "genomics,dna_polymorphism"
    species: "human,eukaryote,prokaryote,virus"
    operation: "genotyping"
    input_sample_required: "in_gvcf:sequence_variations:vcf"
    input_sample_optional: "in_gvcf_index:data_index:tbi|idx"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "none"
    output_sample: "vcf:sequence_variations:vcf"
    output_reference: "none"
  }

  parameter_meta {
    in_gvcf: "Input GVCF file (.g.vcf or .g.vcf.gz) to genotype"
    in_gvcf_index: "Optional index file (.tbi or .idx) corresponding to in_gvcf"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    output_prefix: "Prefix for the output VCF filename"
    extra_args: "Optional additional command-line arguments passed to pbrun genotypegvcf"
    cpu_cores: "Number of CPU cores allocated for the task and passed to --num-threads"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File in_gvcf
    File? in_gvcf_index
    File reference_fasta
    File reference_fasta_fai
    String output_prefix
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String ref_name = basename(reference_fasta)
  String gvcf_name = basename(in_gvcf)
  String gvcf_idx_path = if defined(in_gvcf_index) then "~{in_gvcf_index}" else ""

  command <<<
    set -eo pipefail

    mkdir -p inputs
    ln -sf "~{reference_fasta}" "inputs/~{ref_name}"
    ln -sf "~{reference_fasta_fai}" "inputs/~{ref_name}.fai"
    ln -sf "~{in_gvcf}" "inputs/~{gvcf_name}"

    if [[ -n "~{gvcf_idx_path}" ]]; then
      if [[ "~{gvcf_idx_path}" == *.tbi ]]; then
        ln -sf "~{gvcf_idx_path}" "inputs/~{gvcf_name}.tbi"
      else
        ln -sf "~{gvcf_idx_path}" "inputs/~{gvcf_name}.idx"
      fi
    fi

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun genotypegvcf
      --ref "inputs/~{ref_name}"
      --in-gvcf "inputs/~{gvcf_name}"
      --out-vcf "~{output_prefix}.vcf"
      --num-threads "~{cpu_cores}"
      --preserve-file-symlinks
    )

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
