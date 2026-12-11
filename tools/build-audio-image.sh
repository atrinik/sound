#!/usr/bin/env bash

# Run `docker build "$@"` for an audio toolchain image, retrying a failed build.
#
# The images install their pinned packages from snapshot.ubuntu.com, which can
# answer individual package fetches with 5xx errors for hours, and one failed
# fetch fails the whole apt transaction. Their apt step keeps /var/cache/apt in
# a BuildKit cache mount, which outlives a failed build, so a retry downloads
# only the packages that are still missing.

set -euo pipefail
# Stop on Ctrl-C or SIGTERM even when docker exits with an ordinary status, and
# re-raise the signal so that callers stop too.
trap 'trap - INT; kill -INT "$$"' INT
trap 'trap - TERM; kill -TERM "$$"' TERM

if (( $# == 0 )); then
  echo "usage: $0 DOCKER_BUILD_ARGUMENT..." >&2
  exit 2
fi

attempts=3
for (( attempt = 1; ; attempt++ )); do
  status=0
  docker build "$@" || status=$?
  if (( status == 0 )); then
    exit 0
  fi
  if (( status > 128 )); then
    # docker itself was killed by a signal: stop.
    exit "${status}"
  fi
  if (( attempt == attempts )); then
    echo "docker build failed ${attempts} times; giving up" >&2
    exit "${status}"
  fi
  delay=$(( attempt * 60 ))
  message="docker build failed with status ${status} (attempt ${attempt} of ${attempts}); retrying in ${delay}s"
  if [[ ${GITHUB_ACTIONS:-} == true ]]; then
    echo "::warning title=Audio toolchain image build retried::${message}"
  fi
  echo "${message}" >&2
  sleep "${delay}"
done
