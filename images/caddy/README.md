# Hardened Caddy

Wolfi-based hardened Caddy image, built with melange from source (the upstream tag
pinned by commit, Go dependencies with known vulnerabilities raised) and assembled
with apko. Pure-Go, static (CGO disabled).

## Details

| Property   | Value |
|------------|-------|
| Build      | melange (from source) |
| Version    | 2.11.9 |
| User       | caddy (UID 65532) |
| Shell      | none (distroless) |
| Image size | ~72 MB |

## Usage

The default config serves `/usr/share/caddy` over HTTP on port 8080:

```bash
docker run -d -p 8080:8080 ghcr.io/blackshieldpt/caddy:2.11.9
```

With your own Caddyfile and automatic HTTPS:

```bash
docker run -d -p 80:80 -p 443:443 -p 443:443/udp \
  -v "$PWD/Caddyfile:/etc/caddy/Caddyfile:ro" \
  -v caddy_data:/data \
  ghcr.io/blackshieldpt/caddy:2.11.9
```

Docker lets a non-root user bind ports 80 and 443. Where the runtime does not
(Kubernetes, by default), set `http_port` and `https_port` in the Caddyfile to high
ports and map 80 and 443 to them.

Reload after editing a mounted config:

```bash
docker exec CONTAINER caddy reload --config /etc/caddy/Caddyfile
```

## Volumes

- `/data`: certificates and private keys. Persist it, or every new container
  requests its certificates again and can hit the CA's rate limits. A bind mount
  must be writable by UID 65532.
- `/config`: the last loaded config (optional).

## Dev variant

`:latest-dev` is the same build plus a shell and curl + openssl:

```bash
docker run -it --entrypoint /bin/sh ghcr.io/blackshieldpt/caddy:latest-dev
```

## Notes

- Standard modules only. Plugins such as DNS providers are compiled in, so they
  need their own build.
- The admin API listens on `localhost:2019` inside the container. `caddy reload`
  needs it.
- No in-image `HEALTHCHECK`. Probe a URL your config serves.
