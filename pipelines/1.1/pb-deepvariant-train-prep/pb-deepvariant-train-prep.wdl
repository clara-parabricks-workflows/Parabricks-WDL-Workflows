## NVIDIA Clara Parabricks WDL 1.1 pipeline for GPU-accelerated DeepVariant
## training and validation dataset preparation (`pbrun make_examples` + `pbrun shuffle`).

version 1.1

import "../../../modules/1.1/pb-make-examples/pb-make-examples.wdl" as pb_make_examples
import "../../../modules/1.1/pb-shuffle/pb-shuffle.wdl" as pb_shuffle
import "../../../modules/1.1/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_deepvariant_train_prep {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Prepares globally shuffled training and validation TFRecord datasets and pbtxt configurations for DeepVariant model training using GPU-accelerated Parabricks make_examples and shuffle"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.1/pb-deepvariant-train-prep/pb-deepvariant-train-prep.wdl"
    outputs: {
      train_shuffled_tfrecords: "Globally shuffled gzip-compressed training TFRecord shards",
      train_dataset_config_pbtxt: "DeepVariantDatasetConfig pbtxt file describing the shuffled training dataset",
      train_example_info: "Optional JSON metadata file describing training example channels and tensor shape",
      eval_shuffled_tfrecords: "Globally shuffled gzip-compressed validation TFRecord shards",
      eval_dataset_config_pbtxt: "DeepVariantDatasetConfig pbtxt file describing the shuffled validation dataset",
      eval_example_info: "Optional JSON metadata file describing validation example channels and tensor shape"
    }
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file matching the aligned training and validation BAM reads"
    reference_fasta_fai: "Optional pre-built FASTA index (.fai) file; generated automatically with samtools faidx when omitted"
    train_bam: "Aligned, coordinate-sorted BAM file for generating training examples"
    train_bai: "BAM index (.bai) file corresponding to train_bam"
    train_truth_vcf: "Tabix-indexed bgzipped truth variants VCF for labeling training examples"
    train_truth_tbi: "Tabix index (.tbi) file corresponding to train_truth_vcf"
    train_confident_regions_bed: "High-confidence genomic regions BED file for training label generation"
    train_dataset_name: "Dataset name recorded in the training DeepVariantDatasetConfig pbtxt"
    train_output_prefix: "Filename prefix for training TFRecords and dataset configuration outputs"
    train_intervals: "Optional array of genomic interval strings passed via repeated -L flags for training (e.g. [\"chr1\"])"
    train_interval_file: "Optional array of BED interval files restricting training example generation"
    train_proposed_variants: "Optional bgzipped VCF file containing proposed candidate variants for training"
    eval_bam: "Aligned, coordinate-sorted BAM file for generating validation examples"
    eval_bai: "BAM index (.bai) file corresponding to eval_bam"
    eval_truth_vcf: "Tabix-indexed bgzipped truth variants VCF for labeling validation examples"
    eval_truth_tbi: "Tabix index (.tbi) file corresponding to eval_truth_vcf"
    eval_confident_regions_bed: "High-confidence genomic regions BED file for validation label generation"
    eval_dataset_name: "Dataset name recorded in the validation DeepVariantDatasetConfig pbtxt"
    eval_output_prefix: "Filename prefix for validation TFRecords and dataset configuration outputs"
    eval_intervals: "Optional array of genomic interval strings passed via repeated -L flags for validation (e.g. [\"chr21\"])"
    eval_interval_file: "Optional array of BED interval files restricting validation example generation"
    eval_proposed_variants: "Optional bgzipped VCF file containing proposed candidate variants for validation"
    mode: "Sequencing platform mode for make_examples: shortread, pacbio, or ont"
    disable_use_window_selector_model: "Switch window selector model from Allele Count Linear to Variant Reads for higher accuracy"
    channel_insert_size: "Include the insert_size channel in pileup images"
    num_streams_per_gpu: "Optional number of streams per GPU passed to pbrun make_examples via --num-streams-per-gpu (e.g. 4)"
    num_cpu_threads_per_stream: "Optional number of CPU threads per stream passed to pbrun make_examples via --num-cpu-threads-per-stream (e.g. 8)"
    direct_num_workers: "Number of writer threads for shuffling and writing TFRecord shards"
    make_examples_extra_args: "Optional additional CLI arguments passed to pbrun make_examples"
    shuffle_extra_args: "Optional additional CLI arguments passed to pbrun shuffle"
    cpu_cores: "Number of CPU cores allocated for GPU preprocessing tasks"
    memory_gb: "Memory allocated in GB for GPU preprocessing tasks"
    num_gpus: "Number of GPUs allocated for pbrun make_examples and pbrun shuffle"
    gpu_enabled: "Whether GPU acceleration is enabled for Parabricks tasks"
    parabricks_docker_image: "Container image URI providing Parabricks deepvariant_train"
    samtools_docker_image: "Container image URI providing samtools for optional FASTA indexing"
  }

  input {
    File reference_fasta
    File? reference_fasta_fai
    File train_bam
    File train_bai
    File train_truth_vcf
    File train_truth_tbi
    File train_confident_regions_bed
    String train_dataset_name = "train"
    String train_output_prefix = "train"
    Array[String]? train_intervals
    Array[File]? train_interval_file
    File? train_proposed_variants
    File eval_bam
    File eval_bai
    File eval_truth_vcf
    File eval_truth_tbi
    File eval_confident_regions_bed
    String eval_dataset_name = "eval"
    String eval_output_prefix = "eval"
    Array[String]? eval_intervals
    Array[File]? eval_interval_file
    File? eval_proposed_variants
    String mode = "shortread"
    Boolean disable_use_window_selector_model = true
    Boolean channel_insert_size = true
    Int? num_streams_per_gpu
    Int? num_cpu_threads_per_stream
    Int direct_num_workers = 4
    Array[String]? make_examples_extra_args
    Array[String]? shuffle_extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String parabricks_docker_image = "nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"
    String samtools_docker_image = "getwilds/samtools:1.19"
  }

  if (!defined(reference_fasta_fai)) {
    call samtools_faidx_mod.samtools_faidx {
      input:
        reference_fasta = reference_fasta,
        docker_image = samtools_docker_image
    }
  }

  File resolved_reference_fasta_fai = select_first([reference_fasta_fai, samtools_faidx.fasta_fai])

  call pb_make_examples.make_examples as make_train_examples {
    input:
      reference_fasta = reference_fasta,
      reference_fasta_fai = resolved_reference_fasta_fai,
      reads_bam = train_bam,
      reads_bai = train_bai,
      truth_variants_vcf = train_truth_vcf,
      truth_variants_tbi = train_truth_tbi,
      confident_regions_bed = train_confident_regions_bed,
      output_prefix = train_output_prefix,
      mode = mode,
      disable_use_window_selector_model = disable_use_window_selector_model,
      channel_insert_size = channel_insert_size,
      intervals = train_intervals,
      interval_file = train_interval_file,
      proposed_variants = train_proposed_variants,
      num_streams_per_gpu = num_streams_per_gpu,
      num_cpu_threads_per_stream = num_cpu_threads_per_stream,
      extra_args = make_examples_extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = parabricks_docker_image
  }

  call pb_shuffle.shuffle as shuffle_train_examples {
    input:
      tfrecords = make_train_examples.tfrecords,
      example_info = make_train_examples.example_info,
      output_prefix = train_output_prefix,
      dataset_name = train_dataset_name,
      direct_num_workers = direct_num_workers,
      extra_args = shuffle_extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = parabricks_docker_image
  }

  call pb_make_examples.make_examples as make_eval_examples {
    input:
      reference_fasta = reference_fasta,
      reference_fasta_fai = resolved_reference_fasta_fai,
      reads_bam = eval_bam,
      reads_bai = eval_bai,
      truth_variants_vcf = eval_truth_vcf,
      truth_variants_tbi = eval_truth_tbi,
      confident_regions_bed = eval_confident_regions_bed,
      output_prefix = eval_output_prefix,
      mode = mode,
      disable_use_window_selector_model = disable_use_window_selector_model,
      channel_insert_size = channel_insert_size,
      intervals = eval_intervals,
      interval_file = eval_interval_file,
      proposed_variants = eval_proposed_variants,
      num_streams_per_gpu = num_streams_per_gpu,
      num_cpu_threads_per_stream = num_cpu_threads_per_stream,
      extra_args = make_examples_extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = parabricks_docker_image
  }

  call pb_shuffle.shuffle as shuffle_eval_examples {
    input:
      tfrecords = make_eval_examples.tfrecords,
      example_info = make_eval_examples.example_info,
      output_prefix = eval_output_prefix,
      dataset_name = eval_dataset_name,
      direct_num_workers = direct_num_workers,
      extra_args = shuffle_extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      num_gpus = num_gpus,
      gpu_enabled = gpu_enabled,
      docker_image = parabricks_docker_image
  }

  output {
    Array[File] train_shuffled_tfrecords = shuffle_train_examples.shuffled_tfrecords
    File train_dataset_config_pbtxt = shuffle_train_examples.dataset_config_pbtxt
    File? train_example_info = make_train_examples.example_info
    Array[File] eval_shuffled_tfrecords = shuffle_eval_examples.shuffled_tfrecords
    File eval_dataset_config_pbtxt = shuffle_eval_examples.dataset_config_pbtxt
    File? eval_example_info = make_eval_examples.example_info
  }
}
