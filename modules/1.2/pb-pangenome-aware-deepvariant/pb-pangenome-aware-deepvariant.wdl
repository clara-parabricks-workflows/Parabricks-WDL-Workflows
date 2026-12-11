## NVIDIA Clara Parabricks WDL module for GPU-accelerated Pangenome-aware
## DeepVariant germline variant calling using
## `pbrun pangenome_aware_deepvariant` (WDL 1.2).

version 1.2

task pangenome_aware_deepvariant {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Calls germline variants from an aligned BAM/CRAM file using a pangenome reference graph (GBZ) with NVIDIA Clara Parabricks pangenome_aware_deepvariant."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-pangenome-aware-deepvariant/pb-pangenome-aware-deepvariant.wdl"
    outputs: {
      vcf: "Output germline variant calls in VCF (.vcf.gz) or gVCF (.g.vcf.gz) format."
    }
    topic: "genomics,dna_polymorphism"
    species: "human,eukaryote"
    operation: "variant_calling"
    input_sample_required: "in_bam:nucleic_acid_sequence_alignment:bam,in_bai:data_index:bai"
    input_sample_optional: "none"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai,pangenome_gbz:sequence_assembly:binary_format"
    input_reference_optional: "interval_file:genomic_feature:bed,pb_model_file:data:binary_format"
    output_sample: "vcf:variation_data:vcf"
    output_reference: "none"
  }

  parameter_meta {
    in_bam: "Input aligned, coordinate-sorted BAM or CRAM file."
    in_bai: "Index file (.bai or .crai) for the input BAM or CRAM file."
    reference_fasta: "Reference genome FASTA file."
    reference_fasta_fai: "Reference genome FASTA index (.fai) file."
    pangenome_gbz: "Pangenome reference graph file in GBZ format (--pangenome)."
    interval_file: "Optional array of BED interval files (.bed) restricting variant calling regions."
    pb_model_file: "Optional custom Parabricks TensorRT model (.eng) for pangenome_aware_deepvariant."
    sbx: "Set to true to enable Roche SBX mode (--sbx) for SBX-D/SBX-Fast BAM inputs (default: false)."
    output_prefix: "Prefix for output filenames."
    gvcf: "Set to true to emit gVCF output (.g.vcf.gz) instead of VCF (.vcf.gz) via --out-variants extension (default: false)."
    extra_args: "Optional array of additional command-line arguments passed to pbrun pangenome_aware_deepvariant."
    cpu_cores: "Number of CPU cores allocated for the task (default: 8)."
    memory_gb: "Memory allocated for the task in GB (default: 32)."
    num_gpus: "Number of GPUs to use for Parabricks execution (default: 1)."
    gpu_enabled: "Whether GPU acceleration is enabled in the execution requirements (default: true)."
    docker_image: "Container image URI for NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
  }

  input {
    File in_bam
    File in_bai
    File reference_fasta
    File reference_fasta_fai
    File pangenome_gbz
    Array[File]? interval_file
    File? pb_model_file
    Boolean sbx = false
    String output_prefix
    Boolean gvcf = false
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String vcf_ext = if gvcf then "g.vcf.gz" else "vcf.gz"
  Array[File] interval_files = select_first([interval_file, []])
  Array[String] extra_args_list = select_first([extra_args, []])
  Boolean has_intervals = length(interval_files) > 0
  Boolean has_extra_args = length(extra_args_list) > 0

  command <<<
    set -eo pipefail

    ref_name="$(basename "~{reference_fasta}")"
    fai_name="$(basename "~{reference_fasta_fai}")"
    bam_name="$(basename "~{in_bam}")"
    bai_name="$(basename "~{in_bai}")"

    ln -sf "~{reference_fasta}" "./${ref_name}"
    ln -sf "~{reference_fasta_fai}" "./${fai_name}"
    ln -sf "~{in_bam}" "./${bam_name}"
    ln -sf "~{in_bai}" "./${bai_name}"

    cmd=(
      pbrun pangenome_aware_deepvariant
      --ref "./${ref_name}"
      --pangenome "~{pangenome_gbz}"
      --in-bam "./${bam_name}"
      --out-variants "~{output_prefix}.~{vcf_ext}"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    if [[ "~{has_intervals}" == "true" ]]; then
      interval_arr=("~{sep('" "', interval_files)}")
      for iv in "${interval_arr[@]}"; do
        cmd+=(--interval-file "$iv")
      done
    fi

    if [[ -n "~{pb_model_file}" ]]; then
      cmd+=(--pb-model-file "~{pb_model_file}")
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
