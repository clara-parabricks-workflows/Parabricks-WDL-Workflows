version 1.2

task rna_fq2bam {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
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
    input_reference_optional: "genome_lib_dir:data_index:directory,star_index_files:data_index:binary_format,star_index_tar:data_index:tar_format"
    output_sample: "bam:nucleic_acid_sequence_alignment:bam|cram,bai:data_index:bai|crai,duplicate_metrics_file:quality_report:textual_format,chimeric_junction:sequence_features:textual_format,qc_metrics_dir:quality_report:directory"
    output_reference: "none"
  }

  parameter_meta {
    reads: "Input RNA-Seq FASTQ files (pairs of R1/R2 files for paired-end, or individual files when single_ended is true)"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    genome_lib_dir: "Optional native STAR genome index directory; takes precedence over star_index_files and star_index_tar"
    star_index_files: "Optional array of pre-built local STAR genome index files (e.g., Genome, SA, SAindex, genomeParameters.txt, chr*.txt, sjdb*.tab); avoids tarball extraction and takes precedence over star_index_tar"
    star_index_tar: "Optional compressed tarball containing the STAR genome index (e.g., from WILDS ww-star build_index); required unless genome_lib_dir or star_index_files is provided"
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
    Array[File]? star_index_files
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
  String genome_dir_path = if defined(genome_lib_dir) then "~{select_first([genome_lib_dir])}" else ""
  Array[File] star_index_file_list = select_first([star_index_files, []])
  Boolean has_star_index_files = length(star_index_file_list) > 0
  String star_tar_path = if defined(star_index_tar) then "~{select_first([star_index_tar])}" else ""

  command <<<
    set -eo pipefail

    mkdir -p inputs
    ln -sf "~{reference_fasta}" "inputs/~{ref_name}"
    ln -sf "~{reference_fasta_fai}" "inputs/~{ref_name}.fai"

    if [[ -n "~{genome_dir_path}" ]]; then
      genome_dir="~{genome_dir_path}"
    elif [[ "~{has_star_index_files}" == "true" ]]; then
      mkdir -p star_index_staged
      star_files=(~{sep(" ", quote(star_index_file_list))})
      for idx_file in "${star_files[@]}"; do
        ln -sf "${idx_file}" "star_index_staged/$(basename "${idx_file}")"
      done
      genome_dir="star_index_staged"
    elif [[ -n "~{star_tar_path}" ]]; then
      mkdir -p star_index_extracted
      tar -xf "~{star_tar_path}" -C star_index_extracted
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
    else
      echo "ERROR: One of genome_lib_dir, star_index_files, or star_index_tar must be provided." >&2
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
