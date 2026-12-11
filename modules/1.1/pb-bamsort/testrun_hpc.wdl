version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-bamsort.wdl" as pb_bamsort

workflow bamsort_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks bamsort using WILDS test data"
    outputs: {
      sorted_bam: "Coordinate-sorted output BAM file",
      sorted_bai: "Optional index file for the sorted BAM",
      validation_report: "Validation report confirming the sorted BAM is valid"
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
      output_prefix = "NA12878_chr1_sorted",
      sort_order = "coordinate",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      sorted_bam = bamsort.sorted_bam,
      sorted_bai = bamsort.sorted_bai
  }

  output {
    File sorted_bam = bamsort.sorted_bam
    File? sorted_bai = bamsort.sorted_bai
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
    description: "Validates that the Parabricks bamsort output BAM and optional index are valid"
    outputs: {
      report: "Validation report summarizing pb-bamsort output checks"
    }
  }

  parameter_meta {
    sorted_bam: "Sorted BAM file to validate"
    sorted_bai: "Optional BAM index (.bai) file to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File sorted_bam
    File? sorted_bai
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    bam_file="~{sorted_bam}"
    bai_file="~{select_first([sorted_bai, ''])}"
    echo "=== pb-bamsort Validation Report ===" > validation_report.txt

    if [[ -f "${bam_file}" && -s "${bam_file}" ]]; then
      samtools quickcheck "${bam_file}"
      total_reads=$(samtools view -c "${bam_file}")
      echo "Sorted BAM: ${bam_file}" >> validation_report.txt
      echo "Total reads: ${total_reads}" >> validation_report.txt
    else
      echo "Sorted BAM missing or empty: ${bam_file}" >> validation_report.txt
      echo "Overall Status: FAILED" >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

    if [[ -n "${bai_file}" ]]; then
      if [[ -f "${bai_file}" && -s "${bai_file}" ]]; then
        echo "Sorted BAI: ${bai_file}" >> validation_report.txt
      else
        echo "Sorted BAI missing or empty: ${bai_file}" >> validation_report.txt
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
