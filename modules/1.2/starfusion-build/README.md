# starfusion-build (WDL 1.2)

A local helper WDL 1.2 module for building a CTAT/STAR-Fusion genome library directory using `prep_genome_lib.pl`.

## Overview

This CPU-only module prepares the CTAT genome library required by STAR-Fusion and NVIDIA Clara Parabricks `starfusion` workflows. It runs `prep_genome_lib.pl` using the provided reference FASTA, GTF annotation, fusion annotation library, filter rules, Pfam database, and Dfam database, outputting the resulting genome library directly as a WDL 1.2 `Directory`.

## Container Image

- Default: `community.wave.seqera.io/library/dfam_hmmer_minimap2_star-fusion:e285bb3eb373b9a7`

## Tasks

### `starfusion_build`

Builds a CTAT/STAR-Fusion genome library directory.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_gtf` | `File` | *(required)* | Reference gene annotation GTF file |
| `fusion_annot_lib` | `File` | *(required)* | CTAT fusion annotation library file |
| `annot_filter_rule` | `File` | *(required)* | STAR-Fusion annotation filter rule file |
| `pfam_db` | `String` | `"current"` | Pfam database identifier or path (`--pfam_db`) |
| `dfam_db` | `String` | `"human"` | Dfam database identifier or path (`--dfam_db`) |
| `genome_lib_dir_name` | `String` | `"ctat_genome_lib_build_dir"` | Output directory name |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `prep_genome_lib.pl` |
| `cpu_cores` | `Int` | `8` | Number of CPU cores allocated for the task |
| `memory_gb` | `Int` | `32` | Memory allocated for the task in GB |
| `docker_image` | `String` | `"community.wave.seqera.io/library/dfam_hmmer_minimap2_star-fusion:e285bb3eb373b9a7"` | Container image URI |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `genome_lib_dir` | `Directory` | Directory containing the built CTAT/STAR-Fusion genome library |

## Testing

Because CTAT genome library construction requires substantial memory and runtime (including Pfam/Dfam downloads), this module provides an HPC test workflow (`testrun_hpc.wdl`) using the nf-core mini human STAR-Fusion reference dataset:

```bash
sprocket run testrun_hpc.wdl
```

## WDL Version Notes

- Written in **WDL 1.2** using `requirements {}`, implicit `call` inputs, and native `Directory` output (`Directory genome_lib_dir`).
- See `modules/1.1/starfusion-build/` for the WDL 1.1 version outputting `File genome_lib_tar`.
