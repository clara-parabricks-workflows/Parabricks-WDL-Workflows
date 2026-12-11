# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

- **Dual WDL 1.1 & WDL 1.2 repository layout** following [WILDS WDL Library](https://github.com/getwilds/wilds-wdl-library) conventions (`modules/{1.1,1.2}/` and `pipelines/{1.1,1.2}/`), each containing a WDL file, `module.json`, `README.md`, `testrun*.wdl`, and (for pipelines) `inputs.json` (102 directories total).
- **29 NVIDIA Clara Parabricks v4.8.0 modules** (`nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`) in both WDL 1.1 and WDL 1.2:
  - *FASTQ / BAM Processing (9)*: `pb-applybqsr`, `pb-bam2fq`, `pb-bamsort`, `pb-bqsr`, `pb-fq2bam`, `pb-fq2bam-meth`, `pb-giraffe`, `pb-markdup`, `pb-minimap2`.
  - *Variant Calling (13)*: `pb-deepsomatic`, `pb-deepvariant`, `pb-deepvariant-germline`, `pb-germline`, `pb-haplotypecaller`, `pb-mutectcaller`, `pb-ont-germline`, `pb-pacbio-germline`, `pb-pangenome-aware-deepvariant`, `pb-pangenome-germline`, `pb-postpon`, `pb-prepon`, `pb-somatic`.
  - *RNA (2)*: `pb-rna-fq2bam`, `pb-starfusion`.
  - *Quality Control, Variant & GVCF Processing (5)*: `pb-bammetrics`, `pb-collectmultiplemetrics`, `pb-dbsnp`, `pb-genotypegvcf`, `pb-indexgvcf`.
- **2 Parabricks-accelerated DeepVariant training preprocessing modules** (`nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1`) in WDL 1.1 and WDL 1.2: `pb-make-examples`, `pb-shuffle`.
- **4 local helper modules** (unprefixed) in WDL 1.1 and WDL 1.2: `samtools-faidx`, `bwameth-index`, `starfusion-build`, and `deepvariant-model-train` (aligned with [`Retraining_DeepVariant.ipynb`](https://github.com/clara-parabricks-workflows/deepvariant-retraining-notebook/blob/main/Retraining_DeepVariant.ipynb) and `dv_config.py`).
- **16 end-to-end pipelines** in both WDL 1.1 and WDL 1.2 (32 total) with conditional reference index generation via local helpers and WILDS modules (`ww-bwa`, `ww-star`):
  - `pb-fq2bam`, `pb-fq2bam-meth`, `pb-deepvariant`, `pb-haplotypecaller`, `pb-mutectcaller`, `pb-minimap2`, `pb-rna-fq2bam`, `pb-starfusion`, `pb-deepvariant-train-prep`, `pb-deepvariant-train`, `pb-germline`, `pb-deepvariant-germline`, `pb-somatic`, `pb-pangenome-germline`, `pb-ont-germline`, `pb-pacbio-germline`.
- **Metadata, CI/CD, and documentation infrastructure**:
  - `sprocket.toml` with `deny_warnings = true` and Sprocket documentation settings.
  - `.dockstore.yml` registering all 70 tools and 32 workflows.
  - `CITATION.cff` citation metadata.
  - `.github/workflows/lint.yml` (`sprocket lint`, `miniwdl check`, `womtool` validate, `module.json` schema validation) and `.github/workflows/build-docs.yml`.
  - `.github/scripts/{validate_module_json.py,make_preambles.py,postprocess_docs.py}`.
  - `wilds-upstream-issues.md` tracking upstream WILDS feature requests.

### Changed

- Migrated all tasks and workflows from WDL 1.0 to WDL 1.1 (`runtime {}`) and WDL 1.2 (`requirements {}`, `hints {}`, native `Directory` I/O), replacing shared `RefStruct` imports with direct file inputs.
- Rewrote `Makefile` with parameterized `VERSION`, `TYPE`, `NAME`, and `TARGET` targets for linting, execution (`sprocket`, `miniwdl`, `cromwell`), and documentation preview.
- Updated `README.md`, `CONTRIBUTING.md`, and `.gitignore`.

### Fixed

- Fixed `ww-testdata` `download_ref_data` `region` argument syntax (`"1-100000"` instead of `"chr1:1-100000"`) in `samtools-faidx`, `bwameth-index`, `pb-prepon`, and `pb-postpon` tests.
- Fixed Sprocket 0.35.0 `module.json` dependency locking by removing upstream WILDS git dependencies that import outside their module root and adding `"exclude": ["testrun.wdl", "testrun_hpc.wdl"]` across all 102 manifests.
- Replaced absolute guest-path symlinks with relative `mv -f` during BWA and `bwameth` index extraction in `pb-fq2bam`, `pb-fq2bam-meth`, `pb-germline`, `pb-deepvariant-germline`, and `pb-somatic` pipelines (`1.1` & `1.2`).
- Pinned STAR 2.7.2a (`community.wave.seqera.io/library/htslib_samtools_star_gawk:4de2f983041d42e6`) for `ww_star.build_index` in `pb-rna-fq2bam` and `pb-starfusion` to match Parabricks `rna_fq2bam`'s STAR version.
- Replaced `curl` with `wget` in `getwilds/samtools:1.19` test download tasks (`pb-starfusion`, `starfusion-build`) and replaced `bgzip`/`tabix` with `bcftools view -Oz` and `bcftools index --tbi` in `getwilds/bcftools:1.19` GVCF test tasks (`pb-genotypegvcf`, `pb-indexgvcf`).
- Updated `pb-postpon` (`1.1` & `1.2`) to automatically decompress `.vcf.gz` inputs because `pbrun postpon --in-vcf` requires an uncompressed `.vcf` file.
- Added distinct tumor/normal `@RG` and `SM` tags in `pb-deepsomatic` test workflows (`1.1` & `1.2`) to satisfy DeepSomatic sample validation.
- Filtered `path_cover_*` entries from `test_graph.paths` and supplied `--fragment-mean 300 --fragment-stdev 50` in `pb-giraffe` test workflows (`1.1` & `1.2`).
- Removed the truncated `region = "1-1000000"` override in `pb-pangenome-aware-deepvariant` test workflows (`1.1` & `1.2`) so the reference `chr1` length matches `NA12878_chr1.bam`.
- Added `--no-check-certificate` to `wget` in `getwilds/samtools:1.19` DeepVariant training test download tasks (`pb-make-examples`, `pb-shuffle`, `pb-deepvariant-train-prep`, and `pb-deepvariant-train`, `1.1` & `1.2`).
- Updated `pb-shuffle` (`1.1` & `1.2`) to accept optional `example_info`, stage dereferenced TFRecords (`cp -L`) alongside `.example_info.json`, and write output shards into an explicit `shuffled/` subdirectory so `pbrun shuffle` does not delete outputs on exit; wired `example_info` in `pb-shuffle/testrun_hpc.wdl`, `pb-deepvariant-train-prep`, and `pb-deepvariant-train` (`1.1` & `1.2`).
- Updated `deepvariant-model-train` (`1.1` & `1.2`, `model_train` and `model_eval`) to symlink `*example_info.json` inputs to `example_info.json` in `train_data/` and `eval_data/` as required by DeepVariant `train.py`.

### Removed

- Removed legacy WDL 1.0 directories (`deepvariant/`, `fq2bam/`, `fq2bammeth/`, `haplotypecaller/`, `minimap2/`, `mutectcaller/`, `rnafq2bam/`, `shared/`, `starfusion/`) and `.github/workflows/makefile.yml`.

### Verified

- `make lint` passed across all 102 module and pipeline directories on macOS, Ubuntu 24.04 ARM64 (`spark2.local`), and Ubuntu 24.04 x86_64 (`pb-wdl`).
- End-to-end GPU/CPU execution verified on NVIDIA DGX Spark (GB10, CUDA 13.0, Ubuntu 24.04 `aarch64`):
  - **Sprocket 0.35.0**: 80/80 runs passed (28 modules × `{1.1, 1.2}` + 12 pipelines × `{1.1, 1.2}`).
  - **miniWDL 1.16.0**: 3/3 WDL 1.1 runs passed (`samtools-faidx`, `pb-bammetrics`, `pb-indexgvcf`).
  - **Cromwell 92**: WDL 1.1 Docker execution verified on `samtools-faidx`.
- End-to-end GPU/CPU execution verified on `pb-wdl` (2× NVIDIA L40S, 64 vCPUs, Ubuntu 24.04 `x86_64`):
  - **Sprocket 0.35.0**: 32/32 pipeline runs passed (all 16 pipelines × `{1.1, 1.2}`, including `pb-deepvariant-train-prep`, `pb-deepvariant-train`, `pb-pangenome-germline`, and `pb-starfusion`) and 10/10 standalone DeepVariant training and pangenome module runs passed (`pb-make-examples`, `pb-shuffle`, `deepvariant-model-train`, `pb-giraffe`, `pb-pangenome-aware-deepvariant` × `{1.1, 1.2}`).
