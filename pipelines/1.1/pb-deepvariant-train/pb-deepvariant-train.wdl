## NVIDIA Clara Parabricks WDL 1.1 pipeline for end-to-end GPU-accelerated
## DeepVariant model training and evaluation.

version 1.1

import "../../../modules/1.1/deepvariant-model-train/deepvariant-model-train.wdl" as deepvariant_model_train
import "../../../modules/1.1/pb-make-examples/pb-make-examples.wdl" as pb_make_examples
import "../../../modules/1.1/pb-shuffle/pb-shuffle.wdl" as pb_shuffle
import "../../../modules/1.1/samtools-faidx/samtools-faidx.wdl" as samtools_faidx_mod

workflow pb_deepvariant_train {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "End-to-end DeepVariant training pipeline combining GPU-accelerated Parabricks make_examples and shuffle with DeepVariant 1.6+ custom training and optional standalone evaluation"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/pipelines/1.1/pb-deepvariant-train/pb-deepvariant-train.wdl"
    outputs: {
      train_shuffled_tfrecords: "Globally shuffled gzip-compressed training TFRecord shards",
      train_dataset_config_pbtxt: "DeepVariantDatasetConfig pbtxt file describing the shuffled training dataset",
      eval_shuffled_tfrecords: "Globally shuffled gzip-compressed validation TFRecord shards",
      eval_dataset_config_pbtxt: "DeepVariantDatasetConfig pbtxt file describing the shuffled validation dataset",
      model_dir_tar: "Compressed tarball containing the trained DeepVariant model checkpoints and summaries",
      train_log: "Captured standard output and error log from DeepVariant training",
      best_checkpoint: "Best checkpoint path parsed from checkpoints/checkpoint (empty string if unavailable)",
      eval_dir_tar: "Optional compressed tarball containing standalone DeepVariant model evaluation metrics when run_standalone_eval is true"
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
    config_name: "Named configuration in dv_config.py passed via --config=<file>:<config_name> (\"base\" or \"exome\")"
    config_file: "Optional custom dv_config.py file; when omitted, the official Clara Parabricks dv_config.py is generated"
    init_checkpoint_uri: "Optional remote checkpoint URI (e.g. gs://deepvariant/models/DeepVariant/1.6.1/checkpoints/wgs/deepvariant.wgs.ckpt) used when init_checkpoint_tar is not provided"
    init_checkpoint_tar: "Optional compressed tarball containing an initial DeepVariant model checkpoint for warm-start training (takes precedence over init_checkpoint_uri)"
    model_dir_name: "Name of the output trained model directory and archive prefix"
    eval_dir_name: "Name of the output model evaluation directory and archive prefix"
    num_epochs: "Number of training epochs passed via --config.num_epochs"
    batch_size: "Global training batch size for DeepVariant model_train"
    eval_batch_size: "Evaluation batch size for standalone DeepVariant model_eval"
    learning_rate: "Initial learning rate for DeepVariant model training"
    num_validation_examples: "Number of validation examples evaluated per epoch (0 uses the full validation set)"
    strategy: "TensorFlow distribution strategy passed via --strategy (e.g. \"mirrored\" for multi-GPU)"
    limit: "Optional limit on training examples passed via --config.limit when > 0 (0 means no limit)"
    run_standalone_eval: "Whether to run an additional standalone model_eval task after model_train (false by default since DeepVariant 1.6+ train already evaluates the tune set every epoch)"
    make_examples_extra_args: "Optional additional CLI arguments passed to pbrun make_examples"
    shuffle_extra_args: "Optional additional CLI arguments passed to pbrun shuffle"
    model_train_extra_args: "Optional additional CLI arguments passed to DeepVariant model_train"
    model_eval_extra_args: "Optional additional CLI arguments passed to DeepVariant model_eval"
    cpu_cores: "Number of CPU cores allocated for GPU preprocessing, training, and evaluation tasks"
    memory_gb: "Memory allocated in GB for GPU preprocessing, training, and evaluation tasks"
    num_gpus: "Number of GPUs allocated for Parabricks and DeepVariant tasks"
    gpu_enabled: "Whether GPU acceleration is enabled for Parabricks and DeepVariant tasks"
    parabricks_docker_image: "Container image URI providing Parabricks deepvariant_train"
    deepvariant_docker_image: "Container image URI providing DeepVariant GPU training and evaluation binaries"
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
    String config_name = "base"
    File? config_file
    String? init_checkpoint_uri
    File? init_checkpoint_tar
    String model_dir_name = "trained_model"
    String eval_dir_name = "eval_output"
    Int num_epochs = 10
    Int batch_size = 512
    Int eval_batch_size = 256
    Float learning_rate = 0.0001
    Int num_validation_examples = 0
    String strategy = "mirrored"
    Int limit = 0
    Boolean run_standalone_eval = false
    Array[String]? make_examples_extra_args
    Array[String]? shuffle_extra_args
    Array[String]? model_train_extra_args
    Array[String]? model_eval_extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String parabricks_docker_image = "nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"
    String deepvariant_docker_image = "google/deepvariant:1.6.1-gpu"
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

  Array[File] train_tfrecords_for_model = flatten([
    shuffle_train_examples.shuffled_tfrecords,
    select_all([make_train_examples.example_info])
  ])

  Array[File] eval_tfrecords_for_model = flatten([
    shuffle_eval_examples.shuffled_tfrecords,
    select_all([make_eval_examples.example_info])
  ])

  call deepvariant_model_train.model_train {
    input:
      train_tfrecords = train_tfrecords_for_model,
      train_dataset_config = shuffle_train_examples.dataset_config_pbtxt,
      eval_tfrecords = eval_tfrecords_for_model,
      eval_dataset_config = shuffle_eval_examples.dataset_config_pbtxt,
      config_name = config_name,
      config_file = config_file,
      init_checkpoint_uri = init_checkpoint_uri,
      init_checkpoint_tar = init_checkpoint_tar,
      model_dir_name = model_dir_name,
      num_epochs = num_epochs,
      batch_size = batch_size,
      learning_rate = learning_rate,
      num_validation_examples = num_validation_examples,
      strategy = strategy,
      limit = limit,
      extra_args = model_train_extra_args,
      cpu_cores = cpu_cores,
      memory_gb = memory_gb,
      gpu_enabled = gpu_enabled,
      num_gpus = num_gpus,
      docker_image = deepvariant_docker_image
  }

  if (run_standalone_eval) {
    call deepvariant_model_train.model_eval {
      input:
        eval_tfrecords = eval_tfrecords_for_model,
        eval_dataset_config = shuffle_eval_examples.dataset_config_pbtxt,
        model_dir_tar = model_train.model_dir_tar,
        eval_dir_name = eval_dir_name,
        batch_size = eval_batch_size,
        extra_args = model_eval_extra_args,
        cpu_cores = cpu_cores,
        memory_gb = memory_gb,
        gpu_enabled = gpu_enabled,
        num_gpus = num_gpus,
        docker_image = deepvariant_docker_image
    }
  }

  output {
    Array[File] train_shuffled_tfrecords = shuffle_train_examples.shuffled_tfrecords
    File train_dataset_config_pbtxt = shuffle_train_examples.dataset_config_pbtxt
    Array[File] eval_shuffled_tfrecords = shuffle_eval_examples.shuffled_tfrecords
    File eval_dataset_config_pbtxt = shuffle_eval_examples.dataset_config_pbtxt
    File model_dir_tar = model_train.model_dir_tar
    File train_log = model_train.train_log
    String best_checkpoint = model_train.best_checkpoint
    File? eval_dir_tar = model_eval.eval_dir_tar
  }
}
