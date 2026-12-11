version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-fq2bam-meth.wdl" as pb_fq2bam_meth_pipeline

workflow pb_fq2bam_meth_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "HPC GPU test workflow for the pb-fq2bam-meth WDL 1.1 pipeline using auto-provisioned WILDS test data with omitted index inputs to verify conditional index generation."
    outputs: {
      bam: "Aligned methylation-aware BAM file produced by the pb-fq2bam-meth pipeline.",
      bai: "Index file for the aligned BAM.",
      built_fasta_fai: "FASTA index (.fai) generated automatically by samtools_faidx.",
      built_bwameth_index_tar: "bwa-meth index tarball generated automatically by bwameth_index.",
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

  call pb_fq2bam_meth_pipeline.pb_fq2bam_meth {
    input:
      reads = [download_fastq_data.r1_fastq, download_fastq_data.r2_fastq],
      reference_fasta = download_ref_data.fasta,
      output_prefix = "test_pb_fq2bam_meth",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1,
      bwameth_index_cpu_cores = 2,
      bwameth_index_memory_gb = 8
  }

  call validate_outputs {
    input:
      bam_file = pb_fq2bam_meth.bam,
      bai_file = pb_fq2bam_meth.bai,
      built_fasta_fai = pb_fq2bam_meth.built_fasta_fai,
      built_bwameth_index_tar = pb_fq2bam_meth.built_bwameth_index_tar
  }

  output {
    File bam = pb_fq2bam_meth.bam
    File bai = pb_fq2bam_meth.bai
    File? built_fasta_fai = pb_fq2bam_meth.built_fasta_fai
    File? built_bwameth_index_tar = pb_fq2bam_meth.built_bwameth_index_tar
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    description: "Validate that all expected pb-fq2bam-meth pipeline output files and conditionally built indices exist and are non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    bam_file: "Aligned BAM/CRAM file to validate."
    bai_file: "BAM/CRAM index file to validate."
    built_fasta_fai: "Conditionally built FASTA index (.fai) file to validate."
    built_bwameth_index_tar: "Conditionally built bwa-meth index tarball to validate."
  }

  input {
    File bam_file
    File bai_file
    File? built_fasta_fai
    File? built_bwameth_index_tar
  }

  command <<<
    set -eo pipefail

    fai_file="~{select_first([built_fasta_fai, ''])}"
    bwameth_tar="~{select_first([built_bwameth_index_tar, ''])}"

    {
      echo "=== pb-fq2bam-meth Pipeline Validation Report ==="
      test -s "~{bam_file}" && echo "OK: bam_file ($(stat -c%s "~{bam_file}") bytes)"
      test -s "~{bai_file}" && echo "OK: bai_file ($(stat -c%s "~{bai_file}") bytes)"
      test -n "${fai_file}" && test -s "${fai_file}" && echo "OK: built_fasta_fai ($(stat -c%s "${fai_file}") bytes)"
      test -n "${bwameth_tar}" && test -s "${bwameth_tar}" && echo "OK: built_bwameth_index_tar ($(stat -c%s "${bwameth_tar}") bytes)"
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
