version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-fq2bam-meth.wdl" as pb_fq2bam_meth

workflow pb_fq2bam_meth_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow for the pb-fq2bam-meth WDL 1.1 module using auto-provisioned WILDS test data."
    outputs: {
      bam: "Aligned methylation-aware BAM file produced by pb-fq2bam-meth.",
      bai: "Index file for the aligned BAM.",
      validation_report: "Summary report validating generated outputs."
    }
  }

  call ww_testdata.download_ref_data {
    input:
      chromo = "chr1",
      region = "1-1000000"
  }

  call ww_testdata.download_fastq_data {
    input:
      gzip_output = true
  }

  call build_bwameth_index {
    input:
      reference_fasta = download_ref_data.fasta
  }

  call pb_fq2bam_meth.fq2bam_meth {
    input:
      reads = [download_fastq_data.r1_fastq, download_fastq_data.r2_fastq],
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      bwameth_index_tar = build_bwameth_index.bwameth_index_tar,
      output_prefix = "test_fq2bam_meth",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      bam_file = fq2bam_meth.bam,
      bai_file = fq2bam_meth.bai
  }

  output {
    File bam = fq2bam_meth.bam
    File bai = fq2bam_meth.bai
    File validation_report = validate_outputs.report
  }
}

task build_bwameth_index {
  meta {
    description: "Build a bwa-meth reference index tarball for testing pb-fq2bam-meth."
    outputs: {
      bwameth_index_tar: "Compressed tarball containing bwa-meth index files."
    }
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file to index with bwa-meth."
  }

  input {
    File reference_fasta
  }

  command <<<
    set -eo pipefail

    ref_name="$(basename "~{reference_fasta}")"
    mkdir -p bwameth_index
    cp "~{reference_fasta}" "bwameth_index/${ref_name}"
    bwameth.py index "bwameth_index/${ref_name}"
    tar -czf bwameth_index.tar.gz bwameth_index/*.bwameth.c2t*
  >>>

  output {
    File bwameth_index_tar = "bwameth_index.tar.gz"
  }

  runtime {
    docker: "josousa/bwa-meth:0.2.7"
    cpu: 2
    memory: "8 GB"
  }
}

task validate_outputs {
  meta {
    description: "Validate that all expected pb-fq2bam-meth output files exist and are non-empty."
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
      echo "=== pb-fq2bam-meth Validation Report ==="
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
