# Contributing to Parabricks WDL Workflows

This repository follows the [WILDS WDL Library](https://github.com/getwilds/wilds-wdl-library/blob/main/.github/CONTRIBUTING.md) conventions for organizing, documenting, linting, and testing WDL 1.1 and WDL 1.2 modules and pipelines.

## Code of Conduct

All users, contributors, and commenters must treat others with respect and courtesy and maintain an inclusive community. Repository maintainers reserve the right to enforce this code of conduct.

## Filing Issues

Issues are open to the public for bug reports, feature requests, and questions. Please include the WDL version (`1.1` or `1.2`), module or pipeline name, execution engine (`sprocket`, `miniwdl`, or `cromwell`), and Parabricks container version when reporting issues.

## Repository Conventions

### Directory Layout & Naming

- **Modules** live under `modules/1.1/<name>/` and `modules/1.2/<name>/`.
  - Parabricks container tools use the `pb-` prefix (e.g., `pb-fq2bam`, `pb-deepvariant`).
  - Local non-Parabricks helper tools omit the `pb-` prefix (e.g., `samtools-faidx`, `bwameth-index`).
- **Pipelines** live under `pipelines/1.1/pb-<name>/` and `pipelines/1.2/pb-<name>/`.
- Every module directory contains:
  - `<name>.wdl` — self-contained task definitions (no cross-module imports)
  - `testrun_hpc.wdl` (GPU tools) or `testrun.wdl` (CPU-only helpers) — standalone test workflow named `<tool_snake_case>_example`
  - `module.json` — WDL v1.4 draft manifest validated by `.github/scripts/validate_module_json.py`
  - `README.md` — usage, inputs/outputs, and container documentation
- Every pipeline directory additionally contains `inputs.json` with example placeholder inputs and pinned container defaults.

### WDL Style & Standards

- **Pinned containers**: Never use `:latest`. Default Parabricks image is `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1` (and `nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1` for accelerated DeepVariant training preprocessing).
- **Direct reference inputs**: Pass `reference_fasta`, `reference_fasta_fai`, and index tarballs/directories directly rather than via shared structs.
- **Optional pre-built indexes in pipelines**: Expose pre-built indexes as optional inputs (`File?` / `Directory?`), build them conditionally with `if (!defined(...))`, and resolve via `select_first([...])`.
- **Safe Bash**: Use `command <<< ... >>>`, start every script with `set -eo pipefail`, use `~{...}` placeholders, and quote variables or use bash arrays (`quote()`) to satisfy Sprocket's `ShellSplitting` rule.
- **WDL 1.1 vs. 1.2**:
  - WDL 1.1 uses `runtime {}`, explicit `input:` in `call` blocks, and `.tar.gz` `File` archives for directory I/O.
  - WDL 1.2 uses `requirements {}` + `hints {}`, implicit `input:` in `call` blocks, and native `Directory` types for directory I/O.
- **Metadata**: Every workflow and task must include complete `meta` (author, email, description, url, `outputs`, and EDAM ontology tags) and `parameter_meta` blocks.
- **Naming**: Use `snake_case` for all workflow, task, input, and output names.

### Validation Before Submitting

Ensure the `wilds-wdl-library` git submodule (`v0.3.0`) is initialized before running any linter or workflow:

```bash
git submodule update --init --recursive
```

Run the full validation suite before opening a PR:

```bash
# Lint all WDL 1.1 and 1.2 files and validate every module.json
make lint

# Scope checks to a single module or pipeline while iterating
make lint_sprocket VERSION=1.2 TYPE=modules NAME=pb-fq2bam
make lint_miniwdl VERSION=1.1 TYPE=pipelines NAME=pb-fq2bam
make lint_womtool VERSION=1.1 TYPE=modules NAME=pb-fq2bam
make lint_module_json VERSION=all TYPE=modules NAME=pb-fq2bam
```

### Testing

- **CPU helper modules**: Run with `make run_sprocket VERSION=1.1 TYPE=modules NAME=samtools-faidx TARGET=ci`.
- **GPU modules & pipelines**: Run on a GPU-equipped machine with `TARGET=hpc`, e.g.:
  ```bash
  make run_sprocket VERSION=1.2 TYPE=pipelines NAME=pb-fq2bam TARGET=hpc
  ```

### Commits

Please use [semantic commit messages](https://gist.github.com/joshbuchea/6f47e86d2510bce28f8e7f42ae84c716) (e.g., `feat:`, `fix:`, `docs:`, `chore:`).
