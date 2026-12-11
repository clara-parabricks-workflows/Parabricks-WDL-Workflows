## Large-scale GIAB GRCh38 + HG008 (HG008-T tumor / HG008-N-D matched normal)
## GPU test workflow for the pb-somatic WDL 1.2 pipeline using the public AWS
## S3 `giab` bucket or pre-staged local reference / index / FASTQ inputs.

version 1.2

import "../giab-stage-data/giab-stage-data.wdl" as giab_stage
import "./pb-somatic.wdl" as pb_somatic_pipeline

workflow pb_somatic_giab_test {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "Large-scale GIAB GRCh38 + HG008 (tumor/matched normal) test workflow for the pb-somatic WDL 1.2 pipeline. Accepts optional pre-staged local reference, index (directory, files, or tarball), and FASTQ inputs at runtime, downloads missing inputs from the public AWS S3 giab bucket, and automatically builds missing .fai and BWA indices from the reference FASTA."
    outputs: {
      tumor_bam: "Aligned GRCh38 tumor BAM file for GIAB HG008-T produced by pb-somatic.",
      tumor_bai: "Index file (.bai) for the aligned HG008-T tumor BAM.",
      normal_bam: "Aligned GRCh38 matched normal BAM file for GIAB HG008-N-D produced by pb-somatic.",
      normal_bai: "Index file (.bai) for the aligned HG008-N-D normal BAM.",
      vcf: "Somatic Mutect2 variant calls (.vcf.gz) for GIAB HG008.",
      qc_metrics_dir: "QC metrics directory produced by pb-somatic.",
      built_fasta_fai: "FASTA index (.fai) generated automatically when reference_fasta_fai was omitted.",
      built_bwa_index_tar: "BWA index tarball generated automatically when no pre-built BWA index was provided.",
      validation_report: "Summary report validating tumor/normal BAM integrity, alignment statistics, and somatic VCF variant count."
    }
  }

  parameter_meta {
    reference_fasta: "Optional pre-staged local GRCh38 reference FASTA file; downloaded from AWS S3 giab bucket if omitted."
    reference_fasta_fai: "Optional pre-staged local GRCh38 FASTA index (.fai); automatically built from reference_fasta if omitted."
    bwa_index_tar: "Optional pre-staged BWA index tarball; automatically built from reference_fasta if no pre-built BWA index is provided."
    bwa_index_files: "Optional array of pre-staged local BWA index files (.amb, .ann, .bwt, .pac, .sa); takes precedence over bwa_index_tar."
    bwa_index_dir: "Optional directory containing pre-staged local BWA index files (.amb, .ann, .bwt, .pac, .sa); takes precedence over bwa_index_files and bwa_index_tar."
    tumor_reads: "Optional array of pre-staged local interleaved paired-end HG008-T tumor FASTQ files; downloaded from AWS S3 giab bucket if omitted."
    normal_reads: "Optional array of pre-staged local interleaved paired-end HG008-N-D normal FASTQ files; downloaded from AWS S3 giab bucket if omitted."
    reference_url: "HTTPS URL to the GIAB GRCh38 reference FASTA in AWS S3 giab bucket."
    reference_filename: "Output filename for the uncompressed GRCh38 reference FASTA when downloaded."
    hg008_base_url: "Base HTTPS URL for the GIAB HG008 NYGC Illumina WGS directory in AWS S3 giab bucket."
    hg008_tumor_lanes: "Number of HG008-T tumor lanes to download when tumor_reads is omitted (1 to 4, default: 1)."
    hg008_normal_lanes: "Number of HG008-N-D matched normal lanes to download when normal_reads is omitted (1 to 4, default: 1)."
    output_prefix: "Prefix for output filenames (default: giab_hg008_grch38_somatic)."
    qc_metrics: "Set to true to run pbrun collectmultiplemetrics on the output BAMs (default: true)."
    cpu_cores: "Number of CPU cores allocated for Parabricks somatic execution (default: 32)."
    memory_gb: "Memory in GB allocated for Parabricks somatic execution (default: 128)."
    num_gpus: "Number of GPUs to use for Parabricks somatic execution (default: 2)."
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
    Array[File]? tumor_reads
    Array[File]? normal_reads
    String reference_url = "https://giab.s3.amazonaws.com/release/references/GRCh38/GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta.gz"
    String reference_filename = "GCA_000001405.15_GRCh38_no_alt_analysis_set.fasta"
    String hg008_base_url = "https://giab.s3.amazonaws.com/data_somatic/HG008/Liss_lab/NYGC_Illumina-WGS_20231023"
    Int hg008_tumor_lanes = 1
    Int hg008_normal_lanes = 1
    String output_prefix = "giab_hg008_grch38_somatic"
    Boolean qc_metrics = true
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

  Array[String] hg008_all_lanes = ["L001", "L002", "L003", "L004"]

  Array[File] provided_tumor_reads = select_first([tumor_reads, []])
  Boolean has_provided_tumor_reads = length(provided_tumor_reads) > 0

  if (!has_provided_tumor_reads) {
    scatter (t_idx in range(hg008_tumor_lanes)) {
      call giab_stage.download_fastq_pair as download_hg008_tumor_pair {
        r1_url = "~{hg008_base_url}/HG008-T_TTCCTGTT-AAGATACT_HJVY2DSX7_~{hg008_all_lanes[t_idx]}_001.R1.fastq.gz",
        r2_url = "~{hg008_base_url}/HG008-T_TTCCTGTT-AAGATACT_HJVY2DSX7_~{hg008_all_lanes[t_idx]}_001.R2.fastq.gz",
        cpu_cores = download_cpu_cores,
        memory_gb = download_memory_gb
      }
    }
    Array[File] downloaded_tumor_reads = flatten(download_hg008_tumor_pair.pair_reads)
  }

  Array[File] resolved_tumor_reads = select_first([downloaded_tumor_reads, provided_tumor_reads])

  Array[File] provided_normal_reads = select_first([normal_reads, []])
  Boolean has_provided_normal_reads = length(provided_normal_reads) > 0

  if (!has_provided_normal_reads) {
    scatter (n_idx in range(hg008_normal_lanes)) {
      call giab_stage.download_fastq_pair as download_hg008_normal_pair {
        r1_url = "~{hg008_base_url}/HG008-N-D_CGGACAAC-AATCCGGA_H5M33DSXC_~{hg008_all_lanes[n_idx]}_001.R1.fastq.gz",
        r2_url = "~{hg008_base_url}/HG008-N-D_CGGACAAC-AATCCGGA_H5M33DSXC_~{hg008_all_lanes[n_idx]}_001.R2.fastq.gz",
        cpu_cores = download_cpu_cores,
        memory_gb = download_memory_gb
      }
    }
    Array[File] downloaded_normal_reads = flatten(download_hg008_normal_pair.pair_reads)
  }

  Array[File] resolved_normal_reads = select_first([downloaded_normal_reads, provided_normal_reads])

  call pb_somatic_pipeline.pb_somatic {
    tumor_reads = resolved_tumor_reads,
    normal_reads = resolved_normal_reads,
    reference_fasta = resolved_reference_fasta,
    reference_fasta_fai = reference_fasta_fai,
    bwa_index_tar = bwa_index_tar,
    bwa_index_files = bwa_index_files,
    bwa_index_dir = bwa_index_dir,
    qc_metrics = qc_metrics,
    output_prefix = output_prefix,
    cpu_cores = cpu_cores,
    memory_gb = memory_gb,
    num_gpus = num_gpus,
    bwa_index_cpu_cores = bwa_index_cpu_cores,
    bwa_index_memory_gb = bwa_index_memory_gb
  }

  call validate_giab_somatic_outputs {
    tumor_bam = pb_somatic.tumor_bam,
    tumor_bai = pb_somatic.tumor_bai,
    normal_bam = pb_somatic.normal_bam,
    normal_bai = pb_somatic.normal_bai,
    vcf_file = pb_somatic.vcf,
    qc_metrics_dir = pb_somatic.qc_metrics_dir
  }

  output {
    File tumor_bam = pb_somatic.tumor_bam
    File tumor_bai = pb_somatic.tumor_bai
    File? normal_bam = pb_somatic.normal_bam
    File? normal_bai = pb_somatic.normal_bai
    File vcf = pb_somatic.vcf
    Directory? qc_metrics_dir = pb_somatic.qc_metrics_dir
    File? built_fasta_fai = pb_somatic.built_fasta_fai
    File? built_bwa_index_tar = pb_somatic.built_bwa_index_tar
    File validation_report = validate_giab_somatic_outputs.report
  }
}

task validate_giab_somatic_outputs {
  meta {
    description: "Validates GIAB HG008 GRCh38 tumor/normal BAM integrity, alignment statistics, and non-empty somatic VCF variant calls."
    outputs: {
      report: "Validation report summarizing file sizes, samtools flagstat outputs, and somatic VCF variant count."
    }
  }

  parameter_meta {
    tumor_bam: "Aligned GRCh38 tumor BAM file to validate."
    tumor_bai: "Tumor BAM index (.bai) file to validate."
    normal_bam: "Optional aligned GRCh38 matched normal BAM file to validate."
    normal_bai: "Optional matched normal BAM index (.bai) file to validate."
    vcf_file: "Output somatic VCF (.vcf.gz) file to validate."
    qc_metrics_dir: "Optional QC metrics directory to validate."
  }

  input {
    File tumor_bam
    File tumor_bai
    File? normal_bam
    File? normal_bai
    File vcf_file
    Directory? qc_metrics_dir
  }

  command <<<
    set -eo pipefail

    norm_bam="~{select_first([normal_bam, ''])}"
    norm_bai="~{select_first([normal_bai, ''])}"
    qc_dir="~{qc_metrics_dir}"

    samtools quickcheck "~{tumor_bam}"
    if [[ -n "${norm_bam}" ]]; then
      samtools quickcheck "${norm_bam}"
    fi

    variant_count="$(gzip -dc "~{vcf_file}" | grep -vc '^#' || true)"
    if [[ "${variant_count}" -le 0 ]]; then
      echo "ERROR: Somatic VCF contains 0 variant records." >&2
      exit 1
    fi

    {
      echo "=== GIAB HG008 GRCh38 pb-somatic (WDL 1.2) Validation Report ==="
      test -s "~{tumor_bam}" && echo "OK: tumor_bam ($(stat -c%s "~{tumor_bam}") bytes)"
      test -s "~{tumor_bai}" && echo "OK: tumor_bai ($(stat -c%s "~{tumor_bai}") bytes)"
      if [[ -n "${norm_bam}" ]]; then
        test -s "${norm_bam}" && echo "OK: normal_bam ($(stat -c%s "${norm_bam}") bytes)"
      fi
      if [[ -n "${norm_bai}" ]]; then
        test -s "${norm_bai}" && echo "OK: normal_bai ($(stat -c%s "${norm_bai}") bytes)"
      fi
      test -s "~{vcf_file}" && echo "OK: vcf_file ($(stat -c%s "~{vcf_file}") bytes, ${variant_count} variant records)"
      if [[ -n "${qc_dir}" ]]; then
        test -d "${qc_dir}" && echo "OK: qc_metrics_dir exists"
      fi
      echo ""
      echo "--- tumor samtools flagstat ---"
      samtools flagstat -@ 4 "~{tumor_bam}"
      if [[ -n "${norm_bam}" ]]; then
        echo ""
        echo "--- normal samtools flagstat ---"
        samtools flagstat -@ 4 "${norm_bam}"
      fi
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
