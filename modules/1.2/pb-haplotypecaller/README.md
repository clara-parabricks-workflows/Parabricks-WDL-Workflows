# pb-haplotypecaller (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module for GPU-accelerated germline variant calling using `pbrun haplotypecaller`.

## Overview

This module wraps `pbrun haplotypecaller`, the GPU-accelerated equivalent of `gatk HaplotypeCaller`. It calls germline SNPs and indels via local haplotype re-assembly from aligned BAM/CRAM reads, with optional on-the-fly BQSR recalibration (`--in-recal-file`), interval filtering, and VCF or gVCF output.

## Module Structure

- **Task**: `haplotypecaller` (`pb-haplotypecaller.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`haplotypecaller_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.2`

## Tasks

### `haplotypecaller`

Calls germline variants from an input BAM/CRAM file and reference genome.

**Inputs:**
- `in_bam` (`File`): Input aligned BAM or CRAM file
- `in_bai` (`File?`): Optional index file (`.bai` or `.crai`) for `in_bam`
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): FASTA index (`.fai`) file for `reference_fasta`
- `in_recal_file` (`File?`): Optional BQSR recalibration report table passed to `--in-recal-file`
- `interval_file` (`Array[File]?`): Optional interval files passed to `--interval-file`
- `gvcf` (`Boolean`, default: `false`): Emit gVCF (`<output_prefix>.g.vcf.gz`) via `--gvcf` instead of VCF (`<output_prefix>.vcf`)
- `output_prefix` (`String`): Prefix for output variant files
- `extra_args` (`Array[String]?`): Optional additional CLI arguments passed to `pbrun haplotypecaller`
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs passed to `--num-gpus` and `hints.gpu`
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling in `requirements`
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `vcf` (`File`): Called germline variants (`<output_prefix>.vcf`, or `<output_prefix>.g.vcf.gz` when `gvcf` is `true`)

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.2/pb-haplotypecaller/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `haplotypecaller` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/haplotypecaller.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
