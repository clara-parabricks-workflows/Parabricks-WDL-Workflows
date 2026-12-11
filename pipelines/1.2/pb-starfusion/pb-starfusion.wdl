version 1.2

import "https://raw.githubusercontent.com/getwilds/wilds-wdl-library/refs/heads/main/modules/ww-star/ww-star.wdl" as ww_star
import "../../../modules/1.2/pb-rna-fq2bam/pb-rna-fq2bam.wdl" as pb_rna_fq2bam_mod
import "../../../modules/1.2/pb-starfusion/pb-starfusion.wdl" as pb_starfusion_mod
import "../../../modules/1.2/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod
import "../../../modules/1.2/starfusion-build/starfusion-build.wdl" as starfusion_build_mod

workflow pb_starfusion {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "End-to-end RNA-Seq fusion transcript detection pipeline using NVIDIA Clara Parabricks rna_fq2bam and starfusion with conditional FASTA, STAR, and CTAT genome library indexing"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.2/pb-starfusion/pb-starfusion.wdl"
    outputs: {
      bam: "Aligned and coordinate-sorted RNA-Seq BAM or CRAM file produced by rna_fq2bam",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file",
      duplicate_metrics_file: "Duplicate marking metrics file if duplicate_metrics is enabled",
      chimeric_junction: "Chimeric junction file (Chimeric.out.junction) fed into starfusion",
      qc_metrics_dir: "Directory containing QC metrics if qc_metrics is enabled",
      out_dir: "Directory containing STAR-Fusion output files and candidate fusion predictions",
      built_fasta_fai: "FASTA index (.fai) file generated when reference_fasta_fai was omitted",
      built_star_index_tar: "STAR genome index tarball generated when no pre-built STAR index (star_genome_lib_dir, star_index_files, or star_index_tar) was provided",
      built_starfusion_genome_lib_dir: "CTAT/STAR-Fusion genome library directory generated when neither starfusion_genome_lib_dir nor starfusion_genome_lib_tar was provided"
    }
  }

  parameter_meta {
    reads: "Input RNA-Seq FASTQ files (pairs of R1/R2 files for paired-end, or individual files when single_ended is true)"
    reference_fasta: "Reference genome FASTA file"
    reference_fasta_fai: "Optional pre-built FASTA index (.fai) file; generated automatically via samtools faidx if omitted"
    reference_gtf: "Optional reference gene annotation GTF file (required when building STAR index or CTAT genome library)"
    star_index_tar: "Optional pre-built STAR genome index tarball; built automatically via WILDS ww-star if no pre-built STAR index is provided"
    star_index_files: "Optional array of pre-built local STAR genome index files; avoids tarball extraction and takes precedence over star_index_tar"
    star_genome_lib_dir: "Optional pre-built native STAR genome index directory; takes precedence over star_index_files and star_index_tar"
    starfusion_genome_lib_dir: "Optional pre-built CTAT/STAR-Fusion genome library directory; takes precedence over starfusion_genome_lib_tar"
    starfusion_genome_lib_tar: "Optional pre-built CTAT/STAR-Fusion genome library tarball; built automatically via starfusion_build if neither starfusion_genome_lib_dir nor starfusion_genome_lib_tar is provided"
    fusion_annot_lib: "Optional CTAT fusion annotation library file (required when building CTAT genome library)"
    annot_filter_rule: "Optional STAR-Fusion annotation filter rule file (required when building CTAT genome library)"
    pfam_db: "Pfam database name or path passed to prep_genome_lib.pl --pfam_db when building CTAT genome library"
    dfam_db: "Dfam database name or path passed to prep_genome_lib.pl --dfam_db when building CTAT genome library"
    output_prefix: "Prefix for output filenames and directories"
    output_fmt: "Output alignment format ('bam' or 'cram')"
    single_ended: "Whether input reads are single-ended (uses --in-se-fq instead of --in-fq)"
    qc_metrics: "Whether to generate QC metrics via --out-qc-metrics-dir"
    duplicate_metrics: "Whether to output duplicate metrics via --out-duplicate-metrics"
    read_files_command: "Optional decompression command passed to --read-files-command (default: 'zcat')"
    rna_fq2bam_extra_args: "Additional arguments passed to pbrun rna_fq2bam (defaults enable chimeric junction output)"
    starfusion_extra_args: "Optional additional command-line arguments passed to pbrun starfusion"
    sjdb_overhang: "Length of the genomic sequence around the annotated junction used when building the STAR index"
    genome_sa_index_nbases: "Length (bases) of the SA pre-indexing string used when building the STAR index (typically 10-14)"
    star_index_cpu_cores: "Number of CPU cores allocated for conditional STAR index building"
    star_index_memory_gb: "Memory in GB allocated for conditional STAR index building"
    starfusion_build_cpu_cores: "Number of CPU cores allocated for conditional CTAT genome library building"
    starfusion_build_memory_gb: "Memory in GB allocated for conditional CTAT genome library building"
    cpu_cores: "Number of CPU cores allocated for Parabricks rna_fq2bam and starfusion tasks"
    memory_gb: "Memory in GB allocated for Parabricks rna_fq2bam and starfusion tasks"
    num_gpus: "Number of GPUs allocated for Parabricks tasks"
    gpu_enabled: "Whether GPU acceleration is requested for Parabricks tasks"
    star_docker_image: "Container image URI providing STAR 2.7.2a compatible with Parabricks rna_fq2bam"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    Array[File] reads
    File reference_fasta
    File? reference_fasta_fai
    File? reference_gtf
    File? star_index_tar
    Array[File]? star_index_files
    Directory? star_genome_lib_dir
    Directory? starfusion_genome_lib_dir
    File? starfusion_genome_lib_tar
    File? fusion_annot_lib
    File? annot_filter_rule
    String pfam_db = "current"
    String dfam_db = "human"
    String output_prefix
    String output_fmt = "bam"
    Boolean single_ended = false
    Boolean qc_metrics = false
    Boolean duplicate_metrics = false
    String read_files_command = "zcat"
    Array[String] rna_fq2bam_extra_args = [
      "--out-chim-type",
      "Junctions",
      "--min-chim-segment",
      "15"
    ]
    Array[String]? starfusion_extra_args
    Int sjdb_overhang = 100
    Int genome_sa_index_nbases = 14
    Int star_index_cpu_cores = 8
    Int star_index_memory_gb = 64
    Int starfusion_build_cpu_cores = 8
    Int starfusion_build_memory_gb = 32
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String star_docker_image = "community.wave.seqera.io/library/htslib_samtools_star_gawk:4de2f983041d42e6"
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  Array[File] star_index_file_list = select_first([star_index_files, []])
  Boolean has_prebuilt_star_index = defined(star_genome_lib_dir) || length(star_index_file_list) > 0 || defined(star_index_tar)
  Boolean has_prebuilt_starfusion_genome_lib = defined(starfusion_genome_lib_dir) || defined(starfusion_genome_lib_tar)

  if (!defined(reference_fasta_fai)) {
    call samtools_faidx_mod.samtools_faidx {
      reference_fasta = reference_fasta
    }
  }

  if (!has_prebuilt_star_index) {
    call ww_star.build_index {
      reference_fasta = reference_fasta,
      reference_gtf = select_first([reference_gtf]),
      sjdb_overhang = sjdb_overhang,
      genome_sa_index_nbases = genome_sa_index_nbases,
      cpu_cores = star_index_cpu_cores,
      memory_gb = star_index_memory_gb,
      docker_image = star_docker_image
    }
  }

  if (!has_prebuilt_starfusion_genome_lib) {
    call starfusion_build_mod.starfusion_build {
      reference_fasta = reference_fasta,
      reference_gtf = select_first([reference_gtf]),
      fusion_annot_lib = select_first([fusion_annot_lib]),
      annot_filter_rule = select_first([annot_filter_rule]),
      pfam_db = pfam_db,
      dfam_db = dfam_db,
      cpu_cores = starfusion_build_cpu_cores,
      memory_gb = starfusion_build_memory_gb
    }
  }

  File resolved_reference_fasta_fai = select_first([reference_fasta_fai, samtools_faidx.fasta_fai])
  File? resolved_star_index_tar = if defined(star_index_tar) then star_index_tar else build_index.star_index_tar
  Directory? resolved_starfusion_genome_lib_dir = if defined(starfusion_genome_lib_dir) then starfusion_genome_lib_dir else starfusion_build.genome_lib_dir

  call pb_rna_fq2bam_mod.rna_fq2bam {
    reads = reads,
    reference_fasta = reference_fasta,
    reference_fasta_fai = resolved_reference_fasta_fai,
    genome_lib_dir = star_genome_lib_dir,
    star_index_files = star_index_files,
    star_index_tar = resolved_star_index_tar,
    output_prefix = output_prefix,
    output_fmt = output_fmt,
    single_ended = single_ended,
    qc_metrics = qc_metrics,
    duplicate_metrics = duplicate_metrics,
    read_files_command = read_files_command,
    extra_args = rna_fq2bam_extra_args,
    cpu_cores = cpu_cores,
    memory_gb = memory_gb,
    num_gpus = num_gpus,
    gpu_enabled = gpu_enabled,
    docker_image = docker_image
  }

  call pb_starfusion_mod.starfusion {
    chimeric_junction = select_first([rna_fq2bam.chimeric_junction]),
    genome_lib_dir = resolved_starfusion_genome_lib_dir,
    genome_lib_tar = starfusion_genome_lib_tar,
    output_prefix = "~{output_prefix}_starfusion",
    extra_args = starfusion_extra_args,
    cpu_cores = cpu_cores,
    memory_gb = memory_gb,
    num_gpus = num_gpus,
    gpu_enabled = gpu_enabled,
    docker_image = docker_image
  }

  output {
    File bam = rna_fq2bam.bam
    File bai = rna_fq2bam.bai
    File? duplicate_metrics_file = rna_fq2bam.duplicate_metrics_file
    File? chimeric_junction = rna_fq2bam.chimeric_junction
    Directory? qc_metrics_dir = rna_fq2bam.qc_metrics_dir
    Directory out_dir = starfusion.out_dir
    File? built_fasta_fai = samtools_faidx.fasta_fai
    File? built_star_index_tar = build_index.star_index_tar
    Directory? built_starfusion_genome_lib_dir = starfusion_build.genome_lib_dir
  }
}
