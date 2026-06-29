# Outputs

Output directories depend on enabled tools and on whether intermediate publishing is enabled.

## Main output structure

| Directory                         | Source         | Description                                          |
| --------------------------------- | -------------- | ---------------------------------------------------- |
| `mitopore/`                       | MitoPore       | Per-sample MitoPore output directories.              |
| `mitosalt/<sample>/`              | MitoSAlt       | Large deletion/duplication results and logs.         |
| `mity/<sample>/`                  | MITY           | VCF files and annotated reports.                     |
| `MitoHPC/<sample>/` or `MitoHPC/` | MitoHPC        | Variant, mtDNA-CN, coverage and haplogroup outputs.  |
| `mitoAnalyzer/<sample>/`          | mitoAnalyzer   | mtDNA copy number and mitoCaller outputs.            |
| `mtdna-server-2/`                 | mtDNA-server-2 | HTML reports, variant tables and QC outputs.         |
| `qc/bam/`                         | BAM QC         | BAM assay classification reports, if enabled.        |
| `qc/fastq/`                       | FASTQ QC       | FASTQ assay classification reports, if enabled.      |
| `pipeline_info/`                  | Nextflow       | Trace, timeline, report, DAG and version files.      |
| `tool_compatibility_skips.tsv`    | routing helper | Optional report of skipped sample/tool combinations. |

## Intermediate outputs

Large intermediate files may include:

```text
bam_from_fastq/
bam_from_cram/
fastq_from_bam/
extracted_mtDNA/
indexed_bam/
```

### mitopore

* [DOI](https://doi.org/10.1016/j.omtm.2024.101231)
* [Github](https://github.com/thachnguyen/mitopore_workflow)

MitoPore produces an interactive `report.html` and result tables for mtDNA variant review. It reports SNVs, INDELs, haplogroup information, read depth and basic QC. The main fields to check are `POS`, `REF`, `ALT`, `GT`, `AF` and `DP`.

Interpretation:

* `AF` shows the fraction of reads supporting the variant.
* `DP` shows read depth at the position.
* High `AF` close to 1.0 usually indicates homoplasmy.
* Lower `AF` indicates possible heteroplasmy.
* `mitomap.png` gives a graphical view of variant positions across mtDNA.

In nf_mtdna, MitoPore SNV calling is disabled by default for Illumina input because the upstream SNV script uses a Nanopore-oriented minimap2 preset. For Illumina, the recommended default is INDEL mode only.

MitoPore is useful when a visual HTML summary is needed. It is especially relevant for long-read or mixed mtDNA analysis, but it can also process Illumina data.

For Illumina input, nf_mtdna runs MitoPore INDEL by default. SNV mode is disabled unless explicitly allowed.
---

### mitosalt

* [DOI](https://doi.org/10.1371/journal.pgen.1009242)
* [sourceforge](https://sourceforge.net/projects/mitosalt/)

MitoSAlt focuses on large mtDNA deletions and duplications. Its main result is the final filtered `.tsv` file in the `indel/` directory. It also produces breakpoint files, coverage files and circular `.pdf` plots.

Key result columns:

* `alt.reads` — reads supporting the structural event.
* `ref.reads` — reads supporting the reference sequence.
* `heteroplasmy` — estimated fraction of mtDNA molecules carrying the event.
* `final.event` — deletion or duplication.
* `final.start`, `final.end`, `final.size` — final event coordinates and size.
* `direct.repeat` — repeat sequence near the breakpoint.

Interpretation:

* Non-empty `.tsv` means that at least one deletion or duplication passed filters.
* Empty `.cluster` means no consistent breakpoint cluster was detected.

MitoSAlt is different from most other tools here because it is mainly designed for structural mtDNA alterations, not small SNVs.

---

### mity

* [Github](https://github.com/KCCG/mity)

MITY produces normalized VCF files and an annotated Excel report. It is designed for sensitive detection of mtDNA SNVs and INDELs from WGS data, including low-level heteroplasmy when read depth is sufficient.

Main files:

* `*.normalise.vcf` — normalized variant calls.
* `*.normalise.vcf.gz` — compressed VCF.
* `*.mity.report.xlsx` — annotated variant report for review.

Key report columns:

* `SAMPLE` — sample name.
* `HGVS` — variant in HGVS notation.
* `GENE/LOCUS` — affected mtDNA region.
* `TOTAL LOCUS DEPTH` — read depth at the variant site.
* `VARIANT HETEROPLASMY` — fraction of reads supporting the variant.
* `ALT DEPTH` — number of alternate reads.
* `VARIANT QUALITY` — call confidence.
* `TIER` — priority group based on heteroplasmy and depth.
* `POS_FILTER` — flag for problematic mtDNA positions.
* `MITOMAP DISEASE DISEASE STATUS` — disease annotation from MITOMAP.

Interpretation:

* High `VARIANT HETEROPLASMY` close to 1.0 suggests homoplasmy.
* Intermediate values suggest heteroplasmy.
* Higher `ALT DEPTH` and `VARIANT QUALITY` increase confidence.
* `TIER` helps prioritize variants for manual review.

MITY is mainly useful for small mtDNA variants and annotated clinical-style review.

---

### MitoHPC

* [DOI](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9112767/)
* [Github](https://github.com/dpuiu/MitoHPC)

MitoHPC produces variant calls, mtDNA copy number, coverage statistics, haplogroup assignments and contamination-related outputs. It requires whole-genome BAM input, not mtDNA-only BAM.

Main files:

* `mutect2.mutect2.00.concat.vcf` — final variant calls.
* `mutect2.mutect2.00.AF.histo` — heteroplasmy distribution.
* `mutect2.haplogroup.tab` — haplogroup assignment.
* `cvg.tab` — mtDNA coverage statistics.
* `count.tab` — read counts and mtDNA copy number.
* `*.haplocheck.tab` — contamination screen.

Interpretation:

* In VCF, `DP` is depth and `AF` is variant allele fraction.
* `AF` close to 1.0 suggests homoplasmy.
* Lower `AF` suggests heteroplasmy.
* `count.tab` provides mtDNA copy number.
* `cvg.tab` helps assess whether mtDNA coverage is sufficient.
* Haplocheck output helps detect possible contamination.

MitoHPC is broader than MITY because it combines variant calling, mtDNA-CN estimation, coverage summaries, haplogroups and a second-iteration calling strategy.

---

### mitoAnalyzer

* [DOI](https://doi.org/10.1371/journal.pgen.1005306)
* [Github](https://github.com/HSGU-NIA/mitoAnalyzer)

mitoAnalyzer includes two relevant tools: `mitoCaller` and `fastMitoCalc`.

`fastMitoCalc` estimates mtDNA copy number from WGS data. Main output:

* `sampleMTData.txt`

Key fields:

* `mt_copy_number_avg` — estimated mtDNA copy number.
* `mt_coverage` — average mitochondrial coverage.
* `autosomal_coverage` — average autosomal coverage.
* `chrom_used_for_autosomal_coverage` — chromosomes used for nuclear coverage estimation.

`mitoCaller` detects mtDNA SNVs and classifies them as homoplasmic or heteroplasmic. Important fields include:

* `RawDepth` and `FilteredDepth` — depth before and after filtering.
* `Genotype` — called genotype.
* `AlleleFractions` — allele fractions at the site.
* `MajorAlleleFraction` — fraction of the major allele.
* `PotentialCategory` — potential homoplasmy or heteroplasmy.
* `IndDepthCheck` and `IndStrandCheck` — basic confidence filters.

mitoAnalyzer is useful when mtDNA copy number estimation is the main goal, with optional SNV calling through mitoCaller.

---

### mtDNAserver-2

* [DOI](https://academic.oup.com/nar/article/52/W1/W102/7665634?login=false)
* [Github](https://github.com/genepi/mtdna-server-2)

mtDNA-server-2 produces a complete HTML report and several tabular outputs for mtDNA variant calling, QC, contamination detection and haplogroup classification.

Main files:

* `report.html` — main interactive report.
* `variants.annotated.txt` — annotated variant table.
* `haplocheck.html` / `haplocheck.txt` — contamination results.
* `haplogroups.txt` — haplogroup assignments.
* `multiqc/index.html` — combined QC report.
* `sample_statistics.txt` — mapping and QC statistics.
* `excluded_samples.txt` — samples excluded from analysis.

Key columns in `variants.annotated.txt`:

* `Pos`, `Ref`, `Variant` — variant position and alleles.
* `VariantLevel` — heteroplasmy level.
* `Coverage` — read depth.
* `Filter` — variant filter status.
* `Maplocus` and `Category` — affected mtDNA region.
* `AAC` — amino acid change if relevant.
* `MutPred_Score` — predicted pathogenicity score.
* `NuMTs_dayama` — NUMT-related warning.
* `Helix_vaf_hom` / `Helix_vaf_het` — population frequencies.


---

## Practical comparison

| Program        | Main result type                         | Best use case                                                | Main interpretation focus                                 |
| -------------- | ---------------------------------------- | ------------------------------------------------------------ | --------------------------------------------------------- |
| MitoPore       | HTML report, SNVs, INDELs, haplogroups   | Visual mtDNA report, especially long-read-friendly workflows | `AF`, `DP`, variant map                                   |
| MitoSAlt       | Deletions/duplications                   | Structural mtDNA events                                      | `alt.reads`, `ref.reads`, `heteroplasmy`, `final.event`   |
| MITY           | VCF + annotated Excel report             | Sensitive SNV/INDEL calling from WGS                         | heteroplasmy, depth, quality, tier                        |
| MitoHPC        | Variants, mtDNA-CN, coverage, haplogroup | Broad WGS mtDNA analysis                                     | `AF`, mtDNA-CN, coverage, haplogroup, contamination       |
| mitoAnalyzer   | mtDNA-CN and SNV calls                   | mtDNA copy number estimation                                 | `mt_copy_number_avg`, `mt_coverage`, allele fractions     |
| mtDNA-server-2 | HTML report + annotated variants + QC    | Complete mtDNA report with QC and contamination check        | `VariantLevel`, coverage, filters, haplocheck, haplogroup |

---
