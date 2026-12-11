version 1.1

task collectmultiplemetrics {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Collects alignment, insert size, quality score, GC bias, and sequencing artifact metrics using NVIDIA Clara Parabricks collectmultiplemetrics"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-collectmultiplemetrics/pb-collectmultiplemetrics.wdl"
    outputs: {
      qc_metrics_tar: "Compressed tarball containing the CollectMultipleMetrics QC output directory"
    }
    topic: "genomics,data_quality_management"
    species: "human,eukaryote,prokaryote,virus"
    operation: "sequencing_quality_control"
    input_sample_required: "in_bam:nucleic_acid_sequence_alignment:bam"
    input_sample_optional: "none"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "none"
    output_sample: "qc_metrics_tar:quality_report:tar_format"
    output_reference: "none"
  }

  parameter_meta {
    in_bam: "Input aligned BAM file"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    output_prefix: "Prefix for the QC metrics output directory and tarball"
    gen_all_metrics: "Whether to pass --gen-all-metrics to generate all available QC analyses"
    extra_args: "Optional additional command-line arguments passed to pbrun collectmultiplemetrics"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File in_bam
    File reference_fasta
    File reference_fasta_fai
    String output_prefix
    Boolean gen_all_metrics = true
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
      pbrun collectmultiplemetrics
      --ref "inputs/~{ref_name}"
      --bam "~{in_bam}"
      --out-qc-metrics-dir "~{output_prefix}_qc_metrics"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    if [[ "~{gen_all_metrics}" == "true" ]]; then
      cmd+=(--gen-all-metrics)
    fi

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"

    tar -czf "~{output_prefix}_qc_metrics.tar.gz" "~{output_prefix}_qc_metrics"
  >>>

  output {
    File qc_metrics_tar = "~{output_prefix}_qc_metrics.tar.gz"
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
    gpu: gpu_enabled
  }
}
