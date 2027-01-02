# hardened-images

Minimal, hardened OCI images built from [Wolfi](https://github.com/wolfi-dev/os)
with [apko](https://github.com/chainguard-dev/apko) and
[melange](https://github.com/chainguard-dev/melange): shell-less, non-root, no
package manager, with a software bill of materials, a blocking vulnerability
scan, keyless signatures, and SLSA build provenance — built and published
entirely on GitHub Actions.

## Images

All 26 images are published to **`ghcr.io/blackshieldpt/<image>`**. Each image's
source lives in `images/<image>/`, with its own README.

| Image | Pull | What it is |
|-------|------|------------|
| [nginx](images/nginx/) | `ghcr.io/blackshieldpt/nginx:1.31` | nginx (Wolfi `nginx-mainline`) with runtime config templating |
| [nginx-acme](images/nginx-acme/) | `ghcr.io/blackshieldpt/nginx-acme:1.31` | `nginx` plus lego, which obtains and renews its own ACME certificate |
| [caddy](images/caddy/) | `ghcr.io/blackshieldpt/caddy:2.11.9` | Caddy web server, built from source (standard modules) |
| [node24](images/node24/) | `ghcr.io/blackshieldpt/node24:24.24.0` | Node.js 24 |
| [node26](images/node26/) | `ghcr.io/blackshieldpt/node26:26` | Node.js 26 |
| [go](images/go/) | `ghcr.io/blackshieldpt/go:1.27` | Go 1.27 toolchain |
| [python](images/python/) | `ghcr.io/blackshieldpt/python:3.14` | CPython 3.14 |
| [python-sodium](images/python-sodium/) | `ghcr.io/blackshieldpt/python-sodium:3.14` | `python` plus the runtime libraries a typical web app needs (libsodium, libmagic, fonts) |
| [python315](images/python315/) | `ghcr.io/blackshieldpt/python315:3.15` | CPython 3.15 |
| [python315-sodium](images/python315-sodium/) | `ghcr.io/blackshieldpt/python315-sodium:3.15` | `python315` plus the same web-app runtime libraries |
| [postgresql](images/postgresql/) | `ghcr.io/blackshieldpt/postgresql:18` | PostgreSQL 18 |
| [postgresql19](images/postgresql19/) | `ghcr.io/blackshieldpt/postgresql19:19` | PostgreSQL 19 |
| [valkey](images/valkey/) | `ghcr.io/blackshieldpt/valkey:9.2` | Valkey 9.2 |
| [minio](images/minio/) | `ghcr.io/blackshieldpt/minio:0.20261116.001140` | MinIO object storage plus the `mc` client; the tag follows the Wolfi `minio` package |
| [nats](images/nats/) | `ghcr.io/blackshieldpt/nats:2.15.2` | NATS server 2.15; the tag follows the Wolfi `nats-server-2.15` package |
| [clickhouse](images/clickhouse/) | `ghcr.io/blackshieldpt/clickhouse:26.8.77.10` | ClickHouse, repackaged from the upstream static binary |
| [openbao](images/openbao/) | `ghcr.io/blackshieldpt/openbao:2.6.6` | OpenBao 2.6, built from source |
| [openbao27](images/openbao27/) | `ghcr.io/blackshieldpt/openbao27:2.7.3` | OpenBao 2.7, built from source |
| [manticore](images/manticore/) | `ghcr.io/blackshieldpt/manticore:32.1.3` | Manticore Search, repackaged from the upstream `.deb` |
| [mailpit](images/mailpit/) | `ghcr.io/blackshieldpt/mailpit:1.35.1` | Mailpit, built from source |
| [redpanda](images/redpanda/) | `ghcr.io/blackshieldpt/redpanda:26.2.2` | Redpanda broker plus `rpk` |
| [kafka](images/kafka/) | `ghcr.io/blackshieldpt/kafka:4.3.2` | Apache Kafka 4.3 (KRaft) |
| [kafka44](images/kafka44/) | `ghcr.io/blackshieldpt/kafka44:4.4.0` | Apache Kafka 4.4 (KRaft) |
| [zookeeper](images/zookeeper/) | `ghcr.io/blackshieldpt/zookeeper:3.9.7` | Apache ZooKeeper, built from source |
| [etcd](images/etcd/) | `ghcr.io/blackshieldpt/etcd:3.6.18` | etcd, built from source |
| [versitygw](images/versitygw/) | `ghcr.io/blackshieldpt/versitygw:1.12.0` | Versity S3 Gateway, built from source |
| [static](images/static/) | `ghcr.io/blackshieldpt/static:1` | Base image for statically linked binaries (see below) |

The version tags shown are the current ones. Images installed straight from Wolfi
take their tag from `VERSION_<image>` in [`config.env`](config.env). Images built
from source or repackaged from upstream take it from `package.version` in
`images/<image>/melange.yaml`.

`static` is the odd one out: a 215 kB base holding a filesystem skeleton and a CA
trust store and nothing else, with no entrypoint. It is not runnable on its own —
it is the `FROM` line for a statically linked binary (`CGO_ENABLED=0` Go, Rust
against musl). See [`images/static/`](images/static/).

Each build pushes three tags:

| Tag | Mutable? | Use |
|-----|----------|-----|
| `:<version>` (e.g. `nginx:1.31`) | mutable | latest patch of that version line |
| `:latest` | mutable | latest build |
| `:<version>-<commit>` (e.g. `nginx:1.31-<commit>`) | **immutable** | pin / roll back to one exact build |

Every tag is a multi-arch image for `linux/amd64` and `linux/arm64`; docker picks
the right one, so Apple Silicon Macs and arm64 servers run it natively. A tag moves
only when both architectures pass their tests and the scan gate. Tags ending in
`-amd64` or `-arm64` are the builds it is assembled from: an unsigned one belongs to
a build that was never published, so don't pull those directly.

Pin production to the immutable tag (or the digest). The floating tags move on
every rebuild and daily relock patch.

## What each image guarantees

- **Distroless & non-root** — no apk, runs as UID 65532. Most images ship no shell
  at all; the exceptions are forced by upstream and documented in the image's own
  README: `clickhouse`, `nginx`, `postgresql` and `postgresql19` ship busybox (their
  entrypoints are shell scripts), `kafka`, `kafka44`, `redpanda` and `zookeeper` ship bash +
  busybox (`zkServer.sh` and `zkEnv.sh` are bash scripts), and `valkey` gets
  `/bin/bash` as an unavoidable transitive dependency (`posix-libc-utils`
  hard-depends on it). Most of these claims are
  asserted in the image's own smoke test — `check_no_shell` for the shell-less ones,
  and the weaker property that is actually true for `valkey` and `zookeeper` — so they
  cannot silently rot. Seven do not yet assert it and can: `clickhouse`, `kafka`,
  `kafka44`, `nginx`, `postgresql`, `postgresql19` and `redpanda` only document their shell.
- **SBOM** — CycloneDX + SPDX, attached as a cosign attestation, uploaded as a
  downloadable workflow artifact, and (optionally) pushed to Dependency-Track.
- **Scanned** — Grype + Trivy gate the build at `SEVERITY_THRESHOLD`; exceptions
  are documented OpenVEX waivers, never a disabled scanner (see [`vex/`](vex/)).
- **Signed (keyless)** — cosign/Fulcio signature bound to this repo's workflow
  identity; no long-lived signing key exists.
- **SLSA build provenance (L3)** — generated by the GitHub Actions control plane
  via `actions/attest-build-provenance` and pushed to the registry.
- **Reproducible (apk-native)** — apk-native images build from a **committed**
  apko lockfile with `SOURCE_DATE_EPOCH` pinned to the source commit, so the same
  commit rebuilds the byte-identical image; dependency bumps are explicit
  lockfile commits. Melange-repackaged images resolve their package set fresh
  each build — their locally-built package isn't reproducible across runners
  (ephemeral signing key) — so they are not committed-lock pinned.

## Consuming an image

The `:<version>` and `:latest` tags are mutable (re-pushed on each build and
daily relock). For production, pin to an **immutable** reference — the digest, or
the `:<version>-<commit>` tag:

```sh
docker pull ghcr.io/blackshieldpt/nginx:1.31-<commit>   # immutable tag
docker pull ghcr.io/blackshieldpt/nginx@sha256:<digest>     # or by digest
```

Verify the keyless signature and attestations (works against any tag or digest):

```sh
IMAGE=ghcr.io/blackshieldpt/nginx:1.31-<commit>
IDENTITY='https://github.com/blackshieldpt/hardened-images/.github/workflows/.*'
ISSUER='https://token.actions.githubusercontent.com'

cosign verify "$IMAGE" \
  --certificate-identity-regexp "$IDENTITY" \
  --certificate-oidc-issuer "$ISSUER"

cosign verify-attestation "$IMAGE" --type cyclonedx \
  --certificate-identity-regexp "$IDENTITY" --certificate-oidc-issuer "$ISSUER"

cosign verify-attestation "$IMAGE" --type slsaprovenance1 \
  --certificate-identity-regexp "$IDENTITY" --certificate-oidc-issuer "$ISSUER"

# SLSA L3 build provenance (the GitHub attestation, in addition to the cosign one above):
gh attestation verify "oci://$IMAGE" --owner blackshieldpt
```

## Dev variants

Every image also ships a `-dev` variant — the same hardened build **plus a shell
(`/bin/sh`, bash), `apk`, and a small toolchain** — for debugging. Tags:
`:<version>-dev`, `:latest-dev`, `:<version>-dev-<commit>`.

A dev variant is also where a build-time package manager lives: `python-sodium`
(and `python315-sodium`) ships `pip` there and not in its runtime image, so app
dependencies are installed in a `-dev` builder stage and the result copied into the
hardened image.

Dev variants are keyless-signed, SBOM'd, and attested like prod, but their scan
is **advisory, not gated** (a shell + compiler inevitably carries CVEs) and they
are not committed-lock pinned. **Don't run `-dev` images in production** — use
them only to exec in and debug; the un-suffixed tags are the hardened artifact.

Build one locally with `make build IMAGE=<name> VARIANT=dev` (likewise `test`,
`scan`, etc.).

## Building locally

Requires `docker apko melange bubblewrap cosign syft grype trivy jq` (see
`make check-tools`), plus `gh` for `make check-updates`. melange (used by the 18
images that build a package from source or ship a melange-packaged entrypoint)
needs bubblewrap for its build sandbox.

```sh
make build  IMAGE=valkey   # apko build from the committed lockfile + provenance
make test   IMAGE=valkey   # smoke test
make scan   IMAGE=valkey   # Grype + Trivy gate (honors vex/)
make sbom   IMAGE=valkey
make lock   IMAGE=valkey   # re-resolve + update both of valkey's lockfiles
```

Builds target x86_64; on an arm64 Linux host, add `ARCH=aarch64`. melange and the
smoke tests run the target's own binaries, so build each architecture on its own
hardware, as CI does.

`make scan` reads the image from the local docker daemon — the one `make build`
just loaded. To scan what is actually **published** instead, set
`SCAN_SOURCE=registry`; a stale local copy of the same tag would otherwise shadow
the registry and the gate would judge an image nobody is running:

```sh
SCAN_SOURCE=registry make scan IMAGE=valkey
```

apk-native images build from the **committed** `images/<name>/apko/<name>.lock.json`
(x86_64) or `<name>.aarch64.lock.json`;
melange images resolve fresh each build. To update an apk-native image's
dependencies (e.g. pick up Wolfi CVE patches), run `make lock IMAGE=<name>` and
commit the changed lockfiles — the bump is then visible in review and provenance.

Pushing, signing, and attestation happen only in CI
(`.github/workflows/build.yml`), which holds the OIDC identity — there are no
signing secrets to run locally.

## Automated patching

The `relock` workflow runs daily: it re-resolves the **apk-native** lockfiles
and, when a Wolfi package update is available, commits the change. That commit
triggers the `build` workflow, which republishes the patched image — so patches
land automatically while the image stays reproducible from its (now-updated)
commit, each bump an auditable diff.

Melange-repackaged images aren't lockfile-pinned, so they pick up Wolfi base
updates automatically on **any** rebuild (e.g. the weekly schedule); a patch to
the repackaged upstream binary itself needs a version bump in
`images/<name>/melange.yaml`.

Two kinds of pin sit outside that loop, and both had rotted badly before anything
watched them:

- from-source images pin `package.version` in `melange.yaml` — `manticore` sat
  three major lines behind;
- apk-native images pin a Wolfi **version line** in `config.env`. The relock moves
  patches *within* a line but never moves the line, so `valkey` sat on a line Wolfi
  had not rebuilt in 298 days while `valkey-9.1` was a week old.

The weekly `check-updates` workflow watches both and **opens a PR per image with
the bump already applied** — the version pin, the dependent package names, and
whatever the image derives from them (lockfile, `expected-commit`). The PR is
never merged automatically: its own build, smoke test and scan are what decide
whether the bump is good.

Run the check yourself with `make check-updates` — exit 10 means something is
behind, 0 means all current, and anything else means the check could not complete
(usually a `tag-filter` that no longer matches), which fails the workflow loudly
rather than filing a partial table as if it were authoritative. `scripts/propose-update.sh
<image> <version>` applies one bump locally if you want to drive it by hand.

Images that pin an artifact by sha256 (`clickhouse`, `manticore`, `redpanda`) get
a tracking issue instead of a PR: the new artifact has to be fetched and hashed,
and a tag can exist before its artifact does — Manticore tags releases before
publishing the matching deb. Half-applying those would ship an image whose tag
lies about its contents.

A line pin is sometimes deliberate — `node26` exists to track Node 26
(`node24` is held to Node 24 by its melange `tag-filter` instead), and `python`/`python-sodium` track Python 3.14
while `python315`/`python315-sodium` track 3.15, and `postgresql` tracks
PostgreSQL 18 while `postgresql19` tracks 19 — so those carry a `# pinned-line`
marker in `config.env` and are reported as pinned rather than behind.

The same check reports two conditions that are **not** drift and get no PR,
because there is nothing to bump to:

- **FROZEN** — Wolfi has stopped rebuilding a pinned package (default: no rebuild
  in 45 days, `STALE_AFTER_DAYS` in `config.env`). Rebuilds are how a Wolfi package
  picks up patched libraries, so a stale build means a stale dependency tree even
  though the version reads as current. Only the package carrying an image's
  software is aged — the base layer is low-churn and routinely months old without
  anything being wrong.
- **UNOBTAINABLE FIX** — Wolfi's advisory data names a fixed version that does not
  exist in the public index, i.e. a known CVE has an identified fix you cannot get.
  The more urgent of the two, and the sharper signal: it is precise enough to run
  across every package an image installs, not just the primary one.

Both were invisible to everything else here. A frozen package *is* the newest
version, so version checks call it current, the relock finds nothing to change,
and the scan gate stays quiet if the scanner has not annotated it. That is how
`etcd`, `openbao`, `nginx-stable` and the `valkey-8.1` line all rotted unnoticed.
The options are accept, VEX, or build the software from source — a decision rather
than an oversight.

**`RELOCK_DEPLOY_KEY` matters here too**: a branch pushed with `GITHUB_TOKEN` does
not trigger workflows, so without the key the bump PRs open but their checks do
not start, and the PR body says so.

One-time setup — a write-enabled deploy key so the relock commit can trigger the
build (a `GITHUB_TOKEN` push cannot):

```sh
ssh-keygen -t ed25519 -f relock_key -N "" -C hardened-images-relock
gh repo deploy-key add relock_key.pub -R blackshieldpt/hardened-images --title relock --allow-write
gh secret set RELOCK_DEPLOY_KEY -R blackshieldpt/hardened-images < relock_key
rm -f relock_key relock_key.pub
```

Until `RELOCK_DEPLOY_KEY` is set, the relock job no-ops.

## Adding an image

1. Add `images/<name>/apko/<name>.yaml` (and `images/<name>/melange.yaml` if you
   repackage upstream source) plus `images/<name>/test.sh`.
2. Set its tag: `VERSION_<name>` in `config.env` for apk-native images (and the
   melange images that pin there); or `package.version` in
   `images/<name>/melange.yaml` for images built from source or repackaged from an
   upstream artifact, which declare an `update.github` block (caddy, clickhouse, etcd,
   kafka, kafka44, mailpit, manticore, node24, openbao, openbao27, redpanda,
   versitygw, zookeeper).
3. For an apk-native image, run `make lock IMAGE=<name>` and commit
   `images/<name>/apko/<name>.lock.json` and `<name>.aarch64.lock.json` (melange
   images skip this — they resolve fresh at build). A melange image that downloads
   an upstream binary needs the URL and hash for both architectures.
4. Add `<name>` to the `IMAGES` list in the `Makefile` and both matrices in
   `.github/workflows/build.yml`.

## Configuration

- `config.env` — registry, version pins, `SEVERITY_THRESHOLD`, `SCAN_GATE`
  (1 = block, 0 = advisory), and the keyless verify identity.

## License

[Apache-2.0](LICENSE).
