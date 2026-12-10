# pb-pangenome-germline Pipeline (WDL 1.2)

**Complexity Level:** Basic

NVIDIA Clara Parabricks WDL 1.2 pipeline for GPU-accelerated end-to-end pangenome germline variant calling (`vg giraffe` + `Pangenome-aware DeepVariant`) using `pbrun pangenome_germline`, with automatic reference FASTA index generation.

## Overview

This pipeline aligns paired-end or single-ended FASTQ reads to a pangenome graph and calls germline variants against the graph-extracted reference FASTA:

1. **Conditional FASTA indexing (`samtools-faidx`)**: If `reference_fasta_fai` is omitted, builds `<reference>.fai` from `reference_fasta`.
2. **Pangenome alignment and variant calling (`pb-pangenome-germline`)**: Runs NVIDIA Clara Parabricks GPU-accelerated `pbrun pangenome_germline` using the pangenome graph indices (`.gbz`, `.min`, `.dist`, `.zipcodes`, `--ref-paths`) and the resolved FASTA index.

## Optional Index Auto-Build Behavior

- Providing `reference_fasta_fai` skips `samtools_faidx`.
- Omitting `reference_fasta_fai` automatically runs `samtools_faidx`, resolves the index via `select_first([...])`, and exposes it via the optional `built_fasta_fai` output for reuse.

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reads` | `Array[File]` | *required* | Input FASTQ files (R1/R2 pairs for paired-end, or one or more files for single-ended) |
| `gbz_file` | `File` | *required* | Pangenome graph file in GBZ format (`--gbz-name`) |
| `min_file` | `File` | *required* | Minimizer index file for Giraffe alignment (`--minimizer-name`) |
| `dist_file` | `File` | *required* | Distance index file for Giraffe clustering (`--dist-name`) |
| `zipcodes_file` | `File` | *required* | Zipcodes index file for Giraffe clustering (`--zipcodes-name`) |
| `ref_paths` | `File` | *required* | Ordered list of reference paths in the graph (`--ref-paths`) |
| `reference_fasta` | `File` | *required* | Reference genome FASTA extracted from the pangenome graph (`--ref`) |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built FASTA index (`.fai`); auto-built if omitted |
| `interval_file` | `Array[File]?` | `None` | Optional BED interval files restricting variant calling regions |
| `single_ended` | `Boolean` | `false` | Set to `true` if input FASTQ reads are single-ended |
| `run_ref_verification` | `Boolean` | `false` | Enable pre-flight reference FASTA vs GBZ verification (`--run-ref-verification`) |
| `sbx` | `Boolean` | `false` | Enable Roche SBX mode (`--sbx`) |
| `output_prefix` | `String` | *required* | Prefix for output filenames |
| `output_fmt` | `String` | `"bam"` | Output alignment format (`"bam"` or `"cram"`) |
| `gvcf` | `Boolean` | `false` | Emit gVCF (`.g.vcf.gz`) instead of VCF (`.vcf.gz`) |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `pbrun pangenome_germline` |
| `cpu_cores` | `Int` | `8` | CPU cores allocated for `pb-pangenome-germline` |
| `memory_gb` | `Int` | `32` | Memory in GB allocated for `pb-pangenome-germline` |
| `num_gpus` | `Int` | `1` | Number of GPUs for `pb-pangenome-germline` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU execution requirement |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |
| `faidx_cpu_cores` | `Int` | `2` | CPU cores for conditional `samtools faidx` |
| `faidx_memory_gb` | `Int` | `4` | Memory in GB for conditional `samtools faidx` |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bam` | `File` | Aligned, coordinate-sorted, duplicate-marked BAM or CRAM file |
| `bai` | `File` | Index file (`.bai` or `.crai`) |
| `vcf` | `File` | Output germline VCF (`.vcf.gz`) or gVCF (`.g.vcf.gz`) file |
| `built_fasta_fai` | `File?` | Generated FASTA index (`.fai`) when `reference_fasta_fai` was omitted |

## WDL 1.1 vs 1.2 Differences

- **WDL 1.1** (`pipelines/1.1/pb-pangenome-germline/`): Uses explicit `input:` blocks in all `call` statements and `runtime {}` blocks in tasks for compatibility with WDL 1.1 engines (Sprocket, miniWDL, Cromwell).
- **WDL 1.2** (`pipelines/1.2/pb-pangenome-germline/`): Uses implicit `call` inputs and `requirements {}` + `hints {}` blocks. Inputs and outputs are otherwise identical.

## Usage & Testing

Run with your own inputs:

```bash
sprocket run pipelines/1.2/pb-pangenome-germline/pb-pangenome-germline.wdl pipelines/1.2/pb-pangenome-germline/inputs.json
```

Run the HPC GPU test workflow (providing pangenome graph indices and graph-extracted FASTA; `reference_fasta_fai` is omitted to verify conditional FASTA index generation):

```bash
sprocket run pipelines/1.2/pb-pangenome-germline/testrun_hpc.wdl \
  gbz_file=/path/to/graph.gbz \
  min_file=/path/to/graph.min \
  dist_file=/path/to/graph.dist \
  zipcodes_file=/path/to/graph.zipcodes \
  ref_paths=/path/to/graph.paths.sub \
  reference_fasta=/path/to/graph.fa
```

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
