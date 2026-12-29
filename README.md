# CURATE 

**CURATE** (**C**lassification of **U**nmapped **R**eads, **A**ttribution, and **T**ranscriptome-based genome **E**xpansion), 
is a Bash-CLI pipeline that recovers the most abundant sequence fragments from short RNA-seq unmapped reads that 
are absent from the reference, and iteratively aligns them to remote databases, followed by re-mapping 
to their retrieved contigs.

## Key features
1. Aligns at least 95% of reads to the reference, on average
2. Identifies and clears technical artifacts and sources from unmapped reads
3. Runs iterative STAR-BLAST rounds to identify biological contamination
4. Outputs a cumulative BAM file, and a FASTQ of unexplained unmapped reads
5. Runs CURATE Consensus analysis to identify cross-sample contamination

## Quick start

### 1. Requirements
CURATE requires:
- A Linux kernel, running GNU Bash 5.0+
- git (see https://git-scm.com/ for more details)
- conda or conda-like package manager (see https://github.com/conda/conda for more details)
- sufficient RAM and storage for running (see ...)

### 2. Installation

To install CURATE, along with its [dependencies](https://github.com/ILYAKAZHDAN/CURATE/blob/main/env.yml), please use:

```bash
git clone https://github.com/ILYAKAZHDAN/CURATE
cd CURATE
make
```

### 3. Basic usage

To see more commands and usage tips, please refer to the documentation.

```bash
### Sample Processing Mode ###
curate -h/-help
```
```bash
### Sample Processing Mode - runs CURATE per sample ###
curate \
-i [input FASTQ file(s)/dir] \
-f [input Genome_reference.fasta] \
-g [input Genome_reference.gff3] \
-o [output dir]
```
```bash
### Consensus Processing Mode - runs CURATE across all sample outputs (after running Sample Processing Mode) ###
curate -c [input dir] [output dir]
```

## License
Code: MIT.  Supplementary data: CC BY 4.0.

## Citations
If you use CURATE for your work, please cite it as follows:
1. CURATE (See [CITATION.cff](https://github.com/ILYAKAZHDAN/CURATE/blob/main/CITATION.cff)):
    ```citation
    cff-version: 1.2.0
    message: "If you use CURATE, please cite it as below."
    type: software
    title: "CURATE: Classification of Unmapped Reads, Attribution, and Transcriptome-based genome Expansion"
    authors:
      - family-names: "Kazhdan"
        given-names: "Ilya"
        affiliation: "Tel Aviv University"
        orcid: "https://orcid.org/0000-0002-1234-5678"
    version: "1.0.0_R4"
    date-released: "2026-12-29"
    repository-code: "https://github.com/ILYAKAZHDAN/CURATE/"
    license: MIT
    ```
2. Additional programs and tools (See [REFERENCES.cff](https://github.com/ILYAKAZHDAN/CURATE/blob/main/REFERENCES.cff))

## Support
Please open a new issue or see the forums.