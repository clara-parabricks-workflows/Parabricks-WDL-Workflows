# pb-deepvariant-germline Pipeline (WDL 1.1)

**Complexity Level:** Intermediate

NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated end-to-end germline variant calling (BWA-MEM alignment, coordinate sorting, duplicate marking, optional BQSR, and DeepVariant) using `pbrun deepvariant_germline`, with automatic reference index generation.

## Overview

This pipeline orchestrates reference indexing and end-to-end germline variant calling from raw FASTQ reads to aligned BAM/CRAM and DeepVariant VCF/gVCF outputs:

1. **Conditional FASTA indexing (`samtools-faidx`)**: If `reference_fasta_fai` is omitted, builds `<reference>.fai` from `reference_fasta`.
2. **Conditional BWA indexing (WILDS `ww-bwa`)**: If `bwa_index_tar` is omitted, builds a BWA index tarball from `reference_fasta`.
3. **GPU-accelerated DeepVariant germline pipeline (`pb-deepvariant-germline`)**: Runs `pbrun deepvariant_germline` using the resolved indices and optional BQSR known sites, interval files, gVCF mode, duplicate metrics, and QC metrics.

## Optional Index Auto-Build Behavior

- Providing `reference_fasta_fai` skips `samtools_faidx`.
- Providing `bwa_index_tar` skips `ww_bwa.bwa_index`.
- Omitting either index triggers automatic index generation and resolves the resulting file via `select_first([...])`. Any newly built index is also exposed as an optional workflow output (`built_fasta_fai`, `built_bwa_index_tar`) for reuse.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reads` | `Array[File]` | *required* | FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended) |
| `reference_fasta` | `File` | *required* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built FASTA index (`.fai`); auto-built if omitted |
| `bwa_index_tar` | `File?` | `None` | Optional pre-built BWA index tarball; auto-built if omitted |
| `known_sites` | `Array[File]?` | `None` | Optional known variant sites VCF/VCF.GZ files for BQSR |
| `interval_file` | `Array[File]?` | `None` | Optional interval files restricting analysis regions |
| `qc_metrics` | `Boolean` | `false` | Generate QC metrics packaged as a `.tar.gz` archive |
| `duplicate_metrics` | `Boolean` | `false` | Output duplicate marking metrics |
| `gvcf` | `Boolean` | `false` | Generate gVCF output (`.g.vcf.gz`) instead of VCF (`.vcf.gz`) |
| `output_fmt` | `String` | `"bam"` | Output alignment format (`"bam"` or `"cram"`) |
| `single_ended` | `Boolean` | `false` | Set to `true` for single-ended FASTQ reads |
| `output_prefix` | `String` | *required* | Prefix for output filenames |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `pbrun deepvariant_germline` |
| `cpu_cores` | `Int` | `8` | CPU cores allocated for `pb-deepvariant-germline` |
| `memory_gb` | `Int` | `32` | Memory in GB allocated for `pb-deepvariant-germline` |
| `num_gpus` | `Int` | `1` | Number of GPUs for `pb-deepvariant-germline` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU runtime allocation |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |
| `bwa_index_cpu_cores` | `Int` | `8` | CPU cores for conditional BWA index generation |
| `bwa_index_memory_gb` | `Int` | `32` | Memory in GB for conditional BWA index generation |
| `faidx_cpu_cores` | `Int` | `2` | CPU cores for conditional `samtools faidx` |
| `faidx_memory_gb` | `Int` | `4` | Memory in GB for conditional `samtools faidx` |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bam` | `File` | Aligned, coordinate-sorted, duplicate-marked BAM or CRAM file |
| `bai` | `File` | Index file (`.bai` or `.crai`) |
| `vcf` | `File` | Germline variant calls in VCF (`.vcf.gz`) or gVCF (`.g.vcf.gz`) format |
| `bqsr_table` | `File?` | Optional BQSR recalibration table (when `known_sites` is provided) |
| `duplicate_metrics_file` | `File?` | Optional duplicate metrics file (when `duplicate_metrics` is `true`) |
| `qc_metrics_tar` | `File?` | Optional `.tar.gz` archive of QC metrics (when `qc_metrics` is `true`) |
| `built_fasta_fai` | `File?` | Generated FASTA index (`.fai`) when `reference_fasta_fai` was omitted |
| `built_bwa_index_tar` | `File?` | Generated BWA index tarball when `bwa_index_tar` was omitted |

## WDL 1.1 vs 1.2 Differences

- **WDL 1.1** (`pipelines/1.1/pb-deepvariant-germline/`): Uses explicit `input:` blocks in all `call` statements, `runtime {}` blocks in tasks, and packages optional QC metrics as a compressed `.tar.gz` `File` (`qc_metrics_tar`) for compatibility with WDL 1.1 engines (Sprocket, miniWDL, Cromwell).
- **WDL 1.2** (`pipelines/1.2/pb-deepvariant-germline/`): Uses implicit `call` inputs, `requirements {}` + `hints {}` blocks, and outputs optional QC metrics directly as a `Directory?` (`qc_metrics_dir`).

## Usage & Testing

Run with your own inputs:

```bash
sprocket run pb-deepvariant-germline.wdl inputs.json
```

Run the HPC GPU test workflow (auto-provisions WILDS test data and tests conditional index generation):

```bash
sprocket run testrun_hpc.wdl
```

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
