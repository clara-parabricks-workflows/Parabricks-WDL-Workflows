# pb-deepvariant (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module for GPU-accelerated germline variant calling using `pbrun deepvariant`.

## Overview

This module wraps `pbrun deepvariant`, the GPU-accelerated equivalent of Google DeepVariant for calling germline SNVs and indels from aligned BAM/CRAM reads. Supports short-read, PacBio, and ONT modes (via `extra_args`), targeted BED intervals, custom Parabricks model files, proposed variants, and VCF or gVCF output.

## Module Structure

- **Task**: `deepvariant` (`pb-deepvariant.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`deepvariant_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.2`

## Tasks

### `deepvariant`

Calls germline variants from an input BAM/CRAM file and reference genome.

**Inputs:**
- `in_bam` (`File`): Input aligned BAM or CRAM file
- `in_bai` (`File?`): Optional index file (`.bai` or `.crai`) for `in_bam`
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): FASTA index (`.fai`) file for `reference_fasta`
- `interval_file` (`Array[File]?`): Optional BED interval files passed to `--interval-file`
- `pb_model_file` (`File?`): Optional custom Parabricks DeepVariant model file passed to `--pb-model-file`
- `proposed_variants` (`File?`): Optional bgzipped VCF (`.vcf.gz`) of proposed variants passed to `--proposed-variants`
- `gvcf` (`Boolean`, default: `false`): Emit gVCF (`<output_prefix>.g.vcf.gz`) via `--gvcf` instead of VCF (`<output_prefix>.vcf`)
- `output_prefix` (`String`): Prefix for output variant files
- `extra_args` (`Array[String]?`): Optional additional CLI arguments passed to `pbrun deepvariant`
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
sprocket run modules/1.2/pb-deepvariant/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `deepvariant` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/deepvariant.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
