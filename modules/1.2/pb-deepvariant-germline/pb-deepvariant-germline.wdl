## NVIDIA Clara Parabricks WDL module for GPU-accelerated end-to-end germline
## variant calling (BWA-MEM + GATK preprocessing + DeepVariant) using
## `pbrun deepvariant_germline` (WDL 1.2).

version 1.2

task deepvariant_germline {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Aligns FASTQ reads with BWA-MEM, sorts alignments, marks duplicates, optionally performs BQSR, and calls germline variants using NVIDIA Clara Parabricks deepvariant_germline."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-deepvariant-germline/pb-deepvariant-germline.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted, duplicate-marked BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      vcf: "Output germline variant calls in VCF (.vcf.gz) or gVCF (.g.vcf.gz) format.",
      bqsr_table: "Optional Base Quality Score Recalibration (BQSR) report table generated when known_sites are provided.",
      duplicate_metrics_file: "Optional duplicate metrics file generated when duplicate_metrics is true.",
      qc_metrics_dir: "Optional QC metrics directory generated via pbrun collectmultiplemetrics when qc_metrics is true."
    }
    topic: "genomics,mapping,dna_polymorphism"
    species: "human,eukaryote,prokaryote,virus"
    operation: "sequence_alignment,variant_calling"
    input_sample_required: "reads:dna_sequence:fastq"
    input_sample_optional: "none"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "bwa_index_tar:data_index:tar_format,bwa_index_files:data_index:binary_format,bwa_index_dir:data_index:directory,known_sites:variation_data:vcf,interval_file:genomic_feature:bed"
    output_sample: "bam:nucleic_acid_sequence_alignment:bam,bai:data_index:bai,vcf:variation_data:vcf,bqsr_table:quality_control_report:text_format,duplicate_metrics_file:quality_control_report:text_format,qc_metrics_dir:quality_control_report:directory"
    output_reference: "none"
  }

  parameter_meta {
    reads: "Array of FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)."
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Reference genome FASTA index (.fai) file."
    bwa_index_tar: "Optional tarball containing BWA index files (.amb, .ann, .bwt, .pac, .sa); required unless bwa_index_dir or bwa_index_files is provided."
    bwa_index_files: "Optional array of pre-built local BWA index files (.amb, .ann, .bwt, .pac, .sa); takes precedence over bwa_index_tar."
    bwa_index_dir: "Optional directory containing pre-built local BWA index files (.amb, .ann, .bwt, .pac, .sa); takes precedence over bwa_index_files and bwa_index_tar."
    known_sites: "Optional array of known variant sites VCF/VCF.GZ files for Base Quality Score Recalibration (BQSR)."
    interval_file: "Optional array of interval files (.bed, .interval_list, .intervals, .list, .picard) restricting analysis regions."
    qc_metrics: "Set to true to run pbrun collectmultiplemetrics on the output BAM and output the QC metrics directory (default: false)."
    duplicate_metrics: "Set to true to output duplicate marking metrics (default: false)."
    gvcf: "Set to true to generate gVCF output (.g.vcf.gz) with --gvcf instead of VCF (.vcf.gz) (default: false)."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    single_ended: "Set to true if input reads are single-ended (default: false)."
    output_prefix: "Prefix for output filenames."
    extra_args: "Optional array of additional command-line arguments passed to pbrun deepvariant_germline."
    cpu_cores: "Number of CPU cores allocated for the task (default: 8)."
    memory_gb: "Memory allocated for the task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
  }

  input {
    Array[File] reads
    File reference_fasta
    File reference_fasta_fai
    File? bwa_index_tar
    Array[File]? bwa_index_files
    Directory? bwa_index_dir
    Array[File]? known_sites
    Array[File]? interval_file
    Boolean qc_metrics = false
    Boolean duplicate_metrics = false
    Boolean gvcf = false
    String output_fmt = "bam"
    Boolean single_ended = false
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
  String vcf_ext = if gvcf then "g.vcf.gz" else "vcf.gz"
  Array[File] bwa_index_file_list = select_first([bwa_index_files, []])
  Boolean has_bwa_index_files = length(bwa_index_file_list) > 0
  String bwa_index_dir_str = if defined(bwa_index_dir) then "~{select_first([bwa_index_dir])}" else ""
  String bwa_index_tar_str = if defined(bwa_index_tar) then "~{select_first([bwa_index_tar])}" else ""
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

    # Stage pre-built BWA index (directory, individual files, or tarball) alongside the reference FASTA in cwd
    if [[ -n "~{bwa_index_dir_str}" ]]; then
      while IFS= read -r -d '' idx_file; do
        ln -sf "$idx_file" "./$(basename "$idx_file")"
      done < <(find -L "~{bwa_index_dir_str}" -maxdepth 2 -type f \( -name "*.amb" -o -name "*.ann" -o -name "*.bwt" -o -name "*.pac" -o -name "*.sa" \) -print0)
    elif [[ "~{has_bwa_index_files}" == "true" ]]; then
      bwa_files=("~{sep('" "', bwa_index_file_list)}")
      for idx_file in "${bwa_files[@]}"; do
        ln -sf "$idx_file" "./$(basename "$idx_file")"
      done
    elif [[ -n "~{bwa_index_tar_str}" ]]; then
      mkdir -p bwa_index_extracted
      tar -xf "~{bwa_index_tar_str}" -C bwa_index_extracted
      while IFS= read -r -d '' idx_file; do
        mv -f "$idx_file" "./$(basename "$idx_file")"
      done < <(find bwa_index_extracted -type f \( -name "*.amb" -o -name "*.ann" -o -name "*.bwt" -o -name "*.pac" -o -name "*.sa" \) -print0)
    else
      echo "ERROR: One of bwa_index_dir, bwa_index_files, or bwa_index_tar must be provided." >&2
      exit 1
    fi

    ln -sf "~{reference_fasta}" "./${ref_name}"
    ln -sf "~{reference_fasta_fai}" "./${fai_name}"

    cmd=(
      pbrun deepvariant_germline
      --ref "./${ref_name}"
      --out-bam "~{output_prefix}.~{extension_bam}"
      --out-variants "~{output_prefix}.~{vcf_ext}"
      --num-gpus "~{num_gpus}"
      --monitor-usage
      --preserve-file-symlinks
    )

    reads_arr=("~{sep('" "', reads)}")
    if [[ "~{single_ended}" == "true" ]]; then
      for fq in "${reads_arr[@]}"; do
        cmd+=(--in-se-fq "$fq")
      done
    else
      if (( ${#reads_arr[@]} % 2 != 0 )); then
        echo "ERROR: Paired-end mode requires an even number of FASTQ files (got ${#reads_arr[@]})." >&2
        exit 1
      fi
      i=0
      while (( i < ${#reads_arr[@]} )); do
        cmd+=(--in-fq "${reads_arr[i]}" "${reads_arr[i+1]}")
        i=$((i + 2))
      done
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

    if [[ "~{duplicate_metrics}" == "true" ]]; then
      cmd+=(--out-duplicate-metrics "~{output_prefix}.duplicate-metrics.txt")
    fi

    if [[ "~{gvcf}" == "true" ]]; then
      cmd+=(--gvcf)
    fi

    if [[ "~{has_extra_args}" == "true" ]]; then
      extra_arr=("~{sep('" "', extra_args_list)}")
      cmd+=("${extra_arr[@]}")
    fi

    "${cmd[@]}"

    if [[ "~{qc_metrics}" == "true" ]]; then
      pbrun collectmultiplemetrics \
        --ref "./${ref_name}" \
        --bam "~{output_prefix}.~{extension_bam}" \
        --out-qc-metrics-dir "~{output_prefix}_qc_metrics" \
        --gen-all-metrics \
        --num-gpus "~{num_gpus}" \
        --preserve-file-symlinks
    fi
  >>>

  output {
    File bam = "~{output_prefix}.~{extension_bam}"
    File bai = "~{output_prefix}.~{extension_bam}.~{extension_bam_index}"
    File vcf = "~{output_prefix}.~{vcf_ext}"
    File? bqsr_table = if has_known_sites then "~{output_prefix}.table" else None
    File? duplicate_metrics_file = if duplicate_metrics then "~{output_prefix}.duplicate-metrics.txt" else None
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
