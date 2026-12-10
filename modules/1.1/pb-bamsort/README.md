# pb-bamsort (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for sorting BAM/CRAM alignment files using `pbrun bamsort`.

## Overview

This module wraps `pbrun bamsort`, the accelerated equivalent of `picard SortSam`. It supports coordinate, queryname, and templatecoordinate sort orders with Picard or fgbio sort compatibility.

## Module Structure

- **Task**: `bamsort` (`pb-bamsort.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`bamsort_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.1`

## Tasks

### `bamsort`

Sorts an input BAM or CRAM file according to the specified sort order.

**Inputs:**
- `in_bam` (`File`): Input BAM or CRAM file to sort
- `reference_fasta` (`File?`): Reference genome FASTA file passed to `--ref` (required by `pbrun bamsort` v4.8.0)
- `reference_fasta_fai` (`File?`): FASTA index (`.fai`) file for `reference_fasta`
- `output_prefix` (`String`): Prefix for the sorted output BAM file
- `sort_order` (`String`, default: `"coordinate"`): Sort order (`"coordinate"`, `"queryname"`, or `"templatecoordinate"`)
- `extra_args` (`Array[String]?`): Optional extra CLI arguments passed to `pbrun bamsort` (e.g., `["--sort-compatibility", "fgbio"]`, `["--gpusort"]`, `["--gpuwrite"]`)
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs allocated for the task
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `sorted_bam` (`File`): Sorted output BAM file (`<output_prefix>.bam`)
- `sorted_bai` (`File?`): Index file (`<output_prefix>.bam.bai`) when generated (coordinate sort)

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.1/pb-bamsort/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `bamsort` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/bamsort.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
