## NVIDIA Clara Parabricks WDL 1.2 module for GPU-accelerated DeepVariant
## training example generation (`pbrun make_examples`).

version 1.2

#### TASK DEFINITIONS ####

task make_examples {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Runs NVIDIA Parabricks GPU-accelerated make_examples in training mode to generate labeled TensorFlow Example TFRecord shards for DeepVariant model training"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-make-examples/pb-make-examples.wdl"
    outputs: {
      tfrecords: "Sharded gzip-compressed TFRecord files containing labeled tf.Example protos for DeepVariant training",
      example_info: "Optional JSON metadata file describing example channels and tensor shape"
    }
    topic: "genomics,dna_polymorphism,machine_learning"
    species: "human,eukaryote"
    operation: "variant_calling"
    input_sample_required: "reads_bam:nucleic_acid_sequence_alignment:bam,reads_bai:data_index:bai,truth_variants_vcf:sequence_variations:vcf,truth_variants_tbi:data_index:tbi,confident_regions_bed:genomic_features:bed"
    input_sample_optional: "interval_file:genomic_features:bed,proposed_variants:sequence_variations:vcf"
    input_reference_required: "reference_fasta:dna_sequence:fasta,reference_fasta_fai:data_index:fai"
    input_reference_optional: "none"
    output_sample: "tfrecords:sequence_features:tfrecord,example_info:data_metadata:json"
    output_reference: "none"
  }

  parameter_meta {
    reference_fasta: "Reference genome FASTA file matching the aligned BAM reads"
    reference_fasta_fai: "FASTA index (.fai) file corresponding to reference_fasta"
    reads_bam: "Aligned, coordinate-sorted BAM file containing sequencing reads"
    reads_bai: "BAM index (.bai) file corresponding to reads_bam"
    truth_variants_vcf: "Tabix-indexed bgzipped VCF file containing truth variant calls for labeling examples"
    truth_variants_tbi: "Tabix index (.tbi) file corresponding to truth_variants_vcf"
    confident_regions_bed: "BED file defining high-confidence genomic regions for training label generation"
    output_prefix: "Prefix for generated TFRecord and example info output files"
    mode: "Sequencing platform mode: shortread, pacbio, or ont"
    disable_use_window_selector_model: "Switch window selector model from Allele Count Linear to Variant Reads for higher accuracy"
    channel_insert_size: "Include the insert_size channel in pileup images (passes --channel-insert-size when true, --no-channel-insert-size when false)"
    intervals: "Optional array of genomic interval strings passed via repeated -L flags (e.g. [\"chr1\"] or [\"chr21\"])"
    interval_file: "Optional array of BED files restricting example generation to target intervals"
    proposed_variants: "Optional bgzipped VCF file containing proposed candidate variants"
    num_streams_per_gpu: "Optional number of streams per GPU passed via --num-streams-per-gpu (e.g. 4)"
    num_cpu_threads_per_stream: "Optional number of CPU threads per stream passed via --num-cpu-threads-per-stream (e.g. 8)"
    extra_args: "Optional additional CLI arguments passed directly to pbrun make_examples (one flag or value per array element)"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs to use for pbrun make_examples"
    gpu_enabled: "Whether GPU acceleration is enabled in the task requirements"
    docker_image: "Container image URI providing Parabricks deepvariant_train"
  }

  input {
    File reference_fasta
    File reference_fasta_fai
    File reads_bam
    File reads_bai
    File truth_variants_vcf
    File truth_variants_tbi
    File confident_regions_bed
    String output_prefix
    String mode = "shortread"
    Boolean disable_use_window_selector_model = true
    Boolean channel_insert_size = true
    Array[String]? intervals
    Array[File]? interval_file
    File? proposed_variants
    Int? num_streams_per_gpu
    Int? num_cpu_threads_per_stream
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"
  }

  String proposed_variants_path = if defined(proposed_variants) then "~{proposed_variants}" else ""
  String num_streams_per_gpu_str = if defined(num_streams_per_gpu) then "~{select_first([num_streams_per_gpu])}" else ""
  String num_cpu_threads_per_stream_str = if defined(num_cpu_threads_per_stream) then "~{select_first([num_cpu_threads_per_stream])}" else ""

  command <<<
    set -eo pipefail

    ref_name=$(basename "~{reference_fasta}")
    ln -sf "~{reference_fasta}" "$ref_name"
    ln -sf "~{reference_fasta_fai}" "${ref_name}.fai"

    bam_name=$(basename "~{reads_bam}")
    ln -sf "~{reads_bam}" "$bam_name"
    ln -sf "~{reads_bai}" "${bam_name}.bai"

    truth_name=$(basename "~{truth_variants_vcf}")
    ln -sf "~{truth_variants_vcf}" "$truth_name"
    ln -sf "~{truth_variants_tbi}" "${truth_name}.tbi"

    cmd=(
      pbrun make_examples
      --ref "$ref_name"
      --reads "$bam_name"
      --truth-variants "$truth_name"
      --confident-regions "~{confident_regions_bed}"
      --examples "~{output_prefix}.with_label.tfrecord.gz"
      --mode "~{mode}"
      --num-gpus "~{num_gpus}"
    )

    if [[ -n "~{num_streams_per_gpu_str}" ]]; then
      cmd+=(--num-streams-per-gpu "~{num_streams_per_gpu_str}")
    fi

    if [[ -n "~{num_cpu_threads_per_stream_str}" ]]; then
      cmd+=(--num-cpu-threads-per-stream "~{num_cpu_threads_per_stream_str}")
    fi

    if [[ "~{disable_use_window_selector_model}" == "true" ]]; then
      cmd+=(--disable-use-window-selector-model)
    fi

    if [[ "~{channel_insert_size}" == "true" ]]; then
      cmd+=(--channel-insert-size)
    else
      cmd+=(--no-channel-insert-size)
    fi

    if [[ "~{defined(intervals)}" == "true" ]]; then
      while IFS= read -r region; do
        if [[ -n "$region" ]]; then
          cmd+=(-L "$region")
        fi
      done < "~{write_lines(select_first([intervals, []]))}"
    fi

    if [[ "~{defined(interval_file)}" == "true" ]]; then
      while IFS= read -r interval; do
        if [[ -n "$interval" ]]; then
          cmd+=(--interval-file "$interval")
        fi
      done < "~{write_lines(select_first([interval_file, []]))}"
    fi

    if [[ -n "~{proposed_variants_path}" ]]; then
      cmd+=(--proposed-variants "~{proposed_variants_path}")
    fi

    if [[ "~{defined(extra_args)}" == "true" ]]; then
      while IFS= read -r arg; do
        if [[ -n "$arg" ]]; then
          cmd+=("$arg")
        fi
      done < "~{write_lines(select_first([extra_args, []]))}"
    fi

    "${cmd[@]}"
  >>>

  output {
    Array[File] tfrecords = glob("~{output_prefix}.with_label.tfrecord*.gz")
    File? example_info = if length(glob("~{output_prefix}.with_label.tfrecord*.example_info.json")) > 0 then glob("~{output_prefix}.with_label.tfrecord*.example_info.json")[0] else None
  }

  requirements {
    container: docker_image
    cpu: cpu_cores
    memory: "~{memory_gb} GB"
    gpu: gpu_enabled
  }

  hints {
    gpu: num_gpus
  }
}
