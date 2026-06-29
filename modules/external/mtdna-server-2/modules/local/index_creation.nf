process INDEX_CREATION {

	tag "index creation"

    label 'process_single'

	input:
	path reference
	val mtdna_tag_file

	output:
	tuple path("ref.fasta.fai"), path("ref.dict"), emit: fasta_index_ch
	path "ref.fasta", emit: ref_ch

    script:
    """
    set -euo pipefail

    mtdna_tag=\$(awk 'NR==1 {print \$1}' ${mtdna_tag_file} | tr -d '\\r\\n')

    sed "s|^>.*|>\${mtdna_tag}|" ${reference} > ref.fasta

    samtools faidx ref.fasta

    samtools dict ref.fasta \\
        -o ref.dict
    """
}