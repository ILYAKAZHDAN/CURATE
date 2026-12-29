# Tools, databases and references used by CURATE

If you use CURATE in a publication, please also cite the tools below.

## Bioinformatic tools
| Tool        | Version | Use cases                                | License              | Reference                                   |
|-------------|---------|------------------------------------------|----------------------|---------------------------------------------|
| fastp       | 1.1.0   | Adapter trimming and quality filtering   | MIT                  | [[1]](#ref-1), [[2]](#ref-2)                |
| trimmomatic | 0.40    | Quality filtering                        | GPLv3                | [[3]](#ref-3), [[4]](#ref-4)                |
| star        | 2.7.10b | Primary and iterative alignment          | <check your version> | [[5]](#ref-5)                               |
| blast+      | 2.16.0  | Identifying the source of unmapped reads | Public domain        | [[6]](#ref-6), [[7]](#ref-7), [[8]](#ref-8) |
| fastqc      | 0.12.1  | Detecting overrepresented sequences      | <check>              | [[9]](#ref-9)                               |
| samtools    | 1.21    | BAM sorting, reading, and conversion     | MIT                  | [[10]](#ref-10)                             |

## Dependencies
| Tool          | Version | Use cases                             | License              | Reference       |
|---------------|---------|---------------------------------------|----------------------|-----------------|
| entrez-direct | 22.4    | Downloading E-utils data              | MIT                  | [[11]](#ref-11) |
| curl          | 8.12.1  | Downloading references data           | GPLv3                | [[12]](#ref-12) |
| perl          | 5.32.1  | Scripting and automation              | <check your version> | [[13]](#ref-13) |
| jq            | 1.8.1   | Retrieving JSON metadata from E-utils | Public domain        | [[14]](#ref-14) |
| zipp          | 4.1.0   | Unzipping FASTQ files                 | <check>              | [[15]](#ref-15) | 

## System packages
GNU Bash 5.0, GNU Awk 5.1.0, Python 3.11.13

## Genome, sequences, and databases
| Resource          | Version                                                          | Reference                                         |
|-------------------|------------------------------------------------------------------|---------------------------------------------------|
| Sequence genome   | GRCh38, release 14 [GenBank assembly accession GCA_000001405.29] | [[16]](#ref-16), [[17]](#ref-17)                  |
| Genome annotation | GENCODE v49                                                      | [[18]](#ref-18)                                   |
| UniVec            | build 10.0                                                       | [[19]](#ref-19)                                   |
| PhiX174           | RefSeq accession NC_001422.1                                     | [[20]](#ref-20)                                   |
| BLAST databases   | remote BLAST databases (nt, refseq_protein)                      | [[21]](#ref-21), [[22]](#ref-22), [[23]](#ref-23) |

## Fusion detection benchmarks
| Tool   | Version  | Role                                      | License | Reference       |
|--------|----------|-------------------------------------------|---------|-----------------|
| STAR   | 2.7.10b  | Primary alignment and fusion detection    | GPLv3   | [[5]](#ref-5)   |
| Arriba | <x.y.z>  | Fusion calling tests, CURATE vs STAR-only | <check> | [[24]](#ref-24) |

## References
1. <a id="ref-1"></a> Chen, S., fastp 1.0: An ultra-fast all-round tool for FASTQ data quality control and preprocessing. iMeta, 2025. 4(5): p. e70078.
2. <a id="ref-2"></a> Chen, S., et al., fastp: an ultra-fast all-in-one FASTQ preprocessor. Bioinformatics, 2018. 34(17): p. i884-i890.
3. <a id="ref-3"></a> Beier, S., et al., Trimmomatic: a decade of feature-rich, high-performance NGS read preprocessing. Bioinformatics, 2026. 42(6). 
4. <a id="ref-4"></a> Bolger, A.M., M. Lohse, and B. Usadel, Trimmomatic: a flexible trimmer for Illumina sequence data. Bioinformatics, 2014. 30(15): p. 2114-2120.
5. <a id="ref-5"></a> Dobin, A., et al., STAR: ultrafast universal RNA-seq aligner. Bioinformatics, 2013. 29(1): p. 15-21.
6. <a id="ref-6"></a> Altschul, S.F., et al., Basic local alignment search tool. J Mol Biol, 1990. 215(3): p. 403-10.
7. <a id="ref-7"></a> Altschul, S.F., et al., Gapped BLAST and PSI-BLAST: a new generation of protein database search programs. Nucleic Acids Res, 1997. 25(17): p. 3389-402.
8. <a id="ref-8"></a> Camacho C, Coulouris G, Avagyan V, et al. BLAST+: architecture and applications. BMC Bioinformatics. 2009;10:421. https://doi.org/10.1186/1471-2105-10-421
9. <a id="ref-9"></a> Andrews, S., FastQC:  A Quality Control Tool for High Throughput Sequence Data. 2010, Babraham Bioinformatics, Babraham Institute: Cambridge, United Kingdom.
10. <a id="ref-10"></a> Danecek, P., Bonfield, J. K., Liddle, J., Marshall, J., Ohan, V., Pollard, M. O., Whitwham, A., Keane, T., McCarthy, S. A., Davies, R. M., & Li, H. (2021). Twelve years of SAMtools and BCFtools. GigaScience, 10(2), giab008. https://doi.org/10.1093/gigascience/giab008
11. <a id="ref-11"></a> Kans J. Entrez Direct: E-utilities on the Unix Command Line. 2013 Apr 23 [Updated 2026 Dec 21]. In: Entrez® Programming Utilities Help [Internet]. Bethesda (MD): National Center for Biotechnology Information (US); 2010-. Available from: https://www.ncbi.nlm.nih.gov/books/NBK179288/
12. <a id="ref-12"></a> Stenberg D. curl [software]. Version 8.12.1. 2025 Feb 13 [cited 2026 Dec 29]. Available from: https://curl.se/
13. <a id="ref-13"></a> Wall L, Perl 5 Porters. Perl [software]. Version 5.32.1. The Perl Foundation; 2021 [cited 2026 Dec 29]. Available from: https://www.perl.org/
14. <a id="ref-14"></a> Dolan S. jq: Command-line JSON processor. Version 1.8.1 [software]. GitHub; 2025 [cited 2026 Dec 29]. Available from: https://github.com/jqlang/jq
15. <a id="ref-15"></a> Coombs JR. zipp: a pathlib-compatible Zipfile object wrapper. Version 4.1.0 [software]. GitHub; 2026 May 18 [cited 2026 Dec 29]. Available from: https://github.com/jaraco/zipp
16. Genome annotations and reference sequences were obtained from Ensembl release 115 (September 2025 archive: https://sep2025.archive.ensembl.org) [GenBank assembly accession: GCA_000001405.29]
17. Schneider, V.A., et al., Evaluation of GRCh38 and de novo haploid genome assemblies demonstrates the enduring quality of the reference assembly. Genome Res, 2017. 27(5): p. 849-864.
18. Mudge, Jonathan M., et al., GENCODE 2025: reference gene annotation for human and mouse. Nucleic Acids Research, 2025. 53(D1): p. D966-D975.
19. (NCBI), N.C.f.B.I., The UniVec Database (Build 10.0). 2017.
20. Sanger, F., et al., Nucleotide sequence of bacteriophage phi X174 DNA. Nature, 1977. 265(5596): p. 687-95.
21. Haro KJ, Bolton EE, Fine AM, Kelly C, Kim S, Landrum M, Lathrop S, Rangwala SH, Ward M, Chan J, Klimke W, Clough E, Soboleva A, Malheiro A, Murphy TD, Phan L, Pujar S, Trawick BW, Schneider VA, Pruitt KD. Database resources of the National Center for Biotechnology Information in 2027. Nucleic Acids Res [Internet]. 2026 [cited 2026 Dec 29];gkag1211. Available from: Oxford Academic advance article doi:10.1093/nar/gkag1211.
22. Benson DA, Clark K, Karsch-Mizrachi I, Lipman DJ, Ostell J, Sayers EW. GenBank. Nucleic Acids Res. 2015;43:D30–D35. doi: 10.1093/nar/gku1216.
23. Goldfarb, T., et al., NCBI RefSeq: reference sequence standards through 25 years of curation and annotation. Nucleic Acids Res, 2025. 53(D1): p. D243-D257.
24. Uhrig S, Ellermann J, Walther T, et al. Accurate and efficient detection of gene fusions from RNA sequencing data. Genome Res. 2021;31(3):448-460. https://doi.org/10.1101/gr.257246.119