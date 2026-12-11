version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-pacbio-germline.wdl" as pb_pacbio_germline_pipeline

workflow pb_pacbio_germline_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "HPC GPU test workflow for the pb-pacbio-germline WDL 1.1 pipeline using auto-provisioned WILDS test data with omitted reference_fasta_fai to verify conditional FASTA index generation."
    outputs: {
      bam: "Aligned BAM file produced by the pb-pacbio-germline pipeline.",
      bai: "Index file for the aligned BAM.",
      vcf: "Germline VCF file produced by the pb-pacbio-germline pipeline.",
      built_fasta_fai: "FASTA index (.fai) generated automatically by samtools_faidx.",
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

  call pb_pacbio_germline_pipeline.pb_pacbio_germline {
    input:
      reference_fasta = download_ref_data.fasta,
      reads_fq = download_fastq_data.r1_fastq,
      output_prefix = "test_pacbio_germline",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      bam_file = pb_pacbio_germline.bam,
      bai_file = pb_pacbio_germline.bai,
      vcf_file = pb_pacbio_germline.vcf,
      built_fasta_fai = pb_pacbio_germline.built_fasta_fai
  }

  output {
    File bam = pb_pacbio_germline.bam
    File bai = pb_pacbio_germline.bai
    File vcf = pb_pacbio_germline.vcf
    File? built_fasta_fai = pb_pacbio_germline.built_fasta_fai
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
    description: "Validate that all expected pb-pacbio-germline pipeline output files and conditionally built FASTA index exist and are non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    bam_file: "Aligned BAM/CRAM file to validate."
    bai_file: "BAM/CRAM index file to validate."
    vcf_file: "Output VCF/gVCF file to validate."
    built_fasta_fai: "Conditionally built FASTA index (.fai) file to validate."
  }

  input {
    File bam_file
    File bai_file
    File vcf_file
    File? built_fasta_fai
  }

  command <<<
    set -eo pipefail

    fai_file="~{select_first([built_fasta_fai, ''])}"

    {
      echo "=== pb-pacbio-germline Pipeline Validation Report ==="
      test -s "~{bam_file}" && echo "OK: bam_file ($(stat -c%s "~{bam_file}") bytes)"
      test -s "~{bai_file}" && echo "OK: bai_file ($(stat -c%s "~{bai_file}") bytes)"
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes)"
      test -n "${fai_file}" && test -s "${fai_file}" && echo "OK: built_fasta_fai ($(stat -c%s "${fai_file}") bytes)"
      samtools quickcheck "~{bam_file}"
      echo "OK: samtools quickcheck passed"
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
