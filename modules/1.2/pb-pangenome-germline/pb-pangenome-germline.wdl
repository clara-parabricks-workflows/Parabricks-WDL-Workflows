## NVIDIA Clara Parabricks WDL module for GPU-accelerated end-to-end pangenome
## germline variant calling (vg giraffe + Pangenome-aware DeepVariant) using
## `pbrun pangenome_germline` (WDL 1.2).

version 1.2

task pangenome_germline {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Aligns FASTQ reads to a pangenome graph with Giraffe and calls germline variants with Pangenome-aware DeepVariant using NVIDIA Clara Parabricks pangenome_germline."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-pangenome-germline/pb-pangenome-germline.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted, duplicate-marked BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      vcf: "Output germline variant calls in VCF (.vcf.gz) or gVCF (.g.vcf.gz) format."
    }
    topic: "genomics,mapping,dna_polymorphism"
    species: "human,eukaryote"
    operation: "sequence_alignment,variant_calling"
    input_sample_required: "reads:dna_sequence:fastq"
    input_sample_optional: "none"
    input_reference_required: "gbz_file:sequence_assembly:binary_format,min_file:data_index:binary_format,dist_file:data_index:binary_format,zipcodes_file:data_index:binary_format,ref_paths:data:text_format,reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "interval_file:genomic_feature:bed"
    output_sample: "bam:nucleic_acid_sequence_alignment:bam,bai:data_index:bai,vcf:variation_data:vcf"
    output_reference: "none"
  }

  parameter_meta {
    reads: "Array of FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)."
    gbz_file: "Pangenome graph file in GBZ format (--gbz-name)."
    min_file: "Minimizer index file for Giraffe alignment (--minimizer-name)."
    dist_file: "Distance index file for Giraffe clustering (--dist-name)."
    zipcodes_file: "Zipcodes index file for Giraffe clustering (--zipcodes-name)."
    ref_paths: "Ordered list of reference paths in the graph (--ref-paths), matching contigs in reference_fasta."
    reference_fasta: "Reference genome FASTA extracted from the pangenome graph (--ref)."
    reference_fasta_fai: "Reference genome FASTA index (.fai) file."
    interval_file: "Optional array of BED interval files (.bed) restricting variant calling regions."
    single_ended: "Set to true if input FASTQ reads are single-ended (default: false)."
    run_ref_verification: "Set to true to enable pre-flight reference FASTA vs GBZ graph verification (--run-ref-verification) (default: false)."
    sbx: "Set to true to enable Roche SBX mode (--sbx) (default: false)."
    output_prefix: "Prefix for output filenames."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    gvcf: "Set to true to emit gVCF output (.g.vcf.gz) instead of VCF (.vcf.gz) via --out-variants extension (default: false)."
    extra_args: "Optional array of additional command-line arguments passed to pbrun pangenome_germline."
    cpu_cores: "Number of CPU cores allocated for the task (default: 8)."
    memory_gb: "Memory allocated for the task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
  }

  input {
    Array[File] reads
    File gbz_file
    File min_file
    File dist_file
    File zipcodes_file
    File ref_paths
    File reference_fasta
    File reference_fasta_fai
    Array[File]? interval_file
    Boolean single_ended = false
    Boolean run_ref_verification = false
    Boolean sbx = false
    String output_prefix
    String output_fmt = "bam"
    Boolean gvcf = false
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
  Array[File] interval_files = select_first([interval_file, []])
  Array[String] extra_args_list = select_first([extra_args, []])
  Boolean has_intervals = length(interval_files) > 0
  Boolean has_extra_args = length(extra_args_list) > 0

  command <<<
    set -eo pipefail

    ref_name="$(basename "~{reference_fasta}")"
    fai_name="$(basename "~{reference_fasta_fai}")"
    ln -sf "~{reference_fasta}" "./${ref_name}"
    ln -sf "~{reference_fasta_fai}" "./${fai_name}"

    cmd=(
      pbrun pangenome_germline
      --ref "./${ref_name}"
      --gbz-name "~{gbz_file}"
      --minimizer-name "~{min_file}"
      --dist-name "~{dist_file}"
      --zipcodes-name "~{zipcodes_file}"
      --ref-paths "~{ref_paths}"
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

    if [[ "~{has_intervals}" == "true" ]]; then
      interval_arr=("~{sep('" "', interval_files)}")
      for iv in "${interval_arr[@]}"; do
        cmd+=(--interval-file "$iv")
      done
    fi

    if [[ "~{run_ref_verification}" == "true" ]]; then
      cmd+=(--run-ref-verification)
    fi

    if [[ "~{sbx}" == "true" ]]; then
      cmd+=(--sbx)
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
    File vcf = "~{output_prefix}.~{vcf_ext}"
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
