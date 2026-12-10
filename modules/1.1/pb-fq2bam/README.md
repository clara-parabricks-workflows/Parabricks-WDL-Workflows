# pb-fq2bam (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for GPU-accelerated BWA-MEM alignment, coordinate sorting, duplicate marking, and optional Base Quality Score Recalibration (BQSR) using `pbrun fq2bam`.

## Overview

This module wraps [`pbrun fq2bam`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/fq2bam.html) from NVIDIA Clara Parabricks v4.8.0. It accepts direct reference files (`reference_fasta`, `reference_fasta_fai`, and `bwa_index_tar`), unpacks and stages BWA index files alongside the reference FASTA in the task working directory, and outputs a sorted, indexed BAM or CRAM file with optional BQSR recalibration table, duplicate metrics, and QC metrics tarball.

## Module Structure

- **WDL file**: `pb-fq2bam.wdl` (WDL 1.1)
- **Tasks**: `fq2bam`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_fq2bam_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `fq2bam`

Runs `pbrun fq2bam` on paired-end or single-ended FASTQ inputs.

**Inputs:**
- `reads` (`Array[File]`): FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): Reference genome FASTA index (`.fai`) file
- `bwa_index_tar` (`File`): Tarball containing BWA index files (`.amb`, `.ann`, `.bwt`, `.pac`, `.sa`; compatible with WILDS `ww-bwa`)
- `interval_file` (`Array[File]?`): Optional interval files restricting BQSR regions
- `known_sites` (`Array[File]?`): Optional known variant sites VCF/VCF.GZ files for BQSR
- `output_fmt` (`String`, default `"bam"`): Output format (`"bam"` or `"cram"`)
- `single_ended` (`Boolean`, default `false`): Whether input reads are single-ended
- `qc_metrics` (`Boolean`, default `false`): Generate QC metrics directory packaged as a `.tar.gz` archive
- `duplicate_metrics` (`Boolean`, default `false`): Output duplicate marking metrics
- `output_prefix` (`String`): Prefix for output filenames
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun fq2bam`
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU runtime
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `bam` (`File`): Aligned, sorted BAM or CRAM file
- `bai` (`File`): Index file (`.bai` or `.crai`)
- `bqsr_table` (`File?`): BQSR recalibration table (when `known_sites` is provided)
- `duplicate_metrics_file` (`File?`): Duplicate metrics file (when `duplicate_metrics` is `true`)
- `qc_metrics_tar` (`File?`): Compressed `.tar.gz` archive of QC metrics (when `qc_metrics` is `true`)

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-fq2bam/pb-fq2bam.wdl" as pb_fq2bam

workflow my_workflow {
  input {
    Array[File] reads
    File reference_fasta
    File reference_fasta_fai
    File bwa_index_tar
    String sample_name
  }

  call pb_fq2bam.fq2bam {
    input:
      reads = reads,
      reference_fasta = reference_fasta,
      reference_fasta_fai = reference_fasta_fai,
      bwa_index_tar = bwa_index_tar,
      output_prefix = sample_name
  }

  output {
    File bam = fq2bam.bam
    File bai = fq2bam.bai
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
