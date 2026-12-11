version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-collectmultiplemetrics.wdl" as pb_collectmultiplemetrics

workflow collectmultiplemetrics_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks collectmultiplemetrics using WILDS test data"
    outputs: {
      qc_metrics_tar: "Compressed tarball containing generated QC metrics",
      validation_report: "Validation report confirming QC metrics files were generated"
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

  call pb_collectmultiplemetrics.collectmultiplemetrics {
    input:
      in_bam = download_bam_data.bam,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      output_prefix = "NA12878_chr1",
      gen_all_metrics = true,
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      qc_metrics_tar = collectmultiplemetrics.qc_metrics_tar
  }

  output {
    File qc_metrics_tar = collectmultiplemetrics.qc_metrics_tar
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
    description: "Validates that the pb-collectmultiplemetrics tarball exists and contains QC metric files"
    outputs: {
      report: "Validation report summarizing pb-collectmultiplemetrics output checks"
    }
  }

  parameter_meta {
    qc_metrics_tar: "QC metrics tarball to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File qc_metrics_tar
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    tar_file="~{qc_metrics_tar}"
    echo "=== pb-collectmultiplemetrics Validation Report ===" > validation_report.txt

    if [[ -f "${tar_file}" && -s "${tar_file}" ]]; then
      file_count=$(tar -tzf "${tar_file}" | wc -l)
      {
        echo "QC metrics tarball: ${tar_file}"
        echo "Archived entries: ${file_count}"
      } >> validation_report.txt
      if [[ "${file_count}" -gt 0 ]]; then
        echo "Overall Status: PASSED" >> validation_report.txt
      else
        echo "Overall Status: FAILED (empty archive)" >> validation_report.txt
        cat validation_report.txt
        exit 1
      fi
    else
      {
        echo "ERROR: Tarball missing or empty: ${tar_file}"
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
