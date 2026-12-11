version 1.1

task markdup {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Marks duplicate reads in a queryname-sorted BAM or CRAM file using NVIDIA Clara Parabricks markdup"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-markdup/pb-markdup.wdl"
    outputs: {
      marked_bam: "Coordinate-sorted duplicate-marked output BAM file",
      marked_bai: "Index file (.bai) for the duplicate-marked output BAM",
      duplicate_metrics_file: "Optional duplicate metrics summary file generated when duplicate_metrics is true"
    }
    topic: "genomics,sequence_analysis"
    species: "human,eukaryote,prokaryote,virus"
    operation: "duplicate_read_marking"
    input_sample_required: "in_bam:nucleic_acid_sequence_alignment:bam"
    input_sample_optional: "none"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "none"
    output_sample: "marked_bam:nucleic_acid_sequence_alignment:bam,marked_bai:data_index:bai,duplicate_metrics_file:quality_report:txt"
    output_reference: "none"
  }

  parameter_meta {
    in_bam: "Input queryname-sorted BAM or CRAM file with read group header lines"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    output_prefix: "Prefix for output duplicate-marked BAM, index, and optional metrics files"
    duplicate_metrics: "Whether to output duplicate metrics via --out-duplicate-metrics (default: false)"
    extra_args: "Optional additional command-line arguments passed to pbrun markdup"
    cpu_cores: "Number of CPU cores allocated for the task"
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
    Boolean duplicate_metrics = false
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String ref_name = basename(reference_fasta)
  String bam_name = basename(in_bam)

  command <<<
    set -eo pipefail

    echo "Running pbrun markdup (cpus=~{cpu_cores}, gpus=~{num_gpus})" >&2

    mkdir -p inputs
    ln -sf "~{reference_fasta}" "inputs/~{ref_name}"
    ln -sf "~{reference_fasta_fai}" "inputs/~{ref_name}.fai"
    ln -sf "~{in_bam}" "inputs/~{bam_name}"

    cmd=(
      pbrun markdup
      --ref "inputs/~{ref_name}"
      --in-bam "inputs/~{bam_name}"
      --out-bam "~{output_prefix}.bam"
      --preserve-file-symlinks
    )

    if [[ "~{duplicate_metrics}" == "true" ]]; then
      cmd+=(--out-duplicate-metrics "~{output_prefix}_duplicate_metrics.txt")
    fi

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})
    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File marked_bam = "~{output_prefix}.bam"
    File marked_bai = "~{output_prefix}.bam.bai"
    File? duplicate_metrics_file = if duplicate_metrics then "~{output_prefix}_duplicate_metrics.txt" else None
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
    gpu: gpu_enabled
  }
}
