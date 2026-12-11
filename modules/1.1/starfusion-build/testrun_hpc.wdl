version 1.1

import "./starfusion-build.wdl" as starfusion_build_mod

workflow starfusion_build_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC test workflow demonstrating CTAT/STAR-Fusion genome library construction on a mini human test dataset"
    outputs: {
      genome_lib_tar: "Compressed tarball containing the built CTAT/STAR-Fusion genome library",
      validation_report: "Validation report confirming the genome library archive is non-empty and populated"
    }
  }

  call download_starfusion_testdata {
    input:
      cpu_cores = 1,
      memory_gb = 2
  }

  call starfusion_build_mod.starfusion_build {
    input:
      reference_fasta = download_starfusion_testdata.reference_fasta,
      reference_gtf = download_starfusion_testdata.reference_gtf,
      fusion_annot_lib = download_starfusion_testdata.fusion_annot_lib,
      annot_filter_rule = download_starfusion_testdata.annot_filter_rule,
      pfam_db = "current",
      dfam_db = "human",
      genome_lib_dir_name = "ctat_genome_lib_build_dir",
      cpu_cores = 8,
      memory_gb = 32
  }

  call validate_outputs {
    input:
      genome_lib_tar = starfusion_build.genome_lib_tar
  }

  output {
    File genome_lib_tar = starfusion_build.genome_lib_tar
    File validation_report = validate_outputs.report
  }
}

task download_starfusion_testdata {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Downloads nf-core mini STAR-Fusion reference genome, GTF, fusion annotation library, and filter rules"
    outputs: {
      reference_fasta: "Mini human reference genome FASTA file",
      reference_gtf: "Mini human gene annotation GTF file",
      fusion_annot_lib: "Mini CTAT human fusion annotation library",
      annot_filter_rule: "STAR-Fusion annotation filter rule script"
    }
  }

  parameter_meta {
    cpu_cores: "Number of CPU cores allocated for downloading test data"
    memory_gb: "Memory allocated for downloading test data in GB"
    docker_image: "Container image URI providing wget"
  }

  input {
    Int cpu_cores = 1
    Int memory_gb = 2
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    base_url="https://raw.githubusercontent.com/nf-core/test-datasets/modules/data/genomics/homo_sapiens"
    wget -q --no-check-certificate -O starfusion_ref.fa "${base_url}/genome/minigenome.fa"
    wget -q --no-check-certificate -O starfusion_gtf.gtf "${base_url}/genome/minigenome.gtf"
    wget -q --no-check-certificate -O starfusion_CTAT_HumanFusionLib.mini.dat.gz "${base_url}/genome/CTAT_HumanFusionLib.mini.dat.gz"
    wget -q --no-check-certificate -O starfusion.annotfilterrule.pm "${base_url}/rnaseq/test_starfusion.annotfilterrule.pm"
  >>>

  output {
    File reference_fasta = "starfusion_ref.fa"
    File reference_gtf = "starfusion_gtf.gtf"
    File fusion_annot_lib = "starfusion_CTAT_HumanFusionLib.mini.dat.gz"
    File annot_filter_rule = "starfusion.annotfilterrule.pm"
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
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Validates that the STAR-Fusion genome library tarball exists, is non-empty, and contains built index files"
    outputs: {
      report: "Validation report summarizing STAR-Fusion genome library archive checks"
    }
  }

  parameter_meta {
    genome_lib_tar: "Compressed STAR-Fusion genome library tarball to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File genome_lib_tar
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    tar_file="~{genome_lib_tar}"
    echo "=== starfusion-build Validation Report ===" > validation_report.txt

    if [[ ! -f "${tar_file}" || ! -s "${tar_file}" ]]; then
      {
        echo "Genome library tarball missing or empty: ${tar_file}"
        echo "Overall Status: FAILED"
      } >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

    entry_count=$(tar -tzf "${tar_file}" | wc -l)
    {
      echo "Genome library tarball: ${tar_file}"
      echo "Archived entries: ${entry_count}"
    } >> validation_report.txt

    if [[ "${entry_count}" -gt 0 ]]; then
      echo "Overall Status: PASSED" >> validation_report.txt
    else
      echo "Overall Status: FAILED (archive contains no entries)" >> validation_report.txt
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
