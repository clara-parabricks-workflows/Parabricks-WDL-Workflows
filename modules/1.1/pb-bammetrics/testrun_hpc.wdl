version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-bammetrics.wdl" as pb_bammetrics

workflow bammetrics_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks bammetrics using WILDS test data"
    outputs: {
      metrics_file: "Generated whole-genome coverage and quality metrics report",
      validation_report: "Validation report confirming the bammetrics output is non-empty and well-formed"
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

  call pb_bammetrics.bammetrics {
    input:
      in_bam = download_bam_data.bam,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      output_prefix = "NA12878_chr1",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      metrics_file = bammetrics.metrics_file
  }

  output {
    File metrics_file = bammetrics.metrics_file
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
    description: "Validates that the pb-bammetrics output file exists and contains expected WGS metrics columns"
    outputs: {
      report: "Validation report summarizing pb-bammetrics output checks"
    }
  }

  parameter_meta {
    metrics_file: "WGS metrics file produced by pb-bammetrics"
    docker_image: "Container image URI for validation"
  }

  input {
    File metrics_file
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    mfile="~{metrics_file}"
    echo "=== pb-bammetrics Validation Report ===" > validation_report.txt

    if [[ -f "${mfile}" && -s "${mfile}" ]]; then
      line_count=$(wc -l < "${mfile}")
      {
        echo "Metrics file: ${mfile}"
        echo "Line count: ${line_count}"
      } >> validation_report.txt
      if grep -q "MEAN_COVERAGE" "${mfile}"; then
        {
          echo "WGS metrics header detected: yes"
          echo "Overall Status: PASSED"
        } >> validation_report.txt
      else
        {
          echo "ERROR: Missing expected MEAN_COVERAGE header"
          echo "Overall Status: FAILED"
        } >> validation_report.txt
        cat validation_report.txt
        exit 1
      fi
    else
      {
        echo "ERROR: Metrics file missing or empty: ${mfile}"
        echo "Overall Status: FAILED"
      } >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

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
