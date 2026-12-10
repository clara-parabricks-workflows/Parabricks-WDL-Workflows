# pb-collectmultiplemetrics (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module wrapping `pbrun collectmultiplemetrics` for GPU-accelerated GATK `CollectMultipleMetrics`.

## Overview

`pbrun collectmultiplemetrics` generates BAM quality-control metrics including alignment summary, insert size, quality score distribution, mean quality by cycle, base distribution by cycle, GC bias, sequencing artifacts, and quality yield metrics.

In WDL 1.2, the generated QC metrics directory is returned natively as a `Directory` (`qc_metrics_dir`).

## Container Image

- Default: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `collectmultiplemetrics`

Runs `pbrun collectmultiplemetrics` on an aligned BAM file.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `in_bam` | `File` | *(required)* | Input aligned BAM file |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_fasta_fai` | `File` | *(required)* | FASTA index (`.fai`) corresponding to `reference_fasta` |
| `output_prefix` | `String` | *(required)* | Prefix for the QC metrics output directory |
| `gen_all_metrics` | `Boolean` | `true` | Pass `--gen-all-metrics` to run all QC analyses |
| `extra_args` | `Array[String]?` | `None` | Additional arguments passed to `pbrun collectmultiplemetrics` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated for the task |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated and passed to `--num-gpus` |
| `gpu_enabled` | `Boolean` | `true` | Request GPU execution in `requirements` |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `qc_metrics_dir` | `Directory` | Directory containing the QC metric reports |

## Testing

`testrun_hpc.wdl` downloads reference and BAM test data from WILDS `ww-testdata`, runs `pb_collectmultiplemetrics.collectmultiplemetrics`, and validates the output directory:

```bash
sprocket run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.2** using `requirements {}` + `hints {}` and native `Directory` output.
- See `modules/1.1/pb-collectmultiplemetrics/` for the WDL 1.1 version returning a `.tar.gz` archive.
