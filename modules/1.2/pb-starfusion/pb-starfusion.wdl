version 1.2

task starfusion {
  meta {
    author: "Gary Burnett"
    email: "gburnett@nvidia.com"
    description: "Identifies candidate fusion transcripts from RNA-Seq chimeric junctions using NVIDIA Clara Parabricks starfusion"
    url: "https://raw.githubusercontent.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/main/modules/1.2/pb-starfusion/pb-starfusion.wdl"
    outputs: {
      out_dir: "Directory containing STAR-Fusion output files and candidate fusion predictions"
    }
    topic: "transcriptomics,gene_expression"
    species: "human,eukaryote"
    operation: "gene_prediction"
    input_sample_required: "chimeric_junction:sequence_features:textual_format"
    input_sample_optional: "none"
    input_reference_required: "genome_lib_dir:data_index:directory"
    input_reference_optional: "none"
    output_sample: "out_dir:report:directory"
    output_reference: "none"
  }

  parameter_meta {
    chimeric_junction: "Chimeric junction file (Chimeric.out.junction) produced by STAR or Parabricks rna_fq2bam"
    genome_lib_dir: "CTAT STAR-Fusion genome resource library directory"
    output_prefix: "Name of the STAR-Fusion output directory"
    extra_args: "Optional additional command-line arguments passed to pbrun starfusion"
    cpu_cores: "Number of CPU cores allocated for the task and passed to --num-threads"
    memory_gb: "Memory allocated for the task in GB"
    num_gpus: "Number of GPUs allocated for the task"
    gpu_enabled: "Whether GPU acceleration is requested for the task"
    docker_image: "Container image URI providing NVIDIA Clara Parabricks"
  }

  input {
    File chimeric_junction
    Directory genome_lib_dir
    String output_prefix = "starfusion_out"
    Array[String]? extra_args
    Int cpu_cores = 8
    Int memory_gb = 32
    Int num_gpus = 1
    Boolean gpu_enabled = true
    String docker_image = "nvcr.io/nvidia/clara/clara-parabricks:4.8.0-1"
  }

  command <<<
    set -eo pipefail

    extra_args_arr=(~{sep(" ", quote(select_first([extra_args, []])))})

    cmd=(
      pbrun starfusion
      --chimeric-junction "~{chimeric_junction}"
      --genome-lib-dir "~{genome_lib_dir}"
      --output-dir "~{output_prefix}"
      --num-threads "~{cpu_cores}"
    )

    cmd+=("${extra_args_arr[@]}")

    "${cmd[@]}"

    # Dereference symlinks created by STAR-Fusion so sprocket's sandbox
    # does not reject links pointing outside the work directory.
    find "~{output_prefix}" -type l | while IFS= read -r link; do
      cp --dereference "${link}" "${link}.deref" && mv "${link}.deref" "${link}"
    done
  >>>

  output {
    Directory out_dir = "~{output_prefix}"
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
