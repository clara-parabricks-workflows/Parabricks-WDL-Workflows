# pb-rna-fq2bam Pipeline (WDL 1.1)

**Complexity Level:** Basic

NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated RNA-Seq FASTQ-to-BAM/CRAM alignment using `pbrun rna_fq2bam`, with automatic conditional reference FASTA indexing (`samtools faidx`) and conditional STAR genome index construction (WILDS `ww-star`).

## Overview

This pipeline automates end-to-end splice-aware RNA-Seq alignment and optional duplicate marking:

1. **Conditional Reference Indexing (`samtools_faidx`)**: If `reference_fasta_fai` is omitted, automatically builds a `.fai` index from `reference_fasta`.
2. **Conditional STAR Indexing (`ww_star.build_index`)**: If neither `star_index_files` nor `star_index_tar` is provided, builds a STAR genome index tarball using `reference_fasta` and `reference_gtf`.
3. **RNA-Seq Alignment (`rna_fq2bam`)**: Aligns paired-end or single-end RNA-Seq FASTQ reads on GPU using `pbrun rna_fq2bam`, producing sorted BAM/CRAM, index, optional duplicate metrics, optional chimeric junctions, and optional QC metrics tarball.

## Pipeline Structure

- **Workflow**: `pb_rna_fq2bam` (`pb-rna-fq2bam.wdl`)
- **Test workflow**: `pb_rna_fq2bam_example` (`testrun_hpc.wdl`, using WILDS `ww-testdata`)
- **Example inputs**: `inputs.json`
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.1`

## Dependencies

- WILDS module `ww-star` (`https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-star/ww-star.wdl`)
- Local module `../../../modules/1.1/samtools-faidx/samtools-faidx.wdl`
- Local module `../../../modules/1.1/pb-rna-fq2bam/pb-rna-fq2bam.wdl`

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reads` | `Array[File]` | *(required)* | Input RNA-Seq FASTQ files (R1/R2 pairs or single-end files) |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built `.fai` index (built automatically if omitted) |
| `reference_gtf` | `File?` | `None` | Reference GTF annotation file (required when neither `star_index_files` nor `star_index_tar` is provided) |
| `star_index_tar` | `File?` | `None` | Optional pre-built STAR genome index `.tar.gz` (built automatically if neither `star_index_files` nor `star_index_tar` is provided) |
| `star_index_files` | `Array[File]?` | `None` | Optional pre-built local STAR genome index files; avoids tarball extraction and takes precedence over `star_index_tar` |
| `output_prefix` | `String` | *(required)* | Prefix for output filenames |
| `output_fmt` | `String` | `"bam"` | Output format (`"bam"` or `"cram"`) |
| `single_ended` | `Boolean` | `false` | Set to `true` for single-end reads |
| `qc_metrics` | `Boolean` | `false` | Generate QC metrics archive |
| `duplicate_metrics` | `Boolean` | `false` | Generate duplicate marking metrics file |
| `read_files_command` | `String?` | `None` | Decompression command for `--read-files-command` (e.g., `"zcat"`) |
| `extra_args` | `Array[String]?` | `None` | Additional CLI arguments for `pbrun rna_fq2bam` |
| `sjdb_overhang` | `Int` | `100` | Overhang length for conditional STAR index generation |
| `genome_sa_index_nbases` | `Int` | `14` | `genomeSAindexNbases` for conditional STAR index generation |
| `star_index_cpu_cores` | `Int` | `8` | CPU cores for conditional STAR index generation |
| `star_index_memory_gb` | `Int` | `64` | Memory in GB for conditional STAR index generation |
| `cpu_cores` | `Int` | `8` | CPU cores for `rna_fq2bam` |
| `memory_gb` | `Int` | `32` | Memory in GB for `rna_fq2bam` |
| `num_gpus` | `Int` | `1` | GPUs allocated for `rna_fq2bam` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU acceleration |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bam` | `File` | Aligned and coordinate-sorted BAM or CRAM file |
| `bai` | `File` | Index file (`.bai` or `.crai`) |
| `duplicate_metrics_file` | `File?` | Duplicate metrics report when `duplicate_metrics = true` |
| `chimeric_junction` | `File?` | `Chimeric.out.junction` file if chimeric output is enabled |
| `qc_metrics_tar` | `File?` | Compressed tarball of QC metrics when `qc_metrics = true` |
| `built_fasta_fai` | `File?` | Generated FASTA index (`.fai`) when `reference_fasta_fai` was omitted |
| `built_star_index_tar` | `File?` | Generated STAR genome index tarball when no pre-built STAR index was provided |

## Usage

Run the pipeline with your own `inputs.json`:

```bash
sprocket run pipelines/1.1/pb-rna-fq2bam/pb-rna-fq2bam.wdl pipelines/1.1/pb-rna-fq2bam/inputs.json
# or
miniwdl run pipelines/1.1/pb-rna-fq2bam/pb-rna-fq2bam.wdl -i pipelines/1.1/pb-rna-fq2bam/inputs.json
```

Run the self-contained HPC GPU test workflow:

```bash
sprocket run pipelines/1.1/pb-rna-fq2bam/testrun_hpc.wdl
```

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
