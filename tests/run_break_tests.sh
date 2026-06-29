#!/usr/bin/env bash
set -u
set -o pipefail

# bash tests/run_break_tests.sh all
# bash tests/run_break_tests.sh quick

MODE="${1:-quick}"

ROOT_DIR="$(pwd)"
DATA_DIR="${DATA_DIR:-/ngs/norbert/test_data}"
LOCAL_CONFIG="${LOCAL_CONFIG:-conf/local.config}"

STAMP="$(date +%Y%m%d_%H%M%S)"
OUT_DIR="${ROOT_DIR}/results/manual_break_tests/${STAMP}"
LOG_DIR="${OUT_DIR}/logs"
SHEET_DIR="${OUT_DIR}/sheets"
FAKE_DIR="${OUT_DIR}/fake_data"
SUMMARY="${OUT_DIR}/summary.tsv"

mkdir -p "${LOG_DIR}" "${SHEET_DIR}" "${FAKE_DIR}"

printf "test\tstatus\texit_code\tnote\n" > "${SUMMARY}"

record() {
    local name="$1"
    local status="$2"
    local code="$3"
    local note="$4"
    printf "%s\t%s\t%s\t%s\n" "${name}" "${status}" "${code}" "${note}" >> "${SUMMARY}"
}

run_pass() {
    local name="$1"
    local cmd="$2"
    local log="${LOG_DIR}/${name}.log"

    echo "[RUN PASS] ${name}"
    bash -lc "${cmd}" > "${log}" 2>&1
    local code=$?

    if [[ ${code} -eq 0 ]]; then
        record "${name}" "PASS" "${code}" "command passed as expected"
    else
        record "${name}" "FAIL" "${code}" "expected pass; see logs/${name}.log"
    fi
}

run_fail() {
    local name="$1"
    local cmd="$2"
    local log="${LOG_DIR}/${name}.log"

    echo "[RUN FAIL] ${name}"
    bash -lc "${cmd}" > "${log}" 2>&1
    local code=$?

    if [[ ${code} -ne 0 ]]; then
        record "${name}" "PASS" "${code}" "command failed as expected"
    else
        record "${name}" "FAIL" "${code}" "expected failure but command passed"
    fi
}

run_any() {
    local name="$1"
    local cmd="$2"
    local log="${LOG_DIR}/${name}.log"

    echo "[RUN ANY] ${name}"
    bash -lc "${cmd}" > "${log}" 2>&1
    local code=$?

    record "${name}" "INFO" "${code}" "command finished; inspect routing assertions"
}

assert_grep() {
    local name="$1"
    local pattern="$2"
    local file="$3"

    if grep -Eq "${pattern}" "${file}"; then
        record "${name}" "PASS" "0" "pattern found: ${pattern}"
    else
        record "${name}" "FAIL" "1" "pattern missing: ${pattern}"
    fi
}

assert_not_grep() {
    local name="$1"
    local pattern="$2"
    local file="$3"

    if grep -Eq "${pattern}" "${file}"; then
        record "${name}" "FAIL" "1" "unexpected pattern found: ${pattern}"
    else
        record "${name}" "PASS" "0" "pattern absent as expected: ${pattern}"
    fi
}

require_file_or_skip() {
    local path="$1"
    local label="$2"

    if [[ ! -e "${path}" ]]; then
        record "${label}" "SKIP" "0" "missing required file: ${path}"
        return 1
    fi

    return 0
}

echo "Manual break tests started: ${STAMP}"
echo "Output directory: ${OUT_DIR}"

# ------------------------------------------------------------------------------
# Static tests
# ------------------------------------------------------------------------------

run_pass "static_python_compile" \
    "python3 -m py_compile bin/*.py"

run_pass "static_json_schema" \
    "python3 -m json.tool assets/schema_input.json > /dev/null && python3 -m json.tool assets/nextflow_schema.json > /dev/null"

run_pass "static_nextflow_config_docker" \
    "nextflow -c ${LOCAL_CONFIG} config . -profile docker > ${LOG_DIR}/resolved_docker.config"

run_pass "static_nextflow_config_test" \
    "nextflow -c ${LOCAL_CONFIG} config . -profile docker,test > ${LOG_DIR}/resolved_docker_test.config"

grep -RInE 'TODO|FIXME|/ngs/norbert|bitbucket|version\\.yml|Mtiosalt|sampleshee|prerequ|neccess|becouse|overiew|founf|GRCH38|readlink|run_mitoAnalyzer|run_mitoHPC' . \
    --exclude-dir=.git \
    --exclude-dir=work \
    --exclude-dir=results \
    --exclude='*.zip' \
    > "${LOG_DIR}/static_repo_risks.log" 2>&1 || true

record "static_repo_risks" "INFO" "0" "see logs/static_repo_risks.log"

# ------------------------------------------------------------------------------
# Direct validator tests with fake files
# ------------------------------------------------------------------------------

touch "${FAKE_DIR}/R1.fastq.gz"
touch "${FAKE_DIR}/R2.fastq.gz"
touch "${FAKE_DIR}/sample.bam"
touch "${FAKE_DIR}/sample.cram"

cat > "${SHEET_DIR}/validator_good.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
fq_ok,fastq,mt_enriched,${FAKE_DIR}/R1.fastq.gz,${FAKE_DIR}/R2.fastq.gz,,,,,
bam_ok,bam,wgs,,,${FAKE_DIR}/sample.bam,,,
cram_ok,cram,wgs,,,,,${FAKE_DIR}/sample.cram,
CSV

cat > "${SHEET_DIR}/validator_bad_duplicate.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
dup,fastq,wgs,${FAKE_DIR}/R1.fastq.gz,${FAKE_DIR}/R2.fastq.gz,,,,,
dup,bam,wgs,,,${FAKE_DIR}/sample.bam,,,
CSV

cat > "${SHEET_DIR}/validator_bad_same_fastq.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
same,fastq,wgs,${FAKE_DIR}/R1.fastq.gz,${FAKE_DIR}/R1.fastq.gz,,,,,
CSV

cat > "${SHEET_DIR}/validator_bad_assay.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
bad_assay,fastq,genome,${FAKE_DIR}/R1.fastq.gz,${FAKE_DIR}/R2.fastq.gz,,,,,
CSV

cat > "${SHEET_DIR}/validator_bad_explicit_bai.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
bad_bai,bam,wgs,,,${FAKE_DIR}/sample.bam,${FAKE_DIR}/missing.bam.bai,,
CSV

run_pass "validator_good_bam_cram_without_index" \
    "python3 bin/validate_samplesheet.py ${SHEET_DIR}/validator_good.csv"

run_fail "validator_bad_duplicate" \
    "python3 bin/validate_samplesheet.py ${SHEET_DIR}/validator_bad_duplicate.csv"

run_fail "validator_bad_same_fastq" \
    "python3 bin/validate_samplesheet.py ${SHEET_DIR}/validator_bad_same_fastq.csv"

run_fail "validator_bad_assay" \
    "python3 bin/validate_samplesheet.py ${SHEET_DIR}/validator_bad_assay.csv"

run_fail "validator_bad_explicit_bai" \
    "python3 bin/validate_samplesheet.py ${SHEET_DIR}/validator_bad_explicit_bai.csv"

# ------------------------------------------------------------------------------
# MitoSAlt config renderer
# ------------------------------------------------------------------------------

run_pass "mitosalt_render_wgs" \
    "bin/render_mitosalt_config.py --template assets/mitosalt/config_human.txt --output ${OUT_DIR}/mitosalt_wgs.config --assay-type wgs && grep -E '^enriched = no|^nu_mt = yes|^o_mt = yes' ${OUT_DIR}/mitosalt_wgs.config"

run_pass "mitosalt_render_mt_enriched" \
    "bin/render_mitosalt_config.py --template assets/mitosalt/config_human.txt --output ${OUT_DIR}/mitosalt_mt_enriched.config --assay-type mt_enriched && grep -E '^enriched = yes|^nu_mt = no|^o_mt = yes' ${OUT_DIR}/mitosalt_mt_enriched.config"

run_fail "mitosalt_render_bad_assay" \
    "bin/render_mitosalt_config.py --template assets/mitosalt/config_human.txt --output ${OUT_DIR}/mitosalt_bad.config --assay-type exome"

# ------------------------------------------------------------------------------
# Stop here for quick mode
# ------------------------------------------------------------------------------

if [[ "${MODE}" == "quick" ]]; then
    echo "Quick tests finished."
    column -t -s $'\t' "${SUMMARY}" || cat "${SUMMARY}"
    exit 0
fi

# ------------------------------------------------------------------------------
# Integration tests with local real data
# ------------------------------------------------------------------------------

R1_MT="${DATA_DIR}/314124RS_Cent136_UM_krz_mal_0_1.1.fastq.gz"
R2_MT="${DATA_DIR}/314124RS_Cent136_UM_krz_mal_0_1.2.fastq.gz"
R1_WGS="${DATA_DIR}/309978MK_Cent126_UM_moc_fem_150_1.1.fastq.gz"
R2_WGS="${DATA_DIR}/309978MK_Cent126_UM_moc_fem_150_1.2.fastq.gz"
BAM_WGS="${DATA_DIR}/314124RS_fq.bam"
CRAM_WGS="${DATA_DIR}/314017IS_1pct.cram"

INTEGRATION_READY=true
for f in "${R1_MT}" "${R2_MT}" "${R1_WGS}" "${R2_WGS}" "${BAM_WGS}" "${CRAM_WGS}"; do
    if [[ ! -e "${f}" ]]; then
        record "integration_input_check" "SKIP" "0" "missing ${f}"
        INTEGRATION_READY=false
    fi
done

if [[ "${INTEGRATION_READY}" != "true" ]]; then
    echo "Integration tests skipped because input files are missing."
    column -t -s $'\t' "${SUMMARY}" || cat "${SUMMARY}"
    exit 0
fi

cat > "${SHEET_DIR}/mitopore_mt_enriched_fastq.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
mt_fastq,fastq,mt_enriched,${R1_MT},${R2_MT},,,, 
CSV

cat > "${SHEET_DIR}/mitopore_wgs_fastq.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
wgs_fastq,fastq,wgs,${R1_WGS},${R2_WGS},,,, 
CSV

cat > "${SHEET_DIR}/mitopore_wgs_bam_no_bai.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
wgs_bam,bam,wgs,,,${BAM_WGS},,,
CSV

cat > "${SHEET_DIR}/mitopore_mt_enriched_bam.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
mt_bam,bam,mt_enriched,,,${BAM_WGS},,,
CSV

cat > "${SHEET_DIR}/mitosalt_wgs_fastq.csv" <<CSV
sample,input_type,assay_type,fastq_1,fastq_2,bam,bai,cram,crai
mitosalt_wgs,fastq,wgs,${R1_WGS},${R2_WGS},,,, 
CSV

# MitoPore-only, mt-enriched FASTQ: should not map to BAM or extract MT.
run_any "nf_mitopore_mt_enriched_fastq_assay_aware" \
"nextflow run main.nf -profile docker -c ${LOCAL_CONFIG} \
 --input ${SHEET_DIR}/mitopore_mt_enriched_fastq.csv \
 --out_dir ${OUT_DIR}/nf_mitopore_mt_enriched_fastq \
 --run_mitopore true \
 --mitopore_input_policy assay_aware \
 --mitopore_data_type illumina \
 --mitopore_run_snv false \
 --mitopore_run_indel true \
 --run_mitosalt false \
 --run_mity false \
 --run_mitohpc false \
 --run_mitoanalyzer false \
 --run_mtdna_server_2 false \
 -ansi-log false"

assert_not_grep "route_mt_fastq_no_fastq_to_bam" "FASTQ_TO_BAM" "${LOG_DIR}/nf_mitopore_mt_enriched_fastq_assay_aware.log"
assert_not_grep "route_mt_fastq_no_extract_mt" "EXTRACT_MTDNA_FROM_BAM" "${LOG_DIR}/nf_mitopore_mt_enriched_fastq_assay_aware.log"
assert_not_grep "route_mt_fastq_no_mitosalt" "RUN_MITOSALT|MITOSALT" "${LOG_DIR}/nf_mitopore_mt_enriched_fastq_assay_aware.log"
assert_not_grep "route_mt_fastq_no_mtdnaserver" "RUN_MTDNA_SERVER_2|MTDNA_SERVER_2" "${LOG_DIR}/nf_mitopore_mt_enriched_fastq_assay_aware.log"

# MitoPore-only, WGS FASTQ: should map, extract MT, convert MT-BAM to FASTQ.
run_any "nf_mitopore_wgs_fastq_assay_aware" \
"nextflow run main.nf -profile docker -c ${LOCAL_CONFIG} \
 --input ${SHEET_DIR}/mitopore_wgs_fastq.csv \
 --out_dir ${OUT_DIR}/nf_mitopore_wgs_fastq \
 --run_mitopore true \
 --mitopore_input_policy assay_aware \
 --mitopore_data_type illumina \
 --mitopore_run_snv false \
 --mitopore_run_indel true \
 --run_mitosalt false \
 --run_mity false \
 --run_mitohpc false \
 --run_mitoanalyzer false \
 --run_mtdna_server_2 false \
 -ansi-log false"

assert_grep "route_wgs_fastq_has_fastq_to_bam" "FASTQ_TO_BAM" "${LOG_DIR}/nf_mitopore_wgs_fastq_assay_aware.log"
assert_grep "route_wgs_fastq_has_extract_mt" "EXTRACT_MTDNA_FROM_BAM" "${LOG_DIR}/nf_mitopore_wgs_fastq_assay_aware.log"
assert_grep "route_wgs_fastq_has_mt_bam_to_fastq" "MT_BAM_TO_FASTQ" "${LOG_DIR}/nf_mitopore_wgs_fastq_assay_aware.log"

# MitoPore-only, WGS BAM: should index if needed and extract MT.
# It should NOT do full BAM_TO_FASTQ. If this fails, it exposes a performance weakness.
run_any "nf_mitopore_wgs_bam_no_bai_assay_aware" \
"nextflow run main.nf -profile docker -c ${LOCAL_CONFIG} \
 --input ${SHEET_DIR}/mitopore_wgs_bam_no_bai.csv \
 --out_dir ${OUT_DIR}/nf_mitopore_wgs_bam_no_bai \
 --run_mitopore true \
 --mitopore_input_policy assay_aware \
 --mitopore_data_type illumina \
 --mitopore_run_snv false \
 --mitopore_run_indel true \
 --run_mitosalt false \
 --run_mity false \
 --run_mitohpc false \
 --run_mitoanalyzer false \
 --run_mtdna_server_2 false \
 -ansi-log false"

assert_grep "route_wgs_bam_has_ensure_index" "ENSURE_BAM_INDEX" "${LOG_DIR}/nf_mitopore_wgs_bam_no_bai_assay_aware.log"
assert_grep "route_wgs_bam_has_extract_mt" "EXTRACT_MTDNA_FROM_BAM" "${LOG_DIR}/nf_mitopore_wgs_bam_no_bai_assay_aware.log"
assert_grep "route_wgs_bam_has_mt_bam_to_fastq" "MT_BAM_TO_FASTQ" "${LOG_DIR}/nf_mitopore_wgs_bam_no_bai_assay_aware.log"
assert_not_grep "route_wgs_bam_no_full_bam_to_fastq" "BAM_TO_FASTQ \\(wgs_bam\\)" "${LOG_DIR}/nf_mitopore_wgs_bam_no_bai_assay_aware.log"

# MitoPore-only, mt_enriched BAM: should not silently disappear.
# Expected behavior should be either MitoPore run or explicit SKIPPED row.
run_any "nf_mitopore_mt_enriched_bam_assay_aware" \
"nextflow run main.nf -profile docker -c ${LOCAL_CONFIG} \
 --input ${SHEET_DIR}/mitopore_mt_enriched_bam.csv \
 --out_dir ${OUT_DIR}/nf_mitopore_mt_enriched_bam \
 --run_mitopore true \
 --mitopore_input_policy assay_aware \
 --mitopore_data_type illumina \
 --mitopore_run_snv false \
 --mitopore_run_indel true \
 --run_mitosalt false \
 --run_mity false \
 --run_mitohpc false \
 --run_mitoanalyzer false \
 --run_mtdna_server_2 false \
 -ansi-log false"

assert_grep "route_mt_bam_not_silent" "MITOPORE|SKIPPED MitoPore|REPORT_TOOL_SKIPS" "${LOG_DIR}/nf_mitopore_mt_enriched_bam_assay_aware.log"

# MitoSAlt-only: should not run MitoPore, MITY, MitoHPC, mtDNA-server-2.
run_any "nf_mitosalt_only_wgs_fastq" \
"nextflow run main.nf -profile docker -c ${LOCAL_CONFIG} \
 --input ${SHEET_DIR}/mitosalt_wgs_fastq.csv \
 --out_dir ${OUT_DIR}/nf_mitosalt_only_wgs_fastq \
 --run_mitosalt true \
 --run_mitopore false \
 --run_mity false \
 --run_mitohpc false \
 --run_mitoanalyzer false \
 --run_mtdna_server_2 false \
 -ansi-log false"

assert_grep "mitosalt_only_has_mitosalt" "MITOSALT" "${LOG_DIR}/nf_mitosalt_only_wgs_fastq.log"
assert_not_grep "mitosalt_only_no_mitopore" "RUN_MITOPORE|MITOPORE \\(" "${LOG_DIR}/nf_mitosalt_only_wgs_fastq.log"
assert_not_grep "mitosalt_only_no_mtdnaserver" "RUN_MTDNA_SERVER_2|MTDNA_SERVER_2" "${LOG_DIR}/nf_mitosalt_only_wgs_fastq.log"

# Illumina SNV guard: should fail early.
run_fail "nf_mitopore_illumina_snv_guard" \
"nextflow run main.nf -profile docker -c ${LOCAL_CONFIG} \
 --input ${SHEET_DIR}/mitopore_mt_enriched_fastq.csv \
 --out_dir ${OUT_DIR}/nf_mitopore_illumina_snv_guard \
 --run_mitopore true \
 --mitopore_input_policy assay_aware \
 --mitopore_data_type illumina \
 --mitopore_run_snv true \
 --mitopore_run_indel false \
 --run_mitosalt false \
 --run_mity false \
 --run_mitohpc false \
 --run_mitoanalyzer false \
 --run_mtdna_server_2 false \
 -ansi-log false"

# No tools selected: should fail with a controlled message.
# If it passes, add an explicit guard in main.nf.
run_fail "nf_no_tools_selected_should_fail" \
"nextflow run main.nf -profile docker -c ${LOCAL_CONFIG} \
 --input ${SHEET_DIR}/mitopore_mt_enriched_fastq.csv \
 --out_dir ${OUT_DIR}/nf_no_tools_selected \
 --run_mitopore false \
 --run_mitosalt false \
 --run_mity false \
 --run_mitohpc false \
 --run_mitoanalyzer false \
 --run_mtdna_server_2 false \
 -ansi-log false"

echo
echo "All tests finished."
echo "Summary: ${SUMMARY}"
column -t -s $'\t' "${SUMMARY}" || cat "${SUMMARY}"