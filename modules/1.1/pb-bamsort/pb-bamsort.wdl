version 1.1

task bamsort {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Sorts a BAM or CRAM file by coordinate, queryname, or templatecoordinate order using NVIDIA Clara Parabricks bamsort"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-bamsort/pb-bamsort.wdl"
    outputs: {
      sorted_bam: "Sorted output BAM file",
      sorted_bai: "Optional index file (.bai) for the sorted BAM (generated for coordinate-sorted outputs)"
    }
    topic: "genomics,sequence_analysis"
    species: "human,eukaryote,prokaryote,virus"
    operation: "sorting"
    input_sample_required: "in_bam:nucleic_acid_sequence_alignment:bam"
    input_sample_optional: "none"
    input_reference_required: "none"
    input_reference_optional: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    output_sample: "sorted_bam:nucleic_acid_sequence_alignment:bam,sorted_bai:data_index:bai"
    output_reference: "none"
  }

  parameter_meta {
    in_bam: "Input BAM or CRAM file to sort"
    reference_fasta: "Optional reference genome FASTA file passed to --ref (required by pbrun bamsort v4.8.0)"
    reference_fasta_fai: "Optional FASTA index (.fai) file corresponding to reference_fasta"
    output_prefix: "Prefix for the sorted output BAM file"
    sort_order: "Sort order passed to --sort-order: 'coordinate', 'queryname', or 'templatecoordinate' (default: 'coordinate')"
    extra_args: "Optional additional command-line arguments passed to pbrun bamsort"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File in_bam
    File? reference_fasta
    File? reference_fasta_fai
    String output_prefix
    String sort_order = "coordinate"
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String bam_name = basename(in_bam)

  command <<<
    set -eo pipefail

    echo "Running pbrun bamsort (cpus=~{cpu_cores}, gpus=~{num_gpus})" >&2

    mkdir -p inputs
    ln -sf "~{in_bam}" "inputs/~{bam_name}"

    cmd=(
      pbrun bamsort
      --in-bam "inputs/~{bam_name}"
      --out-bam "~{output_prefix}.bam"
      --sort-order "~{sort_order}"
      --preserve-file-symlinks
    )

    ref_fasta_path="~{select_first([reference_fasta, ''])}"
    ref_fai_path="~{select_first([reference_fasta_fai, ''])}"
    if [[ -n "${ref_fasta_path}" ]]; then
      ref_name="$(basename "${ref_fasta_path}")"
      ln -sf "${ref_fasta_path}" "inputs/${ref_name}"
      if [[ -n "${ref_fai_path}" ]]; then
        ln -sf "${ref_fai_path}" "inputs/${ref_name}.fai"
      fi
      cmd+=(--ref "inputs/${ref_name}")
    fi

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})
    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File sorted_bam = "~{output_prefix}.bam"
    File? sorted_bai = if length(glob("~{output_prefix}.bam.bai")) > 0 then glob("~{output_prefix}.bam.bai")[0] else None
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
    gpu: gpu_enabled
  }
}
