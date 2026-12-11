version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-somatic.wdl" as pb_somatic_pipeline

workflow pb_somatic_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "HPC GPU test workflow for the pb-somatic WDL 1.1 pipeline using auto-provisioned WILDS test data with omitted index inputs to verify conditional index generation."
    outputs: {
      tumor_bam: "Aligned tumor BAM file produced by the pb-somatic pipeline.",
      tumor_bai: "Index file for the aligned tumor BAM.",
      vcf: "Somatic VCF file produced by the pb-somatic pipeline.",
      qc_metrics_tar: "Compressed tarball of QC metrics produced by the pb-somatic pipeline.",
      built_fasta_fai: "FASTA index (.fai) generated automatically by samtools_faidx.",
      built_bwa_index_tar: "BWA index tarball generated automatically by ww-bwa.",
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

  call pb_somatic_pipeline.pb_somatic {
    input:
      tumor_reads = [download_fastq_data.r1_fastq, download_fastq_data.r2_fastq],
      reference_fasta = download_ref_data.fasta,
      qc_metrics = true,
      output_prefix = "test_pb_somatic",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1,
      bwa_index_cpu_cores = 2,
      bwa_index_memory_gb = 8
  }

  call validate_outputs {
    input:
      tumor_bam = pb_somatic.tumor_bam,
      tumor_bai = pb_somatic.tumor_bai,
      vcf_file = pb_somatic.vcf,
      qc_metrics_tar = pb_somatic.qc_metrics_tar,
      built_fasta_fai = pb_somatic.built_fasta_fai,
      built_bwa_index_tar = pb_somatic.built_bwa_index_tar
  }

  output {
    File tumor_bam = pb_somatic.tumor_bam
    File tumor_bai = pb_somatic.tumor_bai
    File vcf = pb_somatic.vcf
    File? qc_metrics_tar = pb_somatic.qc_metrics_tar
    File? built_fasta_fai = pb_somatic.built_fasta_fai
    File? built_bwa_index_tar = pb_somatic.built_bwa_index_tar
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    description: "Validate that all expected pb-somatic pipeline output files and conditionally built indices exist and are non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    tumor_bam: "Aligned tumor BAM/CRAM file to validate."
    tumor_bai: "Tumor BAM/CRAM index file to validate."
    vcf_file: "Output somatic VCF file to validate."
    qc_metrics_tar: "Optional QC metrics tarball to validate."
    built_fasta_fai: "Conditionally built FASTA index (.fai) file to validate."
    built_bwa_index_tar: "Conditionally built BWA index tarball to validate."
  }

  input {
    File tumor_bam
    File tumor_bai
    File vcf_file
    File? qc_metrics_tar
    File? built_fasta_fai
    File? built_bwa_index_tar
  }

  command <<<
    set -eo pipefail

    qc_tar="~{select_first([qc_metrics_tar, ''])}"
    fai_file="~{select_first([built_fasta_fai, ''])}"
    bwa_tar="~{select_first([built_bwa_index_tar, ''])}"

    {
      echo "=== pb-somatic Pipeline Validation Report ==="
      test -s "~{tumor_bam}" && echo "OK: tumor_bam ($(stat -c%s "~{tumor_bam}") bytes)"
      test -s "~{tumor_bai}" && echo "OK: tumor_bai ($(stat -c%s "~{tumor_bai}") bytes)"
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes)"
      test -n "${qc_tar}" && test -s "${qc_tar}" && echo "OK: qc_metrics_tar ($(stat -c%s "${qc_tar}") bytes)"
      test -n "${fai_file}" && test -s "${fai_file}" && echo "OK: built_fasta_fai ($(stat -c%s "${fai_file}") bytes)"
      test -n "${bwa_tar}" && test -s "${bwa_tar}" && echo "OK: built_bwa_index_tar ($(stat -c%s "${bwa_tar}") bytes)"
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
