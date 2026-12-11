version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "../pb-bamsort/pb-bamsort.wdl" as pb_bamsort
import "./pb-markdup.wdl" as pb_markdup

workflow markdup_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks markdup using WILDS test data"
    outputs: {
      marked_bam: "Duplicate-marked output BAM file",
      marked_bai: "Index file for the duplicate-marked output BAM",
      duplicate_metrics_file: "Duplicate metrics summary file",
      validation_report: "Validation report confirming the marked BAM, index, and metrics file are valid"
    }
  }

  call ww_testdata.download_ref_data {
    input:
      chromo = "chr1"
  }

  call ww_testdata.download_bam_data {
    input:
      filename = "NA12878_chr1.bam"
  }

  call pb_bamsort.bamsort {
    input:
      in_bam = download_bam_data.bam,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      output_prefix = "NA12878_chr1_qname",
      sort_order = "queryname",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call pb_markdup.markdup {
    input:
      in_bam = bamsort.sorted_bam,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      output_prefix = "NA12878_chr1_markdup",
      duplicate_metrics = true,
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      marked_bam = markdup.marked_bam,
      marked_bai = markdup.marked_bai,
      duplicate_metrics_file = markdup.duplicate_metrics_file
  }

  output {
    File marked_bam = markdup.marked_bam
    File marked_bai = markdup.marked_bai
    File? duplicate_metrics_file = markdup.duplicate_metrics_file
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
    description: "Validates that the Parabricks markdup output BAM, index, and duplicate metrics file exist and are valid"
    outputs: {
      report: "Validation report summarizing pb-markdup output checks"
    }
  }

  parameter_meta {
    marked_bam: "Duplicate-marked BAM file to validate"
    marked_bai: "BAM index (.bai) file to validate"
    duplicate_metrics_file: "Optional duplicate metrics file to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File marked_bam
    File marked_bai
    File? duplicate_metrics_file
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    bam_file="~{marked_bam}"
    bai_file="~{marked_bai}"
    metrics_file="~{select_first([duplicate_metrics_file, ''])}"
    echo "=== pb-markdup Validation Report ===" > validation_report.txt

    if [[ -f "${bam_file}" && -s "${bam_file}" ]]; then
      samtools quickcheck "${bam_file}"
      total_reads=$(samtools view -c "${bam_file}")
      echo "Marked BAM: ${bam_file}" >> validation_report.txt
      echo "Total reads: ${total_reads}" >> validation_report.txt
    else
      echo "Marked BAM missing or empty: ${bam_file}" >> validation_report.txt
      echo "Overall Status: FAILED" >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

    if [[ -f "${bai_file}" && -s "${bai_file}" ]]; then
      echo "Marked BAI: ${bai_file}" >> validation_report.txt
    else
      echo "Marked BAI missing or empty: ${bai_file}" >> validation_report.txt
      echo "Overall Status: FAILED" >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

    if [[ -n "${metrics_file}" ]]; then
      if [[ -f "${metrics_file}" && -s "${metrics_file}" ]]; then
        echo "Duplicate metrics: ${metrics_file}" >> validation_report.txt
      else
        echo "Duplicate metrics missing or empty: ${metrics_file}" >> validation_report.txt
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
