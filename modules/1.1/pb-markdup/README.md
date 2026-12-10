# pb-markdup (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for marking duplicate reads in BAM/CRAM alignment files using `pbrun markdup`.

## Overview

This module wraps `pbrun markdup`, the accelerated equivalent of `gatk MarkDuplicates`. Input BAM/CRAM files must be queryname-sorted (e.g., via `pb-bamsort` with `sort_order = "queryname"`) and contain at least one read group line.

## Module Structure

- **Task**: `markdup` (`pb-markdup.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`markdup_example` using WILDS `ww-testdata` and `pb-bamsort`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.1`

## Tasks

### `markdup`

Locates and tags duplicate reads in a queryname-sorted BAM or CRAM file and writes a coordinate-sorted BAM with index.

**Inputs:**
- `in_bam` (`File`): Input queryname-sorted BAM or CRAM file with read groups
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): FASTA index (`.fai`) file for `reference_fasta`
- `output_prefix` (`String`): Prefix for output BAM, index, and optional metrics files
- `duplicate_metrics` (`Boolean`, default: `false`): If `true`, outputs duplicate metrics via `--out-duplicate-metrics`
- `extra_args` (`Array[String]?`): Optional extra CLI arguments passed to `pbrun markdup` (e.g., `["--gpusort"]`, `["--gpuwrite"]`, `["--markdups-assume-sortorder-queryname"]`)
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs allocated for the task
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `marked_bam` (`File`): Duplicate-marked output BAM file (`<output_prefix>.bam`)
- `marked_bai` (`File`): BAM index file (`<output_prefix>.bam.bai`)
- `duplicate_metrics_file` (`File?`): Duplicate metrics summary file (`<output_prefix>_duplicate_metrics.txt`) when `duplicate_metrics` is `true`

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.1/pb-markdup/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `markdup` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/markdup.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
