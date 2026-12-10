# pb-bam2fq (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for converting BAM/CRAM alignment files to gzipped FASTQ files using `pbrun bam2fq`.

## Overview

This module wraps `pbrun bam2fq`, the accelerated equivalent of `gatk SamToFastq`. It un-aligns paired-end or single-end reads from a BAM or CRAM file back to gzipped FASTQ format.

## Module Structure

- **Task**: `bam2fq` (`pb-bam2fq.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`bam2fq_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.1`

## Tasks

### `bam2fq`

Converts an input BAM or CRAM file to gzipped FASTQ file(s).

**Inputs:**
- `in_bam` (`File`): Input BAM or CRAM file
- `reference_fasta` (`File?`): Optional reference genome FASTA file (required for CRAM input)
- `reference_fasta_fai` (`File?`): Optional FASTA index (`.fai`) file for `reference_fasta`
- `output_prefix` (`String`): Prefix for output FASTQ file(s)
- `single_ended` (`Boolean`, default: `false`): If `true`, passes `--out-suffixS .fastq.gz` and outputs `<output_prefix>.fastq.gz`; if `false`, outputs `<output_prefix>_1.fastq.gz` and `<output_prefix>_2.fastq.gz`
- `extra_args` (`Array[String]?`): Optional extra CLI arguments passed to `pbrun bam2fq`
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores passed to `--num-threads`
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs allocated for the task
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `out_fastq_1` (`File`): Primary gzipped FASTQ file (`<output_prefix>_1.fastq.gz` for paired-end, `<output_prefix>.fastq.gz` for single-end)
- `out_fastq_2` (`File?`): Mate gzipped FASTQ file (`<output_prefix>_2.fastq.gz` when `single_ended` is `false`)

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.1/pb-bam2fq/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `bam2fq` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/bam2fq.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
