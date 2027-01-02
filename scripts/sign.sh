#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

source "$ROOT_DIR/config.env"
[ -f "$ROOT_DIR/.env" ] && source "$ROOT_DIR/.env"
source "$ROOT_DIR/scripts/common.sh"

IMAGE="${1:?Usage: sign.sh <image-name> [prod|dev]}"
VARIANT="${2:-prod}"
SUF="$(variant_suffix "$VARIANT")"

REPORT_DIR="${ROOT_DIR}/reports/${IMAGE}"

# The multi-arch image (written by manifest.sh), then each architecture's own.
DIGEST="$(tr -d '[:space:]' < "${REPORT_DIR}/digest${SUF}.txt" 2>/dev/null || true)"
if [ -z "$DIGEST" ]; then
    echo "ERROR: No digest recorded. Run manifest.sh first."
    exit 1
fi

# Key-based when COSIGN_PRIVATE_KEY is set; otherwise keyless (Fulcio/OIDC).
# With no extra args cosign uses the ambient OIDC identity in CI (GitHub Actions
# with `id-token: write`) and falls back to an interactive browser flow locally.
if [ -n "${COSIGN_PRIVATE_KEY:-}" ] && [ -f "$COSIGN_PRIVATE_KEY" ]; then
    COSIGN_ARGS=(--key "$COSIGN_PRIVATE_KEY")
    echo "==> Key-based signing with ${COSIGN_PRIVATE_KEY}"
else
    COSIGN_ARGS=()
    echo "==> Keyless signing (ambient OIDC)"
fi

# Keyless signing depends on two services that are not ours: GitHub's OIDC token
# endpoint and Fulcio. Both flake, and a single failure used to fail the job
# *after* the push had already succeeded, leaving an image published but
# unsigned -- exactly the state the signature exists to rule out. Five of 42 jobs
# died this way on v0.6.0 with "fetching ambient OIDC credentials: invalid
# character 'u' looking for beginning of value": the token endpoint answered with
# something that was not JSON. A plain re-run signed all five.
#
# So retry, the way curl and apt are already retried elsewhere here. Deliberately
# NOT idempotent-blind: cosign is happy to attach a second signature, so a retry
# after a *partial* success costs an extra signature layer, not a broken image.
retry_cosign() {
    local attempt
    for attempt in 1 2 3; do
        "$@" && return 0
        echo "WARNING: ${1} ${2} failed (attempt ${attempt}/3)" >&2
        # An `[ ... ] && sleep` here would be the loop body's last command, so on
        # the final attempt its false test trips set -e and the script exits
        # before the ERROR line below is ever printed.
        if [ "$attempt" -lt 3 ]; then sleep $((attempt * 5)); fi
    done
    echo "ERROR: ${1} ${2} failed after 3 attempts" >&2
    return 1
}

sign() {  # <ref>
    echo "==> Signing $1"
    retry_cosign cosign sign --yes ${COSIGN_ARGS[@]+"${COSIGN_ARGS[@]}"} "$1"
}

attest() {  # <ref> <type> <predicate>
    echo "==> Attaching $2 attestation to $1"
    retry_cosign cosign attest --yes ${COSIGN_ARGS[@]+"${COSIGN_ARGS[@]}"} \
        --predicate "$3" --type "$2" "$1"
}

sign "$DIGEST"

# Each architecture's SBOM and provenance go on its own image and on the
# multi-arch one, which is what a tag resolves to when a consumer verifies it.
for arch in $ARCHES; do
    dir="${REPORT_DIR}/$(docker_arch "$arch")"
    arch_digest="$(tr -d '[:space:]' < "${dir}/digest${SUF}.txt")"
    sign "$arch_digest"
    for ref in "$arch_digest" "$DIGEST"; do
        attest "$ref" cyclonedx "${dir}/sbom-cyclonedx${SUF}.json"
        attest "$ref" slsaprovenance1 "${dir}/provenance${SUF}.json"
    done
done

echo "==> Signed: ${DIGEST}"
