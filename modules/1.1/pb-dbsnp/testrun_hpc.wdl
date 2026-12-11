version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-dbsnp.wdl" as pb_dbsnp

workflow dbsnp_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks dbsnp variant annotation using WILDS test data"
    outputs: {
      annotated_vcf: "VCF file annotated with dbSNP rsIDs",
      validation_report: "Validation report confirming dbSNP annotation output is valid"
    }
  }

  call ww_testdata.download_dbsnp_vcf {
    input:
      region = "NC_000001.11:1-1000000",
      filter_name = "chr1"
  }

  call create_test_vcf {
    input:
      dbsnp_vcf = download_dbsnp_vcf.dbsnp_vcf
  }

  call pb_dbsnp.dbsnp {
    input:
      in_vcf = create_test_vcf.test_vcf,
      in_dbsnp_file = download_dbsnp_vcf.dbsnp_vcf,
      in_dbsnp_tbi = download_dbsnp_vcf.dbsnp_vcf_index,
      output_prefix = "chr1_test",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      annotated_vcf = dbsnp.annotated_vcf
  }

  output {
    File annotated_vcf = dbsnp.annotated_vcf
    File validation_report = validate_outputs.report
  }
}

task create_test_vcf {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Creates a small unannotated test VCF by stripping IDs from a slice of the downloaded dbSNP VCF"
    outputs: {
      test_vcf: "Unannotated test VCF containing chr1 variants without rsIDs"
    }
  }

  parameter_meta {
    dbsnp_vcf: "dbSNP VCF file used to derive test variant positions"
    docker_image: "Container image URI providing bcftools"
  }

  input {
    File dbsnp_vcf
    String docker_image = "getwilds/bcftools:1.19"
  }

  command <<<
    set -eo pipefail

    bcftools annotate -x ID "~{dbsnp_vcf}" | awk '/^#/ || count++ < 50' > test_input.vcf
  >>>

  output {
    File test_vcf = "test_input.vcf"
  }

  runtime {
    docker: docker_image
    cpu: 1
    memory: "2 GB"
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Validates that the pb-dbsnp output VCF exists, is non-empty, and contains VCF headers"
    outputs: {
      report: "Validation report summarizing pb-dbsnp output checks"
    }
  }

  parameter_meta {
    annotated_vcf: "Annotated VCF file produced by pb-dbsnp"
    docker_image: "Container image URI for validation"
  }

  input {
    File annotated_vcf
    String docker_image = "getwilds/bcftools:1.19"
  }

  command <<<
    set -eo pipefail

    vcf_file="~{annotated_vcf}"
    echo "=== pb-dbsnp Validation Report ===" > validation_report.txt

    if [[ -f "${vcf_file}" && -s "${vcf_file}" ]]; then
      variant_count=$(grep -cv "^#" "${vcf_file}" || true)
      {
        echo "Annotated VCF: ${vcf_file}"
        echo "Variant records: ${variant_count}"
      } >> validation_report.txt
      if grep -q "^##fileformat=VCF" "${vcf_file}"; then
        {
          echo "VCF header detected: yes"
          echo "Overall Status: PASSED"
        } >> validation_report.txt
      else
        {
          echo "ERROR: Missing ##fileformat=VCF header"
          echo "Overall Status: FAILED"
        } >> validation_report.txt
        cat validation_report.txt
        exit 1
      fi
    else
      {
        echo "ERROR: Output VCF missing or empty: ${vcf_file}"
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
