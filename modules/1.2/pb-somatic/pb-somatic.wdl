## NVIDIA Clara Parabricks WDL module for GPU-accelerated end-to-end somatic
## variant calling (BWA-MEM + MarkDuplicates + BQSR + Mutect2) using
## `pbrun somatic` (WDL 1.2).

version 1.2

task somatic {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Aligns tumor (and optional normal) FASTQ reads with BWA-MEM, marks duplicates, optionally performs BQSR, and calls somatic variants with Mutect2 using NVIDIA Clara Parabricks somatic."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-somatic/pb-somatic.wdl"
    outputs: {
      tumor_bam: "Aligned, coordinate-sorted, duplicate-marked tumor BAM or CRAM file.",
      tumor_bai: "Index file (.bai or .crai) for the tumor BAM or CRAM file.",
      normal_bam: "Optional aligned, coordinate-sorted, duplicate-marked normal BAM or CRAM file when normal_reads are provided.",
      normal_bai: "Optional index file (.bai or .crai) for the normal BAM or CRAM file.",
      vcf: "Output somatic variant calls in compressed VCF (.vcf.gz) format.",
      tumor_recal: "Optional tumor BQSR recalibration table generated when known_sites are provided.",
      normal_recal: "Optional normal BQSR recalibration table generated when both known_sites and normal_reads are provided.",
      qc_metrics_dir: "Optional QC metrics directory generated via pbrun collectmultiplemetrics when qc_metrics is true."
    }
    topic: "genomics,mapping,oncology,dna_polymorphism"
    species: "human,eukaryote"
    operation: "sequence_alignment,variant_calling"
    input_sample_required: "tumor_reads:dna_sequence:fastq"
    input_sample_optional: "normal_reads:dna_sequence:fastq"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "bwa_index_tar:data_index:tar_format,bwa_index_files:data_index:binary_format,bwa_index_dir:data_index:directory,known_sites:variation_data:vcf,interval_file:genomic_feature:bed,mutect_germline_resource:variation_data:vcf,mutect_alleles:variation_data:vcf"
    output_sample: "tumor_bam:nucleic_acid_sequence_alignment:bam,tumor_bai:data_index:bai,normal_bam:nucleic_acid_sequence_alignment:bam,normal_bai:data_index:bai,vcf:variation_data:vcf,tumor_recal:quality_control_report:text_format,normal_recal:quality_control_report:text_format,qc_metrics_dir:quality_control_report:directory"
    output_reference: "none"
  }

  parameter_meta {
    tumor_reads: "Array of tumor FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)."
    normal_reads: "Optional array of matched normal FASTQ files (R1/R2 pairs for paired-end, or one or more files for single-ended)."
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Reference genome FASTA index (.fai) file."
    bwa_index_tar: "Optional tarball containing BWA index files (.amb, .ann, .bwt, .pac, .sa); required unless bwa_index_dir or bwa_index_files is provided."
    bwa_index_files: "Optional array of pre-built local BWA index files (.amb, .ann, .bwt, .pac, .sa); takes precedence over bwa_index_tar."
    bwa_index_dir: "Optional directory containing pre-built local BWA index files (.amb, .ann, .bwt, .pac, .sa); takes precedence over bwa_index_files and bwa_index_tar."
    known_sites: "Optional array of known variant sites VCF/VCF.GZ files for Base Quality Score Recalibration (BQSR)."
    interval_file: "Optional array of interval files (.bed, .interval_list, .intervals, .list, .picard) restricting analysis regions."
    mutect_germline_resource: "Optional population VCF.GZ germline resource file containing allele fractions for Mutect2."
    mutect_alleles: "Optional VCF.GZ file of alleles to force-call in Mutect2 regardless of evidence."
    qc_metrics: "Set to true to run pbrun collectmultiplemetrics on output BAMs and return the QC metrics directory (default: false)."
    single_ended: "Set to true if input FASTQ reads are single-ended (default: false)."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    output_prefix: "Prefix for output filenames."
    extra_args: "Optional array of additional command-line arguments passed to pbrun somatic."
    cpu_cores: "Number of CPU cores allocated for the task (default: 8)."
    memory_gb: "Memory allocated for the task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
  }

  input {
    Array[File] tumor_reads
    Array[File]? normal_reads
    File reference_fasta
    File reference_fasta_fai
    File? bwa_index_tar
    Array[File]? bwa_index_files
    Directory? bwa_index_dir
    Array[File]? known_sites
    Array[File]? interval_file
    File? mutect_germline_resource
    File? mutect_alleles
    Boolean qc_metrics = false
    Boolean single_ended = false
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
  Array[File] bwa_index_file_list = select_first([bwa_index_files, []])
  Boolean has_bwa_index_files = length(bwa_index_file_list) > 0
  String bwa_index_dir_str = if defined(bwa_index_dir) then "~{select_first([bwa_index_dir])}" else ""
  String bwa_index_tar_str = if defined(bwa_index_tar) then "~{select_first([bwa_index_tar])}" else ""
  Array[File] normal_reads_files = select_first([normal_reads, []])
  Array[File] known_sites_files = select_first([known_sites, []])
  Array[File] interval_files = select_first([interval_file, []])
  Array[String] extra_args_list = select_first([extra_args, []])
  Boolean has_normal_reads = length(normal_reads_files) > 0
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
      pbrun somatic
      --ref "./${ref_name}"
      --out-tumor-bam "~{output_prefix}.tumor.~{extension_bam}"
      --out-vcf "~{output_prefix}.vcf.gz"
      --num-gpus "~{num_gpus}"
      --monitor-usage
      --preserve-file-symlinks
    )

    tumor_arr=("~{sep('" "', tumor_reads)}")
    if [[ "~{single_ended}" == "true" ]]; then
      for fq in "${tumor_arr[@]}"; do
        cmd+=(--in-se-tumor-fq "$fq")
      done
    else
      if (( ${#tumor_arr[@]} % 2 != 0 )); then
        echo "ERROR: Paired-end mode requires an even number of tumor FASTQ files (got ${#tumor_arr[@]})." >&2
        exit 1
      fi
      i=0
      while (( i < ${#tumor_arr[@]} )); do
        cmd+=(--in-tumor-fq "${tumor_arr[i]}" "${tumor_arr[i+1]}")
        i=$((i + 2))
      done
    fi

    if [[ "~{has_normal_reads}" == "true" ]]; then
      normal_arr=("~{sep('" "', normal_reads_files)}")
      if [[ "~{single_ended}" == "true" ]]; then
        for fq in "${normal_arr[@]}"; do
          cmd+=(--in-se-normal-fq "$fq")
        done
      else
        if (( ${#normal_arr[@]} % 2 != 0 )); then
          echo "ERROR: Paired-end mode requires an even number of normal FASTQ files (got ${#normal_arr[@]})." >&2
          exit 1
        fi
        i=0
        while (( i < ${#normal_arr[@]} )); do
          cmd+=(--in-normal-fq "${normal_arr[i]}" "${normal_arr[i+1]}")
          i=$((i + 2))
        done
      fi
      cmd+=(--out-normal-bam "~{output_prefix}.normal.~{extension_bam}")
    fi

    if [[ "~{has_known_sites}" == "true" ]]; then
      known_sites_arr=("~{sep('" "', known_sites_files)}")
      for ks in "${known_sites_arr[@]}"; do
        cmd+=(--knownSites "$ks")
      done
      cmd+=(--out-tumor-recal-file "~{output_prefix}.tumor.recal.table")
      if [[ "~{has_normal_reads}" == "true" ]]; then
        cmd+=(--out-normal-recal-file "~{output_prefix}.normal.recal.table")
      fi
    fi

    if [[ "~{has_intervals}" == "true" ]]; then
      interval_arr=("~{sep('" "', interval_files)}")
      for iv in "${interval_arr[@]}"; do
        cmd+=(--interval-file "$iv")
      done
    fi

    if [[ -n "~{mutect_germline_resource}" ]]; then
      cmd+=(--mutect-germline-resource "~{mutect_germline_resource}")
    fi

    if [[ -n "~{mutect_alleles}" ]]; then
      cmd+=(--mutect-alleles "~{mutect_alleles}")
    fi

    if [[ "~{has_extra_args}" == "true" ]]; then
      extra_arr=("~{sep('" "', extra_args_list)}")
      cmd+=("${extra_arr[@]}")
    fi

    "${cmd[@]}"

    if [[ "~{qc_metrics}" == "true" ]]; then
      mkdir -p "~{output_prefix}_qc_metrics/tumor"
      pbrun collectmultiplemetrics \
        --ref "./${ref_name}" \
        --bam "~{output_prefix}.tumor.~{extension_bam}" \
        --out-qc-metrics-dir "~{output_prefix}_qc_metrics/tumor" \
        --gen-all-metrics \
        --num-gpus "~{num_gpus}" \
        --preserve-file-symlinks
      if [[ "~{has_normal_reads}" == "true" ]]; then
        mkdir -p "~{output_prefix}_qc_metrics/normal"
        pbrun collectmultiplemetrics \
          --ref "./${ref_name}" \
          --bam "~{output_prefix}.normal.~{extension_bam}" \
          --out-qc-metrics-dir "~{output_prefix}_qc_metrics/normal" \
          --gen-all-metrics \
          --num-gpus "~{num_gpus}" \
          --preserve-file-symlinks
      fi
    fi
  >>>

  output {
    File tumor_bam = "~{output_prefix}.tumor.~{extension_bam}"
    File tumor_bai = "~{output_prefix}.tumor.~{extension_bam}.~{extension_bam_index}"
    File? normal_bam = if has_normal_reads then "~{output_prefix}.normal.~{extension_bam}" else None
    File? normal_bai = if has_normal_reads then "~{output_prefix}.normal.~{extension_bam}.~{extension_bam_index}" else None
    File vcf = "~{output_prefix}.vcf.gz"
    File? tumor_recal = if has_known_sites then "~{output_prefix}.tumor.recal.table" else None
    File? normal_recal = if (has_known_sites && has_normal_reads) then "~{output_prefix}.normal.recal.table" else None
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
