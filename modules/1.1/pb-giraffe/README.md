# pb-giraffe (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for GPU-accelerated pangenome short-read alignment using `pbrun giraffe`.

## Overview

This module wraps [`pbrun giraffe`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/giraffe.html) from NVIDIA Clara Parabricks v4.8.0. It aligns paired-end FASTQ, single-end FASTQ, or single-end CRAM inputs against a GBZ version 1 pangenome graph with full v4.8.0 support for `--zipcodes-name`, `--supplementary` alignments, CRAM output (`--ref` + `--run-ref-verification`), single-end CRAM re-alignment (`--in-se-cram` + `--in-cram-ref`), and duplicate metrics. For BQSR, run `pb-bqsr` downstream on the aligned BAM/CRAM output.

## Module Structure

- **WDL file**: `pb-giraffe.wdl` (WDL 1.1)
- **Tasks**: `giraffe`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_giraffe_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `giraffe`

Runs `pbrun giraffe` on FASTQ or single-end CRAM inputs against a pangenome graph.

**Inputs:**
- `reads` (`Array[File]`, default `[]`): Input FASTQ files (2 files for paired-end, 1 for single-ended); omit when using `in_se_cram`
- `gbz_file` (`File`): GBZ version 1 pangenome graph (`--gbz-name`)
- `min_file` (`File`): Minimizer index `.min` file (`--minimizer-name`)
- `dist_file` (`File`): Distance index `.dist` file (`--dist-name`)
- `zipcodes_file` (`File?`): Zipcodes index `.zipcodes` file (`--zipcodes-name`; required by Parabricks v4.8.0 unless supplied via `extra_args`)
- `reference_fasta` (`File?`): Linear reference FASTA (`--ref`; required for CRAM output or `--run-ref-verification`)
- `reference_fasta_fai` (`File?`): Linear reference FASTA `.fai` index
- `ref_paths_file` (`File?`): Ordered list of graph reference paths (`--ref-paths`)
- `in_se_cram` (`File?`): Single-end CRAM input (`--in-se-cram`)
- `in_cram_ref` (`File?`): Reference FASTA for decoding aligned `in_se_cram` (`--in-cram-ref`)
- `output_fmt` (`String`, default `"bam"`): Output format (`"bam"` or `"cram"`)
- `single_ended` (`Boolean`, default `false`): Whether FASTQ input is single-ended
- `supplementary` (`Boolean`, default `false`): Report supplementary alignments (`--supplementary`)
- `run_ref_verification` (`Boolean`, default `false`): Verify reference FASTA against GBZ graph (`--run-ref-verification`)
- `duplicate_metrics` (`Boolean`, default `false`): Output duplicate marking metrics
- `read_group`, `sample_name`, `read_group_library`, `read_group_platform`, `read_group_pu` (`String?`): Optional read-group metadata flags
- `output_prefix` (`String`): Prefix for output filenames
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun giraffe`
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU runtime
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `bam` (`File`): Aligned, coordinate-sorted BAM or CRAM file
- `bai` (`File`): Index file (`.bai` or `.crai`)
- `duplicate_metrics_file` (`File?`): Duplicate metrics file (when `duplicate_metrics` is `true`)

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-giraffe/pb-giraffe.wdl" as pb_giraffe

workflow my_giraffe_workflow {
  input {
    Array[File] reads
    File gbz_file
    File min_file
    File dist_file
    File zipcodes_file
    File ref_paths_file
    String sample_name
  }

  call pb_giraffe.giraffe {
    input:
      reads = reads,
      gbz_file = gbz_file,
      min_file = min_file,
      dist_file = dist_file,
      zipcodes_file = zipcodes_file,
      ref_paths_file = ref_paths_file,
      supplementary = true,
      output_prefix = sample_name
  }

  output {
    File bam = giraffe.bam
    File bai = giraffe.bai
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
