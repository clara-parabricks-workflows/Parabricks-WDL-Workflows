# pb-ont-germline (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for GPU-accelerated Oxford Nanopore (ONT) long-read germline alignment and variant calling (`minimap2` + `DeepVariant`) using `pbrun ont_germline`.

## Overview

This module wraps [`pbrun ont_germline`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/ont_germline.html) from NVIDIA Clara Parabricks v4.8.0. It accepts direct reference files (`reference_fasta`, `reference_fasta_fai`) and either FASTQ (`reads_fq`) or BAM/CRAM (`reads_bam`) ONT long-read inputs, producing an aligned BAM/CRAM, index, and germline VCF or gVCF.

## Module Structure

- **WDL file**: `pb-ont-germline.wdl` (WDL 1.1)
- **Tasks**: `ont_germline`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_ont_germline_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `ont_germline`

Runs `pbrun ont_germline` on ONT long-read FASTQ or BAM/CRAM input.

**Inputs:**
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): Reference genome FASTA index (`.fai`) file
- `reads_fq` (`File?`): Input ONT FASTQ/FASTQ.GZ file (mutually exclusive with `reads_bam`)
- `reads_bam` (`File?`): Input ONT BAM/CRAM file (mutually exclusive with `reads_fq`)
- `minimap2_index` (`File?`): Optional pre-built minimap2 index (`.mmi`) file
- `interval_file` (`Array[File]?`): Optional interval files restricting analysis regions
- `output_prefix` (`String`): Prefix for output filenames
- `output_fmt` (`String`, default `"bam"`): Output alignment format (`"bam"` or `"cram"`)
- `gvcf` (`Boolean`, default `false`): Emit gVCF output (`.g.vcf.gz`) using `--gvcf` instead of VCF (`.vcf.gz`)
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun ont_germline`
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU runtime
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `bam` (`File`): Aligned, coordinate-sorted BAM or CRAM file
- `bai` (`File`): Index file (`.bai` or `.crai`)
- `vcf` (`File`): Output germline VCF (`.vcf.gz`) or gVCF (`.g.vcf.gz`) file

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-ont-germline/pb-ont-germline.wdl" as pb_ont_germline

workflow my_workflow {
  input {
    File reference_fasta
    File reference_fasta_fai
    File reads_fq
    String sample_name
  }

  call pb_ont_germline.ont_germline {
    input:
      reference_fasta = reference_fasta,
      reference_fasta_fai = reference_fasta_fai,
      reads_fq = reads_fq,
      output_prefix = sample_name
  }

  output {
    File bam = ont_germline.bam
    File bai = ont_germline.bai
    File vcf = ont_germline.vcf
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
