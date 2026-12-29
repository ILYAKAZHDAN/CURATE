# 5. Data analysis

[Home](../README.md) · [Installation](1-installation.md) · [Setup](2-setup.md) · [Usage](3-usage.md) · [Outputs](4-outputs.md) · **Data analysis**

This page shows how to check, read and explore the results.

## 5.1. Check the run first

CURATE can print "Success!" even when a step failed, so check these before you interpret anything:

**1. Every sample has a report.** This lists the samples without one:

```bash
for d in results/*/outputs; do
  [ -f "$d/sample_report.tsv" ] || echo "Incomplete: $d"
done
```

**2. The log has no unexpected errors.**

```bash
grep -nE "Error|ERROR|command not found" results/logs/*.out
```

**3. STAR loaded the annotated splice junctions.**

```bash
grep "Annotated (sjdb)" results/*/S0_G0/STAR_Align/Log.final.out
```

If the number is 0 for an organism with introns, STAR couldn't read the exon–transcript links in your GFF3. See [Input files](3-usage.md#33-input-files).

**4. Preprocessing removed a reasonable number of reads.** Look for one step that removes nearly everything:

```bash
column -t -s $'\t' results/SAMPLE/outputs/Preprocessing.tsv | less -S
```

## 5.2. Questions and where to find the answers

| Question | File | Columns |
|---|---|---|
| How many reads mapped to the reference? | `mapping_results.tsv`, row `S0_G0` | `Total_mapped_reads`, `Total_input_reads` |
| How many more were recovered later? | `mapping_results.tsv`, other rows | `Total_mapped_reads` |
| What are the unmapped reads? | `rep_records.tsv` | `Hit_organism_reference`, `Hit_subject` |
| Which contaminants are shared by many samples? | `Consensus_accessions.tsv` | `Total_contributing_samples` |
| What remains unexplained? | `UnmappedFinal_Analysis/` | `Overrep_seq`, `Frequency` |

## 5.3. Examples

**Explained sequences, from most to least frequent:**

```bash
awk -F'\t' 'NR>1 && $7=="TRUE" {print $6"\t"$20"\t"$21}' \
  results/SAMPLE/outputs/rep_records.tsv | sort -k1,1nr | head -20
```

**Number of explained sequences for each organism:**

```bash
awk -F'\t' 'NR>1 && $7=="TRUE" {n[$20]++} END {for (o in n) print n[o]"\t"o}' \
  results/SAMPLE/outputs/rep_records.tsv | sort -k1,1nr
```

**Contigs found in the most samples:**

```bash
awk -F'\t' 'NR>1 {print $8"\t"$9"\t"$2"\t"$4"\t"$6}' \
  consensus/Consensus_accessions.tsv | sort -k1,1nr | head -20
```

**Load the consensus report in Python:**

```python
import pandas as pd

report = pd.read_csv("consensus/Consensus_report.tsv", sep="\t", na_values="None")
report["Primary_mapped_%"] = (
    100 * report["Primary_S0_G0_mapping_counts"] / report["Total_reads_count"]
)
print(report[["Sample", "Total_reads_count", "Primary_mapped_%"]])
```

## 5.4. Interpreting the results

- **CURATE explains frequent sequences, not every read.** It depends on FastQC's overrepresented sequences, so a contaminant spread evenly over a large genome can be missed.
- **FastQC shortens long reads.** For this analysis it uses only the first 50 bases of reads longer than 75 bp.
- **A hit is evidence, not proof.** A short sequence can match several species equally well, and CURATE keeps a single accession. Check important hits with a manual BLAST search.
- **"Contamination" can have many sources:** the laboratory, reagents, the original sample, or mislabelled database records.
- **Results depend on the date.** NCBI databases change, so the same sample can give different hits later. Record the date of every run. It is saved in `job_metadata.tsv`.
- **Reads can align to more than one contig.** Don't add up the read counts of different contigs as if they were separate reads.

## 5.5. What to report in a publication

- The CURATE version, and the versions of the [tools it uses](../REFERENCES.md)
- The reference genome and annotation, with release numbers
- Any parameter that differs from the defaults
- The dates of the runs and the BLAST databases searched
