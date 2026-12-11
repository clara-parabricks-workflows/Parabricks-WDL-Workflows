version 1.2

task prepon {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Builds a Parabricks Panel of Normals (.pon) binary index for a bgzipped PON VCF file using NVIDIA Clara Parabricks prepon"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-prepon/pb-prepon.wdl"
    outputs: {
      pon_vcf_out: "Panel of Normals bgzipped VCF file staged alongside the generated .pon index",
      pon_index: "Parabricks Panel of Normals binary index file (<pon_vcf_gz>.pon) required by mutectcaller --pon"
    }
    topic: "genomics,oncology,dna_polymorphism"
    species: "human,eukaryote"
    operation: "indexing"
    input_sample_required: "none"
    input_sample_optional: "none"
    input_reference_required: "pon_vcf_gz:sequence_variations:vcf,pon_vcf_tbi:data_index:tbi"
    input_reference_optional: "none"
    output_sample: "none"
    output_reference: "pon_vcf_out:sequence_variations:vcf,pon_index:data_index:pon"
  }

  parameter_meta {
    pon_vcf_gz: "Input Panel of Normals bgzipped VCF file (.vcf.gz) with ##contig header lines"
    pon_vcf_tbi: "Tabix index file (.tbi) corresponding to pon_vcf_gz"
    extra_args: "Optional additional command-line arguments passed to pbrun prepon"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File pon_vcf_gz
    File pon_vcf_tbi
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String pon_name = basename(pon_vcf_gz)

  command <<<
    set -eo pipefail

    ln -sf "~{pon_vcf_gz}" "~{pon_name}"
    ln -sf "~{pon_vcf_tbi}" "~{pon_name}.tbi"

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun prepon
      --in-pon-file "~{pon_name}"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File pon_vcf_out = pon_name
    File pon_index = "~{pon_name}.pon"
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
