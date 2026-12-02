#!/bin/bash

# ==============================================================================
# Script 2: 02_qc_and_trim.sh
# Purpose: Process paired-end FASTQ samples (supports 100+ samples, parameter
#          reruns in separate folders and automatic Conda environment activation).
# Created by: Margarida Gomes
# Usage:
#   ./02_qc_and_trim.sh <run_name> [sample_id_or_ALL] [config_file]
# Examples:
#   Single sample: ./02_qc_and_trim.sh run1 SAMPLE_001
#   Full 100+ sample dataset:       ./02_qc_and_trim.sh run1 ALL
#   Rerun with new parameters:      ./02_qc_and_trim.sh run2 ALL
# ==============================================================================

yourname="$USER"                                    ## adjust to your path if needed
project_dir="$HOME/Project_ibbc_$yourname"
default_conf="$project_dir/config/pipeline.conf"

# Check that at least 1 argument (<run_name>) is provided
if [ $# -lt 1 ]; then
    echo "Usage: $0 <run_name> [sample_id_or_ALL] [config_file]"
    echo "Example for 1 sample: $0 run1 SAMPLE_001"
    echo "Example for full batch (100+ samples): $0 run1 ALL"
    exit 1
fi

run_name="$1"
sample_choice="${2:-ALL}"                          # "ALL" runs all samples; or give one sample ID
conf_file="${3:-$default_conf}"

# Check that the configuration file exists and load its variables
if [ -f "$conf_file" ]; then
    source "$conf_file"
else
    echo "Config file not found: $conf_file"
    exit 1
fi

# Activate the Conda environment specified in pipeline.conf (defaults to tools_qc)
env_to_use="${conda_env:-tools_qc}"
if command -v conda >/dev/null 2>&1; then
    eval "$(conda shell.bash hook)"
    conda activate "$env_to_use"
fi

# Use the base folders created by 01_setup_dirs.sh and place <run_name> inside each
fastqc_raw_out="$project_dir/results/fastqc_raw/$run_name"
trim_out="$project_dir/results/trimmomatic/$run_name"
fastqc_trim_out="$project_dir/results/fastqc_trimmed/$run_name"
multiqc_out="$project_dir/results/multiqc/$run_name"
log_dir="$project_dir/logs"

mkdir -p "$fastqc_raw_out" "$trim_out" "$fastqc_trim_out" "$multiqc_out" "$log_dir"

# Create a timestamped log file and mirror all terminal output into it
timestamp=$(date +"%Y%m%d_%H%M%S")
log_file="$log_dir/02_qc_and_trim_${run_name}_${timestamp}.log"
exec > >(tee -a "$log_file") 2>&1


# Function to print timestamped log messages
log_msg() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

log_msg "=== Starting QC and Trimming (run_name=$run_name, sample_choice=$sample_choice) ==="
log_msg "Active Conda environment: ${CONDA_DEFAULT_ENV:-none}"
log_msg "Using config file: $conf_file"
log_msg "Raw FASTQ directory: $raw_dir"
log_msg "Parameters: threads=$threads, leading=$leading, trailing=$trailing, slidingwindow=$slidingwindow, minlen=$minlen"

# Check that raw_dir exists
if [ ! -d "$raw_dir" ]; then
    log_msg "ERROR: Raw data directory does not exist: $raw_dir"
    exit 1
fi

# Function to run FastQC, Trimmomatic, and post-trim FastQC on one paired-end sample
process_sample() {
    local sample_id="$1"
    local r1_file="$2"
    local r2_file="$3"

    # Check that both R1 and R2 files exist
    if [ ! -f "$r1_file" ]; then
        log_msg "ERROR: R1 file missing for $sample_id ($r1_file)"
        return 1
    fi

    if [ ! -f "$r2_file" ]; then
        log_msg "ERROR: R2 file missing for $sample_id ($r2_file)"
        return 1
    fi

    log_msg "--- Processing sample: $sample_id ---"

  # Step 1: FastQC on raw reads
    log_msg "[$sample_id] Running FastQC on raw reads..."
    fastqc -t "$threads" --outdir "$fastqc_raw_out" "$r1_file" "$r2_file"

  # Step 2: Trimmomatic on paired-end reads
    # _1P / _2P keep surviving paired mates; _1U / _2U keep surviving single mates
    out_1p="$trim_out/${sample_id}_1P.fastq.gz"
    out_1u="$trim_out/${sample_id}_1U.fastq.gz"
    out_2p="$trim_out/${sample_id}_2P.fastq.gz"
    out_2u="$trim_out/${sample_id}_2U.fastq.gz"
    sample_log="$trim_out/${sample_id}_trimmomatic.log"

    log_msg "[$sample_id] Running Trimmomatic..."
    if [ -f "$adapters" ]; then
        trimmomatic PE -threads "$threads" -phred33 \
            "$r1_file" "$r2_file" \
            "$out_1p" "$out_1u" \
            "$out_2p" "$out_2u" \
            ILLUMINACLIP:"$adapters":2:30:10 \
            LEADING:"$leading" \
            TRAILING:"$trailing" \
            SLIDINGWINDOW:"$slidingwindow" \
            MINLEN:"$minlen" \
            2>&1 | tee "$sample_log"
    else
        log_msg "Adapter file not found ($adapters), running Trimmomatic without ILLUMINACLIP"
        trimmomatic PE -threads "$threads" -phred33 \
            "$r1_file" "$r2_file" \
            "$out_1p" "$out_1u" \
            "$out_2p" "$out_2u" \
            LEADING:"$leading" \
            TRAILING:"$trailing" \
            SLIDINGWINDOW:"$slidingwindow" \
            MINLEN:"$minlen" \
            2>&1 | tee "$sample_log"
    fi

  # Step 3: FastQC on trimmed paired reads
    log_msg "[$sample_id] Running FastQC on trimmed paired reads..."
    fastqc -t "$threads" --outdir "$fastqc_trim_out" "$out_1p" "$out_2p"

    log_msg "[$sample_id] Done."
}

count_found=0
count_processed=0

# Loop over all R1 files in raw_dir (scales cleanly to 100+ samples)
for r1_path in "$raw_dir"/*"$r1_suffix"; do
    # Skip if the glob did not match any actual file
    if [ ! -f "$r1_path" ]; then
        continue
    fi

    base_name=$(basename "$r1_path")
    sample_id="${base_name%"$r1_suffix"}"
    r2_path="$raw_dir/${sample_id}${r2_suffix}"

    # If a single sample was requested, skip all other samples
    if [ "$sample_choice" != "ALL" ] && [ "$sample_id" != "$sample_choice" ]; then
        continue
    fi

    count_found=$((count_found + 1))
    process_sample "$sample_id" "$r1_path" "$r2_path"
    count_processed=$((count_processed + 1))
done

if [ "$count_found" -eq 0 ]; then
    log_msg "WARNING: No matching samples found for sample_choice='$sample_choice' in '$raw_dir'"
    exit 1
fi

# Step 4: MultiQC combines raw and trimmed FastQC results into one summary report
log_msg "Running MultiQC..."
multiqc --force -o "$multiqc_out" "$fastqc_raw_out" "$fastqc_trim_out"

log_msg "=== Finished run '$run_name'. Samples processed: $count_processed ==="
log_msg "Log file saved at: $log_file"

# Deactivate the Conda environment when finished
if command -v conda >/dev/null 2>&1 && [ -n "${CONDA_DEFAULT_ENV:-}" ]; then
    conda deactivate
fi
