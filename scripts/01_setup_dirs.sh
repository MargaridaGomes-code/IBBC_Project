#!/bin/bash

# ==============================================================================
# Script 1: 01_setup_dirs.sh
# Purpose: Create the project directory structure inside your home folder
#          (~/Project_ibbc_yourname) and write actions to a log file.
# Created by: Margarida Gomes
# ==============================================================================

# Base project folder in your home directory (replace "yourname" if needed)
yourname="$USER"                                    ## adjust to your path if needed
project_dir="$HOME/Project_ibbc_$yourname"          ## adjust to your path
log_dir="$project_dir/logs"
config_dir="$project_dir/config"

# Create the logs folder first so we can record everything that happens
if [ ! -d "$log_dir" ]; then
    mkdir -p "$log_dir"
fi

# Create a log file with date and time so each run keeps its own record
timestamp=$(date +"%Y%m%d_%H%M%S")
log_file="$log_dir/01_setup_dirs_${timestamp}.log"

# Function that prints a message to the screen AND appends it to the log file
write_log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$log_file"
}

write_log "Starting setup for project directory: $project_dir"

# Helper function to check if a directory exists; if not, create it
make_dir_if_missing() {
    local target_dir="$1"
    if [ -d "$target_dir" ]; then
        write_log "Directory already exists: $target_dir"
    else
        write_log "Directory does not exist, creating it: $target_dir"
        mkdir -p "$target_dir"
    fi
}

# Create all folders needed for raw data, scripts, config, logs, and results
make_dir_if_missing "$project_dir"
make_dir_if_missing "$project_dir/scripts"
make_dir_if_missing "$config_dir"
make_dir_if_missing "$log_dir"
make_dir_if_missing "$project_dir/raw_data"
make_dir_if_missing "$project_dir/results"
make_dir_if_missing "$project_dir/results/fastqc_raw"
make_dir_if_missing "$project_dir/results/trimmomatic"
make_dir_if_missing "$project_dir/results/fastqc_trimmed"
make_dir_if_missing "$project_dir/results/multiqc"

# Create a simple settings file if it does not exist yet
conf_file="$config_dir/pipeline.conf"
if [ -f "$conf_file" ]; then
    write_log "Config file already exists: $conf_file"
else
    write_log "Config file does not exist, creating default: $conf_file"
    cat << 'EOF' > "$conf_file"
# ==============================================================================
# Settings file for paired-end FASTQ QC and trimming
# Edit these variables to rerun with new parameters or use on another dataset
# ==============================================================================

raw_dir="$HOME/Project_ibbc_$USER/raw_data"   ## adjust to your raw FASTQ folder
r1_suffix="_R1.fastq.gz"
r2_suffix="_R2.fastq.gz"
threads=4

# Trimmomatic settings (change these when rerunning to improve quality)
adapters="/usr/share/trimmomatic/TruSeq3-PE.fa"  ## adjust to your adapter file
leading=3
trailing=3
slidingwindow="4:15"
minlen=36
EOF
fi

write_log "Setup finished. Log saved in: $log_file"
