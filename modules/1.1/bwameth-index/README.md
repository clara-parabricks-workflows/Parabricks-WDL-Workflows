# bwameth-index (WDL 1.1)

A local helper WDL 1.1 module for building `bwa-meth` bisulfite reference index files and packaging them as a `.tar.gz` archive matching the WILDS `ww-bwa` tarball convention.

## Overview

This module copies the input `reference_fasta` into a `bwameth_index/` working directory, runs `bwameth.py index`, and archives all generated index files (`.bwameth.c2t`, `.amb`, `.ann`, `.bwt`, `.pac`, `.sa`, and the reference FASTA) into `bwameth_index.tar.gz` for downstream use with NVIDIA Clara Parabricks `fq2bam_meth` workflows.

## Container Image

- Default: `josousa/bwa-meth:0.2.7`

## Tasks

### `bwameth_index`

Builds bwa-meth reference index files and packages them into `bwameth_index.tar.gz`.

#### Inputs

| Name | Type | Default | Description |
| --- | --- | --- | --- |
| `reference_fasta` | `File` | *(required)* | Reference genome FASTA file to index with `bwa-meth` |
| `extra_args` | `Array[String]?` | `None` | Optional additional arguments passed to `bwameth.py index` |
| `cpu_cores` | `Int` | `4` | Number of CPU cores allocated for the task |
| `memory_gb` | `Int` | `8` | Memory allocated for the task in GB |
| `docker_image` | `String` | `"josousa/bwa-meth:0.2.7"` | Container image URI providing `bwa-meth` |

#### Outputs

| Name | Type | Description |
| --- | --- | --- |
| `bwameth_index_tar` | `File` | Compressed tarball (`bwameth_index.tar.gz`) containing the reference FASTA and bwa-meth index files |

## Testing

This module includes a CPU-only demonstration workflow (`testrun.wdl`) that downloads a test reference region via WILDS `ww-testdata`, runs `bwameth_index`, and validates that all expected `.bwameth.c2t*` index files are present inside the output tarball:

```bash
sprocket run testrun.wdl
# or
miniwdl run testrun.wdl
```

## WDL Version Notes

- Written in **WDL 1.1** using a `runtime {}` block and explicit `input:` blocks in `call` statements for compatibility with Sprocket, miniWDL, and Cromwell.
- Outputs a compressed tarball (`File bwameth_index_tar`) matching the WILDS `ww-bwa` convention.
- See `modules/1.2/bwameth-index/` for the WDL 1.2 version using `requirements {}`.
