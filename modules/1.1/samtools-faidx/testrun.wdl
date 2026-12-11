version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./samtools-faidx.wdl" as samtools_faidx_mod

workflow samtools_faidx_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Test workflow demonstrating samtools faidx FASTA indexing with WILDS test data"
    outputs: {
      fasta_fai: "Generated FASTA index (.fai) file",
      validation_report: "Validation report confirming the FASTA index is non-empty and well-formed"
    }
  }

  call ww_testdata.download_ref_data {
    input:
      chromo = "chr1",
      region = "1-100000"
  }

  call samtools_faidx_mod.samtools_faidx {
    input:
      reference_fasta = download_ref_data.fasta,
      cpu_cores = 2,
      memory_gb = 4
  }

  call validate_outputs {
    input:
      fasta_fai = samtools_faidx.fasta_fai
  }

  output {
    File fasta_fai = samtools_faidx.fasta_fai
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Validates that the samtools faidx output file exists, is non-empty, and has valid 5-column FAI format"
    outputs: {
      report: "Validation report summarizing samtools faidx output checks"
    }
  }

  parameter_meta {
    fasta_fai: "FASTA index (.fai) file to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File fasta_fai
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    fai_file="~{fasta_fai}"
    echo "=== samtools-faidx Validation Report ===" > validation_report.txt

    if [[ -f "${fai_file}" && -s "${fai_file}" ]]; then
      line_count=$(wc -l < "${fai_file}")
      col_count=$(awk -F'\t' 'NR==1 {print NF}' "${fai_file}")
      {
        echo "FAI file: ${fai_file}"
        echo "Contig entries: ${line_count}"
        echo "Columns in first row: ${col_count}"
      } >> validation_report.txt
      if [[ "${col_count}" -ne 5 ]]; then
        echo "Overall Status: FAILED (expected 5 tab-delimited columns)" >> validation_report.txt
        cat validation_report.txt
        exit 1
      fi
      echo "Overall Status: PASSED" >> validation_report.txt
    else
      {
        echo "FAI file missing or empty: ${fai_file}"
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
