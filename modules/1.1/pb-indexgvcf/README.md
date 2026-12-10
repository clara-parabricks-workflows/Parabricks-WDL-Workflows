# pb-indexgvcf (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module wrapping `pbrun indexgvcf` for creating `.tbi` or `.idx` index files for VCF and GVCF files.

## Overview

`pbrun indexgvcf` generates a `.tbi` index for bgzipped `.vcf.gz`/`.g.vcf.gz` inputs or an `.idx` index for uncompressed `.g.vcf` inputs in the same directory as the input file. This task symlinks `in_gvcf` into the working directory and passes `--preserve-file-symlinks` so the generated index is written directly into the task working directory rather than the read-only input mount.

## Container Image

- Default: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `indexgvcf`

Runs `pbrun indexgvcf` on a VCF or GVCF file.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `in_gvcf` | `File` | *(required)* | Input `.vcf.gz`, `.g.vcf`, or `.g.vcf.gz` file to index |
| `extra_args` | `Array[String]?` | `None` | Additional arguments passed to `pbrun indexgvcf` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated for the task |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated for the task |
| `gpu_enabled` | `Boolean` | `true` | Request GPU execution in `runtime` |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `gvcf_index` | `File` | Generated index file (`.tbi` for `.gz` inputs, `.idx` for uncompressed inputs) |

## Testing

`testrun_hpc.wdl` generates minimal bgzipped and uncompressed GVCFs, runs `pb_indexgvcf.indexgvcf` on both, and validates the resulting `.tbi` and `.idx` outputs:

```bash
sprocket run testrun_hpc.wdl
# or
miniwdl run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.1** using a `runtime {}` block and explicit `input:` blocks in `call` statements.
- See `modules/1.2/pb-indexgvcf/` for the WDL 1.2 version using `requirements {}` and `hints {}`.
