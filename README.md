# NVIDIA Clara Parabricks WDL Workflows

A collection of modular, GPU-accelerated [Workflow Description Language (WDL)](https://openwdl.org/) modules and end-to-end pipelines for [NVIDIA Clara Parabricks](https://docs.nvidia.com/clara/parabricks/v4.8.0/), supporting both **WDL 1.1** and **WDL 1.2** and following [WILDS WDL Library](https://github.com/getwilds/wilds-wdl-library) conventions.

## Repository Structure

```text
Parabricks-WDL-Workflows/
├── modules/
│   ├── 1.1/                  # WDL 1.1 modules (31 Parabricks pb-* + 4 local helpers)
│   └── 1.2/                  # WDL 1.2 modules (31 Parabricks pb-* + 4 local helpers)
├── pipelines/
│   ├── 1.1/                  # WDL 1.1 end-to-end pipelines (16 pb-* + giab-stage-data)
│   └── 1.2/                  # WDL 1.2 end-to-end pipelines (16 pb-* + giab-stage-data)
├── wilds-wdl-library/        # Git submodule (pinned to v0.3.0) for local WILDS WDL imports
├── .github/
│   ├── scripts/              # module.json validator & Sprocket doc helpers
│   └── workflows/            # CI linting and documentation build workflows
├── .gitmodules               # Git submodule configuration (getwilds/wilds-wdl-library @ v0.3.0)
├── sprocket.toml             # Sprocket linter and documentation config
├── Makefile                  # Lint, test, and docs targets
├── .dockstore.yml            # Dockstore tool & workflow registrations
└── CITATION.cff              # Citation metadata
```

- **Parabricks modules** use the `pb-` prefix (`pb-fq2bam`, `pb-deepvariant`, etc.) and pin `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1` (or `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1` for accelerated DeepVariant training preprocessing).
- **Local non-Parabricks helper modules** omit the `pb-` prefix (`samtools-faidx`, `bwameth-index`, `starfusion-build`, `deepvariant-model-train`) and complement reusable modules imported locally from the pinned [WILDS WDL Library](https://github.com/getwilds/wilds-wdl-library) (`v0.3.0`) git submodule (`wilds-wdl-library/modules/ww-bwa`, `ww-star`, `ww-testdata`). No remote HTTP/HTTPS WDL imports are used.
- **Direct reference inputs**: All modules accept reference files directly (`reference_fasta`, `reference_fasta_fai`, `bwa_index_tar`, etc.) with no shared structs or cross-module imports.

## WDL 1.1 vs. WDL 1.2

| Feature | WDL 1.1 (`1.1/`) | WDL 1.2 (`1.2/`) |
| --- | --- | --- |
| Header | `version 1.1` | `version 1.2` |
| Resource blocks | `runtime { docker, cpu, memory, gpu }` | `requirements { container, cpu, memory, gpu }` + `hints { gpu }` |
| Directory I/O (`qc_metrics`, genome libraries, checkpoints) | Compressed `.tar.gz` `File` | Native `Directory` (plus `.tar.gz` compatibility where consuming WILDS WDL 1.0 tasks) |
| `call` syntax | Explicit `input:` block | Implicit `input:` block |
| Supported engines / validators | Sprocket, miniWDL, WOMtool / Cromwell | Sprocket, miniWDL |

## Module Catalog

### Parabricks v4.8.0 Modules (29 tools — `clara-parabricks:4.8.0-1`)

#### FASTQ / BAM Processing (9)
| Module | Parabricks Tool | Description |
| --- | --- | --- |
| `pb-applybqsr` | `pbrun applybqsr` | Apply base quality score recalibration to a BAM/CRAM |
| `pb-bam2fq` | `pbrun bam2fq` | Convert BAM/CRAM to FASTQ files |
| `pb-bamsort` | `pbrun bamsort` | Coordinate- or queryname-sort a BAM/CRAM |
| `pb-bqsr` | `pbrun bqsr` | Compute BQSR recalibration table |
| `pb-fq2bam` | `pbrun fq2bam` | BWA-MEM alignment, sorting, duplicate marking, and optional BQSR |
| `pb-fq2bam-meth` | `pbrun fq2bam_meth` | Bisulfite-aware bwa-meth alignment and BAM preprocessing |
| `pb-giraffe` | `pbrun giraffe` | vg giraffe pangenome alignment with sorting and duplicate marking |
| `pb-markdup` | `pbrun markdup` | Mark duplicate reads in a coordinate-sorted BAM/CRAM |
| `pb-minimap2` | `pbrun minimap2` | GPU-accelerated minimap2 long-read and short-read alignment |

#### Variant Calling (13)
| Module | Parabricks Tool | Description |
| --- | --- | --- |
| `pb-deepsomatic` | `pbrun deepsomatic` | Tumor/normal or tumor-only somatic calling with DeepSomatic |
| `pb-deepvariant` | `pbrun deepvariant` | Germline variant calling with DeepVariant |
| `pb-deepvariant-germline` | `pbrun deepvariant_germline` | Combined `fq2bam` + DeepVariant germline pipeline |
| `pb-germline` | `pbrun germline` | Combined `fq2bam` + HaplotypeCaller germline pipeline |
| `pb-haplotypecaller` | `pbrun haplotypecaller` | GATK HaplotypeCaller germline variant calling |
| `pb-mutectcaller` | `pbrun mutectcaller` | GATK Mutect2 somatic variant calling |
| `pb-ont-germline` | `pbrun ont_germline` | Oxford Nanopore `minimap2` + DeepVariant germline pipeline |
| `pb-pacbio-germline` | `pbrun pacbio_germline` | PacBio HiFi `minimap2` + DeepVariant germline pipeline |
| `pb-pangenome-aware-deepvariant` | `pbrun pangenome_aware_deepvariant` | Pangenome-aware DeepVariant variant calling |
| `pb-pangenome-germline` | `pbrun pangenome_germline` | Combined `giraffe` + pangenome-aware DeepVariant pipeline |
| `pb-postpon` | `pbrun postpon` | Create a Mutect2 Panel of Normals (PON) VCF |
| `pb-prepon` | `pbrun prepon` | Generate normal sample VCF for Panel of Normals |
| `pb-somatic` | `pbrun somatic` | Combined tumor/normal `fq2bam` + Mutect2 somatic pipeline |

#### RNA (2)
| Module | Parabricks Tool | Description |
| --- | --- | --- |
| `pb-rna-fq2bam` | `pbrun rna_fq2bam` | STAR-based RNA-seq alignment, sorting, and duplicate marking |
| `pb-starfusion` | `pbrun starfusion` | STAR-Fusion chimeric transcript and gene fusion detection |

#### Quality Control, Variant & GVCF Processing (5)
| Module | Parabricks Tool | Description |
| --- | --- | --- |
| `pb-bammetrics` | `pbrun bammetrics` | Picard CollectWgsMetrics equivalent |
| `pb-collectmultiplemetrics` | `pbrun collectmultiplemetrics` | Picard CollectMultipleMetrics equivalent |
| `pb-dbsnp` | `pbrun dbsnp` | Annotate a VCF with dbSNP IDs |
| `pb-genotypegvcf` | `pbrun genotypegvcf` | GATK GenotypeGVCFs joint genotyping |
| `pb-indexgvcf` | `pbrun indexgvcf` | Index a GVCF file |

### Accelerated DeepVariant Training Modules (2 tools — `deepvariant_train:4.3.2-1`)

| Module | Parabricks Tool | Description |
| --- | --- | --- |
| `pb-make-examples` | `pbrun make_examples` | GPU-accelerated DeepVariant training example generation |
| `pb-shuffle` | `pbrun shuffle` | Parallel TFRecord shuffling and `dataset_config.pbtxt` generation |

### Local Non-Parabricks Helper Modules (4 tools)

| Module | Container | Description |
| --- | --- | --- |
| `samtools-faidx` | `getwilds/samtools:1.19` | Generate a `.fai` FASTA index |
| `bwameth-index` | `quay.io/biocontainers/bwameth:0.2.7--pyh7cba7a3_0` | Build a bwa-meth bisulfite reference index tarball |
| `starfusion-build` | `trinityctat/starfusion:1.13.0` | Build a CTAT genome resource library for STAR-Fusion |
| `deepvariant-model-train` | `google/deepvariant:1.6.1-gpu` | Run DeepVariant `model_train` and `model_eval` |

## Pipeline Catalog (17 Workflows)

Every pipeline accepts pre-built indexes as optional inputs (`File?` / `Array[File]?` / `Directory?`) and conditionally runs index-building tasks only when an index is omitted.

| Pipeline | Complexity | Description |
| --- | --- | --- |
| `giab-stage-data` | Basic | Stage GIAB GRCh38 reference, HG001, and HG008 FASTQs from AWS S3 `giab` and conditionally build `.fai` and local BWA indices |
| `pb-fq2bam` | Basic | FASTQ-to-BAM alignment (`ww-bwa` + `samtools-faidx` + `pb-fq2bam`) |
| `pb-fq2bam-meth` | Basic | Methylation FASTQ-to-BAM (`bwameth-index` + `samtools-faidx` + `pb-fq2bam-meth`) |
| `pb-deepvariant` | Basic | Germline calling with DeepVariant (`samtools-faidx` + `pb-deepvariant`) |
| `pb-haplotypecaller` | Basic | Germline calling with HaplotypeCaller (`samtools-faidx` + `pb-haplotypecaller`) |
| `pb-mutectcaller` | Basic | Tumor/normal somatic calling with Mutect2 (`samtools-faidx` + `pb-mutectcaller`) |
| `pb-minimap2` | Basic | Long-read alignment with minimap2 (`samtools-faidx` + `pb-minimap2`) |
| `pb-germline` | Basic | End-to-end short-read `fq2bam` + HaplotypeCaller (`ww-bwa` + `samtools-faidx` + `pb-germline`) |
| `pb-deepvariant-germline` | Basic | End-to-end short-read `fq2bam` + DeepVariant (`ww-bwa` + `samtools-faidx` + `pb-deepvariant-germline`) |
| `pb-somatic` | Basic | End-to-end tumor/normal `fq2bam` + Mutect2 (`ww-bwa` + `samtools-faidx` + `pb-somatic`) |
| `pb-pangenome-germline` | Basic | End-to-end `giraffe` + pangenome-aware DeepVariant (`samtools-faidx` + `pb-pangenome-germline`) |
| `pb-ont-germline` | Basic | End-to-end Oxford Nanopore `minimap2` + DeepVariant (`samtools-faidx` + `pb-ont-germline`) |
| `pb-pacbio-germline` | Basic | End-to-end PacBio HiFi `minimap2` + DeepVariant (`samtools-faidx` + `pb-pacbio-germline`) |
| `pb-rna-fq2bam` | Basic | RNA-seq alignment (`ww-star` + `samtools-faidx` + `pb-rna-fq2bam`) |
| `pb-starfusion` | Intermediate | RNA-seq alignment + STAR-Fusion (`ww-star` + `starfusion-build` + `pb-rna-fq2bam` + `pb-starfusion`) |
| `pb-deepvariant-train-prep` | Basic | GPU-accelerated DeepVariant training & validation example preparation (`pb-make-examples` + `pb-shuffle`) |
| `pb-deepvariant-train` | Intermediate | End-to-end DeepVariant custom model training & evaluation (`pb-make-examples` + `pb-shuffle` + `deepvariant-model-train`) |

## Quick Start

### Initialize Git Submodule (Required)

> **Important:** All WILDS WDL Library dependencies (`ww-bwa`, `ww-star`, `ww-testdata`) are imported locally from the `wilds-wdl-library` git submodule (pinned to tag `v0.3.0`) rather than fetched from remote URLs. **You must initialize the git submodule before running or linting any workflow.**

Clone the repository with submodules:

```bash
git clone --recurse-submodules https://github.com/clara-parabricks-workflows/Parabricks-WDL-Workflows.git
```

Or, if you have already cloned the repository without `--recurse-submodules`:

```bash
git submodule update --init --recursive
```

### Prerequisites

- [Sprocket](https://sprocket.bio/) (`>= 0.35.0`) — recommended for WDL 1.1 and WDL 1.2
- [miniWDL](https://miniwdl.readthedocs.io/) (optional, for linting & execution)
- Java 17+ (optional, for WOMtool / Cromwell on WDL 1.1)
- NVIDIA GPU + NVIDIA Container Toolkit (for executing GPU tasks)

### Static Validation & Linting

```bash
# Run all linters across WDL 1.1 and 1.2 modules and pipelines
make lint

# Run individual linters or scope by version/type/name
make lint_sprocket VERSION=1.2 TYPE=modules NAME=pb-fq2bam
make lint_miniwdl VERSION=1.1 TYPE=pipelines
make lint_womtool VERSION=1.1
make lint_module_json
```

### Running Tests

```bash
# Run a CPU-only helper module test locally
make run_sprocket VERSION=1.1 TYPE=modules NAME=samtools-faidx TARGET=ci

# Run a GPU module or pipeline test on a GPU-enabled host
make run_sprocket VERSION=1.2 TYPE=pipelines NAME=pb-fq2bam TARGET=hpc

# Run a WDL 1.1 workflow with miniWDL or Cromwell
make run_miniwdl VERSION=1.1 TYPE=pipelines NAME=pb-deepvariant TARGET=hpc
make run_cromwell VERSION=1.1 TYPE=pipelines NAME=pb-deepvariant TARGET=hpc
```

## Running Genome-in-a-Bottle tests on germline and somatic pipelines

Large-scale full-genome GPU tests (`testrun_giab.wdl`) are provided in both **WDL 1.1** and **WDL 1.2** for [`pb-germline`](pipelines/1.2/pb-germline/README.md) (**GIAB HG001 / NA12878**) and [`pb-somatic`](pipelines/1.2/pb-somatic/README.md) (**GIAB HG008-T tumor + HG008-N-D matched normal**) against the GIAB **GRCh38** reference (`GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta`) hosted in the public AWS S3 `giab` bucket (`https://giab.s3.amazonaws.com/`).

### 1. Stage GIAB Data and Build Reference Indices Once (`giab-stage-data`)

Running [`giab-stage-data`](pipelines/1.2/giab-stage-data/README.md) first downloads the GRCh38 FASTA and paired-end FASTQs to disk and builds `.fai` and local BWA index files (`.amb`, `.ann`, `.bwt`, `.pac`, `.sa`, plus a WDL 1.2 `bwa_index_dir` `Directory`) once without tarball packaging overhead (~40–45 min for GRCh38 `bwa index`; ~42 GB staged with default 1-lane settings):

```bash
# Stage GRCh38 reference, build .fai + BWA index, and download 1 lane each of HG001 and HG008
sprocket run pipelines/1.2/giab-stage-data/giab-stage-data.wdl \
  @pipelines/1.2/giab-stage-data/inputs.json
```

The WDL 1.2 staging workflow outputs both `bwa_index_files` (usable in WDL 1.1 and WDL 1.2) and `bwa_index_dir` (usable in WDL 1.2). You can also run `pipelines/1.1/giab-stage-data/giab-stage-data.wdl` directly, stage only one sample (`giab_stage_data.stage_hg008=false` or `giab_stage_data.stage_hg001=false`), or pass existing local reference/index files (`existing_reference_fasta`, `existing_reference_fasta_fai`, `existing_bwa_index_files` / `existing_bwa_index_dir`) to skip redundant work.

### 2. Run `pb-germline` (HG001) and `pb-somatic` (HG008) GIAB Tests

Pass the staged paths from `giab_stage_data`'s `outputs.json` into `testrun_giab.wdl` via an inputs JSON file. Providing local `reference_fasta`, `reference_fasta_fai`, and `bwa_index_dir` (WDL 1.2) or `bwa_index_files` (WDL 1.1 / 1.2) skips all downloads and reference indexing:

```bash
# WDL 1.2 (defaults to num_gpus=2 via hints { gpu })
sprocket run pipelines/1.2/pb-germline/testrun_giab.wdl @giab_germline_1.2.json
sprocket run pipelines/1.2/pb-somatic/testrun_giab.wdl  @giab_somatic_1.2.json

# WDL 1.1 (defaults to num_gpus=1 since WDL 1.1 runtime.gpu is boolean)
sprocket run pipelines/1.1/pb-germline/testrun_giab.wdl @giab_germline_1.1.json
sprocket run pipelines/1.1/pb-somatic/testrun_giab.wdl  @giab_somatic_1.1.json
```

Alternatively, you can invoke `testrun_giab.wdl` standalone without pre-staging:

```bash
sprocket run pipelines/1.2/pb-germline/testrun_giab.wdl
sprocket run pipelines/1.2/pb-somatic/testrun_giab.wdl
```

When inputs are omitted, `testrun_giab.wdl` automatically downloads GRCh38 and the FASTQs from AWS S3 `giab`, and the underlying pipeline automatically builds any missing `.fai` or BWA index from `reference_fasta`. See the per-pipeline READMEs for full input JSON examples and lane/resource override options:

- `pipelines/{1.1,1.2}/giab-stage-data/README.md`
- `pipelines/{1.1,1.2}/pb-germline/README.md`
- `pipelines/{1.1,1.2}/pb-somatic/README.md`

### Building Documentation

```bash
# Generate static HTML documentation with Sprocket
make docs-preview

# Serve documentation locally
make docs-serve
```

## License

This repository is licensed under the [Apache License 2.0](LICENSE).
