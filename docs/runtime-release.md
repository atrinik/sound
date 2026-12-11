# Deterministic sound runtime releases

## Contract and current gate

The repository preserves 339 canonical sources (135,695,742 bytes): 122 MIDI,
189 Ogg Vorbis, and 28 lossless FLAC files. It publishes a Classic restoration
runtime at the unchanged legacy logical paths: the 189 Vorbis payloads are
copied byte-for-byte and only the 150 MIDI/FLAC inputs are rendered to Opus.
The separately normalized runtime converts every source to Opus at generated
paths and remains subject to its stricter modernization gate. Neither product
changes an authored file or content-side logical key.

`manifests/source-assets.json` is the source-of-truth inventory. Each entry has
a stable ID, legacy logical key, authored source path, collision-free generated path, source
hash and media metadata, renderer/encoder recipe, loop and tail policy,
transformation note, and exact notice reference. Runtime generation adds the
output hash, size, codec/container, sample rate, channels, duration, peak,
loudness, clipping result, and rendered-PCM measurements.

The current inventory records 248 fail-closed license/provenance
findings. This includes terse GPL/CC headings until a per-asset review binds
the source and notice hashes, SPDX interpretation, reviewer, timestamp, and a
Git-tracked, non-symlink, content-hash-verified evidence document under
`evidence/`; ambiguous `Permission to use`,
`Freeware`, Sampling Plus, noncommercial, incomplete, and missing notices have
no candidate interpretation. Approval is never a default-allow keyword filter.
All 189 preserved Vorbis inputs and the 28 lossless replacements have
source-hash-bound quality reviews pending, producing 465 total gates. They are
not silently omitted. The normalized runtime continues to publish the complete
blocker report and no archive while any remains. For the restoration product,
the same findings are a deterministic, checksum-covered, nonblocking
modernization report under the explicit project decision in `atrinik/sound#30`.
That decision permits republication of the already-published corpus; it does
not claim a blanket license, erase attribution, approve newly introduced
audio, or satisfy the separate modernization work. Source archives continue
unchanged.

`manifests/vorbis-quality-reviews.json` is the independent review ledger. A
passed entry binds the source, toolchain, reviewed evidence artifact, and exact
generated output hashes, plus a GitHub reviewer identity and canonical UTC
timestamp. The referenced `evidence/` file must be tracked and match its hash;
stale, malformed, missing, or failed evidence blocks publication.
`manifests/license-reviews.json` records those evidence-backed per-asset
decisions, including the primary evidence hash and every supporting capture
hash. Each artifact must remain Git-tracked, regular, and byte-exact, so an
asset replacement or corrupted capture cannot inherit an approval.
`manifests/source-replacements.json` binds each replacement's authored source
path, removed source hash and immutable predecessor commit, stable logical key,
and transformation note. A
replacement cannot coexist with the removed legacy file, silently change a
lookup key, or bypass the independent behavioral and critical-listening gate.
When a predecessor commit is not in a clean checkout's object graph, validation
fetches that full commit by its recorded SHA from `origin`, verifies the
resolved commit identity, and hashes a commit-bound archive of every removed
logical path. Exact-tree validation reads LFS attributes from the claimed Git
tree, treats its Git blob as the canonical pointer, and compares hydrated
payload SHA-256 and size to that pointer while retaining ordinary Git blob,
mode, index, and clean-worktree checks. The host validation runs before the
network-isolated playtest and Classic builders, so those builders consume the
same verified object graph without network access.
These manifests and the
stable sound IDs are shared groundwork for `atrinik/sound#13`, not a parallel
Classic-only contract.

Versioned JSON Schemas under `schemas/` are the consumer contract for source,
toolchain, fixture, review, and generated runtime manifests. Producers reject
missing and unknown fields; each runtime archive carries its runtime schema.

## Toolchain and encoding profile

`manifests/audio-toolchain.json` pins the normalized Linux build image by digest and source
commit, an immutable Ubuntu package snapshot, direct package versions, upstream archive checksums, renderer settings,
FreePats instrument bank and exception, Opus encoder, independent decoder, key
runtime-library and executable hashes, exact asset license texts, and the
repository-owned SDL3_mixer full-decode/playback probe compiled against the
libraries delivered by `atrinik/devcontainer#21`.
`tools/audio/Dockerfile` creates the exact runnable environment.
`manifests/classic-audio-toolchain.json` and
`tools/audio/classic-runtime.Dockerfile` independently pin the publishable
legacy-path recipe delivered by the #27 conversion core. The byte-equivalent
`manifests/playtest-audio-toolchain.json` remains separately named and
nonpublishing; the release never relabels its marker or local output.

CI and `tools/build-release-assets.sh` build these images through
`tools/build-audio-image.sh`, which retries a failed `docker build` up to
twice. It stops without retrying on Ctrl-C or SIGTERM. snapshot.ubuntu.com can
answer individual package fetches with 5xx errors for hours, and one failed
fetch fails the whole apt transaction. The apt cache mount outlives a failed
build, so a retry fetches only the packages still missing. The two
legacy-path Dockerfiles also raise apt's own per-file retries from 3 to 10,
with apt's 30-second timeout set explicitly. `tools/audio/Dockerfile` keeps its
released bytes and relies on the wrapper alone.

These retries ride out a partly degraded mirror. Counting only package
fetches, and assuming failures are independent, a build has at most about a 90%
chance of succeeding while about 59% of requests fail (runtime image) or about
82% (legacy-path images). Index fetches in `apt-get update` lower those figures
further. Without the apt cache below, a near-total outage still fails the
build and needs a re-run once the mirror recovers.

Check jobs also restore an audio apt cache, so that pull requests build through
a full outage. `.github/workflows/audio-apt-cache.yml` is its only writer. It
runs on every push to main, on Mondays and Thursdays and on demand; restoring
the entry for the current key keeps it from GitHub's seven-day eviction. When
no entry exists, it builds every audio image from the snapshot and exports the
.debs, the signed indexes apt fetched and the base image's apt sources
(`tools/audio-apt-cache.sh export`). The export fails if an index is missing,
because apt only warns when one fails to download. For every suite of the
base image's binary (`Types: deb`) sources, it needs the InRelease of the
pinned `UBUNTU_SNAPSHOT` and at most one amd64 Packages index of that snapshot
per configured component, exactly one where this InRelease lists the index as
non-empty; indexes of other repositories or snapshots are ignored. The writer then clears all
build cache, seeds only that export, rebuilds every image with
snapshot.ubuntu.com resolving to 127.0.0.1, and then exports again from the
seeded mounts. It saves the entry only if all of that succeeds, and fails if
the entry is then missing. All audio Dockerfiles share one
`UBUNTU_SNAPSHOT`: a second snapshot would replace the first one's indexes in
the shared lists mount.
The key hashes the three audio Dockerfiles, the three toolchain manifests and
the script, so any change to them starts a new entry. Each Check job restores
the entry for its exact key and copies it into BuildKit's apt cache mounts
(`tools/audio-apt-cache.sh seed`) before its first image build, so the
publisher's dry run in Asset validation also builds on the seeded mounts. The
build is unchanged: apt checks every cached .deb against its index and fetches
only what is missing. If the mirror fails, apt warns and keeps the cached
indexes. Pull requests can read main's entries but cannot write them. A pull
request that touches the cache inputs runs the same offline rebuild and
export without saving: on main's entry when its key matches, otherwise on a
fresh export.
Release builds (`release.yml`) never restore the cache, so they always fetch
from the snapshot. To replace a bad entry, delete it with
`gh cache delete KEY` and run the workflow on main. The cache covers only
snapshot.ubuntu.com: the base image, Dockerfile frontend, FreePats archive and
license texts are still fetched on every build.

The checked quality budget authoritatively generates and validates the release
recipe. It renders signed 16-bit PCM at 48 kHz, explicitly disables
the tracker's otherwise-random dither, and encodes stereo music at
160 kb/s VBR with `--music --comp 10`, and channel-scales mono to 80 kb/s. Ogg
serial numbers derive from the immutable source SHA-256, all input comments are
discarded, and archive timestamps/ownership/order are fixed. Vorbis inputs are
explicitly labeled as second lossy generations and remain subject to the
quality gate; converting them to FLAC would not restore lost information.

No input is truncated: each renderer runs to decoder EOF. Background entries
are loopable and effects are one-shot. A generated output must pass `opusinfo`,
fully decode through FFmpeg and the pinned SDL3_mixer Opus backend, contain
nonzero PCM, match the expected decoded length, remain within the documented
2.5-second duration tolerance, and report no clipping. Fixture tracks also
execute device-free seek, stop, loop, decoded-channel, and short-effect
natural-EOF transitions through SDL3_mixer. The
runtime manifest reports source/runtime totals so bitrate or size changes are
reviewable.

If a renderer's peak exceeds -2 dBFS, the pipeline deterministically attenuates
that PCM to the target before encoding and records the original peak, whether
the input actually clipped, and the applied gain. It rejects clipping after
this transform and again after Opus decoding.

## Local validation

With an empty quality-review ledger, the metadata and packaging checks need
Python 3.11+, Bash, Git, and Node.js for the embedded worksheet behavior test.
Once a listening review is committed, full
validation uses Docker and the prebuilt pinned audio image to regenerate every
approved output. It also needs authenticated `gh` access and network
connectivity to verify the reviewer's immutable issue-comment attestation and
effective repository permission; CI grants only `contents: read`,
`issues: read`, and `packages: read`.

```sh
tools/validate.sh
python3 tools/sound_release.py blockers
python3 tools/sound_release.py preflight
```

For a nonempty quality ledger, build `atrinik-sound-audio` first.
`tools/validate.sh` performs metadata, Git, and live GitHub checks on the host,
then automatically runs deterministic output verification inside that pinned
image. The release publisher and CI run `preflight` before any network-isolated
playtest or Classic container: it materializes any missing immutable source
predecessor, verifies hydrated LFS payloads, and exports the exact source
coordinates as a host attestation. Isolated containers may use that attestation
only for unavailable Git metadata; source-byte mismatches still fail closed. A
missing image/tool or unavailable predecessor therefore fails closed instead of
trusting self-asserted output evidence.

Tracker duration refresh is performed inside the pinned image, never copied
from the source manifest:

```sh
docker run --rm --volume "$PWD:/workspaces/sound:ro" atrinik-sound-audio \
  python3 tools/sound_release.py measure-trackers
```

After a per-asset license review passes, generate a non-publishing candidate
for critical listening and its exact output/toolchain evidence without waiting
for the quality ledger to pass:

```sh
docker run --rm --volume "$PWD:/workspaces/sound:ro" \
  --volume "$PWD/build/review-candidate:/output" atrinik-sound-audio \
  python3 tools/sound_release.py build-review-candidate effects/example.ogg /output
```

To hand off every currently license-approved source that still needs a
quality review, build a self-contained non-publishing listening bundle:

```sh
mkdir -p build/review-bundle
docker run --rm --user "$(id -u):$(id -g)" \
  --env ATRINIK_SOURCE_TREE="$(git rev-parse 'HEAD^{tree}')" \
  --volume "$PWD:/workspaces/sound:ro" \
  --volume "$PWD/build/review-bundle:/output" atrinik-sound-audio \
  python3 tools/sound_release.py build-review-bundle /output \
  --asset-class background
```

Open `build/review-bundle/index.html`, enter the identified GitHub reviewer,
compare every complete source/candidate pair on headphones and representative
speakers, and record substantive notes for every required listening category.
The shared transport switches mutually exclusively between synchronized A/B
players, level-matches the source to any deterministic candidate gain, leaves
looping off for tail inspection, and provides an explicit loop toggle. Export
is enabled only after the browser's played ranges cover both complete streams
without seek gaps for every asset, all notes and verdicts are recorded, and the
headphones, representative-speaker, and loop-boundary attestations are checked.
The bundle includes copied
source bytes, generated candidate bytes, per-candidate evidence, a bundle
manifest, and `SHA256SUMS`.
The exported JSON is review input, not an automatic approval: verify it before
committing evidence and source/toolchain/output-bound quality-ledger records.
Copy a completed export to a unique `evidence/` path. The identified reviewer
must then post its exact SHA-256 from their GitHub account on #21 (or #22 for an
effects-only review):

```sh
review_result=evidence/critical-listening-REVIEWER-DATE.json
review_sha256=$(sha256sum "${review_result}" | cut -d' ' -f1)
printf 'Atrinik critical-listening attestation v1\nresult_sha256: %s\n' \
  "${review_sha256}" > /tmp/atrinik-listening-attestation.txt
gh issue comment 21 --repo atrinik/sound \
  --body-file /tmp/atrinik-listening-attestation.txt
git add evidence/critical-listening-REVIEWER-DATE.json
export GH_TOKEN="$(gh auth token)"
docker run --rm --user "$(id -u):$(id -g)" \
  --env ATRINIK_RELEASE_INPUT_ATTESTED=1 --env GH_TOKEN \
  --volume "$PWD:/workspaces/sound:ro" atrinik-sound-audio \
  python3 tools/sound_release.py prepare-quality-review \
    build/review-bundle \
    evidence/critical-listening-REVIEWER-DATE.json \
    'https://github.com/atrinik/sound/issues/21#issuecomment-COMMENT_ID' \
  > /tmp/proposed-vorbis-quality-reviews.json
```

Run this verification inside the pinned image so it independently regenerates
every candidate and its measurements. The command also reconstructs the
canonical listening worksheet byte-for-byte and rejects an incomplete, stale,
future-dated, path-unsafe, untracked, checksum-drifted, forged-candidate,
noncanonical-worksheet, or asset-mismatched review. Background-only results
must be attested on #21 and effects-only results on #22; mixed-class bundles are
rejected and must be built separately with `--asset-class`. It emits passed
verdicts only, verifies the named reviewer and review time against the live
unedited GitHub comment, and requires that reviewer to have effective write,
or admin access to `atrinik/sound`, including through a custom role whose base
permission is `write`. REST timestamps and GraphQL `lastEditedAt` must both show
that the attestation was never edited. The command preserves existing reviews
and never changes the repository. The exported result binds a stable hash of the exact
source/license/encoding inputs, the complete eligible asset set at the review
tree, the canonical bundle, and the canonical worksheet template. The evidence
file must be introduced by a single-parent commit directly over that immutable
tree. Normal validation reconstructs the exact source manifest from the bound
Git tree rather than trusting reviewer-supplied timestamps; pinned-container
validation also independently
regenerates every committed passed candidate. A hand-authored subset,
arbitrary manifest coordinate, or noncanonical worksheet therefore cannot
bypass the preparation checks.
Inspect the proposed ledger before replacing
`manifests/vorbis-quality-reviews.json`, then run `refresh` and the complete
validation suite. The generated source/runtime v1 manifests preserve the v2
review and GitHub attestation identity inside their existing evidence notes,
without mutating the published v1 schema contract. Failed verdicts
intentionally remain blocked.

Build the pinned conversion environment and the six-asset, three-codec fixture archive:

```sh
docker build --file tools/audio/Dockerfile --tag atrinik-sound-audio .
mkdir -p build/fixture-a build/fixture-b
export ATRINIK_SOURCE_COMMIT="$(git rev-parse HEAD)"
export ATRINIK_SOURCE_TREE="$(git rev-parse 'HEAD^{tree}')"
docker run --rm \
  --user "$(id -u):$(id -g)" \
  --volume "$PWD:/workspaces/sound:ro" \
  --volume "$PWD/build/fixture-a:/output" \
  --env SOURCE_DATE_EPOCH=1700000000 \
  --env ATRINIK_SOURCE_COMMIT \
  --env ATRINIK_SOURCE_TREE \
  atrinik-sound-audio \
  python3 tools/sound_release.py build-runtime v0.0.0 /output --fixtures
docker run --rm \
  --user "$(id -u):$(id -g)" \
  --volume "$PWD:/workspaces/sound:ro" \
  --volume "$PWD/build/fixture-b:/output" \
  --env SOURCE_DATE_EPOCH=1700000000 \
  --env ATRINIK_SOURCE_COMMIT \
  --env ATRINIK_SOURCE_TREE \
  atrinik-sound-audio \
  python3 tools/sound_release.py build-runtime v0.0.0 /output --fixtures
cmp build/fixture-a/atrinik-sound-fixture-0.0.0.tar.gz \
  build/fixture-b/atrinik-sound-fixture-0.0.0.tar.gz
```

The fixture plan covers FLAC, MIDI, Vorbis music, an effect,
mono/stereo, loop, seek, stop, and short-effect cases. The asset pipeline proves
decode, media, and device-free SDL3_mixer control invariants.
`atrinik/classic#44` owns matching interactive client playback assertions; the
exact generated paths in `manifests/fixture-plan.json` are the boundary between
the repositories.

Use the guarded publisher for a complete release build. It always builds the
restoration runtime; it additionally builds the normalized runtime after all of
that product's blockers have documentary remediation. It fails if Git status
cannot be obtained, rejects any tracked or untracked worktree change, validates
tracking and evidence on the host, binds the tag/commit/tree, and only then
attests those checks to isolated audio containers. This wrapper is the
supported full-build entry point:

```sh
tools/build-release-assets.sh X.Y.Z
(cd build/release && sha256sum --check SHA256SUMS)
```

The wrapper itself performs two independent clean restoration builds and
compares their complete archive bytes before a separate full verification.
GitHub Actions executes this release workflow on every pull request.

## Classic restoration archive

`tools/build-release-assets.sh` always builds the restoration product twice in
the pinned Classic image, compares both archive and remediation-report bytes,
then independently opens the archive without trusting extraction paths. The
verifier rejects duplicate, absolute, traversing, oversized, non-regular,
misordered, or metadata-drifted members; requires exact file and 339-key
closure; validates both JSON schemas and all source/output hashes; identifies
every payload codec by signature; and fully decodes every payload through the
pinned SDL3_mixer probe. The two preceding complete builds establish that all
150 Opus conversions are byte-reproducible.
Changed Git input, a different toolchain, a missing notice, checksum drift, or
any decoder failure aborts publication. The 465 modernization findings are not
technical exceptions to those checks.

For version `X.Y.Z`, the archive has exactly one
`atrinik-sound-classic-runtime-X.Y.Z/` prefix. Its payloads live directly at
`background/` and `effects/` legacy paths. It also contains:

```text
classic-runtime-manifest.json
classic-runtime-remediation.json
manifests/classic-audio-toolchain.json
manifests/source-assets.json
manifests/source-replacements.json
manifests/license-reviews.json
manifests/vorbis-quality-reviews.json
schemas/classic-runtime-manifest-v1.schema.json
schemas/classic-remediation-v1.schema.json
schemas/classic-audio-toolchain-v1.schema.json
background/LICENSE
background/README.md
effects/LICENSE
effects/README.md
licenses/<applicable SPDX license texts>
SHA256SUMS
```

The release-level sibling
`atrinik-sound-classic-runtime-X.Y.Z-REMEDIATION.json` is byte-identical to the
archive report and is included in the release-level `SHA256SUMS`. Consumers pin
the tag, commit, asset URL, archive SHA-256, manifest and schema hashes,
toolchain hash, source tree, counts, and logical-tree digest. The release notes
must state the 248 license/provenance and 217 formal quality-review findings and
link `atrinik/sound#31`, the separate modernization initiative, rather than
presenting the corpus as newly cleared. Semantic-release generates that status
directly from the validated blocker inventory on every release.

## Runtime archive layout and consumption

For version `X.Y.Z`, the archive root is
`atrinik-sound-runtime-X.Y.Z/` and contains:

```text
audio/background/<legacy-name-and-extension>.opus
audio/effects/<legacy-name-and-extension>.opus
licenses/audio-toolchain.json
licenses/CC-BY-3.0.txt
licenses/CC-BY-SA-3.0.txt
licenses/CC-BY-SA-3.0-DE.txt
licenses/CC0-1.0.txt
licenses/GPL-2.0.txt
licenses/GPL-3.0.txt
background/LICENSE
effects/LICENSE
schemas/runtime-manifest-v1.schema.json
schemas/audio-toolchain-v1.schema.json
manifest.json
SHA256SUMS
```

Consumers verify the release asset against the release-level `SHA256SUMS`, then
verify every unpacked file against the archive's own `SHA256SUMS` and every
payload against `manifest.json`. Requests use `logical_path` as the lookup key
and load `generated_path`; raw MIDI or tracker files are never staged into a
runtime bundle. In addition to JSON Schema validation, consumers reject
duplicate logical/generated paths, unsafe paths, missing checksum members, and
payload hashes that disagree with the manifest. Tags or URLs alone are
insufficient pins.

Workspace profile selection/staging belongs to `atrinik/atrinik#267`. Classic
client fallback, decoder enforcement, playback behavior, and package tests
belong to `atrinik/classic#44`. Replacement client integration is not yet
available; boundaries `atrinik/atrinik#266`, `#269`, and `#270` still delimit
replacement build, scenario, and runtime integration. This repository therefore
uses owner-native validation rather than substituting the Classic stack.

## Nonpublishing Classic compatibility tree

The separate `build-playtest-tree` command exists only for local source-built
Classic playtesting. It does not call, bypass, or change `build-runtime`: the
465 release blockers and the zero-finding released-runtime publisher remain
fail closed.

The builder accepts only a directory below the selected checkout's ignored
`build/` root and requires a clean Git-backed source tree. It snapshots the
exact commit and tree, validates the unchanged authoritative runtime source
manifest plus the separate playtest-only WildMIDI toolchain, copies the 189
existing Vorbis files byte-for-byte, and converts only
the 150 FLAC/MIDI files to deterministic Opus. All bytes are staged at
their 339 legacy logical paths. `playtest-manifest.json` records both the source
codec and actual output codec for each path, the source manifest, toolchain,
marker, blocker-report, payload hashes, and the complete logical payload-tree
digest. `.atrinik-playtest-tree.json` independently fixes
`playtest_only: true` and `publishable: false`.

Before accepting a new directory, the builder verifies exact path closure,
regular-file and hash integrity, canonical control files, deterministic codec
mappings, source stability, mutation monitoring, and atomic no-replace
installation. Each conversion already performs its FFmpeg full decode,
clipping/duration validation, and SDL3_mixer probe. CI independently builds two
complete trees, then passes both to `verify-paired-playtest-trees`. That command
holds mutation-safe snapshots of both trees while it validates and compares
their canonical manifests containing every per-path hash and output metadata
field, then runs one full SDL3_mixer decode across all 339 payloads in one
byte-identical result. Internal fresh-build verification therefore neither
rerenders conversions nor repeats whole-tree decode work. The public one-tree
verifier and reuse of a pre-existing exact tree retain the stronger
conversion-reproduction and full-decode mode because they have no paired-build
evidence. No failed or concurrent build replaces it. All public commands hold a
shared `atrinik-playtest-builds.lock` lease in this exact worktree's Git admin
directory. Its `atrinik-sound-playtest-builds-v1` marker proves participation;
workspace cleanup must hold the exclusive side while removing the
worktree, closing the producer-start race without serializing independent
exact-input builds. Verification additionally holds a shared per-output lease,
so cleanup cannot remove the exact tree while its public verifier reads it.

```sh
python3 tools/sound_release.py build-playtest-tree build/classic-playtest
python3 tools/sound_release.py verify-playtest-tree build/classic-playtest
```

The tree must never be archived, uploaded, cached, released, packaged, installed,
or embedded in an image. Its blocker report preserves every unresolved release
finding, and its marker is intentionally incompatible with either publishable
manifest schema. The normalized runtime manifest, toolchain, renderer recipes,
schemas, and `tools/audio/Dockerfile` environment remain unchanged;
`tools/audio/classic-runtime.Dockerfile` and
`tools/audio/playtest.Dockerfile` own separately named publishable and local
WildMIDI environments. Local
playback provides no license, provenance, or critical-listening evidence.
