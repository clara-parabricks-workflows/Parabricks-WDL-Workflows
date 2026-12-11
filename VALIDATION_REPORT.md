# Validation Report

**Validation Date:** December 11, 2026 (`2026-12-11`)  
**Branch:** `wdl-v1.1-support`  
**Commit:** `07d6295`  
**Parabricks Container:** `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1` (multi-arch `linux/amd64` + `linux/arm64`)  
**DeepVariant Training Container:** `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1` (`linux/amd64`)

This report documents end-to-end pipeline, module, GIAB benchmark, and static validation tests executed on **NVIDIA DGX Spark (`arm64`)** and **Brev GPU instances (`pb-wdl` and `pb-wdl-2`, `x86_64`)** as of **2026-12-11**.

---

## Compute Resources

| Resource | Architecture | Instance / Host | CPU | Memory | GPU | OS | WDL Runner(s) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| **NVIDIA DGX Spark** | `arm64` (`aarch64`) | `spark1.local` / `spark2.local` | 20 cores (ARM Cortex-X925 + Cortex-A725) | 121 GiB usable unified memory (128 GB LPDDR5X CPU+GPU) | 1× NVIDIA GB10 (shared unified memory), Driver `580.173.02`, CUDA `13.0` | Ubuntu 24.04.4 LTS (`aarch64`) | Sprocket `0.35.0`, miniWDL `1.16.0`, Cromwell `92` |
| **Brev `pb-wdl`** | `x86_64` | `gpu-l40s-d.2gpu-64vcpu-384gb` | 64 vCPUs (`x86_64`) | 384 GiB RAM | 2× NVIDIA L40S (48 GB / 46,068 MiB VRAM each) | Ubuntu 24.04 LTS (`x86_64`) | Sprocket `0.35.0` |
| **Brev `pb-wdl-2`** | `x86_64` | `g6e.4xlarge` | 16 vCPUs (AMD EPYC 7R13) | 124 GiB RAM | 1× NVIDIA L40S (48 GB / 46,068 MiB VRAM), Driver `595.112.13` | Ubuntu 22.04.5 LTS (`x86_64`) | Sprocket `0.35.0` (`ghcr.io/stjude-rust-labs/sprocket:v0.35.0`) |

> **Note:** Full 34/34 pipeline (`1.1` + `1.2`) and GIAB GRCh38 benchmark verification on `x86_64` was executed on `pb-wdl` (`2026-12-10`–`2026-12-11`). Re-verification of commit `07d6295` (`pb-fq2bam-meth`, `pb-rna-fq2bam`, `pb-starfusion` auto-build and pre-built local index options) on `2026-12-11` was executed on `pb-wdl-2` (`x86_64`) and `spark1.local` (`arm64`).

---

## Pipeline Validation Results (as of 2026-12-11)

Legend: `✅` = Passed · `❌` = Failed · `N/A` = Not run on this architecture

| Pipeline | WDL 1.1 (`arm64`) | WDL 1.2 (`arm64`) | WDL 1.1 (`x86_64`) | WDL 1.2 (`x86_64`) | Notes |
| --- | :---: | :---: | :---: | :---: | --- |
| `giab-stage-data` | N/A | N/A | ✅ | ✅ | Staged GRCh38, `.fai`, local BWA index, HG001, and HG008 from AWS S3 `giab` on `pb-wdl`. |
| `pb-deepvariant` | ✅ | ✅ | ✅ | ✅ | Verified on DGX Spark and `pb-wdl`. |
| `pb-deepvariant-germline` | ✅ | ✅ | ✅ | ✅ | Verified on DGX Spark and `pb-wdl`. |
| `pb-deepvariant-train` | N/A | N/A | ✅ | ✅ | `deepvariant_train:4.3.2-1` is `linux/amd64`-only; verified on `pb-wdl`. |
| `pb-deepvariant-train-prep` | N/A | N/A | ✅ | ✅ | `deepvariant_train:4.3.2-1` is `linux/amd64`-only; verified on `pb-wdl`. |
| `pb-fq2bam` | ✅ | ✅ | ✅ | ✅ | Verified on DGX Spark and `pb-wdl`. |
| `pb-fq2bam-meth` | ✅ | ✅ | ✅ | ✅ | Auto-build passed on `spark2.local` (QEMU for `amd64`-only `bwameth-index`) and `pb-wdl`/`pb-wdl-2`. Native `arm64` (no QEMU) passed on `spark1.local` using pre-built `bwameth_index_files` / `bwameth_index_dir`. |
| `pb-germline` | ✅ | ✅ | ✅ | ✅ | Synthetic test passed on DGX Spark & `pb-wdl`; full GIAB GRCh38 + HG001 passed on `pb-wdl`. |
| `pb-haplotypecaller` | ✅ | ✅ | ✅ | ✅ | Verified on DGX Spark and `pb-wdl`. |
| `pb-minimap2` | ✅ | ✅ | ✅ | ✅ | Verified on DGX Spark and `pb-wdl`. |
| `pb-mutectcaller` | ✅ | ✅ | ✅ | ✅ | Verified on DGX Spark and `pb-wdl`. |
| `pb-ont-germline` | ✅ | ✅ | ✅ | ✅ | Verified on DGX Spark and `pb-wdl`. |
| `pb-pacbio-germline` | ✅ | ✅ | ✅ | ✅ | Verified on DGX Spark and `pb-wdl`. |
| `pb-pangenome-germline` | ❌ | ❌ | ✅ | ✅ | Failed on DGX Spark (`2026-12-10`) due to invalid fragment length distribution on synthetic reads; passed on `pb-wdl` with matched graph test data. |
| `pb-rna-fq2bam` | ✅ | ✅ | ✅ | ✅ | Auto-build passed on `spark2.local` (QEMU for `amd64`-only STAR index builder) and `pb-wdl`/`pb-wdl-2`. Native `arm64` (no QEMU) passed on `spark1.local` using pre-built `star_index_files` / `genome_lib_dir`. |
| `pb-somatic` | ✅ | ✅ | ✅ | ✅ | Synthetic test passed on DGX Spark & `pb-wdl`; full GIAB GRCh38 + HG008-T/N-D passed on `pb-wdl`. |
| `pb-starfusion` | ❌ | ❌ | ✅ | ✅ | Failed on DGX Spark during `starfusion-build` (`linux/amd64`-only container); passed on `pb-wdl` and re-verified on `pb-wdl-2` (auto-build & pre-built index paths). |

### Pipeline Summary

| Architecture | WDL 1.1 Passed | WDL 1.2 Passed | Failed | Not Run (`N/A`) |
| --- | :---: | :---: | :---: | :---: |
| **`arm64` (DGX Spark)** | 12 / 14 run | 12 / 14 run | 2 (`pb-pangenome-germline`, `pb-starfusion`) | 3 (`giab-stage-data`, `pb-deepvariant-train`, `pb-deepvariant-train-prep`) |
| **`x86_64` (`pb-wdl` / `pb-wdl-2`)** | 17 / 17 | 17 / 17 | 0 | 0 |

---

## Pre-Built Local Index & Auto-Build Verification (`2026-12-11`, Commit `07d6295`)

Commit `07d6295` added zero-copy pre-built local index inputs (`bwameth_index_files`, `bwameth_index_dir`, `star_index_files`, `starfusion_genome_lib_tar`) and exposed optional `built_*` outputs for `pb-fq2bam-meth`, `pb-rna-fq2bam`, and `pb-starfusion`.

### Pre-Built Index Runs (Index-Building Skipped, `built_* = null`)

| Pipeline | WDL | Index Input Mode | Host (`Arch`) | Result | Duration |
| --- | --- | --- | --- | :---: | ---: |
| `pb-fq2bam-meth` | 1.1 | `bwameth_index_files` (`Array[File]`) | `spark1.local` (`arm64`, native) | ✅ | 402s *(incl. first Parabricks image pull)* |
| `pb-fq2bam-meth` | 1.2 | `bwameth_index_dir` (`Directory`) | `spark1.local` (`arm64`, native) | ✅ | 30s |
| `pb-rna-fq2bam` | 1.1 | `star_index_files` (`Array[File]`) | `spark1.local` (`arm64`, native) | ✅ | 25s |
| `pb-rna-fq2bam` | 1.2 | `genome_lib_dir` (`Directory`) | `spark1.local` (`arm64`, native) | ✅ | 24s |
| `pb-rna-fq2bam` | 1.2 | `star_index_files` (`Array[File]`) | `spark1.local` (`arm64`, native) | ✅ | 23s |
| `pb-fq2bam-meth` | 1.1 | `bwameth_index_files` (`Array[File]`) | `pb-wdl-2` (`x86_64`) | ✅ | 29s |
| `pb-fq2bam-meth` | 1.2 | `bwameth_index_dir` (`Directory`) | `pb-wdl-2` (`x86_64`) | ✅ | 29s |
| `pb-rna-fq2bam` | 1.1 | `star_index_files` (`Array[File]`) | `pb-wdl-2` (`x86_64`) | ✅ | 29s |
| `pb-rna-fq2bam` | 1.2 | `genome_lib_dir` (`Directory`) | `pb-wdl-2` (`x86_64`) | ✅ | 30s |
| `pb-rna-fq2bam` | 1.2 | `star_index_files` (`Array[File]`) | `pb-wdl-2` (`x86_64`) | ✅ | 30s |
| `pb-starfusion` | 1.1 | `star_index_files` + `starfusion_genome_lib_tar` | `pb-wdl-2` (`x86_64`) | ✅ | 76s |
| `pb-starfusion` | 1.2 | `star_index_files` + `starfusion_genome_lib_tar` | `pb-wdl-2` (`x86_64`) | ✅ | 60s |
| `pb-starfusion` | 1.2 | `star_genome_lib_dir` + `starfusion_genome_lib_dir` | `pb-wdl-2` (`x86_64`) | ✅ | 38s |

### Auto-Build `testrun_hpc.wdl` Re-Tests on `pb-wdl-2` (`x86_64`)

| Test Workflow | Result | Duration |
| --- | :---: | ---: |
| `pipelines/1.1/pb-fq2bam-meth/testrun_hpc.wdl` | ✅ | 144s |
| `pipelines/1.2/pb-fq2bam-meth/testrun_hpc.wdl` | ✅ | 51s |
| `pipelines/1.1/pb-rna-fq2bam/testrun_hpc.wdl` | ✅ | 70s |
| `pipelines/1.2/pb-rna-fq2bam/testrun_hpc.wdl` | ✅ | 68s |
| `pipelines/1.1/pb-starfusion/testrun_hpc.wdl` | ✅ | 2,891s *(includes Pfam/Dfam download + `prep_genome_lib.pl`)* |
| `pipelines/1.2/pb-starfusion/testrun_hpc.wdl` | ✅ | 2,434s *(includes Pfam/Dfam download + `prep_genome_lib.pl`)* |

> **Note on `arm64` auto-build without QEMU:** Running `testrun_hpc.wdl` with omitted indices on `spark1.local` (which does not have QEMU `binfmt_misc` registered) fails with `exec format error` in the `linux/amd64`-only index-building containers (`josousa/bwa-meth:0.2.7`, `community.wave.seqera.io/library/htslib_samtools_star_gawk:4de2f983041d42e6`, `community.wave.seqera.io/library/dfam_hmmer_minimap2_star-fusion:e285bb3eb373b9a7`). Supplying pre-built local indices bypasses those tasks and executes `pbrun` natively on `arm64`.

---

## Large-Scale GIAB GRCh38 Benchmarks (`pb-wdl`, `x86_64`)

Executed with Sprocket `0.35.0` on `pb-wdl` (`2× NVIDIA L40S`, 64 vCPUs, 384 GiB RAM):

| Workflow | Dataset | WDL 1.1 (`1× L40S`) | WDL 1.2 (`2× L40S`) | Key Metrics |
| --- | --- | :---: | :---: | --- |
| `giab-stage-data` | GRCh38 + HG001 + HG008 (AWS S3 `giab`) | ✅ | ✅ | Built `.fai` + local BWA index (`bwa_index_files` / `bwa_index_dir`) |
| `pb-germline/testrun_giab.wdl` | GRCh38 + GIAB HG001 (NA12878) | ✅ (4m 42s) | ✅ (3m 43s) | 36.6M reads, 99.30% mapped, 1,347,713 germline variants |
| `pb-somatic/testrun_giab.wdl` | GRCh38 + GIAB HG008-T / HG008-N-D | ✅ (26m 42s) | ✅ (20m 58s) | 246.2M tumor + 182.7M normal reads, 99.85% / 99.84% mapped, 78,343 somatic variants |

---

## Standalone Modules, Alternative Runners, and Linting

- **Standalone Modules (Sprocket `0.35.0`)**:
  - **DGX Spark (`arm64`)**: 56/56 runs passed (28 modules × `{1.1, 1.2}`).
  - **Brev `pb-wdl` (`x86_64`)**: 10/10 DeepVariant training & pangenome module runs passed (`pb-make-examples`, `pb-shuffle`, `deepvariant-model-train`, `pb-giraffe`, `pb-pangenome-aware-deepvariant` × `{1.1, 1.2}`).
- **Alternative WDL 1.1 Runners (DGX Spark `arm64`)**:
  - **miniWDL `1.16.0`**: 3/3 passed (`samtools-faidx`, `pb-bammetrics`, `pb-indexgvcf`).
  - **Cromwell `92`**: WDL 1.1 Docker execution verified on `samtools-faidx`.
- **Static Analysis & Schema Validation (`make lint`)**:
  - Passed with 0 errors and 0 warnings across all 104 module and pipeline directories (`sprocket lint` with `deny_warnings = true`, `miniwdl check`, `womtool validate`, and `validate_module_json.py`) on macOS, Ubuntu 24.04 `arm64`, and Ubuntu 24.04 `x86_64`.
