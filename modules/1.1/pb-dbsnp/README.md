# pb-dbsnp (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module wrapping `pbrun dbsnp` for annotating variant calls in a VCF file using a dbSNP database.

## Overview

`pbrun dbsnp` annotates variants in an input VCF file with matching variant identifiers from a bgzipped, Tabix-indexed dbSNP `.vcf.gz` database. The task co-locates `in_dbsnp_file` and the optional `in_dbsnp_tbi` index via symlinks in a local `inputs/` directory before invoking Parabricks with `--preserve-file-symlinks`.

## Container Image

- Default: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `dbsnp`

Runs `pbrun dbsnp` to annotate a VCF file against a dbSNP database.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `in_vcf` | `File` | *(required)* | Input VCF file to annotate |
| `in_dbsnp_file` | `File` | *(required)* | Input dbSNP database in bgzipped VCF (`.vcf.gz`) format |
| `in_dbsnp_tbi` | `File?` | `None` | Optional Tabix index (`.tbi`) corresponding to `in_dbsnp_file` |
| `output_prefix` | `String` | *(required)* | Prefix for the output annotated VCF filename |
| `extra_args` | `Array[String]?` | `None` | Additional arguments passed to `pbrun dbsnp` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated for the task |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated for the task |
| `gpu_enabled` | `Boolean` | `true` | Request GPU execution in `runtime` |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `annotated_vcf` | `File` | Annotated VCF file (`<output_prefix>.dbsnp.vcf`) |

## Testing

`testrun_hpc.wdl` downloads a regional dbSNP VCF via WILDS `ww-testdata`, derives an unannotated test VCF, runs `pb_dbsnp.dbsnp`, and validates the annotated output:

```bash
sprocket run testrun_hpc.wdl
# or
miniwdl run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.1** using a `runtime {}` block and explicit `input:` blocks in `call` statements.
- See `modules/1.2/pb-dbsnp/` for the WDL 1.2 version using `requirements {}` and `hints {}`.
