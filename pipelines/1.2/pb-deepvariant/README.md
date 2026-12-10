# pb-deepvariant Pipeline (WDL 1.2)

**Complexity Level:** Basic

NVIDIA Clara Parabricks WDL 1.2 pipeline for GPU-accelerated germline variant calling using `pbrun deepvariant`, with automatic reference FASTA index generation.

## Overview

This pipeline calls germline SNVs and indels from an aligned BAM or CRAM file:

1. **Conditional FASTA indexing (`samtools-faidx`)**: If `reference_fasta_fai` is omitted, builds `<reference>.fai` from `reference_fasta`.
2. **GPU-accelerated variant calling (`pb-deepvariant`)**: Runs `pbrun deepvariant` using the resolved FASTA index and optional interval files, custom DeepVariant model, proposed variants, or gVCF mode.

## Optional Index Auto-Build Behavior

- Providing `reference_fasta_fai` skips `samtools_faidx`.
- Omitting `reference_fasta_fai` automatically runs `samtools_faidx`, resolves the index via `select_first([...])`, and exposes it via the optional `built_fasta_fai` output for reuse.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `in_bam` | `File` | *required* | Input aligned BAM or CRAM file |
| `in_bai` | `File?` | `None` | Optional index file (`.bai` or `.crai`) for `in_bam` |
| `reference_fasta` | `File` | *required* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built FASTA index (`.fai`); auto-built if omitted |
| `interval_file` | `Array[File]?` | `None` | Optional BED interval files passed to `--interval-file` |
| `pb_model_file` | `File?` | `None` | Optional custom Parabricks DeepVariant model file |
| `proposed_variants` | `File?` | `None` | Optional bgzipped VCF (`.vcf.gz`) of proposed variants |
| `gvcf` | `Boolean` | `false` | Emit gVCF (`<output_prefix>.g.vcf.gz`) instead of VCF |
| `output_prefix` | `String` | *required* | Prefix for output variant files |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `pbrun deepvariant` |
| `cpu_cores` | `Int` | `8` | CPU cores allocated for `pb-deepvariant` |
| `memory_gb` | `Int` | `32` | Memory in GB allocated for `pb-deepvariant` |
| `num_gpus` | `Int` | `1` | Number of GPUs for `pb-deepvariant` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU execution requirement |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |
| `faidx_cpu_cores` | `Int` | `2` | CPU cores for conditional `samtools faidx` |
| `faidx_memory_gb` | `Int` | `4` | Memory in GB for conditional `samtools faidx` |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `vcf` | `File` | Output VCF (or gVCF when `gvcf` is `true`) containing called germline variants |
| `built_fasta_fai` | `File?` | Generated FASTA index (`.fai`) when `reference_fasta_fai` was omitted |

## WDL 1.1 vs 1.2 Differences

- **WDL 1.1** (`pipelines/1.1/pb-deepvariant/`): Uses explicit `input:` blocks in all `call` statements and `runtime {}` blocks in tasks for compatibility with WDL 1.1 engines (Sprocket, miniWDL, Cromwell).
- **WDL 1.2** (`pipelines/1.2/pb-deepvariant/`): Uses implicit `call` inputs and `requirements {}` + `hints {}` blocks. Inputs and outputs are otherwise identical.

## Usage & Testing

Run with your own inputs:

```bash
sprocket run pb-deepvariant.wdl inputs.json
```

Run the HPC GPU test workflow (auto-provisions WILDS test data and tests conditional FASTA index generation):

```bash
sprocket run testrun_hpc.wdl
```

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
