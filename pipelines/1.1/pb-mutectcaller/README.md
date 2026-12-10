# pb-mutectcaller Pipeline (WDL 1.1)

**Complexity Level:** Basic

NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated somatic SNV and indel variant calling using `pbrun mutectcaller` with automatic conditional reference FASTA indexing via `samtools faidx`.

## Overview

This pipeline orchestrates somatic variant calling (tumor-only or tumor-normal) from aligned BAM/CRAM inputs:

1. **Conditional Reference Indexing (`samtools_faidx`)**: If `reference_fasta_fai` is not supplied, automatically creates a `.fai` index using `samtools faidx`.
2. **Somatic Variant Calling (`mutectcaller`)**: Executes NVIDIA Clara Parabricks GPU-accelerated MutectCaller (`gatk Mutect2` equivalent) with optional BQSR tables, Panel of Normals, germline resource, F1R2 orientation counts, intervals, and force-calling alleles.

## Pipeline Structure

- **Workflow**: `pb_mutectcaller` (`pb-mutectcaller.wdl`)
- **Test workflow**: `pb_mutectcaller_example` (`testrun_hpc.wdl`, using WILDS `ww-testdata`)
- **Example inputs**: `inputs.json`
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.1`

## Dependencies

- Local module `../../../modules/1.1/samtools-faidx/samtools-faidx.wdl`
- Local module `../../../modules/1.1/pb-mutectcaller/pb-mutectcaller.wdl`

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built `.fai` index (built automatically if omitted) |
| `tumor_bam` | `File` | *(required)* | Input aligned tumor BAM or CRAM file |
| `tumor_bai` | `File?` | `None` | Optional `.bai` or `.crai` index for `tumor_bam` |
| `tumor_name` | `String` | *(required)* | Tumor sample name matching the `SM` tag in `tumor_bam` |
| `tumor_recal` | `File?` | `None` | Optional tumor BQSR recalibration table |
| `normal_bam` | `File?` | `None` | Optional aligned matched normal BAM or CRAM file |
| `normal_bai` | `File?` | `None` | Optional `.bai` or `.crai` index for `normal_bam` |
| `normal_name` | `String?` | `None` | Optional normal sample name matching the `SM` tag in `normal_bam` |
| `normal_recal` | `File?` | `None` | Optional normal BQSR recalibration table |
| `interval_file` | `Array[File]?` | `None` | Optional interval files restricting calling regions |
| `pon` | `File?` | `None` | Optional Panel of Normals `.vcf.gz` |
| `pon_tbi` | `File?` | `None` | Optional Panel of Normals index (`.pon` or `.tbi`) |
| `mutect_germline_resource` | `File?` | `None` | Optional germline resource `.vcf.gz` |
| `mutect_f1r2_tar_gz` | `File?` | `None` | Optional F1R2 `.tar.gz` file path |
| `mutect_alleles` | `File?` | `None` | Optional force-calling alleles `.vcf.gz` |
| `output_prefix` | `String` | *(required)* | Prefix for output VCF and stats files |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `pbrun mutectcaller` |
| `cpu_cores` | `Int` | `8` | CPU cores allocated for MutectCaller |
| `memory_gb` | `Int` | `32` | Memory allocated for MutectCaller in GB |
| `num_gpus` | `Int` | `1` | Number of GPUs allocated and passed to `--num-gpus` |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU acceleration |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `vcf` | `File` | Called somatic mutations VCF (`<output_prefix>.vcf`) |
| `vcf_stats` | `File?` | Optional Mutect2 statistics file (`<output_prefix>.vcf.stats`) |

## Usage

Run the pipeline with your own `inputs.json`:

```bash
sprocket run pipelines/1.1/pb-mutectcaller/pb-mutectcaller.wdl pipelines/1.1/pb-mutectcaller/inputs.json
# or
miniwdl run pipelines/1.1/pb-mutectcaller/pb-mutectcaller.wdl -i pipelines/1.1/pb-mutectcaller/inputs.json
```

Run the self-contained HPC GPU test workflow:

```bash
sprocket run pipelines/1.1/pb-mutectcaller/testrun_hpc.wdl
```

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
