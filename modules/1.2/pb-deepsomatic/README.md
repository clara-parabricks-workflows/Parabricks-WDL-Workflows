# pb-deepsomatic (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module for GPU-accelerated somatic variant calling using `pbrun deepsomatic`.

## Overview

This module wraps `pbrun deepsomatic`, the GPU-accelerated equivalent of Google DeepSomatic for calling somatic SNVs and indels from tumor (and optional matched normal) BAM/CRAM reads. Supports `shortread`, `pacbio`, and `ont` operating modes, targeted BED intervals, and custom Parabricks model files.

## Module Structure

- **Task**: `deepsomatic` (`pb-deepsomatic.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`deepsomatic_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.2`

## Tasks

### `deepsomatic`

Calls somatic variants from tumor (and optional normal) BAM/CRAM alignments.

**Inputs:**
- `tumor_bam` (`File`): Input aligned tumor BAM or CRAM file
- `tumor_bai` (`File?`): Optional index file (`.bai` or `.crai`) for `tumor_bam`
- `normal_bam` (`File?`): Optional aligned matched normal BAM or CRAM file
- `normal_bai` (`File?`): Optional index file (`.bai` or `.crai`) for `normal_bam`
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): FASTA index (`.fai`) file for `reference_fasta`
- `mode` (`String`, default: `"shortread"`): Operating mode passed to `--mode` (`shortread`, `pacbio`, or `ont`)
- `interval_file` (`Array[File]?`): Optional BED interval files passed to `--interval-file`
- `pb_model_file` (`File?`): Optional custom Parabricks DeepSomatic model file passed to `--pb-model-file`
- `output_prefix` (`String`): Prefix for the output somatic VCF file
- `extra_args` (`Array[String]?`): Optional additional CLI arguments passed to `pbrun deepsomatic`
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs passed to `--num-gpus` and `hints.gpu`
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling in `requirements`
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `vcf` (`File`): Called somatic variants (`<output_prefix>.vcf`)

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.2/pb-deepsomatic/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `deepsomatic` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/deepsomatic.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
