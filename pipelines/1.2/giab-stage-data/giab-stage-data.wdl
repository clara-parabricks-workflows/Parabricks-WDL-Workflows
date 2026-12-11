## WDL 1.2 workflow to stage Genome in a Bottle (GIAB) GRCh38 reference and
## HG001 / HG008 sequencing data from the public AWS S3 `giab` bucket to local
## disk, conditionally building missing FASTA (.fai) and BWA reference indices.

version 1.2

import "../../../modules/1.2/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow giab_stage_data {
  meta {
    authors: [
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Stages Genome in a Bottle (GIAB) GRCh38 reference FASTA and HG001 (germline) / HG008 (somatic tumor-normal) paired-end FASTQ files from the public AWS S3 giab bucket to local disk, conditionally building samtools FASTA (.fai) and BWA index files if pre-built indices are not supplied."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.2/giab-stage-data/giab-stage-data.wdl"
    outputs: {
      reference_fasta: "Staged or pre-existing uncompressed GRCh38 reference FASTA file.",
      reference_fasta_fai: "Staged or newly built FASTA index (.fai) file.",
      bwa_index_files: "Optional array of pre-existing or newly built BWA index files (.amb, .ann, .bwt, .pac, .sa).",
      bwa_index_dir: "Optional directory containing pre-existing or newly built BWA index files (.amb, .ann, .bwt, .pac, .sa).",
      hg001_reads: "Optional array of interleaved paired-end HG001 (NA12878) FASTQ files staged from AWS S3 giab.",
      hg008_tumor_reads: "Optional array of interleaved paired-end HG008-T tumor FASTQ files staged from AWS S3 giab.",
      hg008_normal_reads: "Optional array of interleaved paired-end HG008-N-D matched normal FASTQ files staged from AWS S3 giab."
    }
  }

  parameter_meta {
    reference_url: "HTTPS URL to the GIAB GRCh38 reference FASTA (.fasta or .fasta.gz) in AWS S3 giab bucket."
    reference_filename: "Output filename for the uncompressed reference FASTA file."
    existing_reference_fasta: "Optional local reference FASTA file; skips downloading the reference from AWS S3 when provided."
    existing_reference_fasta_fai: "Optional local FASTA index (.fai) file; skips running samtools faidx when provided."
    existing_bwa_index_files: "Optional array of pre-built local BWA index files (.amb, .ann, .bwt, .pac, .sa); skips running bwa index when provided."
    existing_bwa_index_dir: "Optional directory containing pre-built local BWA index files (.amb, .ann, .bwt, .pac, .sa); skips running bwa index when provided."
    build_bwa_index: "Set to true to build BWA index files from the reference FASTA when no existing BWA index is provided (default: true)."
    stage_hg001: "Set to true to download GIAB HG001 (NA12878) paired-end FASTQ files from AWS S3 giab (default: true)."
    hg001_base_url: "Base HTTPS URL for the GIAB HG001 Sample_U0a directory in AWS S3 giab bucket."
    hg001_num_lanes: "Number of HG001 sequencing lanes to stage (1 or 2; ~4.8 GB compressed per lane with all 5 shards, default: 1)."
    hg001_shards_per_lane: "Number of paired-end FASTQ shards per HG001 lane to stage (1 to 5, default: 5)."
    stage_hg008: "Set to true to download GIAB HG008 somatic tumor (HG008-T) and matched normal (HG008-N-D) paired-end FASTQ files from AWS S3 giab (default: true)."
    hg008_base_url: "Base HTTPS URL for the GIAB HG008 NYGC Illumina WGS directory in AWS S3 giab bucket."
    hg008_tumor_lanes: "Number of HG008-T tumor lanes to stage (1 to 4; ~18.5 GB compressed per lane, default: 1)."
    hg008_normal_lanes: "Number of HG008-N-D matched normal lanes to stage (1 to 4; ~13.9 GB compressed per lane, default: 1)."
    bwa_index_cpu_cores: "Number of CPU cores allocated for conditional BWA index generation (default: 8)."
    bwa_index_memory_gb: "Memory in GB allocated for conditional BWA index generation (default: 32)."
    faidx_cpu_cores: "Number of CPU cores allocated for conditional samtools faidx indexing (default: 2)."
    faidx_memory_gb: "Memory in GB allocated for conditional samtools faidx indexing (default: 4)."
    download_cpu_cores: "Number of CPU cores allocated for each S3 download task (default: 2)."
    download_memory_gb: "Memory in GB allocated for each S3 download task (default: 4)."
    bwa_docker_image: "Container image URI providing bwa for local BWA index generation (default: getwilds/bwa:0.7.17)."
    download_docker_image: "Container image URI providing wget and gzip for staging files from S3 (default: getwilds/samtools:1.19)."
  }

  input {
    String reference_url = "https://giab.s3.amazonaws.com/release/references/GRCh38/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.gz"
    String reference_filename = "GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta"
    File? existing_reference_fasta
    File? existing_reference_fasta_fai
    Array[File]? existing_bwa_index_files
    Directory? existing_bwa_index_dir
    Boolean build_bwa_index = true
    Boolean stage_hg001 = true
    String hg001_base_url = "https://giab.s3.amazonaws.com/data/NA12878/NIST_NA12878_HG001_HiSeq_300x/131219_D00360_005_BH814YADXX/Project_RM8398/Sample_U0a"
    Int hg001_num_lanes = 1
    Int hg001_shards_per_lane = 5
    Boolean stage_hg008 = true
    String hg008_base_url = "https://giab.s3.amazonaws.com/data_somatic/HG008/Liss_lab/NYGC_Illumina-WGS_20231023"
    Int hg008_tumor_lanes = 1
    Int hg008_normal_lanes = 1
    Int bwa_index_cpu_cores = 8
    Int bwa_index_memory_gb = 32
    Int faidx_cpu_cores = 2
    Int faidx_memory_gb = 4
    Int download_cpu_cores = 2
    Int download_memory_gb = 4
    String bwa_docker_image = "getwilds/bwa:0.7.17"
    String download_docker_image = "getwilds/samtools:1.19"
  }

  Array[File] existing_bwa_list = select_first([existing_bwa_index_files, []])
  Boolean has_existing_bwa_index = defined(existing_bwa_index_dir) || length(existing_bwa_list) > 0

  if (!defined(existing_reference_fasta)) {
    call download_reference {
      reference_url = reference_url,
      reference_filename = reference_filename,
      cpu_cores = download_cpu_cores,
      memory_gb = download_memory_gb,
      docker_image = download_docker_image
    }
  }

  File resolved_reference_fasta = select_first([existing_reference_fasta, download_reference.reference_fasta])

  if (!defined(existing_reference_fasta_fai)) {
    call samtools_faidx_mod.samtools_faidx {
      reference_fasta = resolved_reference_fasta,
      cpu_cores = faidx_cpu_cores,
      memory_gb = faidx_memory_gb
    }
  }

  File resolved_reference_fasta_fai = select_first([existing_reference_fasta_fai, samtools_faidx.fasta_fai])

  if (build_bwa_index && !has_existing_bwa_index) {
    call bwa_index_local {
      reference_fasta = resolved_reference_fasta,
      cpu_cores = bwa_index_cpu_cores,
      memory_gb = bwa_index_memory_gb,
      docker_image = bwa_docker_image
    }
  }

  Array[String] hg001_all_lanes = ["L001", "L002"]
  Array[String] hg001_all_shards = ["001", "002", "003", "004", "005"]
  Array[Pair[Int, Int]] hg001_lane_shards = cross(range(hg001_num_lanes), range(hg001_shards_per_lane))

  if (stage_hg001) {
    scatter (ls in hg001_lane_shards) {
      call download_fastq_pair as download_hg001_pair {
        r1_url = "~{hg001_base_url}/U0a_CGATGT_~{hg001_all_lanes[ls.left]}_R1_~{hg001_all_shards[ls.right]}.fastq.gz",
        r2_url = "~{hg001_base_url}/U0a_CGATGT_~{hg001_all_lanes[ls.left]}_R2_~{hg001_all_shards[ls.right]}.fastq.gz",
        cpu_cores = download_cpu_cores,
        memory_gb = download_memory_gb,
        docker_image = download_docker_image
      }
    }
    Array[File] staged_hg001_reads = flatten(download_hg001_pair.pair_reads)
  }

  Array[String] hg008_all_lanes = ["L001", "L002", "L003", "L004"]

  if (stage_hg008) {
    scatter (t_idx in range(hg008_tumor_lanes)) {
      call download_fastq_pair as download_hg008_tumor_pair {
        r1_url = "~{hg008_base_url}/HG008-T_TTCCTGTT-AAGATACT_HJVY2DSX7_~{hg008_all_lanes[t_idx]}_001.R1.fastq.gz",
        r2_url = "~{hg008_base_url}/HG008-T_TTCCTGTT-AAGATACT_HJVY2DSX7_~{hg008_all_lanes[t_idx]}_001.R2.fastq.gz",
        cpu_cores = download_cpu_cores,
        memory_gb = download_memory_gb,
        docker_image = download_docker_image
      }
    }
    Array[File] staged_hg008_tumor_reads = flatten(download_hg008_tumor_pair.pair_reads)

    scatter (n_idx in range(hg008_normal_lanes)) {
      call download_fastq_pair as download_hg008_normal_pair {
        r1_url = "~{hg008_base_url}/HG008-N-D_CGGACAAC-AATCCGGA_H5M33DSXC_~{hg008_all_lanes[n_idx]}_001.R1.fastq.gz",
        r2_url = "~{hg008_base_url}/HG008-N-D_CGGACAAC-AATCCGGA_H5M33DSXC_~{hg008_all_lanes[n_idx]}_001.R2.fastq.gz",
        cpu_cores = download_cpu_cores,
        memory_gb = download_memory_gb,
        docker_image = download_docker_image
      }
    }
    Array[File] staged_hg008_normal_reads = flatten(download_hg008_normal_pair.pair_reads)
  }

  output {
    File reference_fasta = resolved_reference_fasta
    File reference_fasta_fai = resolved_reference_fasta_fai
    Array[File]? bwa_index_files = if length(existing_bwa_list) > 0 then existing_bwa_index_files else bwa_index_local.bwa_index_files
    Directory? bwa_index_dir = if defined(existing_bwa_index_dir) then existing_bwa_index_dir else bwa_index_local.bwa_index_dir
    Array[File]? hg001_reads = staged_hg001_reads
    Array[File]? hg008_tumor_reads = staged_hg008_tumor_reads
    Array[File]? hg008_normal_reads = staged_hg008_normal_reads
  }
}

task download_reference {
  meta {
    description: "Downloads a reference FASTA file from AWS S3 (or any HTTPS URL) and decompresses it if gzip-compressed."
    outputs: {
      reference_fasta: "Uncompressed reference genome FASTA file."
    }
  }

  parameter_meta {
    reference_url: "HTTPS URL to the reference FASTA (.fasta, .fa, .fasta.gz, or .fa.gz)."
    reference_filename: "Output filename for the uncompressed reference FASTA file."
    cpu_cores: "Number of CPU cores allocated for the task (default: 2)."
    memory_gb: "Memory in GB allocated for the task (default: 4)."
    docker_image: "Container image URI providing wget and gzip (default: getwilds/samtools:1.19)."
  }

  input {
    String reference_url
    String reference_filename
    Int cpu_cores = 2
    Int memory_gb = 4
    String docker_image = "getwilds/samtools:1.19"
  }

  command <<<
    set -eo pipefail

    case "~{reference_url}" in
      *.gz|*.bgz)
        wget -q --no-check-certificate -O "~{reference_filename}.gz" "~{reference_url}"
        gzip -dc "~{reference_filename}.gz" > "~{reference_filename}"
        rm -f "~{reference_filename}.gz"
        ;;
      *)
        wget -q --no-check-certificate -O "~{reference_filename}" "~{reference_url}"
        ;;
    esac

    test -s "~{reference_filename}"
  >>>

  output {
    File reference_fasta = reference_filename
  }

  requirements {
    container: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
  }
}

task download_fastq_pair {
  meta {
    description: "Downloads a matched R1/R2 paired-end FASTQ pair from AWS S3 (or any HTTPS URL) preserving exact [R1, R2] ordering."
    outputs: {
      r1_fastq: "Downloaded R1 FASTQ file.",
      r2_fastq: "Downloaded R2 FASTQ file.",
      pair_reads: "Two-element array [r1_fastq, r2_fastq] ready to flatten into an interleaved paired-end reads list."
    }
  }

  parameter_meta {
    r1_url: "HTTPS URL to the R1 FASTQ file."
    r2_url: "HTTPS URL to the R2 FASTQ file."
    cpu_cores: "Number of CPU cores allocated for the task (default: 2)."
    memory_gb: "Memory in GB allocated for the task (default: 4)."
    docker_image: "Container image URI providing wget (default: getwilds/samtools:1.19)."
  }

  input {
    String r1_url
    String r2_url
    Int cpu_cores = 2
    Int memory_gb = 4
    String docker_image = "getwilds/samtools:1.19"
  }

  String r1_name = basename(r1_url)
  String r2_name = basename(r2_url)

  command <<<
    set -eo pipefail

    wget -q --no-check-certificate -O "~{r1_name}" "~{r1_url}"
    wget -q --no-check-certificate -O "~{r2_name}" "~{r2_url}"

    test -s "~{r1_name}"
    test -s "~{r2_name}"
  >>>

  output {
    File r1_fastq = r1_name
    File r2_fastq = r2_name
    Array[File] pair_reads = [r1_name, r2_name]
  }

  requirements {
    container: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
  }
}

task bwa_index_local {
  meta {
    description: "Builds local BWA index files (.amb, .ann, .bwt, .pac, .sa) directly from a reference FASTA without tarball packaging overhead."
    outputs: {
      bwa_index_files: "Array of the five BWA index files (.amb, .ann, .bwt, .pac, .sa).",
      bwa_index_dir: "Directory containing the five BWA index files (.amb, .ann, .bwt, .pac, .sa)."
    }
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file to index."
    cpu_cores: "Number of CPU cores allocated for the task (default: 8)."
    memory_gb: "Memory in GB allocated for the task (default: 32)."
    docker_image: "Container image URI providing bwa (default: getwilds/bwa:0.7.17)."
  }

  input {
    File reference_fasta
    Int cpu_cores = 8
    Int memory_gb = 32
    String docker_image = "getwilds/bwa:0.7.17"
  }

  String ref_name = basename(reference_fasta)

  command <<<
    set -eo pipefail

    mkdir -p bwa_index
    ln -sf "~{reference_fasta}" "bwa_index/~{ref_name}"
    bwa index "bwa_index/~{ref_name}"
    rm -f "bwa_index/~{ref_name}"
  >>>

  output {
    Array[File] bwa_index_files = [
      "bwa_index/~{ref_name}.amb",
      "bwa_index/~{ref_name}.ann",
      "bwa_index/~{ref_name}.bwt",
      "bwa_index/~{ref_name}.pac",
      "bwa_index/~{ref_name}.sa"
    ]
    Directory bwa_index_dir = "bwa_index"
  }

  requirements {
    container: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
  }
}
