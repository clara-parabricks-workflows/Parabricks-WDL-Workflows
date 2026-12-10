# pb-deepvariant-germline (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for GPU-accelerated end-to-end germline variant calling (BWA-MEM alignment, coordinate sorting, duplicate marking, optional BQSR, and DeepVariant variant calling) using `pbrun deepvariant_germline`.

## Overview

This module wraps [`pbrun deepvariant_germline`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/deepvariant_germline.html) from NVIDIA Clara Parabricks v4.8.0. It unpacks `bwa_index_tar` alongside `reference_fasta` and `reference_fasta_fai`, aligns paired-end or single-ended FASTQ reads, calls germline variants with DeepVariant, and optionally collects BAM QC metrics via `pbrun collectmultiplemetrics` packaged as a `.tar.gz` archive (since `pbrun deepvariant_germline` v4.8.0 does not expose `--out-qc-metrics-dir` directly).

## Module Structure

- **WDL file**: `pb-deepvariant-germline.wdl` (WDL 1.1)
- **Tasks**: `deepvariant_germline`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_deepvariant_germline_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `deepvariant_germline`

Runs `pbrun deepvariant_germline` on paired-end or single-ended FASTQ inputs.

**Inputs:**
- `reads` (`Array[File]`): FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): Reference genome FASTA index (`.fai`) file
- `bwa_index_tar` (`File`): Tarball containing BWA index files (`.amb`, `.ann`, `.bwt`, `.pac`, `.sa`)
- `known_sites` (`Array[File]?`): Optional known variant sites VCF/VCF.GZ files for BQSR
- `interval_file` (`Array[File]?`): Optional interval files restricting analysis regions
- `qc_metrics` (`Boolean`, default `false`): Generate QC metrics via `pbrun collectmultiplemetrics` packaged as `.tar.gz`
- `duplicate_metrics` (`Boolean`, default `false`): Output duplicate marking metrics
- `gvcf` (`Boolean`, default `false`): Emit gVCF output (`.g.vcf.gz`) using `--gvcf` instead of VCF (`.vcf.gz`)
- `output_fmt` (`String`, default `"bam"`): Output alignment format (`"bam"` or `"cram"`)
- `single_ended` (`Boolean`, default `false`): Whether input reads are single-ended
- `output_prefix` (`String`): Prefix for output filenames
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun deepvariant_germline`
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU runtime
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `bam` (`File`): Aligned, sorted, duplicate-marked BAM or CRAM file
- `bai` (`File`): Index file (`.bai` or `.crai`)
- `vcf` (`File`): Output germline VCF (`.vcf.gz`) or gVCF (`.g.vcf.gz`) file
- `bqsr_table` (`File?`): BQSR recalibration table (when `known_sites` is provided)
- `duplicate_metrics_file` (`File?`): Duplicate metrics file (when `duplicate_metrics` is `true`)
- `qc_metrics_tar` (`File?`): Compressed `.tar.gz` archive of QC metrics (when `qc_metrics` is `true`)

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-deepvariant-germline/pb-deepvariant-germline.wdl" as pb_deepvariant_germline

workflow my_workflow {
  input {
    Array[File] reads
    File reference_fasta
    File reference_fasta_fai
    File bwa_index_tar
    String sample_name
  }

  call pb_deepvariant_germline.deepvariant_germline {
    input:
      reads = reads,
      reference_fasta = reference_fasta,
      reference_fasta_fai = reference_fasta_fai,
      bwa_index_tar = bwa_index_tar,
      output_prefix = sample_name
  }

  output {
    File bam = deepvariant_germline.bam
    File bai = deepvariant_germline.bai
    File vcf = deepvariant_germline.vcf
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
