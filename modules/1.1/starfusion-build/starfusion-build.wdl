version 1.1

task starfusion_build {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Builds a CTAT/STAR-Fusion genome library using prep_genome_lib.pl and packages it into a compressed tarball"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/starfusion-build/starfusion-build.wdl"
    outputs: {
      genome_lib_tar: "Compressed tarball containing the built CTAT/STAR-Fusion genome library directory"
    }
    topic: "transcriptomics,gene_expression,oncology"
    species: "human,eukaryote"
    operation: "indexing"
    input_sample_required: "none"
    input_sample_optional: "none"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_gtf:gene_annotation:gtf,fusion_annot_lib:gene_annotation:tsv,annot_filter_rule:data:text"
    input_reference_optional: "none"
    output_sample: "none"
    output_reference: "genome_lib_tar:data_index:tar_format"
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file"
    reference_gtf: "Reference gene annotation GTF file"
    fusion_annot_lib: "CTAT fusion annotation library file (e.g., CTAT_HumanFusionLib.dat.gz)"
    annot_filter_rule: "STAR-Fusion annotation filter rule file (e.g., AnnotFilterRule.pm)"
    pfam_db: "Pfam database name or path passed to --pfam_db (default: current)"
    dfam_db: "Dfam database name or path passed to --dfam_db (default: human)"
    genome_lib_dir_name: "Name of the output CTAT genome library directory and archive prefix"
    extra_args: "Optional additional command-line arguments passed to prep_genome_lib.pl"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    docker_image: "Container image URI providing STAR-Fusion prep_genome_lib.pl and dependencies"
  }

  input {
    File reference_fasta
    File reference_gtf
    File fusion_annot_lib
    File annot_filter_rule
    String pfam_db = "current"
    String dfam_db = "human"
    String genome_lib_dir_name = "ctat_genome_lib_build_dir"
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    String docker_image = "community.wave.seqera.io/library/dfam_hmmer_minimap2_star-fusion:e285bb3eb373b9a7"
  }

  command <<<
    set -eo pipefail

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    prep_genome_lib.pl \
      --genome_fa "~{reference_fasta}" \
      --gtf "~{reference_gtf}" \
      --dfam_db "~{dfam_db}" \
      --pfam_db "~{pfam_db}" \
      --fusion_annot_lib "~{fusion_annot_lib}" \
      --annot_filter_rule "~{annot_filter_rule}" \
      --CPU "~{cpu_cores}" \
      --output_dir "~{genome_lib_dir_name}" \
      "${extra_args_arr[@]}"

    tar -czf "~{genome_lib_dir_name}.tar.gz" "~{genome_lib_dir_name}"
    rm -rf "~{genome_lib_dir_name}"
  >>>

  output {
    File genome_lib_tar = "~{genome_lib_dir_name}.tar.gz"
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
  }
}
