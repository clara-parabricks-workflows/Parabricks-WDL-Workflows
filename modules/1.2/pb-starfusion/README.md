# pb-starfusion (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module wrapping `pbrun starfusion` for candidate fusion transcript identification from RNA-Seq chimeric junctions.

## Overview

`pbrun starfusion` implements the STAR-Fusion algorithm to detect fusion transcripts from a `Chimeric.out.junction` file and a CTAT genome resource library. Any symlinks created inside the STAR-Fusion output directory are dereferenced before task completion so sandboxed executors such as Sprocket do not reject external link targets.

In WDL 1.2, both the CTAT genome library (`genome_lib_dir`) and the STAR-Fusion output (`out_dir`) are passed natively as `Directory` types.

## Container Image

- Default: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `starfusion`

Runs `pbrun starfusion` to detect candidate fusion transcripts.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `chimeric_junction` | `File` | *(required)* | `Chimeric.out.junction` file from STAR or `pb-rna-fq2bam` |
| `genome_lib_dir` | `Directory?` | `None` | Optional CTAT genome resource library directory; takes precedence over `genome_lib_tar` |
| `genome_lib_tar` | `File?` | `None` | Optional compressed tarball containing the CTAT genome resource library directory; required unless `genome_lib_dir` is provided |
| `output_prefix` | `String` | `"starfusion_out"` | Name of the STAR-Fusion output directory |
| `extra_args` | `Array[String]?` | `None` | Additional arguments passed to `pbrun starfusion` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated and passed to `--num-threads` |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated for the task |
| `gpu_enabled` | `Boolean` | `true` | Request GPU execution in `requirements` |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `out_dir` | `Directory` | STAR-Fusion output directory |

## Testing

`testrun_hpc.wdl` builds a miniature CTAT genome library and chimeric junction file from nf-core test assets, runs `pb_starfusion.starfusion`, and verifies the output directory:

```bash
sprocket run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.2** using `requirements {}` + `hints {}` and native `Directory` I/O.
- See `modules/1.1/pb-starfusion/` for the WDL 1.1 version using `.tar.gz` archives.
