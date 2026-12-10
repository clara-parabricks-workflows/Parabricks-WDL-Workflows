# pb-genotypegvcf (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module wrapping `pbrun genotypegvcf` for accelerated GATK4 `GenotypeGVCFs` joint genotyping.

## Overview

`pbrun genotypegvcf` converts variant calls in GVCF (`.g.vcf` or `.g.vcf.gz`) format into a genotyped VCF file using the reference genome FASTA and its `.fai` index.

## Container Image

- Default: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `genotypegvcf`

Runs `pbrun genotypegvcf` to convert an input GVCF to a genotyped VCF.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `in_gvcf` | `File` | *(required)* | Input `.g.vcf` or `.g.vcf.gz` file |
| `in_gvcf_index` | `File?` | `None` | Optional index file (`.tbi` or `.idx`) for `in_gvcf` |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_fasta_fai` | `File` | *(required)* | FASTA index (`.fai`) corresponding to `reference_fasta` |
| `output_prefix` | `String` | *(required)* | Prefix for the output VCF filename |
| `extra_args` | `Array[String]?` | `None` | Additional arguments passed to `pbrun genotypegvcf` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated and passed to `--num-threads` |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated for the task |
| `gpu_enabled` | `Boolean` | `true` | Request GPU execution in `runtime` |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `vcf` | `File` | Genotyped VCF file (`<output_prefix>.vcf`) |

## Testing

`testrun_hpc.wdl` downloads a reference region via WILDS `ww-testdata`, constructs a minimal matching GVCF, runs `pb_genotypegvcf.genotypegvcf`, and validates the output VCF:

```bash
sprocket run testrun_hpc.wdl
# or
miniwdl run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.1** using a `runtime {}` block and explicit `input:` blocks in `call` statements.
- See `modules/1.2/pb-genotypegvcf/` for the WDL 1.2 version using `requirements {}` and `hints {}`.
