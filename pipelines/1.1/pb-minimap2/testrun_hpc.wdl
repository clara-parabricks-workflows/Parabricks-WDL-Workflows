version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-minimap2.wdl" as pb_minimap2_wf

workflow pb_minimap2_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "HPC GPU test workflow demonstrating the pb-minimap2 WDL 1.1 pipeline using WILDS test data"
    outputs: {
      bam: "Aligned BAM file produced by the pb-minimap2 pipeline",
      bai: "Index file for the aligned BAM",
      validation_report: "Validation report confirming aligned outputs exist and pass samtools quickcheck"
    }
  }

  call ww_testdata.download_ref_data {
    input:
      chromo = "chr1",
      region = "1-1000000"
  }

  call ww_testdata.download_fastq_data {
    input:
      gzip_output = true
  }

  call pb_minimap2_wf.pb_minimap2 {
    input:
      reference_fasta = download_ref_data.fasta,
      reads_fq = download_fastq_data.r1_fastq,
      output_prefix = "test_minimap2",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      bam = pb_minimap2.bam,
      bai = pb_minimap2.bai
  }

  output {
    File bam = pb_minimap2.bam
    File bai = pb_minimap2.bai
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
    description: "Validates that pb-minimap2 pipeline BAM and BAI outputs exist, are non-empty, and pass samtools quickcheck"
    outputs: {
      report: "Validation report summarizing pb-minimap2 pipeline output checks"
    }
  }

  parameter_meta {
    bam: "Aligned BAM or CRAM file to validate"
    bai: "Index file (.bai or .crai) to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File bam
    File bai
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    echo "=== pb-minimap2 Pipeline Validation Report ===" > validation_report.txt
    passed=true

    for f in "~{bam}" "~{bai}"; do
      if [[ -f "${f}" && -s "${f}" ]]; then
        size=$(stat -c%s "${f}")
        echo "OK: ${f} (${size} bytes)" >> validation_report.txt
      else
        echo "ERROR: Missing or empty file: ${f}" >> validation_report.txt
        passed=false
      fi
    done

    samtools quickcheck "~{bam}"
    read_count=$(samtools view -c "~{bam}")
    echo "BAM read count: ${read_count}" >> validation_report.txt

    if [[ "${passed}" == "true" ]]; then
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
