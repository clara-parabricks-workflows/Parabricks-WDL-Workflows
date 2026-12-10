# pb-postpon (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module for annotating VCF files with Panel of Normals (PON) information using `pbrun postpon`.

## Overview

This module wraps `pbrun postpon`, the post-processing step after running `pb-mutectcaller --pon`. It annotates variants in the input VCF `INFO` field based on a bgzipped, tabix-indexed Panel of Normals VCF (`.vcf.gz` + `.tbi`).

## Module Structure

- **Task**: `postpon` (`pb-postpon.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`postpon_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.2`

## Tasks

### `postpon`

Annotates an input VCF file using a Panel of Normals `.vcf.gz` and `.tbi` index.

**Inputs:**
- `in_vcf` (`File`): Input VCF file to annotate
- `pon_vcf_gz` (`File`): Bgzipped Panel of Normals VCF (`.vcf.gz`) passed to `--in-pon-file`
- `pon_vcf_tbi` (`File`): Tabix index (`.tbi`) corresponding to `pon_vcf_gz`
- `output_prefix` (`String`): Prefix for the output annotated VCF file
- `extra_args` (`Array[String]?`): Optional additional CLI arguments passed to `pbrun postpon`
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs passed to `--num-gpus` and `hints.gpu`
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling in `requirements`
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `annotated_vcf` (`File`): PON-annotated VCF file (`<output_prefix>.vcf`)

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.2/pb-postpon/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `postpon` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/postpon.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
