# Test container for zenrex, run the tests with e.g.:
#   podman compose run --rm tests
#
# The GitHub Actions CI workflow builds this container and runs the same
# tests in it, so the tests run in the same environment locally and in CI.

FROM ubuntu:latest

# git is used by the gitconfig generator tests and zsh by the plugin
# loader test. bash is part of the base image.
RUN apt-get update \
	&& apt-get install -y --no-install-recommends \
		git zsh \
	&& rm -rf /var/lib/apt/lists/*

# The tests assert the behavior of the tool helpers for a regular user,
# e.g. is_root and bin_dir, and the setup scripts must report the root
# requirement instead of running a real install, so they run as a
# non-root user.
RUN useradd --create-home tester
USER tester

WORKDIR /workspace

# The source is mounted at /workspace by the compose file. It is also
# copied here so that the container can run without a mount, e.g. in CI.
COPY . /workspace

CMD ["bash", "tests/run.bash"]
