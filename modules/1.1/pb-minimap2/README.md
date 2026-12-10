# pb-minimap2 (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for GPU-accelerated long-read sequence alignment using `pbrun minimap2`.

## Overview

This module wraps [`pbrun minimap2`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/minimap2.html) from NVIDIA Clara Parabricks v4.8.0. It accepts direct reference files (`reference_fasta`, `reference_fasta_fai`, and an optional pre-built `minimap2_index`), aligns FASTQ or BAM/CRAM reads, and outputs a coordinate-sorted BAM or CRAM file with index and optional BQSR recalibration table.

## Module Structure

- **WDL file**: `pb-minimap2.wdl` (WDL 1.1)
- **Tasks**: `minimap2`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_minimap2_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `minimap2`

Runs `pbrun minimap2` on FASTQ or BAM/CRAM read inputs.

**Inputs:**
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): Reference genome FASTA index (`.fai`) file
- `minimap2_index` (`File?`): Optional pre-built minimap2 index (`.mmi`) file
- `reads_fq` (`File?`): Optional input FASTQ file (`.fastq` or `.fastq.gz`)
- `reads_bam` (`File?`): Optional input BAM/CRAM file
- `interval_file` (`Array[File]?`): Optional interval files restricting BQSR regions
- `known_sites` (`Array[File]?`): Optional known variant sites VCF/VCF.GZ files for BQSR
- `output_fmt` (`String`, default `"bam"`): Output format (`"bam"` or `"cram"`)
- `output_prefix` (`String`): Prefix for output filenames
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun minimap2` (e.g., `["--preset", "map-hifi"]`)
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU runtime
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `bam` (`File`): Aligned, coordinate-sorted BAM or CRAM file
- `bai` (`File`): Index file (`.bai` or `.crai`)
- `bqsr_table` (`File?`): BQSR recalibration table (when `known_sites` is provided)

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-minimap2/pb-minimap2.wdl" as pb_minimap2

workflow my_minimap2_workflow {
  input {
    File reads_fq
    File reference_fasta
    File reference_fasta_fai
    String sample_name
  }

  call pb_minimap2.minimap2 {
    input:
      reference_fasta = reference_fasta,
      reference_fasta_fai = reference_fasta_fai,
      reads_fq = reads_fq,
      output_prefix = sample_name
  }

  output {
    File bam = minimap2.bam
    File bai = minimap2.bai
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
