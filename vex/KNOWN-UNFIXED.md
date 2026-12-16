# Findings with no available fix

A register of findings that the scan reports, that are **real**, and that no
version bump can currently clear. They are not waived: no VEX statement suppresses
them, they appear in every scan report, and the gate still counts them. This file
exists so the same findings are not re-investigated from scratch every time
someone reads a scan.

A finding belongs here only when the fix does not exist — not when it exists and is
inconvenient. If a fix ships, the entry is deleted and the pin moves.

Nothing here is Critical; if one of these is ever rated Critical, it blocks the
gate and becomes a decision (bump, waive with justification, or drop the package),
not an entry.

| Finding | Where | Why it cannot be fixed | Re-check when |
|---|---|---|---|
| `CVE-2026-8674`, `CVE-2026-86805`, `CVE-2026-89092` (Medium), `CVE-2026-95818` (Low) | glibc, in every image that carries it | No fixed version published in Wolfi. The daily relock picks up a patched glibc the moment one exists. | Wolfi publishes a glibc rebuild naming these |
| `CVE-2025-15367` (Medium), `CVE-2026-103995` (Low) | `python-3.14`, in python and python-sodium | No fixed version published in Wolfi; 3.14.10 is the newest. Upstream fixed `CVE-2025-15367` only in 3.15 and `CVE-2026-103995` only in 3.16. | Wolfi publishes a python-3.14 naming these |
| `CVE-2026-103995` (Low) | `python-3.15`, in python315 and python315-sodium | Upstream fixed it only in 3.16.0; 3.15.2 is Wolfi's newest. | Wolfi publishes a python-3.15 naming it |
| `CVE-2026-90781`, `CVE-2026-96674`, `CVE-2026-96675` (Medium) | `alsa-lib`, pulled in by the JRE in kafka and zookeeper | No fixed version published in Wolfi. | Wolfi publishes an alsa-lib rebuild naming these |
| `GO-2026-4887` / `CVE-2026-41567`, `CVE-2026-42306` (High) | `github.com/docker/docker` v28.5.2, in redpanda's `rpk` | The advisory points at 29.3.1, but `docker/docker` publishes no v29 module path — it moved to `moby/moby` — so `go get` cannot reach it. Only linked for `rpk container`, which builds local dev clusters and is never run by this broker image. Trivy reports it under the two CVE ids. | rpk drops the dependency, or docker/docker publishes a v29 module path |
| `CVE-2026-97687`, `CVE-2026-97689` (High, urllib3 2.7.0), `GHSA-6v7p-g79w-8964` (High, msgpack 1.1.2), `CVE-2025-47273` (High, setuptools 70.3.0) | vendored inside pip, in python | pip 26.2.1 — the newest release, and what Wolfi ships — vendors exactly these versions (`pip/_vendor/vendor.txt`). Seen only by trivy, which reads the vendor list. | pip releases with newer vendored copies and Wolfi rebuilds py3.14-pip |
| `GO-2026-5932` (unrated) | `golang.org/x/crypto` v0.57.0, in minio's `mc` (Wolfi `mc`) | No fixed `mc` published in Wolfi; 0.20250813.083541-r30, the newest, is built with x/crypto v0.57.0 and there is no repo-side pin to raise. The `openpgp` packages the advisory names are not linked into `mc`. | Wolfi publishes an `mc` built with x/crypto v0.59.0 or later |

The python and `docker/docker` CVE-id rows are visible only since `scan.sh` started
running trivy with `--detection-priority comprehensive` (2026-10-03); before that,
trivy skipped every file an apk package owns.

`scripts/check-updates.sh` reports the Wolfi side of this independently: a package
whose advisory data names a fix that was never published shows up as
`UNOBTAINABLE FIX`, and one that has stopped being rebuilt as `FROZEN`.

Last reviewed: 2026-10-03.
