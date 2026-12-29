# 4. Outputs

[Home](../README.md) · [Installation](1-installation.md) · [Setup](2-setup.md) · [Usage](3-usage.md) · **Outputs** · [Data analysis](5-data-analysis.md)

- [4.1. Folder structure](#41-folder-structure)
- [4.2. Sample mode: reads and alignments](#42-sample-mode-reads-and-alignments)
- [4.3. Sample mode: genomes](#43-sample-mode-genomes)
- [4.4. Sample mode: reports](#44-sample-mode-reports)
- [4.5. Consensus mode](#45-consensus-mode)
- [4.6. Glossary](#46-glossary)

## 4.1. Folder structure

```
results/
├── logs/                     log of each run
└── <sample>/
    ├── outputs/              ← the final results
    ├── S0_G0/                primary alignment
    ├── S0_G1/ ...            later assemblies
    └── S2/                   protein-based state
```

**Start with `outputs/sample_report.tsv`,** which collects the main reports of one sample in a single file.

## 4.2. Sample mode: reads and alignments

| File | Contents |
|---|---|
| `Mapped_S<n>.bam` | All alignments from state *n*, merged and sorted |
| `Mapped_S<n>.fastq` | The mapped reads of state *n* |
| `Unmapped_S<n>_G<m>.fastq` | Reads left unmapped by that assembly |
| `Unmapped.final_S<n>_G<m>.fastq` | Reads left unmapped by the last genome-based assembly |
| `Unmapped_S<n>.fastq` | Subset of the final unmapped reads that contain overrepresented sequences still unexplained after a protein-based state |
| `Unmapped_proccessed.out.mate1` | Primary unmapped reads after preprocessing (FASTQ format) |
| `Unmapped_suspected_CPA.fastq` | Reads with a suspected polyA tail |
| `Unmapped_suspected_CPA_rc.fastq` | Reads with a suspected polyT start |
| `Unmapped_suspected_Unknown.fastq` | All other preprocessed reads. These enter the BLAST cycle. |
| `Unmapped_suspected_sources.tsv` | The assigned source of every read |

> If the final file is `Unmapped.final_S0_G0.fastq`, CURATE stopped after the primary alignment. That file holds the primary unmapped reads **before** preprocessing. For the cleaned reads, use `Unmapped_suspected_Unknown.fastq`.

## 4.3. Sample mode: genomes

| File | Contents |
|---|---|
| `<organism>_S<n>_Contigs.fasta` / `.gff3` | Sequences retrieved from NCBI in state *n* |
| `<organism>_S0_Final.fasta` / `.gff3` | Reference genome plus the state 0 contigs. Created only if the second value of `-O` is `T`. |

In state 1, `<organism>` is `All`. The contigs come from any organism, so they represent the sources of the reads, not additions to your organism's genome.

## 4.4. Sample mode: reports

| File | One row per | Use it to see |
|---|---|---|
| `sample_report.tsv` | – | Everything below, in one file |
| `Preprocessing.tsv` | Preprocessing step | How many reads each step removed |
| `mapping_results.tsv` | Assembly | Input, mapped and unmapped read counts |
| `rep_records.tsv` | Representative sequence | The best BLAST hit of each sequence |
| `der_records.tsv` | Derivative sequence | Shorter versions of the representatives |
| `Assemblies.tsv` | Assembly | Counts of explained and unexplained sequences and reads |
| `Assemblies_cumulative.tsv` | State | The same counts, summed for each state |
| `assembly_stats_summary.tsv` | – | Number of states and assemblies, and the last one reached |
| `accession_sequences_genome_expansion.tsv` | Assembly | Sequences requested from and returned by NCBI |
| `fastq_outputs.tsv` | FASTQ file | Read counts and the most common read length |
| `genome_outputs.tsv` | Genome file | Number of sequences and annotations |
| `job_metadata.tsv` | – | Parameters used, run time and error count |

### Columns of `rep_records.tsv`

| Column | Name | Meaning |
|---|---|---|
| 1 | `Record_ID` | Sequence number |
| 2 | `Overrep_seq` | The overrepresented sequence |
| 3 | `Origin_assembly` | Assembly whose unmapped reads contained it |
| 4 | `Classified_assembly` | Assembly created from its classification |
| 5 | `Collapsed_derivatives` | Number of derivatives |
| 6 | `Frequency` | Read count reported by FastQC |
| 7 | `Explained` | `TRUE` if the hit passed the `-A` thresholds |
| 8 | `Incorporated` | `TRUE` if the hit was added to a contigs genome |
| 9 | `Query_length` | Length of the sequence |
| 10 | `Attempt` | Which `-A` attempt it passed |
| 11 | `Hit_acc_ID` | NCBI accession of the hit (`-` if none) |
| 12 | `Hit_type` | Nucleotide or protein |
| 13 | `Hit_source` | BLAST program that found it |
| 14 | `Hit_acc_length` | Full length of the accession |
| 15–19 | `Alignment_length`, `Query_coverage`, `Identity`, `E_value`, `Bit_score` | BLAST statistics |
| 20 | `Hit_organism_reference` | Organism of the hit |
| 21 | `Hit_subject` | Title of the hit |

A sequence that isn't explained in one state is searched again in the next, so it can appear in more than one row.

## 4.5. Consensus mode

| File | Contents |
|---|---|
| `Consensus_report.tsv` | One row per sample, with all main counts |
| `Consensus_accessions.tsv` | One row per contig: length, organism, category, number of samples, and aligned reads in each sample |
| `Consensus_rep_records.tsv`, `Consensus_der_records.tsv` | Sequence records of all samples |
| `Consensus_mapping_results.tsv` | Alignment results of all samples |
| `Consensus_assemblies.tsv`, `Consensus_assemblies_cumulative.tsv` | Assembly statistics of all samples |
| `Consensus_<organism>_S<n>_Contigs.fasta` / `.gff3` | Unique contigs of all samples in state *n* |
| `UnmappedFinal_Analysis/` | Overrepresented sequences that remain in the final unmapped reads |
| `job_metadata.tsv` | Input folders, number of valid samples, run time |

The categories in `Consensus_accessions.tsv` (such as `Ribosomal_rRNA` or `Mitochondrial_DNA`) come from keywords in the title of each hit. You can edit them under `hit_categories` in `parameters.txt`.

Files in `UnmappedFinal_Analysis/`:

| File | Contents |
|---|---|
| `ORS_UnmappedFinal_data.tsv` | Each remaining sequence, its frequency, and matches to the consensus records |
| `ORS_UnmappedFinal_seqs.fasta` | The same sequences in FASTA format |
| `ORS_UnmappedFinal_distribution.tsv` | Number of remaining sequences in each sample |
| `ORS_UnmappedFinal_summary.tsv` | Overall summary |

## 4.6. Glossary

| Term | Meaning |
|---|---|
| Overrepresented sequence | A sequence that FastQC reports as unusually frequent |
| Classified | Has at least one BLAST hit |
| Explained | Has a hit that passed the `-A` thresholds |
| Unexplained | Has a hit, but it didn't pass the thresholds |
| Unclassified | Has no BLAST hit |
| Failed | Unexplained or unclassified |
| Incorporated | Explained, and its hit was added to a contigs genome |

Next: [Data analysis](5-data-analysis.md)
