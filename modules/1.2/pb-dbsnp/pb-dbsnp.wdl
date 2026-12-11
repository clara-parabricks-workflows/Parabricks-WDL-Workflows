version 1.2

task dbsnp {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Annotates variant calls in a VCF file with known variant IDs from a dbSNP database using NVIDIA Clara Parabricks dbsnp"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-dbsnp/pb-dbsnp.wdl"
    outputs: {
      annotated_vcf: "VCF file annotated with dbSNP variant identifiers"
    }
    topic: "genomics,dna_polymorphism"
    species: "human,eukaryote"
    operation: "variant_annotation"
    input_sample_required: "in_vcf:sequence_variations:vcf"
    input_sample_optional: "none"
    input_reference_required: "in_dbsnp_file:sequence_variations:vcf"
    input_reference_optional: "in_dbsnp_tbi:data_index:tbi"
    output_sample: "annotated_vcf:sequence_variations:vcf"
    output_reference: "none"
  }

  parameter_meta {
    in_vcf: "Input VCF file to annotate"
    in_dbsnp_file: "Input dbSNP database file in bgzipped VCF (.vcf.gz) format"
    in_dbsnp_tbi: "Optional Tabix index (.tbi) file corresponding to in_dbsnp_file"
    output_prefix: "Prefix for the output annotated VCF filename"
    extra_args: "Optional additional command-line arguments passed to pbrun dbsnp"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File in_vcf
    File in_dbsnp_file
    File? in_dbsnp_tbi
    String output_prefix
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String dbsnp_name = basename(in_dbsnp_file)
  String dbsnp_tbi_path = if defined(in_dbsnp_tbi) then "~{in_dbsnp_tbi}" else ""

  command <<<
    set -eo pipefail

    mkdir -p inputs
    ln -sf "~{in_dbsnp_file}" "inputs/~{dbsnp_name}"
    if [[ -n "~{dbsnp_tbi_path}" ]]; then
      ln -sf "~{dbsnp_tbi_path}" "inputs/~{dbsnp_name}.tbi"
    fi

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun dbsnp
      --in-vcf "~{in_vcf}"
      --in-dbsnp-file "inputs/~{dbsnp_name}"
      --out-vcf "~{output_prefix}.dbsnp.vcf"
      --preserve-file-symlinks
    )

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File annotated_vcf = "~{output_prefix}.dbsnp.vcf"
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
