process QUALITY_CONTROL {
    
    publishDir "${params.mtdnaserver_output_reports}/multiqc", mode: "copy", pattern: '*.html'
    
    input:
    path zip
    
    output:
	path "*.html"

    script:
	"""
	multiqc . --filename index.html
	"""
}