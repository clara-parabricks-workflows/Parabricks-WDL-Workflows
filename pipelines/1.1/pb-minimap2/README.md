# pb-minimap2 Pipeline (WDL 1.1)

**Complexity Level:** Basic

NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated long-read sequence alignment using `pbrun minimap2` with automatic conditional reference FASTA indexing via `samtools faidx` and optional pre-built minimap2 index support.

## Overview

This pipeline aligns long-read FASTQ or BAM/CRAM inputs to a reference genome and optionally computes Base Quality Score Recalibration (BQSR) tables:

1. **Conditional Reference Indexing (`samtools_faidx`)**: If `reference_fasta_fai` is omitted, automatically builds a `.fai` index using `samtools faidx`.
2. **Long-Read Alignment (`minimap2`)**: Runs NVIDIA Clara Parabricks GPU-accelerated `pbrun minimap2`, optionally using a pre-built `.mmi` index (`minimap2_index`) and optionally generating a BQSR table when `known_sites` are provided.

## Pipeline Structure

- **Workflow**: `pb_minimap2` (`pb-minimap2.wdl`)
- **Test workflow**: `pb_minimap2_example` (`testrun_hpc.wdl`, using WILDS `ww-testdata`)
- **Example inputs**: `inputs.json`
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.1`

## Dependencies

- Local module `../../../modules/1.1/samtools-faidx/samtools-faidx.wdl`
- Local module `../../../modules/1.1/pb-minimap2/pb-minimap2.wdl`

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built `.fai` index (built automatically if omitted) |
| `minimap2_index` | `File?` | `None` | Optional pre-built minimap2 `.mmi` index |
| `reads_fq` | `File?` | `None` | Input FASTQ file (provide either `reads_fq` or `reads_bam`) |
| `reads_bam` | `File?` | `None` | Input BAM/CRAM file (provide either `reads_fq` or `reads_bam`) |
| `interval_file` | `Array[File]?` | `None` | Optional interval files restricting BQSR regions |
| `known_sites` | `Array[File]?` | `None` | Optional known sites VCFs for BQSR |
| `output_fmt` | `String` | `"bam"` | Output alignment format (`"bam"` or `"cram"`) |
| `output_prefix` | `String` | *(required)* | Prefix for output filenames |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `pbrun minimap2` |
| `cpu_cores` | `Int` | `8` | CPU cores allocated for minimap2 |
| `memory_gb` | `Int` | `32` | Memory allocated for minimap2 in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated and passed to `--num-gpus` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU acceleration |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bam` | `File` | Aligned, coordinate-sorted BAM or CRAM file |
| `bai` | `File` | Index file (`.bai` or `.crai`) |
| `bqsr_table` | `File?` | Optional BQSR report table generated when `known_sites` are provided |

## Usage

Run the pipeline with your own `inputs.json`:

```bash
sprocket run pipelines/1.1/pb-minimap2/pb-minimap2.wdl pipelines/1.1/pb-minimap2/inputs.json
# or
miniwdl run pipelines/1.1/pb-minimap2/pb-minimap2.wdl -i pipelines/1.1/pb-minimap2/inputs.json
```

Run the self-contained HPC GPU test workflow:

```bash
sprocket run pipelines/1.1/pb-minimap2/testrun_hpc.wdl
```

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
