#!/bin/bash

# ==============================================================================
# Script 3: 03_summarize_and_check.sh
# Purpose: Check trimmed output files and build a read survival summary TSV
#          for one run or multiple comma-separated runs (e.g., run1,run2).
#          Optionally display all samples or a single sample via menu/argument.
# Created by: Margarida Gomes
# Usage:
#   ./03_summarize_and_check.sh <run_name[,run2,...]> [menu | <sample_id>]
# Examples:
#   ./03_summarize_and_check.sh run1               # Builds summary_run1.tsv
#   ./03_summarize_and_check.sh run1,run2          # Builds summary_run1_run2.tsv
#   ./03_summarize_and_check.sh run1,run2 menu     # Opens menu for multi-run table
#   ./03_summarize_and_check.sh run1,run2 SCw13    # Builds TSV & shows SCw13
# ==============================================================================

yourname="$USER"                                    ## adjust to your path if needed
project_dir="$HOME/Project_ibbc_$yourname"

if [ $# -lt 1 ]; then
    echo "Usage: $0 <run_name[,run2,...]> [menu | <sample_id>]"
    echo "Example: $0 run1"
    echo "Example: $0 run1,run2"
    echo "Example: $0 run1,run2 menu"
    exit 1
fi

runs_input="$1"
arg2="${2:-file_only}"

# Convert comma-separated runs into an array and build a safe file label
IFS=',' read -r -a runs_array <<< "$runs_input"
run_label=$(printf "%s_" "${runs_array[@]}")
run_label="${run_label%_}"

summary_file="$project_dir/results/summary_${run_label}.tsv"
log_dir="$project_dir/logs"
mkdir -p "$log_dir" "$project_dir/results"

timestamp=$(date +"%Y%m%d_%H%M%S")
log_file="$log_dir/03_summarize_and_check_${run_label}_${timestamp}.log"

write_log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$log_file"
}

# Print the summary TSV cleanly to the terminal (ALL samples or one sample_id)
show_table() {
    local target_sample="${1:-ALL}"

    if [ ! -f "$summary_file" ]; then
        write_log "ERROR: Summary file not found: $summary_file"
        return 1
    fi

    echo ""
    if [ "$target_sample" = "ALL" ]; then
        if command -v column >/dev/null 2>&1; then
            column -t -s $'\t' "$summary_file"
        else
            cat "$summary_file"
        fi
    else
        local header_line
        local match_lines
        header_line=$(head -n 1 "$summary_file")
        match_lines=$(awk -F'\t' -v s="$target_sample" '$1 == s' "$summary_file")

        if [ -z "$match_lines" ]; then
            echo "No row found for sample '$target_sample' in $summary_file"
            return 1
        fi

        if command -v column >/dev/null 2>&1; then
            { printf "%s\n%s\n" "$header_line" "$match_lines"; } | column -t -s $'\t'
        else
            printf "%s\n%s\n" "$header_line" "$match_lines"
        fi
    fi
    echo ""
}

# Check trimmed files across one or more runs and write a combined TSV summary
make_summary() {
    write_log "Checking Trimmomatic outputs and building summary for runs: ${runs_array[*]}..."
    printf "sample_id\trun_name\tinput_pairs\tboth_surviving\tpct_both_surviving\tdropped\tfiles_ok\n" > "$summary_file"

    local total_logs=0
    local missing_count=0

    for current_run in "${runs_array[@]}"; do
        # Trim accidental whitespace around run names
        current_run="${current_run#"${current_run%%[![:space:]]*}"}"
        current_run="${current_run%"${current_run##*[![:space:]]}"}"
        [ -z "$current_run" ] && continue

        local trim_out="$project_dir/results/trimmomatic/$current_run"

        if [ ! -d "$trim_out" ]; then
            write_log "WARNING: Trimmomatic folder not found for run '$current_run': $trim_out"
            continue
        fi

        for tlog in "$trim_out"/*_trimmomatic.log; do
            if [ ! -f "$tlog" ]; then
                continue
            fi

            total_logs=$((total_logs + 1))
            base_log=$(basename "$tlog")
            sample_id="${base_log%_trimmomatic.log}"

            p1="$trim_out/${sample_id}_1P.fastq.gz"
            p2="$trim_out/${sample_id}_2P.fastq.gz"

            # Check that both paired output files exist and are not empty (-s)
            if [ -s "$p1" ] && [ -s "$p2" ]; then
                files_ok="YES"
            else
                files_ok="NO"
                missing_count=$((missing_count + 1))
                write_log "WARNING: Missing or empty trimmed files for $sample_id (run: $current_run)"
            fi

            # Extract numbers from Trimmomatic log summary line
            line=$(grep "Input Read Pairs:" "$tlog" | tail -n 1)
            if [ -n "$line" ]; then
                in_pairs=$(echo "$line" | sed -E 's/.*Input Read Pairs: ([0-9]+).*/\1/')
                both_surv=$(echo "$line" | sed -E 's/.*Both Surviving: ([0-9]+) \(([0-9.]+)%\).*/\1/')
                pct_surv=$(echo "$line" | sed -E 's/.*Both Surviving: ([0-9]+) \(([0-9.]+)%\).*/\2/')
                dropped=$(echo "$line" | sed -E 's/.*Dropped: ([0-9]+).*/\1/')
            else
                in_pairs="NA"
                both_surv="NA"
                pct_surv="NA"
                dropped="NA"
            fi

            printf "%s\t%s\t%s\t%s\t%s\t%s\t%s\n" \
                "$sample_id" "$current_run" "$in_pairs" "$both_surv" "$pct_surv" "$dropped" "$files_ok" >> "$summary_file"
        done
    done

    if [ "$total_logs" -eq 0 ]; then
        write_log "WARNING: No *_trimmomatic.log files found across runs: ${runs_array[*]}"
    fi

    write_log "Summary table created: $summary_file"
    write_log "Samples checked: $total_logs | Missing/empty outputs: $missing_count"
}

run_menu() {
    while true; do
        echo ""
        echo "Choose an action for runs '${runs_array[*]}':"
        echo "  1) Build/refresh summary table and view ALL samples"
        echo "  2) View summary table for ONE specific sample"
        echo "  3) Exit"
        read -rp "Enter choice [1-3]: " choice

        case "$choice" in
            1)
                make_summary
                show_table "ALL"
                ;;
            2)
                read -rp "Enter sample ID (example: SCw13): " one_sample
                if [ -z "$one_sample" ]; then
                    echo "Sample ID cannot be empty."
                else
                    if [ ! -f "$summary_file" ]; then
                        make_summary
                    fi
                    show_table "$one_sample"
                fi
                ;;
            3)
                echo "Exiting."
                break
                ;;
            *)
                echo "Invalid choice. Please enter a number from 1 to 3."
                ;;
        esac
    done
}

# Dispatch mode
if [ "$arg2" = "file_only" ]; then
    make_summary
elif [ "$arg2" = "menu" ]; then
    run_menu
else
    make_summary
    show_table "$arg2"
fi
