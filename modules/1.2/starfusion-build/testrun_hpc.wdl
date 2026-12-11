version 1.2

import "./starfusion-build.wdl" as starfusion_build_mod

workflow starfusion_build_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC test workflow demonstrating CTAT/STAR-Fusion genome library construction on a mini human test dataset"
    outputs: {
      genome_lib_dir: "Directory containing the built CTAT/STAR-Fusion genome library",
      validation_report: "Validation report confirming the genome library directory exists and is populated"
    }
  }

  call download_starfusion_testdata {
    cpu_cores = 1,
    memory_gb = 2
  }

  call starfusion_build_mod.starfusion_build {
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
    genome_lib_dir = starfusion_build.genome_lib_dir
  }

  output {
    Directory genome_lib_dir = starfusion_build.genome_lib_dir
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

  requirements {
    container: docker_image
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
    description: "Validates that the STAR-Fusion genome library directory exists and contains built index files"
    outputs: {
      report: "Validation report summarizing STAR-Fusion genome library directory checks"
    }
  }

  parameter_meta {
    genome_lib_dir: "STAR-Fusion genome library directory to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    Directory genome_lib_dir
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    lib_dir="~{genome_lib_dir}"
    echo "=== starfusion-build Validation Report ===" > validation_report.txt

    if [[ ! -d "${lib_dir}" ]]; then
      {
        echo "Genome library directory missing: ${lib_dir}"
        echo "Overall Status: FAILED"
      } >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi

    entry_count=$(find "${lib_dir}" -mindepth 1 | wc -l)
    {
      echo "Genome library directory: ${lib_dir}"
      echo "Directory entries: ${entry_count}"
    } >> validation_report.txt

    if [[ "${entry_count}" -gt 0 ]]; then
      echo "Overall Status: PASSED" >> validation_report.txt
    else
      echo "Overall Status: FAILED (directory is empty)" >> validation_report.txt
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
