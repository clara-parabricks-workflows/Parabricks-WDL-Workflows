version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-bqsr.wdl" as pb_bqsr

workflow bqsr_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks bqsr using WILDS test data"
    outputs: {
      recal_table: "Generated BQSR recalibration table file",
      validation_report: "Validation report confirming the BQSR report is non-empty and well-formed"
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

  call ww_testdata.download_dbsnp_vcf {
    input:
      region = "NC_000001.11:1-10000000",
      filter_name = "chr1"
  }

  call pb_bqsr.bqsr {
    input:
      in_bam = download_bam_data.bam,
      in_bai = download_bam_data.bai,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      known_sites = [download_dbsnp_vcf.dbsnp_vcf],
      output_prefix = "NA12878_chr1",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      recal_table = bqsr.recal_table
  }

  output {
    File recal_table = bqsr.recal_table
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
    description: "Validates that the Parabricks bqsr recalibration report exists and is non-empty"
    outputs: {
      report: "Validation report summarizing pb-bqsr output checks"
    }
  }

  parameter_meta {
    recal_table: "BQSR recalibration table file to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File recal_table
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    recal_file="~{recal_table}"
    echo "=== pb-bqsr Validation Report ===" > validation_report.txt

    if [[ -f "${recal_file}" && -s "${recal_file}" ]]; then
      line_count=$(wc -l < "${recal_file}")
      echo "Recalibration table: ${recal_file}" >> validation_report.txt
      echo "Line count: ${line_count}" >> validation_report.txt
      if grep -q "^#:GATKReport" "${recal_file}"; then
        echo "GATKReport header detected: yes" >> validation_report.txt
      else
        echo "Overall Status: FAILED (missing GATKReport header)" >> validation_report.txt
        cat validation_report.txt
        exit 1
      fi
      echo "Overall Status: PASSED" >> validation_report.txt
    else
      echo "Recalibration table missing or empty: ${recal_file}" >> validation_report.txt
      echo "Overall Status: FAILED" >> validation_report.txt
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
