#!/usr/bin/env python3

"""
FASTQ assay classifier for nf_mtdna.

This script estimates whether a FASTQ sample looks like WGS, mtDNA-enriched,
mtDNA-only, or unknown. It samples a fraction of reads, maps them to a full
human reference genome, counts mitochondrial and autosomal alignments with
samtools idxstats, and writes:

    1. <sample>.fastq_qc.tsv
       Human-readable QC/classification table.

    2. <sample>.meta.json
       Updated metadata JSON used by Nextflow to route the sample.

Important:
    The reference must be a full genome reference, not MT-only.
    It must contain autosomes and a mitochondrial contig named MT, chrM, or chrMT.

Typical use:
    FASTQ with assay_type=unknown -> FASTQ_QC_CLASSIFY -> detected assay_type
"""

import argparse
import csv
import json
import os
import re
import subprocess
import sys
from pathlib import Path


MT_CONTIGS = {"MT", "chrM", "chrMT"}


def run(cmd: list[str]) -> None:
    print("+ " + " ".join(map(str, cmd)), file=sys.stderr)
    subprocess.run(cmd, check=True)


def autosome_contig(name: str) -> bool:
    return re.match(r"^([1-9]|1[0-9]|2[0-2]|chr[1-9]|chr1[0-9]|chr2[0-2])$", name) is not None


def parse_idxstats(idxstats_path: Path) -> dict:
    mt = 0
    autosomal = 0
    total = 0
    unmapped = 0

    with open(idxstats_path) as handle:
        for line in handle:
            contig, length, mapped, unmapped_contig = line.rstrip("\n").split("\t")
            mapped = int(mapped)
            unmapped_contig = int(unmapped_contig)

            if contig == "*":
                unmapped += unmapped_contig
                continue

            total += mapped

            if contig in MT_CONTIGS:
                mt += mapped
            elif autosome_contig(contig):
                autosomal += mapped

    mt_percent_total = (100 * mt / total) if total else 0.0
    mt_percent_auto_mt = (100 * mt / (mt + autosomal)) if (mt + autosomal) else 0.0

    return {
        "total_mapped_reads": total,
        "mt_reads": mt,
        "autosomal_reads": autosomal,
        "unmapped_reads": unmapped,
        "mt_percent_total": mt_percent_total,
        "mt_percent_auto_plus_mt": mt_percent_auto_mt,
    }


def classify(stats: dict, mt_only_threshold: float, mt_enriched_threshold: float, wgs_threshold: float, min_reads: int) -> str:
    mt_pct = stats["mt_percent_auto_plus_mt"]
    auto = stats["autosomal_reads"]
    total = stats["total_mapped_reads"]

    if total < min_reads:
        return "unknown"

    if mt_pct >= mt_only_threshold and auto < min_reads:
        return "mt_only"

    if mt_pct >= mt_enriched_threshold:
        return "mt_enriched"

    if auto >= min_reads and mt_pct < wgs_threshold:
        return "wgs"

    return "unknown"


def write_tsv(path: Path, meta: dict, stats: dict, detected_assay_type: str) -> None:
    fields = [
        "sample",
        "declared_assay_type",
        "detected_assay_type",
        "total_mapped_reads",
        "mt_reads",
        "autosomal_reads",
        "unmapped_reads",
        "mt_percent_total",
        "mt_percent_auto_plus_mt",
    ]

    row = {
        "sample": meta["id"],
        "declared_assay_type": meta.get("assay_type", "unknown"),
        "detected_assay_type": detected_assay_type,
        **stats,
    }

    with open(path, "w", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, delimiter="\t")
        writer.writeheader()
        writer.writerow(row)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--meta-json", required=True)
    parser.add_argument("--fastq", required=True, nargs="+")
    parser.add_argument("--reference", required=True)
    parser.add_argument("--fraction", type=float, default=0.01)
    parser.add_argument("--min-reads", type=int, default=50000)
    parser.add_argument("--mt-enriched-threshold", type=float, default=20.0)
    parser.add_argument("--mt-only-threshold", type=float, default=80.0)
    parser.add_argument("--wgs-threshold", type=float, default=2.0)
    parser.add_argument("--threads", type=int, default=4)
    parser.add_argument("--out-prefix", required=True)
    args = parser.parse_args()

    meta = json.loads(Path(args.meta_json).read_text())
    out_prefix = Path(args.out_prefix)

    sampled_fastq = out_prefix.with_suffix(".sample.fastq")
    bam = out_prefix.with_suffix(".bam")
    idxstats = out_prefix.with_suffix(".idxstats.tsv")
    qc_tsv = out_prefix.with_suffix(".fastq_qc.tsv")
    meta_json_out = out_prefix.with_suffix(".meta.json")

    fastq_files = [Path(x) for x in args.fastq]

    if len(fastq_files) == 1:
        # Redirect manually because run() does not support stdout redirection.
        with open(sampled_fastq, "w") as out:
            subprocess.run(
                ["seqtk", "sample", "-s42", str(fastq_files[0]), str(args.fraction)],
                check=True,
                stdout=out,
            )
        bwa_cmd = ["bwa", "mem", "-t", str(args.threads), "-p", args.reference, str(sampled_fastq)]

    elif len(fastq_files) == 2:
        sampled_r1 = out_prefix.with_suffix(".R1.sample.fastq")
        sampled_r2 = out_prefix.with_suffix(".R2.sample.fastq")

        with open(sampled_r1, "w") as out:
            subprocess.run(["seqtk", "sample", "-s42", str(fastq_files[0]), str(args.fraction)], check=True, stdout=out)
        with open(sampled_r2, "w") as out:
            subprocess.run(["seqtk", "sample", "-s42", str(fastq_files[1]), str(args.fraction)], check=True, stdout=out)

        bwa_cmd = ["bwa", "mem", "-t", str(args.threads), args.reference, str(sampled_r1), str(sampled_r2)]

    else:
        raise SystemExit("FASTQ_QC supports one interleaved FASTQ or two paired-end FASTQ files")

    with open(bam, "wb") as bam_out:
        bwa = subprocess.Popen(bwa_cmd, stdout=subprocess.PIPE)
        sort = subprocess.Popen(["samtools", "sort", "-@", str(args.threads), "-o", str(bam), "-"], stdin=bwa.stdout)
        bwa.stdout.close()
        sort.communicate()
        if bwa.wait() != 0 or sort.returncode != 0:
            raise SystemExit("FASTQ_QC mapping failed")

    run(["samtools", "index", str(bam)])

    with open(idxstats, "w") as out:
        subprocess.run(["samtools", "idxstats", str(bam)], check=True, stdout=out)

    stats = parse_idxstats(idxstats)
    detected = classify(
        stats,
        mt_only_threshold=args.mt_only_threshold,
        mt_enriched_threshold=args.mt_enriched_threshold,
        wgs_threshold=args.wgs_threshold,
        min_reads=args.min_reads,
    )

    meta["declared_assay_type"] = meta.get("assay_type", "unknown")
    meta["detected_assay_type"] = detected
    meta["assay_type"] = detected
    meta.update(stats)

    write_tsv(qc_tsv, meta, stats, detected)
    meta_json_out.write_text(json.dumps(meta, indent=2) + "\n")


if __name__ == "__main__":
    main()