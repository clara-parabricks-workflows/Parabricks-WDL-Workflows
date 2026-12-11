## HPC test workflow for the pb-deepvariant-train-prep WDL 1.1 pipeline.

version 1.1

import "./pb-deepvariant-train-prep.wdl" as pb_deepvariant_train_prep_mod

workflow pb_deepvariant_train_prep_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow that downloads DeepVariant chr20 quickstart data, runs pb_deepvariant_train_prep for both training and validation splits, and validates the shuffled TFRecord outputs"
    outputs: {
      train_shuffled_tfrecords: "Globally shuffled training TFRecord shards",
      train_dataset_config_pbtxt: "Generated training DeepVariantDatasetConfig pbtxt file",
      train_example_info: "Optional training example_info.json metadata file",
      eval_shuffled_tfrecords: "Globally shuffled validation TFRecord shards",
      eval_dataset_config_pbtxt: "Generated validation DeepVariantDatasetConfig pbtxt file",
      eval_example_info: "Optional validation example_info.json metadata file",
      validation_report: "Summary report verifying shuffled TFRecord shards and pbtxt configurations"
    }
  }

  call download_deepvariant_testdata

  call pb_deepvariant_train_prep_mod.pb_deepvariant_train_prep {
    input:
      reference_fasta = download_deepvariant_testdata.reference_fasta,
      train_bam = download_deepvariant_testdata.reads_bam,
      train_bai = download_deepvariant_testdata.reads_bai,
      train_truth_vcf = download_deepvariant_testdata.truth_variants_vcf,
      train_truth_tbi = download_deepvariant_testdata.truth_variants_tbi,
      train_confident_regions_bed = download_deepvariant_testdata.confident_regions_bed,
      train_dataset_name = "HG001_chr20_train",
      train_output_prefix = "chr20_train",
      train_interval_file = [download_deepvariant_testdata.confident_regions_bed],
      eval_bam = download_deepvariant_testdata.reads_bam,
      eval_bai = download_deepvariant_testdata.reads_bai,
      eval_truth_vcf = download_deepvariant_testdata.truth_variants_vcf,
      eval_truth_tbi = download_deepvariant_testdata.truth_variants_tbi,
      eval_confident_regions_bed = download_deepvariant_testdata.confident_regions_bed,
      eval_dataset_name = "HG001_chr20_eval",
      eval_output_prefix = "chr20_eval",
      eval_interval_file = [download_deepvariant_testdata.confident_regions_bed],
      direct_num_workers = 4,
      cpu_cores = 4,
      memory_gb = 16,
      num_gpus = 1,
      gpu_enabled = true
  }

  call validate_outputs {
    input:
      train_shuffled_tfrecords = pb_deepvariant_train_prep.train_shuffled_tfrecords,
      train_dataset_config_pbtxt = pb_deepvariant_train_prep.train_dataset_config_pbtxt,
      eval_shuffled_tfrecords = pb_deepvariant_train_prep.eval_shuffled_tfrecords,
      eval_dataset_config_pbtxt = pb_deepvariant_train_prep.eval_dataset_config_pbtxt,
      expected_train_dataset_name = "HG001_chr20_train",
      expected_eval_dataset_name = "HG001_chr20_eval"
  }

  output {
    Array[File] train_shuffled_tfrecords = pb_deepvariant_train_prep.train_shuffled_tfrecords
    File train_dataset_config_pbtxt = pb_deepvariant_train_prep.train_dataset_config_pbtxt
    File? train_example_info = pb_deepvariant_train_prep.train_example_info
    Array[File] eval_shuffled_tfrecords = pb_deepvariant_train_prep.eval_shuffled_tfrecords
    File eval_dataset_config_pbtxt = pb_deepvariant_train_prep.eval_dataset_config_pbtxt
    File? eval_example_info = pb_deepvariant_train_prep.eval_example_info
    File validation_report = validate_outputs.report
  }
}

task download_deepvariant_testdata {
  meta {
    description: "Downloads official DeepVariant chr20 quickstart training test dataset"
    outputs: {
      reference_fasta: "chr20 reference genome FASTA",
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
    wget -q --no-check-certificate "${base_url}/NA12878_S1.chr20.10_10p1mb.bam"
    wget -q --no-check-certificate "${base_url}/NA12878_S1.chr20.10_10p1mb.bam.bai"
    wget -q --no-check-certificate "${base_url}/test_nist.b37_chr20_100kbp_at_10mb.vcf.gz"
    wget -q --no-check-certificate "${base_url}/test_nist.b37_chr20_100kbp_at_10mb.vcf.gz.tbi"
    wget -q --no-check-certificate "${base_url}/test_nist.b37_chr20_100kbp_at_10mb.bed"
  >>>

  output {
    File reference_fasta = "ucsc.hg19.chr20.unittest.fasta"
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
    description: "Validates that training and validation shuffled TFRecord shards and pbtxt configurations are non-empty"
    outputs: {
      report: "Text report summarizing training and validation dataset checks"
    }
  }

  parameter_meta {
    train_shuffled_tfrecords: "Array of shuffled training TFRecord shards"
    train_dataset_config_pbtxt: "Training DeepVariantDatasetConfig pbtxt file"
    eval_shuffled_tfrecords: "Array of shuffled validation TFRecord shards"
    eval_dataset_config_pbtxt: "Validation DeepVariantDatasetConfig pbtxt file"
    expected_train_dataset_name: "Expected dataset name inside train_dataset_config_pbtxt"
    expected_eval_dataset_name: "Expected dataset name inside eval_dataset_config_pbtxt"
    docker_image: "Container image used for output validation"
  }

  input {
    Array[File] train_shuffled_tfrecords
    File train_dataset_config_pbtxt
    Array[File] eval_shuffled_tfrecords
    File eval_dataset_config_pbtxt
    String expected_train_dataset_name
    String expected_eval_dataset_name
    String docker_image = "ubuntu:22.04"
  }

  command <<<
    set -eo pipefail

    echo "=== pb-deepvariant-train-prep Validation Report ===" > validation_report.txt
    validation_passed=true

    check_split() {
      local label="$1"
      local list_file="$2"
      local pbtxt_file="$3"
      local expected_name="$4"
      local shard_count=0
      local non_empty_count=0

      echo "--- ${label} ---" >> validation_report.txt
      while IFS= read -r shard; do
        if [[ -n "$shard" ]]; then
          shard_count=$((shard_count + 1))
          if [[ -s "$shard" ]]; then
            non_empty_count=$((non_empty_count + 1))
            ls -lh "$shard" >> validation_report.txt
          fi
        fi
      done < "$list_file"

      echo "${label} total shards: ${shard_count}" >> validation_report.txt
      echo "${label} non-empty shards: ${non_empty_count}" >> validation_report.txt

      if [[ "$shard_count" -eq 0 || "$non_empty_count" -eq 0 ]]; then
        echo "ERROR: ${label} has no non-empty TFRecord shards" >> validation_report.txt
        validation_passed=false
      fi

      if [[ -s "$pbtxt_file" ]]; then
        cat "$pbtxt_file" >> validation_report.txt
        if ! grep -Fq "$expected_name" "$pbtxt_file"; then
          echo "ERROR: Expected dataset name '${expected_name}' not found in ${pbtxt_file}" >> validation_report.txt
          validation_passed=false
        fi
      else
        echo "ERROR: ${label} dataset_config.pbtxt is missing or empty" >> validation_report.txt
        validation_passed=false
      fi
    }

    check_split "train" "~{write_lines(train_shuffled_tfrecords)}" "~{train_dataset_config_pbtxt}" "~{expected_train_dataset_name}"
    check_split "eval" "~{write_lines(eval_shuffled_tfrecords)}" "~{eval_dataset_config_pbtxt}" "~{expected_eval_dataset_name}"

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
