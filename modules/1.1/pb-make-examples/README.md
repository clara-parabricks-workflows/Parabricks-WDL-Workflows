# pb-make-examples Module (WDL 1.1)

A WDL 1.1 module for [NVIDIA Clara Parabricks](https://docs.nvidia.com/clara/parabricks/v4.8.0/tutorials/deep-variant-training-using-parabricks.html) `pbrun make_examples`, which provides GPU-accelerated generation of labeled TensorFlow Example (`tf.Example`) TFRecord shards for training custom DeepVariant models.

## Overview

`pbrun make_examples` combines a reference genome, aligned BAM reads, truth variant VCF calls, and high-confidence BED regions to generate sharded, gzip-compressed TFRecord files (`*.with_label.tfrecord*.gz`) and optional `*.example_info.json` metadata ready for `pbrun shuffle`, `model_train`, and `model_eval`.

## Module Structure

- **`pb-make-examples.wdl`**: Main WDL 1.1 module defining the `make_examples` task
- **`testrun_hpc.wdl`**: HPC GPU test workflow (`make_examples_example`) using DeepVariant chr20 quickstart data
- **`module.json`**: WDL module manifest
- **`README.md`**: Module documentation and usage examples

## Available Tasks

### `make_examples`

Runs `pbrun make_examples` in training mode with side-by-side symlinking of reference, BAM, and truth VCF index files.

**Inputs:**
- `reference_fasta` (`File`): Reference genome FASTA file matching the aligned BAM reads
- `reference_fasta_fai` (`File`): FASTA index (`.fai`) file for `reference_fasta`
- `reads_bam` (`File`): Aligned, coordinate-sorted BAM file
- `reads_bai` (`File`): BAM index (`.bai`) file for `reads_bam`
- `truth_variants_vcf` (`File`): Tabix-indexed bgzipped truth variants VCF
- `truth_variants_tbi` (`File`): Tabix index (`.tbi`) file for `truth_variants_vcf`
- `confident_regions_bed` (`File`): High-confidence genomic regions BED file
- `output_prefix` (`String`): Prefix for output TFRecord and metadata files
- `mode` (`String`, default=`"shortread"`): Sequencing mode (`shortread`, `pacbio`, or `ont`)
- `disable_use_window_selector_model` (`Boolean`, default=`true`): Pass `--disable-use-window-selector-model`
- `channel_insert_size` (`Boolean`, default=`true`): Pass `--channel-insert-size` when `true`, or `--no-channel-insert-size` when `false`
- `intervals` (`Array[String]?`, optional): Genomic interval strings passed via repeated `-L` flags (e.g., `["chr1"]` or `["chr21"]`)
- `interval_file` (`Array[File]?`, optional): BED interval file(s) passed via repeated `--interval-file` flags
- `proposed_variants` (`File?`, optional): Proposed candidate variants VCF passed via `--proposed-variants`
- `num_streams_per_gpu` (`Int?`, optional): Number of streams per GPU passed via `--num-streams-per-gpu` (e.g., `4`)
- `num_cpu_threads_per_stream` (`Int?`, optional): Number of CPU threads per stream passed via `--num-cpu-threads-per-stream` (e.g., `8`)
- `extra_args` (`Array[String]?`, optional): Additional CLI flags/values passed to `pbrun make_examples` (one token per array element, e.g., `["--min-mapping-quality", "10"]`)
- `cpu_cores` (`Int`, default=`8`): Number of CPU cores allocated
- `memory_gb` (`Int`, default=`32`): Memory allocation in GB
- `num_gpus` (`Int`, default=`1`): Number of GPUs passed to `--num-gpus`
- `gpu_enabled` (`Boolean`, default=`true`): Request GPU resources in `runtime`
- `docker_image` (`String`, default=`"nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"`): Container image URI

**Outputs:**
- `tfrecords` (`Array[File]`): Sharded gzipped labeled TFRecord files matching `<output_prefix>.with_label.tfrecord*.gz`
- `example_info` (`File?`): Optional JSON file describing tensor shape and channels

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-make-examples/pb-make-examples.wdl" as pb_make_examples

workflow my_deepvariant_prep {
  input {
    File reference_fasta
    File reference_fasta_fai
    File reads_bam
    File reads_bai
    File truth_variants_vcf
    File truth_variants_tbi
    File confident_regions_bed
  }

  call pb_make_examples.make_examples {
    input:
      reference_fasta = reference_fasta,
      reference_fasta_fai = reference_fasta_fai,
      reads_bam = reads_bam,
      reads_bai = reads_bai,
      truth_variants_vcf = truth_variants_vcf,
      truth_variants_tbi = truth_variants_tbi,
      confident_regions_bed = confident_regions_bed,
      output_prefix = "training_set"
  }

  output {
    Array[File] tfrecords = make_examples.tfrecords
    File? example_info = make_examples.example_info
  }
}
```

## Testing

Because `pbrun make_examples` requires NVIDIA GPU hardware, testing is provided via `testrun_hpc.wdl`:

```bash
sprocket run modules/1.1/pb-make-examples/testrun_hpc.wdl --entrypoint make_examples_example
miniwdl run modules/1.1/pb-make-examples/testrun_hpc.wdl
```

## Container Image

Uses `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1` (NVIDIA Clara Parabricks DeepVariant training container).
