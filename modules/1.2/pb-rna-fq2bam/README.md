# pb-rna-fq2bam (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module wrapping `pbrun rna_fq2bam` for GPU-accelerated splice-aware RNA-Seq alignment (STAR) and optional duplicate marking.

## Overview

`pbrun rna_fq2bam` aligns paired-end or single-end RNA-Seq FASTQ reads against a STAR genome index, sorts the alignments, optionally marks duplicate reads, and optionally generates QC metrics and chimeric junction outputs for downstream variant or fusion calling.

In WDL 1.2, this module seamlessly accepts **either** a native WDL 1.2 `Directory` (`genome_lib_dir`) **or** a compressed tarball `File` (`star_index_tar`, such as the output of WILDS `ww-star.build_index`), and outputs QC metrics natively as a `Directory?` (`qc_metrics_dir`).

## Container Image

- Default: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `rna_fq2bam`

Runs `pbrun rna_fq2bam` on RNA-Seq FASTQ inputs.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reads` | `Array[File]` | *(required)* | Input RNA-Seq FASTQ files (R1/R2 pairs for paired-end, or individual files when `single_ended = true`) |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_fasta_fai` | `File` | *(required)* | FASTA index (`.fai`) corresponding to `reference_fasta` |
| `genome_lib_dir` | `Directory?` | `None` | Optional native STAR genome index directory; takes precedence over `star_index_files` and `star_index_tar` |
| `star_index_files` | `Array[File]?` | `None` | Optional pre-built local STAR genome index files; staged via zero-copy symlinks and takes precedence over `star_index_tar` |
| `star_index_tar` | `File?` | `None` | Optional compressed tarball containing the STAR genome index directory; required unless `genome_lib_dir` or `star_index_files` is provided |
| `output_prefix` | `String` | *(required)* | Prefix for output filenames |
| `output_fmt` | `String` | `"bam"` | Output format (`"bam"` or `"cram"`) |
| `single_ended` | `Boolean` | `false` | Set to `true` for single-end reads (`--in-se-fq`) |
| `qc_metrics` | `Boolean` | `false` | Generate QC metrics directory (`--out-qc-metrics-dir`) |
| `duplicate_metrics` | `Boolean` | `false` | Generate duplicate metrics file (`--out-duplicate-metrics`) |
| `read_files_command` | `String?` | `None` | Command to decompress input FASTQs (e.g., `"zcat"`) |
| `extra_args` | `Array[String]?` | `None` | Additional arguments passed to `pbrun rna_fq2bam` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated for the task |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated and passed to `--num-gpus` |
| `gpu_enabled` | `Boolean` | `true` | Request GPU execution in `requirements` |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bam` | `File` | Aligned and coordinate-sorted BAM or CRAM file |
| `bai` | `File` | Index file (`.bai` or `.crai`) |
| `duplicate_metrics_file` | `File?` | Duplicate metrics report when `duplicate_metrics = true` |
| `chimeric_junction` | `File?` | `Chimeric.out.junction` file if chimeric detection options are supplied |
| `qc_metrics_dir` | `Directory?` | QC metrics directory when `qc_metrics = true` |

## Testing

`testrun_hpc.wdl` provisions reference and FASTQ test data from WILDS `ww-testdata`, builds a STAR index with WILDS `ww-star`, executes `rna_fq2bam` on GPU, and validates the outputs:

```bash
sprocket run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.2** using `requirements {}` + `hints {}` and native `Directory` I/O.
- See `modules/1.1/pb-rna-fq2bam/` for the WDL 1.1 version compatible with Cromwell and miniWDL.
