# CURATE

CURATE (**C**lassification of **U**nmapped **R**eads, **A**ttribution, and **T**ranscriptome-based genome **E**xpansion)
is a command-line pipeline that investigates the reads STAR leaves unmapped in short-read RNA-seq data. 
It removes technical artifacts, identifies the most frequent remaining sequences with BLAST, and realigns the reads to the sequences it finds.

## Key features

1. Removes technical artifacts from unmapped reads (adapters, low quality, low complexity, vector and PhiX sequences)
2. Identifies the source of overrepresented sequences, first within your organism and then across all organisms
3. Realigns unmapped reads to the retrieved sequences, and repeats until nothing new is found
4. Produces merged BAM files, the remaining unmapped reads, and detailed reports for each sample
5. Combines samples in consensus mode, to reveal sources they share

## Quick start

**1. Install**

**Requirements:** 
- **System**: Linux kernel with GNU Bash 5.0+, git, conda
- **RAM**: At least 16 GB of RAM for human or mouse genomes. See [Installation](Documentation/1-installation.md) for more details.

```bash
git clone https://github.com/ILYAKAZHDAN/CURATE.git
cd CURATE
make
conda activate CURATE_env
```

**2. Set up:** 

Choose your organism and contamination references. See [Setup](Documentation/2-setup.md).

**3. Basic usage**

For more specific commands and usage guidelines, please see [Usage](Documentation/3-usage.md).

```bash
## Help
curate -h/-help

## Run CURATE Sample Processing (analyses each sample on its own)
curate -i [fastq_dir/FASTQ] -f [genome.fasta] -g [genome.gff3] -o [samples output dir]

## CURATE Consensus Processing (cross-references sample outputs) 
curate -c [samples output dir] [consensus output dir]
```

## Documentation

| Page | Contents |
|---|---|
| [1. Installation](Documentation/1-installation.md) | Requirements, conda, Docker, updating |
| [2. Setup](Documentation/2-setup.md) | Organism, contamination references, NCBI API key |
| [3. Usage](Documentation/3-usage.md) | How it works, input files, parameters, troubleshooting |
| [4. Outputs](Documentation/4-outputs.md) | Every output file explained |
| [5. Data analysis](Documentation/5-data-analysis.md) | Checking and interpreting the results |

## Citation

If you use CURATE, please cite:

> Kazhdan I. CURATE: Classification of Unmapped Reads, Attribution, and Transcriptome-based genome Expansion (version 1.0_R4). GitHub; 2026. https://github.com/ILYAKAZHDAN/CURATE

You can also use the "Cite this repository" button on GitHub. CURATE relies on STAR, BLAST+, FastQC and other tools. 
Please cite them too: see [REFERENCES.md](REFERENCES.md).

## License

The code is released under the [MIT License](LICENSE).

## Support

Need some help or found an issue? [Please open new issue](https://github.com/ILYAKAZHDAN/CURATE/issues/new).
