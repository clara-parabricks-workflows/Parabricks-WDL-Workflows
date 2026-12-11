## HPC test workflow for the pb-shuffle WDL 1.1 module.

version 1.1

import "../pb-make-examples/pb-make-examples.wdl" as pb_make_examples
import "./pb-shuffle.wdl" as pb_shuffle

workflow shuffle_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow that generates labeled TFRecords with pb-make-examples, shuffles them with pbrun shuffle, and validates the shuffled shards and dataset_config.pbtxt"
    outputs: {
      shuffled_tfrecords: "Globally shuffled TFRecord shards from pbrun shuffle",
      dataset_config_pbtxt: "Generated DeepVariantDatasetConfig pbtxt file",
      validation_report: "Summary report verifying shuffled TFRecords and pbtxt config"
    }
  }

  call download_deepvariant_testdata

  call pb_make_examples.make_examples {
    input:
      reference_fasta = download_deepvariant_testdata.reference_fasta,
      reference_fasta_fai = download_deepvariant_testdata.reference_fasta_fai,
      reads_bam = download_deepvariant_testdata.reads_bam,
      reads_bai = download_deepvariant_testdata.reads_bai,
      truth_variants_vcf = download_deepvariant_testdata.truth_variants_vcf,
      truth_variants_tbi = download_deepvariant_testdata.truth_variants_tbi,
      confident_regions_bed = download_deepvariant_testdata.confident_regions_bed,
      output_prefix = "chr20_train",
      interval_file = [download_deepvariant_testdata.confident_regions_bed],
      cpu_cores = 4,
      memory_gb = 16,
      num_gpus = 1,
      gpu_enabled = true
  }

  call pb_shuffle.shuffle {
    input:
      tfrecords = make_examples.tfrecords,
      example_info = make_examples.example_info,
      output_prefix = "chr20_train",
      dataset_name = "HG001_chr20_test",
      direct_num_workers = 4,
      cpu_cores = 4,
      memory_gb = 16,
      num_gpus = 1,
      gpu_enabled = true
  }

  call validate_outputs {
    input:
      shuffled_tfrecords = shuffle.shuffled_tfrecords,
      dataset_config_pbtxt = shuffle.dataset_config_pbtxt,
      expected_dataset_name = "HG001_chr20_test"
  }

  output {
    Array[File] shuffled_tfrecords = shuffle.shuffled_tfrecords
    File dataset_config_pbtxt = shuffle.dataset_config_pbtxt
    File validation_report = validate_outputs.report
  }
}

task download_deepvariant_testdata {
  meta {
    description: "Downloads official DeepVariant chr20 quickstart training test dataset"
    outputs: {
      reference_fasta: "chr20 reference genome FASTA",
      reference_fasta_fai: "FASTA index for chr20 reference genome",
      reads_bam: "NA12878 chr20 test BAM",
      reads_bai: "BAM index for NA12878 chr20 test BAM",
      truth_variants_vcf: "GIAB chr20 truth variants VCF",
      truth_variants_tbi: "Tabix index for GIAB chr20 truth variants VCF",
      confident_regions_bed: "GIAB chr20 confident regions BED"
    }
  }

  parameter_meta {
    cpu_cores: "Number of CPU cores allocated for downloading test data"
    memory_gb: "Memory allocated in GB for downloading test data"
    docker_image: "Container image containing wget for downloading test data"
  }

  input {
    Int cpu_cores = 1
    Int memory_gb = 4
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    base_url="https://storage.googleapis.com/deepvariant/quickstart-testdata"
    wget -q --no-check-certificate "${base_url}/ucsc.hg19.chr20.unittest.fasta"
    wget -q --no-check-certificate "${base_url}/ucsc.hg19.chr20.unittest.fasta.fai"
    wget -q --no-check-certificate "${base_url}/NA12878_S1.chr20.10_10p1mb.bam"
    wget -q --no-check-certificate "${base_url}/NA12878_S1.chr20.10_10p1mb.bam.bai"
    wget -q --no-check-certificate "${base_url}/test_nist.b37_chr20_100kbp_at_10mb.vcf.gz"
    wget -q --no-check-certificate "${base_url}/test_nist.b37_chr20_100kbp_at_10mb.vcf.gz.tbi"
    wget -q --no-check-certificate "${base_url}/test_nist.b37_chr20_100kbp_at_10mb.bed"
  >>>

  output {
    File reference_fasta = "ucsc.hg19.chr20.unittest.fasta"
    File reference_fasta_fai = "ucsc.hg19.chr20.unittest.fasta.fai"
    File reads_bam = "NA12878_S1.chr20.10_10p1mb.bam"
    File reads_bai = "NA12878_S1.chr20.10_10p1mb.bam.bai"
    File truth_variants_vcf = "test_nist.b37_chr20_100kbp_at_10mb.vcf.gz"
    File truth_variants_tbi = "test_nist.b37_chr20_100kbp_at_10mb.vcf.gz.tbi"
    File confident_regions_bed = "test_nist.b37_chr20_100kbp_at_10mb.bed"
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
  }
}

task validate_outputs {
  meta {
    description: "Validates that pb-shuffle produced non-empty shuffled TFRecord shards and a valid dataset_config.pbtxt"
    outputs: {
      report: "Text report summarizing shuffled TFRecord shard checks and dataset_config.pbtxt contents"
    }
  }

  parameter_meta {
    shuffled_tfrecords: "Array of shuffled TFRecord shards produced by pb-shuffle"
    dataset_config_pbtxt: "Dataset config pbtxt file produced by pb-shuffle"
    expected_dataset_name: "Expected dataset name string inside dataset_config.pbtxt"
    docker_image: "Container image used for output validation"
  }

  input {
    Array[File] shuffled_tfrecords
    File dataset_config_pbtxt
    String expected_dataset_name
    String docker_image = "ubuntu:22.04"
  }

  command <<<
    set -eo pipefail

    echo "=== pb-shuffle Validation Report ===" > validation_report.txt
    shard_count=0
    non_empty_count=0

    while IFS= read -r shard; do
      if [[ -n "$shard" ]]; then
        shard_count=$((shard_count + 1))
        if [[ -s "$shard" ]]; then
          non_empty_count=$((non_empty_count + 1))
          ls -lh "$shard" >> validation_report.txt
        fi
      fi
    done < "~{write_lines(shuffled_tfrecords)}"

    echo "Total shuffled TFRecord shards: ${shard_count}" >> validation_report.txt
    echo "Non-empty shuffled TFRecord shards: ${non_empty_count}" >> validation_report.txt

    validation_passed=true
    if [[ "$shard_count" -eq 0 || "$non_empty_count" -eq 0 ]]; then
      echo "ERROR: No non-empty shuffled TFRecord shards found" >> validation_report.txt
      validation_passed=false
    fi

    if [[ -s "~{dataset_config_pbtxt}" ]]; then
      echo "--- dataset_config.pbtxt ---" >> validation_report.txt
      cat "~{dataset_config_pbtxt}" >> validation_report.txt
      if ! grep -Fq "~{expected_dataset_name}" "~{dataset_config_pbtxt}"; then
        echo "ERROR: Expected dataset name '~{expected_dataset_name}' not found in dataset_config.pbtxt" >> validation_report.txt
        validation_passed=false
      fi
    else
      echo "ERROR: dataset_config.pbtxt is missing or empty" >> validation_report.txt
      validation_passed=false
    fi

    if [[ "$validation_passed" == "true" ]]; then
      echo "Overall Status: PASSED" >> validation_report.txt
      cat validation_report.txt
    else
      echo "Overall Status: FAILED" >> validation_report.txt
      cat validation_report.txt
      exit 1
    fi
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
