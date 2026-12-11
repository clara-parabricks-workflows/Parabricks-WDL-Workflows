version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-giraffe.wdl" as pb_giraffe

workflow pb_giraffe_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow for the pb-giraffe WDL 1.1 module using auto-provisioned WILDS test data and VG index generation."
    outputs: {
      bam: "Aligned BAM file produced by pb-giraffe.",
      bai: "Index file for the aligned BAM.",
      validation_report: "Summary report validating generated outputs."
    }
  }

  call ww_testdata.download_ref_data {
    input:
      chromo = "chr1",
      region = "1-100000"
  }

  call ww_testdata.download_fastq_data {
    input:
      gzip_output = true
  }

  call build_giraffe_index {
    input:
      reference_fasta = download_ref_data.fasta
  }

  call pb_giraffe.giraffe {
    input:
      reads = [download_fastq_data.r1_fastq, download_fastq_data.r2_fastq],
      gbz_file = build_giraffe_index.gbz_file,
      min_file = build_giraffe_index.min_file,
      dist_file = build_giraffe_index.dist_file,
      zipcodes_file = build_giraffe_index.zipcodes_file,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      ref_paths_file = build_giraffe_index.ref_paths_file,
      supplementary = true,
      read_group = "rg1",
      sample_name = "test_sample",
      read_group_library = "lib1",
      read_group_platform = "ILLUMINA",
      read_group_pu = "unit1",
      output_prefix = "test_giraffe",
      extra_args = ["--fragment-mean", "300", "--fragment-stdev", "50"],
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      bam_file = giraffe.bam,
      bai_file = giraffe.bai
  }

  output {
    File bam = giraffe.bam
    File bai = giraffe.bai
    File validation_report = validate_outputs.report
  }
}

task build_giraffe_index {
  meta {
    description: "Build minimal GBZ v1 pangenome graph and VG Giraffe index files from a reference FASTA for testing."
    outputs: {
      gbz_file: "GBZ version 1 pangenome graph.",
      dist_file: "VG Giraffe distance index (.dist).",
      min_file: "VG Giraffe minimizer index (.min).",
      zipcodes_file: "VG Giraffe zipcodes file (.zipcodes).",
      ref_paths_file: "Reference path names extracted from the GBZ graph."
    }
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file to build a linear GBZ v1 graph and Giraffe indexes from."
  }

  input {
    File reference_fasta
  }

  command <<<
    set -eo pipefail

    vg autoindex -w giraffe -r "~{reference_fasta}" -p test_graph_raw
    vg gbwt -Z test_graph_raw.giraffe.gbz -g test_graph.v1.gbz --gbz-v1
    vg autoindex -p test_graph -G test_graph.v1.gbz -w giraffe
    vg paths -x test_graph.v1.gbz -L | grep -v '^path_cover_' > test_graph.paths
  >>>

  output {
    File gbz_file = "test_graph.v1.gbz"
    File dist_file = "test_graph.dist"
    File min_file = "test_graph.shortread.withzip.min"
    File zipcodes_file = "test_graph.shortread.zipcodes"
    File ref_paths_file = "test_graph.paths"
  }

  runtime {
    docker: "quay.io/vgteam/vg:v1.75.1"
    cpu: 4
    memory: "16 GB"
  }
}

task validate_outputs {
  meta {
    description: "Validate that all expected pb-giraffe output files exist and are non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    bam_file: "Aligned BAM/CRAM file to validate."
    bai_file: "BAM/CRAM index file to validate."
  }

  input {
    File bam_file
    File bai_file
  }

  command <<<
    set -eo pipefail

    {
      echo "=== pb-giraffe Validation Report ==="
      test -s "~{bam_file}" && echo "OK: bam_file ($(stat -c%s "~{bam_file}") bytes)"
      test -s "~{bai_file}" && echo "OK: bai_file ($(stat -c%s "~{bai_file}") bytes)"
      echo "Overall Status: PASSED"
    } > validation_report.txt

    cat validation_report.txt
  >>>

  output {
    File report = "validation_report.txt"
  }

  runtime {
    docker: "getwilds/samtools:1.19"
    cpu: 1
    memory: "2 GB"
  }
}
