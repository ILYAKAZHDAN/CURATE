# 2. Setup

[Home](../README.md) · [Installation](1-installation.md) · **Setup** · [Usage](3-usage.md) · [Outputs](4-outputs.md) · [Data analysis](5-data-analysis.md)

CURATE reads its default settings from `parameters.txt`. Review the points below before your first run.

| Step | Needed? |
|---|---|
| [2.1. Check where `parameters.txt` is](#21-the-configuration-files) | Yes |
| [2.2. Set your organism](#22-set-your-organism) | Yes, unless you work with human samples |
| [2.3. Set up the contamination references](#23-contamination-references) | Yes: either set them up or remove them |
| [2.4. Add an NCBI API key](#24-ncbi-api-key) | Optional |

## 2.1. The configuration files

| File | Contents |
|---|---|
| `config.txt` | The folder that holds `parameters.txt`. CURATE creates it next to the script on the first run. |
| `parameters.txt` | The default value of every optional parameter |

```bash
curate -par                 # show where parameters.txt is
curate -set_par /new/folder # move parameters.txt to another folder
```

You need write permission in the folder that contains the script.

A value given on the command line always overrides `parameters.txt`, for that run only.

## 2.2. Set your organism

CURATE first searches for sequences **within your organism**. This is set by `-entrez_query` in the first BLAST command of `default_b`, and the default is human:

```
-entrez_query \"Homo sapiens[organism]\"
```

For another organism, change the name or use an NCBI taxonomy ID:

```
-entrez_query \"Mus musculus[organism]\"
-entrez_query \"txid10090[organism]\"
```

Keep the backslashes before the quotes.

> **Important:** CURATE does not check that this organism matches your reference genome (`-f`).

## 2.3. Contamination references

By default, preprocessing removes reads that match two known contaminants, using Bowtie2:

- **UniVec:** vector, adapter and primer sequences
- **PhiX174:** the Illumina sequencing control

`parameters.txt` contains the placeholder `[YOUR PATH]` for both. **A run stops with an error until you replace or remove them.**

### Option A: set them up

```bash
curate -cr
```

This asks for a folder, downloads both sequences and builds the Bowtie2 indexes. Then put the paths into `default_p` in `parameters.txt`:

```
Bowtie2-UniVec=/your/folder/UniVec/UniVec,Bowtie2-PhiX174=/your/folder/PhiX174/PhiX174
```

The path ends with the index *prefix*, not the folder: the folder `UniVec`, followed by the prefix `UniVec`.

### Option B: run without them

Delete both `Bowtie2-...=[YOUR PATH],` entries from `default_p`.

### Adding your own reference

```bash
bowtie2-build my_sequences.fasta /your/folder/MyRef/MyRef
```

Then add `Bowtie2-MyRef=/your/folder/MyRef/MyRef` to `default_p`.

## 2.4. NCBI API key

An API key raises NCBI's limit from 3 to 10 requests per second. CURATE then waits 0.5 seconds between requests instead of 3. It affects the retrieval of sequences and organism names, not the BLAST search itself.

1. Create a key in your [NCBI account settings](https://account.ncbi.nlm.nih.gov/settings/), under "API Key Management".
2. In `parameters.txt`, remove the `#` from this line and add your key:

```
NCBI_API_KEY="your_key_here"
```

> **Keep the key private.** Never commit a `parameters.txt` that contains it.

Next: [Usage](3-usage.md)
