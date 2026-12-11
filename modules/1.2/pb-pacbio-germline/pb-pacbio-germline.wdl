## NVIDIA Clara Parabricks WDL module for GPU-accelerated PacBio HiFi long-read
## germline alignment and variant calling (minimap2 + DeepVariant) using
## `pbrun pacbio_germline` (WDL 1.2).

version 1.2

task pacbio_germline {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Aligns PacBio HiFi long reads with minimap2 and calls germline variants with DeepVariant using NVIDIA Clara Parabricks pacbio_germline."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-pacbio-germline/pb-pacbio-germline.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      vcf: "Output germline variant calls in VCF (.vcf.gz) or gVCF (.g.vcf.gz) format."
    }
    topic: "genomics,mapping,dna_polymorphism"
    species: "human,eukaryote,prokaryote,virus"
    operation: "sequence_alignment,variant_calling"
    input_sample_required: "none"
    input_sample_optional: "reads_fq:dna_sequence:fastq,reads_bam:nucleic_acid_sequence_alignment:bam"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "minimap2_index:data_index:binary_format,interval_file:genomic_feature:bed"
    output_sample: "bam:nucleic_acid_sequence_alignment:bam,bai:data_index:bai,vcf:variation_data:vcf"
    output_reference: "none"
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Reference genome FASTA index (.fai) file."
    reads_fq: "Optional input PacBio FASTQ/FASTQ.GZ file (mutually exclusive with reads_bam)."
    reads_bam: "Optional input PacBio BAM/CRAM file (mutually exclusive with reads_fq)."
    minimap2_index: "Optional pre-built minimap2 minimizer index (.mmi) file to reduce indexing time."
    interval_file: "Optional array of interval files (.bed, .interval_list, .intervals, .list, .picard) restricting analysis regions."
    output_prefix: "Prefix for output filenames."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    gvcf: "Set to true to generate gVCF output (.g.vcf.gz) with --gvcf instead of VCF (.vcf.gz) (default: false)."
    extra_args: "Optional array of additional command-line arguments passed to pbrun pacbio_germline."
    cpu_cores: "Number of CPU cores allocated for the task (default: 8)."
    memory_gb: "Memory allocated for the task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
  }

  input {
    File reference_fasta
    File reference_fasta_fai
    File? reads_fq
    File? reads_bam
    File? minimap2_index
    Array[File]? interval_file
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

    if [[ -n "~{reads_fq}" && -n "~{reads_bam}" ]]; then
      echo "ERROR: Specify either reads_fq or reads_bam, not both." >&2
      exit 1
    fi
    if [[ -z "~{reads_fq}" && -z "~{reads_bam}" ]]; then
      echo "ERROR: Either reads_fq or reads_bam must be provided." >&2
      exit 1
    fi

    ref_name="$(basename "~{reference_fasta}")"
    fai_name="$(basename "~{reference_fasta_fai}")"
    ln -sf "~{reference_fasta}" "./${ref_name}"
    ln -sf "~{reference_fasta_fai}" "./${fai_name}"

    cmd=(
      pbrun pacbio_germline
      --ref "./${ref_name}"
      --out-bam "~{output_prefix}.~{extension_bam}"
      --out-variants "~{output_prefix}.~{vcf_ext}"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    if [[ -n "~{reads_fq}" ]]; then
      cmd+=(--in-fq "~{reads_fq}")
    elif [[ -n "~{reads_bam}" ]]; then
      cmd+=(--in-bam "~{reads_bam}")
    fi

    if [[ -n "~{minimap2_index}" ]]; then
      cmd+=(--index "~{minimap2_index}")
    fi

    if [[ "~{has_intervals}" == "true" ]]; then
      interval_arr=("~{sep('" "', interval_files)}")
      for iv in "${interval_arr[@]}"; do
        cmd+=(--interval-file "$iv")
      done
    fi

    if [[ "~{gvcf}" == "true" ]]; then
      cmd+=(--gvcf)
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
