#!/usr/bin/env bash
# Smoke test for the hardened caddy image. Expects $IMAGE (full tag).
source "$(dirname "$0")/../../scripts/test-lib.sh"
CONTAINER="hardened-test-caddy${DEV:+-dev}"

ver="${IMAGE##*:}"; ver="${ver%-dev}"
assert_contains "caddy v${ver}" "^v${ver} " "$(docker run --rm "$IMAGE" version 2>&1)"

start -p 18090:8080 "$IMAGE"
check_running
wait_http http://localhost:18090/ 30 || true
assert_eq "default site returns 200" "200" "$(http_code http://localhost:18090/)"
assert_eq "missing file returns 404" "404" "$(curl -s -o /dev/null -w '%{http_code}' http://localhost:18090/nope)"
assert_rc0 "config reload through the admin API" docker exec "$CONTAINER" caddy reload --config /etc/caddy/Caddyfile
docker rm -f "$CONTAINER" >/dev/null 2>&1

# HTTPS with Caddy's internal CA: port 443 binds as the non-root user, and the CA
# and certificate are issued and stored in /data.
CFG="$(mktemp -d)"
trap 'rm -rf "$CFG"; _cleanup' EXIT
printf '{\n\tskip_install_trust\n}\nlocalhost {\n\ttls internal\n\trespond "tls-ok"\n}\n' > "$CFG/Caddyfile"
chmod 755 "$CFG"; chmod 644 "$CFG/Caddyfile"
start -p 18490:443 -v "$CFG:/etc/caddy:ro" "$IMAGE"
body=""
for _ in $(seq 1 30); do
    docker cp "$CONTAINER:/data/caddy/pki/authorities/local/root.crt" "$CFG/root.crt" >/dev/null 2>&1 \
        && body="$(curl -s --cacert "$CFG/root.crt" https://localhost:18490/)" && [ -n "$body" ] && break
    sleep 1
done
assert_eq "HTTPS with a certificate from the internal CA" "tls-ok" "$body"

check_user
if [ -n "${DEV:-}" ]; then check_dev curl openssl; else check_no_shell; fi
finish
