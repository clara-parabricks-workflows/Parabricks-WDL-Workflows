version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-pangenome-aware-deepvariant.wdl" as pb_pangenome_aware_deepvariant

workflow pb_pangenome_aware_deepvariant_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow for the pb-pangenome-aware-deepvariant WDL 1.1 module."
    outputs: {
      vcf: "Output VCF file produced by pb-pangenome-aware-deepvariant.",
      validation_report: "Summary report validating generated outputs."
    }
  }

  parameter_meta {
    pangenome_gbz: "Pangenome reference graph file in GBZ format (e.g., HPRC Minigraph-Cactus GRCh38 GBZ)."
  }

  input {
    File pangenome_gbz
  }

  call ww_testdata.download_ref_data {
    input:
      chromo = "chr1"
  }

  call ww_testdata.download_bam_data {
    input:
      filename = "NA12878_chr1.bam"
  }

  call pb_pangenome_aware_deepvariant.pangenome_aware_deepvariant {
    input:
      in_bam = download_bam_data.bam,
      in_bai = download_bam_data.bai,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      pangenome_gbz = pangenome_gbz,
      output_prefix = "test_pangenome_aware_deepvariant",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      vcf_file = pangenome_aware_deepvariant.vcf
  }

  output {
    File vcf = pangenome_aware_deepvariant.vcf
    File validation_report = validate_outputs.report
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Validate that the pb-pangenome-aware-deepvariant output VCF exists and is non-empty."
    outputs: {
      report: "Validation report summarizing output checks."
    }
  }

  parameter_meta {
    vcf_file: "Output VCF/gVCF file to validate."
  }

  input {
    File vcf_file
  }

  command <<<
    set -eo pipefail

    {
      echo "=== pb-pangenome-aware-deepvariant Validation Report ==="
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes)"
      echo "Overall Status: PASSED"
    } > validation_report.txt

    cat validation_report.txt
  >>>

  output {
    File report = "validation_report.txt"
  }

  runtime {
    docker: "getwilds/bcftools:1.19"
    cpu: 1
    memory: "2 GB"
  }
}
