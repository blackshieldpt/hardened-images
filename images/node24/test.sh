#!/usr/bin/env bash
# Smoke test for the hardened node24 image. Expects $IMAGE (full tag).
# npm ships as JS launched via node (its #!/usr/bin/env node shebang cannot
# self-exec without a shell), so npm is invoked through the node entrypoint.
source "$(dirname "$0")/../../scripts/test-lib.sh"

assert_eq "node executes JS" "node-ok" "$(docker run --rm "$IMAGE" -e "process.stdout.write('node-ok')" 2>&1)"
# Issue #75: Wolfi's public nodejs-24 stopped at 24.22.3; 24.24.0 carries the fixes.
# From the tag (melange package.version), so a bump does not have to edit this line.
ver="${IMAGE##*:}"; ver="${ver%-dev}"
nodever="$(docker run --rm "$IMAGE" --version 2>&1)"
assert_eq "node v${ver}" "v${ver}" "$nodever"
# Floor: a tag that itself names an older release (a downgrade) still fails.
assert_eq "node >= v24.24.0 (#75)" "v24.24.0" "$(printf '%s\n' v24.24.0 "$nodever" | sort -V | head -1)"
# Guards: full ICU and OpenSSL hashing work.
assert_eq "full ICU (de-DE number format)" "1.234,5" "$(docker run --rm "$IMAGE" -e "process.stdout.write(new Intl.NumberFormat('de-DE').format(1234.5))" 2>&1)"
assert_eq "crypto sha256" "2d711642b726b04401627ca9fbac32f5c8530fb1903cc4db02258717921a4881" "$(docker run --rm "$IMAGE" -e "process.stdout.write(require('crypto').createHash('sha256').update('x').digest('hex'))" 2>&1)"
# Guards: Wolfi's openssl.cnf TLS policy and legacy provider (MD4) apply.
assert_eq "TLS policy drops CBC/SHA1 suites" "false" "$(docker run --rm "$IMAGE" -e "process.stdout.write(String(require('tls').getCiphers().includes('ecdhe-rsa-aes128-sha256')))" 2>&1)"
assert_eq "legacy provider (md4)" "51b834b7c1ef0b59ea50888fcb39ace2" "$(docker run --rm "$IMAGE" -e "process.stdout.write(require('crypto').createHash('md4').update('x').digest('hex'))" 2>&1)"
# Guards: node links Wolfi's OpenSSL 4 and its restricted legacy provider
# (openssl.cnf: legacy allowed, DES off), as Wolfi's nodejs-24 did.
assert_contains "links Wolfi OpenSSL 4" "^4\." "$(docker run --rm "$IMAGE" -e "process.stdout.write(process.versions.openssl)" 2>&1)"
assert_eq "legacy RC4 refused" "ERR" "$(docker run --rm "$IMAGE" -e "try{require('crypto').createCipheriv('rc4',Buffer.alloc(16),null);process.stdout.write('ok')}catch(e){process.stdout.write('ERR')}" 2>&1)"
# Node's compiled-in roots (--use-bundled-ca and the no-CA-store fallback) are
# regenerated from ca-certificates-bundle at build, as Wolfi's recipe checked.
# Fails on the frozen 24.22.3 build, whose roots predate today's bundle.
assert_eq "bundled CA roots match ca-certificates-bundle" "match" "$(docker run --rm "$IMAGE" -e "const t=require('tls'),X=require('crypto').X509Certificate;const f=a=>[...new Set(t.getCACertificates(a).map(c=>new X(c).fingerprint256))].sort().join();process.stdout.write(f('bundled')===f('system')?'match':'differ')" 2>&1)"
# Guard for v8-regexp-special-case-icu79.patch: U+00DF matches U+1DF95 under /iu.
assert_eq "regexp case closure of U+1DF95" "true" "$(docker run --rm "$IMAGE" -e "process.stdout.write(String(/^\\u00df\$/iu.test('\\u{1DF95}')))" 2>&1)"
assert_eq "runs as UID 65532" "65532" "$(docker run --rm "$IMAGE" -e "process.stdout.write(String(process.getuid()))" 2>&1)"
assert_contains "npm available via node" "^[0-9]+\." "$(docker run --rm --entrypoint node "$IMAGE" /usr/bin/npm --version 2>&1)"
check_user
if [ -n "${DEV:-}" ]; then check_dev gcc git; else check_no_shell; fi
finish
