Implement support for WDL versions 1.1 and 1.2 for Parabricks tools.

## Requirements

0. Follow the conventions in the WILDS project: https://github.com/getwilds/wilds-wdl-library/blob/main/.github/CONTRIBUTING.md
1. Top-level `modules/` and `pipelines/` directories using the `pb-` prefix for Parabricks modules and pipelines; local modules that do not use a Parabricks container omit the `pb-` prefix (e.g., `samtools-faidx`).
2. Support WDL versions 1.1 and 1.2 as subdirectories in both `modules/` and `pipelines/` (`modules/1.1/`, `modules/1.2/`, `pipelines/1.1/`, `pipelines/1.2/`).
3. Include modules for all 29 tools in Parabricks v4.8.0 (https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference.md) plus the accelerated DeepVariant training tools (`make_examples`, `shuffle`, and DeepVariant `model_train`/`model_eval`) documented at https://docs.nvidia.com/clara/parabricks/tutorials/deep-variant-training-using-parabricks.
4. `pipelines/` should include the current set of 8 workflows plus pipelines for accelerated DeepVariant training:
   1. Use existing WILDS modules for non-Parabricks tasks where available (`ww-bwa`, `ww-star`, `ww-testdata`).
   2. For non-Parabricks tasks not in WILDS (`samtools faidx`, `bwameth index`, `starfusion build`, DeepVariant `model_train`/`model_eval`), implement them locally under `modules/{1.1,1.2}/` and submit GitHub issues to `getwilds/wilds-wdl-library`.
   3. Pipelines requiring an index must accept pre-built index inputs as optional (`File?` / `Directory?`) and conditionally call index-building tasks (`if (!defined(...))`) only when needed, resolving via `select_first([...])`.
5. Pass reference files directly as `reference_fasta`, `reference_fasta_fai`, and `bwa_index_tar` (no shared `ReferenceFiles` struct).
6. Pin the latest Parabricks container images: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1` for standard Parabricks tools and `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1` for accelerated DeepVariant training preprocessing (`make_examples`, `shuffle`).

## Target Directory Structure

```text
Parabricks-WDL-Workflows/
├── modules/
│   ├── 1.1/
│   │   ├── pb-<tool>/              # Parabricks container modules
│   │   │   ├── pb-<tool>.wdl       # version 1.1, runtime {}, tarball File for dir I/O
│   │   │   ├── testrun_hpc.wdl
│   │   │   ├── module.json         # WDL v1.4 draft manifest
│   │   │   └── README.md
│   │   └── <tool>/                 # non-Parabricks local helper modules (no pb- prefix)
│   │       ├── <tool>.wdl
│   │       ├── testrun.wdl
│   │       ├── module.json
│   │       └── README.md
│   └── 1.2/
│       ├── pb-<tool>/
│       │   ├── pb-<tool>.wdl       # version 1.2, requirements {} + hints {}, Directory I/O
│       │   ├── testrun_hpc.wdl
│       │   ├── module.json
│       │   └── README.md
│       └── <tool>/                 # non-Parabricks local helper modules (no pb- prefix)
│           ├── <tool>.wdl
│           ├── testrun.wdl
│           ├── module.json
│           └── README.md
├── pipelines/
│   ├── 1.1/
│   │   └── pb-<pipeline>/
│   │       ├── pb-<pipeline>.wdl   # version 1.1, explicit call input:, GitHub raw imports
│   │       ├── testrun_hpc.wdl     # relative imports + auto-provisioned test data
│   │       ├── inputs.json         # example inputs with placeholder paths
│   │       ├── module.json         # declares module dependencies
│   │       └── README.md           # includes WILDS complexity level
│   └── 1.2/
│       └── pb-<pipeline>/
│           ├── pb-<pipeline>.wdl   # version 1.2, GitHub raw imports
│           ├── testrun_hpc.wdl
│           ├── inputs.json
│           ├── module.json
│           └── README.md
├── .github/
│   ├── scripts/                    # module.json validation & sprocket doc helpers
│   └── workflows/                  # CI linting & docs workflows
├── sprocket.toml
├── Makefile
├── .dockstore.yml
├── CITATION.cff
├── CONTRIBUTING.md
└── README.md
```

## WDL 1.1 vs 1.2 Design Differences

| Feature | WDL 1.1 (`1.1/`) | WDL 1.2 (`1.2/`) |
| --- | --- | --- |
| Version header | `version 1.1` | `version 1.2` |
| Resource blocks | `runtime { docker: ... cpu: ... memory: "~{memory_gb} GB" gpu: gpu_enabled }` | `requirements { container: ... cpu: ... memory: "~{memory_gb} GB" gpu: gpu_enabled }` + `hints { ... }` |
| Directory I/O (`qc_metrics`, STAR/CTAT genome libs, STAR-Fusion output) | Compressed `.tar.gz` `File` inputs/outputs | `Directory` inputs/outputs (plus tarball support where consuming WILDS WDL 1.0 tarballs) |
| `call` input syntax | Explicit `input:` required (`call mod.task { input: ... }`) | Implicit `input:` (`call mod.task { ... }`) |
| `contains()` (used in `fq2bammeth`) | Not available — use explicit `Boolean meth_metrics = false` | Standardize on explicit `Boolean meth_metrics = false` |
| Executors / Validators | Sprocket, miniWDL, WOMtool / Cromwell | Sprocket, miniWDL (skip WOMtool / Cromwell) |

---

## Task List

### 1. Repository Setup & WILDS Conventions
- [x] Create `modules/1.1/`, `modules/1.2/`, `pipelines/1.1/`, and `pipelines/1.2/` directories.
- [x] Add `sprocket.toml` at the repo root (configuring `deny_warnings`, lint rule exceptions, and `sprocket dev doc` metadata).
- [x] Add `.dockstore.yml` (registering modules under `tools:` and `pb-*` pipelines under `workflows:`).
- [x] Add `CITATION.cff` with consistent author metadata matching `.dockstore.yml` and WDL `meta` blocks.
- [x] Add helper scripts under `.github/scripts/` adapted from WILDS (`validate_module_json.py`, `make_preambles.py`, `postprocess_docs.py`) with support for `1.1/` and `1.2/` subdirs.
- [x] Establish standard conventions applied to every `pb-*` module:
  - [x] Pinned default container inputs: `String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"` for standard Parabricks tools and `String docker_image = "nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"` for accelerated DeepVariant training preprocessing (`pb-make-examples`, `pb-shuffle`) (never `latest`).
  - [x] Direct reference inputs (`File reference_fasta`, `File reference_fasta_fai`, `File bwa_index_tar` / `File bwameth_index_tar` as needed by the tool) — no `shared/ref_struct.wdl` and no cross-module imports in module WDLs.
  - [x] `command <<< ... >>>` starting with `set -eo pipefail` and using `~{...}` interpolation.
  - [x] Standard resource inputs with sensible defaults (`Int cpu_cores`, `Int memory_gb`, `Int num_gpus`, `Boolean gpu_enabled = true`).
  - [x] Complete `meta` (author, email, description, url, outputs, and EDAM ontology tags: `topic`, `species`, `operation`, `input_sample_required`, `input_sample_optional`, `input_reference_required`, `input_reference_optional`, `output_sample`, `output_reference`) and `parameter_meta` blocks.
  - [x] Per-module `testrun_hpc.wdl` (or `testrun.wdl` for CPU-only helper modules) with `{tool}_example` workflow naming, relative imports, auto-provisioned test data, and output validation.
  - [x] Per-module `README.md` and `module.json` (WDL v1.4 draft schema, SPDX licenses, `tools[]` using `url`/`ids`).

### 2. Non-Parabricks Modules: WILDS Reuse, Local Fallbacks & Upstream Issues
- [x] Integrate WILDS `ww-bwa` (`https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-bwa/ww-bwa.wdl`, task `bwa_index` → `File bwa_index_tar`) in pipelines to replace `shared/bwa_index.wdl`.
- [x] Integrate WILDS `ww-star` (`https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-star/ww-star.wdl`, task `build_index` → `File star_index_tar`) in `pb-rna-fq2bam` and `pb-starfusion` pipelines to replace `shared/star_genomegenerate.wdl`.
- [x] Implement local non-Parabricks helper modules without the `pb-` prefix (fixing `memory` units to `"~{memory_gb} GB"`, adding `set -eo pipefail`, EDAM metadata, `README.md`, `module.json`, and `testrun.wdl`):
  - [x] `samtools-faidx` (WDL 1.1) using `getwilds/samtools:1.19`
  - [x] `samtools-faidx` (WDL 1.2) using `getwilds/samtools:1.19`
  - [x] `bwameth-index` (WDL 1.1) outputting `File bwameth_index_tar`
  - [x] `bwameth-index` (WDL 1.2) outputting `File bwameth_index_tar`
  - [x] `starfusion-build` (WDL 1.1) removing unnecessary `gpu: true`, outputting `File genome_lib_tar`
  - [x] `starfusion-build` (WDL 1.2) removing unnecessary `gpu: true`, outputting `Directory genome_lib_dir`
  - [x] `deepvariant-model-train` (WDL 1.1) wrapping DeepVariant `model_train` / `model_eval` using pinned `google/deepvariant:1.6.1-gpu` (matching `deepvariant_train:4.3.2-1`), outputting checkpoint/eval artifacts as `.tar.gz` `File`
  - [x] `deepvariant-model-train` (WDL 1.2) wrapping DeepVariant `model_train` / `model_eval` using pinned `google/deepvariant:1.6.1-gpu`, outputting checkpoint/eval artifacts as `Directory`
- [ ] Submit GitHub issues to [`getwilds/wilds-wdl-library`](https://github.com/getwilds/wilds-wdl-library/issues) requesting upstream WILDS support:
  - [ ] Issue requesting a standalone `faidx` task in `ww-samtools`
  - [ ] Issue requesting a `ww-bwameth` module (`bwameth.py index`)
  - [ ] Issue requesting a `ww-starfusion` / CTAT genome library build module (`prep_genome_lib.pl`)
  - [ ] Issue requesting `model_train` and `model_eval` tasks in `ww-deepvariant`

### 3. Implement All 31 Parabricks Modules (`modules/1.1/` and `modules/1.2/`)
Includes all 29 tools from the Parabricks v4.8.0 Tool Reference (`clara-parabricks:4.8.0-1`) plus the 2 accelerated DeepVariant training preprocessing tools (`deepvariant_train:4.3.2-1`).

#### FASTQ/BAM Processing (9 tools)
- [x] `pb-applybqsr`
  - [x] WDL 1.1 (`modules/1.1/pb-applybqsr/`)
  - [x] WDL 1.2 (`modules/1.2/pb-applybqsr/`)
- [x] `pb-bam2fq`
  - [x] WDL 1.1 (`modules/1.1/pb-bam2fq/`)
  - [x] WDL 1.2 (`modules/1.2/pb-bam2fq/`)
- [x] `pb-bamsort`
  - [x] WDL 1.1 (`modules/1.1/pb-bamsort/`)
  - [x] WDL 1.2 (`modules/1.2/pb-bamsort/`)
- [x] `pb-bqsr`
  - [x] WDL 1.1 (`modules/1.1/pb-bqsr/`)
  - [x] WDL 1.2 (`modules/1.2/pb-bqsr/`)
- [x] `pb-fq2bam` (migrate existing; unpack `bwa_index_tar`; `qc_metrics` tarball in 1.1 / `Directory?` in 1.2)
  - [x] WDL 1.1 (`modules/1.1/pb-fq2bam/`)
  - [x] WDL 1.2 (`modules/1.2/pb-fq2bam/`)
- [x] `pb-fq2bam-meth` (migrate existing `fq2bammeth`; unpack `bwameth_index_tar`; replace `contains()` with `Boolean meth_metrics = false`)
  - [x] WDL 1.1 (`modules/1.1/pb-fq2bam-meth/`)
  - [x] WDL 1.2 (`modules/1.2/pb-fq2bam-meth/`)
- [x] `pb-giraffe` (vg giraffe + GATK pangenome alignment)
  - [x] WDL 1.1 (`modules/1.1/pb-giraffe/`)
  - [x] WDL 1.2 (`modules/1.2/pb-giraffe/`)
- [x] `pb-markdup`
  - [x] WDL 1.1 (`modules/1.1/pb-markdup/`)
  - [x] WDL 1.2 (`modules/1.2/pb-markdup/`)
- [x] `pb-minimap2` (migrate existing; direct `reference_fasta`, `reference_fasta_fai`, optional minimap2 index)
  - [x] WDL 1.1 (`modules/1.1/pb-minimap2/`)
  - [x] WDL 1.2 (`modules/1.2/pb-minimap2/`)

#### Variant Calling (13 tools)
- [x] `pb-deepsomatic`
  - [x] WDL 1.1 (`modules/1.1/pb-deepsomatic/`)
  - [x] WDL 1.2 (`modules/1.2/pb-deepsomatic/`)
- [x] `pb-deepvariant` (migrate existing; direct `reference_fasta`, `reference_fasta_fai`)
  - [x] WDL 1.1 (`modules/1.1/pb-deepvariant/`)
  - [x] WDL 1.2 (`modules/1.2/pb-deepvariant/`)
- [x] `pb-deepvariant-germline` (unpack `bwa_index_tar`; `qc_metrics` tarball in 1.1 / `Directory?` in 1.2)
  - [x] WDL 1.1 (`modules/1.1/pb-deepvariant-germline/`)
  - [x] WDL 1.2 (`modules/1.2/pb-deepvariant-germline/`)
- [x] `pb-germline` (unpack `bwa_index_tar`; `qc_metrics` tarball in 1.1 / `Directory?` in 1.2)
  - [x] WDL 1.1 (`modules/1.1/pb-germline/`)
  - [x] WDL 1.2 (`modules/1.2/pb-germline/`)
- [x] `pb-haplotypecaller` (migrate existing; direct `reference_fasta`, `reference_fasta_fai`)
  - [x] WDL 1.1 (`modules/1.1/pb-haplotypecaller/`)
  - [x] WDL 1.2 (`modules/1.2/pb-haplotypecaller/`)
- [x] `pb-mutectcaller` (migrate existing; direct `reference_fasta`, `reference_fasta_fai`)
  - [x] WDL 1.1 (`modules/1.1/pb-mutectcaller/`)
  - [x] WDL 1.2 (`modules/1.2/pb-mutectcaller/`)
- [x] `pb-ont-germline`
  - [x] WDL 1.1 (`modules/1.1/pb-ont-germline/`)
  - [x] WDL 1.2 (`modules/1.2/pb-ont-germline/`)
- [x] `pb-pacbio-germline`
  - [x] WDL 1.1 (`modules/1.1/pb-pacbio-germline/`)
  - [x] WDL 1.2 (`modules/1.2/pb-pacbio-germline/`)
- [x] `pb-pangenome-aware-deepvariant`
  - [x] WDL 1.1 (`modules/1.1/pb-pangenome-aware-deepvariant/`)
  - [x] WDL 1.2 (`modules/1.2/pb-pangenome-aware-deepvariant/`)
- [x] `pb-pangenome-germline`
  - [x] WDL 1.1 (`modules/1.1/pb-pangenome-germline/`)
  - [x] WDL 1.2 (`modules/1.2/pb-pangenome-germline/`)
- [x] `pb-postpon`
  - [x] WDL 1.1 (`modules/1.1/pb-postpon/`)
  - [x] WDL 1.2 (`modules/1.2/pb-postpon/`)
- [x] `pb-prepon`
  - [x] WDL 1.1 (`modules/1.1/pb-prepon/`)
  - [x] WDL 1.2 (`modules/1.2/pb-prepon/`)
- [x] `pb-somatic` (unpack `bwa_index_tar`; `qc_metrics` tarball in 1.1 / `Directory?` in 1.2)
  - [x] WDL 1.1 (`modules/1.1/pb-somatic/`)
  - [x] WDL 1.2 (`modules/1.2/pb-somatic/`)

#### RNA (2 tools)
- [x] `pb-rna-fq2bam` (migrate existing `rnafq2bam`; accept `star_index_tar` in 1.1 and `Directory`/`star_index_tar` in 1.2; `qc_metrics` tarball in 1.1 / `Directory?` in 1.2)
  - [x] WDL 1.1 (`modules/1.1/pb-rna-fq2bam/`)
  - [x] WDL 1.2 (`modules/1.2/pb-rna-fq2bam/`)
- [x] `pb-starfusion` (migrate existing; `genome_lib_tar` & `out_dir_tar` in 1.1 / `Directory` in 1.2)
  - [x] WDL 1.1 (`modules/1.1/pb-starfusion/`)
  - [x] WDL 1.2 (`modules/1.2/pb-starfusion/`)

#### Quality Control (2 tools)
- [x] `pb-bammetrics`
  - [x] WDL 1.1 (`modules/1.1/pb-bammetrics/`)
  - [x] WDL 1.2 (`modules/1.2/pb-bammetrics/`)
- [x] `pb-collectmultiplemetrics` (`--out-qc-metrics-dir` as tarball `File` in 1.1 / `Directory` in 1.2)
  - [x] WDL 1.1 (`modules/1.1/pb-collectmultiplemetrics/`)
  - [x] WDL 1.2 (`modules/1.2/pb-collectmultiplemetrics/`)

#### Variant Processing (1 tool)
- [x] `pb-dbsnp`
  - [x] WDL 1.1 (`modules/1.1/pb-dbsnp/`)
  - [x] WDL 1.2 (`modules/1.2/pb-dbsnp/`)

#### GVCF Processing (2 tools)
- [x] `pb-genotypegvcf`
  - [x] WDL 1.1 (`modules/1.1/pb-genotypegvcf/`)
  - [x] WDL 1.2 (`modules/1.2/pb-genotypegvcf/`)
- [x] `pb-indexgvcf`
  - [x] WDL 1.1 (`modules/1.1/pb-indexgvcf/`)
  - [x] WDL 1.2 (`modules/1.2/pb-indexgvcf/`)

#### Accelerated DeepVariant Training (`nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1`, 2 tools)
- [x] `pb-make-examples` (`pbrun make_examples` in training mode — direct `reference_fasta`, `reference_fasta_fai`, `reads_bam`, `reads_bai`, `truth_variants_vcf`, `truth_variants_tbi`, `confident_regions_bed`, optional `interval_file`/`proposed_variants`; outputs sharded `.tfrecord*.gz` + `.example_info.json`)
  - [x] WDL 1.1 (`modules/1.1/pb-make-examples/`)
  - [x] WDL 1.2 (`modules/1.2/pb-make-examples/`)
- [x] `pb-shuffle` (`pbrun shuffle` — shuffles TFRecord shards and generates `.dataset_config.pbtxt`)
  - [x] WDL 1.1 (`modules/1.1/pb-shuffle/`)
  - [x] WDL 1.2 (`modules/1.2/pb-shuffle/`)

### 4. Implement 16 Pipelines (`pipelines/1.1/` and `pipelines/1.2/`)
Includes the 8 existing workflows, 2 pipelines for accelerated DeepVariant training, and 6 combined Parabricks germline/somatic/long-read/pangenome pipelines. Each pipeline includes `pb-<name>.wdl` (GitHub raw URL imports; explicit `input:` in 1.1), `testrun_hpc.wdl` (relative imports + auto-provisioned test data), `inputs.json` (placeholder paths + pinned defaults), `module.json` (with `dependencies`), and `README.md` (with WILDS complexity level). Every pipeline requiring an index exposes the pre-built index as an optional input (`File?` / `Directory?`), runs the index-building task conditionally via `if (!defined(...))`, and passes `select_first([input_index, build_task.index])` downstream:

- [x] `pb-fq2bam` (optional `bwa_index_tar` → WILDS `ww-bwa`, optional `reference_fasta_fai` → `samtools-faidx`, `pb-fq2bam`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-fq2bam/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-fq2bam/`)
- [x] `pb-fq2bam-meth` (optional `bwameth_index_tar` → `bwameth-index`, optional `reference_fasta_fai` → `samtools-faidx`, `pb-fq2bam-meth`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-fq2bam-meth/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-fq2bam-meth/`)
- [x] `pb-deepvariant` (optional `reference_fasta_fai` → `samtools-faidx`, `pb-deepvariant`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-deepvariant/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-deepvariant/`)
- [x] `pb-haplotypecaller` (optional `reference_fasta_fai` → `samtools-faidx`, `pb-haplotypecaller`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-haplotypecaller/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-haplotypecaller/`)
- [x] `pb-mutectcaller` (optional `reference_fasta_fai` → `samtools-faidx`, `pb-mutectcaller`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-mutectcaller/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-mutectcaller/`)
- [x] `pb-minimap2` (optional `reference_fasta_fai` → `samtools-faidx`, optional pre-built minimap2 index, `pb-minimap2`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-minimap2/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-minimap2/`)
- [x] `pb-rna-fq2bam` (optional `star_index_tar` / `genome_lib_dir` → WILDS `ww-star`, optional `reference_fasta_fai` → `samtools-faidx`, `pb-rna-fq2bam`; fix copied `meta.description`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-rna-fq2bam/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-rna-fq2bam/`)
- [x] `pb-starfusion` (optional `star_index_tar` → WILDS `ww-star`, optional `reference_fasta_fai` → `samtools-faidx`, optional `starfusion_genome_lib` → `starfusion-build`, `pb-rna-fq2bam`, `pb-starfusion`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-starfusion/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-starfusion/`)
- [x] `pb-deepvariant-train-prep` (Parabricks GPU-accelerated training data preprocessing: optional `reference_fasta_fai` → `samtools-faidx`, `pb-make-examples`, `pb-shuffle` across training and validation sets)
  - [x] WDL 1.1 (`pipelines/1.1/pb-deepvariant-train-prep/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-deepvariant-train-prep/`)
- [x] `pb-deepvariant-train` (End-to-end DeepVariant training: optional `reference_fasta_fai` → `samtools-faidx`, `pb-make-examples`, `pb-shuffle` on train/validation sets, `deepvariant-model-train` for `model_train` and `model_eval`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-deepvariant-train/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-deepvariant-train/`)
- [x] Validate and align `pb-deepvariant-train`, `pb-deepvariant-train-prep`, and underlying modules (`pb-make-examples`, `pb-shuffle`, `deepvariant-model-train`) against [`Retraining_DeepVariant.ipynb`](https://github.com/clara-parabricks-workflows/deepvariant-retraining-notebook/blob/main/Retraining_DeepVariant.ipynb) and `dv_config.py` (WDL 1.1 & 1.2)
- [x] `pb-germline` (optional `bwa_index_tar` → WILDS `ww-bwa`, optional `reference_fasta_fai` → `samtools-faidx`, `pb-germline`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-germline/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-germline/`)
- [x] `pb-deepvariant-germline` (optional `bwa_index_tar` → WILDS `ww-bwa`, optional `reference_fasta_fai` → `samtools-faidx`, `pb-deepvariant-germline`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-deepvariant-germline/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-deepvariant-germline/`)
- [x] `pb-somatic` (optional `bwa_index_tar` → WILDS `ww-bwa`, optional `reference_fasta_fai` → `samtools-faidx`, `pb-somatic`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-somatic/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-somatic/`)
- [x] `pb-pangenome-germline` (optional `reference_fasta_fai` → `samtools-faidx`, `pb-pangenome-germline`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-pangenome-germline/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-pangenome-germline/`)
- [x] `pb-ont-germline` (optional `reference_fasta_fai` → `samtools-faidx`, optional minimap2 index, `pb-ont-germline`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-ont-germline/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-ont-germline/`)
- [x] `pb-pacbio-germline` (optional `reference_fasta_fai` → `samtools-faidx`, optional minimap2 index, `pb-pacbio-germline`)
  - [x] WDL 1.1 (`pipelines/1.1/pb-pacbio-germline/`)
  - [x] WDL 1.2 (`pipelines/1.2/pb-pacbio-germline/`)

### 5. Testing, Linting, CI/CD & Documentation
- [x] Replace per-directory `download_data.sh` + `*_workflow.yaml` test fixtures with WILDS-style `testrun_hpc.wdl` (and `testrun.wdl` for CPU-only modules) using WILDS `ww-testdata` (and a local `testdata` module if any Parabricks-specific test datasets are missing from `ww-testdata`).
- [x] Update `Makefile` with WILDS-style targets supporting `VERSION=1.1|1.2|all`, `TYPE=modules|pipelines|all`, `NAME=<item>`, and `TARGET=ci|hpc`:
  - [x] `lint_sprocket` (1.1 and 1.2)
  - [x] `lint_miniwdl` (1.1; verify 1.2 compatibility with pinned `miniwdl`)
  - [x] `lint_womtool` (1.1 only; skip `version 1.2`)
  - [x] `lint_module_json` (validate all `module.json` manifests)
  - [x] `run_sprocket`, `run_miniwdl`, `run_cromwell` (skip 1.2 on Cromwell; `TARGET=hpc` for GPU execution)
  - [x] `docs-preview` / `docs-serve` (`sprocket dev doc`)
- [x] Replace `.github/workflows/makefile.yml` (`make validate`) with WILDS-aligned GitHub Actions workflows for automated linting (`sprocket lint`, `miniwdl check`, `womtool validate` for 1.1, `module.json` validation) and documentation builds.
- [x] Verify all WDL 1.1 and 1.2 modules and pipelines pass static linting (`make lint`).
- [x] Run GPU end-to-end execution tests with `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1` on `spark2.local` (DGX Spark GB10 ARM64 — Sprocket on 1.1 & 1.2, miniWDL on 1.1, Cromwell 92 smoke test on 1.1).
  - [x] Run `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1` and `google/deepvariant:1.6.1-gpu` tests on an x86_64 GPU host (images are `amd64`-only and cannot use CUDA passthrough under ARM64 QEMU).

### 6. Cleanup & Final Documentation
- [x] Remove legacy top-level directories (`fq2bam/`, `fq2bammeth/`, `deepvariant/`, `haplotypecaller/`, `mutectcaller/`, `minimap2/`, `rnafq2bam/`, `starfusion/`, `shared/`) once migrated and verified.
- [x] Update root `README.md` with the `modules/{1.1,1.2}/` (`pb-*` Parabricks modules + unprefixed local helper modules) and `pipelines/{1.1,1.2}/pb-*` layout, full catalog of 31 Parabricks modules (+ 4 local helper modules) and 10 pipelines, WDL 1.1 vs 1.2 matrix, and `make` lint/test instructions.
- [x] Update `CONTRIBUTING.md` to document the WILDS-aligned module/pipeline development, linting, and testing workflow.
