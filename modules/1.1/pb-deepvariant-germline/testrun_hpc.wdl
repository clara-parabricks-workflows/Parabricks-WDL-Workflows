version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-bwa/ww-bwa.wdl" as ww_bwa
import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-deepvariant-germline.wdl" as pb_deepvariant_germline

workflow pb_deepvariant_germline_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow for the pb-deepvariant-germline WDL 1.1 module using auto-provisioned WILDS test data."
    outputs: {
      bam: "Aligned BAM file produced by pb-deepvariant-germline.",
      bai: "Index file for the aligned BAM.",
      vcf: "Germline VCF file produced by pb-deepvariant-germline.",
      duplicate_metrics_file: "Duplicate metrics file produced by pb-deepvariant-germline.",
      qc_metrics_tar: "Compressed tarball of QC metrics produced when qc_metrics is true.",
      validation_report: "Summary report validating generated outputs."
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

  call ww_bwa.bwa_index {
    input:
      reference_fasta = download_ref_data.fasta,
      cpu_cores = 2,
      memory_gb = 8
  }

  call pb_deepvariant_germline.deepvariant_germline {
    input:
      reads = [download_fastq_data.r1_fastq, download_fastq_data.r2_fastq],
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      bwa_index_tar = bwa_index.bwa_index_tar,
      qc_metrics = true,
      duplicate_metrics = true,
      output_prefix = "test_deepvariant_germline",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      bam_file = deepvariant_germline.bam,
      bai_file = deepvariant_germline.bai,
      vcf_file = deepvariant_germline.vcf,
      duplicate_metrics_file = deepvariant_germline.duplicate_metrics_file,
      qc_metrics_tar = deepvariant_germline.qc_metrics_tar
  }

  output {
    File bam = deepvariant_germline.bam
    File bai = deepvariant_germline.bai
    File vcf = deepvariant_germline.vcf
    File? duplicate_metrics_file = deepvariant_germline.duplicate_metrics_file
    File? qc_metrics_tar = deepvariant_germline.qc_metrics_tar
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Validate that all expected pb-deepvariant-germline output files exist and are non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    bam_file: "Aligned BAM/CRAM file to validate."
    bai_file: "BAM/CRAM index file to validate."
    vcf_file: "Output VCF/gVCF file to validate."
    duplicate_metrics_file: "Optional duplicate metrics file to validate."
    qc_metrics_tar: "Optional QC metrics tarball to validate."
  }

  input {
    File bam_file
    File bai_file
    File vcf_file
    File? duplicate_metrics_file
    File? qc_metrics_tar
  }

  command <<<
    set -eo pipefail

    {
      echo "=== pb-deepvariant-germline Validation Report ==="
      test -s "~{bam_file}" && echo "OK: bam_file ($(stat -c%s "~{bam_file}") bytes)"
      test -s "~{bai_file}" && echo "OK: bai_file ($(stat -c%s "~{bai_file}") bytes)"
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes)"
      if [[ -n "~{duplicate_metrics_file}" ]]; then
        test -s "~{duplicate_metrics_file}" && echo "OK: duplicate_metrics_file ($(stat -c%s "~{duplicate_metrics_file}") bytes)"
      fi
      if [[ -n "~{qc_metrics_tar}" ]]; then
        test -s "~{qc_metrics_tar}" && echo "OK: qc_metrics_tar ($(stat -c%s "~{qc_metrics_tar}") bytes)"
      fi
      echo "Overall Status: PASSED"
    } > validation_report.txt

    cat validation_report.txt
  >>>

  output {
    File report = "validation_report.txt"
  }

  runtime {
    docker: "getwilds/samtools:1.19"
    cpu: 1
    memory: "2 GB"
  }
}
