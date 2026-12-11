version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-prepon.wdl" as pb_prepon

workflow prepon_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks prepon Panel of Normals indexing using WILDS test data"
    outputs: {
      pon_vcf_out: "Panel of Normals bgzipped VCF staged alongside the index",
      pon_index: "Generated Parabricks .pon index file",
      validation_report: "Validation report confirming the .pon index was generated and is non-empty"
    }
  }

  call ww_testdata.download_gnomad_vcf {
    input:
      region = "1-10000000",
      filter_name = "chr1"
  }

  call pb_prepon.prepon {
    input:
      pon_vcf_gz = download_gnomad_vcf.gnomad_vcf,
      pon_vcf_tbi = download_gnomad_vcf.gnomad_vcf_index,
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      pon_vcf_out = prepon.pon_vcf_out,
      pon_index = prepon.pon_index
  }

  output {
    File pon_vcf_out = prepon.pon_vcf_out
    File pon_index = prepon.pon_index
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
    description: "Validates that the Parabricks prepon output VCF and .pon index exist and are non-empty"
    outputs: {
      report: "Validation report summarizing pb-prepon output checks"
    }
  }

  parameter_meta {
    pon_vcf_out: "Staged Panel of Normals VCF file to validate"
    pon_index: "Generated .pon index file to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File pon_vcf_out
    File pon_index
    String docker_image = "getwilds/bcftools:1.19"
  }

  command <<<
    set -eo pipefail

    pon_vcf="~{pon_vcf_out}"
    pon_idx="~{pon_index}"
    echo "=== pb-prepon Validation Report ===" > validation_report.txt

    if [[ -f "${pon_vcf}" && -s "${pon_vcf}" && -f "${pon_idx}" && -s "${pon_idx}" ]]; then
      vcf_size=$(wc -c < "${pon_vcf}")
      idx_size=$(wc -c < "${pon_idx}")
      {
        echo "PON VCF: ${pon_vcf} (${vcf_size} bytes)"
        echo "PON index: ${pon_idx} (${idx_size} bytes)"
        echo "Overall Status: PASSED"
      } >> validation_report.txt
    else
      echo "Expected PON VCF or .pon index missing/empty" >> validation_report.txt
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
