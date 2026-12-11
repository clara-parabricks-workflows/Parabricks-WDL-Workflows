## NVIDIA Clara Parabricks WDL module for GPU-accelerated pangenome read
## alignment using `pbrun giraffe` (WDL 1.2).

version 1.2

task giraffe {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Aligns short-read FASTQ or single-end CRAM inputs to a pangenome graph using NVIDIA Clara Parabricks GPU-accelerated VG Giraffe (v4.8.0) with BAM/CRAM output and supplementary alignment support."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-giraffe/pb-giraffe.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      duplicate_metrics_file: "Optional duplicate metrics file generated when duplicate_metrics is true."
    }
    topic: "genomics,mapping"
    species: "human,eukaryote,prokaryote,virus"
    operation: "sequence_alignment,read_mapping"
    input_sample_required: "none"
    input_sample_optional: "reads:dna_sequence:fastq,in_se_cram:nucleic_acid_sequence_alignment:cram"
    input_reference_required: "gbz_file:data_index:binary_format,min_file:data_index:binary_format,dist_file:data_index:binary_format"
    input_reference_optional: "zipcodes_file:data_index:binary_format,reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai,ref_paths_file:data:text_format,in_cram_ref:dna_sequence:fasta"
    output_sample: "bam:nucleic_acid_sequence_alignment:bam,bai:data_index:bai,duplicate_metrics_file:quality_control_report:text_format"
    output_reference: "none"
  }

  parameter_meta {
    reads: "Array of input FASTQ files (2 files for paired-end or 1 file for single-ended); omit when using in_se_cram."
    gbz_file: "GBZ version 1 pangenome graph file (--gbz-name)."
    min_file: "VG Giraffe minimizer index (.min) file (--minimizer-name)."
    dist_file: "VG Giraffe distance index (.dist) file (--dist-name)."
    zipcodes_file: "VG Giraffe zipcodes (.zipcodes) index file (--zipcodes-name; required by Parabricks v4.8.0 unless supplied via extra_args)."
    reference_fasta: "Optional linear reference FASTA file (--ref; required for CRAM output or --run-ref-verification)."
    reference_fasta_fai: "Optional linear reference FASTA index (.fai) file (required when run_ref_verification is true)."
    ref_paths_file: "Optional file listing ordered reference paths in the GBZ graph (--ref-paths)."
    in_se_cram: "Optional single-end CRAM input file to align or re-align (--in-se-cram)."
    in_cram_ref: "Optional reference FASTA used to decode aligned reads in in_se_cram (--in-cram-ref)."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam'; 'cram' requires reference_fasta)."
    single_ended: "Set to true if FASTQ reads are single-ended (default: false)."
    supplementary: "Set to true to identify and report supplementary alignments via --supplementary (default: false)."
    run_ref_verification: "Set to true to verify reference_fasta (.fai + sequences) against the GBZ graph via --run-ref-verification (default: false)."
    duplicate_metrics: "Set to true to output duplicate marking metrics (default: false)."
    read_group: "Optional read group ID (--read-group)."
    sample_name: "Optional sample SM tag for read group (--sample)."
    read_group_library: "Optional library LB tag for read group (--read-group-library)."
    read_group_platform: "Optional platform PL tag for read group (--read-group-platform)."
    read_group_pu: "Optional platform unit PU tag for read group (--read-group-pu)."
    output_prefix: "Prefix for output filenames."
    extra_args: "Optional array of additional command-line arguments passed to pbrun giraffe."
    cpu_cores: "Number of CPU cores allocated for the task (default: 8)."
    memory_gb: "Memory allocated for the task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
  }

  input {
    Array[File] reads = []
    File gbz_file
    File min_file
    File dist_file
    File? zipcodes_file
    File? reference_fasta
    File? reference_fasta_fai
    File? ref_paths_file
    File? in_se_cram
    File? in_cram_ref
    String output_fmt = "bam"
    Boolean single_ended = false
    Boolean supplementary = false
    Boolean run_ref_verification = false
    Boolean duplicate_metrics = false
    String? read_group
    String? sample_name
    String? read_group_library
    String? read_group_platform
    String? read_group_pu
    String output_prefix
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String extension_bam = output_fmt
  String extension_bam_index = if output_fmt == "cram" then "crai" else "bai"
  Boolean has_reads = length(reads) > 0
  Array[String] extra_args_list = select_first([extra_args, []])
  Boolean has_extra_args = length(extra_args_list) > 0

  command <<<
    set -eo pipefail

    cmd=(
      pbrun giraffe
      --gbz-name "~{gbz_file}"
      --minimizer-name "~{min_file}"
      --dist-name "~{dist_file}"
      --out-bam "~{output_prefix}.~{extension_bam}"
      --num-gpus "~{num_gpus}"
      --monitor-usage
      --preserve-file-symlinks
    )

    if [[ -n "~{zipcodes_file}" ]]; then
      cmd+=(--zipcodes-name "~{zipcodes_file}")
    fi

    if [[ -n "~{ref_paths_file}" ]]; then
      cmd+=(--ref-paths "~{ref_paths_file}")
    fi

    if [[ "~{output_fmt}" == "cram" && -z "~{reference_fasta}" ]]; then
      echo "ERROR: CRAM output requires reference_fasta (--ref)." >&2
      exit 1
    fi

    if [[ -n "~{reference_fasta}" ]]; then
      ref_name="$(basename "~{reference_fasta}")"
      ln -sf "~{reference_fasta}" "./${ref_name}"
      if [[ -n "~{reference_fasta_fai}" ]]; then
        ln -sf "~{reference_fasta_fai}" "./$(basename "~{reference_fasta_fai}")"
      fi
      cmd+=(--ref "./${ref_name}")
    fi

    if [[ "~{run_ref_verification}" == "true" ]]; then
      cmd+=(--run-ref-verification)
    fi

    if [[ -n "~{in_se_cram}" ]]; then
      cmd+=(--in-se-cram "~{in_se_cram}")
      if [[ -n "~{in_cram_ref}" ]]; then
        cmd+=(--in-cram-ref "~{in_cram_ref}")
      fi
    elif [[ "~{has_reads}" == "true" ]]; then
      reads_arr=("~{sep('" "', reads)}")
      if [[ "~{single_ended}" == "true" ]]; then
        if (( ${#reads_arr[@]} != 1 )); then
          echo "ERROR: Single-ended giraffe requires exactly 1 FASTQ file (got ${#reads_arr[@]})." >&2
          exit 1
        fi
        cmd+=(--in-se-fq "${reads_arr[0]}")
      else
        if (( ${#reads_arr[@]} != 2 )); then
          echo "ERROR: Paired-end giraffe requires exactly 2 FASTQ files (got ${#reads_arr[@]})." >&2
          exit 1
        fi
        cmd+=(--in-fq "${reads_arr[0]}" "${reads_arr[1]}")
      fi
    else
      echo "ERROR: Must provide either reads or in_se_cram." >&2
      exit 1
    fi

    if [[ "~{supplementary}" == "true" ]]; then
      cmd+=(--supplementary)
    fi

    if [[ "~{duplicate_metrics}" == "true" ]]; then
      cmd+=(--out-duplicate-metrics "~{output_prefix}.duplicate-metrics.txt")
    fi

    if [[ -n "~{read_group}" ]]; then
      cmd+=(--read-group "~{read_group}")
    fi
    if [[ -n "~{sample_name}" ]]; then
      cmd+=(--sample "~{sample_name}")
    fi
    if [[ -n "~{read_group_library}" ]]; then
      cmd+=(--read-group-library "~{read_group_library}")
    fi
    if [[ -n "~{read_group_platform}" ]]; then
      cmd+=(--read-group-platform "~{read_group_platform}")
    fi
    if [[ -n "~{read_group_pu}" ]]; then
      cmd+=(--read-group-pu "~{read_group_pu}")
    fi

    if [[ "~{has_extra_args}" == "true" ]]; then
      extra_arr=("~{sep('" "', extra_args_list)}")
      cmd+=("${extra_arr[@]}")
    fi

    "${cmd[@]}"
  >>>

  output {
    File bam = "~{output_prefix}.~{extension_bam}"
    File bai = "~{output_prefix}.~{extension_bam}.~{extension_bam_index}"
    File? duplicate_metrics_file = if duplicate_metrics then "~{output_prefix}.duplicate-metrics.txt" else None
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
