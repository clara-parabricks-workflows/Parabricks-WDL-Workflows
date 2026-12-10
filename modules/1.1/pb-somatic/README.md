# pb-somatic (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for GPU-accelerated end-to-end somatic variant calling (BWA-MEM alignment, coordinate sorting, duplicate marking, optional BQSR, and Mutect2) using `pbrun somatic`.

## Overview

This module wraps [`pbrun somatic`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/somatic.html) from NVIDIA Clara Parabricks v4.8.0 for tumor-only or matched tumor/normal somatic analysis. It unpacks `bwa_index_tar` alongside `reference_fasta` and `reference_fasta_fai`, aligns FASTQ inputs, runs Mutect2 somatic calling, and optionally collects BAM QC metrics via `pbrun collectmultiplemetrics` packaged as a `.tar.gz` archive.

> **Note:** In Parabricks v4.8.0, `pbrun somatic` does not expose a `--pon` CLI flag or `--out-qc-metrics-dir` directly. For Panel of Normals (PoN) filtering, compose `pb-fq2bam` + `pb-prepon` + `pb-mutectcaller` + `pb-postpon`. When `qc_metrics = true`, this task runs `pbrun collectmultiplemetrics` on the aligned output BAM(s).

## Module Structure

- **WDL file**: `pb-somatic.wdl` (WDL 1.1)
- **Tasks**: `somatic`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_somatic_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `somatic`

Runs `pbrun somatic` on tumor (and optional normal) FASTQ inputs.

**Inputs:**
- `tumor_reads` (`Array[File]`): Tumor FASTQ files (R1/R2 pairs for paired-end, or one or more files for single-ended)
- `normal_reads` (`Array[File]?`): Optional matched normal FASTQ files
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): Reference genome FASTA index (`.fai`) file
- `bwa_index_tar` (`File`): Tarball containing BWA index files (`.amb`, `.ann`, `.bwt`, `.pac`, `.sa`)
- `known_sites` (`Array[File]?`): Optional known variant sites VCF/VCF.GZ files for BQSR
- `interval_file` (`Array[File]?`): Optional interval files restricting analysis regions
- `mutect_germline_resource` (`File?`): Optional population germline resource VCF.GZ file for Mutect2
- `mutect_alleles` (`File?`): Optional VCF.GZ file of alleles to force-call in Mutect2
- `qc_metrics` (`Boolean`, default `false`): Generate QC metrics via `pbrun collectmultiplemetrics` packaged as `.tar.gz`
- `single_ended` (`Boolean`, default `false`): Whether input FASTQ reads are single-ended
- `output_fmt` (`String`, default `"bam"`): Output alignment format (`"bam"` or `"cram"`)
- `output_prefix` (`String`): Prefix for output filenames
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun somatic`
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU runtime
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `tumor_bam` (`File`): Aligned tumor BAM or CRAM file
- `tumor_bai` (`File`): Index file (`.bai` or `.crai`) for tumor BAM/CRAM
- `normal_bam` (`File?`): Aligned normal BAM or CRAM file (when `normal_reads` is provided)
- `normal_bai` (`File?`): Index file for normal BAM/CRAM (when `normal_reads` is provided)
- `vcf` (`File`): Somatic VCF (`.vcf.gz`) file
- `tumor_recal` (`File?`): Tumor BQSR recalibration table (when `known_sites` is provided)
- `normal_recal` (`File?`): Normal BQSR recalibration table (when `known_sites` and `normal_reads` are provided)
- `qc_metrics_tar` (`File?`): Compressed `.tar.gz` archive of QC metrics (when `qc_metrics` is `true`)

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-somatic/pb-somatic.wdl" as pb_somatic

workflow my_workflow {
  input {
    Array[File] tumor_reads
    Array[File]? normal_reads
    File reference_fasta
    File reference_fasta_fai
    File bwa_index_tar
    String sample_name
  }

  call pb_somatic.somatic {
    input:
      tumor_reads = tumor_reads,
      normal_reads = normal_reads,
      reference_fasta = reference_fasta,
      reference_fasta_fai = reference_fasta_fai,
      bwa_index_tar = bwa_index_tar,
      output_prefix = sample_name
  }

  output {
    File tumor_bam = somatic.tumor_bam
    File vcf = somatic.vcf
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
