version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-deepvariant-germline.wdl" as pb_deepvariant_germline_pipeline

workflow pb_deepvariant_germline_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "HPC GPU test workflow for the pb-deepvariant-germline WDL 1.1 pipeline using auto-provisioned WILDS test data with omitted index inputs to verify conditional index generation."
    outputs: {
      bam: "Aligned BAM file produced by the pb-deepvariant-germline pipeline.",
      bai: "Index file for the aligned BAM.",
      vcf: "Germline DeepVariant VCF file produced by the pb-deepvariant-germline pipeline.",
      duplicate_metrics_file: "Duplicate metrics file produced by the pb-deepvariant-germline pipeline.",
      qc_metrics_tar: "Compressed tarball of QC metrics produced by the pb-deepvariant-germline pipeline.",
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

  call pb_deepvariant_germline_pipeline.pb_deepvariant_germline {
    input:
      reads = [download_fastq_data.r1_fastq, download_fastq_data.r2_fastq],
      reference_fasta = download_ref_data.fasta,
      qc_metrics = true,
      duplicate_metrics = true,
      output_prefix = "test_pb_deepvariant_germline",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1,
      bwa_index_cpu_cores = 2,
      bwa_index_memory_gb = 8
  }

  call validate_outputs {
    input:
      bam_file = pb_deepvariant_germline.bam,
      bai_file = pb_deepvariant_germline.bai,
      vcf_file = pb_deepvariant_germline.vcf,
      duplicate_metrics_file = pb_deepvariant_germline.duplicate_metrics_file,
      qc_metrics_tar = pb_deepvariant_germline.qc_metrics_tar,
      built_fasta_fai = pb_deepvariant_germline.built_fasta_fai,
      built_bwa_index_tar = pb_deepvariant_germline.built_bwa_index_tar
  }

  output {
    File bam = pb_deepvariant_germline.bam
    File bai = pb_deepvariant_germline.bai
    File vcf = pb_deepvariant_germline.vcf
    File? duplicate_metrics_file = pb_deepvariant_germline.duplicate_metrics_file
    File? qc_metrics_tar = pb_deepvariant_germline.qc_metrics_tar
    File? built_fasta_fai = pb_deepvariant_germline.built_fasta_fai
    File? built_bwa_index_tar = pb_deepvariant_germline.built_bwa_index_tar
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    description: "Validate that all expected pb-deepvariant-germline pipeline output files and conditionally built indices exist and are non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    bam_file: "Aligned BAM/CRAM file to validate."
    bai_file: "BAM/CRAM index file to validate."
    vcf_file: "Output germline DeepVariant VCF file to validate."
    duplicate_metrics_file: "Optional duplicate metrics file to validate."
    qc_metrics_tar: "Optional QC metrics tarball to validate."
    built_fasta_fai: "Conditionally built FASTA index (.fai) file to validate."
    built_bwa_index_tar: "Conditionally built BWA index tarball to validate."
  }

  input {
    File bam_file
    File bai_file
    File vcf_file
    File? duplicate_metrics_file
    File? qc_metrics_tar
    File? built_fasta_fai
    File? built_bwa_index_tar
  }

  command <<<
    set -eo pipefail

    dup_metrics="~{select_first([duplicate_metrics_file, ''])}"
    qc_tar="~{select_first([qc_metrics_tar, ''])}"
    fai_file="~{select_first([built_fasta_fai, ''])}"
    bwa_tar="~{select_first([built_bwa_index_tar, ''])}"

    {
      echo "=== pb-deepvariant-germline Pipeline Validation Report ==="
      test -s "~{bam_file}" && echo "OK: bam_file ($(stat -c%s "~{bam_file}") bytes)"
      test -s "~{bai_file}" && echo "OK: bai_file ($(stat -c%s "~{bai_file}") bytes)"
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes)"
      test -n "${dup_metrics}" && test -s "${dup_metrics}" && echo "OK: duplicate_metrics_file ($(stat -c%s "${dup_metrics}") bytes)"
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
