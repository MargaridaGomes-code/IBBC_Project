# IBBC Sequencing QC and Trimming Pipeline

**Author:** Margarida Gomes

Bash pipeline to set up project directories, run quality control and adapter trimming, and summarize read survival across one or more sequencing runs.

---

## Project Structure

```text
Project_ibbc_fc56637/
  raw_data/                      Raw input data / sequencing files
  scripts/
    01_setup_dirs.sh             Create project directories and prepare workspace
    02_qc_and_trim.sh            Trim reads with Trimmomatic and run FastQC
    03_summarize_and_check.sh    Check trimmed files and build read-survival TSV summary
  results/
    fastqc_raw/<run_name>/       FastQC reports for raw reads
    trimmomatic/<run_name>/      Trimmed FASTQ files (*_1P.fastq.gz, *_2P.fastq.gz) and logs
    fastqc_trimmed/<run_name>/   FastQC reports for trimmed reads
    multiqc/                     MultiQC aggregated reports
    summary_<run_label>.tsv      Read survival summary table
  logs/                          Timestamped log files for all scripts
```
---

## Setup

Scripts are already executable (-rwxr-xr-x). If needed, run:

```bash
chmod +x scripts/01_setup_dirs.sh scripts/02_qc_and_trim.sh scripts/03_summarize_and_check.sh
```
---

## Usage

1. Set up directories (01_setup_dirs.sh)
Creates the required project folders for your workspace.

```bash
./01_setup_dirs.sh
```

2. Quality control and trimming (02_qc_and_trim.sh)
Runs Trimmomatic and FastQC for a run (all samples, one sample, or menu).

```bash
./02_qc_and_trim.sh <run_name> [ALL | <sample_id> | menu]
```

3. Check outputs and summarize results (03_summarize_and_check.sh)
Checks that trimmed _1P and _2P files exist and are not empty, reads counts from Trimmomatic logs, and writes results/summary_<run_label>.tsv.

```bash
./03_summarize_and_check.sh <run_name[,run2,...]> [menu | <sample_id>]
```

Examples:
```bash
./03_summarize_and_check.sh run1              # Build summary_run1.tsv only
./03_summarize_and_check.sh run1,run2         # Combine run1 and run2 into summary_run1_run2.tsv
./03_summarize_and_check.sh run1 menu         # Open menu to view all samples or one sample
./03_summarize_and_check.sh run1 SCw13        # Build summary and show only SCw13
```
