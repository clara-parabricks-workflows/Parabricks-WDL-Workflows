version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./bwameth-index.wdl" as bwameth_index_mod

workflow bwameth_index_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Test workflow demonstrating bwa-meth reference indexing with WILDS test data"
    outputs: {
      bwameth_index_tar: "Compressed tarball containing the generated bwa-meth index files",
      validation_report: "Validation report confirming all expected bwa-meth index files are present in the tarball"
    }
  }

  call ww_testdata.download_ref_data {
    input:
      chromo = "chr1",
      region = "1-100000"
  }

  call bwameth_index_mod.bwameth_index {
    input:
      reference_fasta = download_ref_data.fasta,
      cpu_cores = 4,
      memory_gb = 8
  }

  call validate_outputs {
    input:
      bwameth_index_tar = bwameth_index.bwameth_index_tar
  }

  output {
    File bwameth_index_tar = bwameth_index.bwameth_index_tar
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Validates that the bwa-meth index tarball exists, is non-empty, and contains expected index files"
    outputs: {
      report: "Validation report summarizing bwa-meth index tarball checks"
    }
  }

  parameter_meta {
    bwameth_index_tar: "Compressed bwa-meth index tarball to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File bwameth_index_tar
    String docker_image = "josousa/bwa-meth:0.2.7"
  }

  command <<<
    set -eo pipefail

    tar_file="~{bwameth_index_tar}"
    echo "=== bwameth-index Validation Report ===" > validation_report.txt

    if [[ ! -f "${tar_file}" || ! -s "${tar_file}" ]]; then
      {
        echo "Index tarball missing or empty: ${tar_file}"
        echo "Overall Status: FAILED"
      } >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

    tar_listing=$(tar -tzf "${tar_file}")
    file_count=$(printf '%s\n' "${tar_listing}" | wc -l)
    {
      echo "Index tarball: ${tar_file}"
      echo "Archived entries: ${file_count}"
    } >> validation_report.txt

    validation_passed=true
    for suffix in ".bwameth.c2t" ".bwameth.c2t.amb" ".bwameth.c2t.ann" ".bwameth.c2t.bwt" ".bwameth.c2t.pac" ".bwameth.c2t.sa"; do
      if grep -q "${suffix}$" <<< "${tar_listing}"; then
        echo "Found expected index file matching *${suffix}" >> validation_report.txt
      else
        echo "Missing expected index file matching *${suffix}" >> validation_report.txt
        validation_passed=false
      fi
    done

    if [[ "${validation_passed}" == "true" ]]; then
      echo "Overall Status: PASSED" >> validation_report.txt
    else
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
