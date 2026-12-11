# pb-somatic Pipeline (WDL 1.1)

**Complexity Level:** Intermediate

NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated end-to-end somatic variant calling (BWA-MEM alignment, coordinate sorting, duplicate marking, optional BQSR, and Mutect2) using `pbrun somatic`, with automatic reference index generation.

## Overview

This pipeline orchestrates reference indexing and end-to-end somatic variant calling for tumor-only or matched tumor-normal samples from raw FASTQ reads to aligned BAM/CRAM and somatic VCF outputs:

1. **Conditional FASTA indexing (`samtools-faidx`)**: If `reference_fasta_fai` is omitted, builds `<reference>.fai` from `reference_fasta`.
2. **Conditional BWA indexing (WILDS `ww-bwa`)**: If neither `bwa_index_files` nor `bwa_index_tar` is provided, builds a BWA index tarball from `reference_fasta`.
3. **GPU-accelerated somatic pipeline (`pb-somatic`)**: Runs `pbrun somatic` using the resolved indices, tumor FASTQ reads, optional matched normal FASTQ reads, and optional BQSR known sites, intervals, Mutect2 germline resource, force-calling alleles, and QC metrics.

## Optional Index Auto-Build Behavior

- Providing `reference_fasta_fai` skips `samtools_faidx`.
- Providing pre-built local `bwa_index_files` (staged via zero-copy symlinks, takes precedence over `bwa_index_tar`) or `bwa_index_tar` skips `ww_bwa.bwa_index`.
- Omitting either index triggers automatic index generation from `reference_fasta` and resolves the resulting file via `select_first([...])`. Any newly built index is also exposed as an optional workflow output (`built_fasta_fai`, `built_bwa_index_tar`) for reuse.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `tumor_reads` | `Array[File]` | *required* | Tumor FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended) |
| `normal_reads` | `Array[File]?` | `None` | Optional matched normal FASTQ files (R1/R2 pairs for paired-end, or one or more files for single-ended) |
| `reference_fasta` | `File` | *required* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built FASTA index (`.fai`); auto-built if omitted |
| `bwa_index_tar` | `File?` | `None` | Optional pre-built BWA index tarball; auto-built if neither `bwa_index_files` nor `bwa_index_tar` is provided |
| `bwa_index_files` | `Array[File]?` | `None` | Optional pre-built local BWA index files (`.amb`, `.ann`, `.bwt`, `.pac`, `.sa`); avoids tarball extraction and takes precedence over `bwa_index_tar` |
| `known_sites` | `Array[File]?` | `None` | Optional known variant sites VCF/VCF.GZ files for BQSR |
| `interval_file` | `Array[File]?` | `None` | Optional interval files restricting analysis regions |
| `mutect_germline_resource` | `File?` | `None` | Optional population VCF.GZ germline resource file for Mutect2 |
| `mutect_alleles` | `File?` | `None` | Optional VCF.GZ file of alleles to force-call in Mutect2 |
| `qc_metrics` | `Boolean` | `false` | Generate QC metrics packaged as a `.tar.gz` archive |
| `single_ended` | `Boolean` | `false` | Set to `true` for single-ended FASTQ reads |
| `output_fmt` | `String` | `"bam"` | Output alignment format (`"bam"` or `"cram"`) |
| `output_prefix` | `String` | *required* | Prefix for output filenames |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `pbrun somatic` |
| `cpu_cores` | `Int` | `8` | CPU cores allocated for `pb-somatic` |
| `memory_gb` | `Int` | `32` | Memory in GB allocated for `pb-somatic` |
| `num_gpus` | `Int` | `1` | Number of GPUs for `pb-somatic` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU runtime allocation |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |
| `bwa_index_cpu_cores` | `Int` | `8` | CPU cores for conditional BWA index generation |
| `bwa_index_memory_gb` | `Int` | `32` | Memory in GB for conditional BWA index generation |
| `faidx_cpu_cores` | `Int` | `2` | CPU cores for conditional `samtools faidx` |
| `faidx_memory_gb` | `Int` | `4` | Memory in GB for conditional `samtools faidx` |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `tumor_bam` | `File` | Aligned, coordinate-sorted, duplicate-marked tumor BAM or CRAM file |
| `tumor_bai` | `File` | Index file (`.bai` or `.crai`) for the tumor BAM or CRAM file |
| `normal_bam` | `File?` | Optional aligned normal BAM or CRAM file (when `normal_reads` is provided) |
| `normal_bai` | `File?` | Optional index file for the normal BAM or CRAM file |
| `vcf` | `File` | Somatic variant calls in compressed VCF (`.vcf.gz`) format |
| `tumor_recal` | `File?` | Optional tumor BQSR recalibration table (when `known_sites` is provided) |
| `normal_recal` | `File?` | Optional normal BQSR recalibration table (when both `known_sites` and `normal_reads` are provided) |
| `qc_metrics_tar` | `File?` | Optional `.tar.gz` archive of QC metrics (when `qc_metrics` is `true`) |
| `built_fasta_fai` | `File?` | Generated FASTA index (`.fai`) when `reference_fasta_fai` was omitted |
| `built_bwa_index_tar` | `File?` | Generated BWA index tarball when no pre-built BWA index (`bwa_index_files` or `bwa_index_tar`) was provided |

## WDL 1.1 vs 1.2 Differences

- **WDL 1.1** (`pipelines/1.1/pb-somatic/`): Uses explicit `input:` blocks in all `call` statements, `runtime {}` blocks in tasks, accepts pre-built local BWA indices via `bwa_index_files` or `bwa_index_tar`, and packages optional QC metrics as a compressed `.tar.gz` `File` (`qc_metrics_tar`) for compatibility with WDL 1.1 engines (Sprocket, miniWDL, Cromwell).
- **WDL 1.2** (`pipelines/1.2/pb-somatic/`): Uses implicit `call` inputs, `requirements {}` + `hints {}` blocks (including numeric `gpu` hints), additionally accepts `Directory? bwa_index_dir`, and outputs optional QC metrics directly as a `Directory?` (`qc_metrics_dir`).

## Usage & Testing

Run with your own inputs:

```bash
sprocket run pipelines/1.1/pb-somatic/pb-somatic.wdl @pipelines/1.1/pb-somatic/inputs.json
```

Run the small HPC GPU test workflow (auto-provisions WILDS test data and tests conditional index generation):

```bash
sprocket run pipelines/1.1/pb-somatic/testrun_hpc.wdl
```

### Large-Scale GIAB Test (`testrun_giab.wdl`)

`testrun_giab.wdl` runs full-genome tumor/normal somatic calling on **GIAB HG008** (`HG008-T` tumor + `HG008-N-D` matched normal) against **GRCh38** (`GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta`) using the public AWS S3 `giab` bucket (`https://giab.s3.amazonaws.com/`), then validates tumor and normal BAM integrity (`samtools quickcheck`), alignment stats (`samtools flagstat`), and non-empty somatic VCF variant counts.

#### Option 1: Pre-stage data and reference indices once with `giab-stage-data` (Recommended)

Use the [`giab-stage-data`](../giab-stage-data/README.md) workflow to download GRCh38 and HG008 tumor/normal FASTQs to disk and build `.fai` and local BWA index files once (without tarball packaging overhead), so you can reuse the staged reference across multiple `pb-somatic` and `pb-germline` runs:

```bash
# Stage GRCh38 reference, build .fai and BWA index, and download HG008-T + HG008-N-D lane 1 (~32.4 GB)
sprocket run pipelines/1.1/giab-stage-data/giab-stage-data.wdl \
  @pipelines/1.1/giab-stage-data/inputs.json \
  giab_stage_data.stage_hg001=false
```

Create an inputs JSON (for example, `giab_somatic_inputs.json`) pointing to the paths written in `giab_stage_data`'s `outputs.json`:

```json
{
  "pb_somatic_giab_test.reference_fasta": "/path/to/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta",
  "pb_somatic_giab_test.reference_fasta_fai": "/path/to/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.fai",
  "pb_somatic_giab_test.bwa_index_files": [
    "/path/to/bwa_index/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.amb",
    "/path/to/bwa_index/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.ann",
    "/path/to/bwa_index/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.bwt",
    "/path/to/bwa_index/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.pac",
    "/path/to/bwa_index/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.sa"
  ],
  "pb_somatic_giab_test.tumor_reads": [
    "/path/to/HG008-T_TTCCTGTT-AAGATACT_HJVY2DSX7_L001_001.R1.fastq.gz",
    "/path/to/HG008-T_TTCCTGTT-AAGATACT_HJVY2DSX7_L001_001.R2.fastq.gz"
  ],
  "pb_somatic_giab_test.normal_reads": [
    "/path/to/HG008-N-D_CGGACAAC-AATCCGGA_H5M33DSXC_L001_001.R1.fastq.gz",
    "/path/to/HG008-N-D_CGGACAAC-AATCCGGA_H5M33DSXC_L001_001.R2.fastq.gz"
  ]
}
```

Then run `testrun_giab.wdl` using the pre-staged files (skips all downloads and reference indexing):

```bash
sprocket run pipelines/1.1/pb-somatic/testrun_giab.wdl @giab_somatic_inputs.json
```

#### Option 2: Standalone run (auto-downloads from AWS S3 `giab` and builds indices)

If you omit `reference_fasta`, index inputs, `tumor_reads`, or `normal_reads`, `testrun_giab.wdl` automatically downloads missing inputs from AWS S3 `giab` and builds any missing `.fai` or BWA index from `reference_fasta`:

```bash
sprocket run pipelines/1.1/pb-somatic/testrun_giab.wdl
```

You can also supply only a local `reference_fasta` (without `reference_fasta_fai` or `bwa_index_files`) to build the indices automatically from your local FASTA, or override defaults such as `pb_somatic_giab_test.hg008_tumor_lanes=2`, `pb_somatic_giab_test.hg008_normal_lanes=2`, `pb_somatic_giab_test.cpu_cores=32`, `pb_somatic_giab_test.memory_gb=128`, and `pb_somatic_giab_test.num_gpus=1` (WDL 1.1 `runtime.gpu` is boolean and exposes 1 GPU by default in Sprocket).

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
