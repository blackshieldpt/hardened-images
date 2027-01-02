#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

source "$ROOT_DIR/config.env"
[ -f "$ROOT_DIR/.env" ] && source "$ROOT_DIR/.env"
source "$ROOT_DIR/scripts/common.sh"

IMAGE="${1:?Usage: push.sh <image-name> [prod|dev]}"
VARIANT="${2:-prod}"
SUF="$(variant_suffix "$VARIANT")"

VERSION="$(resolve_version "$IMAGE")"

FULL_TAG="${REGISTRY}/${IMAGE_PREFIX}/${IMAGE}:${VERSION}${SUF}"
SHORT_SHA="$(git -C "$ROOT_DIR" rev-parse --short=12 HEAD 2>/dev/null || echo unknown)"

# Only a per-architecture tag goes out here. The tags people pull are created by
# manifest.sh, once every architecture has been built, tested and scanned.
ARCH_TAG="${REGISTRY}/${IMAGE_PREFIX}/${IMAGE}:${VERSION}${SUF}-${SHORT_SHA}-$(docker_arch "$ARCH")"

echo "==> Pushing ${ARCH_TAG}"
docker tag "${FULL_TAG}" "${ARCH_TAG}"
docker push "${ARCH_TAG}"

# Record the digest: manifest.sh and sign.sh work from it, not from the tag.
DIGEST="$(docker inspect --format='{{range .RepoDigests}}{{println .}}{{end}}' "${ARCH_TAG}" \
    | grep -m1 "^${REGISTRY}/${IMAGE_PREFIX}/${IMAGE}@" || true)"
[ -n "$DIGEST" ] || { echo "ERROR: no repo digest for ${ARCH_TAG} after the push" >&2; exit 1; }
REPORT_DIR="${ROOT_DIR}/reports/${IMAGE}"
mkdir -p "$REPORT_DIR"
printf '%s\n' "$DIGEST" > "${REPORT_DIR}/digest${SUF}.txt"
echo "==> Digest: ${DIGEST}"
