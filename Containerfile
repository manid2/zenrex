# Test container for zenrex, run the tests with e.g.:
#   podman compose run --rm tests
#
# The GitHub Actions CI workflow builds this container and runs the same
# tests in it, so the tests run in the same environment locally and in CI.

FROM ubuntu:latest

# git is used by the gitconfig generator tests, zsh by the plugin loader
# test and ca-certificates by the checkout in CI. bash is part of the base
# image.
RUN apt-get update \
	&& apt-get install -y --no-install-recommends \
		ca-certificates git zsh \
	&& rm -rf /var/lib/apt/lists/*

WORKDIR /workspace

# The source is mounted at /workspace by the compose file. It is also
# copied here so that the container can run without a mount, e.g. in CI.
COPY . /workspace

CMD ["bash", "tests/run.bash"]
