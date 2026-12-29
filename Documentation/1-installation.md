# 1. Installation

[Home](../README.md) · **Installation** · [Setup](2-setup.md) · [Usage](3-usage.md) · [Outputs](4-outputs.md) · [Data analysis](5-data-analysis.md)

## 1.1. System requirements

| Requirement | Details |
|---|---|
| Operating system | Linux. On Windows or macOS, use [Docker](#13-install-with-docker). |
| Shell | GNU Bash 5.0 or later |
| Internet | Required during runs: CURATE queries NCBI BLAST and E-utilities |
| Package manager | conda or mamba ([Miniforge](https://github.com/conda-forge/miniforge) is recommended) |

### Memory

STAR genome indexing needs the most memory. You set the limit with the third value of [`-H`](3-usage.md#star-indexing-and-alignment) (default: 16 GB).

| Reference genome | Value to use in `-H` | What CURATE does |
|---|---|---|
| Up to 1 GB (e.g. yeast, *E. coli*) | Any | Uses the standard STAR index settings |
| Over 1 GB (e.g. human, mouse) | `16` | Builds a sparser index, using 2 threads at most |
| Over 1 GB (e.g. human, mouse) | `32` or more | Builds a denser index, so alignment is faster |

> **Note:** For genomes over 1 GB, version 1.0_R4 accepts only `16`, or `32` and above. Values from 17 to 31 stop the run.

Sorting BAM files also uses up to 2 GB for each alignment thread (the second value of `-H`).

## 1.2. Install with conda (recommended)

```bash
git clone https://github.com/ILYAKAZHDAN/CURATE.git
cd CURATE
make
conda activate CURATE_env
curate -v
```

`make` creates an environment named `CURATE_env`, installs the [dependencies](../env.yml), and links the script to the command `curate`. The last command should print the CURATE version.

| Task | Command |
|---|---|
| Install with mamba instead | `make PKG_manager=mamba` |
| Check that all tools are present | `make test` |
| Update the dependencies | `make update` |
| Uninstall | `make uninstall` |

> **Keep the `CURATE` folder after installing.** The `curate` command is a link to the script inside it.

## 1.3. Install with Docker

Install [Docker](https://www.docker.com/) and git, then build the image. Docker image names must be lowercase:

```bash
git clone https://github.com/ILYAKAZHDAN/CURATE.git
cd CURATE
docker build -t curate_env .
```

The image contains the tools but not the script, so mount the repository folder when you run it:

```bash
docker run --rm -it -v "$(pwd)":/work curate_env \
  bash source/CURATE_v1.0_R4.sh -h
```

If CURATE reports missing write permissions on Linux, add `--user "$(id -u):$(id -g)"` after `docker run`.

Only files inside the mounted folder are visible to CURATE. To use data from elsewhere, add another mount, such as `-v /path/to/data:/data`, and refer to it as `/data`.

On Windows, Docker's memory limit is set through WSL. Create `%UserProfile%\.wslconfig` with the content below, run `wsl --shutdown`, and restart Docker Desktop:

```ini
[wsl2]
memory=20GB
```

## 1.4. Updating

```bash
cd CURATE
git pull
make update
```

Next: [Setup](2-setup.md)
