# pb-pacbio-germline Pipeline (WDL 1.2)

**Complexity Level:** Basic

NVIDIA Clara Parabricks WDL 1.2 pipeline for GPU-accelerated PacBio HiFi long-read germline alignment and variant calling (`minimap2` + `DeepVariant`) using `pbrun pacbio_germline`, with automatic reference FASTA index generation.

## Overview

This pipeline aligns PacBio HiFi long-read FASTQ or BAM/CRAM inputs to a reference genome and calls germline variants:

1. **Conditional FASTA indexing (`samtools-faidx`)**: If `reference_fasta_fai` is omitted, builds `<reference>.fai` from `reference_fasta`.
2. **PacBio alignment and variant calling (`pb-pacbio-germline`)**: Runs NVIDIA Clara Parabricks GPU-accelerated `pbrun pacbio_germline` using the resolved FASTA index, optional pre-built minimap2 index (`.mmi`), and optional interval files or gVCF mode.

## Optional Index Auto-Build Behavior

- Providing `reference_fasta_fai` skips `samtools_faidx`.
- Omitting `reference_fasta_fai` automatically runs `samtools_faidx`, resolves the index via `select_first([...])`, and exposes it via the optional `built_fasta_fai` output for reuse.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reference_fasta` | `File` | *required* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built FASTA index (`.fai`); auto-built if omitted |
| `reads_fq` | `File?` | `None` | Optional input PacBio FASTQ/FASTQ.GZ file (mutually exclusive with `reads_bam`) |
| `reads_bam` | `File?` | `None` | Optional input PacBio BAM/CRAM file (mutually exclusive with `reads_fq`) |
| `minimap2_index` | `File?` | `None` | Optional pre-built minimap2 minimizer index (`.mmi`) |
| `interval_file` | `Array[File]?` | `None` | Optional interval files restricting analysis regions |
| `output_prefix` | `String` | *required* | Prefix for output filenames |
| `output_fmt` | `String` | `"bam"` | Output alignment format (`"bam"` or `"cram"`) |
| `gvcf` | `Boolean` | `false` | Emit gVCF (`.g.vcf.gz`) using `--gvcf` instead of VCF (`.vcf.gz`) |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `pbrun pacbio_germline` |
| `cpu_cores` | `Int` | `8` | CPU cores allocated for `pb-pacbio-germline` |
| `memory_gb` | `Int` | `32` | Memory in GB allocated for `pb-pacbio-germline` |
| `num_gpus` | `Int` | `1` | Number of GPUs for `pb-pacbio-germline` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU execution requirement |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |
| `faidx_cpu_cores` | `Int` | `2` | CPU cores for conditional `samtools faidx` |
| `faidx_memory_gb` | `Int` | `4` | Memory in GB for conditional `samtools faidx` |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bam` | `File` | Aligned, coordinate-sorted BAM or CRAM file |
| `bai` | `File` | Index file (`.bai` or `.crai`) |
| `vcf` | `File` | Output germline VCF (`.vcf.gz`) or gVCF (`.g.vcf.gz`) file |
| `built_fasta_fai` | `File?` | Generated FASTA index (`.fai`) when `reference_fasta_fai` was omitted |

## WDL 1.1 vs 1.2 Differences

- **WDL 1.1** (`pipelines/1.1/pb-pacbio-germline/`): Uses explicit `input:` blocks in all `call` statements and `runtime {}` blocks in tasks for compatibility with WDL 1.1 engines (Sprocket, miniWDL, Cromwell).
- **WDL 1.2** (`pipelines/1.2/pb-pacbio-germline/`): Uses implicit `call` inputs and `requirements {}` + `hints {}` blocks. Inputs and outputs are otherwise identical.

## Usage & Testing

Run with your own inputs:

```bash
sprocket run pipelines/1.2/pb-pacbio-germline/pb-pacbio-germline.wdl pipelines/1.2/pb-pacbio-germline/inputs.json
```

Run the HPC GPU test workflow (auto-provisions WILDS test data and tests conditional FASTA index generation):

```bash
sprocket run pipelines/1.2/pb-pacbio-germline/testrun_hpc.wdl
```

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
