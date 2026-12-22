# AGENTS.md

Guidance for AI agents using this repository to run NVIDIA Clara Parabricks WDL pipelines or compose new workflows from its modules.

## Repository Layout

- `modules/{1.1,1.2}/` — 35 standalone task modules per WDL version:
  - 29 Parabricks v4.8.0 modules (`pb-*`, `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`)
  - 2 accelerated DeepVariant training prep modules (`pb-make-examples`, `pb-shuffle`, `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1`)
  - 4 local helper modules (`samtools-faidx`, `bwameth-index`, `starfusion-build`, `deepvariant-model-train`)
- `pipelines/{1.1,1.2}/` — 17 end-to-end workflows per WDL version:
  - 16 `pb-*` analysis/training pipelines with conditional reference index generation
  - `giab-stage-data` — stages GIAB GRCh38, HG001, and HG008 from AWS S3 (`https://giab.s3.amazonaws.com/`) and conditionally builds `.fai` and local BWA indices
- `wilds-wdl-library/` — git submodule pinned to [`getwilds/wilds-wdl-library`](https://github.com/getwilds/wilds-wdl-library) tag `v0.3.0` providing local `ww-bwa`, `ww-star`, and `ww-testdata` WDL modules (no remote HTTP/HTTPS imports are used).
- Every module/pipeline directory contains `<name>.wdl`, `module.json`, `README.md`, `testrun*.wdl` (where applicable), and `inputs.json` (for pipelines).

### WDL 1.1 vs. WDL 1.2

| Aspect | WDL 1.1 (`1.1/`) | WDL 1.2 (`1.2/`) |
| --- | --- | --- |
| Resource spec | `runtime { docker, cpu, memory, gpu }` | `requirements { container, cpu, memory, gpu }` + `hints { gpu: num_gpus }` |
| Multi-GPU (Sprocket) | `runtime.gpu` is boolean (1 GPU by default) | Supports `num_gpus > 1` via `hints { gpu }` |
| Directory I/O | Compressed `.tar.gz` `File` | Native `Directory` (e.g., `bwa_index_dir`, `qc_metrics_dir`) |
| `call` inputs | Explicit `input:` block | Implicit (no `input:` keyword) |
| Supported runners | Sprocket, miniWDL, Cromwell | Sprocket (recommended), miniWDL |

Prefer **WDL 1.2** on Sprocket when multi-GPU or `Directory` I/O is desired; use **WDL 1.1** when Cromwell/WOMtool compatibility is required.

---

## Running Existing Pipelines

### Submodule Prerequisite (Required)

Before running or linting any workflow, ensure the `wilds-wdl-library` git submodule (`v0.3.0`) is initialized:

```bash
git submodule update --init --recursive
```

### Basic Execution (Sprocket >= 0.35.0)

Prefix JSON input files with `@` and pass scalar overrides as `workflow.input=value`:

```bash
sprocket run pipelines/1.2/pb-germline/pb-germline.wdl @pipelines/1.2/pb-germline/inputs.json
sprocket run pipelines/1.2/pb-germline/pb-germline.wdl @inputs.json pb_germline.num_gpus=2
```

Makefile runners for bundled test workflows (`TARGET=ci` for CPU, `TARGET=hpc` for GPU):

```bash
make run_sprocket VERSION=1.2 TYPE=pipelines NAME=pb-germline TARGET=hpc
make run_miniwdl  VERSION=1.1 TYPE=pipelines NAME=pb-germline TARGET=hpc
make run_cromwell VERSION=1.1 TYPE=pipelines NAME=pb-germline TARGET=hpc
```

### Reference & Index Handling at Runtime

- **Auto-build**: Pass only `reference_fasta` and omit `reference_fasta_fai` / BWA / STAR / `bwameth` indices — the pipeline automatically builds missing indices and exposes them as optional outputs (`built_fasta_fai`, `built_bwa_index_tar`, etc.).
- **Pre-built local indices (zero-copy)**: Pass `reference_fasta_fai` plus one of:
  - `bwa_index_dir` (WDL 1.2 `Directory`, highest precedence)
  - `bwa_index_files` (`Array[File]` of `.amb`, `.ann`, `.bwt`, `.pac`, `.sa`; WDL 1.1 & 1.2)
  - `bwa_index_tar` (tarball fallback; WDL 1.1 & 1.2)
  Local index files/directories are symlinked into `./` without tarball extraction.

### Full-Genome GIAB Benchmarks (`pb-germline` & `pb-somatic`)

1. Stage GRCh38, build `.fai` + local BWA indices once, and download HG001 / HG008 FASTQs:
   ```bash
   sprocket run pipelines/1.2/giab-stage-data/giab-stage-data.wdl @pipelines/1.2/giab-stage-data/inputs.json
   ```
2. Pass paths from `giab_stage_data`'s `outputs.json` into `pipelines/{1.1,1.2}/pb-germline/testrun_giab.wdl` (HG001) or `pipelines/{1.1,1.2}/pb-somatic/testrun_giab.wdl` (HG008-T / HG008-N-D), or run `testrun_giab.wdl` standalone to auto-download from AWS S3 `giab` and build missing indices.

---

## Composing New Pipelines from Modules

1. **Import modules directly by relative path** (no shared structs; no remote HTTP/HTTPS imports; all modules accept flat `File` / `Array[File]` / `Directory` inputs):
   ```wdl
   import "../../../modules/1.2/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod
   import "../../../modules/1.2/pb-fq2bam/pb-fq2bam.wdl" as pb_fq2bam_mod
   import "../../../modules/1.2/pb-deepvariant/pb-deepvariant.wdl" as pb_deepvariant_mod
   ```
   WILDS modules (`ww-bwa`, `ww-star`, `ww-testdata`) must be imported locally by relative path from the `wilds-wdl-library/` git submodule (pinned to `v0.3.0`), e.g. `../../../wilds-wdl-library/modules/ww-bwa/ww-bwa.wdl`.
2. **Mirror both versions**: Unless asked otherwise, implement new pipelines/modules under both `1.1/` and `1.2/` with matching inputs/outputs (adapting `runtime` vs `requirements`/`hints`, `File` `.tar.gz` vs `Directory`, and `input:` call syntax).
3. **Preserve conditional indexing**: Accept optional pre-built indices (`reference_fasta_fai`, `bwa_index_files`, `bwa_index_tar`, and `bwa_index_dir` in 1.2), guard index tasks with `if (!defined(...))`, and resolve via `select_first([...])`.
4. **Follow task authoring rules** (strictly enforced by `sprocket.toml` with `deny_warnings = true`):
   - Start every `command <<<` block with `set -eo pipefail`.
   - Document every input in `parameter_meta` and every output in `meta.outputs`.
   - For `pbrun` tasks, symlink `reference_fasta`, `.fai`, and index files into `./` and pass `--preserve-file-symlinks`.
   - For HTTPS downloads in `getwilds/samtools:1.19` test tasks, use `wget -q --no-check-certificate` (container lacks `curl` and updated CA certs).
   - Keep `reads` / `tumor_reads` / `normal_reads` paired-end arrays strictly interleaved (`[R1_1, R2_1, R1_2, R2_2, ...]`).
5. **Add manifest and docs**: Create `module.json` (listing local `"dependencies"` by relative `"path"` and listing any `testrun*.wdl` in `"exclude"`), `inputs.json`, and `README.md`.

---

## Validation Before Finishing

Always run linters after edits (can scope with `VERSION=`, `TYPE=`, `NAME=`):

```bash
make lint                                            # sprocket lint + miniwdl check + womtool + module.json
make lint_sprocket VERSION=1.2 TYPE=pipelines NAME=<name>
make lint_module_json
```

Do not commit `out/`, `.sprocket-cache/`, `*.jar`, or large staged data archives.
