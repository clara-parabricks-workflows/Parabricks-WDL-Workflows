# pb-pangenome-germline (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for GPU-accelerated end-to-end pangenome germline variant calling (`vg giraffe` + `Pangenome-aware DeepVariant`) using `pbrun pangenome_germline`.

## Overview

This module wraps [`pbrun pangenome_germline`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/pangenome_germline.html) from NVIDIA Clara Parabricks v4.8.0. It aligns paired-end or single-ended FASTQ reads to a pangenome graph using Giraffe (`.gbz`, `.min`, `.dist`, `.zipcodes`, and `--ref-paths`) and calls germline variants using Pangenome-aware DeepVariant against the graph-extracted reference FASTA.

## Module Structure

- **WDL file**: `pb-pangenome-germline.wdl` (WDL 1.1)
- **Tasks**: `pangenome_germline`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_pangenome_germline_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `pangenome_germline`

Runs `pbrun pangenome_germline` on FASTQ reads with pangenome graph and Giraffe index files.

**Inputs:**
- `reads` (`Array[File]`): FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)
- `gbz_file` (`File`): Pangenome graph file in GBZ format (`--gbz-name`)
- `min_file` (`File`): Minimizer index file (`--minimizer-name`)
- `dist_file` (`File`): Distance index file (`--dist-name`)
- `zipcodes_file` (`File`): Zipcodes index file (`--zipcodes-name`, required in v4.8.0)
- `ref_paths` (`File`): Ordered list of reference paths in the graph (`--ref-paths`, required in v4.8.0)
- `reference_fasta` (`File`): Reference genome FASTA extracted from the pangenome graph (`--ref`)
- `reference_fasta_fai` (`File`): Reference genome FASTA index (`.fai`) file
- `interval_file` (`Array[File]?`): Optional BED interval files restricting variant calling regions
- `single_ended` (`Boolean`, default `false`): Whether input reads are single-ended
- `run_ref_verification` (`Boolean`, default `false`): Enable pre-flight reference vs graph verification (`--run-ref-verification`)
- `sbx` (`Boolean`, default `false`): Enable Roche SBX mode (`--sbx`)
- `output_prefix` (`String`): Prefix for output filenames
- `output_fmt` (`String`, default `"bam"`): Output alignment format (`"bam"` or `"cram"`)
- `gvcf` (`Boolean`, default `false`): Emit gVCF (`.g.vcf.gz`) instead of VCF (`.vcf.gz`) via `--out-variants` extension
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun pangenome_germline`
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU runtime
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `bam` (`File`): Aligned, coordinate-sorted, duplicate-marked BAM or CRAM file
- `bai` (`File`): Index file (`.bai` or `.crai`)
- `vcf` (`File`): Output germline VCF (`.vcf.gz`) or gVCF (`.g.vcf.gz`) file

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-pangenome-germline/pb-pangenome-germline.wdl" as pb_pangenome_germline

workflow my_workflow {
  input {
    Array[File] reads
    File gbz_file
    File min_file
    File dist_file
    File zipcodes_file
    File ref_paths
    File reference_fasta
    File reference_fasta_fai
    String sample_name
  }

  call pb_pangenome_germline.pangenome_germline {
    input:
      reads = reads,
      gbz_file = gbz_file,
      min_file = min_file,
      dist_file = dist_file,
      zipcodes_file = zipcodes_file,
      ref_paths = ref_paths,
      reference_fasta = reference_fasta,
      reference_fasta_fai = reference_fasta_fai,
      output_prefix = sample_name
  }

  output {
    File bam = pangenome_germline.bam
    File bai = pangenome_germline.bai
    File vcf = pangenome_germline.vcf
  }
}
```

## Testing

Run the HPC GPU test workflow (providing pangenome index files and graph-extracted FASTA):

```bash
sprocket run testrun_hpc.wdl \
  gbz_file=/path/to/graph.gbz \
  min_file=/path/to/graph.min \
  dist_file=/path/to/graph.dist \
  zipcodes_file=/path/to/graph.zipcodes \
  ref_paths=/path/to/graph.paths.sub \
  reference_fasta=/path/to/graph.fa \
  reference_fasta_fai=/path/to/graph.fa.fai
```

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
