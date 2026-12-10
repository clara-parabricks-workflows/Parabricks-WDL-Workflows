# pb-bqsr (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module for generating Base Quality Score Recalibration (BQSR) reports using `pbrun bqsr`.

## Overview

This module wraps `pbrun bqsr`, the GPU-accelerated equivalent of `gatk BaseRecalibrator`. It produces a recalibration report table from an aligned BAM/CRAM file and one or more known variant sites VCF files for downstream use with `pb-applybqsr`.

## Module Structure

- **Task**: `bqsr` (`pb-bqsr.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`bqsr_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.2`

## Tasks

### `bqsr`

Generates a BQSR recalibration table from an input BAM/CRAM file and known polymorphic sites.

**Inputs:**
- `in_bam` (`File`): Input aligned BAM or CRAM file
- `in_bai` (`File?`): Optional index file (`.bai` or `.crai`) for `in_bam`
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): FASTA index (`.fai`) file for `reference_fasta`
- `known_sites` (`Array[File]`): Known polymorphic site VCF/VCF.GZ files passed to `--knownSites`
- `output_prefix` (`String`): Prefix for the output recalibration report file
- `interval_file` (`Array[File]?`): Optional interval files passed to `--interval-file`
- `extra_args` (`Array[String]?`): Optional extra CLI arguments passed to `pbrun bqsr`
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs passed to `--num-gpus`
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `recal_table` (`File`): BQSR recalibration report table (`<output_prefix>_recal.txt`)

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.2/pb-bqsr/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `bqsr` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/bqsr.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
