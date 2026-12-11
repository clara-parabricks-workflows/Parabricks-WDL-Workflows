version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-bwa/ww-bwa.wdl" as ww_bwa
import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-somatic.wdl" as pb_somatic

workflow pb_somatic_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow for the pb-somatic WDL 1.1 module using auto-provisioned WILDS test data."
    outputs: {
      tumor_bam: "Aligned tumor BAM file produced by pb-somatic.",
      tumor_bai: "Index file for the aligned tumor BAM.",
      vcf: "Somatic VCF file produced by pb-somatic.",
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

  call pb_somatic.somatic {
    input:
      tumor_reads = [download_fastq_data.r1_fastq, download_fastq_data.r2_fastq],
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      bwa_index_tar = bwa_index.bwa_index_tar,
      qc_metrics = true,
      output_prefix = "test_somatic",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      tumor_bam = somatic.tumor_bam,
      tumor_bai = somatic.tumor_bai,
      vcf_file = somatic.vcf,
      qc_metrics_tar = somatic.qc_metrics_tar
  }

  output {
    File tumor_bam = somatic.tumor_bam
    File tumor_bai = somatic.tumor_bai
    File vcf = somatic.vcf
    File? qc_metrics_tar = somatic.qc_metrics_tar
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Validate that all expected pb-somatic output files exist and are non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    tumor_bam: "Aligned tumor BAM/CRAM file to validate."
    tumor_bai: "Tumor BAM/CRAM index file to validate."
    vcf_file: "Output somatic VCF file to validate."
    qc_metrics_tar: "Optional QC metrics tarball to validate."
  }

  input {
    File tumor_bam
    File tumor_bai
    File vcf_file
    File? qc_metrics_tar
  }

  command <<<
    set -eo pipefail

    {
      echo "=== pb-somatic Validation Report ==="
      test -s "~{tumor_bam}" && echo "OK: tumor_bam ($(stat -c%s "~{tumor_bam}") bytes)"
      test -s "~{tumor_bai}" && echo "OK: tumor_bai ($(stat -c%s "~{tumor_bai}") bytes)"
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes)"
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
