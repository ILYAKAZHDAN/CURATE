# 3. Usage

[Home](../README.md) · [Installation](1-installation.md) · [Setup](2-setup.md) · **Usage** · [Outputs](4-outputs.md) · [Data analysis](5-data-analysis.md)

- [3.1. Quick start](#31-quick-start)
- [3.2. How CURATE works](#32-how-curate-works)
- [3.3. Input files](#33-input-files)
- [3.4. General commands](#34-general-commands)
- [3.5. Required parameters](#35-required-parameters)
- [3.6. Optional parameters](#36-optional-parameters)
- [3.7. Preprocessing utilities](#37-preprocessing-utilities)
- [3.8. Consensus mode](#38-consensus-mode)
- [3.9. Troubleshooting](#39-troubleshooting)

## 3.1. Quick start

CURATE has two modes. Run them in this order:

```bash
# 1. Sample mode: analyses each FASTQ file separately
mkdir -p results
curate -i fastq_dir -f genome.fasta -g genome.gff3 -o results

# 2. Consensus mode: combines the analysed samples
mkdir -p consensus
curate -c results consensus
```

Output folders must exist before you start. Complete [Setup](2-setup.md) first.

## 3.2. How CURATE works

```mermaid
flowchart TD
    A[FASTQ sample] --> B[Primary STAR alignment to the reference genome]
    B --> C[Preprocess the unmapped reads]
    C --> D[Set aside reads with polyA or polyT signals]
    D --> E[FastQC: find overrepresented sequences]
    E -->|None in the first run| J[Sample reports]
    E -->|New sequences| F[BLAST search for the current state]
    F --> G{Hits pass the identity and coverage thresholds?}
    G -->|Yes, nucleotide state| H[Download the full sequences and build a contigs genome]
    H --> I[Align the remaining unmapped reads with STAR]
    I --> E
    G -->|No| K[Next state]
    E -->|No new sequences| K
    K -->|States remain| F
    K -->|Final state done| J
```

### States

A **state** is one type of BLAST search. By default there are three:

| State | Search | Database | Scope | Builds a genome? |
|---|---|---|---|---|
| 0 | `blastn` | `nt` | Your organism only | Yes |
| 1 | `blastn` | `nt` | All organisms | Yes |
| 2 | `blastx` | `refseq_protein` | All organisms | No, classification only |

### Assemblies

Each step is named `S<state>_G<genome version>`. `S0_G0` is the primary alignment to your reference genome. `S0_G1` is the first alignment to contigs found in state 0. Protein-based states have no genome version, for example `S2`.

Within a state, CURATE repeats the cycle until no new overrepresented sequences appear, and then moves to the next state.

### Representatives and derivatives

When one overrepresented sequence contains a shorter one, the longer is the **representative** and the shorter is its **derivative**. Only representatives are sent to BLAST.

## 3.3. Input files

| File | Requirements |
|---|---|
| Reads (`-i`) | **Single-end** FASTQ: `.fastq`, `.fq`, `.mate1` or `.mate2`, optionally compressed with `.gz` |
| Genome (`-f`) | Uncompressed `.fasta` or `.fa` |
| Annotation (`-g`) | Uncompressed `.gff3`. `.gtf` and `.gff` are not accepted. |

- **Paired-end reads are not supported.** Each file is analysed as a separate single-end sample.
- **Use a GFF3 whose `exon` lines contain `transcript_id=`,** such as GENCODE's. STAR uses this attribute to load annotated splice junctions. In files where exons have only `Parent=`, version 1.0_R4 runs without annotated junctions. See [how to check](5-data-analysis.md#51-check-the-run-first).
- **Chromosome names must match** between the genome and the annotation.
- **Sample names end at the first dot.** `liver.rep1.fastq` and `liver.rep2.fastq` would both become `liver`, and their results would be mixed. Use `liver_rep1.fastq` instead.
- **Compressed files are unpacked next to the originals,** so that folder must be writable. The unpacked copy is removed after the primary alignment.

## 3.4. General commands

| Command | Description |
|---|---|
| `curate -h` | Show the help text |
| `curate -v` | Show the version |
| `curate -cr` | Set up the [contamination references](2-setup.md#23-contamination-references) |
| `curate -par` | Show the location of `parameters.txt` |
| `curate -set_par [dir]` | Move `parameters.txt` to another folder |
| `curate -update` | Check for a newer release |
| `curate -c [input dir] [output dir]` | Run [consensus mode](#38-consensus-mode) |

## 3.5. Required parameters

| Parameter | Description |
|---|---|
| `-i` | A folder, a file, or a quoted pattern: `-i fastq_dir`, `-i sample.fastq.gz`, `-i "data/S*.fastq"` |
| `-f` | Reference genome sequence |
| `-g` | Reference genome annotation |
| `-o` | Existing output folder |

Use a new output folder for each analysis. Some files are appended to, so repeating a run in the same folder can duplicate reads.

## 3.6. Optional parameters

The defaults below come from `parameters.txt`.

### STAR indexing and alignment

| Parameter | Format | Default | Description |
|---|---|---|---|
| `-x` | `[dir]` | `[None]` | Import an existing STAR index of the reference genome |
| `-X` | `[dir]` | `[None]` | Export the new index to this empty folder, for reuse with `-x` |
| `-H` | `[index threads]:[align threads]:[RAM in GB]` | `2:4:16` | Computing resources. See [Memory](1-installation.md#memory). |
| `-s` | Five `primary:consecutive` pairs, separated by commas | `0.1:0.1,999:999,0.81:0.81,20:20,0.66:0.66` | STAR filters, listed below |

`-x` and `-X` can't be used together. The pairs in `-s` set the primary run and the later (consecutive) runs, in this order:

| No. | STAR parameter | Default |
|---|---|---|
| 1 | `outFilterMismatchNoverLmax` | 0.1 |
| 2 | `outFilterMultimapNmax` | 999 |
| 3 | `outFilterMatchNminOverLread` | 0.81 |
| 4 | `outFilterMatchNmin` | 20 |
| 5 | `outFilterScoreMinOverLread` | 0.66 |

### Output files

`-O` chooses which outputs to create. It takes six `T` (true) or `F` (false) values. Default: `T:F:T:F:T:T`

| No. | Output |
|---|---|
| 1 | Contigs genome for each sample |
| 2 | Final genome for each sample (reference + contigs). Requires no. 1. |
| 3 | Reserved: has no effect in 1.0_R4 |
| 4 | Reserved: has no effect in 1.0_R4 |
| 5 | Mapped reads (FASTQ and BAM) |
| 6 | Unmapped reads (FASTQ) |

`-T` chooses which temporary files to **delete**. It takes six values: **`T` deletes, `F` keeps**. Default: `T:T:F:T:T:T`

| No. | Temporary files |
|---|---|
| 1 | Input FASTQ of each assembly |
| 2 | Output FASTQ of each assembly |
| 3 | Genome and STAR index. If deleted, the reference is indexed again for every sample, unless you use `-x`. |
| 4 | BAM of each assembly |
| 5 | BLAST queries |
| 6 | Raw BLAST results |

### Preprocessing

| Parameter | Format | Default | Description |
|---|---|---|---|
| `-p` | `[utility]=[value],...` or `[None]` | See [3.7](#37-preprocessing-utilities) | Preprocessing steps, in order |
| `-P` | `[1]:[2]:[3]`, each `T` or `F` | `T:F:T` | 1: delete intermediate files. 2: create a FastQC report after every step. 3: save the preprocessed FASTQ. |

### BLAST classification

Each of these needs one entry per state, so the number of entries must equal `-F` + 1.

| Parameter | Format | Default | Description |
|---|---|---|---|
| `-F` | Integer, at least 1 | `2` | Number of the last state |
| `-b` | Commands separated by `:` | See `parameters.txt` | BLAST command for each state |
| `-q` | Integers separated by `:` | `15:10:10` | Number of sequences sent to BLAST in one batch |
| `-A` | `[identity]:[coverage]` per state, separated by `,` | `100:100,100-100:100-95,100-100:100-95` | Minimum % identity and % query coverage |
| `-d` | Integer, 0–100 | `75` | Minimum length of a derivative, as a % of its representative, for its reads to be included in the last assembly's unmapped FASTQ |

**Reading `-A`:** a dash separates attempts. `100-100:100-95` means: first try 100% identity and 100% coverage, then 100% identity and 95% coverage.

**Writing `-b`:** each command must start with `blastn`, `blastx` or `tblastx`, and contain `-query [temp_query]`, `-outfmt [output_format]` and `[temp_output]`. The first must also contain `-entrez_query` with your organism. Change `default_b` in `parameters.txt` rather than typing it on the command line.

**About `-q`:** keep the batches small. NCBI may delay or reject large ones. If a batch fails, CURATE resubmits its sequences one by one.

## 3.7. Preprocessing utilities

Preprocessing is applied to the reads left **unmapped by the primary STAR run**, not to the raw FASTQ. The steps run in the order you list them.

| Utility | Value | What it does |
|---|---|---|
| `FastP` | `None` | Trims adapters and polyG tails. Its own quality and length filters are turned off. |
| `Trimmomatic` | `[window]:[quality]` | Cuts the read where the average quality in a sliding window drops below the threshold |
| `MinLength` | `[bp]` | Discards reads shorter than this |
| `Bowtie2-[name]` | `[index prefix]` | Discards reads that align to this [reference](2-setup.md#23-contamination-references) |
| `3p_Repeats` | `[%]` | Discards reads ending in a run of C, G or T that is at least this % of the read length. Runs of A are kept for the polyA step. |
| `LowComplexity-[name]` | `[regular expression]` | Discards reads that match the pattern |
| `N_Content` | `[%]` | Discards reads with more than this % of N bases |
| `SeqTrim-[min length]` | `[adapters.fasta]` | Trims your own adapter sequences. Each FASTA header must contain `5p` or `3p`. |

Default order: FastP, Trimmomatic (`5:20`), MinLength (`20`), Bowtie2-UniVec, Bowtie2-PhiX174, 3p_Repeats (`10`), LowComplexity (PolyG, SlidingG, SlidingC), N_Content (`5`).

Example:

```bash
curate -i sample.fastq -f genome.fasta -g genome.gff3 -o results \
  -p "FastP=None,Trimmomatic=5:20,MinLength=30,N_Content=5"
```

### Suspected polyA and polyT reads

After preprocessing, reads with a polyA tail (`CPA`) or a polyT start (`CPA_rc`) are saved to separate files. Only the remaining reads (`Unknown`) continue to the BLAST cycle. The rules are in `rules_of_suspected_sources` in `parameters.txt`:

```
[name]=[base],[direction],[type],[min total bases],[min consecutive bases],[max mismatches]
CPA=A,R,tail,9,7,2
```

`F` scans from the 5' end and `R` from the 3' end. `tail` must start at the end of the read, while `region` can be anywhere. Set the parameter to `[None]` to turn this step off.

## 3.8. Consensus mode

```bash
curate -c [folder with analysed samples] [existing output folder]
```

The input is the output folder (`-o`) of sample mode. All samples should have been run with:

- the same preprocessing steps, in the same order
- the same organism for each state

Samples with missing report files are skipped, with a warning in the log.

## 3.9. Troubleshooting

| Problem | Likely cause |
|---|---|
| "Invalid directory path for 'parameters.txt'" | `config.txt` points to a folder that doesn't exist. Delete `config.txt` and run CURATE again. |
| "The preprocessing values for the parameter '-p' seem to be wrongly written" | `[YOUR PATH]` is still in `default_p`. See [Setup](2-setup.md#23-contamination-references). |
| "Large genomes (>1GB) require at least 16GB of RAM" with more than 16 GB set | Use exactly `16`, or `32` and above. See [Memory](1-installation.md#memory). |
| "FastQC's run has failed!" with `unrecognized arguments: -o` | An incompatible FastQC version. Use 0.12.1, as listed in `env.yml`. |
| A sample has no `sample_report.tsv` | The run stopped early. Look for the first error in `logs/`. |
| Runs are slow | Remote BLAST is usually the slowest step, and CURATE pauses for at least 60 seconds after each batch. |

Still stuck? [Open an issue](https://github.com/ILYAKAZHDAN/CURATE/issues/new) and attach the log file.

Next: [Outputs](4-outputs.md)
