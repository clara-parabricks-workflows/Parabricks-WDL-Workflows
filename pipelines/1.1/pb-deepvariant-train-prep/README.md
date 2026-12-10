# pb-deepvariant-train-prep Pipeline (WDL 1.1)

**Complexity Level:** Basic

A WDL 1.1 pipeline for GPU-accelerated [NVIDIA Clara Parabricks](https://docs.nvidia.com/clara/parabricks/v4.8.0/tutorials/deep-variant-training-using-parabricks.html) DeepVariant training and validation dataset preparation (`pbrun make_examples` and `pbrun shuffle`).

## Overview

`pb-deepvariant-train-prep` orchestrates the data preparation phase of custom DeepVariant model training for both training and validation splits:

1. **Optional Reference Indexing (`samtools_faidx`)**: Generates a `.fai` index automatically if `reference_fasta_fai` is not supplied.
2. **Example Generation (`pb-make-examples`)**: Runs `pbrun make_examples` in training mode on both the training and validation BAM/truth/BED datasets to emit labeled TFRecord shards.
3. **Global Shuffling (`pb-shuffle`)**: Runs `pbrun shuffle` on the training and validation TFRecord shards to produce shuffled TFRecords and `DeepVariantDatasetConfig` `.pbtxt` files ready for downstream `model_train` and `model_eval`.

## Pipeline Structure

- **`pb-deepvariant-train-prep.wdl`**: Main WDL 1.1 workflow (`pb_deepvariant_train_prep`)
- **`testrun_hpc.wdl`**: HPC GPU test workflow (`pb_deepvariant_train_prep_example`) using DeepVariant chr20 quickstart data
- **`inputs.json`**: Example input template with placeholder paths and pinned container images
- **`module.json`**: WDL module manifest declaring local module dependencies
- **`README.md`**: Pipeline documentation and usage instructions

## Workflow Inputs

### Required Inputs

- `reference_fasta` (`File`): Reference genome FASTA file
- `train_bam` (`File`): Aligned, coordinate-sorted training BAM file
- `train_bai` (`File`): BAM index (`.bai`) for `train_bam`
- `train_truth_vcf` (`File`): Bgzipped truth variants VCF for training labels
- `train_truth_tbi` (`File`): Tabix index (`.tbi`) for `train_truth_vcf`
- `train_confident_regions_bed` (`File`): High-confidence regions BED file for training
- `eval_bam` (`File`): Aligned, coordinate-sorted validation BAM file
- `eval_bai` (`File`): BAM index (`.bai`) for `eval_bam`
- `eval_truth_vcf` (`File`): Bgzipped truth variants VCF for validation labels
- `eval_truth_tbi` (`File`): Tabix index (`.tbi`) for `eval_truth_vcf`
- `eval_confident_regions_bed` (`File`): High-confidence regions BED file for validation

### Key Optional Inputs

- `reference_fasta_fai` (`File?`): Pre-built FASTA index (`.fai`); generated automatically via `samtools faidx` if omitted
- `train_dataset_name` (`String`, default=`"train"`): Training dataset name written into `train_dataset_config_pbtxt`
- `train_output_prefix` (`String`, default=`"train"`): Output prefix for training shards and config
- `train_intervals` (`Array[String]?`): Optional target genomic interval strings passed via `-L` for training (e.g., `["chr1"]`)
- `train_interval_file` (`Array[File]?`): Optional target BED intervals for training example generation
- `train_proposed_variants` (`File?`): Optional proposed candidate variants VCF for training
- `eval_dataset_name` (`String`, default=`"eval"`): Validation dataset name written into `eval_dataset_config_pbtxt`
- `eval_output_prefix` (`String`, default=`"eval"`): Output prefix for validation shards and config
- `eval_intervals` (`Array[String]?`): Optional target genomic interval strings passed via `-L` for validation (e.g., `["chr21"]`)
- `eval_interval_file` (`Array[File]?`): Optional target BED intervals for validation example generation
- `eval_proposed_variants` (`File?`): Optional proposed candidate variants VCF for validation
- `mode` (`String`, default=`"shortread"`): Sequencing platform mode (`shortread`, `pacbio`, or `ont`)
- `disable_use_window_selector_model` (`Boolean`, default=`true`): Use Variant Reads window selector model
- `channel_insert_size` (`Boolean`, default=`true`): Include the `insert_size` channel in pileup images
- `num_streams_per_gpu` (`Int?`): Optional number of streams per GPU for `pbrun make_examples` (e.g., `4`)
- `num_cpu_threads_per_stream` (`Int?`): Optional number of CPU threads per stream for `pbrun make_examples` (e.g., `8`)
- `direct_num_workers` (`Int`, default=`4`): Number of writer threads for `pbrun shuffle`
- `make_examples_extra_args` (`Array[String]?`): Extra CLI arguments passed to `pbrun make_examples`
- `shuffle_extra_args` (`Array[String]?`): Extra CLI arguments passed to `pbrun shuffle`
- `cpu_cores` (`Int`, default=`8`), `memory_gb` (`Int`, default=`32`), `num_gpus` (`Int`, default=`1`), `gpu_enabled` (`Boolean`, default=`true`): Resource settings
- `parabricks_docker_image` (`String`, default=`"nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"`): Parabricks DeepVariant training container
- `samtools_docker_image` (`String`, default=`"getwilds/samtools:1.19"`): samtools container

## Workflow Outputs

- `train_shuffled_tfrecords` (`Array[File]`): Globally shuffled training TFRecord shards
- `train_dataset_config_pbtxt` (`File`): Training dataset configuration `.pbtxt`
- `train_example_info` (`File?`): Optional training `example_info.json` metadata file
- `eval_shuffled_tfrecords` (`Array[File]`): Globally shuffled validation TFRecord shards
- `eval_dataset_config_pbtxt` (`File`): Validation dataset configuration `.pbtxt`
- `eval_example_info` (`File?`): Optional validation `example_info.json` metadata file

## Usage

```bash
sprocket run pipelines/1.1/pb-deepvariant-train-prep/pb-deepvariant-train-prep.wdl \
  pipelines/1.1/pb-deepvariant-train-prep/inputs.json \
  --entrypoint pb_deepvariant_train_prep
```

```bash
miniwdl run pipelines/1.1/pb-deepvariant-train-prep/pb-deepvariant-train-prep.wdl \
  -i pipelines/1.1/pb-deepvariant-train-prep/inputs.json
```

## Testing

Because `pbrun make_examples` and `pbrun shuffle` require NVIDIA GPUs, testing is provided via `testrun_hpc.wdl`:

```bash
sprocket run pipelines/1.1/pb-deepvariant-train-prep/testrun_hpc.wdl \
  --entrypoint pb_deepvariant_train_prep_example
miniwdl run pipelines/1.1/pb-deepvariant-train-prep/testrun_hpc.wdl
```

## Container Images

- `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1`
- `getwilds/samtools:1.19`
