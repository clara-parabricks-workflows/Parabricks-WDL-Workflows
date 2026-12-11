version 1.1

import "./deepvariant-model-train.wdl" as deepvariant_model_train_mod

workflow deepvariant_model_train_example {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "HPC GPU test workflow demonstrating DeepVariant model_train and model_eval on synthetic TFRecord examples"
    outputs: {
      model_dir_tar: "Compressed tarball containing the trained DeepVariant model directory",
      train_log: "Captured standard output and error log from DeepVariant training",
      best_checkpoint: "Best checkpoint path parsed from checkpoints/checkpoint",
      eval_dir_tar: "Compressed tarball containing the DeepVariant model evaluation directory",
      validation_report: "Validation report confirming model training and evaluation archives are non-empty"
    }
  }

  call prepare_test_data {
    input:
      cpu_cores = 2,
      memory_gb = 4
  }

  call deepvariant_model_train_mod.model_train {
    input:
      train_tfrecords = [prepare_test_data.train_tfrecord, prepare_test_data.example_info_json],
      train_dataset_config = prepare_test_data.train_dataset_config,
      eval_tfrecords = [prepare_test_data.eval_tfrecord, prepare_test_data.example_info_json],
      eval_dataset_config = prepare_test_data.eval_dataset_config,
      config_name = "base",
      model_dir_name = "trained_model",
      num_epochs = 1,
      batch_size = 4,
      learning_rate = 0.0001,
      num_validation_examples = 0,
      strategy = "mirrored",
      limit = 8,
      cpu_cores = 8,
      memory_gb = 32,
      gpu_enabled = true,
      num_gpus = 1
  }

  call deepvariant_model_train_mod.model_eval {
    input:
      eval_tfrecords = [prepare_test_data.eval_tfrecord, prepare_test_data.example_info_json],
      eval_dataset_config = prepare_test_data.eval_dataset_config,
      model_dir_tar = model_train.model_dir_tar,
      eval_dir_name = "eval_output",
      batch_size = 4,
      cpu_cores = 8,
      memory_gb = 32,
      gpu_enabled = true,
      num_gpus = 1
  }

  call validate_outputs {
    input:
      model_dir_tar = model_train.model_dir_tar,
      train_log = model_train.train_log,
      best_checkpoint = model_train.best_checkpoint,
      eval_dir_tar = model_eval.eval_dir_tar
  }

  output {
    File model_dir_tar = model_train.model_dir_tar
    File train_log = model_train.train_log
    String best_checkpoint = model_train.best_checkpoint
    File eval_dir_tar = model_eval.eval_dir_tar
    File validation_report = validate_outputs.report
  }
}

task prepare_test_data {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Generates minimal synthetic DeepVariant training and evaluation TFRecords, dataset configs, and example_info.json for smoke testing"
    outputs: {
      train_tfrecord: "Synthetic training TFRecord shard (.tfrecord.gz)",
      eval_tfrecord: "Synthetic evaluation TFRecord shard (.tfrecord.gz)",
      train_dataset_config: "Training dataset configuration (.dataset_config.pbtxt)",
      eval_dataset_config: "Evaluation dataset configuration (.dataset_config.pbtxt)",
      example_info_json: "DeepVariant example metadata file (example_info.json)"
    }
  }

  parameter_meta {
    cpu_cores: "Number of CPU cores allocated for generating synthetic test data"
    memory_gb: "Memory allocated for generating synthetic test data in GB"
    docker_image: "Container image URI providing TensorFlow"
  }

  input {
    Int cpu_cores = 2
    Int memory_gb = 4
    String docker_image = "google/deepvariant:1.6.1-gpu"
  }

  command <<<
    set -eo pipefail

    python3 -c '
import json
import numpy as np
import tensorflow as tf

shape = [100, 221, 7]
with open("example_info.json", "w", encoding="utf-8") as fh:
    json.dump({"version": "1.6.1", "shape": shape, "channels": [1, 2, 3, 4, 5, 6, 19]}, fh)

def write_shard(path, num_examples):
    opts = tf.io.TFRecordOptions(compression_type="GZIP")
    with tf.io.TFRecordWriter(path, options=opts) as writer:
        img = np.zeros(shape, dtype=np.uint8).tobytes()
        for idx in range(num_examples):
            feature = {
                "image/encoded": tf.train.Feature(bytes_list=tf.train.BytesList(value=[img])),
                "image/shape": tf.train.Feature(int64_list=tf.train.Int64List(value=shape)),
                "label": tf.train.Feature(int64_list=tf.train.Int64List(value=[idx % 3])),
                "variant/encoded": tf.train.Feature(bytes_list=tf.train.BytesList(value=[b""])),
                "alt_allele_indices/encoded": tf.train.Feature(bytes_list=tf.train.BytesList(value=[b""])),
                "locus": tf.train.Feature(bytes_list=tf.train.BytesList(value=[f"chr1:{1000 + idx}".encode()])),
            }
            ex = tf.train.Example(features=tf.train.Features(feature=feature))
            writer.write(ex.SerializeToString())

write_shard("train-00000-of-00001.tfrecord.gz", 8)
write_shard("eval-00000-of-00001.tfrecord.gz", 8)

with open("train.dataset_config.pbtxt", "w", encoding="utf-8") as fh:
    fh.write("name: \"train\"\ntfrecord_path: \"train-?????-of-00001.tfrecord.gz\"\nnum_examples: 8\n")

with open("eval.dataset_config.pbtxt", "w", encoding="utf-8") as fh:
    fh.write("name: \"eval\"\ntfrecord_path: \"eval-?????-of-00001.tfrecord.gz\"\nnum_examples: 8\n")
'
  >>>

  output {
    File train_tfrecord = "train-00000-of-00001.tfrecord.gz"
    File eval_tfrecord = "eval-00000-of-00001.tfrecord.gz"
    File train_dataset_config = "train.dataset_config.pbtxt"
    File eval_dataset_config = "eval.dataset_config.pbtxt"
    File example_info_json = "example_info.json"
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
    description: "Validates that the DeepVariant model training and evaluation tarballs and training log exist and are non-empty"
    outputs: {
      report: "Validation report summarizing DeepVariant model_train and model_eval archive checks"
    }
  }

  parameter_meta {
    model_dir_tar: "Compressed tarball containing the trained DeepVariant model directory"
    train_log: "Captured standard output and error log from DeepVariant training"
    best_checkpoint: "Best checkpoint path parsed from checkpoints/checkpoint"
    eval_dir_tar: "Compressed tarball containing the DeepVariant evaluation directory"
    docker_image: "Container image URI for validation"
  }

  input {
    File model_dir_tar
    File train_log
    String best_checkpoint
    File eval_dir_tar
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    model_tar="~{model_dir_tar}"
    eval_tar="~{eval_dir_tar}"
    echo "=== deepvariant-model-train Validation Report ===" > validation_report.txt

    validation_passed=true
    for label_path in "Model archive:${model_tar}" "Eval archive:${eval_tar}"; do
      label="${label_path%%:*}"
      tar_path="${label_path#*:}"
      if [[ -f "${tar_path}" && -s "${tar_path}" ]]; then
        count=$(tar -tzf "${tar_path}" | wc -l)
        echo "${label}: ${tar_path} (${count} archived entries)" >> validation_report.txt
        if [[ "${count}" -le 0 ]]; then
          validation_passed=false
        fi
      else
        echo "${label}: MISSING OR EMPTY (${tar_path})" >> validation_report.txt
        validation_passed=false
      fi
    done

    if [[ -f "~{train_log}" && -s "~{train_log}" ]]; then
      echo "Train log: ~{train_log} (non-empty)" >> validation_report.txt
    else
      echo "Train log: MISSING OR EMPTY (~{train_log})" >> validation_report.txt
      validation_passed=false
    fi
    echo "Best checkpoint: ~{best_checkpoint}" >> validation_report.txt

    if [[ "${validation_passed}" == "true" ]]; then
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
