## NVIDIA Clara Parabricks WDL 1.2 module for GPU-accelerated DeepVariant
## training example shuffling (`pbrun shuffle`).

version 1.2

#### TASK DEFINITIONS ####

task shuffle {
  meta {
    authors: [
      "Gary Burnett <gburnett@nvidia.com>",
      "Angel Pizarro <apizarro@nvidia.com>"
    ]
    description: "Runs NVIDIA Parabricks GPU-accelerated shuffle to globally shuffle labeled TFRecord shards and generate a DeepVariant dataset configuration pbtxt file"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-shuffle/pb-shuffle.wdl"
    outputs: {
      shuffled_tfrecords: "Globally shuffled gzip-compressed TFRecord shards ready for DeepVariant model_train or model_eval",
      dataset_config_pbtxt: "Human-readable DeepVariantDatasetConfig protocol buffer text file describing the shuffled dataset"
    }
    topic: "genomics,machine_learning"
    species: "human,eukaryote"
    operation: "data_handling"
    input_sample_required: "tfrecords:sequence_features:tfrecord"
    input_sample_optional: "example_info:data_metadata:json"
    input_reference_required: "none"
    input_reference_optional: "none"
    output_sample: "shuffled_tfrecords:sequence_features:tfrecord,dataset_config_pbtxt:data_metadata:textual_format"
    output_reference: "none"
  }

  parameter_meta {
    tfrecords: "Array of labeled gzip-compressed TFRecord shard files produced by pbrun make_examples"
    example_info: "Optional example_info.json metadata file produced alongside the TFRecord shards by pbrun make_examples"
    output_prefix: "Prefix for output shuffled TFRecord shards and dataset_config.pbtxt file"
    dataset_name: "Name of the dataset recorded in the output DeepVariantDatasetConfig pbtxt"
    direct_num_workers: "Number of writer threads for shuffling and writing TFRecord shards"
    extra_args: "Optional additional CLI arguments passed directly to pbrun shuffle (one flag or value per array element)"
    cpu_cores: "Number of CPU cores allocated for the task"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs to use for pbrun shuffle"
    gpu_enabled: "Whether GPU acceleration is enabled in the task requirements"
    docker_image: "Container image URI providing Parabricks deepvariant_train"
  }

  input {
    Array[File] tfrecords
    File? example_info
    String output_prefix
    String dataset_name
    Int direct_num_workers = 4
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/deepvariant_train:4.3.2-1"
  }

  String example_info_path = if defined(example_info) then "~{example_info}" else ""

  command <<<
    set -eo pipefail

    mkdir -p input_tfrecords
    staged_tfrecords=()
    while IFS= read -r tfrecord; do
      if [[ -n "$tfrecord" ]]; then
        staged_path="input_tfrecords/$(basename "$tfrecord")"
        cp -L "$tfrecord" "$staged_path"
        if [[ -n "~{example_info_path}" ]]; then
          cp -L "~{example_info_path}" "${staged_path}.example_info.json"
        fi
        staged_tfrecords+=("$staged_path")
      fi
    done < "~{write_lines(tfrecords)}"

    if [[ ${#staged_tfrecords[@]} -eq 0 ]]; then
      echo "ERROR: No input TFRecord files were provided to pbrun shuffle" >&2
      exit 1
    fi

    mkdir -p shuffled

    cmd=(
      pbrun shuffle
      --input-pattern-list "${staged_tfrecords[@]}"
      --output-pattern-prefix "$(pwd)/shuffled/~{output_prefix}.shuffled"
      --output-dataset-config-pbtxt "~{output_prefix}.dataset_config.pbtxt"
      --output-dataset-name "~{dataset_name}"
      --direct-num-workers "~{direct_num_workers}"
      --num-gpus "~{num_gpus}"
    )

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
    Array[File] shuffled_tfrecords = glob("shuffled/~{output_prefix}.shuffled*.gz")
    File dataset_config_pbtxt = "~{output_prefix}.dataset_config.pbtxt"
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
