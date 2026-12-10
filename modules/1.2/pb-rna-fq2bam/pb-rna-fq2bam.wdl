version 1.2

task rna_fq2bam {
  meta {
    author: "Gary Burnett"
    email: "gburnett@nvidia.com"
    description: "Aligns RNA-Seq FASTQ reads using STAR and optionally marks duplicates with NVIDIA Clara Parabricks rna_fq2bam"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-rna-fq2bam/pb-rna-fq2bam.wdl"
    outputs: {
      bam: "Aligned and coordinate-sorted BAM or CRAM file",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file",
      duplicate_metrics_file: "Duplicate marking metrics file if duplicate_metrics is enabled",
      chimeric_junction: "Chimeric junction file (Chimeric.out.junction) if chimeric alignment output is enabled",
      qc_metrics_dir: "Directory containing QC metrics if qc_metrics is enabled"
    }
    topic: "transcriptomics,mapping"
    species: "human,eukaryote,prokaryote,virus"
    operation: "sequence_alignment"
    input_sample_required: "reads:rna_sequence:fastq"
    input_sample_optional: "none"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "genome_lib_dir:data_index:directory,star_index_tar:data_index:tar_format"
    output_sample: "bam:nucleic_acid_sequence_alignment:bam|cram,bai:data_index:bai|crai,duplicate_metrics_file:quality_report:textual_format,chimeric_junction:sequence_features:textual_format,qc_metrics_dir:quality_report:directory"
    output_reference: "none"
  }

  parameter_meta {
    reads: "Input RNA-Seq FASTQ files (pairs of R1/R2 files for paired-end, or individual files when single_ended is true)"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    genome_lib_dir: "Optional native STAR genome index directory (provide either genome_lib_dir or star_index_tar)"
    star_index_tar: "Optional compressed tarball containing the STAR genome index (e.g., from WILDS ww-star build_index); takes precedence if provided"
    output_prefix: "Prefix for output filenames"
    output_fmt: "Output alignment format ('bam' or 'cram')"
    single_ended: "Whether input reads are single-ended (uses --in-se-fq instead of --in-fq)"
    qc_metrics: "Whether to generate QC metrics via --out-qc-metrics-dir"
    duplicate_metrics: "Whether to output duplicate metrics via --out-duplicate-metrics"
    read_files_command: "Optional decompression command passed to --read-files-command (e.g., 'zcat' for gzipped FASTQ)"
    extra_args: "Optional additional command-line arguments passed to pbrun rna_fq2bam"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    Array[File] reads
    File reference_fasta
    File reference_fasta_fai
    Directory? genome_lib_dir
    File? star_index_tar
    String output_prefix
    String output_fmt = "bam"
    Boolean single_ended = false
    Boolean qc_metrics = false
    Boolean duplicate_metrics = false
    String? read_files_command
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String ref_name = basename(reference_fasta)
  String index_ext = if output_fmt == "cram" then "crai" else "bai"
  String read_cmd_val = select_first([read_files_command, ""])
  String star_tar_path = if defined(star_index_tar) then "~{star_index_tar}" else ""
  String genome_dir_path = if defined(genome_lib_dir) then "~{genome_lib_dir}" else ""

  command <<<
    set -eo pipefail

    mkdir -p inputs
    ln -sf "~{reference_fasta}" "inputs/~{ref_name}"
    ln -sf "~{reference_fasta_fai}" "inputs/~{ref_name}.fai"

    if [[ -n "~{star_tar_path}" ]]; then
      mkdir -p star_index_extracted
      tar -xzf "~{star_tar_path}" -C star_index_extracted
      if [[ -d star_index_extracted/star_index ]]; then
        genome_dir="star_index_extracted/star_index"
      else
        shopt -s nullglob
        top_entries=(star_index_extracted/*)
        if [[ "${#top_entries[@]}" -eq 1 && -d "${top_entries[0]}" ]]; then
          genome_dir="${top_entries[0]}"
        else
          genome_dir="star_index_extracted"
        fi
      fi
    elif [[ -n "~{genome_dir_path}" ]]; then
      genome_dir="~{genome_dir_path}"
    else
      echo "ERROR: Either star_index_tar or genome_lib_dir must be provided." >&2
      exit 1
    fi

    reads_arr=(~{sep(" ", quote(reads))})
    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun rna_fq2bam
      --ref "inputs/~{ref_name}"
      --genome-lib-dir "${genome_dir}"
      --output-dir .
      --out-bam "~{output_prefix}.~{output_fmt}"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    if [[ "~{single_ended}" == "true" ]]; then
      for fq in "${reads_arr[@]}"; do
        cmd+=(--in-se-fq "${fq}")
      done
    else
      if (( ${#reads_arr[@]} % 2 != 0 )); then
        echo "ERROR: Paired-end mode requires an even number of FASTQ files." >&2
        exit 1
      fi
      idx=0
      while (( idx < ${#reads_arr[@]} )); do
        cmd+=(--in-fq "${reads_arr[idx]}" "${reads_arr[idx + 1]}")
        idx=$((idx + 2))
      done
    fi

    if [[ -n "~{read_cmd_val}" ]]; then
      cmd+=(--read-files-command "~{read_cmd_val}")
    fi

    if [[ "~{qc_metrics}" == "true" ]]; then
      cmd+=(--out-qc-metrics-dir "~{output_prefix}_qc_metrics")
    fi

    if [[ "~{duplicate_metrics}" == "true" ]]; then
      cmd+=(--out-duplicate-metrics "~{output_prefix}.duplicate-metrics.txt")
    fi

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File bam = "~{output_prefix}.~{output_fmt}"
    File bai = "~{output_prefix}.~{output_fmt}.~{index_ext}"
    File? duplicate_metrics_file = if duplicate_metrics then "~{output_prefix}.duplicate-metrics.txt" else None
    File? chimeric_junction = "Chimeric.out.junction"
    Directory? qc_metrics_dir = if qc_metrics then "~{output_prefix}_qc_metrics" else None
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
