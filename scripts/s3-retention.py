#!/usr/bin/env python3
"""Object Lock retention check for the versitygw image (stdlib only): an empty
Retention with the governance bypass removes a GOVERNANCE retention, never a
COMPLIANCE one, and an expired retention of either mode can be replaced. Covers images/versitygw/retention-removal.patch. Usage:

    s3-retention.py <endpoint> <access-key> <secret-key> [region]

The gateway needs a versioning directory. Exits 0 when every check holds.
"""
import base64
import datetime
import hashlib
import hmac
import sys
import time
import urllib.error
import urllib.request

BYPASS = {"x-amz-bypass-governance-retention": "true"}


def _sign(key, msg):
    return hmac.new(key, msg.encode(), hashlib.sha256).digest()


def request(cfg, method, path, query="", body=b"", extra=None):
    endpoint, access, secret, region = cfg
    now = datetime.datetime.now(datetime.timezone.utc)
    amzdate, day = now.strftime("%Y%m%dT%H%M%SZ"), now.strftime("%Y%m%d")
    digest = hashlib.sha256(body).hexdigest()
    headers = {
        "host": endpoint.split("://", 1)[1],
        "x-amz-content-sha256": digest,
        "x-amz-date": amzdate,
        # the gateway requires a body checksum on a retention PUT
        "x-amz-checksum-sha256": base64.b64encode(hashlib.sha256(body).digest()).decode(),
        **(extra or {}),
    }
    names = sorted(headers)
    signed = ";".join(names)
    canonical = "\n".join(
        [method, path, query, "".join(f"{n}:{headers[n]}\n" for n in names), signed, digest]
    )
    scope = f"{day}/{region}/s3/aws4_request"
    to_sign = "\n".join(
        ["AWS4-HMAC-SHA256", amzdate, scope, hashlib.sha256(canonical.encode()).hexdigest()]
    )
    key = ("AWS4" + secret).encode()
    for part in (day, region, "s3", "aws4_request"):
        key = _sign(key, part)
    signature = hmac.new(key, to_sign.encode(), hashlib.sha256).hexdigest()
    req = urllib.request.Request(
        endpoint + path + ("?" + query if query else ""), data=body or None, method=method
    )
    for name, value in headers.items():
        req.add_header(name, value)
    req.add_header(
        "Authorization",
        f"AWS4-HMAC-SHA256 Credential={access}/{scope}, SignedHeaders={signed}, Signature={signature}",
    )
    try:
        with urllib.request.urlopen(req, timeout=10) as resp:
            return resp.status, resp.read()
    except urllib.error.HTTPError as err:
        return err.code, err.read()


def main():
    if len(sys.argv) < 4:
        print("usage: s3-retention.py <endpoint> <access-key> <secret-key> [region]")
        return 2
    cfg = (*sys.argv[1:4], sys.argv[4] if len(sys.argv) > 4 else "us-east-1")
    until = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(hours=1)

    soon = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(seconds=4)

    def lock(mode, date=until):
        return (
            f"<Retention><Mode>{mode}</Mode>"
            f"<RetainUntilDate>{date:%Y-%m-%dT%H:%M:%SZ}</RetainUntilDate></Retention>"
        ).encode()

    empty, ret = b"<Retention></Retention>", "retention="
    blank = b"<Retention><Mode></Mode></Retention>"
    gov, comp, old = "/lock-bucket/governance", "/lock-bucket/compliance", "/lock-bucket/expired"
    steps = [
        ("create a locking bucket", "PUT", "/lock-bucket", "", b"",
         {"x-amz-bucket-object-lock-enabled": "true"}, 200),
        ("put the short-lived object", "PUT", old, "", b"o", None, 200),
        ("lock it in compliance for seconds", "PUT", old, ret, lock("COMPLIANCE", soon), None, 200),
        ("put the governance object", "PUT", gov, "", b"g", None, 200),
        ("lock it in governance", "PUT", gov, ret, lock("GOVERNANCE"), None, 200),
        ("removal without the bypass is refused", "PUT", gov, ret, empty, None, 403),
        ("a blank mode is no removal", "PUT", gov, ret, blank, BYPASS, 400),
        ("the retention is still there", "GET", gov, ret, b"", None, 200),
        ("removal with the bypass", "PUT", gov, ret, empty, BYPASS, 200),
        ("the retention is gone", "GET", gov, ret, b"", None, None),
        ("it can be locked again without the bypass", "PUT", gov, ret, lock("GOVERNANCE"), None, 200),
        ("put the compliance object", "PUT", comp, "", b"c", None, 200),
        ("lock it in compliance", "PUT", comp, ret, lock("COMPLIANCE"), None, 200),
        ("a compliance retention is never removed", "PUT", comp, ret, empty, BYPASS, 403),
        ("the compliance retention is still there", "GET", comp, ret, b"", None, 200),
    ]
    for name, method, path, query, body, extra, want in steps:
        status, resp = request(cfg, method, path, query, body, extra)
        if want is None:
            ok = b"<Code>NoSuchObjectLockConfiguration</Code>" in resp
        else:
            ok = status == want
        if not ok:
            print(f"{name}: HTTP {status}, want {want}: {resp[:300]!r}")
            return 1
    left = (soon - datetime.datetime.now(datetime.timezone.utc)).total_seconds()
    time.sleep(max(0, left) + 1)
    status, resp = request(cfg, "PUT", old, ret, lock("GOVERNANCE"))
    if status != 200:
        print(f"replacing an expired retention: HTTP {status}, want 200: {resp[:300]!r}")
        return 1
    print("retention ok")
    return 0


if __name__ == "__main__":
    sys.exit(main())
