# pb-bammetrics (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module wrapping `pbrun bammetrics` for accelerated GATK4 `CollectWgsMetrics`.

## Overview

`pbrun bammetrics` evaluates coverage and read-quality metrics across an aligned whole-genome BAM file, including base/mapping quality pass fractions and coverage depth distributions.

## Container Image

- Default: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `bammetrics`

Runs `pbrun bammetrics` on an aligned BAM file.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `in_bam` | `File` | *(required)* | Input aligned BAM file |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_fasta_fai` | `File` | *(required)* | FASTA index (`.fai`) corresponding to `reference_fasta` |
| `output_prefix` | `String` | *(required)* | Prefix for the output metrics filename |
| `extra_args` | `Array[String]?` | `None` | Additional arguments passed to `pbrun bammetrics` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated and passed to `--num-threads` |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated for the task |
| `gpu_enabled` | `Boolean` | `true` | Request GPU execution in `runtime` |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `metrics_file` | `File` | Whole-genome coverage and quality metrics report (`<output_prefix>.bammetrics.txt`) |

## Testing

`testrun_hpc.wdl` downloads reference and BAM test data from WILDS `ww-testdata`, runs `pb_bammetrics.bammetrics`, and validates the output report:

```bash
sprocket run testrun_hpc.wdl
# or
miniwdl run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.1** using a `runtime {}` block and explicit `input:` blocks in `call` statements.
- See `modules/1.2/pb-bammetrics/` for the WDL 1.2 version using `requirements {}` and `hints {}`.
