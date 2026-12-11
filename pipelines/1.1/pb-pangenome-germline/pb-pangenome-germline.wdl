## NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated end-to-end
## pangenome germline variant calling (`pbrun pangenome_germline`) with
## automatic FASTA index generation when omitted.

version 1.1

import "../../../modules/1.1/pb-pangenome-germline/pb-pangenome-germline.wdl" as pb_pangenome_germline_mod
import "../../../modules/1.1/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_pangenome_germline {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>",
      "NVIDIA Clara Parabricks Team"
    ]
    description: "End-to-end NVIDIA Clara Parabricks pangenome germline variant calling pipeline (WDL 1.1) that conditionally builds a missing reference FASTA index (.fai) before running GPU-accelerated Giraffe alignment and Pangenome-aware DeepVariant."
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.1/pb-pangenome-germline/pb-pangenome-germline.wdl"
    outputs: {
      bam: "Aligned, coordinate-sorted, duplicate-marked BAM or CRAM file.",
      bai: "Index file (.bai or .crai) for the aligned BAM or CRAM file.",
      vcf: "Output germline variant calls in VCF (.vcf.gz) or gVCF (.g.vcf.gz) format.",
      built_fasta_fai: "FASTA index (.fai) file generated when reference_fasta_fai was omitted."
    }
  }

  parameter_meta {
    reads: "Array of FASTQ files to align (R1/R2 pairs for paired-end, or one or more files for single-ended)."
    gbz_file: "Pangenome graph file in GBZ format (--gbz-name)."
    min_file: "Minimizer index file for Giraffe alignment (--minimizer-name)."
    dist_file: "Distance index file for Giraffe clustering (--dist-name)."
    zipcodes_file: "Zipcodes index file for Giraffe clustering (--zipcodes-name)."
    ref_paths: "Ordered list of reference paths in the graph (--ref-paths), matching contigs in reference_fasta."
    reference_fasta: "Reference genome FASTA extracted from the pangenome graph (--ref)."
    reference_fasta_fai: "Optional pre-built reference genome FASTA index (.fai) file; automatically built with samtools faidx if omitted."
    interval_file: "Optional array of BED interval files (.bed) restricting variant calling regions."
    single_ended: "Set to true if input FASTQ reads are single-ended (default: false)."
    run_ref_verification: "Set to true to enable pre-flight reference FASTA vs GBZ graph verification (--run-ref-verification) (default: false)."
    sbx: "Set to true to enable Roche SBX mode (--sbx) (default: false)."
    output_prefix: "Prefix for output filenames."
    output_fmt: "Output alignment format: 'bam' or 'cram' (default: 'bam')."
    gvcf: "Set to true to emit gVCF output (.g.vcf.gz) instead of VCF (.vcf.gz) via --out-variants extension (default: false)."
    extra_args: "Optional array of additional command-line arguments passed to pbrun pangenome_germline."
    cpu_cores: "Number of CPU cores allocated for the Parabricks pangenome_germline task (default: 8)."
    memory_gb: "Memory allocated for the Parabricks pangenome_germline task in GB (default: 32)."
    num_gpus: "Number of GPUs allocated for the task and passed to --num-gpus (default: 1)."
    gpu_enabled: "Whether GPU acceleration is requested in the runtime environment (default: true)."
    docker_image: "Container image URI providing NVIDIA Clara Parabricks (default: nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1)."
    faidx_cpu_cores: "Number of CPU cores allocated for conditional samtools faidx indexing (default: 2)."
    faidx_memory_gb: "Memory in GB allocated for conditional samtools faidx indexing (default: 4)."
  }

  input {
    Array[File] reads
    File gbz_file
    File min_file
    File dist_file
    File zipcodes_file
    File ref_paths
    File reference_fasta
    File? reference_fasta_fai
    Array[File]? interval_file
    Boolean single_ended = false
    Boolean run_ref_verification = false
    Boolean sbx = false
    String output_prefix
    String output_fmt = "bam"
    Boolean gvcf = false
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
    Int faidx_cpu_cores = 2
    Int faidx_memory_gb = 4
  }

  if (!defined(reference_fasta_fai)) {
    call samtools_faidx_mod.samtools_faidx {
      input:
        reference_fasta = reference_fasta,
        cpu_cores = faidx_cpu_cores,
        memory_gb = faidx_memory_gb
    }
  }

  File resolved_fasta_fai = select_first([reference_fasta_fai, samtools_faidx.fasta_fai])

  call pb_pangenome_germline_mod.pangenome_germline {
    input:
      reads = reads,
      gbz_file = gbz_file,
      min_file = min_file,
      dist_file = dist_file,
      zipcodes_file = zipcodes_file,
      ref_paths = ref_paths,
      reference_fasta = reference_fasta,
      reference_fasta_fai = resolved_fasta_fai,
      interval_file = interval_file,
      single_ended = single_ended,
      run_ref_verification = run_ref_verification,
      sbx = sbx,
      output_prefix = output_prefix,
      output_fmt = output_fmt,
      gvcf = gvcf,
      extra_args = extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = docker_image
  }

  output {
    File bam = pangenome_germline.bam
    File bai = pangenome_germline.bai
    File vcf = pangenome_germline.vcf
    File? built_fasta_fai = samtools_faidx.fasta_fai
  }
}
