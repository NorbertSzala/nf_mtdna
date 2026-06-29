#!/usr/bin/env bash
set -u
set -o pipefail

ROOT="$(pwd)"
OUT_ROOT="${ROOT}/results/adversarial_$(date +%Y%m%d_%H%M%S)"
LOG_DIR="${OUT_ROOT}/logs"
mkdir -p "${LOG_DIR}"

pass_expected() {
  local name="$1"; shift
  echo "[EXPECT PASS] ${name}"
  "$@" > "${LOG_DIR}/${name}.log" 2>&1
  local code=$?
  if [[ ${code} -eq 0 ]]; then echo "PASS ${name}"; else echo "FAIL ${name}; see ${LOG_DIR}/${name}.log"; fi
}

fail_expected() {
  local name="$1"; shift
  echo "[EXPECT FAIL] ${name}"
  "$@" > "${LOG_DIR}/${name}.log" 2>&1
  local code=$?
  if [[ ${code} -ne 0 ]]; then echo "PASS ${name} failed as expected"; else echo "FAIL ${name}; command unexpectedly passed"; fi
}

# Static checks.
pass_expected static_python_compile python3 -m py_compile bin/bam_qc.py bin/fastq_qc_classify.py bin/render_mitosalt_config.py bin/validate_samplesheet.py
pass_expected static_json_nextflow_schema python3 -m json.tool assets/nextflow_schema.json
pass_expected static_json_input_schema python3 -m json.tool assets/schema_input.json

# Validator negative controls.
fail_expected validator_duplicate_sample python3 bin/validate_samplesheet.py adversarial_tests/samplesheets/bad_duplicate_sample.csv
fail_expected validator_same_fastq python3 bin/validate_samplesheet.py adversarial_tests/samplesheets/bad_same_fastq.csv
fail_expected validator_invalid_sample_id python3 bin/validate_samplesheet.py adversarial_tests/samplesheets/bad_invalid_sample_id.csv

# Positive smoke test: this is the baseline that should pass.
pass_expected nf_smoke_mity_bam_qc nextflow run main.nf \
  -profile docker,test \
  --input adversarial_tests/samplesheets/good_tiny_mity_bam_qc.csv \
  --out_dir "${OUT_ROOT}/smoke_mity_bam_qc" \
  --run_mity true \
  --run_mitopore false \
  --run_mitosalt false \
  --run_mitohpc false \
  --run_mitoanalyzer false \
  --run_mtdna_server_2 false \
  --auto_bam_qc true \
  -ansi-log false \
  -resume

# Negative/fragility tests.
fail_expected nf_no_tools_selected nextflow run main.nf \
  -profile docker,test \
  --input adversarial_tests/samplesheets/no_tools_selected.csv \
  --out_dir "${OUT_ROOT}/no_tools" \
  --run_mity false --run_mitopore false --run_mitosalt false \
  --run_mitohpc false --run_mitoanalyzer false --run_mtdna_server_2 false \
  -ansi-log false

fail_expected nf_mitosalt_unknown_assay nextflow run main.nf \
  -profile docker,test \
  --input adversarial_tests/samplesheets/bad_unknown_assay_mitosalt.csv \
  --out_dir "${OUT_ROOT}/mitosalt_unknown" \
  --run_mity false --run_mitopore false --run_mitosalt true \
  --run_mitohpc false --run_mitoanalyzer false --run_mtdna_server_2 false \
  --auto_fastq_qc false \
  -ansi-log false

fail_expected nf_mtdna_server_tiny_invalid_contig_length nextflow run main.nf \
  -profile docker,test \
  --input adversarial_tests/samplesheets/mtdna_server_tiny_invalid_contig_length.csv \
  --out_dir "${OUT_ROOT}/mtdna_server_invalid_contig" \
  --run_mity false --run_mitopore false --run_mitosalt false \
  --run_mitohpc false --run_mitoanalyzer false --run_mtdna_server_2 true \
  --auto_bam_qc true \
  -ansi-log false \
  -resume

fail_expected nf_mitohpc_tiny_wgs_expected_skip_or_fail nextflow run main.nf \
  -profile docker,test \
  --input adversarial_tests/samplesheets/mitohpc_tiny_wgs_should_skip.csv \
  --out_dir "${OUT_ROOT}/mitohpc_tiny" \
  --run_mity false --run_mitopore false --run_mitosalt false \
  --run_mitohpc true --run_mitoanalyzer false --run_mtdna_server_2 false \
  --auto_bam_qc true \
  -ansi-log false \
  -resume

# MitoPore negative and best-effort check.
fail_expected nf_mitopore_indel_strict_may_fail nextflow run main.nf \
  -profile docker,test \
  --input adversarial_tests/samplesheets/mitopore_tiny_indel_optional_check.csv \
  --out_dir "${OUT_ROOT}/mitopore_strict" \
  --run_mity false --run_mitopore true --run_mitosalt false \
  --run_mitohpc false --run_mitoanalyzer false --run_mtdna_server_2 false \
  --mitopore_input_policy assay_aware --mitopore_data_type illumina \
  --mitopore_run_snv false --mitopore_run_indel true --mitopore_indel_optional false \
  -ansi-log false \
  -resume

pass_expected nf_mitopore_indel_optional_best_effort nextflow run main.nf \
  -profile docker,test \
  --input adversarial_tests/samplesheets/mitopore_tiny_indel_optional_check.csv \
  --out_dir "${OUT_ROOT}/mitopore_optional" \
  --run_mity false --run_mitopore true --run_mitosalt false \
  --run_mitohpc false --run_mitoanalyzer false --run_mtdna_server_2 false \
  --mitopore_input_policy assay_aware --mitopore_data_type illumina \
  --mitopore_run_snv false --mitopore_run_indel true --mitopore_indel_optional true \
  -ansi-log false \
  -resume

echo "Logs: ${LOG_DIR}"
