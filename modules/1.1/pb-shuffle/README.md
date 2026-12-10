# pb-shuffle Module (WDL 1.1)

A WDL 1.1 module for [NVIDIA Clara Parabricks](https://docs.nvidia.com/clara/parabricks/v4.8.0/tutorials/deep-variant-training-using-parabricks.html) `pbrun shuffle`, which globally shuffles labeled TensorFlow Example TFRecord shards and generates a `DeepVariantDatasetConfig` `.pbtxt` file for DeepVariant model training and evaluation.

## Overview

`pbrun shuffle` takes sharded TFRecord files produced by `pbrun make_examples`, symlinks them into a local `input_tfrecords/` directory, performs global shuffling, and emits shuffled gzip-compressed TFRecord shards (`<output_prefix>.shuffled*.gz`) alongside `<output_prefix>.dataset_config.pbtxt`.

## Module Structure

- **`pb-shuffle.wdl`**: Main WDL 1.1 module defining the `shuffle` task
- **`testrun_hpc.wdl`**: HPC GPU test workflow (`shuffle_example`) generating and shuffling DeepVariant chr20 test examples
- **`module.json`**: WDL module manifest
- **`README.md`**: Module documentation and usage examples

## Available Tasks

### `shuffle`

Runs `pbrun shuffle` over an array of labeled TFRecord shards.

**Inputs:**
- `tfrecords` (`Array[File]`): Array of labeled TFRecord shard files from `pbrun make_examples`
- `output_prefix` (`String`): Prefix for output shuffled TFRecord shards and `dataset_config.pbtxt`
- `dataset_name` (`String`): Dataset name recorded inside `dataset_config.pbtxt`
- `direct_num_workers` (`Int`, default=`4`): Number of writer threads (`--direct-num-workers`)
- `extra_args` (`Array[String]?`, optional): Additional CLI flags/values passed to `pbrun shuffle` (one token per array element)
- `cpu_cores` (`Int`, default=`8`): Number of CPU cores allocated
- `memory_gb` (`Int`, default=`32`): Memory allocation in GB
- `num_gpus` (`Int`, default=`1`): Number of GPUs passed to `--num-gpus`
- `gpu_enabled` (`Boolean`, default=`true`): Request GPU resources in `runtime`
- `docker_image` (`String`, default=`"nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"`): Container image URI

**Outputs:**
- `shuffled_tfrecords` (`Array[File]`): Globally shuffled gzip-compressed TFRecord shards (`<output_prefix>.shuffled*.gz`)
- `dataset_config_pbtxt` (`File`): Generated `DeepVariantDatasetConfig` file (`<output_prefix>.dataset_config.pbtxt`)

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-shuffle/pb-shuffle.wdl" as pb_shuffle

workflow my_shuffle_workflow {
  input {
    Array[File] tfrecords
  }

  call pb_shuffle.shuffle {
    input:
      tfrecords = tfrecords,
      output_prefix = "training_set",
      dataset_name = "HG001"
  }

  output {
    Array[File] shuffled_tfrecords = shuffle.shuffled_tfrecords
    File dataset_config_pbtxt = shuffle.dataset_config_pbtxt
  }
}
```

## Testing

Because `pbrun shuffle` requires NVIDIA GPU hardware, testing is provided via `testrun_hpc.wdl`:

```bash
sprocket run modules/1.1/pb-shuffle/testrun_hpc.wdl --entrypoint shuffle_example
miniwdl run modules/1.1/pb-shuffle/testrun_hpc.wdl
```

## Container Image

Uses `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1` (NVIDIA Clara Parabricks DeepVariant training container).
