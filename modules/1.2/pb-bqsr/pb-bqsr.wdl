version 1.2

task bqsr {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Generates a Base Quality Score Recalibration (BQSR) report from an aligned BAM/CRAM file using NVIDIA Clara Parabricks bqsr"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-bqsr/pb-bqsr.wdl"
    outputs: {
      recal_table: "BQSR recalibration report table file"
    }
    topic: "genomics,sequence_analysis"
    species: "human,eukaryote,prokaryote,virus"
    operation: "base_quality_score_recalibration"
    input_sample_required: "in_bam:nucleic_acid_sequence_alignment:bam"
    input_sample_optional: "in_bai:data_index:bai,interval_file:genomic_intervals:bed"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai,known_sites:sequence_variations:vcf"
    input_reference_optional: "none"
    output_sample: "recal_table:quality_report:txt"
    output_reference: "none"
  }

  parameter_meta {
    in_bam: "Input aligned BAM or CRAM file"
    in_bai: "Optional index file (.bai or .crai) for the input BAM/CRAM"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    known_sites: "Array of known polymorphic site VCF/VCF.GZ files passed to --knownSites"
    output_prefix: "Prefix for the output BQSR recalibration report file"
    interval_file: "Optional array of interval files (BED, Picard interval_list, or GATK intervals) passed to --interval-file"
    extra_args: "Optional additional command-line arguments passed to pbrun bqsr"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File in_bam
    File? in_bai
    File reference_fasta
    File reference_fasta_fai
    Array[File] known_sites
    String output_prefix
    Array[File]? interval_file
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  String ref_name = basename(reference_fasta)
  String bam_name = basename(in_bam)

  command <<<
    set -eo pipefail

    mkdir -p inputs
    ln -sf "~{reference_fasta}" "inputs/~{ref_name}"
    ln -sf "~{reference_fasta_fai}" "inputs/~{ref_name}.fai"
    ln -sf "~{in_bam}" "inputs/~{bam_name}"

    in_bai_path="~{select_first([in_bai, ''])}"
    if [[ -n "${in_bai_path}" ]]; then
      if [[ "${in_bai_path}" == *.crai ]]; then
        ln -sf "${in_bai_path}" "inputs/~{bam_name}.crai"
      else
        ln -sf "${in_bai_path}" "inputs/~{bam_name}.bai"
      fi
    fi

    known_sites_arr=(~{sep(" ", quote(known_sites))})
    interval_files=(~{sep(" ", quote(select_first([interval_file, []])))})
    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun bqsr
      --ref "inputs/~{ref_name}"
      --in-bam "inputs/~{bam_name}"
      --out-recal-file "~{output_prefix}_recal.txt"
      --num-gpus "~{num_gpus}"
      --preserve-file-symlinks
    )

    for ks in "${known_sites_arr[@]}"; do
      cmd+=(--knownSites "${ks}")
    done

    for iv in "${interval_files[@]}"; do
      cmd+=(--interval-file "${iv}")
    done

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"
  >>>

  output {
    File recal_table = "~{output_prefix}_recal.txt"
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
