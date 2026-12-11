#!/usr/bin/env bash

# Carry the audio toolchain images' apt downloads from one CI run to the next.
#
# The audio Dockerfiles install their pinned packages from snapshot.ubuntu.com
# with /var/cache/apt and /var/lib/apt/lists in BuildKit cache mounts. CI keeps
# the downloaded .debs and the indexes apt verifies them against in a GitHub
# Actions cache entry that only main writes
# (.github/workflows/audio-apt-cache.yml), and copies it back into those cache
# mounts before a build. The build itself is unchanged: apt checks each cached
# .deb against its index and downloads only what is missing, and when the
# mirror fails it keeps the cached indexes, so an outage does not stop it.
#
#   key            Print the cache key. It hashes every file that decides the
#                  package set, so a changed Dockerfile or manifest misses.
#   export DIR     Copy the current builder's apt cache mounts into DIR, with
#                  the base image's apt sources.
#   seed DIR       Copy an exported DIR into the current builder's apt cache
#                  mounts.
#
# Both refuse a DIR that lacks a .deb or the apt sources. For every suite of
# a binary (Types: deb) stanza of those sources, they also require the
# InRelease index of the UBUNTU_SNAPSHOT that tools/audio/Dockerfile pins, and
# at most one amd64 Packages index of that snapshot per configured component:
# exactly one where this InRelease lists the index as non-empty. Indexes of
# other repositories or snapshots are ignored. apt only warns when an index fails to
# download, so a capture taken while the mirror fails would otherwise be saved
# with an index missing.
#
# export and seed run a small build on the audio toolchain base image through
# tools/build-audio-image.sh. The cache mounts belong to the whole builder, so
# seed changes them for every Dockerfile built there: use it on a CI runner or
# on a builder of its own.

set -euo pipefail

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)

# Every file that decides which packages the audio images install, or how
# this script stores them.
key_files=(
  manifests/audio-toolchain.json
  manifests/classic-audio-toolchain.json
  manifests/playtest-audio-toolchain.json
  tools/audio-apt-cache.sh
  tools/audio/Dockerfile
  tools/audio/classic-runtime.Dockerfile
  tools/audio/playtest.Dockerfile
)

# The cache mounts exactly as the audio Dockerfiles declare them. BuildKit
# identifies a cache mount by its id, which defaults to the target.
cache_mounts='--mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt/lists,sharing=locked'

usage() {
  echo "usage: $0 key | export DIRECTORY | seed DIRECTORY" >&2
  exit 2
}

# The generated Dockerfiles start like tools/audio/Dockerfile: the same
# pinned frontend, which decides how cache mounts are named, and the same base
# image, which the audio builds pull anyway.
dockerfile_header() {
  local syntax image
  syntax=$(sed -n '1{/^# syntax=/p}' "${root}/tools/audio/Dockerfile")
  image=$(awk '$1 == "FROM" { print $2; exit }' "${root}/tools/audio/Dockerfile")
  if [[ -z ${syntax} || -z ${image} ]]; then
    echo "tools/audio/Dockerfile names no frontend or no base image" >&2
    exit 1
  fi
  printf '%s\n\nFROM %s' "${syntax}" "${image}"
}

# apt's file name prefix for the lists of the pinned snapshot: the URI without
# its scheme, with / turned into _. The Dockerfiles append the trailing /
# themselves, and apt escapes characters such as _, : and ~, so only plain
# https URIs without those characters are accepted.
lists_prefix() {
  local snapshot rest
  snapshot=$(sed -n 's/^ARG UBUNTU_SNAPSHOT=//p' "${root}/tools/audio/Dockerfile")
  rest=${snapshot#https://}
  if [[ ${snapshot} != https://* || ! ${rest} =~ ^[A-Za-z0-9.-]+(/[A-Za-z0-9.-]+)*$ ]]; then
    echo "tools/audio/Dockerfile pins no plain https UBUNTU_SNAPSHOT" >&2
    exit 1
  fi
  printf '%s\n' "${rest//\//_}"
}

# Report what an exported cache holds, and fail if it cannot serve a build.
check_cache() {
  local directory=$1 sources=$1/sources/ubuntu.sources
  local packages=() indexes=() targets suite component release prefix
  prefix=$(lists_prefix)
  shopt -s nullglob
  packages=("${directory}"/archives/*.deb)
  shopt -u nullglob
  if (( ${#packages[@]} == 0 )) || [[ ! -s ${sources} ]]; then
    echo "${directory} holds no .deb packages or no apt sources" >&2
    exit 1
  fi
  # Every suite and component pair of the binary (Types: deb) deb822 sources.
  targets=$(awk '
    function flush(  i, j, s, c) {
      if (types ~ / deb( |$)/ && suites != "" && components != "") {
        split(suites, s, " ")
        split(components, c, " ")
        for (i in s) for (j in c) print s[i], c[j]
      }
      types = suites = components = ""
    }
    /^[[:space:]]*$/ { flush(); next }
    /^Types:/ { $1 = ""; types = $0 }
    /^Suites:/ { $1 = ""; suites = $0 }
    /^Components:/ { $1 = ""; components = $0 }
    END { flush() }
  ' "${sources}")
  if [[ -z ${targets} ]]; then
    echo "${sources} configures no suites" >&2
    exit 1
  fi
  while read -r suite component; do
    release=${directory}/lists/${prefix}_dists_${suite}_InRelease
    shopt -s nullglob
    indexes=("${directory}/lists/${prefix}_dists_${suite}_${component}_binary-amd64_Packages"*)
    shopt -u nullglob
    if [[ ! -f ${release} ]]; then
      echo "${directory} has no ${prefix} InRelease index for ${suite}" >&2
      exit 1
    fi
    if (( ${#indexes[@]} > 1 )); then
      echo "${directory} has several Packages indexes for ${suite} ${component}" >&2
      exit 1
    fi
    if awk -v path="${component}/binary-amd64/Packages" \
        '$3 == path && $2 > 0 { found = 1 } END { exit !found }' "${release}" \
        && (( ${#indexes[@]} == 0 )); then
      echo "${directory} has no ${prefix} Packages index for ${suite} ${component}" >&2
      exit 1
    fi
  done <<<"${targets}"
  shopt -s nullglob
  indexes=("${directory}/lists/${prefix}_dists_"*_Packages*)
  shopt -u nullglob
  echo "${directory}: ${#packages[@]} packages, ${#indexes[@]} Packages indexes"
}

# Each call passes a new AUDIO_APT_CACHE_RUN so that BuildKit never reuses an
# earlier result of the copying step. --no-cache would not do: BuildKit then
# replaces the step's cache mounts with empty ones.
build() {
  "${root}/tools/build-audio-image.sh" --platform linux/amd64 \
    --build-arg "AUDIO_APT_CACHE_RUN=$(date -u +%Y%m%dT%H%M%S.%NZ)-$$" "$@"
}

command=${1:-}
case ${command} in
  key)
    (( $# == 1 )) || usage
    digest=$(cd -- "${root}" && sha256sum -- "${key_files[@]}" | sha256sum)
    printf 'audio-apt-linux-amd64-%s\n' "${digest%% *}"
    exit 0
    ;;
  export | seed)
    (( $# == 2 )) || usage
    directory=$2
    ;;
  *)
    usage
    ;;
esac

header=$(dockerfile_header)
work=$(mktemp -d)
trap 'rm -rf -- "${work}"' EXIT

if [[ ${command} == export ]]; then
  if [[ -e ${directory} && -n $(ls -A -- "${directory}") ]]; then
    echo "export directory must be empty: ${directory}" >&2
    exit 1
  fi
  mkdir "${work}/context"
  cat >"${work}/Dockerfile" <<EOF
${header} AS collect
USER root
ARG AUDIO_APT_CACHE_RUN
RUN ${cache_mounts} \\
    mkdir -p /var/cache/apt/archives /var/lib/apt/lists \\
        /audio-apt-cache/archives /audio-apt-cache/lists /audio-apt-cache/sources \\
    && cp /etc/apt/sources.list.d/ubuntu.sources /audio-apt-cache/sources/ \\
    && find /var/cache/apt/archives -maxdepth 1 -type f -name '*.deb' \\
        -exec cp -t /audio-apt-cache/archives/ {} + \\
    && find /var/lib/apt/lists -maxdepth 1 -type f ! -name lock \\
        -exec cp -t /audio-apt-cache/lists/ {} +

FROM scratch
COPY --from=collect /audio-apt-cache/ /
EOF
  build --file "${work}/Dockerfile" --output "type=local,dest=${directory}" \
    "${work}/context"
  check_cache "${directory}"
else
  check_cache "${directory}"
  cat >"${work}/Dockerfile" <<EOF
${header}
USER root
ARG AUDIO_APT_CACHE_RUN
RUN --mount=type=bind,target=/audio-apt-cache \\
    ${cache_mounts} \\
    mkdir -p /var/cache/apt/archives /var/lib/apt/lists \\
    && find /audio-apt-cache/archives -maxdepth 1 -type f -name '*.deb' \\
        -exec cp -t /var/cache/apt/archives/ {} + \\
    && find /audio-apt-cache/lists -maxdepth 1 -type f \\
        -exec cp -t /var/lib/apt/lists/ {} +
EOF
  build --file "${work}/Dockerfile" "${directory}"
fi
