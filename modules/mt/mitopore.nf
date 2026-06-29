#!/usr/bin/env nextflow

/*
 * MITOPORE requires one FASTQ file per sample.
 *
 * For Illumina paired-end data, R1 and R2 must be converted into
 * one interleaved FASTQ file before this module is run. Direct concatenation
 * of R1 followed by R2 is incorrect because MITOPORE Illumina-INDEL mode
 * internally uses paired-end reads through BWA-MEM -p.
 *
 * For BAM/CRAM-derived samples, mitochondrial reads should preferably be
 * extracted first and then converted to FASTQ before running MITOPORE.
 * Contig naming (MT vs chrM) matters during BAM/CRAM extraction, not after
 * reads have already been converted to FASTQ.
 */

/*
 * MitoPore mode limitations:
 *
 * - mitopore_indel.py supports an Illumina branch. When `illumina` is passed,
 *   it uses BWA-MEM with `-p`, so the input FASTQ must be interleaved.
 *
 * - mitopore_snv.py does not implement a separate Illumina branch in the
 *   current Docker image. It ignores the second positional argument and uses
 *   minimap2/map-ont internally. Therefore SNV mode is disabled by default for
 *   Illumina input in nf_mtdna.
 */

def asBool(value, defaultValue = false) {
    if (value == null) {
        return defaultValue
    }

    if (value instanceof Boolean) {
        return value
    }

    return ['true', '1', 'yes', 'y'].contains(
        value.toString().trim().toLowerCase()
    )
}

process MITOPORE {

    tag { meta.id }

    label 'process_high'

    publishDir "${params.out_dir}/mitopore/", mode: "copy", pattern: "results_*"

    input:
    tuple val(meta), path(reads)

    output:
    tuple val(meta), path("results_${meta.id}"), emit: results
    path "versions.yml", emit: versions

    script:
    def read_files = reads instanceof List ? reads : [reads]
    def input_fastq = read_files[0]

    def data_type = params.mitopore_data_type ?: "illumina"
    def run_snv = asBool(params.mitopore_run_snv, false)
    def run_indel = asBool(params.mitopore_run_indel, true)
    def allow_illumina_snv = asBool(params.mitopore_allow_illumina_snv, false)
    def indel_optional = asBool(params.mitopore_indel_optional, false)
    if (!(data_type in ['illumina', 'nanopore'])) {
        error "Invalid params.mitopore_data_type='${data_type}'. Allowed: illumina, nanopore"
    }

    if (data_type == 'illumina' && run_snv && !allow_illumina_snv) {
            error "MitoPore SNV is not supported for Illumina mode because upstream mitopore_snv.py uses minimap2/map-ont internally. Use --mitopore_run_snv false or --mitopore_allow_illumina_snv true."
    }

    if (!run_snv && !run_indel) {
        error "MITOPORE: both mitopore_run_snv and mitopore_run_indel are false for ${meta.id}"
    }

    if (read_files.size() != 1) {
        error "MITOPORE requires exactly one FASTQ file per sample. Received ${read_files.size()} files for ${meta.id}: ${read_files}"
    }

    """
    set -euo pipefail

    mkdir -p mitopore_work/fastq mitopore_work/logs

    # Use absolute symlink target without bash command substitution.
    ln -s "\$PWD/${input_fastq}" "mitopore_work/fastq/${meta.id}.fastq"

    INPUT_DIR="\$PWD/mitopore_work"

    echo "MITOPORE sample: ${meta.id}"
    echo "MITOPORE data type: ${data_type}"
    echo "MITOPORE run SNV: ${run_snv}"
    echo "MITOPORE run INDEL: ${run_indel}"
    echo "MITOPORE INDEL optional: ${indel_optional}"
    echo "MITOPORE input directory: \$INPUT_DIR"
    echo "MITOPORE FASTQ files:"
    find -L mitopore_work/fastq -maxdepth 1 -type f -print

    snv_status="not_run"
    indel_status="not_run"

    # SNV step.
    # The second positional argument must be either 'illumina' or 'nanopore'.
    if [ "${run_snv}" = "true" ]; then
        set +e
        python /home/ag-rossi/projects/mitopore_workflow/mitopore_local/mitopore_snv.py \\
            "\$INPUT_DIR" \\
            "${data_type}" \\
            > mitopore_snv.stdout.log \\
            2> mitopore_snv.stderr.log
        snv_status=\$?
        set -e
    fi

    # INDEL step.
    # For Illumina PE data, the input FASTQ must already be interleaved.
    if [ "${run_indel}" = "true" ]; then
        set +e
        python /home/ag-rossi/projects/mitopore_workflow/mitopore_local/mitopore_indel.py \\
            "\$INPUT_DIR" \\
            "${data_type}" \\
            > mitopore_indel.stdout.log \\
            2> mitopore_indel.stderr.log
        indel_status=\$?
        set -e
    fi

    echo "\$snv_status" > mitopore_snv.exitcode
    echo "\$indel_status" > mitopore_indel.exitcode

    mv mitopore_snv.stdout.log mitopore_snv.stderr.log mitopore_snv.exitcode mitopore_work/logs/ 2>/dev/null || true
    mv mitopore_indel.stdout.log mitopore_indel.stderr.log mitopore_indel.exitcode mitopore_work/logs/ 2>/dev/null || true

    if [ "\$snv_status" != "0" ] && [ "\$snv_status" != "not_run" ]; then
        echo "WARNING: MITOPORE SNV step failed for ${meta.id}" >&2
    fi

    if [ "\$indel_status" != "0" ] && [ "\$indel_status" != "not_run" ]; then
        echo "WARNING: MITOPORE INDEL step failed for ${meta.id}" >&2
    fi

    # Fail if all requested steps failed.
    if [ "${run_snv}" = "true" ] && [ "${run_indel}" = "true" ]; then
        if [ "\$snv_status" != "0" ] && [ "\$indel_status" != "0" ]; then
            echo "ERROR: Both MITOPORE SNV and INDEL failed for ${meta.id}" >&2
            exit 1
        fi
    fi

    # Fail if SNV was the only requested step and it failed.
    if [ "${run_snv}" = "true" ] && [ "${run_indel}" != "true" ]; then
        if [ "\$snv_status" != "0" ]; then
            echo "ERROR: MITOPORE SNV failed for ${meta.id}" >&2
            exit 1
        fi
    fi

    # Fail if INDEL was the only requested step and it failed,
    # unless explicitly marked as optional.
    if [ "${run_indel}" = "true" ] && [ "${run_snv}" != "true" ]; then
        if [ "\$indel_status" != "0" ] && [ "${indel_optional}" != "true" ]; then
            echo "ERROR: MITOPORE INDEL failed for ${meta.id}" >&2
            exit 1
        fi
    fi

    mv mitopore_work results_${meta.id}

    cat <<-END_VERSIONS > versions.yml
    "${task.process}":
        python: "\$(python --version 2>&1)"
        mitopore_data_type: "${data_type}"
        mitopore_run_snv: "${run_snv}"
        mitopore_run_indel: "${run_indel}"
        mitopore_indel_optional: "${indel_optional}"
        snv_status: "\$snv_status"
        indel_status: "\$indel_status"
    END_VERSIONS
    """
}