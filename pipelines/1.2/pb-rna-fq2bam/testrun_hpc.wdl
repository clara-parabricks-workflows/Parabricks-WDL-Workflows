version 1.2

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-rna-fq2bam.wdl" as pb_rna_fq2bam_wf

workflow pb_rna_fq2bam_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "HPC GPU test workflow demonstrating the pb-rna-fq2bam WDL 1.2 pipeline using WILDS test data"
    outputs: {
      bam: "Aligned RNA-Seq BAM file produced by the pb-rna-fq2bam pipeline",
      bai: "Index file for the aligned BAM file",
      duplicate_metrics_file: "Duplicate metrics report file",
      qc_metrics_dir: "Directory containing QC metrics",
      validation_report: "Validation report summarizing pb-rna-fq2bam pipeline output checks"
    }
  }

  call ww_testdata.download_ref_data {
    chromo = "chr1",
    region = "1-10000000"
  }

  call ww_testdata.download_fastq_data {
    gzip_output = true,
    prefix = "rna_test"
  }

  call pb_rna_fq2bam_wf.pb_rna_fq2bam {
    reads = [download_fastq_data.r1_fastq, download_fastq_data.r2_fastq],
    reference_fasta = download_ref_data.fasta,
    reference_gtf = download_ref_data.gtf,
    output_prefix = "rna_test",
    read_files_command = "zcat",
    qc_metrics = true,
    duplicate_metrics = true,
    genome_sa_index_nbases = 10,
    star_index_cpu_cores = 4,
    star_index_memory_gb = 16,
    cpu_cores = 8,
    memory_gb = 32,
    num_gpus = 1
  }

  call validate_outputs {
    bam = pb_rna_fq2bam.bam,
    bai = pb_rna_fq2bam.bai,
    duplicate_metrics_file = select_first([pb_rna_fq2bam.duplicate_metrics_file]),
    qc_metrics_dir = select_first([pb_rna_fq2bam.qc_metrics_dir])
  }

  output {
    File bam = pb_rna_fq2bam.bam
    File bai = pb_rna_fq2bam.bai
    File? duplicate_metrics_file = pb_rna_fq2bam.duplicate_metrics_file
    Directory? qc_metrics_dir = pb_rna_fq2bam.qc_metrics_dir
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
    description: "Validates that pb-rna-fq2bam pipeline output files and QC metrics directory exist, are non-empty, and pass samtools quickcheck"
    outputs: {
      report: "Validation report summarizing pb-rna-fq2bam pipeline output checks"
    }
  }

  parameter_meta {
    bam: "Aligned BAM file to validate"
    bai: "BAM index file to validate"
    duplicate_metrics_file: "Duplicate metrics file to validate"
    qc_metrics_dir: "QC metrics directory to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File bam
    File bai
    File duplicate_metrics_file
    Directory qc_metrics_dir
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    echo "=== pb-rna-fq2bam Pipeline Validation Report ===" > validation_report.txt
    passed=true

    for f in "~{bam}" "~{bai}" "~{duplicate_metrics_file}"; do
      if [[ -f "${f}" && -s "${f}" ]]; then
        size=$(stat -c%s "${f}")
        echo "OK: ${f} (${size} bytes)" >> validation_report.txt
      else
        echo "ERROR: Missing or empty file: ${f}" >> validation_report.txt
        passed=false
      fi
    done

    if [[ -d "~{qc_metrics_dir}" ]]; then
      metric_count=$(find "~{qc_metrics_dir}" -type f | wc -l)
      echo "OK: QC metrics dir (~{qc_metrics_dir}) with ${metric_count} files" >> validation_report.txt
    else
      echo "ERROR: Missing QC metrics directory: ~{qc_metrics_dir}" >> validation_report.txt
      passed=false
    fi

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

  requirements {
    container: docker_image
    cpu: 1
    memory: "2 GB"
  }
}
