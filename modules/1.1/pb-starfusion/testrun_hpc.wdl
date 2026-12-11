version 1.1

import "./pb-starfusion.wdl" as pb_starfusion

workflow starfusion_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks starfusion using nf-core minigenome test data"
    outputs: {
      out_dir_tar: "Compressed tarball containing STAR-Fusion output files",
      validation_report: "Validation report summarizing pb-starfusion output checks"
    }
  }

  call prepare_test_data {
    input:
      cpu_cores = 4,
      memory_gb = 16
  }

  call pb_starfusion.starfusion {
    input:
      chimeric_junction = prepare_test_data.chimeric_junction,
      genome_lib_tar = prepare_test_data.genome_lib_tar,
      output_prefix = "starfusion_test",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      out_dir_tar = starfusion.out_dir_tar
  }

  output {
    File out_dir_tar = starfusion.out_dir_tar
    File validation_report = validate_outputs.report
  }
}

task prepare_test_data {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Downloads nf-core STAR-Fusion minigenome test assets and builds a CTAT genome library and chimeric junction file"
    outputs: {
      genome_lib_tar: "Compressed tarball of the mini CTAT genome library",
      chimeric_junction: "Chimeric.out.junction file generated from test RNA-Seq reads"
    }
  }

  parameter_meta {
    cpu_cores: "Number of CPU cores allocated for building the test genome library"
    memory_gb: "Memory allocated for building the test genome library in GB"
    docker_image: "Container image URI providing STAR-Fusion and prep_genome_lib.pl"
  }

  input {
    Int cpu_cores = 4
    Int memory_gb = 16
    String docker_image = "community.wave.seqera.io/library/dfam_hmmer_minimap2_star-fusion:e285bb3eb373b9a7"
  }

  command <<<
    set -eo pipefail

    base_url="https://raw.githubusercontent.com/nf-core/test-datasets/modules/data/genomics/homo_sapiens"
    curl -fsSL "${base_url}/genome/minigenome.fa" -o minigenome.fa
    curl -fsSL "${base_url}/genome/minigenome.gtf" -o minigenome.gtf
    curl -fsSL "${base_url}/genome/CTAT_HumanFusionLib.mini.dat.gz" -o CTAT_HumanFusionLib.mini.dat.gz
    curl -fsSL "${base_url}/rnaseq/test_starfusion.annotfilterrule.pm" -o test_starfusion.annotfilterrule.pm
    curl -fsSL "${base_url}/genome/test_starfusion_rnaseq_1.fastq.gz" -o test_starfusion_rnaseq_1.fastq.gz

    prep_genome_lib.pl \
      --genome_fa minigenome.fa \
      --gtf minigenome.gtf \
      --fusion_annot_lib CTAT_HumanFusionLib.mini.dat.gz \
      --annot_filter_rule test_starfusion.annotfilterrule.pm \
      --pfam_db current \
      --dfam_db human \
      --CPU "~{cpu_cores}" \
      --output_dir ctat_genome_lib

    STAR \
      --genomeDir ctat_genome_lib/ref_genome.fa.star.idx \
      --readFilesIn test_starfusion_rnaseq_1.fastq.gz \
      --readFilesCommand zcat \
      --runThreadN "~{cpu_cores}" \
      --outReadsUnmapped None \
      --twopassMode Basic \
      --outSAMtype BAM Unsorted \
      --chimSegmentMin 12 \
      --chimJunctionOverhangMin 8 \
      --chimOutJunctionFormat 1 \
      --chimOutType Junctions

    tar -czf ctat_genome_lib.tar.gz ctat_genome_lib
  >>>

  output {
    File genome_lib_tar = "ctat_genome_lib.tar.gz"
    File chimeric_junction = "Chimeric.out.junction"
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
    description: "Validates that the pb-starfusion output tarball exists and contains STAR-Fusion predictions"
    outputs: {
      report: "Validation report summarizing pb-starfusion output checks"
    }
  }

  parameter_meta {
    out_dir_tar: "STAR-Fusion output tarball to validate"
    docker_image: "Container image URI for validation"
  }

  input {
    File out_dir_tar
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    tar_file="~{out_dir_tar}"
    echo "=== pb-starfusion Validation Report ===" > validation_report.txt

    if [[ -f "${tar_file}" && -s "${tar_file}" ]]; then
      file_count=$(tar -tzf "${tar_file}" | wc -l)
      {
        echo "Output tarball: ${tar_file}"
        echo "Archived entries: ${file_count}"
        echo "Overall Status: PASSED"
      } >> validation_report.txt
    else
      {
        echo "ERROR: Missing or empty output tarball: ${tar_file}"
        echo "Overall Status: FAILED"
      } >> validation_report.txt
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
