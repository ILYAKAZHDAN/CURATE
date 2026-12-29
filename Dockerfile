## CURATE Dockerfile ##
# Builds an image with the tools CURATE needs. The script itself is not
# included: mount the repository folder into /work when running.
FROM mambaorg/micromamba:1.5.10

# Install the same pinned versions as the conda installation
COPY env.yml /tmp/env.yml
RUN micromamba create -y -n CURATE_env -f /tmp/env.yml \
    && micromamba clean --all --yes

ENV PATH=/opt/conda/envs/CURATE_env/bin:$PATH
WORKDIR /work
CMD ["bash"]
