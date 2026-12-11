version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-bam2fq.wdl" as pb_bam2fq

workflow bam2fq_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks bam2fq using WILDS test data"
    outputs: {
      out_fastq_1: "Converted forward (R1) gzipped FASTQ file",
      out_fastq_2: "Converted reverse (R2) gzipped FASTQ file",
      validation_report: "Validation report confirming the FASTQ outputs are valid gzip archives"
    }
  }

  call ww_testdata.download_bam_data {
    input:
      filename = "NA12878_chr1.bam"
  }

  call pb_bam2fq.bam2fq {
    input:
      in_bam = download_bam_data.bam,
      output_prefix = "NA12878_chr1",
      single_ended = false,
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      out_fastq_1 = bam2fq.out_fastq_1,
      out_fastq_2 = bam2fq.out_fastq_2
  }

  output {
    File out_fastq_1 = bam2fq.out_fastq_1
    File? out_fastq_2 = bam2fq.out_fastq_2
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Validates that the Parabricks bam2fq FASTQ output files exist, are non-empty, and are valid gzip archives"
    outputs: {
      report: "Validation report summarizing pb-bam2fq output checks"
    }
  }

  parameter_meta {
    out_fastq_1: "Primary gzipped FASTQ file to validate"
    out_fastq_2: "Optional mate gzipped FASTQ file to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File out_fastq_1
    File? out_fastq_2
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    fq1="~{out_fastq_1}"
    fq2="~{select_first([out_fastq_2, ''])}"
    echo "=== pb-bam2fq Validation Report ===" > validation_report.txt

    if [[ -f "${fq1}" && -s "${fq1}" ]]; then
      gzip -t "${fq1}"
      echo "FASTQ 1: ${fq1} (valid gzip)" >> validation_report.txt
    else
      echo "FASTQ 1 missing or empty: ${fq1}" >> validation_report.txt
      echo "Overall Status: FAILED" >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

    if [[ -n "${fq2}" ]]; then
      if [[ -f "${fq2}" && -s "${fq2}" ]]; then
        gzip -t "${fq2}"
        echo "FASTQ 2: ${fq2} (valid gzip)" >> validation_report.txt
      else
        echo "FASTQ 2 missing or empty: ${fq2}" >> validation_report.txt
        echo "Overall Status: FAILED" >> validation_report.txt
        cat validation_report.txt
        exit 1
      fi
    fi

    echo "Overall Status: PASSED" >> validation_report.txt
    cat validation_report.txt
  >>>

  output {
    File report = "validation_report.txt"
  }

  runtime {
    docker: docker_image
    cpu: 1
    memory: "2 GB"
  }
}
