## NVIDIA Clara Parabricks WDL module for GPU-accelerated long-read alignment
## using `pbrun minimap2` (WDL 1.2).

version 1.2

task minimap2 {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Aligns long-read FASTQ or BAM/CRAM sequences to a reference genome and optionally runs BQSR using NVIDIA Clara Parabricks GPU-accelerated minimap2."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-minimap2/pb-minimap2.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      bqsr_table: "Optional Base Quality Score Recalibration (BQSR) report table generated when known_sites are provided."
    }
    topic: "genomics,mapping"
    species: "human,eukaryote,prokaryote,virus"
    operation: "sequence_alignment,read_mapping"
    input_sample_required: "none"
    input_sample_optional: "reads_fq:dna_sequence:fastq,reads_bam:nucleic_acid_sequence_alignment:bam"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "minimap2_index:data_index:binary_format,interval_file:genomic_feature:bed,known_sites:variation_data:vcf"
    output_sample: "bam:nucleic_acid_sequence_alignment:bam,bai:data_index:bai,bqsr_table:quality_control_report:text_format"
    output_reference: "none"
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Reference genome FASTA index (.fai) file."
    minimap2_index: "Optional pre-built minimap2 minimizer index (.mmi) file to reduce indexing time."
    reads_fq: "Optional input FASTQ file (.fastq or .fastq.gz) for alignment (provide either reads_fq or reads_bam)."
    reads_bam: "Optional input BAM or CRAM file for alignment (provide either reads_fq or reads_bam)."
    interval_file: "Optional array of interval files (.bed, .interval_list, .intervals, .list, .picard) restricting BQSR regions."
    known_sites: "Optional array of known variant sites VCF/VCF.GZ files for Base Quality Score Recalibration (BQSR)."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    output_prefix: "Prefix for output filenames."
    extra_args: "Optional array of additional command-line arguments passed to pbrun minimap2 (e.g., --preset map-hifi)."
    cpu_cores: "Number of CPU cores allocated for the task (default: 8)."
    memory_gb: "Memory allocated for the task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
  }

  input {
    File reference_fasta
    File reference_fasta_fai
    File? minimap2_index
    File? reads_fq
    File? reads_bam
    Array[File]? interval_file
    Array[File]? known_sites
    String output_fmt = "bam"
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
  Array[File] known_sites_files = select_first([known_sites, []])
  Array[File] interval_files = select_first([interval_file, []])
  Array[String] extra_args_list = select_first([extra_args, []])
  Boolean has_known_sites = length(known_sites_files) > 0
  Boolean has_intervals = length(interval_files) > 0
  Boolean has_extra_args = length(extra_args_list) > 0

  command <<<
    set -eo pipefail

    ref_name="$(basename "~{reference_fasta}")"
    fai_name="$(basename "~{reference_fasta_fai}")"

    ln -sf "~{reference_fasta}" "./${ref_name}"
    ln -sf "~{reference_fasta_fai}" "./${fai_name}"

    cmd=(
      pbrun minimap2
      --ref "./${ref_name}"
      --out-bam "~{output_prefix}.~{extension_bam}"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    if [[ -n "~{reads_fq}" ]]; then
      cmd+=(--in-fq "~{reads_fq}")
    elif [[ -n "~{reads_bam}" ]]; then
      cmd+=(--in-bam "~{reads_bam}")
    else
      echo "ERROR: Must provide either reads_fq or reads_bam." >&2
      exit 1
    fi

    if [[ -n "~{minimap2_index}" ]]; then
      cmd+=(--index "~{minimap2_index}")
    fi

    if [[ "~{has_known_sites}" == "true" ]]; then
      known_sites_arr=("~{sep('" "', known_sites_files)}")
      for ks in "${known_sites_arr[@]}"; do
        cmd+=(--knownSites "$ks")
      done
      cmd+=(--out-recal-file "~{output_prefix}.table")
    fi

    if [[ "~{has_intervals}" == "true" ]]; then
      interval_arr=("~{sep('" "', interval_files)}")
      for iv in "${interval_arr[@]}"; do
        cmd+=(--interval-file "$iv")
      done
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
    File? bqsr_table = if has_known_sites then "~{output_prefix}.table" else None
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
