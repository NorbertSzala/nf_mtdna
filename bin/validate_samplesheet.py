#!/usr/bin/env python3

"""
Validate nf_mtdna samplesheet before running the pipeline.

This script checks whether the input samplesheet contains the required columns, valid sample IDs, supported input types, and existing input files. It is intended to fail early before Nextflow starts expensive downstream processes.

Expected input format
---------------------
CSV file with at least the following required columns:

    sample,input_type

Supported input types:

    fastq / fq
        Requires:
            fastq_1
            fastq_2

    bam
        Requires:
            bam
        optional:
            bai

    cram
        Requires:
            cram
        optional:
            bai

Sample ID rules
---------------
Sample IDs may contain only:

    letters, numbers, '.', '_', '-'

Characters such as spaces, brackets, parentheses, slashes, and shell-special characters are intentionally rejected because sample IDs are later used in file names and command-line arguments what can cause errors in some tools execution

Example
-------
    sample,input_type,fastq_1,fastq_2,bam,cram,
    sample_01,fastq,/data/sample_01_R1.fastq.gz,/data/sample_01_R2.fastq.gz,,
    sample_02,bam,,,/data/sample_02.bam,
    sample_03,cram,,,,/data/sample_03.cram,

Usage
-----
    validate_samplesheet.py samplesheet.csv

Exit codes
----------
    0   samplesheet passed validation
    1   validation failed
"""

import csv
import os
import re
import sys
from collections import Counter

ALLOWED_TYPES = {"fastq", "fq", "bam", "cram"}
ALLOWED_ASSAYS = {"wgs", "mt_enriched", "mt_only", "unknown"}
SAMPLE_RE = re.compile(r"^[A-Za-z0-9_.-]+$")

def die(msg: str) -> None:
    '''Function returning error with given message, breaks script execution'''
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)

def normalize_assay_type(raw: str) -> str:
    assay = (raw or "").strip().lower()
    return assay if assay else "unknown"

def require_file(path: str, sample: str, label: str) -> None:
    if not path:
        die(f"Missing {label} for sample '{sample}'")
    if not os.path.exists(path):
        die(f"File does not exist for sample '{sample}' ({label}): {path}")

def main(samplesheet: str) -> None:
    with open(samplesheet, newline="") as handle:
        reader = csv.DictReader(handle)
        rows = list(reader)

    required_cols = {"sample", "input_type"}
    missing = required_cols - set(reader.fieldnames or [])
    if missing:
        die(f"Missing required columns: {', '.join(sorted(missing))}")

    if not rows:
        die("Samplesheet is empty")

    sample_ids = [r.get("sample", "").strip() for r in rows]
    duplicated = [s for s, n in Counter(sample_ids).items() if n > 1]
    if duplicated:
        die(f"Duplicated sample IDs: {', '.join(duplicated)}")

    for row in rows:
        sample = row.get("sample", "").strip()
        input_type = row.get("input_type", "").strip().lower()
        
        assay_type = normalize_assay_type(row.get("assay_type", ""))

        if assay_type not in ALLOWED_ASSAYS:
            die(
                f"Unsupported assay_type '{assay_type}' for sample '{sample}'. "
                f"Allowed values: {', '.join(sorted(ALLOWED_ASSAYS))}"
            )
        
        if not sample:
            die("Empty sample ID")
        if not SAMPLE_RE.match(sample):
            die(f"Invalid sample ID '{sample}'. Use letters, numbers, '.', '_' or '-'")

        if input_type not in ALLOWED_TYPES:
            die(f"Unsupported input_type '{input_type}' for sample '{sample}'")
        
        if not assay_type:
            assay_type = "unknown"

        if assay_type not in ALLOWED_ASSAYS:
            die(f"Unsupported assay type: {assay_type} for sample '{sample}'")
        
        if input_type in {"fastq", "fq"}:
            r1 = row.get("fastq_1", "").strip()
            r2 = row.get("fastq_2", "").strip()
            if r1 == r2:
                die(f"FASTQ R1 and R2 are identical for sample '{sample}'")
            require_file(r1, sample, "FASTQ R1")
            require_file(r2, sample, "FASTQ R2")

        elif input_type == "bam":
            bam = row.get("bam", "").strip()
            bai = row.get("bai", "").strip()

            require_file(bam, sample, "BAM")

            # BAI is optional. If provided, it must exist.
            # If missing, the workflow can generate it with ENSURE_BAM_INDEX.
            if bai:
                require_file(bai, sample, "BAI")

        elif input_type == "cram":
            cram = row.get("cram", "").strip()
            crai = row.get("crai", "").strip()

            require_file(cram, sample, "CRAM")

            # CRAI is optional for full CRAM -> BAM conversion.
            # If provided, it must exist.
            if crai:
                require_file(crai, sample, "CRAI")

    print(f"Samplesheet OK: {len(rows)} samples")

if __name__ == "__main__":
    if len(sys.argv) != 2:
        die("Usage: validate_samplesheet.py <samplesheet.csv>")
    main(sys.argv[1])