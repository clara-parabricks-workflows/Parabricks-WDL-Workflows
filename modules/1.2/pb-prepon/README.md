# pb-prepon (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module for generating Panel of Normals (`.pon`) indexes using `pbrun prepon`.

## Overview

This module wraps `pbrun prepon`, which generates a `.pon` index file alongside a bgzipped, tabix-indexed Panel of Normals VCF (`.vcf.gz` + `.tbi`). The resulting `.pon` index is a prerequisite for running `pb-mutectcaller` with the `--pon` option. The input VCF header must include `##contig` lines with contig lengths.

## Module Structure

- **Task**: `prepon` (`pb-prepon.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`prepon_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.2`

## Tasks

### `prepon`

Builds a Parabricks `.pon` index for a Panel of Normals `.vcf.gz` file.

**Inputs:**
- `pon_vcf_gz` (`File`): Input bgzipped Panel of Normals VCF (`.vcf.gz`) with `##contig` headers
- `pon_vcf_tbi` (`File`): Tabix index (`.tbi`) corresponding to `pon_vcf_gz`
- `extra_args` (`Array[String]?`): Optional additional CLI arguments passed to `pbrun prepon`
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs passed to `--num-gpus` and `hints.gpu`
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling in `requirements`
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `pon_vcf_out` (`File`): Panel of Normals `.vcf.gz` staged alongside the `.pon` index
- `pon_index` (`File`): Generated Parabricks `.pon` index (`<basename(pon_vcf_gz)>.pon`)

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.2/pb-prepon/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `prepon` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/prepon.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
