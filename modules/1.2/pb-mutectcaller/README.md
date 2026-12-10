# pb-mutectcaller (WDL 1.2)

NVIDIA Clara Parabricks WDL 1.2 module for GPU-accelerated somatic variant calling using `pbrun mutectcaller`.

## Overview

This module wraps `pbrun mutectcaller`, the GPU-accelerated equivalent of `gatk Mutect2`. It supports both tumor-only and tumor-normal somatic variant calling, optional BQSR recalibration tables, Panel of Normals (`--pon`, prepared with `pb-prepon`), germline resource filtering, F1R2 orientation bias counts, and force-calling alleles.

## Module Structure

- **Task**: `mutectcaller` (`pb-mutectcaller.wdl`)
- **Test workflow**: `testrun_hpc.wdl` (`mutectcaller_example` using WILDS `ww-testdata`)
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.2`

## Tasks

### `mutectcaller`

Calls somatic SNVs and indels from tumor (and optional matched normal) BAM/CRAM alignments.

**Inputs:**
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): FASTA index (`.fai`) file for `reference_fasta`
- `tumor_bam` (`File`): Input aligned tumor BAM or CRAM file
- `tumor_bai` (`File?`): Optional index file (`.bai` or `.crai`) for `tumor_bam`
- `tumor_name` (`String`): Tumor sample name matching the `SM` tag in `tumor_bam`
- `tumor_recal` (`File?`): Optional tumor BQSR recalibration table passed to `--in-tumor-recal-file`
- `normal_bam` (`File?`): Optional matched normal BAM or CRAM file
- `normal_bai` (`File?`): Optional index file (`.bai` or `.crai`) for `normal_bam`
- `normal_name` (`String?`): Optional normal sample name matching the `SM` tag in `normal_bam`
- `normal_recal` (`File?`): Optional normal BQSR recalibration table passed to `--in-normal-recal-file`
- `interval_file` (`Array[File]?`): Optional interval files passed to `--interval-file`
- `pon` (`File?`): Optional Panel of Normals `.vcf.gz` passed to `--pon`
- `pon_tbi` (`File?`): Optional PON index (`.pon` from `pb-prepon`, or `.tbi`) staged alongside `pon`
- `mutect_germline_resource` (`File?`): Optional germline resource `.vcf.gz` passed to `--mutect-germline-resource`
- `mutect_f1r2_tar_gz` (`File?`): Optional F1R2 `.tar.gz` passed to `--mutect-f1r2-tar-gz`
- `mutect_alleles` (`File?`): Optional force-calling alleles `.vcf.gz` passed to `--mutect-alleles`
- `output_prefix` (`String`): Prefix for output VCF and stats files
- `extra_args` (`Array[String]?`): Optional additional CLI arguments passed to `pbrun mutectcaller`
- `cpu_cores` (`Int`, default: `8`): Number of CPU cores
- `memory_gb` (`Int`, default: `32`): Memory allocation in GB
- `num_gpus` (`Int`, default: `1`): Number of GPUs passed to `--num-gpus` and `hints.gpu`
- `gpu_enabled` (`Boolean`, default: `true`): Enable GPU scheduling in `requirements`
- `docker_image` (`String`, default: `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Parabricks container image

**Outputs:**
- `vcf` (`File`): Called somatic variants (`<output_prefix>.vcf`)
- `vcf_stats` (`File?`): Optional Mutect2 statistics file (`<output_prefix>.vcf.stats`)

## Testing

Run the GPU test workflow with automatic WILDS test data provisioning:

```bash
sprocket run modules/1.2/pb-mutectcaller/testrun_hpc.wdl
```

## Documentation

See the [NVIDIA Clara Parabricks v4.8.0 `mutectcaller` Tool Reference](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/mutectcaller.html).

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
