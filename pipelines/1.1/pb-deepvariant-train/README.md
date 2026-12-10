# pb-deepvariant-train Pipeline (WDL 1.1)

**Complexity Level:** Intermediate

A WDL 1.1 end-to-end pipeline for GPU-accelerated [NVIDIA Clara Parabricks](https://docs.nvidia.com/clara/parabricks/v4.8.0/tutorials/deep-variant-training-using-parabricks.html) DeepVariant model training and evaluation, aligned with the official NVIDIA Clara Parabricks [`Retraining_DeepVariant.ipynb`](https://github.com/clara-parabricks-workflows/deepvariant-retraining-notebook/blob/main/Retraining_DeepVariant.ipynb) notebook and [`dv_config.py`](https://github.com/clara-parabricks-workflows/deepvariant-retraining-notebook/blob/main/dv_config.py).

## Overview

`pb-deepvariant-train` combines Parabricks GPU-accelerated training data preparation with DeepVariant 1.6+ custom training and optional standalone evaluation:

1. **Optional Reference Indexing (`samtools_faidx`)**: Generates a `.fai` index automatically if `reference_fasta_fai` is not supplied.
2. **Example Generation (`pb-make-examples`)**: Runs `pbrun make_examples` in training mode for both training and validation BAM/truth/BED splits (supporting `-L` intervals, `--num-streams-per-gpu`, and `--num-cpu-threads-per-stream`).
3. **Global Shuffling (`pb-shuffle`)**: Runs `pbrun shuffle` on training and validation TFRecord shards to generate shuffled TFRecords and `DeepVariantDatasetConfig` `.pbtxt` files.
4. **Model Training (`deepvariant-model-train.model_train`)**: Trains or fine-tunes a DeepVariant model on the shuffled datasets using `train --config=<dv_config.py>:<config_name>` with per-epoch tune-set evaluation, captures `train.log`, extracts `best_checkpoint` from `checkpoints/checkpoint`, and packages the checkpoints into `model_dir_tar`.
5. **Optional Standalone Model Evaluation (`deepvariant-model-train.model_eval`)**: Runs only when `run_standalone_eval` is `true` (default `false` because DeepVariant 1.6+ `train` already evaluates the tune set every epoch).

## Pipeline Structure

- **`pb-deepvariant-train.wdl`**: Main WDL 1.1 workflow (`pb_deepvariant_train`)
- **`testrun_hpc.wdl`**: HPC GPU test workflow (`pb_deepvariant_train_example`) using DeepVariant chr20 quickstart data
- **`inputs.json`**: Example input template matching `Retraining_DeepVariant.ipynb` (HG001 `chr1` train / `chr21` validation)
- **`module.json`**: WDL module manifest declaring local module dependencies
- **`README.md`**: Pipeline documentation and usage instructions

## Workflow Inputs

### Required Inputs

- `reference_fasta` (`File`): Reference genome FASTA file
- `train_bam`, `train_bai`, `train_truth_vcf`, `train_truth_tbi`, `train_confident_regions_bed`: Training alignment, truth VCF, and confident regions BED files
- `eval_bam`, `eval_bai`, `eval_truth_vcf`, `eval_truth_tbi`, `eval_confident_regions_bed`: Validation alignment, truth VCF, and confident regions BED files

### Key Optional Inputs

- `reference_fasta_fai` (`File?`): Pre-built FASTA index (`.fai`); generated automatically via `samtools faidx` if omitted
- `train_dataset_name` (`String`, default=`"train"`), `train_output_prefix` (`String`, default=`"train"`), `train_intervals` (`Array[String]?`), `train_interval_file` (`Array[File]?`), `train_proposed_variants` (`File?`): Training split options
- `eval_dataset_name` (`String`, default=`"eval"`), `eval_output_prefix` (`String`, default=`"eval"`), `eval_intervals` (`Array[String]?`), `eval_interval_file` (`Array[File]?`), `eval_proposed_variants` (`File?`): Validation split options
- `mode` (`String`, default=`"shortread"`), `disable_use_window_selector_model` (`Boolean`, default=`true`), `channel_insert_size` (`Boolean`, default=`true`), `num_streams_per_gpu` (`Int?`), `num_cpu_threads_per_stream` (`Int?`), `direct_num_workers` (`Int`, default=`4`): Parabricks preprocessing options
- `config_name` (`String`, default=`"base"`), `config_file` (`File?`): `dv_config.py` profile (`"base"` or `"exome"`) and optional custom config file
- `init_checkpoint_uri` (`String?`), `init_checkpoint_tar` (`File?`): Optional warm-start DeepVariant checkpoint URI (e.g. `gs://deepvariant/models/DeepVariant/1.6.1/checkpoints/wgs/deepvariant.wgs.ckpt`) or local checkpoint tarball
- `model_dir_name` (`String`, default=`"trained_model"`), `eval_dir_name` (`String`, default=`"eval_output"`): Output archive prefixes
- `num_epochs` (`Int`, default=`10`), `batch_size` (`Int`, default=`512`), `eval_batch_size` (`Int`, default=`256`), `learning_rate` (`Float`, default=`0.0001`), `num_validation_examples` (`Int`, default=`0`), `strategy` (`String`, default=`"mirrored"`), `limit` (`Int`, default=`0`), `run_standalone_eval` (`Boolean`, default=`false`): Model training and evaluation hyperparameters
- `make_examples_extra_args`, `shuffle_extra_args`, `model_train_extra_args`, `model_eval_extra_args` (`Array[String]?`): Extra CLI arguments per stage
- `cpu_cores` (`Int`, default=`8`), `memory_gb` (`Int`, default=`32`), `num_gpus` (`Int`, default=`1`), `gpu_enabled` (`Boolean`, default=`true`): Resource settings
- `parabricks_docker_image` (`String`, default=`"nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"`): Parabricks preprocessing container
- `deepvariant_docker_image` (`String`, default=`"google/deepvariant:1.6.1-gpu"`): DeepVariant training/evaluation container
- `samtools_docker_image` (`String`, default=`"getwilds/samtools:1.19"`): samtools container

## Workflow Outputs

- `train_shuffled_tfrecords` (`Array[File]`): Globally shuffled training TFRecord shards
- `train_dataset_config_pbtxt` (`File`): Training dataset configuration `.pbtxt`
- `eval_shuffled_tfrecords` (`Array[File]`): Globally shuffled validation TFRecord shards
- `eval_dataset_config_pbtxt` (`File`): Validation dataset configuration `.pbtxt`
- `model_dir_tar` (`File`): Compressed tarball containing trained DeepVariant model checkpoints and summaries
- `train_log` (`File`): Captured training log (`train.log`)
- `best_checkpoint` (`String`): Best checkpoint path parsed from `checkpoints/checkpoint`
- `eval_dir_tar` (`File?`): Optional compressed tarball containing standalone DeepVariant evaluation metrics when `run_standalone_eval` is `true`

## Usage

```bash
sprocket run pipelines/1.1/pb-deepvariant-train/pb-deepvariant-train.wdl \
  pipelines/1.1/pb-deepvariant-train/inputs.json \
  --entrypoint pb_deepvariant_train
```

```bash
miniwdl run pipelines/1.1/pb-deepvariant-train/pb-deepvariant-train.wdl \
  -i pipelines/1.1/pb-deepvariant-train/inputs.json
```

## Testing

Because all preprocessing, training, and evaluation steps require NVIDIA GPUs, testing is provided via `testrun_hpc.wdl`:

```bash
sprocket run pipelines/1.1/pb-deepvariant-train/testrun_hpc.wdl \
  --entrypoint pb_deepvariant_train_example
miniwdl run pipelines/1.1/pb-deepvariant-train/testrun_hpc.wdl
```

## Container Images

- `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1`
- `google/deepvariant:1.6.1-gpu`
- `getwilds/samtools:1.19`
