version 1.1

task model_train {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Trains or fine-tunes a DeepVariant model on shuffled TFRecord examples using the DeepVariant 1.6+ custom training loop and packages the trained model directory into a compressed tarball"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/deepvariant-model-train/deepvariant-model-train.wdl"
    outputs: {
      model_dir_tar: "Compressed tarball containing the trained DeepVariant model checkpoints and summaries",
      train_log: "Captured standard output and error log from DeepVariant training",
      best_checkpoint: "Best checkpoint path parsed from checkpoints/checkpoint (empty string if unavailable)"
    }
    topic: "genomics,genetic_variation,machine_learning"
    species: "human,eukaryote"
    operation: "model_training"
    input_sample_required: "train_tfrecords:training_data:tfrecord,train_dataset_config:configuration:pbtxt"
    input_sample_optional: "eval_tfrecords:validation_data:tfrecord,eval_dataset_config:configuration:pbtxt,config_file:configuration:python"
    input_reference_required: "none"
    input_reference_optional: "init_checkpoint_tar:model_checkpoint:tar_format"
    output_sample: "model_dir_tar:model_checkpoint:tar_format,train_log:log:txt"
    output_reference: "none"
  }

  parameter_meta {
    train_tfrecords: "Array of shuffled training TFRecord files (and optional example_info.json)"
    train_dataset_config: "Training dataset configuration file (.dataset_config.pbtxt)"
    eval_tfrecords: "Optional array of shuffled evaluation/validation TFRecord files"
    eval_dataset_config: "Optional evaluation/validation dataset configuration file (.dataset_config.pbtxt)"
    config_name: "Named configuration in dv_config.py passed via --config=<file>:<config_name> (\"base\" or \"exome\")"
    config_file: "Optional custom dv_config.py file; when omitted, the official Clara Parabricks dv_config.py is generated"
    init_checkpoint_uri: "Optional remote checkpoint URI (e.g. gs://deepvariant/models/DeepVariant/1.6.1/checkpoints/wgs/deepvariant.wgs.ckpt) used when init_checkpoint_tar is not provided"
    init_checkpoint_tar: "Optional compressed tarball containing an initial DeepVariant model checkpoint for warm-start training (takes precedence over init_checkpoint_uri)"
    model_dir_name: "Name of the output model directory and archive prefix"
    num_epochs: "Number of training epochs passed via --config.num_epochs"
    batch_size: "Global training batch size passed via --config.batch_size"
    learning_rate: "Initial learning rate for model training passed via --config.learning_rate"
    num_validation_examples: "Number of validation examples evaluated per epoch passed via --config.num_validation_examples (0 uses the full validation set)"
    strategy: "TensorFlow distribution strategy passed via --strategy (e.g. \"mirrored\" for multi-GPU)"
    limit: "Optional limit on training examples passed via --config.limit when > 0 (0 means no limit)"
    extra_args: "Optional additional command-line arguments passed to DeepVariant training"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    gpu_enabled: "Whether GPU acceleration is enabled for the task"
    num_gpus: "Number of GPUs requested for training"
    docker_image: "Container image URI providing DeepVariant GPU training binaries"
  }

  input {
    Array[File] train_tfrecords
    File train_dataset_config
    Array[File]? eval_tfrecords
    File? eval_dataset_config
    String config_name = "base"
    File? config_file
    String? init_checkpoint_uri
    File? init_checkpoint_tar
    String model_dir_name = "trained_model"
    Int num_epochs = 10
    Int batch_size = 512
    Float learning_rate = 0.0001
    Int num_validation_examples = 0
    String strategy = "mirrored"
    Int limit = 0
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Boolean gpu_enabled = true
    Int num_gpus = 1
    String docker_image = "google/deepvariant:1.6.1-gpu"
  }

  String eval_cfg_str = if defined(eval_dataset_config) then "~{select_first([eval_dataset_config])}" else ""
  String config_file_str = if defined(config_file) then "~{select_first([config_file])}" else ""
  String init_ckpt_uri_str = if defined(init_checkpoint_uri) then "~{select_first([init_checkpoint_uri])}" else ""
  String init_ckpt_tar_str = if defined(init_checkpoint_tar) then "~{select_first([init_checkpoint_tar])}" else ""

  command <<<
    set -eo pipefail

    echo "Starting DeepVariant model training (gpu_enabled=~{gpu_enabled}, num_gpus=~{num_gpus})"

    model_dir="~{model_dir_name}"
    mkdir -p train_data "${model_dir}"

    train_files=(~{sep(" ", quote(train_tfrecords))})
    for f in "${train_files[@]}"; do
      base_f=$(basename "${f}")
      ln -sf "${f}" "train_data/${base_f}"
      if [[ "${base_f}" == *example_info.json && "${base_f}" != "example_info.json" ]]; then
        ln -sf "${f}" "train_data/example_info.json"
      fi
    done

    train_cfg_out="${PWD}/train_data/train.dataset_config.pbtxt"
    python3 -c '
import os, re, sys
cfg_in, cfg_out, data_dir = sys.argv[1], sys.argv[2], sys.argv[3]
with open(cfg_in, "r", encoding="utf-8") as fh:
    content = fh.read()
def repl(match):
    new_path = os.path.join(data_dir, os.path.basename(match.group(1)))
    return "tfrecord_path: \"" + new_path + "\""
updated, count = re.subn(r"tfrecord_path:\s*\"([^\"]+)\"", repl, content)
if count == 0:
    updated += "\ntfrecord_path: \"" + os.path.join(data_dir, "*.tfrecord*") + "\"\n"
with open(cfg_out, "w", encoding="utf-8") as fh:
    fh.write(updated)
' "~{train_dataset_config}" "${train_cfg_out}" "${PWD}/train_data"

    eval_files=(~{sep(" ", quote(select_first([eval_tfrecords, []])))})
    eval_cfg_in="~{eval_cfg_str}"
    eval_cfg_out=""
    if [[ ${#eval_files[@]} -gt 0 ]]; then
      mkdir -p eval_data
      for f in "${eval_files[@]}"; do
        base_f=$(basename "${f}")
        ln -sf "${f}" "eval_data/${base_f}"
        if [[ "${base_f}" == *example_info.json && "${base_f}" != "example_info.json" ]]; then
          ln -sf "${f}" "eval_data/example_info.json"
        fi
      done
      if [[ -n "${eval_cfg_in}" ]]; then
        eval_cfg_out="${PWD}/eval_data/eval.dataset_config.pbtxt"
        python3 -c '
import os, re, sys
cfg_in, cfg_out, data_dir = sys.argv[1], sys.argv[2], sys.argv[3]
with open(cfg_in, "r", encoding="utf-8") as fh:
    content = fh.read()
def repl(match):
    new_path = os.path.join(data_dir, os.path.basename(match.group(1)))
    return "tfrecord_path: \"" + new_path + "\""
updated, count = re.subn(r"tfrecord_path:\s*\"([^\"]+)\"", repl, content)
if count == 0:
    updated += "\ntfrecord_path: \"" + os.path.join(data_dir, "*.tfrecord*") + "\"\n"
with open(cfg_out, "w", encoding="utf-8") as fh:
    fh.write(updated)
' "${eval_cfg_in}" "${eval_cfg_out}" "${PWD}/eval_data"
      fi
    fi

    init_ckpt_tar="~{init_ckpt_tar_str}"
    init_ckpt_uri="~{init_ckpt_uri_str}"
    init_ckpt=""
    if [[ -n "${init_ckpt_tar}" ]]; then
      mkdir -p init_checkpoint
      tar -xzf "${init_ckpt_tar}" -C init_checkpoint
      ckpt_index=$(find init_checkpoint -name "*.index" | head -n 1 || true)
      if [[ -n "${ckpt_index}" ]]; then
        init_ckpt="${PWD}/${ckpt_index%.index}"
      else
        init_ckpt="${PWD}/init_checkpoint"
      fi
    elif [[ -n "${init_ckpt_uri}" ]]; then
      init_ckpt="${init_ckpt_uri}"
    fi

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    train_bin=""
    if [[ -x /opt/deepvariant/bin/train ]]; then
      train_bin="/opt/deepvariant/bin/train"
    elif command -v train >/dev/null 2>&1; then
      train_bin=$(command -v train)
    fi

    if [[ -n "${train_bin}" ]]; then
      tune_cfg="${eval_cfg_out:-${train_cfg_out}}"
      cfg_path="${PWD}/dv_config.py"
      if [[ -n "~{config_file_str}" ]]; then
        cp "~{config_file_str}" "${cfg_path}"
      else
        python3 -c '
import sys
dv_config = """\"\"\"Config for use with the custom training DeepVariant Loop.\"\"\"

import ml_collections


def get_exome_config(
    config: ml_collections.ConfigDict,
) -> ml_collections.ConfigDict:
  \"\"\"Config parameters for exome training.\"\"\"

  # Exome Dataset
  config.train_dataset_pbtxt = \x27/path/to/your/train.dataset_config.pbtxt\x27
  config.tune_dataset_pbtxt = \x27/path/to/your/tune.dataset_config.pbtxt\x27
  # If set to 0, use full validation dataset.
  config.num_validation_examples = 0

  config.num_epochs = 80
  config.learning_rate = 0.01
  config.learning_rate_num_epochs_per_decay = 2.0
  config.learning_rate_decay_rate = 0.9999
  config.rho = 0.9763046740422171
  config.momentum = 0.9848544529312561
  config.epsilon = 0.8696723762650027
  config.warmup_steps = 718
  config.weight_decay = 0.1
  config.backbone_dropout_rate = 0.22517227651098964

  config.init_checkpoint = \x27\x27

  return config


def get_config(config_name: str) -> ml_collections.ConfigDict:
  \"\"\"Training parameters.\"\"\"
  config = ml_collections.ConfigDict()

  config.model_type = \x27inception_v3\x27
  config.trial = 0  # Used to allow for replicates during training.

  # Default Dataset
  config.train_dataset_pbtxt = \x27/path/to/your/train.dataset_config.pbtxt\x27
  config.tune_dataset_pbtxt = \x27/path/to/your/tune.dataset_config.pbtxt\x27

  config.best_checkpoint_metric = \x27tune/f1_weighted\x27
  config.batch_size = 16384
  config.num_epochs = 10
  config.num_validation_examples = 1500000
  config.optimizer = \x27rmsprop\x27

  # Training hyperparameters
  config.learning_rate = 0.001
  config.learning_rate_num_epochs_per_decay = 2.0
  config.learning_rate_decay_rate = 0.947
  config.average_decay = 0.999
  config.label_smoothing = 1e-6
  config.rho = 0.9
  config.momentum = 0.9
  config.epsilon = 1.0
  config.warmup_steps = 10_000
  config.init_checkpoint = \x27\x27
  config.init_backbone_with_imagenet = False
  config.best_metrics = \x27tune/f1_weighted\x27
  config.weight_decay = 0.00004
  config.backbone_dropout_rate = 0.2
  # Stop training when this many consecutive evaluations yield no improvement.
  config.early_stopping_patience = 10

  # TensorBoard Options
  config.log_every_steps = 100
  # Tuning happens at every epoch. The frequency can be increased here.
  config.tune_every_steps = 100_000

  # Data Pipeline Options
  config.prefetch_buffer_bytes = 16 * 1000 * 1000
  config.shuffle_buffer_elements = 10_000
  config.input_read_threads = 32

  # Placeholder value for limiting training examples. 0=No limit.
  config.limit = 0

  if config_name == \x27exome\x27:
    config = get_exome_config(config)
  elif config_name == \x27base\x27:
    # Use the base config.
    pass
  else:
    raise ValueError(f\x27Unknown config_name: {config_name}\x27)

  return config
"""
with open(sys.argv[1], "w", encoding="utf-8") as fh:
    fh.write(dv_config)
' "${cfg_path}"
      fi

      train_args=(
        --config="${cfg_path}:~{config_name}"
        --config.train_dataset_pbtxt="${train_cfg_out}"
        --config.tune_dataset_pbtxt="${tune_cfg}"
        --config.num_epochs="~{num_epochs}"
        --config.learning_rate="~{learning_rate}"
        --config.num_validation_examples="~{num_validation_examples}"
        --config.batch_size="~{batch_size}"
        --experiment_dir="${model_dir}"
        --strategy="~{strategy}"
      )
      if [[ -n "${init_ckpt}" ]]; then
        train_args+=(--config.init_checkpoint="${init_ckpt}")
      fi
      if [[ "~{limit}" -gt 0 ]]; then
        train_args+=(--config.limit="~{limit}")
      fi

      "${train_bin}" "${train_args[@]}" "${extra_args_arr[@]}" 2>&1 | tee train.log
    elif [[ -x /opt/deepvariant/bin/model_train ]]; then
      train_args=(
        --dataset_config_pbtxt="${train_cfg_out}"
        --train_dir="${model_dir}"
        --batch_size="~{batch_size}"
        --learning_rate="~{learning_rate}"
      )
      if [[ -n "${init_ckpt}" ]]; then
        train_args+=(--start_from_checkpoint="${init_ckpt}")
      fi
      /opt/deepvariant/bin/model_train "${train_args[@]}" "${extra_args_arr[@]}" 2>&1 | tee train.log
    else
      echo "ERROR: Neither /opt/deepvariant/bin/train, train on PATH, nor /opt/deepvariant/bin/model_train was found in container" >&2
      exit 1
    fi

    best_ckpt=""
    if [[ -f "${model_dir}/checkpoints/checkpoint" ]]; then
      best_ckpt=$(sed -n 's/model_checkpoint_path: "\(.*\)"/\1/p' "${model_dir}/checkpoints/checkpoint" | head -n 1 || true)
    elif [[ -f "${model_dir}/checkpoint" ]]; then
      best_ckpt=$(sed -n 's/model_checkpoint_path: "\(.*\)"/\1/p' "${model_dir}/checkpoint" | head -n 1 || true)
    fi
    printf '%s\n' "${best_ckpt}" > best_checkpoint.txt

    tar -czf "${model_dir}.tar.gz" "${model_dir}"
    rm -rf "${model_dir}"
  >>>

  output {
    File model_dir_tar = "~{model_dir_name}.tar.gz"
    File train_log = "train.log"
    String best_checkpoint = read_string("best_checkpoint.txt")
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
    gpu: gpu_enabled
  }
}

task model_eval {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Evaluates a trained DeepVariant model checkpoint against evaluation TFRecords and packages evaluation outputs into a compressed tarball"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/deepvariant-model-train/deepvariant-model-train.wdl"
    outputs: {
      eval_dir_tar: "Compressed tarball containing DeepVariant model evaluation metrics and summaries"
    }
    topic: "genomics,genetic_variation,machine_learning"
    species: "human,eukaryote"
    operation: "model_evaluation"
    input_sample_required: "eval_tfrecords:validation_data:tfrecord,eval_dataset_config:configuration:pbtxt,model_dir_tar:model_checkpoint:tar_format"
    input_sample_optional: "none"
    input_reference_required: "none"
    input_reference_optional: "none"
    output_sample: "eval_dir_tar:quality_control_metrics:tar_format"
    output_reference: "none"
  }

  parameter_meta {
    eval_tfrecords: "Array of shuffled evaluation/validation TFRecord files (and optional example_info.json)"
    eval_dataset_config: "Evaluation dataset configuration file (.dataset_config.pbtxt)"
    model_dir_tar: "Compressed tarball containing the trained DeepVariant model checkpoint directory"
    eval_dir_name: "Name of the output evaluation directory and archive prefix"
    batch_size: "Evaluation batch size"
    extra_args: "Optional additional command-line arguments passed to DeepVariant evaluation"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    gpu_enabled: "Whether GPU acceleration is enabled for the task"
    num_gpus: "Number of GPUs requested for evaluation"
    docker_image: "Container image URI providing DeepVariant GPU evaluation binaries"
  }

  input {
    Array[File] eval_tfrecords
    File eval_dataset_config
    File model_dir_tar
    String eval_dir_name = "eval_output"
    Int batch_size = 256
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Boolean gpu_enabled = true
    Int num_gpus = 1
    String docker_image = "google/deepvariant:1.6.1-gpu"
  }

  command <<<
    set -eo pipefail

    echo "Starting DeepVariant model evaluation (gpu_enabled=~{gpu_enabled}, num_gpus=~{num_gpus})"

    eval_dir="~{eval_dir_name}"
    mkdir -p eval_data checkpoint_stage "${eval_dir}"

    eval_files=(~{sep(" ", quote(eval_tfrecords))})
    for f in "${eval_files[@]}"; do
      base_f=$(basename "${f}")
      ln -sf "${f}" "eval_data/${base_f}"
      if [[ "${base_f}" == *example_info.json && "${base_f}" != "example_info.json" ]]; then
        ln -sf "${f}" "eval_data/example_info.json"
      fi
    done

    eval_cfg_out="${PWD}/eval_data/eval.dataset_config.pbtxt"
    python3 -c '
import os, re, sys
cfg_in, cfg_out, data_dir = sys.argv[1], sys.argv[2], sys.argv[3]
with open(cfg_in, "r", encoding="utf-8") as fh:
    content = fh.read()
def repl(match):
    new_path = os.path.join(data_dir, os.path.basename(match.group(1)))
    return "tfrecord_path: \"" + new_path + "\""
updated, count = re.subn(r"tfrecord_path:\s*\"([^\"]+)\"", repl, content)
if count == 0:
    updated += "\ntfrecord_path: \"" + os.path.join(data_dir, "*.tfrecord*") + "\"\n"
with open(cfg_out, "w", encoding="utf-8") as fh:
    fh.write(updated)
' "~{eval_dataset_config}" "${eval_cfg_out}" "${PWD}/eval_data"

    tar -xzf "~{model_dir_tar}" -C checkpoint_stage
    ckpt_index=$(find checkpoint_stage -name "*.index" | head -n 1 || true)
    if [[ -n "${ckpt_index}" ]]; then
      ckpt_dir=$(dirname "${PWD}/${ckpt_index}")
      ckpt_prefix="${PWD}/${ckpt_index%.index}"
    else
      ckpt_dir="${PWD}/checkpoint_stage"
      ckpt_prefix=""
    fi

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    train_bin=""
    if [[ -x /opt/deepvariant/bin/train ]]; then
      train_bin="/opt/deepvariant/bin/train"
    elif command -v train >/dev/null 2>&1; then
      train_bin=$(command -v train)
    fi

    if [[ -x /opt/deepvariant/bin/model_eval ]]; then
      /opt/deepvariant/bin/model_eval \
        --dataset_config_pbtxt="${eval_cfg_out}" \
        --checkpoint_dir="${ckpt_dir}" \
        --eval_dir="${eval_dir}" \
        --batch_size="~{batch_size}" \
        "${extra_args_arr[@]}"
    elif [[ -n "${train_bin}" ]]; then
      python3 -c '
import sys
eval_cfg, batch_size, init_ckpt = sys.argv[1:4]
lines = [
    "import ml_collections",
    "def get_config(config_name=\"base\"):",
    "    config = ml_collections.ConfigDict()",
    "    config.model_type = \"inception_v3\"",
    "    config.trial = 0",
    f"    config.train_dataset_pbtxt = {eval_cfg!r}",
    f"    config.tune_dataset_pbtxt = {eval_cfg!r}",
    "    config.best_checkpoint_metric = \"tune/f1_weighted\"",
    f"    config.batch_size = {int(batch_size)}",
    "    config.num_epochs = 1",
    "    config.num_validation_examples = 0",
    "    config.optimizer = \"rmsprop\"",
    "    config.learning_rate = 0.0001",
    "    config.learning_rate_num_epochs_per_decay = 2.0",
    "    config.learning_rate_decay_rate = 0.947",
    "    config.average_decay = 0.999",
    "    config.label_smoothing = 1e-6",
    "    config.rho = 0.9",
    "    config.momentum = 0.9",
    "    config.epsilon = 1.0",
    "    config.warmup_steps = 0",
    f"    config.init_checkpoint = {init_ckpt!r}",
    "    config.init_backbone_with_imagenet = False",
    "    config.best_metrics = \"tune/f1_weighted\"",
    "    config.weight_decay = 0.00004",
    "    config.backbone_dropout_rate = 0.2",
    "    config.early_stopping_patience = 10",
    "    config.log_every_steps = 1",
    "    config.tune_every_steps = 1",
    "    config.prefetch_buffer_bytes = 16000000",
    "    config.shuffle_buffer_elements = 1000",
    "    config.input_read_threads = 8",
    "    config.limit = 1",
    "    return config",
]
with open("dv_eval_config.py", "w", encoding="utf-8") as fh:
    fh.write("\n".join(lines) + "\n")
' "${eval_cfg_out}" "~{batch_size}" "${ckpt_prefix}"
      "${train_bin}" \
        --experiment_dir="${eval_dir}" \
        --config="dv_eval_config.py:base" \
        --config.limit=1 \
        "${extra_args_arr[@]}"
    else
      echo "ERROR: Neither /opt/deepvariant/bin/model_eval, /opt/deepvariant/bin/train, nor train on PATH was found in container" >&2
      exit 1
    fi

    tar -czf "${eval_dir}.tar.gz" "${eval_dir}"
    rm -rf "${eval_dir}"
  >>>

  output {
    File eval_dir_tar = "~{eval_dir_name}.tar.gz"
  }

  runtime {
    docker: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
    gpu: gpu_enabled
  }
}
