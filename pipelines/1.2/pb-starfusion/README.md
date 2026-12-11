# pb-starfusion Pipeline (WDL 1.2)

**Complexity Level:** Intermediate

NVIDIA Clara Parabricks WDL 1.2 pipeline for end-to-end RNA-Seq alignment (`pbrun rna_fq2bam`) and candidate fusion transcript detection (`pbrun starfusion`), with automatic conditional indexing for FASTA (`.fai`), STAR genome index, and CTAT/STAR-Fusion genome resource libraries using native WDL 1.2 `Directory` I/O.

## Overview

This pipeline orchestrates five modular steps, skipping any index-building step when pre-built index artifacts are supplied:

1. **Conditional Reference Indexing (`samtools_faidx`)**: Builds `.fai` when `reference_fasta_fai` is omitted.
2. **Conditional STAR Indexing (`ww_star.build_index`)**: Builds a STAR genome index tarball when no pre-built STAR index (`star_genome_lib_dir`, `star_index_files`, or `star_index_tar`) is provided.
3. **Conditional CTAT Genome Library Build (`starfusion_build`)**: Builds a CTAT/STAR-Fusion genome library `Directory` via `prep_genome_lib.pl` when neither `starfusion_genome_lib_dir` nor `starfusion_genome_lib_tar` is provided.
4. **RNA-Seq Alignment with Chimeric Junctions (`rna_fq2bam`)**: Aligns RNA-Seq FASTQ reads on GPU with chimeric junction detection enabled (`--out-chim-type Junctions --min-chim-segment 15`).
5. **Fusion Detection (`starfusion`)**: Identifies candidate fusion transcripts from `Chimeric.out.junction` and outputs the STAR-Fusion results `Directory`.

## Pipeline Structure

- **Workflow**: `pb_starfusion` (`pb-starfusion.wdl`)
- **Test workflow**: `pb_starfusion_example` (`testrun_hpc.wdl`, using nf-core minigenome test data)
- **Example inputs**: `inputs.json`
- **Container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`
- **WDL Version**: `1.2`

## Dependencies

- WILDS module `ww-star` (`https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-star/ww-star.wdl`)
- Local module `../../../modules/1.2/samtools-faidx/samtools-faidx.wdl`
- Local module `../../../modules/1.2/starfusion-build/starfusion-build.wdl`
- Local module `../../../modules/1.2/pb-rna-fq2bam/pb-rna-fq2bam.wdl`
- Local module `../../../modules/1.2/pb-starfusion/pb-starfusion.wdl`

## Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reads` | `Array[File]` | *(required)* | Input RNA-Seq FASTQ files |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file |
| `reference_fasta_fai` | `File?` | `None` | Optional pre-built `.fai` index |
| `reference_gtf` | `File?` | `None` | Reference GTF (required when building STAR index or CTAT library) |
| `star_index_tar` | `File?` | `None` | Optional pre-built STAR genome index `.tar.gz` |
| `star_index_files` | `Array[File]?` | `None` | Optional pre-built local STAR genome index files; avoids tarball extraction and takes precedence over `star_index_tar` |
| `star_genome_lib_dir` | `Directory?` | `None` | Optional pre-built native STAR genome index directory; takes precedence over `star_index_files` and `star_index_tar` |
| `starfusion_genome_lib_dir` | `Directory?` | `None` | Optional pre-built CTAT genome library directory; takes precedence over `starfusion_genome_lib_tar` |
| `starfusion_genome_lib_tar` | `File?` | `None` | Optional pre-built CTAT genome library `.tar.gz` |
| `fusion_annot_lib` | `File?` | `None` | CTAT fusion annotation library (required when building CTAT library) |
| `annot_filter_rule` | `File?` | `None` | Annotation filter rule file (required when building CTAT library) |
| `pfam_db` | `String` | `"current"` | Pfam database identifier for `prep_genome_lib.pl` |
| `dfam_db` | `String` | `"human"` | Dfam database identifier for `prep_genome_lib.pl` |
| `output_prefix` | `String` | *(required)* | Prefix for output files and directories |
| `output_fmt` | `String` | `"bam"` | Output format (`"bam"` or `"cram"`) |
| `single_ended` | `Boolean` | `false` | Set to `true` for single-end reads |
| `qc_metrics` | `Boolean` | `false` | Generate QC metrics directory |
| `duplicate_metrics` | `Boolean` | `false` | Generate duplicate metrics file |
| `read_files_command` | `String` | `"zcat"` | Decompression command passed to `--read-files-command` |
| `rna_fq2bam_extra_args` | `Array[String]` | `["--out-chim-type", "Junctions", "--min-chim-segment", "15"]` | Chimeric junction and extra CLI arguments for `pbrun rna_fq2bam` |
| `starfusion_extra_args` | `Array[String]?` | `None` | Optional extra CLI arguments for `pbrun starfusion` |
| `sjdb_overhang` | `Int` | `100` | Overhang length for conditional STAR indexing |
| `genome_sa_index_nbases` | `Int` | `14` | `genomeSAindexNbases` for conditional STAR indexing |
| `star_index_cpu_cores` | `Int` | `8` | CPU cores for conditional STAR indexing |
| `star_index_memory_gb` | `Int` | `64` | Memory in GB for conditional STAR indexing |
| `starfusion_build_cpu_cores` | `Int` | `8` | CPU cores for conditional CTAT library build |
| `starfusion_build_memory_gb` | `Int` | `32` | Memory in GB for conditional CTAT library build |
| `cpu_cores` | `Int` | `8` | CPU cores for Parabricks tasks |
| `memory_gb` | `Int` | `32` | Memory in GB for Parabricks tasks |
| `num_gpus` | `Int` | `1` | GPUs allocated for Parabricks tasks |
| `gpu_enabled` | `Boolean` | `true` | Enable GPU acceleration |
| `docker_image` | `String` | `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` | Parabricks container image URI |

## Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bam` | `File` | Aligned RNA-Seq BAM or CRAM file |
| `bai` | `File` | Index file (`.bai` or `.crai`) |
| `duplicate_metrics_file` | `File?` | Duplicate metrics report when enabled |
| `chimeric_junction` | `File?` | `Chimeric.out.junction` file used for fusion calling |
| `qc_metrics_dir` | `Directory?` | QC metrics directory when enabled |
| `out_dir` | `Directory` | Directory containing STAR-Fusion output predictions |
| `built_fasta_fai` | `File?` | Generated FASTA index (`.fai`) when `reference_fasta_fai` was omitted |
| `built_star_index_tar` | `File?` | Generated STAR genome index tarball when no pre-built STAR index was provided |
| `built_starfusion_genome_lib_dir` | `Directory?` | Generated CTAT genome library directory when neither `starfusion_genome_lib_dir` nor `starfusion_genome_lib_tar` was provided |

## Usage

Run the pipeline with your own `inputs.json`:

```bash
sprocket run pipelines/1.2/pb-starfusion/pb-starfusion.wdl pipelines/1.2/pb-starfusion/inputs.json
```

Run the self-contained HPC GPU test workflow:

```bash
sprocket run pipelines/1.2/pb-starfusion/testrun_hpc.wdl
```

## License

Apache-2.0. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
