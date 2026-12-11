version 1.2

task bammetrics {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Collects whole-genome sequencing coverage and quality metrics from an aligned BAM file using NVIDIA Clara Parabricks bammetrics"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-bammetrics/pb-bammetrics.wdl"
    outputs: {
      metrics_file: "Whole-genome sequencing coverage and quality metrics file (GATK CollectWgsMetrics compatible)"
    }
    topic: "genomics,data_quality_management"
    species: "human,eukaryote,prokaryote,virus"
    operation: "sequencing_quality_control"
    input_sample_required: "in_bam:nucleic_acid_sequence_alignment:bam"
    input_sample_optional: "none"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "none"
    output_sample: "metrics_file:quality_report:textual_format"
    output_reference: "none"
  }

  parameter_meta {
    in_bam: "Input aligned BAM file"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    output_prefix: "Prefix for the output metrics filename"
    extra_args: "Optional additional command-line arguments passed to pbrun bammetrics"
    cpu_cores: "Number of CPU cores allocated for the task and passed to --num-threads"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File in_bam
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

  command <<<
    set -eo pipefail

    mkdir -p inputs
    ln -sf "~{reference_fasta}" "inputs/~{ref_name}"
    ln -sf "~{reference_fasta_fai}" "inputs/~{ref_name}.fai"

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun bammetrics
      --ref "inputs/~{ref_name}"
      --bam "~{in_bam}"
      --out-metrics-file "~{output_prefix}.bammetrics.txt"
      --num-threads "~{cpu_cores}"
      --preserve-file-symlinks
    )

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File metrics_file = "~{output_prefix}.bammetrics.txt"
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
