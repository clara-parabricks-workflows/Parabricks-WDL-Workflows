version 1.2

task bwameth_index {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Builds bwa-meth bisulfite reference index files from a reference FASTA and packages them into a compressed tarball"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/bwameth-index/bwameth-index.wdl"
    outputs: {
      bwameth_index_tar: "Compressed tarball containing the reference FASTA and bwa-meth index files"
    }
    topic: "genomics,epigenomics,mapping"
    species: "human,eukaryote,prokaryote,virus"
    operation: "indexing"
    input_sample_required: "none"
    input_sample_optional: "none"
    input_reference_required: "reference_fasta:dna_sequence:fasta"
    input_reference_optional: "none"
    output_sample: "none"
    output_reference: "bwameth_index_tar:data_index:tar_format"
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file to index with bwa-meth"
    extra_args: "Optional additional command-line arguments passed to bwameth.py index"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    docker_image: "Container image URI providing bwa-meth"
  }

  input {
    File reference_fasta
    Array[String]? extra_args
    Int cpu_cores = 4
    Int memory_gb = 8
    String docker_image = "josousa/bwa-meth:0.2.7"
  }

  String ref_name = basename(reference_fasta)

  command <<<
    set -eo pipefail

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    mkdir -p bwameth_index
    cp "~{reference_fasta}" "bwameth_index/~{ref_name}"
    bwameth.py index "bwameth_index/~{ref_name}" "${extra_args_arr[@]}"
    tar -czf bwameth_index.tar.gz bwameth_index/*
    rm -rf bwameth_index
  >>>

  output {
    File bwameth_index_tar = "bwameth_index.tar.gz"
  }

  requirements {
    container: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
  }
}
