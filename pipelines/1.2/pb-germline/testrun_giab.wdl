## Large-scale GIAB GRCh38 + HG001 (NA12878) GPU test workflow for the
## pb-germline WDL 1.2 pipeline using the public AWS S3 `giab` bucket or
## pre-staged local reference / index / FASTQ inputs.

version 1.2

import "../giab-stage-data/giab-stage-data.wdl" as giab_stage
import "./pb-germline.wdl" as pb_germline_pipeline

workflow pb_germline_giab_test {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Large-scale GIAB GRCh38 + HG001 (NA12878) test workflow for the pb-germline WDL 1.2 pipeline. Accepts optional pre-staged local reference, index (directory, files, or tarball), and FASTQ inputs at runtime, downloads missing inputs from the public AWS S3 giab bucket, and automatically builds missing .fai and BWA indices from the reference FASTA."
    outputs: {
      bam: "Aligned GRCh38 BAM file for GIAB HG001 produced by pb-germline.",
      bai: "Index file (.bai) for the aligned HG001 BAM.",
      vcf: "Germline variant calls (VCF or gVCF) for GIAB HG001.",
      duplicate_metrics_file: "Duplicate marking metrics file produced by pb-germline.",
      qc_metrics_dir: "QC metrics directory produced by pb-germline.",
      built_fasta_fai: "FASTA index (.fai) generated automatically when reference_fasta_fai was omitted.",
      built_bwa_index_tar: "BWA index tarball generated automatically when no pre-built BWA index was provided.",
      validation_report: "Summary report validating BAM integrity, alignment statistics, and VCF variant count."
    }
  }

  parameter_meta {
    reference_fasta: "Optional pre-staged local GRCh38 reference FASTA file; downloaded from AWS S3 giab bucket if omitted."
    reference_fasta_fai: "Optional pre-staged local GRCh38 FASTA index (.fai); automatically built from reference_fasta if omitted."
    bwa_index_tar: "Optional pre-staged BWA index tarball; automatically built from reference_fasta if no pre-built BWA index is provided."
    bwa_index_files: "Optional array of pre-staged local BWA index files (.amb, .ann, .bwt, .pac, .sa); takes precedence over bwa_index_tar."
    bwa_index_dir: "Optional directory containing pre-staged local BWA index files (.amb, .ann, .bwt, .pac, .sa); takes precedence over bwa_index_files and bwa_index_tar."
    reads: "Optional array of pre-staged local interleaved paired-end HG001 FASTQ files; downloaded from AWS S3 giab bucket if omitted."
    reference_url: "HTTPS URL to the GIAB GRCh38 reference FASTA in AWS S3 giab bucket."
    reference_filename: "Output filename for the uncompressed GRCh38 reference FASTA when downloaded."
    hg001_base_url: "Base HTTPS URL for the GIAB HG001 Sample_U0a directory in AWS S3 giab bucket."
    hg001_num_lanes: "Number of HG001 sequencing lanes to download when reads is omitted (1 or 2, default: 1)."
    hg001_shards_per_lane: "Number of paired-end shards per HG001 lane to download when reads is omitted (1 to 5, default: 5)."
    output_prefix: "Prefix for output filenames (default: giab_hg001_grch38_germline)."
    qc_metrics: "Set to true to run pbrun collectmultiplemetrics on the output BAM (default: true)."
    duplicate_metrics: "Set to true to output duplicate marking metrics (default: true)."
    gvcf: "Set to true to generate gVCF output (.g.vcf.gz) instead of VCF (.vcf.gz) (default: false)."
    cpu_cores: "Number of CPU cores allocated for Parabricks germline execution (default: 32)."
    memory_gb: "Memory in GB allocated for Parabricks germline execution (default: 128)."
    num_gpus: "Number of GPUs to use for Parabricks germline execution (default: 2)."
    bwa_index_cpu_cores: "Number of CPU cores allocated for conditional BWA index generation (default: 16)."
    bwa_index_memory_gb: "Memory in GB allocated for conditional BWA index generation (default: 32)."
    download_cpu_cores: "Number of CPU cores allocated for each S3 download task (default: 2)."
    download_memory_gb: "Memory in GB allocated for each S3 download task (default: 4)."
  }

  input {
    File? reference_fasta
    File? reference_fasta_fai
    File? bwa_index_tar
    Array[File]? bwa_index_files
    Directory? bwa_index_dir
    Array[File]? reads
    String reference_url = "https://giab.s3.amazonaws.com/release/references/GRCh38/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.gz"
    String reference_filename = "GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta"
    String hg001_base_url = "https://giab.s3.amazonaws.com/data/NA12878/NIST_NA12878_HG001_HiSeq_300x/131219_D00360_005_BH814YADXX/Project_RM8398/Sample_U0a"
    Int hg001_num_lanes = 1
    Int hg001_shards_per_lane = 5
    String output_prefix = "giab_hg001_grch38_germline"
    Boolean qc_metrics = true
    Boolean duplicate_metrics = true
    Boolean gvcf = false
    Int cpu_cores = 32
    Int memory_gb = 128
    Int num_gpus = 2
    Int bwa_index_cpu_cores = 16
    Int bwa_index_memory_gb = 32
    Int download_cpu_cores = 2
    Int download_memory_gb = 4
  }

  if (!defined(reference_fasta)) {
    call giab_stage.download_reference {
      reference_url = reference_url,
      reference_filename = reference_filename,
      cpu_cores = download_cpu_cores,
      memory_gb = download_memory_gb
    }
  }

  File resolved_reference_fasta = select_first([reference_fasta, download_reference.reference_fasta])

  Array[File] provided_reads = select_first([reads, []])
  Boolean has_provided_reads = length(provided_reads) > 0

  Array[String] hg001_all_lanes = ["L001", "L002"]
  Array[String] hg001_all_shards = ["001", "002", "003", "004", "005"]
  Array[Pair[Int, Int]] hg001_lane_shards = cross(range(hg001_num_lanes), range(hg001_shards_per_lane))

  if (!has_provided_reads) {
    scatter (ls in hg001_lane_shards) {
      call giab_stage.download_fastq_pair as download_hg001_pair {
        r1_url = "~{hg001_base_url}/U0a_CGATGT_~{hg001_all_lanes[ls.left]}_R1_~{hg001_all_shards[ls.right]}.fastq.gz",
        r2_url = "~{hg001_base_url}/U0a_CGATGT_~{hg001_all_lanes[ls.left]}_R2_~{hg001_all_shards[ls.right]}.fastq.gz",
        cpu_cores = download_cpu_cores,
        memory_gb = download_memory_gb
      }
    }
    Array[File] downloaded_reads = flatten(download_hg001_pair.pair_reads)
  }

  Array[File] resolved_reads = select_first([downloaded_reads, provided_reads])

  call pb_germline_pipeline.pb_germline {
    reads = resolved_reads,
    reference_fasta = resolved_reference_fasta,
    reference_fasta_fai = reference_fasta_fai,
    bwa_index_tar = bwa_index_tar,
    bwa_index_files = bwa_index_files,
    bwa_index_dir = bwa_index_dir,
    qc_metrics = qc_metrics,
    duplicate_metrics = duplicate_metrics,
    gvcf = gvcf,
    output_prefix = output_prefix,
    cpu_cores = cpu_cores,
    memory_gb = memory_gb,
    num_gpus = num_gpus,
    bwa_index_cpu_cores = bwa_index_cpu_cores,
    bwa_index_memory_gb = bwa_index_memory_gb
  }

  call validate_giab_germline_outputs {
    bam_file = pb_germline.bam,
    bai_file = pb_germline.bai,
    vcf_file = pb_germline.vcf,
    duplicate_metrics_file = pb_germline.duplicate_metrics_file,
    qc_metrics_dir = pb_germline.qc_metrics_dir
  }

  output {
    File bam = pb_germline.bam
    File bai = pb_germline.bai
    File vcf = pb_germline.vcf
    File? duplicate_metrics_file = pb_germline.duplicate_metrics_file
    Directory? qc_metrics_dir = pb_germline.qc_metrics_dir
    File? built_fasta_fai = pb_germline.built_fasta_fai
    File? built_bwa_index_tar = pb_germline.built_bwa_index_tar
    File validation_report = validate_giab_germline_outputs.report
  }
}

task validate_giab_germline_outputs {
  meta {
    description: "Validates GIAB HG001 GRCh38 germline BAM integrity, alignment statistics, and non-empty VCF variant calls."
    outputs: {
      report: "Validation report summarizing file sizes, samtools flagstat output, and VCF variant count."
    }
  }

  parameter_meta {
    bam_file: "Aligned GRCh38 BAM file to validate."
    bai_file: "BAM index (.bai) file to validate."
    vcf_file: "Output germline VCF (.vcf.gz or .g.vcf.gz) file to validate."
    duplicate_metrics_file: "Optional duplicate metrics file to validate."
    qc_metrics_dir: "Optional QC metrics directory to validate."
  }

  input {
    File bam_file
    File bai_file
    File vcf_file
    File? duplicate_metrics_file
    Directory? qc_metrics_dir
  }

  command <<<
    set -eo pipefail

    dup_metrics="~{select_first([duplicate_metrics_file, ''])}"
    qc_dir="~{qc_metrics_dir}"

    samtools quickcheck "~{bam_file}"
    variant_count="$(gzip -dc "~{vcf_file}" | grep -vc '^#' || true)"
    if [[ "${variant_count}" -le 0 ]]; then
      echo "ERROR: Germline VCF contains 0 variant records." >&2
      exit 1
    fi

    {
      echo "=== GIAB HG001 GRCh38 pb-germline (WDL 1.2) Validation Report ==="
      test -s "~{bam_file}" && echo "OK: bam_file ($(stat -c%s "~{bam_file}") bytes)"
      test -s "~{bai_file}" && echo "OK: bai_file ($(stat -c%s "~{bai_file}") bytes)"
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes, ${variant_count} variant records)"
      if [[ -n "${dup_metrics}" ]]; then
        test -s "${dup_metrics}" && echo "OK: duplicate_metrics_file ($(stat -c%s "${dup_metrics}") bytes)"
      fi
      if [[ -n "${qc_dir}" ]]; then
        test -d "${qc_dir}" && echo "OK: qc_metrics_dir exists"
      fi
      echo ""
      echo "--- samtools flagstat ---"
      samtools flagstat -@ 4 "~{bam_file}"
      echo "Overall Status: PASSED"
    } > validation_report.txt

    cat validation_report.txt
  >>>

  output {
    File report = "validation_report.txt"
  }

  requirements {
    container: "getwilds/samtools:1.19"
    cpu: 4
    memory: "4 GB"
  }
}
