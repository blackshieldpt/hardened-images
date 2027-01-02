#!/usr/bin/env bash
# Join the per-architecture images push.sh published into one multi-arch image and
# point the public tags at it. Expects each architecture's reports (digest, and the
# lockfile for images that resolve fresh) in reports/<image>/{amd64,arm64}/.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"

source "$ROOT_DIR/config.env"
[ -f "$ROOT_DIR/.env" ] && source "$ROOT_DIR/.env"
source "$ROOT_DIR/scripts/common.sh"

IMAGE="${1:?Usage: manifest.sh <image-name> [prod|dev]}"
VARIANT="${2:-prod}"
SUF="$(variant_suffix "$VARIANT")"
REPORT_DIR="${ROOT_DIR}/reports/${IMAGE}"

VERSION=""
SOURCES=()
for arch in $ARCHES; do
    digest_file="${REPORT_DIR}/$(docker_arch "$arch")/digest${SUF}.txt"
    [ -s "$digest_file" ] || { echo "ERROR: ${IMAGE}${SUF} has no ${arch} image (${digest_file#${ROOT_DIR}/})" >&2; exit 1; }
    SOURCES+=("$(tr -d '[:space:]' < "$digest_file")")

    # Wolfi can publish a package for one architecture before the other, and some
    # images are tagged with a package's version. One tag cannot name two versions.
    v="$(ARCH="$arch"; resolve_version "$IMAGE")"
    if [ -n "$VERSION" ] && [ "$v" != "$VERSION" ]; then
        echo "ERROR: ${IMAGE}${SUF} is ${VERSION} on x86_64 but ${v} on ${arch}; not publishing a mixed tag" >&2
        exit 1
    fi
    VERSION="$v"
done

SHORT_SHA="$(git -C "$ROOT_DIR" rev-parse --short=12 HEAD 2>/dev/null || echo unknown)"
REPO="${REGISTRY}/${IMAGE_PREFIX}/${IMAGE}"
TAGS=("${VERSION}${SUF}" "latest${SUF}" "${VERSION}${SUF}-${SHORT_SHA}")

# Create the immutable tag first and check it, before the floating tags move.
SHA_TAG="${REPO}:${TAGS[2]}"
echo "==> Creating ${SHA_TAG}"
docker buildx imagetools create -t "$SHA_TAG" "${SOURCES[@]}"
platforms="$(docker buildx imagetools inspect --raw "$SHA_TAG" \
    | jq -r '[.manifests[].platform | "\(.os)/\(.architecture)"] | sort | join(" ")')"
[ "$platforms" = "linux/amd64 linux/arm64" ] \
    || { echo "ERROR: ${SHA_TAG} has platforms '${platforms}', expected linux/amd64 linux/arm64" >&2; exit 1; }
DIGEST="$(docker buildx imagetools inspect "$SHA_TAG" --format '{{.Manifest.Digest}}')"
[ -n "$DIGEST" ] || { echo "ERROR: could not resolve the digest of ${SHA_TAG}" >&2; exit 1; }

docker buildx imagetools create -t "${REPO}:${TAGS[0]}" -t "${REPO}:${TAGS[1]}" "${REPO}@${DIGEST}"
printf '%s\n' "${REPO}@${DIGEST}" > "${REPORT_DIR}/digest${SUF}.txt"
echo "==> Published: ${REPO}:${TAGS[0]} (+ :${TAGS[1]}, :${TAGS[2]})"
echo "==> Digest: ${DIGEST}"

# Mirror to a secondary registry when configured. Skipped silently if
# MIRROR_REGISTRY is unset; a failure does not fail the publish.
if [ -n "${MIRROR_REGISTRY:-}" ]; then
    MP="${MIRROR_REGISTRY}/${MIRROR_PREFIX:-$IMAGE_PREFIX}/${IMAGE}"
    echo "==> Mirroring to ${MP}:${TAGS[0]}"
    if docker buildx imagetools create -t "${MP}:${TAGS[0]}" -t "${MP}:${TAGS[1]}" -t "${MP}:${TAGS[2]}" "${REPO}@${DIGEST}"; then
        echo "==> Mirrored: ${MP}:${TAGS[0]}"
    else
        echo "WARNING: mirror push failed (not logged in to ${MIRROR_REGISTRY}?) — continuing"
    fi
fi
