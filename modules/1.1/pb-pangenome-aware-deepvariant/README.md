# pb-pangenome-aware-deepvariant (WDL 1.1)

NVIDIA Clara Parabricks WDL 1.1 module for GPU-accelerated Pangenome-aware DeepVariant germline variant calling using `pbrun pangenome_aware_deepvariant`.

## Overview

This module wraps [`pbrun pangenome_aware_deepvariant`](https://docs.nvidia.com/clara/parabricks/v4.8.0/tool-reference/tools/pangenome_aware_deepvariant.html) from NVIDIA Clara Parabricks v4.8.0. It takes an aligned BAM/CRAM and index, linear reference FASTA and `.fai`, and a pangenome reference graph (`.gbz`), calling germline variants in `.vcf.gz` or `.g.vcf.gz` format.

## Module Structure

- **WDL file**: `pb-pangenome-aware-deepvariant.wdl` (WDL 1.1)
- **Tasks**: `pangenome_aware_deepvariant`
- **HPC test workflow**: `testrun_hpc.wdl` (`pb_pangenome_aware_deepvariant_example`)
- **Default container**: `nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1`

## Tasks

### `pangenome_aware_deepvariant`

Runs `pbrun pangenome_aware_deepvariant` on an aligned BAM/CRAM input with a pangenome GBZ graph.

**Inputs:**
- `in_bam` (`File`): Input aligned BAM or CRAM file
- `in_bai` (`File`): Index file (`.bai` or `.crai`) for `in_bam`
- `reference_fasta` (`File`): Reference genome FASTA file
- `reference_fasta_fai` (`File`): Reference genome FASTA index (`.fai`) file
- `pangenome_gbz` (`File`): Pangenome reference graph in GBZ format (`--pangenome`)
- `interval_file` (`Array[File]?`): Optional BED interval files restricting calling regions
- `pb_model_file` (`File?`): Optional custom Parabricks TensorRT model (`.eng`)
- `sbx` (`Boolean`, default `false`): Enable Roche SBX mode (`--sbx`)
- `output_prefix` (`String`): Prefix for output filenames
- `gvcf` (`Boolean`, default `false`): Emit gVCF (`.g.vcf.gz`) instead of VCF (`.vcf.gz`) via `--out-variants` extension
- `extra_args` (`Array[String]?`): Optional additional CLI flags passed to `pbrun pangenome_aware_deepvariant`
- `cpu_cores` (`Int`, default `8`): CPU cores allocated
- `memory_gb` (`Int`, default `32`): Memory allocated in GB
- `num_gpus` (`Int`, default `1`): Number of GPUs
- `gpu_enabled` (`Boolean`, default `true`): Enable GPU runtime
- `docker_image` (`String`, default `"nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"`): Container image URI

**Outputs:**
- `vcf` (`File`): Output germline VCF (`.vcf.gz`) or gVCF (`.g.vcf.gz`) file

## Usage

```wdl
version 1.1

import "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.1/pb-pangenome-aware-deepvariant/pb-pangenome-aware-deepvariant.wdl" as pb_pangenome_aware_deepvariant

workflow my_workflow {
  input {
    File in_bam
    File in_bai
    File reference_fasta
    File reference_fasta_fai
    File pangenome_gbz
    String sample_name
  }

  call pb_pangenome_aware_deepvariant.pangenome_aware_deepvariant {
    input:
      in_bam = in_bam,
      in_bai = in_bai,
      reference_fasta = reference_fasta,
      reference_fasta_fai = reference_fasta_fai,
      pangenome_gbz = pangenome_gbz,
      output_prefix = sample_name
  }

  output {
    File vcf = pangenome_aware_deepvariant.vcf
  }
}
```

## Testing

Run the HPC GPU test workflow (providing a GBZ pangenome graph):

```bash
sprocket run testrun_hpc.wdl pangenome_gbz=/path/to/pangenome.gbz
```

## License

Distributed under the Apache-2.0 License. See `LICENSE` for details. NVIDIA Clara Parabricks container usage is subject to the NVIDIA Parabricks EULA.
