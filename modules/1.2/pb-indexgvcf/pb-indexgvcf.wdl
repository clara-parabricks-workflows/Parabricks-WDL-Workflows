version 1.2

task indexgvcf {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Creates a .tbi or .idx index file for a VCF or GVCF file using NVIDIA Clara Parabricks indexgvcf"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-indexgvcf/pb-indexgvcf.wdl"
    outputs: {
      gvcf_index: "Generated index file (.tbi for .gz inputs, .idx for uncompressed GVCF inputs)"
    }
    topic: "genomics,dna_polymorphism"
    species: "human,eukaryote,prokaryote,virus"
    operation: "indexing"
    input_sample_required: "in_gvcf:sequence_variations:vcf"
    input_sample_optional: "none"
    input_reference_required: "none"
    input_reference_optional: "none"
    output_sample: "gvcf_index:data_index:tbi|idx"
    output_reference: "none"
  }

  parameter_meta {
    in_gvcf: "Input VCF (.vcf.gz) or GVCF (.g.vcf or .g.vcf.gz) file to index"
    extra_args: "Optional additional command-line arguments passed to pbrun indexgvcf"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File in_gvcf
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String local_gvcf = basename(in_gvcf)
  String index_ext = if sub(local_gvcf, "\\.gz$", "") != local_gvcf then ".tbi" else ".idx"

  command <<<
    set -eo pipefail

    # Symlink input into cwd with --preserve-file-symlinks so index is written into cwd
    ln -sf "~{in_gvcf}" "~{local_gvcf}"

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun indexgvcf
      --input "~{local_gvcf}"
      --preserve-file-symlinks
    )

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File gvcf_index = "~{local_gvcf}~{index_ext}"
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
