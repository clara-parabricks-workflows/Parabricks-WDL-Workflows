# giab-stage-data (WDL 1.2)

Stages Genome in a Bottle (GIAB) GRCh38 reference and paired-end sequencing data from the public AWS S3 `giab` bucket (`https://giab.s3.amazonaws.com/`) to local disk, and conditionally builds missing FASTA (`.fai`) and BWA reference index files (`.amb`, `.ann`, `.bwt`, `.pac`, `.sa`) plus a WDL 1.2 `Directory` output (`bwa_index_dir`).

## Datasets Staged from AWS S3 (`giab` bucket)

- **Reference (GRCh38)**: `release/references/GRCh38/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.gz` (~0.9 GB compressed, ~3.1 GB uncompressed; BWA index ~5.4 GB).
- **Germline (HG001 / NA12878)**: `data/NA12878/NIST_NA12878_HG001_HiSeq_300x/131219_D00360_005_BH814YADXX/Project_RM8398/Sample_U0a/` (`L001`–`L002`, 5 shard pairs per lane; ~4.8 GB per lane).
- **Somatic (HG008-T / HG008-N-D)**: `data_somatic/HG008/Liss_lab/NYGC_Illumina-WGS_20231023/` (`L001`–`L004`; ~18.5 GB per tumor lane, ~13.9 GB per normal lane).

## Usage

Stage the GRCh38 reference, build `.fai` and BWA index files, and download 1 lane each of HG001 and HG008:

```bash
sprocket run pipelines/1.2/giab-stage-data/giab-stage-data.wdl @pipelines/1.2/giab-stage-data/inputs.json
```

To stage only one dataset, set `giab_stage_data.stage_hg008=false` (germline only) or `giab_stage_data.stage_hg001=false` (somatic only). If you already have a local reference FASTA or indices on disk, pass `existing_reference_fasta`, `existing_reference_fasta_fai`, and/or `existing_bwa_index_dir` (`existing_bwa_index_files`) to skip redundant downloads and index builds.

Pass the paths written in `outputs.json` (`reference_fasta`, `reference_fasta_fai`, `bwa_index_dir` or `bwa_index_files`, and `hg001_reads` / `hg008_tumor_reads` / `hg008_normal_reads`) into [`pb-germline`](../pb-germline/README.md) or [`pb-somatic`](../pb-somatic/README.md) (or their `testrun_giab.wdl` workflows) to skip re-downloading and re-indexing.
