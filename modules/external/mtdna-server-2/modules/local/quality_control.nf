process QUALITY_CONTROL {
    
    publishDir "${params.mtdnaserver_output_reports}/multiqc", mode: "copy", pattern: '*.html'
    
    label 'process_low'
    
    input:
    path zip
    
    output:
	path "*.html"

    script:
	"""
    set -euo pipefail
    
	multiqc . --filename index.html
	"""
}