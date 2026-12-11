# pb-fq2bam-meth Pipeline (WDL 1.2)

**Complexity Level:** Basic

NVIDIA Clara Parabricks WDL 1.2 pipeline for GPU-accelerated bisulfite sequencing (BS-Seq) alignment, coordinate sorting, duplicate marking, and optional methylation metrics or BQSR using `pbrun fq2bam_meth`, with automatic reference index generation.

## Overview

This pipeline orchestrates bisulfite reference indexing and GPU-accelerated methylation-aware alignment from raw BS-Seq FASTQ reads:

1. **Conditional FASTA indexing (`samtools-faidx`)**: If `reference_fasta_fai` is omitted, builds `<reference>.fai` from `reference_fasta`.
2. **Conditional bwa-meth indexing (`bwameth-index`)**: If no pre-built bwa-meth index (`bwameth_index_dir`, `bwameth_index_files`, or `bwameth_index_tar`) is provided, builds a bwa-meth bisulfite reference index tarball from `reference_fasta`.
3. **GPU-accelerated BS-Seq alignment (`pb-fq2bam-meth`)**: Runs `pbrun fq2bam_meth` using the resolved indices and optional methylation metrics, BQSR known sites, and interval files.

## Optional Index Auto-Build Behavior

- Providing `reference_fasta_fai` skips `samtools_faidx`.
- Providing `bwameth_index_dir` (highest precedence), `bwameth_index_files` (staged via zero-copy symlinks), or `bwameth_index_tar` skips `bwameth_index`.
- Omitting either index triggers automatic index generation and resolves the resulting file via `select_first([...])`. Any newly built index is exposed as an optional workflow output (`built_fasta_fai`, `built_bwameth_index_tar`) for reuse.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reads` | `Array[File]` | *required* | BS-Seq FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended) |
| `reference_fasta` | `File` | *required* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built FASTA index (`.fai`); auto-built if omitted |
| `bwameth_index_tar` | `File?` | `None` | Optional pre-built bwa-meth index tarball; auto-built if no pre-built bwa-meth index is provided |
| `bwameth_index_files` | `Array[File]?` | `None` | Optional pre-built local bwa-meth index files (`.bwameth.c2t*`); avoids tarball extraction and takes precedence over `bwameth_index_tar` |
| `bwameth_index_dir` | `Directory?` | `None` | Optional directory containing pre-built local bwa-meth index files (`.bwameth.c2t*`); avoids tarball extraction and takes precedence over `bwameth_index_files` and `bwameth_index_tar` |
| `interval_file` | `Array[File]?` | `None` | Optional interval files restricting BQSR regions |
| `known_sites` | `Array[File]?` | `None` | Optional known variant sites VCF/VCF.GZ files for BQSR |
| `output_fmt` | `String` | `"bam"` | Output format (`"bam"` or `"cram"`) |
| `single_ended` | `Boolean` | `false` | Set to `true` for single-ended FASTQ reads |
| `meth_metrics` | `Boolean` | `false` | Output methylation metrics via `--out-meth-metrics` |
| `output_prefix` | `String` | *required* | Prefix for output filenames |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `pbrun fq2bam_meth` |
| `cpu_cores` | `Int` | `8` | CPU cores allocated for `pb-fq2bam-meth` |
| `memory_gb` | `Int` | `32` | Memory in GB allocated for `pb-fq2bam-meth` |
| `num_gpus` | `Int` | `1` | Number of GPUs for `pb-fq2bam-meth` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU execution requirement |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |
| `bwameth_index_cpu_cores` | `Int` | `4` | CPU cores for conditional bwa-meth index generation |
| `bwameth_index_memory_gb` | `Int` | `8` | Memory in GB for conditional bwa-meth index generation |
| `faidx_cpu_cores` | `Int` | `2` | CPU cores for conditional `samtools faidx` |
| `faidx_memory_gb` | `Int` | `4` | Memory in GB for conditional `samtools faidx` |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bam` | `File` | Aligned, coordinate-sorted methylation-aware BAM or CRAM file |
| `bai` | `File` | Index file (`.bai` or `.crai`) |
| `meth_metrics_file` | `File?` | Optional methylation metrics file (when `meth_metrics` is `true`) |
| `bqsr_table` | `File?` | Optional BQSR recalibration table (when `known_sites` is provided) |
| `built_fasta_fai` | `File?` | Generated FASTA index (`.fai`) when `reference_fasta_fai` was omitted |
| `built_bwameth_index_tar` | `File?` | Generated bwa-meth index tarball when `bwameth_index_tar` was omitted |

## WDL 1.1 vs 1.2 Differences

- **WDL 1.1** (`pipelines/1.1/pb-fq2bam-meth/`): Uses explicit `input:` blocks in all `call` statements and `runtime {}` blocks in tasks for compatibility with WDL 1.1 engines (Sprocket, miniWDL, Cromwell).
- **WDL 1.2** (`pipelines/1.2/pb-fq2bam-meth/`): Uses implicit `call` inputs and `requirements {}` + `hints {}` blocks. Inputs and outputs are otherwise identical.

## Usage & Testing

Run with your own inputs:

```bash
sprocket run pb-fq2bam-meth.wdl inputs.json
```

Run the HPC GPU test workflow (auto-provisions WILDS test data and tests conditional index generation):

```bash
sprocket run testrun_hpc.wdl
```

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
