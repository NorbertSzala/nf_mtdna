#!/usr/bin/env python3
"""
BAM quality-control and input-type classification for nf_mtdna.

Purpose
-------
This script performs a lightweight QC pass on a BAM file and classifies the
sample as one of the broad assay/input categories used by the workflow:

    - wgs      : BAM contains mitochondrial reads and enough autosomal reads
    - mt_only  : BAM is dominated by mitochondrial reads and has little/no autosomal signal
    - unknown  : BAM has mitochondrial reads, but the pattern is not clear
    - no_mt    : no mitochondrial reads detected

The script is intended for the optional `--auto_bam_qc true` mode. In the
standard/default mode the workflow can run without this classification.

Outputs
-------
1. TSV report with QC/classification metrics.
2. JSON metadata file used by Nextflow to update the `meta` map downstream.

Important design choice
-----------------------
If the user declared `assay_type` in the samplesheet, that value is preserved
as `final_assay_type`. The detected value is still reported. If the declared
value is `unknown`, the detected value becomes the final value.
"""


# ---------------------------------------------------------------------------
# --- Imports ---------------------------------------------------------------
# ---------------------------------------------------------------------------
from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Tuple

MT_CONTIG_NAMES = {"MT", "chrM", "chrMT", "M"}
VALID_DECLARED_ASSAYS = {"wgs", "mt_enriched", "mt_only", "unknown", ""}


# ---------------------------------------------------------------------------
# --- ARguments --------------------------------------------------------------
# ---------------------------------------------------------------------------
def parse_args() -> argparse.Namespace:
    """Parse command-line arguments."""
    parser = argparse.ArgumentParser(
        description="Run lightweight BAM QC and classify broad input/assay type."
    )
    parser.add_argument("--sample", required=True, help="Sample identifier.")
    parser.add_argument("--bam", required=True, help="Input BAM file.")
    parser.add_argument(
        "--declared-assay-type",
        default="unknown",
        help="assay_type declared in samplesheet; use 'unknown' if missing.",
    )
    parser.add_argument(
        "--min-mt-reads",
        type=int,
        default=100,
        help="Warning threshold for mitochondrial mapped reads.",
    )
    parser.add_argument(
        "--min-autosomal-reads-for-wgs",
        type=int,
        default=10000,
        help="Minimum autosomal mapped reads required to classify a BAM as WGS.",
    )
    parser.add_argument(
        "--min-mt-fraction-for-mt-only",
        type=float,
        default=0.95,
        help="Minimum mtDNA read fraction required to classify a BAM as mtDNA-only.",
    )
    parser.add_argument(
        "--min-mt-fraction-for-mt-enriched",
        type=float,
        default=0.20,
        help="Minimum mtDNA read fraction required to classify a BAM as mtDNA-enriched.",
    )
    parser.add_argument(
        "--override-declared-assay",
        action="store_true",
        help="Use detected assay_type as final assay_type even if user declared one.",
    )
    parser.add_argument("--out-tsv", required=True, help="Output QC TSV path.")
    parser.add_argument("--out-meta", required=True, help="Output metadata JSON path.")
    return parser.parse_args()


# ---------------------------------------------------------------------------
# --- Helper functions ------------------------------------------------------
# ---------------------------------------------------------------------------

def die(message: str, exit_code: int = 1) -> None:
    """Print an error message to stderr and stop execution."""
    print(f"ERROR: {message}", file=sys.stderr)
    sys.exit(exit_code)


def run_command(command: List[str]) -> str:
    """
    Run a command and return stdout.

    The function fails  if the command returns a non-zero exit code.
    This is intentional because failed `samtools quickcheck` or `idxstats`
    means the BAM cannot be trusted for downstream classification.
    """
    result = subprocess.run(
        command,
        text=True,
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        die( f"Command failed:\n {' '.join(command)} \n\nSTDERR:\n{result.stderr.strip()}")
    return result.stdout


def is_autosomal_contig(contig: str) -> bool:
    """
    Return True for common human autosome contig names.

    Supported styles:
        - 1, 2, ..., 22
        - chr1, chr2, ..., chr22

    Non-standard decoy/HLA/unplaced contigs are ignored here because the goal is
    only to detect whether the BAM contains clear nuclear/autosomal signal.
    """
    if contig.isdigit():
        try:
            value = int(contig)
            return 1 <= value <= 22
        except ValueError:
            return False

    if contig.startswith("chr") and contig[3:].isdigit():
        try:
            value = int(contig[3:])
            return 1 <= value <= 22
        except ValueError:
            return False

    return False


def parse_idxstats(idxstats_text: str) -> Dict[str, object]:
    """
    Parse `samtools idxstats` output and extract simple QC metrics.

    Returns a dictionary with:
        - total_mapped: mapped reads across all contigs
        - mt_reads: reads mapped to MT/chrM-like contigs
        - autosomal_reads: reads mapped to autosomes 1-22 / chr1-chr22
        - mt_contig: detected mitochondrial contig name, or NA
    """
    total_mapped = 0
    mt_reads = 0
    autosomal_reads = 0
    detected_mt_contigs: List[str] = []

    for line in idxstats_text.splitlines():
        fields = line.rstrip("\n").split("\t")
        if len(fields) < 4:
            continue

        contig = fields[0]

        try:
            mapped = int(fields[2])
        except ValueError:
            continue

        total_mapped += mapped

        if contig in MT_CONTIG_NAMES:
            mt_reads += mapped
            if mapped > 0:
                detected_mt_contigs.append(contig)

        if is_autosomal_contig(contig):
            autosomal_reads += mapped

    mt_contig = detected_mt_contigs[0] if detected_mt_contigs else "NA"
    mt_fraction = mt_reads / total_mapped if total_mapped > 0 else 0.0

    return {
        "total_mapped": total_mapped,
        "mt_reads": mt_reads,
        "autosomal_reads": autosomal_reads,
        "mt_fraction": mt_fraction,
        "mt_contig": mt_contig,
        "detected_mt_contigs": sorted(set(detected_mt_contigs)),
    }




def classify_bam(
    mt_reads: int,
    autosomal_reads: int,
    mt_fraction: float,
    min_autosomal_reads_for_wgs: int,
    min_mt_fraction_for_mt_only: float,
    min_mt_fraction_for_mt_enriched: float,
) -> str:
    """
    Classify broad input type based on mtDNA and autosomal read signal.

    This is not a clinical QC classifier. It is a routing helper for the workflow.
    The thresholds should be conservative and mainly used to avoid obviously
    invalid routing, e.g. sending mtDNA-only BAM to tools requiring WGS.
    """

    if mt_reads == 0:
        return "no_mt"

    if mt_fraction >= min_mt_fraction_for_mt_only:
        return "mt_only"

    if mt_fraction >= min_mt_fraction_for_mt_enriched:
        return "mt_enriched"

    if autosomal_reads >= min_autosomal_reads_for_wgs:
        return "wgs"

    return "unknown"

def choose_final_assay_type(declared_assay_type: str, detected_assay_type: str, override_declared = False) -> str:
    """
    Choose final assay type used downstream by the pipeline.

    Policy:
        - if user declared a concrete assay_type, preserve it;
        - if user used/omitted `unknown`, use the detected value.

    This avoids silently overriding explicit user metadata while still enabling
    automatic routing when metadata is missing.
    """
    if override_declared:
        return detected_assay_type
    if declared_assay_type and declared_assay_type != "unknown":
        return declared_assay_type
    return detected_assay_type


def build_warnings(
    declared_assay_type: str,
    detected_assay_type: str,
    mt_reads: int,
    min_mt_reads: int,
) -> List[str]:
    """Create human-readable warning codes for the TSV/JSON reports."""
    warnings: List[str] = []

    if detected_assay_type == "no_mt":
        warnings.append("no_mitochondrial_reads_detected")

    if mt_reads < min_mt_reads:
        warnings.append("low_mt_reads")

    if (
        declared_assay_type not in {"", "unknown"}
        and detected_assay_type not in {"unknown", "no_mt"}
        and declared_assay_type != detected_assay_type
    ):
        warnings.append(
            f"declared_assay_type_differs_from_detected:{declared_assay_type}!={detected_assay_type}"
        )

    return warnings




def main() -> None:
    args = parse_args()

    bam_path = Path(args.bam)
    if not bam_path.exists():
        die(f"BAM file does not exist: {bam_path}")

    declared_assay_type = (args.declared_assay_type or "unknown").strip().lower()
    if declared_assay_type not in VALID_DECLARED_ASSAYS:
        die(
            f"Invalid declared assay type '{declared_assay_type}'. "
            f"Allowed: {', '.join(sorted(a for a in VALID_DECLARED_ASSAYS if a))}"
        )
    if declared_assay_type == "":
        declared_assay_type = "unknown"

    # `quickcheck` detects truncated/corrupt BAM files cheaply.
    run_command(["samtools", "quickcheck", "-v", str(bam_path)])

    # `idxstats` requires an index and provides per-contig mapped read counts.
    idxstats_text = run_command(["samtools", "idxstats", str(bam_path)])
    metrics = parse_idxstats(idxstats_text)

    detected_assay_type = classify_bam(
        mt_reads=int(metrics["mt_reads"]),
        autosomal_reads=int(metrics["autosomal_reads"]),
        mt_fraction=float(metrics["mt_fraction"]),
        min_autosomal_reads_for_wgs=args.min_autosomal_reads_for_wgs,
        min_mt_fraction_for_mt_only=args.min_mt_fraction_for_mt_only,
        min_mt_fraction_for_mt_enriched=args.min_mt_fraction_for_mt_enriched,
    )
    final_assay_type = choose_final_assay_type(
        declared_assay_type=declared_assay_type,
        detected_assay_type=detected_assay_type,
        override_declared=args.override_declared_assay,
    )

    warnings = build_warnings(
        declared_assay_type=declared_assay_type,
        detected_assay_type=detected_assay_type,
        mt_reads=int(metrics["mt_reads"]),
        min_mt_reads=args.min_mt_reads,
    )

    has_mt = int(metrics["mt_reads"]) > 0
    has_autosomes = int(metrics["autosomal_reads"]) > 0

    with open(args.out_tsv, "w", encoding="utf-8") as out:
        out.write(
            "sample\tbam\ttotal_mapped\tmt_reads\tautosomal_reads\t"
            "mt_fraction\tmt_contig\thas_mt\thas_autosomes\t"
            "declared_assay_type\tdetected_assay_type\tfinal_assay_type\twarnings\n"
        )
        out.write(
            f"{args.sample}\t{bam_path}\t{metrics['total_mapped']}\t"
            f"{metrics['mt_reads']}\t{metrics['autosomal_reads']}\t"
            f"{metrics['mt_fraction']:.6f}\t{metrics['mt_contig']}\t"
            f"{str(has_mt).lower()}\t{str(has_autosomes).lower()}\t"
            f"{declared_assay_type}\t{detected_assay_type}\t{final_assay_type}\t"
            f"{';'.join(warnings)}\n"
        )

    # This JSON is consumed by Nextflow and converted back to `meta` Map.
    meta = {
        "id": args.sample,
        "sample": args.sample,
        "assay_type": final_assay_type,
        "declared_assay_type": declared_assay_type,
        "detected_assay_type": detected_assay_type,
        "has_mt": has_mt,
        "has_autosomes": has_autosomes,
        "mt_reads": int(metrics["mt_reads"]),
        "autosomal_reads": int(metrics["autosomal_reads"]),
        "mt_fraction": float(metrics["mt_fraction"]),
        "mt_contig": metrics["mt_contig"],
        "bam_qc_warnings": warnings,
    }
    with open(args.out_meta, "w", encoding="utf-8") as out:
        json.dump(meta, out, indent=2, sort_keys=True)
        out.write("\n")


if __name__ == "__main__":
    main()
