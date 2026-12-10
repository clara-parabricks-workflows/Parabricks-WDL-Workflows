# pb-starfusion (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module wrapping `pbrun starfusion` for candidate fusion transcript identification from RNA-Seq chimeric junctions.

## Overview

`pbrun starfusion` implements the STAR-Fusion algorithm to detect fusion transcripts from a `Chimeric.out.junction` file and a CTAT genome resource library. Any symlinks created inside the STAR-Fusion output directory are dereferenced before archiving so sandboxed executors such as Sprocket do not reject external link targets.

In WDL 1.1, the CTAT genome library input (`genome_lib_tar`) and STAR-Fusion output (`out_dir_tar`) are exchanged as compressed `.tar.gz` `File` archives.

## Container Image

- Default: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `starfusion`

Runs `pbrun starfusion` to detect candidate fusion transcripts.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `chimeric_junction` | `File` | *(required)* | `Chimeric.out.junction` file from STAR or `pb-rna-fq2bam` |
| `genome_lib_tar` | `File` | *(required)* | Compressed tarball containing the CTAT genome resource library directory |
| `output_prefix` | `String` | `"starfusion_out"` | Name of the output directory and tarball prefix |
| `extra_args` | `Array[String]?` | `None` | Additional arguments passed to `pbrun starfusion` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated and passed to `--num-threads` |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated for the task |
| `gpu_enabled` | `Boolean` | `true` | Request GPU execution in `runtime` |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `out_dir_tar` | `File` | Compressed tarball of the STAR-Fusion output directory |

## Testing

`testrun_hpc.wdl` builds a miniature CTAT genome library and chimeric junction file from nf-core test assets, runs `pb_starfusion.starfusion`, and verifies the output tarball:

```bash
sprocket run testrun_hpc.wdl
# or
miniwdl run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.1** using a `runtime {}` block and `.tar.gz` `File` archives for directory inputs/outputs.
- See `modules/1.2/pb-starfusion/` for the WDL 1.2 version using native `Directory` inputs and outputs.
