# Plan 001: versitygw lets a retention be removed or replaced where MinIO does

> **Executor instructions.** Work only in your own worktree, on branch `versitygw-retention-removal` made from commit
> `693b815` (`origin/main`). One commit. Run every Verify command and compare its output. If anything under "STOP
> conditions" happens, stop and report. Never edit anything under `plans/`. Don't push, merge or open a PR. **No
> attribution trailers**.
>
> **Drift check (first)**: `git rev-parse 'HEAD^{tree}'` is `55efb8a1e33bb811b08a53c2cd9dd31604d18246` and `git status --short` is empty.

## Status

- **Status**: DONE, approved 2026-12-22, merged into main at `718d64e` (written at `origin/main` `693b815`).
- **Priority**: P1: gostorage's plan 139 waits for the published image. **Effort**: S. **Risk**: MED: it changes when an
  Object Lock may be lifted.
- **Depends on**: none
- **Category**: bug
- **Planned at**: commit `693b815`, 2026-12-22
- **Premise verified**: 2026-12-22, by coding:review-plan's premise verifier (opus); its findings are applied and measured
- **Executor**: sonnet

## Why this matters

gostorage will run on versitygw in production. Two of its lock changes work on MinIO and are refused by versitygw up to
1.12.0. In both cases gostorage keeps the item queued and retries it for ever:
- **Removing a governance retention:** a `PutObjectRetention` with an empty `<Retention>` and
  `x-amz-bypass-governance-retention`. versitygw answers 400 `InvalidArgument`.
- **Replacing a retention whose date has passed** with one of the other mode, without the bypass. versitygw answers 403.

## Current state

- `images/versitygw/melange.yaml` builds upstream v1.12.0 (commit `830eaa9e09dc69ac2c9305d27bc1682d264f83c9`), unpatched.
- Upstream, `auth/object_lock.go`: `ParseObjectLockRetentionInput` refuses any body without a future date, and
  `IsObjectLockRetentionPutAllowed` never looks at whether the stored date has passed. The delete check in the same file does,
  and treats such a lock as none.
- The pattern to follow is `images/node24/`: the patch file sits beside `melange.yaml`, applied with `uses: patch`.

Measured on 2026-12-22 with a binary built from the patched source: `scripts/s3-retention.py` passes, and fails on the stock
image; gostorage's `./blob` tests pass, and fail on the stock image; the patch's unit test and versitygw's own `./auth`
tests pass. **The melange build itself was not run**: step 2 does it.

## Decisions

- **PD1. A retention in force is checked as before.** The parser lets an empty element through; versitygw's own
  `IsObjectLockRetentionPutAllowed` still decides. It sees a mode change, so it refuses a compliance retention always, and a
  governance one without the bypass header and permission.
- **PD1b.** Only an element with no content at all is a removal. A misspelled or blank child is refused, as before: with the
  bypass it would otherwise unlock the object.
- **PD1c.** A retention whose date has passed can be replaced or removed, in either mode. The object can already be deleted.
- **PD2.** Removing deletes the stored attribute, so the object is as if never locked. Storing an empty one would leave an
  object that needs the bypass to be locked again.
- **PD3.** Only the posix backend does it. Azure answers `NotImplemented`; the S3 proxy already does, for every retention.
- **PD4.** `epoch: 1`, version unchanged. The patch is dropped once an upstream release does this; a bump whose source
  no longer takes the patch fails the build, which is the reminder.

## Scope

**In scope**: `images/versitygw/` (`melange.yaml`, `retention-removal.patch`, `test.sh`, `README.md`),
`scripts/s3-retention.py`, `CHANGELOG.md`. **Out of scope**: everything else, lock files and reports included (CI relocks).

## Git workflow

Branch `versitygw-retention-removal` from `693b815`. Commit message, exactly:
`versitygw: a retention can be removed with the bypass, and an expired one replaced`

## Steps

### Step 1: extract and apply the patch

```sh
OUT=<your scratch directory> python3 - <<'PY'
import hashlib, os, re
P = os.environ['OUT']; os.makedirs(P, exist_ok=True)
s = open('/home/jpinheiro/blackshield/hardened-images/plans/001-versitygw-retention-removal.md').read()
b = re.search(r'^~~~~patch m1\n(.*?)^~~~~$', s, re.M | re.S)[1]
print('ok' if hashlib.sha256(b.encode()).hexdigest() == '6967ec65f10f33ae41dd9e53385f46c5fe160d94016d10b3a0c8fa9dcb0e06ab' else 'BAD')
open(f'{P}/m1.patch', 'w').write(b)
PY
```

It must print `ok`. Then `git apply --index <scratch>/m1.patch` and commit.

**Verify**: `git rev-parse 'HEAD^{tree}'` is `e5d7f30e2fd9c6e96ee2f17c8a327edaacf9bf77`.

### Step 2: build and test the image

First run the falsifiability row below, on the published image: `make build` gives its own image the same local tag, and
after that the row can't fail.

`make build IMAGE=versitygw`, then `make test IMAGE=versitygw`. Read the `Makefile` first for what they need. If
`make build` changes a tracked file (a lock file, a report), leave it out of the commit and say so.

**Verify**: the build log shows `retention-removal.patch` applied; every line of the test is `[PASS]`, "a retention is
removed or replaced only when it may be" among them.

## Test plan & coverage

- `scripts/s3-retention.py`, run by `test.sh`: removal without the bypass is refused and leaves the retention; with it, the
  retention is gone and the object can be locked again without the bypass; a blank mode is refused; a compliance retention in
  force is never removed; an expired one is replaced.
- `auth/object_lock_removal_test.go`, inside the patch: half-empty, blank, misspelled and past-dated bodies are still refused. The image build
  doesn't run it: run `go test ./auth` in a patched checkout of the tag.
- Not covered: a non-root account with and without `s3:BypassGovernanceRetention`. Upstream's tests cover that check, which
  the patch doesn't touch.

### Falsifiability bar

| Change this | This must fail | Observed failure |
|---|---|---|
| **before `make build`**: `docker pull ghcr.io/blackshieldpt/versitygw:1.12.0`, then `IMAGE=ghcr.io/blackshieldpt/versitygw:1.12.0 bash images/versitygw/test.sh` (the published, unpatched image) | the retention line only | |

## Code review

**Reviewer**: distrust the permission path. Trace an empty body with no bypass, on a governance and on a compliance object,
through `IsObjectLockRetentionPutAllowed`. Then an object with no retention: nothing to remove, and no error.
Last, the expiry check: it must read the stored date, never the request's.

## Done criteria

- [ ] The tree id is the plan's; `make build` and `make test` pass for `versitygw`; the bar row seen failing.

## STOP conditions

- A tree id or the checksum differs, `git apply` refuses, or melange can't apply the patch.
- Anything asks for a signing key or a registry login.

## After the merge (the owner's)

- CI publishes the image. gostorage's plan 139 needs its immutable tag (`1.12.0-<12 hex>`).
- Offer the patch upstream (`github.com/versity/versitygw`): it needs the owner's account.

## Appendix: the patch

~~~~patch m1
diff --git a/CHANGELOG.md b/CHANGELOG.md
index 47973a6f18e19f745596bc76cf5a8a6d318cdd17..02f92a6d9cc28c2f74816311f410060deb9f80f9 100644
--- a/CHANGELOG.md
+++ b/CHANGELOG.md
@@ -6,6 +6,12 @@ follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html) once tagged.
 
 ## [Unreleased]
 
+### Fixed
+- `versitygw` 1.12.0: a `PutObjectRetention` with an empty `<Retention>` and
+  `x-amz-bypass-governance-retention` removes a GOVERNANCE retention (posix
+  backend), and a retention whose date has passed can be replaced or removed
+  (vendored patch). A COMPLIANCE retention in force is still never removed.
+
 ## [0.14.0] - 2026-12-17
 
 Minor release: `node24` is now built from source (Node 24.24.0) because Wolfi
diff --git a/images/versitygw/README.md b/images/versitygw/README.md
index a6226d918fd031000ac69d89ce524452fb0943fd..f5fe09e52800e5399267e1bf9a163157b01a2f1a 100644
--- a/images/versitygw/README.md
+++ b/images/versitygw/README.md
@@ -69,6 +69,10 @@ your orchestrator: `curl -fsS http://HOST:7070/_health`
 
 ## Notes
 
+- **Patched.** `retention-removal.patch`: a `PutObjectRetention` with an empty
+  `<Retention>` and the governance bypass removes a GOVERNANCE retention (posix
+  backend only), and a retention whose date has passed can be replaced or removed.
+  A COMPLIANCE retention in force is never removed. Upstream 1.12.0 refuses both.
 - **No in-image TLS.** The default listener is plain HTTP — terminate TLS at your
   ingress/proxy, or pass `--cert`/`--key` (and mount the material). Do not expose
   `:7070` untrusted without TLS.
diff --git a/images/versitygw/melange.yaml b/images/versitygw/melange.yaml
index f663fc90a8977ecf1b68ba963fe316751b405768..dbb11cb31b27fb6a9e79093ca44a68996cfb36fb 100644
--- a/images/versitygw/melange.yaml
+++ b/images/versitygw/melange.yaml
@@ -9,7 +9,7 @@
 package:
   name: versitygw-hardened
   version: 1.12.0
-  epoch: 0
+  epoch: 1
   description: "Versity S3 Gateway (built from source)"
   copyright:
     - license: Apache-2.0
@@ -32,6 +32,14 @@ pipeline:
       repository: https://github.com/versity/versitygw
       tag: v${{package.version}}
       expected-commit: 830eaa9e09dc69ac2c9305d27bc1682d264f83c9
+  # An empty Retention with x-amz-bypass-governance-retention removes a
+  # GOVERNANCE retention, and an expired retention can be replaced or removed;
+  # MinIO does both, upstream refuses both. Removal is for the posix backend
+  # only. Drop once an upstream release does it.
+  - uses: patch
+    with:
+      patches: retention-removal.patch
+
   - name: Compile static binary
     runs: |
       CGO_ENABLED=0 go build \
diff --git a/images/versitygw/retention-removal.patch b/images/versitygw/retention-removal.patch
new file mode 100644
index 0000000000000000000000000000000000000000..92034560b7db03f8d04de13686025ad834bbbb6b
--- /dev/null
+++ b/images/versitygw/retention-removal.patch
@@ -0,0 +1,133 @@
+diff --git a/auth/object_lock.go b/auth/object_lock.go
+index 2ba3799..bedab73 100644
+--- a/auth/object_lock.go
++++ b/auth/object_lock.go
+@@ -15,6 +15,7 @@
+ package auth
+ 
+ import (
++	"bytes"
+ 	"context"
+ 	"encoding/json"
+ 	"encoding/xml"
+@@ -213,6 +214,19 @@ func ParseObjectLockRetentionInput(input []byte) (*s3response.PutObjectRetention
+ 		return nil, s3err.GetAPIError(s3err.ErrMalformedXML)
+ 	}
+ 
++	// An empty Retention element removes the retention. Whether the stored one
++	// may be removed is IsObjectLockRetentionPutAllowed's call. An element with
++	// any content, an unknown or blank child included, is not a removal.
++	var raw struct {
++		Inner []byte `xml:",innerxml"`
++	}
++	if err := xml.Unmarshal(input, &raw); err != nil {
++		return nil, s3err.GetAPIError(s3err.ErrMalformedXML)
++	}
++	if len(bytes.TrimSpace(raw.Inner)) == 0 {
++		return &retention, nil
++	}
++
+ 	if retention.RetainUntilDate.Before(time.Now()) {
+ 		debuglogger.Logf("object lock retain until date must be in the future")
+ 		return nil, s3err.GetInvalidArgumentErr(s3err.InvalidArgPastObjectLockRetainDate, retention.RetainUntilDate.Format(time.RFC3339))
+@@ -231,7 +245,19 @@ func ParseObjectLockRetentionInput(input []byte) (*s3response.PutObjectRetention
+ 	return &retention, nil
+ }
+ 
++// IsObjectLockRetentionRemoval reports whether the request carries neither a
++// mode nor a date: it asks for the retention to be removed.
++func IsObjectLockRetentionRemoval(input *s3response.PutObjectRetentionInput) bool {
++	return input.Mode == "" && input.RetainUntilDate.IsZero()
++}
++
++// ParseObjectLockRetentionInputToJSON returns nil for a removal: the backend
++// deletes the stored retention.
+ func ParseObjectLockRetentionInputToJSON(input *s3response.PutObjectRetentionInput) ([]byte, error) {
++	if IsObjectLockRetentionRemoval(input) {
++		return nil, nil
++	}
++
+ 	data, err := json.Marshal(input)
+ 	if err != nil {
+ 		debuglogger.Logf("parse object lock retention to JSON: %v", err)
+@@ -260,6 +286,12 @@ func IsObjectLockRetentionPutAllowed(ctx fiber.Ctx, be backend.Backend, iam IAMS
+ 		return err
+ 	}
+ 
++	// A retention whose date has passed protects nothing (a delete already
++	// ignores it), so it can be replaced or removed freely, in either mode.
++	if retention.RetainUntilDate != nil && !retention.RetainUntilDate.After(time.Now()) {
++		return nil
++	}
++
+ 	// Pushing the date further out only ever strengthens the lock, so it
+ 	// needs nothing beyond s3:PutObjectRetention — in either mode. Anything
+ 	// that weakens it, an earlier date or a mode change, does not.
+diff --git a/auth/object_lock_removal_test.go b/auth/object_lock_removal_test.go
+new file mode 100644
+index 0000000..9ab74fd
+--- /dev/null
++++ b/auth/object_lock_removal_test.go
+@@ -0,0 +1,28 @@
++package auth
++
++import "testing"
++
++func TestParseObjectLockRetentionInputRemoval(t *testing.T) {
++	for _, body := range []string{"<Retention></Retention>", "<Retention/>"} {
++		in, err := ParseObjectLockRetentionInput([]byte(body))
++		if err != nil {
++			t.Fatalf("%s: %v", body, err)
++		}
++		data, err := ParseObjectLockRetentionInputToJSON(in)
++		if err != nil || data != nil {
++			t.Fatalf("%s: data %q, err %v", body, data, err)
++		}
++	}
++	for _, body := range []string{
++		"<Retention><Mode>GOVERNANCE</Mode></Retention>",
++		"<Retention><Mode></Mode></Retention>",
++		"<Retention><mode>COMPLIANCE</mode></Retention>",
++		"<Retention>x</Retention>",
++		"<Retention><RetainUntilDate>2999-01-01T00:00:00Z</RetainUntilDate></Retention>",
++		"<Retention><Mode>GOVERNANCE</Mode><RetainUntilDate>2001-01-01T00:00:00Z</RetainUntilDate></Retention>",
++	} {
++		if _, err := ParseObjectLockRetentionInput([]byte(body)); err == nil {
++			t.Fatalf("%s: accepted", body)
++		}
++	}
++}
+diff --git a/backend/azure/azure.go b/backend/azure/azure.go
+index 067555c..7f2cd8a 100644
+--- a/backend/azure/azure.go
++++ b/backend/azure/azure.go
+@@ -2575,6 +2575,10 @@ func (az *Azure) GetObjectLockConfiguration(ctx context.Context, bucket string)
+ }
+ 
+ func (az *Azure) PutObjectRetention(ctx context.Context, bucket, object, versionId string, retention []byte) error {
++	// removing a retention is implemented by the posix backend only
++	if len(retention) == 0 {
++		return s3err.GetAPIError(s3err.ErrNotImplemented)
++	}
+ 	if az.isMetaContainer(bucket) {
+ 		return s3err.GetAPIError(s3err.ErrAccessDenied)
+ 	}
+diff --git a/backend/posix/posix.go b/backend/posix/posix.go
+index 0058d7c..2bb55f5 100644
+--- a/backend/posix/posix.go
++++ b/backend/posix/posix.go
+@@ -9580,6 +9580,14 @@ func (p *Posix) PutObjectRetention(ctx context.Context, bucket, object, versionI
+ 		return err
+ 	}
+ 
++	if len(retention) == 0 {
++		err = p.meta.DeleteAttribute(bucket, object, objectRetentionKey)
++		if err != nil && !errors.Is(err, meta.ErrNoSuchKey) {
++			return fmt.Errorf("remove object lock config: %w", err)
++		}
++		return nil
++	}
++
+ 	err = p.meta.StoreAttribute(nil, bucket, object, objectRetentionKey, retention)
+ 	if err != nil {
+ 		return fmt.Errorf("set object lock config: %w", err)
diff --git a/images/versitygw/test.sh b/images/versitygw/test.sh
index 8ffc57c57cba335a954c945bddf534c04f061af1..2d79587de1431ce24b6c3e9ee666362b20700808 100755
--- a/images/versitygw/test.sh
+++ b/images/versitygw/test.sh
@@ -25,5 +25,14 @@ assert_rc0 "authenticated S3 round-trip (create/put/get)" \
     python3 "$(dirname "$0")/../../scripts/s3-roundtrip.py" \
     http://localhost:17070 test testsecret
 check_user
+# retention-removal.patch, on a gateway with versioning (Object Lock needs it)
+docker rm -f "$CONTAINER" >/dev/null
+start -p 17070:7070 --tmpfs /versioning:uid=65532,mode=0755 \
+    -e ROOT_ACCESS_KEY=test -e ROOT_SECRET_KEY=testsecret "$IMAGE" \
+    --health /_health posix --versioning-dir /versioning /data
+wait_http http://localhost:17070/_health 30 || true
+assert_rc0 "a retention is removed or replaced only when it may be" \
+    python3 "$(dirname "$0")/../../scripts/s3-retention.py" \
+    http://localhost:17070 test testsecret
 if [ -n "${DEV:-}" ]; then check_dev curl jq; else check_no_shell; fi
 finish
diff --git a/scripts/s3-retention.py b/scripts/s3-retention.py
new file mode 100644
index 0000000000000000000000000000000000000000..f5de66d16fb2ceb6273c85e407aadd51bb6e073a
--- /dev/null
+++ b/scripts/s3-retention.py
@@ -0,0 +1,124 @@
+#!/usr/bin/env python3
+"""Object Lock retention check for the versitygw image (stdlib only): an empty
+Retention with the governance bypass removes a GOVERNANCE retention, never a
+COMPLIANCE one, and an expired retention of either mode can be replaced. Covers images/versitygw/retention-removal.patch. Usage:
+
+    s3-retention.py <endpoint> <access-key> <secret-key> [region]
+
+The gateway needs a versioning directory. Exits 0 when every check holds.
+"""
+import base64
+import datetime
+import hashlib
+import hmac
+import sys
+import time
+import urllib.error
+import urllib.request
+
+BYPASS = {"x-amz-bypass-governance-retention": "true"}
+
+
+def _sign(key, msg):
+    return hmac.new(key, msg.encode(), hashlib.sha256).digest()
+
+
+def request(cfg, method, path, query="", body=b"", extra=None):
+    endpoint, access, secret, region = cfg
+    now = datetime.datetime.now(datetime.timezone.utc)
+    amzdate, day = now.strftime("%Y%m%dT%H%M%SZ"), now.strftime("%Y%m%d")
+    digest = hashlib.sha256(body).hexdigest()
+    headers = {
+        "host": endpoint.split("://", 1)[1],
+        "x-amz-content-sha256": digest,
+        "x-amz-date": amzdate,
+        # the gateway requires a body checksum on a retention PUT
+        "x-amz-checksum-sha256": base64.b64encode(hashlib.sha256(body).digest()).decode(),
+        **(extra or {}),
+    }
+    names = sorted(headers)
+    signed = ";".join(names)
+    canonical = "\n".join(
+        [method, path, query, "".join(f"{n}:{headers[n]}\n" for n in names), signed, digest]
+    )
+    scope = f"{day}/{region}/s3/aws4_request"
+    to_sign = "\n".join(
+        ["AWS4-HMAC-SHA256", amzdate, scope, hashlib.sha256(canonical.encode()).hexdigest()]
+    )
+    key = ("AWS4" + secret).encode()
+    for part in (day, region, "s3", "aws4_request"):
+        key = _sign(key, part)
+    signature = hmac.new(key, to_sign.encode(), hashlib.sha256).hexdigest()
+    req = urllib.request.Request(
+        endpoint + path + ("?" + query if query else ""), data=body or None, method=method
+    )
+    for name, value in headers.items():
+        req.add_header(name, value)
+    req.add_header(
+        "Authorization",
+        f"AWS4-HMAC-SHA256 Credential={access}/{scope}, SignedHeaders={signed}, Signature={signature}",
+    )
+    try:
+        with urllib.request.urlopen(req, timeout=10) as resp:
+            return resp.status, resp.read()
+    except urllib.error.HTTPError as err:
+        return err.code, err.read()
+
+
+def main():
+    if len(sys.argv) < 4:
+        print("usage: s3-retention.py <endpoint> <access-key> <secret-key> [region]")
+        return 2
+    cfg = (*sys.argv[1:4], sys.argv[4] if len(sys.argv) > 4 else "us-east-1")
+    until = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(hours=1)
+
+    soon = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(seconds=4)
+
+    def lock(mode, date=until):
+        return (
+            f"<Retention><Mode>{mode}</Mode>"
+            f"<RetainUntilDate>{date:%Y-%m-%dT%H:%M:%SZ}</RetainUntilDate></Retention>"
+        ).encode()
+
+    empty, ret = b"<Retention></Retention>", "retention="
+    blank = b"<Retention><Mode></Mode></Retention>"
+    gov, comp, old = "/lock-bucket/governance", "/lock-bucket/compliance", "/lock-bucket/expired"
+    steps = [
+        ("create a locking bucket", "PUT", "/lock-bucket", "", b"",
+         {"x-amz-bucket-object-lock-enabled": "true"}, 200),
+        ("put the short-lived object", "PUT", old, "", b"o", None, 200),
+        ("lock it in compliance for seconds", "PUT", old, ret, lock("COMPLIANCE", soon), None, 200),
+        ("put the governance object", "PUT", gov, "", b"g", None, 200),
+        ("lock it in governance", "PUT", gov, ret, lock("GOVERNANCE"), None, 200),
+        ("removal without the bypass is refused", "PUT", gov, ret, empty, None, 403),
+        ("a blank mode is no removal", "PUT", gov, ret, blank, BYPASS, 400),
+        ("the retention is still there", "GET", gov, ret, b"", None, 200),
+        ("removal with the bypass", "PUT", gov, ret, empty, BYPASS, 200),
+        ("the retention is gone", "GET", gov, ret, b"", None, None),
+        ("it can be locked again without the bypass", "PUT", gov, ret, lock("GOVERNANCE"), None, 200),
+        ("put the compliance object", "PUT", comp, "", b"c", None, 200),
+        ("lock it in compliance", "PUT", comp, ret, lock("COMPLIANCE"), None, 200),
+        ("a compliance retention is never removed", "PUT", comp, ret, empty, BYPASS, 403),
+        ("the compliance retention is still there", "GET", comp, ret, b"", None, 200),
+    ]
+    for name, method, path, query, body, extra, want in steps:
+        status, resp = request(cfg, method, path, query, body, extra)
+        if want is None:
+            ok = b"<Code>NoSuchObjectLockConfiguration</Code>" in resp
+        else:
+            ok = status == want
+        if not ok:
+            print(f"{name}: HTTP {status}, want {want}: {resp[:300]!r}")
+            return 1
+    left = (soon - datetime.datetime.now(datetime.timezone.utc)).total_seconds()
+    time.sleep(max(0, left) + 1)
+    status, resp = request(cfg, "PUT", old, ret, lock("GOVERNANCE"))
+    if status != 200:
+        print(f"replacing an expired retention: HTTP {status}, want 200: {resp[:300]!r}")
+        return 1
+    print("retention ok")
+    return 0
+
+
+if __name__ == "__main__":
+    sys.exit(main())
~~~~
