version 1.1

import "./pb-starfusion.wdl" as pb_starfusion_wf

workflow pb_starfusion_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "HPC GPU test workflow demonstrating the pb-starfusion WDL 1.1 pipeline using nf-core minigenome test data"
    outputs: {
      bam: "Aligned RNA-Seq BAM file produced by the pb-starfusion pipeline",
      bai: "Index file for the aligned BAM file",
      out_dir_tar: "Compressed tarball containing STAR-Fusion output files",
      validation_report: "Validation report summarizing pb-starfusion pipeline output checks"
    }
  }

  call download_test_data {
    input:
      cpu_cores = 1,
      memory_gb = 4
  }

  call pb_starfusion_wf.pb_starfusion {
    input:
      reads = [download_test_data.reads_fq],
      reference_fasta = download_test_data.reference_fasta,
      reference_gtf = download_test_data.reference_gtf,
      fusion_annot_lib = download_test_data.fusion_annot_lib,
      annot_filter_rule = download_test_data.annot_filter_rule,
      output_prefix = "starfusion_test",
      single_ended = true,
      genome_sa_index_nbases = 10,
      star_index_cpu_cores = 4,
      star_index_memory_gb = 16,
      starfusion_build_cpu_cores = 4,
      starfusion_build_memory_gb = 16,
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      bam = pb_starfusion.bam,
      bai = pb_starfusion.bai,
      out_dir_tar = pb_starfusion.out_dir_tar
  }

  output {
    File bam = pb_starfusion.bam
    File bai = pb_starfusion.bai
    File out_dir_tar = pb_starfusion.out_dir_tar
    File validation_report = validate_outputs.report
  }
}

task download_test_data {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Downloads nf-core STAR-Fusion minigenome reference assets and test RNA-Seq FASTQ reads"
    outputs: {
      reference_fasta: "Mini human reference genome FASTA file",
      reference_gtf: "Mini human gene annotation GTF file",
      fusion_annot_lib: "Mini CTAT fusion annotation library file",
      annot_filter_rule: "STAR-Fusion annotation filter rule file",
      reads_fq: "Test RNA-Seq gzipped FASTQ file"
    }
  }

  parameter_meta {
    cpu_cores: "Number of CPU cores allocated for downloading test data"
    memory_gb: "Memory allocated for downloading test data in GB"
    docker_image: "Container image URI providing wget"
  }

  input {
    Int cpu_cores = 1
    Int memory_gb = 4
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    base_url="https://raw.githubusercontent.com/nf-core/test-datasets/modules/data/genomics/homo_sapiens"
    wget -q --no-check-certificate -O minigenome.fa "${base_url}/genome/minigenome.fa"
    wget -q --no-check-certificate -O minigenome.gtf "${base_url}/genome/minigenome.gtf"
    wget -q --no-check-certificate -O CTAT_HumanFusionLib.mini.dat.gz "${base_url}/genome/CTAT_HumanFusionLib.mini.dat.gz"
    wget -q --no-check-certificate -O test_starfusion.annotfilterrule.pm "${base_url}/rnaseq/test_starfusion.annotfilterrule.pm"
    wget -q --no-check-certificate -O test_starfusion_rnaseq_1.fastq.gz "${base_url}/genome/test_starfusion_rnaseq_1.fastq.gz"
  >>>

  output {
    File reference_fasta = "minigenome.fa"
    File reference_gtf = "minigenome.gtf"
    File fusion_annot_lib = "CTAT_HumanFusionLib.mini.dat.gz"
    File annot_filter_rule = "test_starfusion.annotfilterrule.pm"
    File reads_fq = "test_starfusion_rnaseq_1.fastq.gz"
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Validates that pb-starfusion pipeline BAM, BAI, and STAR-Fusion output tarball exist and are non-empty"
    outputs: {
      report: "Validation report summarizing pb-starfusion pipeline output checks"
    }
  }

  parameter_meta {
    bam: "Aligned RNA-Seq BAM file to validate"
    bai: "BAM index file to validate"
    out_dir_tar: "STAR-Fusion output tarball to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File bam
    File bai
    File out_dir_tar
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    echo "=== pb-starfusion Pipeline Validation Report ===" > validation_report.txt
    passed=true

    for f in "~{bam}" "~{bai}" "~{out_dir_tar}"; do
      if [[ -f "${f}" && -s "${f}" ]]; then
        size=$(stat -c%s "${f}")
        echo "OK: ${f} (${size} bytes)" >> validation_report.txt
      else
        echo "ERROR: Missing or empty file: ${f}" >> validation_report.txt
        passed=false
      fi
    done

    samtools quickcheck "~{bam}"
    file_count=$(tar -tzf "~{out_dir_tar}" | wc -l)
    echo "STAR-Fusion archived entries: ${file_count}" >> validation_report.txt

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
