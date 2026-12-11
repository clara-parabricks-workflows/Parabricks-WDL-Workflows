# pb-fq2bam-meth (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module for GPU-accelerated bisulfite sequencing (BS-Seq) alignment, coordinate sorting, duplicate marking, and optional BQSR using `pbrun fq2bam_meth`.

## Overview

This module wraps [`pbrun fq2bam_meth`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/fq2bam_meth.html) from NVIDIA Clara Parabricks v4.8.0. It accepts direct reference files (`reference_fasta`, optional `reference_fasta_fai`, and `bwameth_index_tar`), extracts and stages the bwa-meth converted index files alongside the reference FASTA in the task working directory, and outputs a sorted, indexed BAM or CRAM file with optional methylation metrics and BQSR table.

## Module Structure

- **WDL file**: `pb-fq2bam-meth.wdl` (WDL 1.2)
- **Tasks**: `fq2bam_meth`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_fq2bam_meth_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `fq2bam_meth`

Runs `pbrun fq2bam_meth` on paired-end or single-ended BS-Seq FASTQ inputs.

**Inputs:**
- `reads` (`Array[File]`): BS-Seq FASTQ files to align
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File?`): Optional reference genome FASTA index (`.fai`) file
- `bwameth_index_tar` (`File?`): Optional tarball containing bwa-meth index files (`.bwameth.c2t*`); required unless `bwameth_index_dir` or `bwameth_index_files` is provided
- `bwameth_index_files` (`Array[File]?`): Optional array of pre-built local bwa-meth index files (`.bwameth.c2t*`); staged via zero-copy symlinks and takes precedence over `bwameth_index_tar`
- `bwameth_index_dir` (`Directory?`): Optional directory containing pre-built local bwa-meth index files (`.bwameth.c2t*`); staged via zero-copy symlinks and takes precedence over `bwameth_index_files` and `bwameth_index_tar`
- `interval_file` (`Array[File]?`): Optional interval files restricting BQSR regions
- `known_sites` (`Array[File]?`): Optional known variant sites VCF/VCF.GZ files for BQSR
- `output_fmt` (`String`, default `"bam"`): Output format (`"bam"` or `"cram"`)
- `single_ended` (`Boolean`, default `false`): Whether input reads are single-ended
- `meth_metrics` (`Boolean`, default `false`): Output methylation metrics via `--out-meth-metrics`
- `output_prefix` (`String`): Prefix for output filenames
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun fq2bam_meth`
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU requirement
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `bam` (`File`): Aligned, sorted methylation-aware BAM or CRAM file
- `bai` (`File`): Index file (`.bai` or `.crai`)
- `meth_metrics_file` (`File?`): Methylation metrics file (when `meth_metrics` is `true`)
- `bqsr_table` (`File?`): BQSR recalibration table (when `known_sites` is provided)

## Usage

```wdl
version 1.2

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-fq2bam-meth/pb-fq2bam-meth.wdl" as pb_fq2bam_meth

workflow my_meth_workflow {
  input {
    Array[File] reads
    File reference_fasta
    File bwameth_index_tar
    String sample_name
  }

  call pb_fq2bam_meth.fq2bam_meth {
    reads = reads,
    reference_fasta = reference_fasta,
    bwameth_index_tar = bwameth_index_tar,
    output_prefix = sample_name
  }

  output {
    File bam = fq2bam_meth.bam
    File bai = fq2bam_meth.bai
  }
}
```

## Testing

Run the HPC GPU test workflow:

```bash
sprocket run testrun_hpc.wdl
```

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
