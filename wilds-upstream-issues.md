# Upstream WILDS WDL Library Feature Requests

Drafted GitHub issues for [`getwilds/wilds-wdl-library`](https://github.com/getwilds/wilds-wdl-library/issues) to request upstream support for the four non-Parabricks helper modules currently implemented locally under `modules/{1.1,1.2}/` in `Parabricks-WDL-Workflows`.

Verified against `getwilds/wilds-wdl-library` on 2026-12-10: no existing duplicate issues were found for any of these four requests.

## Submission Checklist

- [ ] **Issue 1**: Add standalone `faidx` task to `ww-samtools`
- [ ] **Issue 2**: Add `ww-bwameth` module (`bwameth.py index`)
- [ ] **Issue 3**: Add `ww-starfusion` / CTAT genome library build module (`prep_genome_lib.pl`)
- [ ] **Issue 4**: Add `model_train` and `model_eval` tasks to `ww-deepvariant`

---

## Issue 1: Standalone `faidx` task in `ww-samtools`

**Title:** `Add standalone faidx task to ww-samtools`

**Body:**

```markdown
### Summary

Requesting a standalone `faidx` task in the `ww-samtools` module that wraps `samtools faidx` to generate a `.fai` FASTA index file from an input reference FASTA.

### Motivation

Downstream alignment and variant calling pipelines (including GPU-accelerated [NVIDIA Clara Parabricks WDL Workflows](https://github.com/clara-parabricks-workflows/Parabricks-WDL-Workflows)) frequently accept a pre-built `.fai` index as an optional input and conditionally index the reference FASTA only when no `.fai` is provided (`if (!defined(reference_fasta_fai))`). Having a lightweight `faidx` task directly in `ww-samtools` avoids duplicating FASTA indexing tasks across downstream WDL repositories.

### Proposed Interface

- **Container:** `getwilds/samtools:1.19` (matching existing `ww-samtools` tasks)
- **Inputs:**
  - `File reference_fasta` — Reference genome FASTA file
  - `Int cpu_cores = 2`
  - `Int memory_gb = 4`
- **Command:**
  ```bash
  set -eo pipefail
  ln -s "~{reference_fasta}" "~{basename(reference_fasta)}"
  samtools faidx "~{basename(reference_fasta)}"
  ```
- **Outputs:**
  - `File reference_fasta_fai = "~{basename(reference_fasta)}.fai"`

### Reference Implementation

A local WDL 1.1 / 1.2 implementation is available in `Parabricks-WDL-Workflows` under `modules/1.1/samtools-faidx/` and `modules/1.2/samtools-faidx/`.
```

**CLI command:**

```bash
gh issue create --repo getwilds/wilds-wdl-library \
  --title "Add standalone faidx task to ww-samtools" \
  --body-file /dev/stdin <<'EOF'
...
EOF
```

---

## Issue 2: New `ww-bwameth` module (`bwameth.py index`)

**Title:** `New module: ww-bwameth (bwa-meth bisulfite reference indexing)`

**Body:**

```markdown
### Summary

Requesting a new `ww-bwameth` module providing a `bwameth_index` task that runs `bwameth.py index` on a reference genome FASTA and packages the generated bisulfite index files into a portable `.tar.gz` archive (matching the pattern used by `ww-bwa`'s `bwa_index` task).

### Motivation

Bisulfite / methylation sequencing alignment pipelines — such as GPU-accelerated `pbrun fq2bam_meth` in [Parabricks-WDL-Workflows](https://github.com/clara-parabricks-workflows/Parabricks-WDL-Workflows) — require a `bwa-meth` C2T-converted BWA reference index. Exposing `bwameth_index` in WILDS alongside `ww-bwa` allows methylation pipelines to reuse a shared, WILDS-tested indexing module when a pre-built index tarball is not supplied.

### Proposed Interface

- **Container:** `quay.io/biocontainers/bwameth:0.2.7--pyh7cba7a3_0` (or a `getwilds/bwameth` container)
- **Task:** `bwameth_index`
- **Inputs:**
  - `File reference_fasta` — Reference genome FASTA file
  - `Int cpu_cores = 4`
  - `Int memory_gb = 16`
- **Command:**
  - Copy/symlink `reference_fasta` into a working directory, run `bwameth.py index`, and bundle the resulting `.bwameth.c2t*` index files into a `.tar.gz` archive.
- **Outputs:**
  - `File bwameth_index_tar` — Tarball containing the `bwa-meth` index files

### Reference Implementation

A local WDL 1.1 / 1.2 implementation is available in `Parabricks-WDL-Workflows` under `modules/1.1/bwameth-index/` and `modules/1.2/bwameth-index/`.
```

---

## Issue 3: New `ww-starfusion` / CTAT genome library build module (`prep_genome_lib.pl`)

**Title:** `New module: ww-starfusion (CTAT genome resource library build via prep_genome_lib.pl)`

**Body:**

```markdown
### Summary

Requesting a new `ww-starfusion` module (or CTAT genome library preparation task) wrapping `prep_genome_lib.pl` from STAR-Fusion / CTAT-Genome-Lib-Builder to build a STAR-Fusion CTAT genome resource library from a reference FASTA, GTF annotation, and fusion annotation resources.

### Motivation

RNA-seq gene fusion workflows — including GPU-accelerated `pbrun rna_fq2bam` + `pbrun starfusion` in [Parabricks-WDL-Workflows](https://github.com/clara-parabricks-workflows/Parabricks-WDL-Workflows) — require a CTAT genome library directory (or `.tar.gz` archive in WDL 1.0/1.1). While WILDS already provides `ww-star` for building standard STAR genome indexes, there is not yet a module for building the CTAT genome library required by STAR-Fusion.

### Proposed Interface

- **Container:** `trinityctat/starfusion:1.13.0` (or a `getwilds/starfusion` container)
- **Task:** `build_genome_lib`
- **Inputs:**
  - `File reference_fasta` — Reference genome FASTA
  - `File gtf_file` — Gene annotation GTF
  - `File? pfam_db` — Optional Pfam HMM database
  - `File? dfam_db` — Optional Dfam database
  - `File? annot_filter_rule` — Optional fusion annotation filter rules
  - `File? fusion_annot_lib` — Optional fusion annotation library
  - `Int cpu_cores = 8`
  - `Int memory_gb = 32`
- **Command:** Runs `prep_genome_lib.pl` on CPU (no GPU required) and archives the resulting `ctat_genome_lib_build_dir` as a `.tar.gz` (WDL 1.0/1.1) or outputs a `Directory` (WDL 1.2).
- **Outputs:**
  - `File genome_lib_tar` (WDL 1.0/1.1) / `Directory genome_lib_dir` (WDL 1.2)

### Reference Implementation

A local WDL 1.1 / 1.2 implementation is available in `Parabricks-WDL-Workflows` under `modules/1.1/starfusion-build/` and `modules/1.2/starfusion-build/`.
```

---

## Issue 4: Add `model_train` and `model_eval` tasks to `ww-deepvariant`

**Title:** `Add model_train and model_eval tasks to ww-deepvariant`

**Body:**

```markdown
### Summary

Requesting `model_train` and `model_eval` tasks in `ww-deepvariant` to support custom DeepVariant model training and checkpoint evaluation on sharded TFRecord datasets (such as those produced by `make_examples` + `shuffle_tfrecords`, or GPU-accelerated `pbrun make_examples` + `pbrun shuffle`).

### Motivation

Users training custom DeepVariant models (e.g., following the [NVIDIA Clara Parabricks DeepVariant Training tutorial](https://docs.nvidia.com/clara/parabricks/v4.8.0/tutorials/deep-variant-training-using-parabricks.md)) run GPU-accelerated preprocessing (`make_examples` and `shuffle`) followed by upstream Google DeepVariant `model_train` and `model_eval`. Adding `model_train` and `model_eval` tasks to `ww-deepvariant` enables end-to-end training workflows in WILDS and downstream repositories without duplicating DeepVariant training wrappers.

### Proposed Interface

- **Container:** `google/deepvariant:1.6.1-gpu` (pinned version; matching Parabricks `deepvariant_train:4.3.2-1` compatibility)
- **Tasks:**
  1. `model_train`:
     - Inputs: training TFRecord shards (`Array[File]`), `File train_dataset_config`, optional warm-start checkpoint archive/directory, `Int batch_size`, `Float learning_rate`, `Int number_of_steps`, `Int save_interval_secs`, GPU/CPU/memory resource parameters.
     - Outputs: trained model checkpoint archive (`File train_dir_tar` in WDL 1.0/1.1) or `Directory train_dir` (WDL 1.2).
  2. `model_eval`:
     - Inputs: validation TFRecord shards (`Array[File]`), `File eval_dataset_config`, trained checkpoint archive/directory, `Int batch_size`, GPU/CPU/memory resource parameters.
     - Outputs: evaluation metrics / best checkpoint archive (`File eval_dir_tar` in WDL 1.0/1.1) or `Directory eval_dir` (WDL 1.2).

### Reference Implementation

A local WDL 1.1 / 1.2 implementation is available in `Parabricks-WDL-Workflows` under `modules/1.1/deepvariant-model-train/` and `modules/1.2/deepvariant-model-train/`.
```
