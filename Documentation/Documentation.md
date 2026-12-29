## Contents
* [**1. Installation and setup**](#1-installation-and-setup)
  * [1.1. System requirements](#11-system-requirements)
  * [1.2. Installation](#12-installation)
  * [1.3. Setup](#13-setup)
  * [1.4. Updates](#14-updates)
* [**2. Getting started**](#2-getting-started)
  * [2.1. Running Sample Processing Mode](#21-running-sample-processing-mode)
  * [2.2. Parameters & Customization](#22-parameters)
    * [2.2.1. Required parameters](#221-required-parameters)
    * [2.2.2. Optional parameters](#222-optional-parameters)
    * [2.2.3. Advanced parameters](#223-advanced-parameters)
    * 
  * [2.3. Template commands](#23-template-commands)

## 1. Installation and setup

Haven't installed CURATE before? No problem!
Follow the instructions in [1.1. System requirements](#11-system-requirements), [1.2. Installation](#12-installation) 
and [1.3. Setup](#13-setup) to get started.

### 1.1. System requirements

**System:** CURATE was written in Bash shell (version 5), and requires a Linux kernel that runs it.

**Requirements set:**
CURATE has a dynamic set of requirements, which are subject to change according to your file inputs,
(e.g., genome type, genome size, number of reads per sample, etc.) These requirements are largely based
on STAR's minimum requirements - but they are further lowered by CURATE's automatic adjustments.

| Genome size (Storage) | Reference example        | Minimum specifications (RAM + CPU) | 
|-----------------------|--------------------------|------------------------------------|
| ~5mb (~1MB)           | Escherichia coli         | ~1-2GB RAM, 2-4 threads            |
| ~12mb (~12MB)         | Saccharomyces cerevisiae | ~2-4GB RAM, 2-4 threads            |
| ~3.2gb (~2GB)         | Homo sapiens             | ~16GB RAM, 4-8 threads             |
| ~3.5gb (~3GB)**       | Mus musculus             | ~16GB RAM, 4-8 threads             |

*Logical CPUs are parallel to the number of threads
**Larger genomes and RNA-seq samples may require more RAM and threads

### 1.2. Installation

CURATE can be downloaded and installed in several ways. This README will mention two ways to do so.

### Installation via Conda or Mamba (recommended):

In this process, CURATE will be downloaded and installed alongside with [other dependencies](https://github.com/ILYAKAZHDAN/CURATE/blob/main/env.yml) it needs in a conda virtual environment.
You may also use mamba as an alternative package manager to install CURATE (See [Makefile](https://github.com/ILYAKAZHDAN/CURATE/blob/main/Makefile) for more information.)

Before getting started, please make sure that your system runs the following minimal prerequisites:
* git - https://git-scm.com/
* miniforge or similar distributions (conda/mamba) - https://github.com/conda-forge/miniforge

Once you have these dependencies installed, please execute the following commands in your current working directory:

```bash
git clone https://github.com/ILYAKAZHDAN/CURATE
cd CURATE
make
```

### Installation via Docker:

To install CURATE with Docker, you will need to set up Docker first. 
Please refer to this link to learn more about this procedure:
https://github.com/ILYAKAZHDAN/CURATE/blob/main/Install%20CURATE%20via%20Docker.md

### 1.3. Setup
Once installed, CURATE needs one last setup step - setting up the configuration directory.
This is where `parameters.txt` file will be stored, and it contains customizable default parameters 
for running CURATE. To finish this setup procedure, please follow these steps:

1) Open `CURATE_vX.X.sh`, and find **Line #30** where `parameters_txt_dir` is mentioned:

    `parameters_txt_dir="[None]" ##<<<<-- Replace '[None]' with your chosen directory`

2) Replace the value `[None]` with the directory of your choice.
3) Save the file and close it.

* This is a one-time setup, and won't be required again (even after updating CURATE with `./CURATE -update`.)
  However, if you manually download the new version from the repository, you will need to repeat this setup step.

### 1.4. Optional features
Once you have set up CURATE, you can optimize it and extend its functionality by enabling the following features:

#### 1.4.1. Contamination References for Preprocessing
As a standard practice, CURATE allows the user to set up a local contamination references database for the Preprocessing 
procedure, in order to clean the sample from reads that align to known artifacts (using Bowtie2 aligner.)
The basic setup sets the main user-specified root directory for the contamination references database, and automatically 
downloads both 'UniVec' and 'PhiX174' reference sequences, which will be saved under 'UniVec' and 'PhiX174' sub-directories, 
respectively.

To set up this feature, please use: `curate -cr`

#### NCBI API Key
CURATE heavily relies on NCBI's services for retrieving different kinds of data, including taxonomic metadata, BLAST hits,
and genome sequences. All of these types of data are subject to NCBI's user-rate limiting policies. By default, E-utils 
have a strict limit of 3 requests per second. However, this limit could be relaxed to 10 requests per second by setting up
your own NCBI API key. To do so, please open your NCBI's account settings, under "API Key Management":
https://account.ncbi.nlm.nih.gov/settings/

* NOTE: Using an API key is optional, since CURATE automatically adjusts the minimum requests rate. 
  However, it is a recommended practice for most users who are likely to have large hit sequences 
  and would like to ensure a stable user-server traffic.

## 2. Commands and parameters

Basic usage:

```bash
### Sample Processing Mode ###
curate \
-i [input FASTQ file(s)/dir] \
-f [input Genome_reference.fasta] \
-g [input Genome_reference.gff3] \
-o [output dir]
```
```bash
### Consensus Processing Mode ###
curate -c [input dir] [output dir]
```

### 2.1. General parameters

`-h/-help` - Get help

`-v/-version` - Get CURATE's current version

`-update` - Update CURATE. This updates CURATE to the latest version, and backs up the previous version and "parameters.txt".
It's always a good idea to stay up to date and receive the latest set of features and bug fixes.

`-cr` - Set up contamination references for Preprocessing. 
See [1.4.1. Contamination References for Preprocessing](#141-contamination-references-for-preprocessing) 
to learn more about this feature.

`-config` - Verifies the setup status of `parameters.txt` and its location

`-c/-consensus` - Runs CURATE in Consensus Processing Mode. Requires a directory of CURATE sample-processed files.
See 

### 2.2. Required parameters

#### Required parameters
`-i [input FASTQ file(s)/dir]` (str)
* Path to input FASTQ(s)
* expects: A directory / file(s) containing FASTQs - with extensions `.fastq`, `.fq` or `.fastq.gz` or `.fq.gz` (str)
* Examples:
  * `-i [Directory]` - Specifies a directory that CURATE will fetch all FASTQs in it (as mentioned above)
  * `-i [Sample.fastq]` - Specifies a specific FASTQ will target only that file
  * `-i "[Sample_S*.fastq]"` - Specifies a select-range of samples using wildcards
    * When using wildcards, **you must add double-quotes around the argument** (e.g., `"[Sample_S*.fastq]"`)
  * If a specific file is given - only that one will be brought as input.
  * Alternatively, if wildcards are used to specify a file or multiple files, double-quotes are required.

* Important notes:
  * Other FASTQ-like file extensions are not supported.
  * If the directory contains compressed files (e.g., `.fastq.gz` or `.fq.gz`), CURATE will automatically
    unzip their contents to a temporary FASTQ file - which will be used for processing, while keeping the
    original compressed file intact.
  * **NOTICE: Only single-read FASTQs can be used as input (Paired-end samples are not compatible)**
  * Each FASTQ file is expected to follow the 4-line read block format, as follows:


```bash
@HEADER
SEQUENCE
+ 
QUALITY
```

`-f [input Genome_reference.fasta]` (str)
* Genome sequence file (origin) of the organism of interest 
* expects: '.fasta' or '.fa' 
* The file should contain the original genome of the organism of interest

`-g [input Genome_reference.gff3]` (str)
* Genome annotation file (origin) of the organism of interest
* expects: '.gff3'
  * Note: '.gtf' or '.gff' annotation files are not supported, because their format is
    not compatible with CURATE. Instead, '.gff3' are accepted as input and should be provided. 
  * All attributions in the '.gff3' annotation file should match to the sequencing file '.fasta' 
  * Each '.gff3' annotation file should constitute the following parts:
    * ##gff-version 3 
    * ##sequence-region that defines the bounds of the contigs
    * ##metadata
    * Data attributions table containing:
      * `seqid, source, type, start, end, score, strand, phase, attributes`

`-o [Path]` (str)
* Output directory of the sample-specific, consensus results, and logs 
* This is the output directory where all the final files will be saved, including:

### 2.3. Optional parameters

#### _STAR Indexing and Alignment:_
`-x [Directory]`	
* Path to the directory of the indexed origin genome (for Primary STAR)
* syntax: `[Path]` (str)
* default: None

`-H [#1]:[#2]` 	 
* Number of threads that STAR will use for Genome Indexing and Alignment
* STAR expects at least 2 CPUs - for Genome Indexing and Alignment
* However, you should not set it to more than the number of available CPUs on your system.
* syntax: `[#1]:[#2]` (str)
  * `#1` = Number of threads for STAR Genome Indexing (int)
  * `#2` = Number of threads for STAR Align (int)
* default: `8:1` 

`-s [#1]:[#1],[#2]:[#2],[#3]:[#3],[#4]:[#4],[#5]:[#5]`
* Primary & Consecutive STAR Align mapping parameters (See README.md)
* Expects 10 values (2 values per parameter, for 5 parameters):
  * Colon ':' separates between Primary and Consecutive values for every parameter:
    * `[Value for Primary STAR]:[Value for Consecutive STARs]`
  * Comma ',' separates between the parameters (as shown in 'syntax' below)
* syntax: `[#1]:[#1],[#2]:[#2],[#3]:[#3],[#4]:[#4],[#5]:[#5]` (str)
  * `#1` = outFilterMismatchNoverLmax
  * `#2` = outFilterMultimapNmax
  * `#3` = outFilterMatchNminOverLread
  * `#4` = outFilterMatchNmin
  * `#5` = outFilterScoreMinOverLread
* default: `0.1:0.1,999:999,0.81:0.81,20:20,0.66:0.66`

#### _Outputs processing:_
`-O [#1]:[#2]:[#3]:[#4]:[#5]:[#6]:[#7]:[#8]:[#9]:[#10]`
* Specifies output of Genome sequences, annotations, FASTQs, reports, and logs (See README.md)
* Expects 10 values (separated by colon ':'), each `T` or `F` (str) (`T` = True, `F` = False)
* syntax: `[#1]:[#2]:[#3]:[#4]:[#5]:[#6]:[#7]:[#8]:[#9]:[#10]`
  * `#1` = Sample-specific genome additions (`.fasta` + `.gff3`)
  * `#2` = Sample-specific final genome (`.fasta` + `.gff3`)
  * `#3` = Consensus genome additions (`.fasta` + `.gff3`)
  * `#4` = Consensus final genome (`.fasta` + `.gff3`)
  * `#5` = Mapped reads (`.fastq`)
  * `#6` = Unmapped reads (`.fastq`)
  * `#7` = Unmapped explained overrep. reads (`.fastq`)
  * `#8` = Unmapped explained overrep. reads by assembly (`.fastq`)
  * `#9` = Unmapped unexplained overrep. reads (`.fastq`)
  * `#10` = Unexplained reads (`.fastq`)
* default: `T:F:T:F:T:T:T:T:T:T`

### 2.4. Advanced parameters (Optional)

#### _Outputs processing:_
`-T [#1]:[#2]:[#3]:[#4]:[#5]:[#6]` 
* Specifies output of temporary files (See README.md)
* Expects 5 values (separated by ':'), each `T` or `F` (`T` = True, `F` = False)
* syntax: `[#1]:[#2]:[#3]:[#4]:[#5]` (str)
  * `#1` = Temp. Input FASTQ files
  * `#2` = Temp. Output FASTQ files
  * `#3` = Temp. Genome files 
    * NOTE: If this flag is `T` and you run over multiple samples, CURATE will need to
      re-generate the original genome-indexing files.
  * `#4` = Temp. BAM files
  * `#5` = Temp. BLAST Query files
  * `#6` = Temp. BLAST Output files
* Setting `T` will keep the temporary files, while `F` will discard them
* default: `T:T:F:T:F`

#### _Preprocessing:_
`-p [#1],[#2],[#3],...[#N]`
* Preprocessing procedure of 'Unmapped.out.mate1' (after Primary STAR) (See README.md)
* Expects at least one utility identifier and its arguments (each utility-argument must 
  be separated by an equal sign '=')
* syntax: `[#1],[#2],[#3],...[#N]` (str)
  * Each parameter (#1, #2, ..., #N) stands for a custom utility that the user can specify 
  * `#1`, `#2`, `#3` ... `#N` = `[UtilityID]=[Arguments]`
* CURATE currently supports the following Utilities:

  * `FastP=None`
    * **FastP**: A preprocessing tool of FASTQ files - performs quality control, 
      automatically trims adapter sequences, filters low quality reads, and more.
    * To learn more about the tool, please refer to [FastP's GitHub Docs](https://github.com/OpenGene/fastp).
    * expected arguments: `None`
      * CURATE uses only the defaults of FastP, so it requires no arguments.
  
  * `Trimmomatic=[SlidingWindowSize:MinQuality]`
    * **Trimmomatic**: A preprocessing tool of FASTQ files - performs quality control,
      and remove low-quality bases, adapter sequences, short reads, etc.
    * To learn more about the tool, please refer to [Trimmomatic's GitHub Docs](https://github.com/usadellab/Trimmomatic).
    * expected arguments: `[SlidingWindowSize]:[MinQuality]`
      * `SlidingWindowSize` = Sliding Window Size that Trimmomatic scans (no. of bases)
      * `MinQuality` = Minimum Quality (Phred Scale) Threshold for the Sliding Window
      * If a specific read reaches (and is lower than) the minimum quality within a specific 
        sliding window, it will be discarded. Otherwise, it will be kept.
  
  * `3p_Repeats=[Min3pRepeatsThreshold%]`
    * **3p_Repeats**: A built-in CURATE utility that detects 3'-base repeats in read sequences 
      and discards them if there are any contiguous base repeats that reach the threshold percentage.
    * This utility applies for all types of 3'-base repeats - A/C/T/G.
    * It does NOT apply to N-content. To clean reads with N-content, please see the `N_Content` utility.
    * expected arguments: `[Min3pRepeatsThreshold%]`
      * `Min3pRepeatsThreshold%` = Minimum 3'-Repeats % Threshold to discard reads based on 3'-repeats
  
  * `N_Content=[MinNContentThreshold%]`
    * **N_Content**: A built-in CURATE utility that detects N-content bases in read sequences
      and discards them, provided that their relative frequency reaches the set threshold.
    * Contrary to `3p_Repeats`, this utility only counts the frequency of N-content, and does NOT rely on
      contiguous or non-contiguous N-bases.
    * expected arguments: `[MinNContentThreshold%]`
      * `MinNContentThreshold%` = Minimum N-Content % Threshold - discards all reads below this threshold
  
  * `MinLength=[MinReadLength]`
    * **MinLength**: A built-in CURATE utility that detects short reads and discards them, provided that
      their length is lower than the minimum read length threshold
    * expected arguments: `[MinReadLength]`
      * `MinReadLength` = Minimum read length (bp) - all shorter reads will be removed

  * `AbundantSeqs-[SeqID]=[Path]`
    * **AbundantSeqs**: A Bowtie2-based utility that detects reads with possible abundant sequences, as contamination
      sources. Bowtie2 aligns each read to the reference sequence - and all reads that align are discarded.
    * **Prerequisite: You must create indexed sequence files using Bowtie2 prior to calling this utility.**
    * To learn more about the tool, please refer to [Bowtie2's GitHub Docs](https://github.com/BenLangmead/bowtie2).
    * expected parameters: `[SeqID]`
      * `SeqID` = Sequence Identifier, used to identify specific abundant sequence references and differentiate them.
    * expected arguments: `[Path]`
      * `Path` = Directory path of the Bowtie2-indexed sequence files.

  * `LowComplexity-[LowCompID]=[Pattern]`
    * **LowComplexity**: A built-in CURATE utility that detects low-complexity patterns/regions in reads, 
      and filters them out - if there is a match. 
    * This utility supports Regex-based patterns, allowing a greater filtering flexibility.
    * expected parameters: `[LowCompID]`
      * `LowCompID` = Low Complexity Identifier, used to identify specific patterns and differentiate them.
    * expected arguments: `[Pattern]`
      * `Pattern` = The specific pattern of interest that CURATE will scan for - in the reads


* default: `FastP=None,Trimmomatic=5:20,MinLength=20,3p_Repeats=10,LowComplexity-PolyG=GGGGG$,LowComplexity-SlidingG=(G{1,}.{0,1}G{4,}|G{2,}.{0,1}G{3,}|G{3,}.{0,1}G{2,}|G{4,}.{0,1}G{1,})$,LowComplexity-SlidingC=(C{1,}.{0,1}C{4,}|C{2,}.{0,1}C{3,}|C{3,}.{0,1}C{2,}|C{4,}.{0,1}C{1,})$,N_Content=5`

`-r [#1]:[#2]`	
* Create FastQC reports while preprocessing 'Unmapped.out.mate1' (in Primary STAR)
* syntax: `[#1]:[#2]` (str)
  * `#1` = `T` or `F` (`T` = True, `F` = False)
  * `#2` = `T` or `F` (`T` = True, `F` = False)
* default: `F:T`

#### _BLAST and States:_
`-F [Number of Final State]`
* Last (Final) State Number - A terminal checkpoint that will stop CURATE's attribution cycles after it's reached.
* syntax: `[Number of Final State]` (int) 
* default: `2`

`-b "[#1]:[#2]:[#3]...[#N]"`	
* BLAST Commands (per State) (See README.md)
* Expects at least one value containing BLAST command (per State), separated by colon ':', while having the commands-block should be enclosed
  by double quotes '"..."'
* **Prerequisites**:
  * Every BLAST command must include the following BLAST-parameters and their argument placeholders:
    * `-query [temp_query]`, `-outfmt [output_format]` and `[temp_output]`
    * `-query [temp_query]` = Temporary query input for the BLAST command
    * `-outfmt [output_format]` = Tabular columns format (cannot be modified by the user)
    * `[temp_output]` = Temporary output for the BLAST command
  * The first BLAST command (State 0) must have an organism reference `-entrez_query [organism]`
  * Each command must be separated by a colon ':'
  * The entire block of commands should be enclosed by double quotes '"..."'
* syntax: `[#1]:[#2]:[#3]:...[#N]` (str)
  * `#1`, `#2`, `#3` ... `#N` = `[BLAST command per State]`
* default: 
```bash
"blastn -query [temp_query] -db nt -remote -entrez_query [organism] -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]:
blastn -query [temp_query] -db nt -remote -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]:
blastx -query [temp_query] -db refseq_protein -remote -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]"
```

`-q [#1]:[#2]:[#3]:...[#N]`	
* Query batch sizes (per State) are the numbers of query sequences that are sent to BLAST at once (= batch).
* This configuration allows the user to optimize the handling of sequences that are sent to BLAST.
* **CAUTION! Please do NOT set high batch sizes, since they may be more computationally demanding.
  In such case, there is a higher likelihood that BLAST's servers will penalize your job run - 
  resulting in unexpected errors or slower hit retrievals.**
* Expects a custom number of values that match to the number of State (see `-F`), which represents the number of
  query batch sizes for the states.
* syntax: `[#1]:[#2]:[#3]:...[#N]` (str)
* default: `70:40:30` (for 3 states, by default)

`-A [#1]:[#2]:[#3]:...[#N]`	
* Multiple attempts of hits filtering in BLAST by Identity (%) and Query Coverage (%) (per State) (See README.md)
* syntax: `[#1],[#2],[#3],...[#N]` (str)
* default: `100:100,100-100:100-95,100-100:100-95,100-100:100-95` (for 3 states, by default)

### 2.4. Default parameters
The following values represent the list of default parameters that are set by default in the `parameters.txt` file.
These defaults are applied when the user doesn't provide any argument for the optional parameters. The list also
includes advanced parameters, as well as parameters that are not part of the command-line options, but are rather used
to optimize the performance of CURATE and extend its functionality. The defaults are based on a combination of assumptions,
research and finetuned values that are designed to make CURATE more efficient and accurate. You may also modify these defaults 
if necessary. The following example is taken from the `parameters.txt` file and provides the customizable defaults for CURATE. 

```parameters.txt
### == Optional Parameters == ###

# STAR Indexing and Alignment #
default_x="[None]"
default_X="[None]"
default_H="2:4:16"
default_s="0.1:0.1,999:999,0.81:0.81,20:20,0.66:0.66"

# Outputs Processing #
default_O="T:F:T:F:T:T"

## == Advanced Parameters (Optional) == ##

# Outputs Processing #
default_T="T:T:F:T:T:T"

# Preprocessing #
default_p="FastP=None,Trimmomatic=5:20,MinLength=20,Bowtie2-UniVec=/lcrb/Ilya/CURATE_MScPipeline/Contamination_references/UniVec/UniVec,Bowtie2-PhiX174=/lcrb/Ilya/CURATE_MScPipeline/Contamination_references/PhiX174/PhiX174,3p_Repeats=10,LowComplexity-PolyG=GGGGG$,LowComplexity-SlidingG=(G{1,}.{0,1}G{4,}|G{2,}.{0,1}G{3,}|G{3,}.{0,1}G{2,}|G{4,}.{0,1}G{1,})$,LowComplexity-SlidingC=(C{1,}.{0,1}C{4,}|C{2,}.{0,1}C{3,}|C{3,}.{0,1}C{2,}|C{4,}.{0,1}C{1,})$,N_Content=5"
default_P="T:F:T"

cr_setup_dir="[Not set]"
# ^^ This is the set-up directory where the Contamination Sequences are stored.
#    If set to '[None]', you will be prompted to complete the setup by CURATE.
#    Replace with '[Not set]' to skip this setup.

rules_of_suspected_sources="CPA=A,R,tail,9,7,2;CPA_rc=T,F,tail,9,7,2;A_rich=A,F,region,7,7,0;T_rich=T,F,region,7,7,0"
# ^^ This is the set of rules that allows CURATE to detect suspected biological sources after preprocessing (in Primary STAR Align).
#    Replace with '[None]' to disable this analysis. This analysis will work only if Preprocessing is enabled.

# Overrepresented Sequences Classification and Reads Attribution #
default_F=2
default_b="blastn -query [temp_query] -db nt -remote -entrez_query [organism] -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]:blastn -query [temp_query] -db nt -remote -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]:blastx -query [temp_query] -db refseq_protein -remote -outfmt [output_format] -max_hsps 1 -max_target_seqs 5 | sort -k1.10n -k3,3nr -k4,4nr -k12,12nr >> [temp_output]"
default_q="15:10:10"
default_A="100:100,100-100:100-95,100-100:100-95"
default_d=75

# NCBI_API_KEY=[YOUR KEY] # Keep it private!
# ^^ The E-utils API key increases the requests limit to 10 requests/sec (from 3 requests/sec without an API key.) 
#    To increase your limit, uncomment "NCBI_API_KEY="[YOUR NCBI API KEY]", and replace '[YOUR NCBI API KEY]' 
#    with your API key. You can create your own API key in NCBI's account settings, under "API Key Management":
#    https://account.ncbi.nlm.nih.gov/settings/
#
#    * NOTE: Using an API key is optional, since CURATE automatically adjusts the minimum requests rate. 
#      However, it is a recommended practice for most users who are likely to have large hit sequences
#      and would like to ensure a stable user-server traffic.

### == Developer Settings == ###

# Inputs debugging #
debug_inputs=true 
# ^^ Keep it 'true' to print debugging logs of the inputs that the user provides

## The following parameters below must not be changed (unless you are a developer!) 

# Base Utilities for the Preprocessing Function #
default_preprocessing_base_utilities=("FastP" "Trimmomatic" "SeqTrim" "MinLength" "Bowtie2" "3p_Repeats" "LowComplexity" "N_Content")
# ^^ Keep it unchanged, unless you add an explicit preprocessing utility.

# BLAST Table Hits Format and Columns #
output_format='6 qaccver saccver pident qcovs length mismatch gapopen qstart qend sstart send slen evalue bitscore ssciname stitle'
# ^^ This is the BLAST hits format, it must NOT be changed!!

# This setting sets the maximum allocated percentage of RAM that is allocated to STAR
# By default, it's set to 95% to allow STAR to use the majority of RAM, but not reach the limit.
STAR_Index_RAM_limit_percent=95
```

## 2. Getting started
CURATE can be used in two main distinct modes:
1. **Sample Processing Mode** - Runs CURATE on raw FASTQ files and processes them individually (one-by-one), 
   outputting the expanded genome sets, attributable and depleted FASTQs, and report TSV files - per sample.
   This mode is more computationally expensive and requires more resources to run. 
   See [2.1. Running Sample Processing Mode](#21-running-sample-processing-mode) to learn more about this mode.
2. **Consensus Processing Mode** - Runs CURATE on the Sample-processed files, outputting the consensus 
   genome set and consensus report TSV files that are common for all selected samples. 

Choosing the right mode depends on your specific needs. If you haven't previously analyzed or preprocessed a FASTQ sample
by CURATE before, you should use the Sample Processing Mode. Otherwise, when you already have multiple Sample-processed outputs,
and you would like to aggregate the results for these samples, you should use the Consensus Processing Mode.

### Highlights of CURATE
![USAGE_Workflow](https://raw.githubusercontent.com/ILYAKAZHDAN/CURATE/ff4712d20f939005c35b3e964ad7898ad9ef8882/CURATE_Workflow.jpg)

### 2.1. Running Sample Processing Mode

CURATE takes in the genome and annotation reference files of the organism of interest, and the FASTQ sample files, 
and following a series of preprocessing, attribution and genome expansion analyzes, it outputs the expanded genome sets, 
attributable FASTQs, and report files.

The most basic command for running CURATE contains the following five parameters, and you must provide all of them. 
See [Section 2.2](#22-parameters) to learn more details about these parameters and their arguments.

```bash
curate \
-i [input FASTQ file(s)/dir] \
-f [input Genome_reference.fasta] \
-g [input Genome_reference.gff3] \
-t [input TaxID / Scientific name] \
-o [output dir]
```

### 2.1.1. Parameters
