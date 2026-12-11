version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "../pb-bqsr/pb-bqsr.wdl" as pb_bqsr
import "./pb-applybqsr.wdl" as pb_applybqsr

workflow applybqsr_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks applybqsr using WILDS test data"
    outputs: {
      bam: "Recalibrated output BAM file",
      bai: "Index file for the recalibrated output BAM",
      validation_report: "Validation report confirming the recalibrated BAM and index are valid"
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

  call pb_applybqsr.applybqsr {
    input:
      in_bam = download_bam_data.bam,
      in_bai = download_bam_data.bai,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      in_recal_file = bqsr.recal_table,
      output_prefix = "NA12878_chr1_recal",
      output_fmt = "bam",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      bam = applybqsr.bam,
      bai = applybqsr.bai
  }

  output {
    File bam = applybqsr.bam
    File bai = applybqsr.bai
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
    description: "Validates that the Parabricks applybqsr BAM and index files exist and are valid"
    outputs: {
      report: "Validation report summarizing pb-applybqsr output checks"
    }
  }

  parameter_meta {
    bam: "Recalibrated BAM file to validate"
    bai: "Index file (.bai) for the recalibrated BAM"
    docker_image: "Container image URI for validation"
  }

  input {
    File bam
    File bai
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    bam_file="~{bam}"
    bai_file="~{bai}"
    echo "=== pb-applybqsr Validation Report ===" > validation_report.txt

    if [[ -f "${bam_file}" && -s "${bam_file}" ]]; then
      samtools quickcheck "${bam_file}"
      total_reads=$(samtools view -c "${bam_file}")
      echo "BAM file: ${bam_file}" >> validation_report.txt
      echo "Total reads: ${total_reads}" >> validation_report.txt
    else
      echo "BAM file missing or empty: ${bam_file}" >> validation_report.txt
      echo "Overall Status: FAILED" >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

    if [[ -f "${bai_file}" && -s "${bai_file}" ]]; then
      echo "BAI file: ${bai_file}" >> validation_report.txt
    else
      echo "BAI file missing or empty: ${bai_file}" >> validation_report.txt
      echo "Overall Status: FAILED" >> validation_report.txt
      cat validation_report.txt
      exit 1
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
