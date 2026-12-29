# Tools, databases and references

If you use CURATE in a publication, please also cite the following tools below.

## Bioinformatic tools

| Tool        | Version | Role in CURATE                               | License          | Reference                                                              |
|-------------|---------|----------------------------------------------|------------------|------------------------------------------------------------------------|
| STAR        | 2.7.10b | Primary and consecutive alignment            | MIT              | [[1]](#ref-star)                                                       |
| BLAST+      | 2.16.0  | Identifying the source of unmapped reads     | Public domain    | [[2]](#ref-blast-1990), [[3]](#ref-blast-1997), [[4]](#ref-blast-plus) |
| FastQC      | 0.12.1  | Detecting overrepresented sequences          | GPL-3.0-or-later | [[5]](#ref-fastqc)                                                     |
| fastp       | 1.1.0   | Adapter and polyG trimming                   | MIT              | [[6]](#ref-fastp-2018), [[7]](#ref-fastp-2025)                         |
| Trimmomatic | 0.40    | Quality trimming                             | GPL-3.0          | [[8]](#ref-trimmomatic-2014), [[9]](#ref-trimmomatic-2026)             |
| Bowtie2     | 2.5.4   | Removing contaminant reads (UniVec, PhiX174) | GPL-3.0-or-later | [[10]](#ref-bowtie2)                                                   |
| SAMtools    | 1.21    | Sorting, merging and converting BAM files    | MIT              | [[11]](#ref-samtools)                                                  |

## Dependencies

| Tool          | Version | Role in CURATE                                       | License                          | Reference                  |
|---------------|---------|------------------------------------------------------|----------------------------------|----------------------------|
| Entrez-Direct | 22.4    | Installed with BLAST+; not called directly by CURATE | Public domain                    | [[12]](#ref-entrez-direct) |
| curl          | 8.12.1  | Requests to NCBI E-utilities                         | curl                             | [[13]](#ref-curl)          |
| jq            | 1.8.1   | Reading JSON metadata from E-utilities               | MIT                              | [[14]](#ref-jq)            |
| Perl          | 5.32.1  | Parsing the preprocessing options                    | Artistic-1.0 or GPL-1.0-or-later | [[15]](#ref-perl)          |

## System packages

GNU Bash 5.0, GNU Awk 5.1.0, Python 3.11.13, wget, gzip, unzip

## Reference data

| Resource                 | Version                                                                         | Reference                                                    |
|--------------------------|---------------------------------------------------------------------------------|--------------------------------------------------------------|
| Human genome             | GRCh38.p14 (GCA_000001405.29)                                                   | [[16]](#ref-grch38)                                          |
| Gene annotation          | Ensembl release 115 (`Homo_sapiens.GRCh38.115.gff3`), equivalent to GENCODE v49 | [[17]](#ref-ensembl), [[18]](#ref-gencode)                   |
| UniVec                   | Build 10.0                                                                      | [[19]](#ref-univec)                                          |
| PhiX174 genome           | NC_001422.1                                                                     | [[20]](#ref-phix)                                            |
| BLAST databases (remote) | `nt`, `refseq_protein`                                                          | [[21]](#ref-ncbi), [[22]](#ref-genbank), [[23]](#ref-refseq) |

## Fusion detection benchmarks (Thesis only)

| Tool   | Version | Role                                | License | Reference           |
|--------|---------|-------------------------------------|---------|---------------------|
| Arriba | 2.5.1   | Fusion calling: CURATE vs STAR-only | MIT     | [[24]](#ref-arriba) |

## References

1. <a id="ref-star"></a>Dobin A, Davis CA, Schlesinger F, et al. STAR: ultrafast universal RNA-seq aligner. Bioinformatics. 2013;29(1):15-21. https://doi.org/10.1093/bioinformatics/bts635
2. <a id="ref-blast-1990"></a>Altschul SF, Gish W, Miller W, et al. Basic local alignment search tool. J Mol Biol. 1990;215(3):403-410. https://doi.org/10.1016/S0022-2836(05)80360-2
3. <a id="ref-blast-1997"></a>Altschul SF, Madden TL, Schäffer AA, et al. Gapped BLAST and PSI-BLAST: a new generation of protein database search programs. Nucleic Acids Res. 1997;25(17):3389-3402. https://doi.org/10.1093/nar/25.17.3389
4. <a id="ref-blast-plus"></a>Camacho C, Coulouris G, Avagyan V, et al. BLAST+: architecture and applications. BMC Bioinformatics. 2009;10:421. https://doi.org/10.1186/1471-2105-10-421
5. <a id="ref-fastqc"></a>Andrews S. FastQC: a quality control tool for high throughput sequence data. Babraham Bioinformatics; 2010. https://www.bioinformatics.babraham.ac.uk/projects/fastqc/
6. <a id="ref-fastp-2018"></a>Chen S, Zhou Y, Chen Y, et al. fastp: an ultra-fast all-in-one FASTQ preprocessor. Bioinformatics. 2018;34(17):i884-i890. https://doi.org/10.1093/bioinformatics/bty560
7. <a id="ref-fastp-2025"></a>Chen S. fastp 1.0: an ultra-fast all-round tool for FASTQ data quality control and preprocessing. iMeta. 2025;4(5):e70078. https://doi.org/10.1002/imt2.70078
8. <a id="ref-trimmomatic-2014"></a>Bolger AM, Lohse M, Usadel B. Trimmomatic: a flexible trimmer for Illumina sequence data. Bioinformatics. 2014;30(15):2114-2120. https://doi.org/10.1093/bioinformatics/btu170
9. <a id="ref-trimmomatic-2026"></a>Beier S, Bolger AM, Bolger ME, et al. Trimmomatic: a decade of feature-rich, high-performance NGS read preprocessing. Bioinformatics. 2026;42(6):btag331. https://doi.org/10.1093/bioinformatics/btag331
10. <a id="ref-bowtie2"></a>Langmead B, Salzberg SL. Fast gapped-read alignment with Bowtie 2. Nat Methods. 2012;9(4):357-359. https://doi.org/10.1038/nmeth.1923
11. <a id="ref-samtools"></a>Danecek P, Bonfield JK, Liddle J, et al. Twelve years of SAMtools and BCFtools. GigaScience. 2021;10(2):giab008. https://doi.org/10.1093/gigascience/giab008
12. <a id="ref-entrez-direct"></a>Kans J. Entrez Direct: E-utilities on the Unix Command Line. 2013 Apr 23 [updated 2026 Dec 21]. In: Entrez Programming Utilities Help [Internet]. Bethesda (MD): National Center for Biotechnology Information (US); 2010-. https://www.ncbi.nlm.nih.gov/books/NBK179288/
13. <a id="ref-curl"></a>Stenberg D. curl. Version 8.12.1 [software]. 2025 [cited 2026 Dec 29]. https://curl.se/
14. <a id="ref-jq"></a>Dolan S. jq: command-line JSON processor. Version 1.8.1 [software]. 2025 [cited 2026 Dec 29]. https://github.com/jqlang/jq
15. <a id="ref-perl"></a>Wall L, Perl 5 Porters. Perl. Version 5.32.1 [software]. 2021 [cited 2026 Dec 29]. https://www.perl.org/
16. <a id="ref-grch38"></a>Schneider VA, Graves-Lindsay T, Howe K, et al. Evaluation of GRCh38 and de novo haploid genome assemblies demonstrates the enduring quality of the reference assembly. Genome Res. 2017;27(5):849-864. https://doi.org/10.1101/gr.213611.116
17. <a id="ref-ensembl"></a>Yates AD, Austine-Orimoloye O, Azov AG, et al. Ensembl 2026. Nucleic Acids Res. 2026;54(D1):D1053-D1060. https://doi.org/10.1093/nar/gkaf1239
18. <a id="ref-gencode"></a>Mudge JM, Carbonell-Sala S, Diekhans M, et al. GENCODE 2025: reference gene annotation for human and mouse. Nucleic Acids Res. 2025;53(D1):D966-D975. https://doi.org/10.1093/nar/gkae1078
19. <a id="ref-univec"></a>National Center for Biotechnology Information. The UniVec Database, build 10.0. 2017. https://ftp.ncbi.nlm.nih.gov/pub/UniVec/
20. <a id="ref-phix"></a>Sanger F, Air GM, Barrell BG, et al. Nucleotide sequence of bacteriophage phi X174 DNA. Nature. 1977;265(5596):687-695. https://doi.org/10.1038/265687a0
21. <a id="ref-ncbi"></a>Haro KJ, Bolton EE, Fine AM, et al. Database resources of the National Center for Biotechnology Information in 2027. Nucleic Acids Res. 2026:gkag1211. https://doi.org/10.1093/nar/gkag1211
22. <a id="ref-genbank"></a>Benson DA, Clark K, Karsch-Mizrachi I, et al. GenBank. Nucleic Acids Res. 2015;43(Database issue):D30-D35. https://doi.org/10.1093/nar/gku1216
23. <a id="ref-refseq"></a>Goldfarb T, Kodali VK, Pujar S, et al. NCBI RefSeq: reference sequence standards through 25 years of curation and annotation. Nucleic Acids Res. 2025;53(D1):D243-D257. https://doi.org/10.1093/nar/gkae1038
24. <a id="ref-arriba"></a>Uhrig S, Ellermann J, Walther T, et al. Accurate and efficient detection of gene fusions from RNA sequencing data. Genome Res. 2021;31(3):448-460. https://doi.org/10.1101/gr.257246.119
