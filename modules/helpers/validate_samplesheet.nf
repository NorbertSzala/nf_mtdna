/*
* Validate nf_mtdna samplesheet.
*
* This helper runs bin/validate_samplesheet.py before the samplesheet is parsed
* into Nextflow channels. The original CSV is copied to samplesheet.validated.csv
* only after validation succeeds. Downstream workflow should use the emitted
* validated samplesheet instead of reading params.input directly.
*
* Inputs:
*   samplesheet:
*     Input CSV file provided by the user.
*
*   validator:
*     Python validation script, usually bin/validate_samplesheet.py.
*
* Outputs:
*   samplesheet:
*     Validated CSV file, suitable for .splitCsv(header: true).
*
*   report:
*     Short validation report produced by the validator.
*/
    
process VALIDATE_SAMPLESHEET {
    tag "samplesheet"

    label 'process_single'

    input:
    path samplesheet
    path validator

    output:
    path "samplesheet.validated.csv", emit: samplesheet
    path "samplesheet.validation.txt", emit: report

    script:
    """
    set -euo pipefail
    
    python3 ${validator} ${samplesheet} > samplesheet.validation.txt
    
    cp -L ${samplesheet} samplesheet.validated.csv #emit symlink
    """
}