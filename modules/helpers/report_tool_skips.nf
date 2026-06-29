/*
REPORT_TOOL_SKIPS
-----------------
Collects skipped tool/sample combinations into one TSV file.

Input channel item:
    tuple(sample, tool, reason)

Output:
    tool_compatibility_skips.tsv

The process is optional. It is most useful when params.auto_bam_qc = true and
some samples are removed from tool-specific channels by routing rules.
*/

process REPORT_TOOL_SKIPS {
    tag "tool-skip-report"
    
    label 'process_low'

    input:
        val skip_rows
    
    output:
        path 'tool_compatibility_skips.tsv', emit: report
    
    script:
        def rows = skip_rows.collect { row ->
            def sample = row[0]
            def tool = row[1]
            def reason = row[2]
            "${sample}\t${tool}\t${reason}"
        }.join('\n')

        """
        set -euo pipefail

        cat > tool_compatibility_skips.tsv <<"EOF"
        sample    tool    reason
        ${rows}
        EOF
        """
}