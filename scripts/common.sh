# Shared helpers for the per-image lifecycle scripts.
# Requires ROOT_DIR to be set and config.env already sourced by the caller.

# Target architecture, in apk terms (x86_64 or aarch64). One build handles one
# architecture; manifest.sh joins them into the published multi-arch tag.
ARCH="${ARCH:-x86_64}"
ARCHES="x86_64 aarch64"

# The same architecture in docker terms: names the per-arch tags and report dirs.
docker_arch() {
    case "$1" in
        x86_64)  printf amd64 ;;
        aarch64) printf arm64 ;;
        *) echo "ERROR: unsupported ARCH '$1' (x86_64 or aarch64)" >&2; return 1 ;;
    esac
}

# Committed lockfile for an image, relative to ROOT_DIR. x86_64 keeps the plain name.
lock_path() {  # <image> <variant-suffix> <arch>
    local a=""
    [ "$3" = x86_64 ] || a=".$3"
    printf 'images/%s/apko/%s%s%s.lock.json' "$1" "$1" "$2" "$a"
}

# Where the reports for $ARCH are: reports/<image>/<docker arch>/ where CI has
# gathered both builds to publish them, otherwise reports/<image>/.
arch_report_dir() {  # <image>
    local d="${ROOT_DIR}/reports/$1"
    if [ -d "$d/$(docker_arch "$ARCH")" ]; then d="$d/$(docker_arch "$ARCH")"; fi
    printf '%s' "$d"
}

_melange_scalar() {  # <melange.yaml> <2-space-indented key> -> scalar value
    grep -m1 "^  $2:" "$1" 2>/dev/null | sed -E "s/^  $2:[[:space:]]*//; s/^[\"']//; s/[\"']\$//" || true
}

# Effective version (and thus image tag) for an image. Single source of truth:
#   - images/<name>/melange.yaml package.version, when that melange builds the
#     upstream software (it declares an `update.github` block); otherwise
#   - VERSION_<name> in config.env (apk-native images and config-only packages).
#     VERSION_<name>=pkg:<package> means "whatever version of <package> the
#     lockfile resolved", so a relock that moves the package moves the tag with
#     it. The lockfile is the committed one, or for images that resolve fresh at
#     build (melange images, e.g. nats) the one build.sh wrote to reports/ —
#     so for those, every step after build reads what build actually resolved.
resolve_version() {
    local image="$1" v=""
    local mel="${ROOT_DIR}/images/${image}/melange.yaml"
    if [ -f "$mel" ] && grep -qE '^    identifier:' "$mel"; then
        v="$(_melange_scalar "$mel" version)"
    fi
    if [ -z "$v" ]; then
        local var="VERSION_${image//-/_}"
        v="${!var:-}"
    fi
    if [ "${v#pkg:}" != "$v" ]; then
        local pkg="${v#pkg:}" lock=""
        # The variant's own lock (callers set SUF): a dev variant without a
        # committed lock resolves fresh and may carry a newer package than prod.
        for lock in "${ROOT_DIR}/$(lock_path "$image" "${SUF:-}" "$ARCH")" \
                    "$(arch_report_dir "$image")/apko${SUF:-}.lock.json"; do
            [ -f "$lock" ] && break
        done
        [ -f "$lock" ] || { echo "ERROR: ${image} takes its version from ${pkg}, but there is no lockfile yet (build it first)" >&2; return 1; }
        v="$(jq -r --arg p "$pkg" '.contents.packages[] | select(.name == $p) | .version' "$lock" | head -1)"
        [ -n "$v" ] || { echo "ERROR: ${pkg} is not in ${lock#${ROOT_DIR}/}" >&2; return 1; }
        v="${v%-r[0-9]*}"
    fi
    if [ -z "$v" ]; then
        echo "ERROR: no version for '${image}' (set package.version in images/${image}/melange.yaml or VERSION_${image//-/_} in config.env)" >&2
        return 1
    fi
    printf '%s' "$v"
}

# "-dev" when variant is dev, empty otherwise.
variant_suffix() { [ "${1:-prod}" = dev ] && printf -- "-dev" || true; }

# Extra packages layered onto the prod image to form the -dev variant.
# Required minimum everywhere: shell (busybox), bash, apk-tools, wget.
# Plus category tooling (runtime = C toolchain; daemon = client/diag; server = HTTP/TLS).
dev_packages_for() {
    local base="busybox bash apk-tools wget"
    case "$1" in
        # python-sodium keeps pip out of its runtime image, so the dev variant is
        # where it lives — that is the stage apps install their dependencies in.
        python-sodium) echo "$base build-base git pkgconf glibc-dev py3.14-pip" ;;
        python315-sodium) echo "$base build-base git pkgconf glibc-dev py3.15-pip" ;;
        node24|node26|python|python315|go) echo "$base build-base git pkgconf glibc-dev" ;;
        nginx|nginx-acme|mailpit|caddy) echo "$base curl openssl" ;;
        *)             echo "$base curl jq" ;;
    esac
}

# Image-specific tools a dev variant must expose on PATH (asserted by tests).
dev_tools_for() {
    case "$1" in
        node24|node26|python|python-sodium|python315|python315-sodium|go) echo "gcc git" ;;
        nginx|mailpit|caddy) echo "curl openssl" ;;
        *)             echo "curl jq" ;;
    esac
}

# Emit a dev apko config = prod config + dev packages + a dev annotation.
# Prod stays the single source of truth; dev only adds.
compose_dev_apko() {
    local cfg="$1" pkgs="$2"
    awk -v pkgs="$pkgs" '
        { print }
        /^  packages:/ && !pdone { n=split(pkgs,a," "); for(i=1;i<=n;i++) print "    - " a[i]; pdone=1 }
        /^annotations:/ && !adone { print "  dev.blackshield.variant: \"dev\""; adone=1 }
    ' "$cfg"
}

# Write a SLSA v1.0 provenance predicate (for `cosign attest --type slsaprovenance1`).
# Captures the source commit, build tools, and the pinned upstream material digests.
write_provenance() {
    local image="$1" version="$2" variant="$3" apko_cfg="$4" melange_cfg="$5" arch="$6"
    local lockfile="${7:-}" started="${8:-}"
    local suffix; suffix="$(variant_suffix "$variant")"
    local report_dir="${ROOT_DIR}/reports/${image}"
    local out="${report_dir}/provenance${suffix}.json"
    mkdir -p "$report_dir"

    local commit remote now apkov melangev builder
    commit="$(git -C "$ROOT_DIR" rev-parse HEAD 2>/dev/null || echo unknown)"
    remote="$(git -C "$ROOT_DIR" config --get remote.origin.url 2>/dev/null || echo unknown)"
    now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    [ -n "$started" ] || started="$now"
    apkov="$(apko version 2>/dev/null | awk 'NR==1{print $NF}')"
    melangev="$(melange version 2>/dev/null | awk 'NR==1{print $NF}')"
    builder="${BUILDER_ID:-https://${REGISTRY}/${IMAGE_PREFIX}/builder}"

    # Upstream source digests declared in melange.yaml (the source we repackage),
    # minus those pinned for an architecture this build did not use.
    local a other=""
    for a in $ARCHES; do [ "$a" = "$arch" ] || other="${other:+$other|}_${a}:"; done
    local mats="[]"
    if [ -f "$melange_cfg" ]; then
        mats="$(grep -vE "$other" "$melange_cfg" | grep -oE '[0-9a-f]{64}' | sort -u | jq -R '{digest:{sha256:.}}' | jq -s '.')"
    fi

    # Exact resolved package set from the apko lockfile: each .apk pinned by its
    # immutable URL plus recorded version/checksum. Plus the lockfile itself,
    # digested (hex sha256), so the full input set is verifiable.
    local pkgs="[]" lockmat="[]"
    if [ -n "$lockfile" ] && [ -f "$lockfile" ]; then
        pkgs="$(jq -c '[.contents.packages[]? | {
            uri: .url,
            annotations: { version: .version, apkChecksum: .checksum, contentChecksum: (.data.checksum // "") }
        }]' "$lockfile" 2>/dev/null || echo '[]')"
        [ -n "$pkgs" ] || pkgs="[]"
        local locksha; locksha="$(sha256sum "$lockfile" 2>/dev/null | cut -d' ' -f1)"
        [ -n "$locksha" ] && lockmat="$(jq -nc --arg p "${lockfile#${ROOT_DIR}/}" --arg d "$locksha" \
            '[{ uri: ("file://" + $p), digest: { sha256: $d } }]')"
    fi

    jq -n \
        --arg image "$image" --arg version "$version" --arg variant "$variant" \
        --arg apko "$apko_cfg" \
        --arg melange "$([ -f "$melange_cfg" ] && echo "$melange_cfg" || echo "")" \
        --arg ref "${REGISTRY}/${IMAGE_PREFIX}/${image}" \
        --arg arch "$arch" --arg apkov "$apkov" --arg melangev "$melangev" \
        --arg commit "$commit" --arg remote "$remote" --arg now "$now" --arg started "$started" \
        --arg builder "$builder" \
        --argjson mats "$mats" --argjson pkgs "$pkgs" --argjson lockmat "$lockmat" '
    {
      buildDefinition: {
        buildType: "https://github.com/blackshieldpt/hardened-images/apko-melange@v1",
        externalParameters: {
          image: $image, version: $version, variant: $variant,
          apkoConfig: $apko, melangeConfig: $melange, imageRef: $ref
        },
        internalParameters: { arch: $arch, apkoVersion: $apkov, melangeVersion: $melangev },
        resolvedDependencies: ([
          { uri: ("git+" + $remote), digest: { gitCommit: $commit } }
        ] + $lockmat + $pkgs + $mats)
      },
      runDetails: {
        builder: { id: $builder, version: { apko: $apkov, melange: $melangev } },
        metadata: {
          invocationId: ($image + "-" + $version + $variant + "-" + $started),
          startedOn: $started,
          finishedOn: $now
        }
      }
    }' > "$out"
    echo "$out"
}
