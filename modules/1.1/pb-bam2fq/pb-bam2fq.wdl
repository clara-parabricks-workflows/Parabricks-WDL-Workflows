version 1.1

task bam2fq {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Converts a BAM or CRAM alignment file to gzipped FASTQ format using NVIDIA Clara Parabricks bam2fq"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-bam2fq/pb-bam2fq.wdl"
    outputs: {
      out_fastq_1: "Output gzipped FASTQ file for read 1 (paired-end: <output_prefix>_1.fastq.gz) or single-end reads (<output_prefix>.fastq.gz)",
      out_fastq_2: "Optional output gzipped FASTQ file for read 2 (<output_prefix>_2.fastq.gz; populated when single_ended is false)"
    }
    topic: "genomics,sequence_analysis"
    species: "human,eukaryote,prokaryote,virus"
    operation: "format_conversion"
    input_sample_required: "in_bam:nucleic_acid_sequence_alignment:bam"
    input_sample_optional: "none"
    input_reference_required: "none"
    input_reference_optional: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    output_sample: "out_fastq_1:dna_sequence:fastq,out_fastq_2:dna_sequence:fastq"
    output_reference: "none"
  }

  parameter_meta {
    in_bam: "Input BAM or CRAM file to convert to FASTQ"
    reference_fasta: "Optional reference genome FASTA file (required for CRAM input)"
    reference_fasta_fai: "Optional FASTA index (.fai) file corresponding to reference_fasta"
    output_prefix: "Prefix for output FASTQ file(s)"
    single_ended: "Whether to output single-end/unpaired reads via --out-suffixS .fastq.gz instead of paired-end _1/_2.fastq.gz (default: false)"
    extra_args: "Optional additional command-line arguments passed to pbrun bam2fq"
    cpu_cores: "Number of CPU cores allocated for the task and passed to --num-threads"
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
    Boolean single_ended = false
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

    echo "Running pbrun bam2fq (cpus=~{cpu_cores}, gpus=~{num_gpus})" >&2

    mkdir -p inputs
    ln -sf "~{in_bam}" "inputs/~{bam_name}"

    cmd=(
      pbrun bam2fq
      --in-bam "inputs/~{bam_name}"
      --out-prefix "~{output_prefix}"
      --num-threads "~{cpu_cores}"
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

    if [[ "~{single_ended}" == "true" ]]; then
      cmd+=(--out-suffixS ".fastq.gz")
    fi

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})
    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File out_fastq_1 = if single_ended then "~{output_prefix}.fastq.gz" else "~{output_prefix}_1.fastq.gz"
    File? out_fastq_2 = if single_ended then None else "~{output_prefix}_2.fastq.gz"
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
    gpu: gpu_enabled
  }
}
