# Adversarial tests for nf_mtdna

These tests are intentionally designed to expose weak points in the workflow. Copy the `adversarial_tests/` directory to the repository root and run selected commands from the repository root.

```bash
bash adversarial_tests/run_selected_break_tests.sh
```

The suite contains:

- validator negative controls: duplicate IDs, identical FASTQ R1/R2, invalid sample IDs;
- one positive smoke test: MITY + BAM_QC on tiny FASTQ/BAM/CRAM;
- routing and tool-fragility tests: no tools selected, MitoSAlt with `assay_type=unknown`, mtDNA-server-2 on invalid tiny MT contig length, MitoHPC on tiny WGS, MitoPore strict vs optional INDEL.

Most negative tests are expected to fail. They are useful because failures should be controlled, readable and documented.
