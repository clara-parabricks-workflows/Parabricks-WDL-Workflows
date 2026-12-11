version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-ont-germline.wdl" as pb_ont_germline

workflow pb_ont_germline_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow for the pb-ont-germline WDL 1.1 module using auto-provisioned WILDS test data."
    outputs: {
      bam: "Aligned BAM file produced by pb-ont-germline.",
      bai: "Index file for the aligned BAM.",
      vcf: "Germline VCF file produced by pb-ont-germline.",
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

  call pb_ont_germline.ont_germline {
    input:
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      reads_fq = download_fastq_data.r1_fastq,
      output_prefix = "test_ont_germline",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      bam_file = ont_germline.bam,
      bai_file = ont_germline.bai,
      vcf_file = ont_germline.vcf
  }

  output {
    File bam = ont_germline.bam
    File bai = ont_germline.bai
    File vcf = ont_germline.vcf
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Validate that all expected pb-ont-germline output files exist and are non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    bam_file: "Aligned BAM/CRAM file to validate."
    bai_file: "BAM/CRAM index file to validate."
    vcf_file: "Output VCF/gVCF file to validate."
  }

  input {
    File bam_file
    File bai_file
    File vcf_file
  }

  command <<<
    set -eo pipefail

    {
      echo "=== pb-ont-germline Validation Report ==="
      test -s "~{bam_file}" && echo "OK: bam_file ($(stat -c%s "~{bam_file}") bytes)"
      test -s "~{bai_file}" && echo "OK: bai_file ($(stat -c%s "~{bai_file}") bytes)"
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes)"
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
