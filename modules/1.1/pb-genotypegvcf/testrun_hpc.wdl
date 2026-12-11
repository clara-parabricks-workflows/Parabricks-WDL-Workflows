version 1.1

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-testdata/ww-testdata.wdl" as ww_testdata
import "./pb-genotypegvcf.wdl" as pb_genotypegvcf

workflow genotypegvcf_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Test workflow demonstrating NVIDIA Clara Parabricks genotypegvcf using WILDS test data"
    outputs: {
      vcf: "Genotyped VCF file produced from the test GVCF",
      validation_report: "Validation report confirming genotypegvcf output is valid"
    }
  }

  call ww_testdata.download_ref_data {
    input:
      chromo = "chr1",
      region = "1-100000"
  }

  call create_test_gvcf {
    input:
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index
  }

  call pb_genotypegvcf.genotypegvcf {
    input:
      in_gvcf = create_test_gvcf.gvcf,
      in_gvcf_index = create_test_gvcf.gvcf_tbi,
      reference_fasta = download_ref_data.fasta,
      reference_fasta_fai = download_ref_data.fasta_index,
      output_prefix = "chr1_genotyped",
      cpu_cores = 8,
      memory_gb = 32,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      vcf = genotypegvcf.vcf
  }

  output {
    File vcf = genotypegvcf.vcf
    File validation_report = validate_outputs.report
  }
}

task create_test_gvcf {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Creates a minimal valid bgzipped and tabix-indexed GVCF aligned to the test reference FASTA"
    outputs: {
      gvcf: "Minimal bgzipped test GVCF file",
      gvcf_tbi: "Tabix index (.tbi) for the test GVCF file"
    }
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "FASTA index (.fai) file"
    docker_image: "Container image URI providing bcftools and tabix"
  }

  input {
    File reference_fasta
    File reference_fasta_fai
    String docker_image = "getwilds/bcftools:1.19"
  }

  command <<<
    set -eo pipefail

    contig_name=$(awk 'NR==1 {print $1}' "~{reference_fasta_fai}")
    contig_len=$(awk 'NR==1 {print $2}' "~{reference_fasta_fai}")

    # Pick the first non-N base position from the reference FASTA
    pos_base=$(awk '
      /^>/ { next }
      {
        seq = toupper($0)
        for (i = 1; i <= length(seq); i++) {
          pos++
          b = substr(seq, i, 1)
          if (b == "A" || b == "C" || b == "G" || b == "T") {
            print pos "\t" b
            exit
          }
        }
      }
    ' "~{reference_fasta}")

    var_pos=$(echo "${pos_base}" | cut -f1)
    ref_base=$(echo "${pos_base}" | cut -f2)
    alt_base="A"
    if [[ "${ref_base}" == "A" ]]; then
      alt_base="G"
    fi

    cat > demo.g.vcf <<EOF
##fileformat=VCFv4.2
##ALT=<ID=NON_REF,Description="Represents any possible alternative allele at this location">
##FILTER=<ID=LowQual,Description="Low quality">
##FORMAT=<ID=AD,Number=R,Type=Integer,Description="Allelic depths for the ref and alt alleles in the order listed">
##FORMAT=<ID=DP,Number=1,Type=Integer,Description="Approximate read depth">
##FORMAT=<ID=GQ,Number=1,Type=Integer,Description="Genotype Quality">
##FORMAT=<ID=GT,Number=1,Type=String,Description="Genotype">
##FORMAT=<ID=PL,Number=G,Type=Integer,Description="Normalized, Phred-scaled likelihoods for genotypes">
##INFO=<ID=DP,Number=1,Type=Integer,Description="Approximate read depth">
##INFO=<ID=END,Number=1,Type=Integer,Description="Stop position of the interval">
##contig=<ID=${contig_name},length=${contig_len}>
#CHROM	POS	ID	REF	ALT	QUAL	FILTER	INFO	FORMAT	SAMPLE1
${contig_name}	${var_pos}	.	${ref_base}	${alt_base},<NON_REF>	100	.	DP=30	GT:AD:DP:GQ:PL	0/1:15,15,0:30:99:100,0,100,150,150,200
EOF

    bcftools view -Oz -o demo.g.vcf.gz demo.g.vcf
    bcftools index --tbi demo.g.vcf.gz
  >>>

  output {
    File gvcf = "demo.g.vcf.gz"
    File gvcf_tbi = "demo.g.vcf.gz.tbi"
  }

  runtime {
    docker: docker_image
    cpu: 1
    memory: "2 GB"
  }
}

task validate_outputs {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Validates that the pb-genotypegvcf output VCF exists, is non-empty, and has a valid VCF header"
    outputs: {
      report: "Validation report summarizing pb-genotypegvcf output checks"
    }
  }

  parameter_meta {
    vcf: "Genotyped VCF file produced by pb-genotypegvcf"
    docker_image: "Container image URI for validation"
  }

  input {
    File vcf
    String docker_image = "getwilds/bcftools:1.19"
  }

  command <<<
    set -eo pipefail

    vcf_file="~{vcf}"
    echo "=== pb-genotypegvcf Validation Report ===" > validation_report.txt

    if [[ -f "${vcf_file}" && -s "${vcf_file}" ]]; then
      variant_count=$(grep -cv "^#" "${vcf_file}" || true)
      {
        echo "Output VCF: ${vcf_file}"
        echo "Variant records: ${variant_count}"
      } >> validation_report.txt
      if grep -q "^##fileformat=VCF" "${vcf_file}"; then
        {
          echo "VCF header detected: yes"
          echo "Overall Status: PASSED"
        } >> validation_report.txt
      else
        {
          echo "ERROR: Missing ##fileformat=VCF header"
          echo "Overall Status: FAILED"
        } >> validation_report.txt
        cat validation_report.txt
        exit 1
      fi
    else
      {
        echo "ERROR: Output VCF missing or empty: ${vcf_file}"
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
