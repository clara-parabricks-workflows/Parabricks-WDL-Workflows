# deepvariant-model-train (WDL 1.1)

A local helper WDL 1.1 module wrapping DeepVariant GPU model training (`model_train`) and model evaluation (`model_eval`) aligned with the official NVIDIA Clara Parabricks [`Retraining_DeepVariant.ipynb`](https://github.com/clara-parabricks-workflows/deepvariant-retraining-notebook/blob/main/Retraining_DeepVariant.ipynb) notebook and [`dv_config.py`](https://github.com/clara-parabricks-workflows/deepvariant-retraining-notebook/blob/main/dv_config.py) (`nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1`).

## Overview

This module provides two GPU-accelerated tasks:

- `model_train`: Stages shuffled TFRecord shards and `train_dataset_config` (plus optional evaluation TFRecords/config and an optional warm-start checkpoint tarball or remote URI), updates dataset configuration paths for the container working directory, writes or stages `dv_config.py` (`base` or `exome`), executes DeepVariant 1.6+ `/opt/deepvariant/bin/train` (or `train` on `PATH`, with legacy `/opt/deepvariant/bin/model_train` fallback), captures `train.log`, parses the best checkpoint from `checkpoints/checkpoint`, and archives the resulting model directory as `<model_dir_name>.tar.gz`.
- `model_eval`: Stages evaluation TFRecords and `eval_dataset_config`, extracts the trained model checkpoint tarball, executes DeepVariant model evaluation (`/opt/deepvariant/bin/model_eval` or DeepVariant 1.6+ evaluation via `train --config=dv_eval_config.py:base --config.limit=1`), and archives the evaluation output directory as `<eval_dir_name>.tar.gz`.

## Container Image

- Default: `google/deepvariant:1.6.1-gpu` (version-matched with `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1`)

## Tasks

### `model_train`

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `train_tfrecords` | `Array[File]` | *(required)* | Shuffled training TFRecord files (and optional `example_info.json`) |
| `train_dataset_config` | `File` | *(required)* | Training `.dataset_config.pbtxt` file |
| `eval_tfrecords` | `Array[File]?` | `None` | Optional evaluation/validation TFRecord files |
| `eval_dataset_config` | `File?` | `None` | Optional evaluation `.dataset_config.pbtxt` file |
| `config_name` | `String` | `"base"` | Config profile in `dv_config.py` (`"base"` or `"exome"`) |
| `config_file` | `File?` | `None` | Optional user-supplied `dv_config.py`; official `dv_config.py` is generated when omitted |
| `init_checkpoint_uri` | `String?` | `None` | Optional remote checkpoint URI (e.g. `gs://deepvariant/models/DeepVariant/1.6.1/checkpoints/wgs/deepvariant.wgs.ckpt`) |
| `init_checkpoint_tar` | `File?` | `None` | Optional compressed tarball of an initial checkpoint for warm-start training (overrides `init_checkpoint_uri`) |
| `model_dir_name` | `String` | `"trained_model"` | Output model directory name and archive prefix |
| `num_epochs` | `Int` | `10` | Number of training epochs (`--config.num_epochs`) |
| `batch_size` | `Int` | `512` | Training batch size (`--config.batch_size`) |
| `learning_rate` | `Float` | `0.0001` | Initial learning rate (`--config.learning_rate`) |
| `num_validation_examples` | `Int` | `0` | Validation examples per epoch (`--config.num_validation_examples`; `0` = full validation set) |
| `strategy` | `String` | `"mirrored"` | TensorFlow distribution strategy (`--strategy`) |
| `limit` | `Int` | `0` | Limit on training examples passed via `--config.limit` when `> 0` (`0` = no limit) |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to the DeepVariant training binary |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated for the task |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU allocation |
| `num_gpus` | `Int` | `1` | Number of GPUs requested |
| `docker_image` | `String` | `"google/deepvariant:1.6.1-gpu"` | Container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `model_dir_tar` | `File` | Compressed tarball (`~{model_dir_name}.tar.gz`) containing trained model checkpoints and summaries |
| `train_log` | `File` | Captured training log (`train.log`) |
| `best_checkpoint` | `String` | Best checkpoint path parsed from `checkpoints/checkpoint` |

### `model_eval`

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `eval_tfrecords` | `Array[File]` | *(required)* | Shuffled evaluation TFRecord files (and optional `example_info.json`) |
| `eval_dataset_config` | `File` | *(required)* | Evaluation `.dataset_config.pbtxt` file |
| `model_dir_tar` | `File` | *(required)* | Compressed tarball containing the trained DeepVariant model directory |
| `eval_dir_name` | `String` | `"eval_output"` | Output evaluation directory name and archive prefix |
| `batch_size` | `Int` | `256` | Evaluation batch size |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to DeepVariant evaluation |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated for the task |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU allocation |
| `num_gpus` | `Int` | `1` | Number of GPUs requested |
| `docker_image` | `String` | `"google/deepvariant:1.6.1-gpu"` | Container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `eval_dir_tar` | `File` | Compressed tarball (`~{eval_dir_name}.tar.gz`) containing evaluation outputs |

## Testing

Because model training and evaluation require GPU hardware and substantial memory, this module provides an HPC test workflow (`testrun_hpc.wdl`) that generates minimal synthetic TFRecords and runs both `model_train` and `model_eval`:

```bash
sprocket run testrun_hpc.wdl
# or
miniwdl run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.1** using `runtime { gpu: gpu_enabled }` and explicit `input:` blocks in `call` statements.
- Checkpoint and evaluation directories are passed and returned as `.tar.gz` `File` archives (`init_checkpoint_tar`, `model_dir_tar`, `eval_dir_tar`).
- See `modules/1.2/deepvariant-model-train/` for the WDL 1.2 version using `requirements {}`, `hints { gpu: num_gpus }`, and native `Directory` inputs/outputs.
