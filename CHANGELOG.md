# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project aims to
follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html) once tagged.

## [Unreleased]

### Added
- `linux/arm64` builds of every image, for Apple Silicon Macs and arm64 servers.
  Tags are unchanged but now name a multi-arch image, so their digest is that of
  the index; each architecture's image is signed and attested too. A tag moves only
  when both architectures pass.

### Fixed
- `versitygw` 1.12.0: a `PutObjectRetention` with an empty `<Retention>` and
  `x-amz-bypass-governance-retention` removes a GOVERNANCE retention (posix
  backend), and a retention whose date has passed can be replaced or removed
  (vendored patch). A COMPLIANCE retention in force is still never removed.

### Security
- `openbao27` 2.7.3 -> 2.7.4: GHSA-6746-jjxj-w8mv (`allowed_parameters`,
  `denied_parameters` and policy paths bypassed through non-canonical forms),
  GHSA-xjrm-7q3h-qvj3 (a namespace key rotation could overwrite the root
  namespace's Shamir key), GHSA-w9fh-5cq3-gq56, GHSA-vpjc-grhc-rqh6,
  GHSA-g232-fw5f-824v and GHSA-cqgp-rm3g-rc9g. Requests are now canonicalized, so
  check policies that rely on trailing slashes.
- `mailpit` 1.35.1 -> 1.35.2: GHSA-g83v-5h2j-79m9 (unbounded media type length)
  and GHSA-hcqq-3p5j-gmg4 (unbounded work in HTML checks).
- `clickhouse` 26.8.77.10 -> 26.8.84.2 (26.8 LTS patch releases). The backports
  include access-control fixes (`RESTORE` from a location named in a backup's
  metadata, `MODIFY SAMPLE BY` without `SELECT` on the key's columns, row policy
  lookup by the resolved table name) and fixes for memory corruption in merges and
  for several crashes.
- `clickhouse` 26.8.67.13 -> 26.8.77.10 (26.8 LTS patch releases). The
  backports fix access-control bypasses (`additional_result_filter` applied
  with a `SQL SECURITY DEFINER` view's privileges, `ALTER`/`UPDATE`/`DELETE`/
  `TTL` reading columns without `SELECT`, other sessions' temporary tables
  reachable through `Overlay`/`Remote`/`Cluster` databases, `CREATE TABLE ...
  AS view(...)` analyzed with global rights, a filtered `AZURE` grant matching
  every account), secrets shown in `system.row_policies`, `system.tables`, the
  query log and `EXPLAIN`, use-after-frees (`direct` MySQL dictionaries,
  archive reads from object storage, `RESTORE ... ASYNC`, rewritten
  `CREATE`/`ALTER` queries), and stack-overflow crashes on deeply nested
  queries, dictionaries and output data. Read before upgrading:
  - A filtered `AZURE` source grant is matched against the blob's full URL
    (account URL, container, path). Rewrite `GRANT READ ON AZURE('data/.*')`
    as `AZURE('https://myaccount\.blob\.core\.windows\.net/mycontainer/data/.*')`.
  - A dictionary over a named collection that stores `table`, `query`, `db`,
    `schema` or `where` needs `SHOW NAMED COLLECTIONS SECRETS` to add SQL
    (`WHERE`, `QUERY`, `INVALIDATE_QUERY`, `UPDATE_FIELD`, an attribute
    `EXPRESSION`, or `SETTINGS` for the `clickhouse` source), checked at
    create, attach and restore; existing dictionaries keep loading. `RESTORE`
    into a `Replicated` database now checks the same.
  - ODBC dictionary queries need `AS` for aliases and may not have brackets,
    braces, non-ASCII whitespace or unreserved keywords such as `LIMIT` after
    an expression; existing dictionaries that do stop loading unless
    `dictionaries_external_source_queries_select_only` is disabled.
  - A local `ClickHouse` dictionary source's `SETTINGS` now obey its user's
    settings constraints; if that user may not change
    `additional_table_filters`, the dictionary fails to load.
  - `DROP COLUMN` and `RENAME COLUMN` fail with `ALTER_OF_COLUMN_IS_FORBIDDEN`
    on a column a row policy reads. Change or drop the policy first.
  - In a `Replicated` database an `ALTER` runs as the user on the replica that
    receives it, `MOVE PARTITION ... TO TABLE` or a combined
    `REPLACE PARTITION ... FROM` naming another database's table is refused,
    and partition values of `ALTER`, `DELETE` and `UPDATE` must be literals
    (also `ON CLUSTER` with `distributed_ddl_use_initial_user_and_roles`
    disabled).
  - `SHOW ROW POLICIES` and `system.row_policies` list only policies on
    objects the user has `SHOW ROW POLICIES` on. Keeper's `exists` checks the
    `Read` ACL. gRPC calls run on the connection threads (at most
    `max_connections`) and are cancelled if no `QueryInfo` arrives within
    `handshake_timeout_milliseconds`.
  - A SQL UDF stored under a built-in's name in another letter case (e.g.
    `UPPER`) is no longer used, and a table created `AS viewExplain(...)` can
    no longer be read; drop both.
  - A user given `GRANT ALL ON *.*` then `REVOKE SOURCES ON *.*` got `SOURCES`
    back at every restart. Repeat the `REVOKE` after upgrading.
  - Rolling back to 26.8.67.13: a `Backup` database created after the upgrade
    stores `backup_metadata_sha256` and will not load there.

## [0.14.0] - 2026-12-17

Minor release: `node24` is now built from source (Node 24.24.0) because Wolfi
stopped publishing `nodejs-24`, and its tag changes from `24` to `24.24.0`.
Also clickhouse 26.8.67.13, etcd 3.6.18 (RBAC bypass fix), mailpit 1.35.1, and
Go dependency fixes in etcd and redpanda's `rpk`. Read before upgrading:
`node24:24` no longer moves, and the clickhouse 26.8.66/26.8.67 patch releases
tighten several grant checks (see their entries).

### Security
- `node24` 24.22.3 -> 24.24.0. Fixes the 16 CVEs and 16 GHSAs that Wolfi's
  advisory data lists as fixed in `nodejs-24` 24.24.0-r0 (4 High, 11 Medium,
  1 Low, 16 unrated): CVE-2026-123873, CVE-2026-143884, CVE-2026-143936,
  CVE-2026-143937, CVE-2026-143938, CVE-2026-143940, CVE-2026-143941,
  CVE-2026-143942, CVE-2026-143943, CVE-2026-143947, CVE-2026-143948,
  CVE-2026-143949, CVE-2026-144275, CVE-2026-144276, CVE-2026-144277,
  CVE-2026-144283, GHSA-24gr-q5gw-wc82, GHSA-2vp3-pp86-9qww,
  GHSA-3479-wg9c-498m, GHSA-58ww-26mh-px25, GHSA-6jgv-42mc-h5qq,
  GHSA-89p5-9vjw-6269, GHSA-c2mc-f69h-26h2, GHSA-jj97-2fhq-h3wv,
  GHSA-mvm9-crjf-84fh, GHSA-prx2-6hv7-385f, GHSA-qxfg-8x37-gh54,
  GHSA-r4mx-ww4m-rpjq, GHSA-r88r-hhvc-ff4q, GHSA-rgf9-prhm-37v7,
  GHSA-vh47-9q8p-682x, GHSA-xx32-5xrf-97hj. Wolfi moved `nodejs-24` to its
  non-public enterprise repository on 2026-11-24, so the public package stays at
  24.22.3 for good; node24 is now built here from source with melange, as a
  port of Wolfi's last `nodejs-24` recipe (same configure flags and patches,
  linked against Wolfi's shared OpenSSL 4.0, ICU 79, libuv, c-ares, nghttp2,
  brotli and zlib). What that changes for you:
  - **The tag changes from `24` to `24.24.0`** (and `24.24.0-dev`). `:24` and
    `:24-dev` no longer move and stay on 24.22.3 with the advisories above, so
    pin the full version or use `:latest`.
  - Runtime behaviour is unchanged: the same OpenSSL 4.0, ICU 79.1, timezone
    data (2026f) and libuv, and Wolfi's `/etc/ssl/openssl.cnf` still applies
    with no `NODE_OPTIONS` needed (11 default TLS ciphers, MD4 available,
    RC4/DES/3DES/Blowfish refused). npm and node-gyp are still Wolfi's
    packages (npm 12.x).
  - Node's compiled-in root store (`--use-bundled-ca`, and the fallback used
    when the filesystem has no CA store at all) is regenerated from the
    current `ca-certificates-bundle`: 112 roots instead of 118.
  - Like the other images built from source, node24 no longer has a committed
    lockfile: its packages resolve fresh at each build, so a Wolfi update to
    OpenSSL, ICU, npm or glibc reaches it at the next weekly build, not through
    the daily relock.
  - The package keeps Wolfi's name, `nodejs-24` (version 24.24.0-r0, above
    Wolfi's last public 24.22.3-r2), so grype and trivy keep matching Wolfi's
    `nodejs-24` advisory data. Wolfi still publishes it (its 24.24.0-r0
    entries post-date the move), so a future Node 24 advisory shows in this
    image's scan as before, for as long as Wolfi keeps doing so; the scanners
    also apply Wolfi's not-affected assessments for `nodejs-24` to this build. `check-updates` tracks the
    `v24.` tags of nodejs/node and opens the bump as a PR (it moves the
    version and expected-commit); it no longer reports Wolfi's frozen
    `nodejs-24` as FROZEN or UNOBTAINABLE, since the image ships this build.
  - As in the other melange images, the dev variant lists `./packages` in
    `/etc/apk/repositories` (apk warns when it is missing, and reads a
    `packages/` directory in the working directory as a repository) and
    trusts the build's melange key. Do not `apk add nodejs-24` in the dev
    image: it drops the version pin and `apk upgrade -a` then downgrades to
    Wolfi's 24.22.3-r2.
- `clickhouse` 26.8.66.20 -> 26.8.67.13 (26.8 LTS patch release). Fixes server
  crashes (use-after-free in `joinGet` racing with `TRUNCATE`, a data race in
  `PARALLEL WITH`, an `ARRAY JOIN` termination, a shutdown crash with a `text`
  index), memory safety in the `DWARF` input format on async inserts, and rows
  silently lost by an unused `ARRAY JOIN` expression. Read before upgrading:
  - For a materialized view with `SQL SECURITY DEFINER`, the
    `engine_file_`/`s3_`/`azure_`/`hdfs_truncate_on_insert` settings for the
    write into its target now come from the definer's settings profile (server
    defaults for `SQL SECURITY NONE`); the inserter's own value is ignored. A
    pipeline that relied on `INSERT ... SETTINGS s3_truncate_on_insert=1` to
    replace the target now appends to it without error. Set it in the
    definer's profile instead.
  - `RENAME TABLE`, `EXCHANGE TABLES` and `RENAME DATABASE` are refused when a
    row policy restricts the user on a renamed table, unless the user may alter
    that table's row policies.
  - `ALTER TABLE ... MODIFY QUERY` with `ON CLUSTER` or in a `Replicated`
    database now checks access to the new query's tables on the server that
    receives it.
  - Upstream's `config.xml` adds
    `access_control_improvements.inherit_table_secrets_requires_grant` (default
    `false`, behaviour unchanged); `true` makes `CREATE TABLE ... AS` with
    secrets require the new `INHERIT TABLE SECRETS` privilege. 26.8.66.20 and
    older do not know that privilege, so revoke any grant of it before rolling
    back.
- `clickhouse` 26.8.61.11 -> 26.8.66.20 (26.8 LTS patch releases). The
  backports fix access-control bypasses, memory-safety bugs (type confusion in
  the Redis dictionary source and the BigQuery engine, unchecked
  MaterializedPostgreSQL message bounds, stack overflow on deep query trees),
  secrets written to the log (AWS SSO token, hidden named-collection values),
  and CSV ingestion of an empty unquoted value that overwrote the previous
  value. Read before upgrading:
  - Supplying a key that picks where a named collection sends its stored
    credentials (`url` for `url`/`s3`, `host`/`port` for `remote` and the
    external databases) now needs `SHOW NAMED COLLECTIONS SECRETS`, even when
    the collection does not store that key; an absolute `filename` is rejected.
    Grant the privilege or mark the key `OVERRIDABLE`.
  - A `bcrypt_password` containing a zero byte is now rejected. Users created
    with one still accept the part before it (or an empty password) and need a
    new password.
  - `Buffer` flushes now run as the user who inserted. If that user has lost
    `INSERT` on the destination by flush time, the buffered rows are dropped
    and an error is logged.
  - More grants are checked: `RESTORE` of a materialized view needs
    `SELECT, INSERT` on its `TO` table, `RESTORE` into a `table_readonly`
    MergeTree table fails, `CREATE TABLE ... AS` needs `SELECT` on the source,
    a `Replicated` database's `collection_name` needs `NAMED COLLECTION`, and a
    subquery over `system.one` counts against quotas.
  - `GRANT ... TO CURRENT_USER` fails when no user is in context, for example
    in a `startup_scripts` entry without `<user>`. Upstream's `config.xml` adds
    `throw_on_ambiguous_user_or_role_names` (default `false`).
  - With `max_memory_usage` set, the `max_bytes_ratio_before_external_*`
    thresholds are now taken against it, so GROUP BY, ORDER BY, JOIN, DISTINCT
    and IN can spill to disk where they did not before.
- `mailpit` 1.35.0 -> 1.35.1: GHSA-9m8h-fcwh-x67p (unbounded size of rewritten
  proxied stylesheets), plus upstream hardening. Changes clients can notice:
  - With SMTP auth from `MP_SMTP_AUTH` or `--smtp-auth-accept-any` and a TLS
    certificate where STARTTLS is optional, PLAIN and LOGIN are now offered only
    after STARTTLS. With `MP_SMTP_AUTH`, AUTH is required, so a client that does
    not STARTTLS can no longer send. Set `MP_SMTP_AUTH_ALLOW_INSECURE=true` to
    keep the old behaviour. A password file (`--smtp-auth-file`) already forced
    STARTTLS.
  - A login made before STARTTLS is forgotten; the client must authenticate again.
  - DATA ends only on `<CR><LF>.<CR><LF>`; a bare-LF terminator no longer does.
  - SMTP and POP3 each accept at most 100 concurrent connections from one address
    (IPv6 counted by /64); the limit is not configurable.
- `etcd`, `redpanda`: x/crypto v0.58.0 -> v0.60.0 and x/net -> v0.64.0 (etcd
  from v0.62.0, `rpk` from v0.61.0). This clears GO-2026-5932 (x/crypto),
  GO-2026-7051 and GO-2026-7052 (x/net) in both, and GO-2026-6860 (High)
  and GO-2026-6866 (Medium) in `rpk`. x/net v0.64.0 requires x/sys v0.50.0 and
  x/text v0.44.0, so those move in both; in `rpk`, x/term moves to v0.48.0 and
  x/sync to v0.25.0. CI's scan table showed only GO-2026-7051 in `rpk`: grype's
  image scan checks which Go functions each binary links and drops the others
  because their vulnerable functions are not linked. grype on the SBOM (which
  carries no symbols) and trivy's JSON report match by module version and list
  them all. `vex/KNOWN-UNFIXED.md`: the
  GO-2026-5932 row now covers only minio's `mc` (Wolfi's newest `mc` is built
  with x/crypto v0.57.0).
- `redpanda`: `rpk`'s klauspost/compress v1.18.7 -> v1.20.5. This fixes
  GHSA-fpmh-frq8-7rj8 / GO-2026-6865 (High: zstd panic on two-block frames) and
  an unadvised zstd preallocation sized by the frame header (fixed in 1.20.4),
  both in code `rpk` runs when it decodes zstd record batches, e.g.
  `rpk topic consume`.
- `redpanda`: `rpk`'s mcp-go v0.47.1 -> v1.6.0 (GO-2026-6911: `rpk cloud mcp
  proxy` followed redirects from the MCP server to any origin with the request
  body, and kept its Cloud bearer token for the same host or a subdomain, even
  over plain http; redirects are now same-origin only). mcp-go v1 also speaks
  MCP revision 2026-07-28: `rpk cloud mcp stdio` now answers `server/discover`
  as well as `initialize`, and `rpk cloud mcp proxy` probes the Cloud server
  with `server/discover` before falling back to `initialize`. Only a server
  that rejects the probe as an unknown method, or ignores it, gets the
  fallback; ignoring it delays the proxy's start by up to 5 s. A server that
  answers the probe without a revision rpk can use (or with an unsupported
  version error) makes the proxy exit. The proxy was not tested against
  Redpanda Cloud. Also otel/trace v1.44.0 -> v1.47.0 (GHSA-q7gw-24fr-5p69; its
  code runs only under an eBPF auto-instrumentation agent) and
  go-openapi/swag/yamlutils v0.25.5 -> v0.27.1 (GHSA-hwp8-w8pv-xq8f;
  `YAMLToJSON` is not linked), which clears those scan rows. These move otel
  and otel/metric to v1.47.0 (and add otel/log), swag conv/jsonutils/typeutils
  to v0.27.1 (and add swag/pools), go-logr/logr to v1.4.4 and
  go.yaml.in/yaml/v3 to v3.0.5.
- `etcd` 3.6.17 -> 3.6.18. Fixes an RBAC bypass: a non-nil, zero-length
  `range_end` was treated as an open-ended range, so a user authorized for a
  single key could read (`Range`, `Txn` compares) or delete (`DeleteRange`) the
  keys after it with a hand-built request. Upstream now ships
  gorilla/websocket v1.5.4-0.20240701034025 and otel/sdk v1.47.0, which clears
  GHSA-q7gw-24fr-5p69 (GO-2026-6974) and GO-2026-6975 from the image. This
  image's websocket v1.5.3 and otel/sdk v1.45.0 pins were dropped (they would
  have downgraded both), as were the x/net and x/crypto pins upstream now
  matches; grpc stays pinned at v1.84.0. Other upstream changes: peer
  (rafthttp) read/write timeouts, `--raft-read-timeout` and
  `--raft-write-timeout` (default 5 s), are now actually applied, so slow peer
  links get deadlines they did not have before; lease keepalives fail fast on a
  lost leader; defrag fsyncs the data directory; bbolt v1.4.4.

## [0.13.0] - 2026-12-11

Minor release: new `postgresql19` image; JDK and nginx rebuilds with security
fixes; openbao 2.6.6, openbao27 2.7.3, mailpit 1.35.0, versitygw 1.12.0,
etcd 3.6.17 and valkey 9.2. Read before upgrading: clickhouse moves to the 26.8
LTS line (26.8.61.11), and manticore 32.1.3 cannot replicate with older nodes.

### Added
- **`postgresql19`: PostgreSQL 19** (Wolfi `postgresql-19`), alongside
  `postgresql` (18). A separate image rather than a bump because a data
  directory initialised by one major version cannot be started by another:
  moving a volume from 18 needs `pg_upgrade` or a dump and restore. Its
  entrypoint package is `postgresql19-entrypoint` so the two cannot collide in
  `./packages`. `postgresql` is now marked `# pinned-line` in `config.env`, so
  the update check reports it as pinned to 18 rather than behind 19.

### Security
- `kafka`, `kafka44`, `zookeeper`: rebuilt on Wolfi `openjdk-17` 17.0.21.1-r1,
  which fixes CVE-2026-114938 (Java4Shell, CVSS 4.0 9.2, x86-64 AVX-512 VBMI hosts).
- `nginx`, `nginx-acme`: rebuilt on Wolfi `nginx-mainline` 1.31.9-r0, which fixes
  CVE-2026-123633 and CVE-2026-123007 (HTTP/2), CVE-2026-121810 (HTTP/3) and
  CVE-2026-125283 (try_files + alias).
- `openbao` 2.6.5 -> 2.6.6 and `openbao27` 2.7.2 -> 2.7.3: GHSA-fgmw-h9wp-wc7g
  (entity and group aliases of newly created auth mounts are now case-sensitive
  by default) and GHSA-h8fh-pmch-cjww (request forwarding from standbys). The
  x/crypto and x/net pins sat below what upstream now ships, so `go get`
  downgraded them, dragged `openbao-template` back to v1.0.0 and broke the build;
  they are raised to upstream's. In `openbao`, otel/sdk moves to v1.47.0 for the
  same reason: 2.6.5 already shipped it and the old pin downgraded it.
  go-jose/v4 is pinned to v4.1.6 in both (GHSA-mgcc-cww5-fp2q, High); go-jose/v3
  carries the same finding with no fixed version.
- `mailpit` 1.33.0 -> 1.34.0: GHSA-v887-64wg-qqc9 (SMTP crash on a crafted message).
- `clickhouse` 26.7.37.6 -> 26.8.51.4, moving to the 26.8 LTS line because 26.7 is
  no longer supported upstream. Review the 26.8 backward-incompatible changes
  before upgrading; among them, `include_from` no longer defaults to
  `/etc/metrika.xml`, `max_insert_threads` defaults to `auto`, and the `library`
  dictionary source is gone.

### Changed
- `valkey` 9.1 -> 9.2 (Wolfi `valkey-9.2`).
- `manticore` 29.9.0 -> 32.1.3. **Replication is incompatible with older versions:
  upgrade every cluster node together.** searchd now refuses to start on an empty
  `manticore.json`.
- `etcd` 3.6.16 -> 3.6.17; the x/net pin moves to v0.62.0 to match upstream.
- `versitygw` 1.10.0 -> 1.11.0. Upstream ships x/net v0.62.0, so the override is
  dropped.
- `nginx-acme`: lego 5.5.2 -> 5.8.2; the grpc and x/net floors move to v1.85.0 and
  v0.63.0 to match.
- `clickhouse` 26.8.51.4 -> 26.8.61.11 (26.8 LTS patch release).
- `mailpit` 1.34.0 -> 1.35.0.
- `versitygw` 1.11.0 -> 1.12.0.
- `openbao`: CVE-2026-104088 (GHSA-rh46-vc3j-w2w3, fixed in 2.6.2) is waived in
  `images/openbao/vex.openvex.json`. Trivy reports it only because the 2.6 binary
  carries a v0.0.0 pseudo-version.

## [0.12.1] - 2026-11-06

Patch release. `nats` publishes again: Wolfi moved `nats-server` to a versioned
package on 11-05 and every nats build since failed, so its tags were frozen at the
11-04 build. Four floating tags move within the lines they already track:
`mailpit`, `openbao`, `openbao27` and `zookeeper`.

### Changed
- `mailpit` 1.32.0 -> 1.33.0.
- `openbao` 2.6.4 -> 2.6.5.
- `openbao27` 2.7.1 -> 2.7.2.
- `zookeeper` 3.9.6 -> 3.9.7. Upstream now pins netty 4.1.138.Final, so the netty
  override, the jar assertions and the smoke test move to 4.1.138.Final with it.
- `vex/KNOWN-UNFIXED.md`: python rows refreshed. CVE-2026-87910 (python 3.14) and
  CVE-2025-15367, CVE-2026-12345 (python 3.15) no longer appear; CVE-2026-103995
  (Low, fixed upstream only in 3.16) is added to both.

### Fixed
- `nats` installs Wolfi's `nats-server-2.15` package. Wolfi moved the server to
  that versioned stream, so the resolved lock no longer listed `nats-server` and
  the build stopped before tagging. The image tag still follows the package
  version (2.15.2).

## [0.12.0] - 2026-10-23

Minor release: one new image, `kafka44` (Apache Kafka 4.4), next to `kafka`, which
is now pinned to the 4.3 line and moves to 4.3.2. Pinning it exposed that the old
tag filter had been hiding 4.3.2 behind 4.4.0. Moving a volume from `kafka` to
`kafka44` is one-way; read the `kafka44` entry before switching. Patch or minor
releases within their tracked lines for `clickhouse`, `etcd`, `mailpit` and
`versitygw`.

### Added
- **`kafka44`: Apache Kafka 4.4** (4.4.0), alongside `kafka` (4.3). A separate
  image rather than a bump because 4.4 storage directories are not
  forward-compatible: a directory formatted by 4.4 cannot be opened by a 4.3
  broker, and the entrypoint formats storage on first boot, so moving a volume
  to `kafka44` is one-way. 4.4.0 already ships the jackson, log4j2 and jline
  versions `kafka` patched in up to 4.3.1; the one remaining swap is lz4-java
  1.11.2 -> 1.11.4 (GHSA-mcr4-qmvw-px4g High, plus a Medium and a Low). Connect
  is removed as in `kafka`.

### Changed
- `kafka` 4.3.1 -> 4.3.2, now pinned to the 4.3 line (`tag-filter: "4.3."`). The
  old `"4."` filter reported 4.4.0 as the latest, which hid 4.3.2. 4.3.2 ships
  every jar this image used to replace at the fixed version or newer (jackson
  2.21.7, log4j2 2.25.5, lz4-java 1.11.4, jline 3.30.15 split into modules
  without builtins/telnet), so the jar-swap step and its build and smoke-test
  assertions are removed. Connect is still dropped.
- `etcd` 3.6.15 -> 3.6.16. Upstream still ships grpc v1.83.2 and now gorilla/websocket
  v1.5.3 and x/net v0.61.0 itself; the lockstep floor pins are unchanged.
- `mailpit` 1.31.6 -> 1.32.0. Upstream's `go.mod` is unchanged (x/crypto v0.58.0,
  x/net v0.61.0, x/text v0.43.0, x/image v0.47.0); still no overrides needed.
- `versitygw` 1.9.0 -> 1.10.0. Upstream now carries x/net v0.61.0, x/crypto
  v0.58.0 and x/text v0.43.0 itself, so the x/net v0.61.0 override no longer moves
  anything; it stays for now.
- `clickhouse` 26.7.34.3 -> 26.7.37.6, a patch release within the 26.7 line.
  `config.xml` and `users.xml` are byte-identical to 26.7.34.3; only the tarball
  sha256 moves.

## [0.11.0] - 2026-10-23

Minor release, and the first to drop an image: `node` (Node.js 22) is gone,
because Wolfi never shipped the fix for the October 2026 Node.js security
release (`CVE-2026-111497`, a Brotli decoder out-of-bounds write that can lead
to RCE, plus nine others). `node24` and `node26` already carry the fixed
24.22.1 and 26.12.1 through the daily relock. `mailpit` and `versitygw` move up
a release within the lines they already track.

### Removed
- `node` (Node.js 22, Wolfi `nodejs-22`). The package had not been rebuilt in 77
  days and is still on 22.23.2, so it cannot pick up the 22.23.4 fixes for the
  October 2026 Node.js security release (published 2026-10-21). Use `node24` or
  `node26`; the already-published `ghcr.io/blackshieldpt/node` tags get no
  further rebuilds.

### Changed
- `mailpit` 1.31.5 -> 1.31.6. Upstream's `go.mod` is unchanged (x/crypto v0.58.0,
  x/net v0.61.0, x/text v0.43.0, x/image v0.47.0); still no overrides needed.
- `versitygw` 1.8.0 -> 1.9.0. Upstream moves to Go 1.26, amqp091-go v1.15.0 and
  x/net v0.60.0, which already clears `GO-2026-6612`. The x/net v0.61.0 override
  stays, keeping x/crypto at v0.58.0 and x/text at v0.43.0 in line with the other
  Go images.

## [0.10.2] - 2026-10-19

Patch release. One floating tag moves, a patch release within the line it already
tracks: `clickhouse` 26.7.27.3 -> 26.7.34.3. The mailpit build no longer depends
on the GitHub API, and the build-failure issue now closes itself.

### Changed
- `clickhouse` 26.7.27.3 -> 26.7.34.3, a patch release within the 26.7 line.
  `users.xml` is unchanged; upstream `config.xml` gains comments and
  `readonly_restricts_set_role` at its default (`false`), so the tarball and
  `config.xml` sha256 move.
- `build.yml`: per-run SBOM artifacts are kept for 7 days instead of the 90-day
  default, which had filled the organisation's artifact storage quota. Published
  images still carry their SBOM as a signed attestation in GHCR.

### Fixed
- mailpit build no longer depends on the GitHub API: the smoke step runs
  `mailpit version --no-release-check`. Without it the binary asks GitHub for
  the latest release and exits 1 when refused, which failed a main build on a 403.
- `build.yml`: the "build: main is failing" issue now closes itself on the next
  green main build.

## [0.10.1] - 2026-10-12

Security release, and the reason six images publish again. `GO-2026-6612`
(Critical, a double flow-control refund on HTTP/2 server streams in
`golang.org/x/net/http2`) entered the scanner databases on 10-10, and every main
build since has failed the scan gate for etcd, nginx-acme, openbao, openbao27,
redpanda and versitygw — so their tags were frozen at the 10-09 build, 0.10.0
included. No version tag moves; the six images are rebuilt with the fix.

### Fixed
- **`golang.org/x/net` -> v0.61.0 in etcd, nginx-acme (lego), openbao, openbao27,
  redpanda (`rpk`) and versitygw**, clearing `GO-2026-6612` (fixed in 0.60.0).
  They carried v0.58.0, v0.59.0 or, in `rpk`, v0.55.0. x/net v0.61.0 requires
  x/crypto v0.58.0 and x/text v0.43.0, so openbao's x/crypto floor moves
  v0.56.0 -> v0.58.0 and redpanda's x/crypto and x/text floors move with it.
  versitygw gains its first dependency override. The Go standard library carries
  the same bug and is already fixed in the toolchain Wolfi ships. mailpit was
  not affected once 0.10.0 moved it to 1.31.5, which ships x/net v0.61.0.
- `vex/KNOWN-UNFIXED.md`: `GO-2026-5932` (unrated, no fixed version named) is now
  recorded against x/crypto v0.58.0, the newest release, in all seven Go images.

## [0.10.0] - 2026-10-12

Minor rather than patch: two new images, `python315` and `python315-sodium`
(Python 3.15). Two floating tags move, both patch releases within the line they
already track: `clickhouse` 26.7.19.5 -> 26.7.27.3 and `mailpit` 1.31.3 -> 1.31.5.
`python` and `python-sodium` stay on 3.14 and are now pinned there.

### Added
- **`python315` and `python315-sodium`: Python 3.15** (Wolfi `python-3.15`), alongside
  `python` and `python-sodium`, which stay on 3.14. Same contract as their 3.14
  counterparts: `python315-sodium` keeps pip out of the runtime image and ships it
  (`py3.15-pip`) in the `-dev` variant. Both pass the scan gate; `python-3.15`
  carries two Mediums with no fix published in Wolfi (`CVE-2025-15367`,
  `CVE-2026-12345`), recorded in `vex/KNOWN-UNFIXED.md`.

### Changed
- `clickhouse` 26.7.19.5 -> 26.7.27.3, a patch release within the 26.7 line. The
  upstream `config.xml` and `users.xml` are unchanged, so only the tarball sha256
  moves.
- `mailpit` 1.31.3 -> 1.31.5. Upstream's `go.mod` moves x/crypto to v0.58.0, x/net
  to v0.61.0, x/text to v0.43.0 and x/image to v0.47.0; still no overrides needed.
- **`python` and `python-sodium` are now pinned to the 3.14 line** (`# pinned-line`
  in `config.env`), as `node` is to 22. The update check reported both as behind
  once Wolfi published `python-3.15`, and would have opened a PR moving them; 3.15
  is `python315` instead.

## [0.9.0] - 2026-10-03

Minor rather than patch: two new images, `openbao27` (OpenBao 2.7 on raft) and
`node26`. No existing tag moves except `openbao` 2.6.2 -> 2.6.4, a patch release
within the line it already tracks. Trivy now inspects the jars and Go binaries it
used to skip, which adds no Critical to any image.

### Added
- **`openbao27`: OpenBao 2.7.1 with raft storage.** A separate image rather than a
  bump of `openbao`, because 2.7 removed the `file` storage backend that image's
  config uses: moving a deployment means migrating its data, which is the
  operator's decision. Its README has a migration procedure tested end to end
  (2.6 file -> 2.7 raft with 2.7's own `operator migrate`, unsealing with the
  original keys). `openbao` stays on the 2.6 line, and its update check now
  watches `v2.6.` only.
- **`node26`: Node.js 26** (Wolfi `nodejs-26`), alongside `node` (22) and `node24`.

### Fixed
- **Trivy now actually scans the jars and Go binaries.** Its default "precise"
  mode skips every file an apk owns, and in these images that is everything that
  matters — our melange packages carry the jars and binaries — so trivy reported
  zero language packages in every image and only grype was gating them.
  `scan.sh` now passes `--detection-priority comprehensive`. Across all images
  this surfaces no Critical, so the gate is unchanged; the new Highs are recorded
  in `vex/KNOWN-UNFIXED.md` (pip's vendored urllib3/msgpack/setuptools, redpanda's
  `docker/docker` under its CVE ids) or fixed below.
- **`openbao` 2.6.2 -> 2.6.4**, two upstream security releases (2.6.3 on 09-23,
  2.6.4 on 10-01) fixing about 14 GHSAs, among them cross-namespace policy-cache
  traversal, plugin catalog writes outside the root namespace, and approle
  secret-ids usable after expiry. No scanner saw them: the advisories are not in
  the databases yet, and the update check compared against 2.7. The cel-go floor
  moves v0.29.0 -> v0.31.0, which 2.6.4 ships; left alone it would have downgraded.
- **`openbao`: x/crypto v0.54.0 -> v0.56.0** (CVE-2026-56854, High), seen only by
  trivy. Five more trivy Highs against openbao itself are false positives — the 2.6
  module path cannot carry a v2 version, so the binary records a v0.0.0
  pseudo-version — and are waived in `images/openbao/vex.openvex.json`.
  `vex/README.md` now documents that trivy needs the package purl as a product.
- `kafka`: jar downloads fall back to Google's Maven Central mirror when Maven
  Central refuses a runner (a 403 failed the 0.8.0 build once); the sha256 pins
  are unchanged. Its smoke test now also asserts `log4j-api-2.25.5`; it still
  checks a representative subset of the replaced jars, while the build asserts
  the full set.
- **`minio` and `nats` tags can no longer drift from their contents.** Both install
  an unversioned Wolfi package that the relock moves, while their tag was typed by
  hand into `config.env`, so `nats:2.14.1` shipped 2.15.0 until 0.8.0 corrected it.
  `VERSION_<name>=pkg:<package>` now tags the image with the version its lockfile
  resolved: minio's committed lock, or for nats (a melange image that resolves
  fresh) the lock `build.sh` writes, which is why `build.sh` now computes the tag
  after resolving the lockfile rather than before.

## [0.8.0] - 2026-10-03

Security release. Minor rather than patch because consumers pinning a floating
`:<version>` tag must change it. Five images move:

| image | old tag | new tag |
|-------|---------|---------|
| `clickhouse` | `26.7.14.3` | `26.7.19.5` |
| `etcd` | `3.6.14` | `3.6.15` |
| `mailpit` | `1.31.2` | `1.31.3` |
| `minio` | `0.20260717.120751` | `0.20260922.192518` |
| `nats` | `2.14.1` | `2.15.0` |

Immutable `:<version>-<commit>` pins and digests are unaffected.

### Fixed
- **`redpanda` builds again.** Redpanda shut `dl.redpanda.com` down on 2026-09-28,
  and every build of `main` since has failed on the deb download (HTTP 400,
  `TOKEN_NOT_ACTIVE`), so the image has not published since. It now fetches from
  `linux.pkg.redpanda.com`; the deb is byte-identical (same sha256).
- **`kafka`: 6 High + 10 Medium -> 0 High.** jackson 2.21.5 -> 2.21.7 (all 9 jars)
  and jline 3.30.14 -> 3.30.17 clear GHSA-7hhh-6rmp-j9qf, GHSA-p6pp-m3f8-5c89,
  GHSA-cxp5-3px4-pw24, GHSA-q4xh-88c3-wmh7, GHSA-wv8q-qhhj-9h54 and
  GHSA-r2xf-8xr9-62gw (High), plus four Mediums.
- **`zookeeper`: 5 High + 8 Medium -> 0 High.** jackson 2.22.2 -> 2.22.3 and a new
  jline override 3.30.14 -> 3.30.17 clear the same Highs except GHSA-q4xh-88c3-wmh7
  (already fixed in 2.22.2), plus two Mediums.

### Changed
- `clickhouse` 26.7.14.3 -> 26.7.19.5, `etcd` 3.6.14 -> 3.6.15, `mailpit` 1.31.2 ->
  1.31.3, and lego in `nginx-acme` 5.3.1 -> 5.5.2.
- `nats` and `minio` tags now match what they ship. The daily relock had moved the
  packages while `VERSION_*` stayed put: `nats:2.14.1` carried nats-server 2.15.0,
  and `minio:0.20260717.120751` carried 0.20260922.192518.
- `vex/KNOWN-UNFIXED.md` refreshed. The glibc High (CVE-2026-19499) that 0.7.0 left
  in every image is gone from the scanner data, as is the grpc GHSA-2v4p-qf9q-27wj
  (fixed in 1.83.2). What remains with no published fix is glibc, python-3.14 and
  alsa-lib Mediums, plus redpanda's `docker/docker` High.

## [0.7.0] - 2026-09-21

`kafka` leaves Wolfi's frozen package, which clears the last findings in this repo
that had an available fix. Minor rather than patch: the image drops Kafka Connect
and its tag moves 4.3 -> 4.3.1.

### Fixed
- **`report-failure` could not file its issue.** The job checks nothing out — it
  needs nothing from the repo — so `gh issue` had no git remote to infer from and
  exited with `fatal: not a git repository`. It now passes `--repo` explicitly on
  every call. Caught the first time a build actually failed, which is the only way
  this job runs at all.

### Changed
- **`kafka` no longer comes from Wolfi's frozen package: 7 High + 14 Medium -> 1
  High + 2 Medium**, the three being the unfixable glibc findings every image
  carries. `kafka-4.3` stopped being rebuilt on 2026-06-02 at `4.3.0-r1`, and the
  whole Kafka/ZooKeeper family in public Wolfi stops on that date.

  Every finding was a **bundled jar**, none in Kafka's own code — so building from
  source would have reproduced all of them: upstream's `dependencies.gradle` pins
  jackson 2.21.2, jetty 12.0.34 and jline 3.30.4 at 4.3.0 *and* 4.3.1. The image
  therefore repackages Apache's binary distribution (sha256 pinned, cross-checked
  against the SHA-512 Apache publishes) and changes the jars:

  - **Connect removed** — 25 jars (`connect-*`, `jetty-*`, `jersey-*`,
    `swagger-annotations`) and the dead `connect-*.sh` launchers with them. This
    is a broker image; its entrypoint starts `kafka-server-start.sh` and nothing
    else. Clears all three jetty findings outright. **Behaviour change**: the
    image can no longer start Connect, where before it would have started and been
    useless.
  - **15 jars replaced**, each sha256-pinned: jackson 2.21.2 -> 2.21.5 (9 jars),
    jline 3.30.4 -> 3.30.14, log4j2 2.25.4 -> 2.25.5 (4 jars), lz4-java
    1.10.2 -> 1.11.1. `jackson-annotations` stays at 2.21 — it tracks the minor
    line only, publishes no patch releases, and carries no findings.

  Each swap names the version it replaces and fails the build if upstream has
  moved on, so a Kafka bump cannot silently turn a replacement into a downgrade —
  the one failure mode a patched-jar image cannot detect by scanning, since the
  scan would simply look clean. The Connect removal asserts jars matched before
  and none survive after. `test.sh` re-asserts the patched set against the running
  image and round-trips an lz4-compressed record, since creating a topic is
  metadata only and never touches the swapped jars.
- **`kafka` was also a patch release behind without anything noticing.** Its pin
  named the Wolfi *line* (`4.3`), so upstream's 4.3.1 never registered as drift
  and the image sat on 4.3.0. The version now lives in
  `images/kafka/melange.yaml`, which puts it in `check-updates`' from-source
  table, where 4.3.1 would have been caught the day it shipped.

## [0.6.1] - 2026-09-21

Follow-up to v0.6.0, from what publishing it exposed: five images were published
unsigned by a transient OIDC failure, and the bump PR that would have fixed
zookeeper had been sitting unbuilt all along. No image contents change except
etcd's.

### Added
- **`check-updates` now reports stale Go floor pins.** Several images carry
  `go get mod@vX.Y.Z` overrides because that version fixed a CVE, and nothing
  checked them — so they rot exactly like a version pin. `grpc` v1.82.1 was pinned
  as the fix for one advisory and by the time anyone looked it carried two more,
  in four images at once. Reported as INFO, never as drift: these are floors, not
  targets, so it opens no bump PR and does not change the exit code. "Newer
  exists" is not a reason to move a floor; the scan is.
- **`vex/KNOWN-UNFIXED.md`**, a dated register of findings no bump can clear
  (glibc `CVE-2026-19499`, grpc `GHSA-2v4p-qf9q-27wj`, docker/docker
  `GO-2026-4887`). It waives nothing and suppresses nothing — an OpenVEX
  statement would have to claim the product is not affected, which is false. It
  exists so the same three are not re-investigated on every scan read.
- **A failing build on `main` now opens an issue naming the images.** A red X on a
  scheduled run reads as "CI is broken" and gets ignored — but the scan gate runs
  *before* the push, so a failing job means that image **stopped publishing** and
  its tags are frozen at the last good build. `versitygw` and `zookeeper` sat like
  that for three days in plain sight. The `report-failure` job posts the failing
  job names and the run URL, and comments on the same issue on later failures
  rather than opening one per run.

### Fixed
- **Bump PRs never ran their checks.** `check-updates` opens them with
  `GITHUB_TOKEN`, and GitHub does not start workflow runs for events raised by its
  own token — the run is created and parks at `action_required` forever. Four bump
  PRs reached this repo unverified that way, including a `zookeeper` 3.9.6 bump
  that would have failed its own build. The PR body blamed a missing deploy key,
  which was never the cause and cannot be: the PR event is the problem, not the
  push. `build` now also triggers on `auto-update/**`, which *is* pushed with the
  deploy key and does trigger, so every bump branch gets a real build, smoke test
  and scan; the PR body links to that run.
- **Publishing is now gated on `main`, not on "not a pull request".** Those were
  the same thing until `auto-update/**` could trigger the workflow. They are not
  any more, and leaving it would have published images built from unreviewed bump
  branches. One `PUBLISH` expression now gates all nine push/sign/attest steps.
- **etcd's remaining fixable findings are gone.** `gorilla/websocket` v1.4.2
  (GHSA-w67g-5rqw-f597, Medium) and the three otel modules (GHSA-8wmf-6v46-5gfg,
  Low) join the existing lockstep bump — otel's modules are version-locked to each
  other, so `sdk` and both `otlptrace` modules move together. etcd now reports
  only the unfixable grpc advisory.
- **A flaky OIDC token endpoint could leave an image published but unsigned.**
  `scripts/sign.sh` called `cosign sign`/`attest` once each, and the signing step
  runs *after* the push — so when GitHub's ambient OIDC endpoint answered with
  something that was not JSON (`fetching ambient OIDC credentials: invalid
  character 'u' looking for beginning of value`), the job failed with the image
  already in the registry and no signature on it. That is precisely the state the
  signature exists to rule out. It hit 5 of 42 jobs on the v0.6.0 build; a plain
  re-run signed all five. The cosign calls now retry 3 times with backoff, like
  the curl and apt calls elsewhere in the repo.

## [0.6.0] - 2026-09-21

Every image that pins an upstream version is back on its current release, and no
image carries a Critical. `versitygw` and `zookeeper` had been failing the scan
gate — and therefore not publishing at all — for at least three days.

### Fixed
- **`versitygw` and `zookeeper` were blocking the daily build, and had been since
  at least 2026-09-18.** The scan gate failed on Criticals neither image could
  clear without an upstream bump, and because the gate runs before the push, those
  two images stopped publishing entirely while the other 19 kept going. The red X
  on `build` read as "CI is broken", not as "two images are frozen on CVEs", so
  nothing chased it. Both are fixed by the version bumps below.
- **`make scan` scanned whatever the local docker daemon happened to hold.** The
  scanners got a bare image reference, so a locally built copy of the same tag
  shadowed the registry — a July build of `python-sodium` scanned as 4 Criticals
  that the published image does not have. The source is now explicit:
  `SCAN_SOURCE=docker` (default, the image `make build` just loaded) or
  `SCAN_SOURCE=registry` to audit what is actually published. CI was never
  affected — it scans what it just built, which is what the gate is for.

### Changed
- **Every from-source/repackaged image is back on its current upstream**, and the
  Criticals went with it:

  | Image | Was | Now | Effect |
  |---|---|---|---|
  | `versitygw` | 1.7.0 | **1.8.0** | 3 Critical + 7 High -> 0. All ten were `amqp091-go` v1.12.0; 1.8.0 pins v1.14.0 |
  | `zookeeper` | 3.9.5 | **3.9.6** | 1 Critical + 4 High -> 1 High (unfixed glibc). netty 4.1.137.Final clears GHSA-c4c3-7fpv-j4q5 |
  | `manticore` | 28.4.4 | **29.9.0** | 4 Critical + 18 High -> 1 High (unfixed glibc) |
  | `clickhouse` | 26.7.1.1315 | **26.7.14.3** | down to the unfixed glibc findings |
  | `redpanda` | 26.1.14 | **26.2.2** | 6 High -> 3 High (grpc, docker/docker, glibc — none with a reachable fix) |
  | `mailpit` | 1.31.0 | **1.31.2** | clean, stays clean |

- **`zookeeper` no longer carries a VEX waiver.** 3.9.6 pins jline 3.30.14, which
  fixes CVE-2026-56740 and CVE-2026-56741 — the two Telnet advisories
  `images/zookeeper/vex.openvex.json` waived on 3.25.1. The file is deleted; the
  repo's only remaining exceptions are the global ones in `vex/`.
- **Go dependency floor pins raised where they had gone stale.** `grpc` v1.82.1 was
  clean when it was pinned and is not any more (GHSA-2v4p-qf9q-27wj,
  GHSA-vp52-pcj8-j9qc, both High); `openbao`, `nginx-acme` and `redpanda` now pin
  v1.84.0, and `openbao` adds `moby/go-archive` v0.3.0 and `otel/sdk` v1.45.0.
  `etcd` gained a bump step it deliberately did not have — applied to all three
  modules in lockstep so the `replace` directives stay consistent.
  GHSA-2v4p-qf9q-27wj survives everywhere: it has no released fix yet, only a
  1.85.0-dev commit. In `redpanda` the whole floor set had to move together —
  grpc v1.84.0 requires x/net >= v0.57.0, so bumping grpc alone failed the build.

  Every image above was rebuilt, smoke-tested and rescanned locally. **No image
  carries a Critical.** What is left is: `CVE-2026-19499` in glibc (no fix
  published), `GHSA-2v4p-qf9q-27wj` in grpc (no released fix), and
  `GO-2026-4887` in `docker/docker`, which `redpanda` links for `rpk container`
  and cannot reach — the advisory points at a v29 module path that does not
  exist.

## [0.5.0] - 2026-08-28

A new image rather than a bump, so minor. Nothing existing changes tag.

### Added
- **`static` — the minimal runtime base.** `wolfi-baselayout` and
  `ca-certificates-bundle`, nonroot 65532, `/app` pre-created and owned by it,
  no entrypoint: **215 kB**, two packages. It is not runnable on its own and is
  not meant to be — it is the `FROM` line under a statically linked binary.

  It fills a real gap. The smallest base published here was `go`, at 189 MB,
  because it carries the Go toolchain — so every service built on a
  `CGO_ENABLED=0` binary was shipping a compiler it never invokes to every
  production node. Measured on a LogShield manager image: **239 MB -> 50 MB**,
  and the base's package count drops from 23 to 2. Both scan clean today; the
  durable win is 21 fewer packages generating future advisories to triage.

  `static:1-dev` exists as usual (busybox, bash, `apk`, `curl`, `wget`, `jq`)
  for debugging a static-based image, since the prod variant has no shell to
  `docker exec` into.

  Its `test.sh` cannot `docker run` or `docker exec` an image with no entrypoint
  and no shell, so it exports the container rootfs and reads the tar listing from
  the host, then compiles a `CGO_ENABLED=0` Go binary, builds a throwaway image
  `FROM` it, and asserts the binary runs as UID 65532 and loads the system cert
  pool — the property the image exists to provide.

### Fixed
- **`assert_contains` reported passing assertions as failures on long output.**
  `scripts/test-lib.sh` sets `pipefail`, and the helper was
  `printf '%s' "$haystack" | grep -qE "$pattern"`. `grep -q` exits at the first
  match, which SIGPIPEs `printf`, so the pipeline returned non-zero *because the
  pattern matched*. It is invisible on short output — the writer finishes before
  grep exits — and fires once the haystack is long enough, which is why no
  existing image test tripped it. Found while writing `static`'s test, where the
  identical construct over a ~990-line rootfs listing reported the image's own CA
  bundle, `/etc/passwd` and busybox as absent. Both now match from a here-string,
  which is not a pipeline.
- **`go` was documented as shipping `/bin/bash`; it does not.** The README's
  shell-exception list still described `go-1.26`, where bash was a hard
  dependency. `go-1.27` has no shell — verified against the published image (no
  `/bin/sh`, no `/bin/bash`), and `images/go/test.sh` has been asserting it with
  `check_no_shell` all along. `go` is removed from both the bash-exception list
  and the list of images that "only document" their shell (six -> five), and the
  contradicting comment at the top of `images/go/apko/go.yaml` — which claimed
  the image keeps a shell — is corrected.

## [0.4.0] - 2026-08-25

The minor bump — rather than 0.3.1 — is because consumers pinning a floating
`:<version>` tag must change it. Three images move:

| image | old tag | new tag |
|-------|---------|---------|
| `mailpit` | `1.30.6` | `1.31.0` |
| `openbao` | `2.6.1` | `2.6.2` |
| `versitygw` | `1.6.0` | `1.7.0` |

Immutable `:<version>-<commit>` pins and digests are unaffected.

The bumps themselves are routine. What they exposed is not: two images were
pinning Go dependencies *backwards*, and every automated bump PR was carrying
files that do not belong in the repo.

### Fixed
- **`mailpit` and `versitygw` no longer downgrade their Go dependencies.** Both
  melange builds carried a "bump vulnerable Go dependencies" step written when
  upstream shipped modules behind the GO-2026 advisories. Upstream moved past
  them; the pinned overrides did not, so `go get` had quietly turned from an
  upgrade into a downgrade.
  - `mailpit` was the live one: **at 1.30.6, already released, the step forced
    x/crypto v0.52.0, x/net v0.55.0, x/text v0.39.0 and x/image v0.43.0 over
    upstream's v0.54.0, v0.57.0, v0.40.0 and v0.44.0** — four modules pulled
    backwards in a shipped image, under a header comment claiming the opposite.
  - `versitygw` would have become the same at 1.7.0, which ships x/text v0.40.0
    against the step's v0.39.0. Caught before the bump merged.
  - Neither image needs overrides now: 1.31.0 and 1.7.0 both carry current
    x/crypto, x/net and x/text upstream. The steps are gone rather than
    re-pinned, so this cannot silently invert again — a future advisory gets a
    fresh override with a reason attached.
- **`check-updates` no longer commits its own scratch files into bump PRs.** The
  step writes `report.txt`, `porcelain.tsv` and `manual.txt` into the repo root
  and staged each bump with `git add -A`, so all four open automated PRs carried
  the three files as new additions. Staging is now `git add -u`: a bump only ever
  touches tracked files.
- `versitygw`'s smoke test asserted a hardcoded `v1.6.0`, so any bump failed it
  until someone edited the test by hand — which the automated PR does not do. It
  now reads the expected version from the image tag, which comes from melange
  `package.version`, keeping what the assertion is for: the built binary must
  report the version the image pins.

### Changed
- `openbao` 2.6.1 -> 2.6.2. Its dependency overrides are left in place but are
  now mostly redundant: 2.6.2 ships the `grpc` v1.82.1 the override forced
  (GHSA-hrxh-6v49-42gf) and go-ntlmssp v0.1.1, leaving cel-go v0.28.1 -> v0.29.0
  as the only one still raising a module.
- `mailpit` 1.30.6 -> 1.31.0 and `versitygw` 1.6.0 -> 1.7.0, both built from
  source as before.

## [0.3.0] - 2026-08-25

The minor bump — rather than 0.2.1 — is because consumers pinning a floating
`:<version>` tag must change it. Two images move:

| image | old tag | new tag |
|-------|---------|---------|
| `go` | `1.26` | `1.27` |
| `zookeeper` | `3.9` | `3.9.5` |

Immutable `:<version>-<commit>` pins and digests are unaffected. One image is new
(`nginx-acme`), `zookeeper` is now built from upstream source rather than installed
from Wolfi, and `go`'s prod image no longer ships a shell.

### Added
- **`nginx-acme`** — a new image: the `nginx` image plus
  [lego](https://github.com/go-acme/lego) 5.3.1, which obtains its own TLS
  certificate from an ACME CA and keeps it renewed. Set `TLS_MODE=acme`,
  `TLS_SERVER_NAME` and `TLS_ACME_EMAIL`, mount a volume at `/var/lib/acme`, and
  that is the whole configuration: no certbot on the host, no companion container,
  no hook scripts, no cron, and no downtime for a renewal.

  **`nginx` is untouched.** A separate image rather than a mode of the existing one
  because lego is ~40 MB and brings 206 Go modules into the SBOM and the
  vulnerability scan, and deployments that terminate TLS elsewhere should not carry
  that. With `TLS_MODE` unset, `nginx-acme` behaves identically to `nginx`.

  It works in-image because the container already owns port 80, which is the hard
  part of HTTP-01 — every external arrangement has to either take that port away
  from nginx or coordinate with it. The renewal loop signals **its own pid 1**, so
  unlike `nginxproxy/acme-companion` nothing mounts a docker socket next to a
  network-exposed service.

  Two phases, because nginx treats an `ssl_certificate` pointing at a missing file
  as a *fatal* error and so cannot start in order to answer the challenge that
  produces its first certificate. Phase 1 serves the challenge on `:80` and `503`s
  everything else, with `:443` closed; phase 2 is the full TLS config, promoted by
  `SIGHUP` the moment the certificate arrives — no restart, no dropped connections.
  The usual alternative, a self-signed placeholder, means shipping a known private
  key in a public image and briefly serving it to real clients.

  lego is built from source because Wolfi has no `lego` package — its only ACME
  client is `acme.sh`, needing curl + openssl + socat, three dependencies these
  images deliberately do not carry. Built as `versitygw` is: `git-checkout` with
  `expected-commit`, `CGO_ENABLED=0`, and a build-time assertion that the result is
  not dynamically linked.

  **A High advisory the gate would have passed:** lego 5.3.1 pins
  `google.golang.org/grpc` v1.82.0, carrying GHSA-hrxh-6v49-42gf (High, gRPC-Go xDS
  RBAC and HTTP/2), fixed in v1.82.1. `SEVERITY_THRESHOLD` is CRITICAL, so nothing
  would have failed. The melange pipeline bumps it before building. Also worth
  recording: trivy's language scanners see nothing inside a static Go binary
  (`Number of language-specific files num=0`), so **grype alone** covers those 206
  modules.

  **What this adds to the pipeline.** A twentieth image, so the build matrix runs
  two more jobs (prod and dev) and publishes `ghcr.io/blackshieldpt/nginx-acme` with
  the same three tags as everything else. Its version tracks the nginx line —
  `VERSION_nginx_acme` in `config.env`, bumped together with `VERSION_nginx`, since
  it is the same upstream nginx underneath. Its dev variant gets curl and openssl,
  as `nginx`'s does. The lego version is pinned by hand in the melange `vars:` and
  `check-updates` cannot see it: `resolve_version()` only reads `package.version`
  when the melange carries an `identifier:`, and adding one here would make the
  image publish as the entrypoint package's version instead of nginx's.

  Because the image is a copy of `nginx` plus a client, its smoke test asserts the
  copies have not drifted — `nginx-hardened.conf` and the default template must be
  byte-identical to `nginx`'s, and both entrypoints must still share their envsubst
  core — alongside phase-1 startup, the challenge path being served rather than
  redirected, `lego --version`, nginx still being pid 1, survival of `SIGHUP`, a
  writable state directory, and that nothing happens when `TLS_MODE` is unset. See
  [`images/nginx-acme/README.md`](images/nginx-acme/README.md).
- `check-updates` now also detects **frozen Wolfi packages** and **unobtainable
  fixes**, neither of which is version drift and neither of which any existing check
  could see. A frozen package *is* the newest version, so the version comparison
  calls it current, the daily relock finds nothing to change, and the scan gate stays
  quiet if the scanner has not annotated it — which is exactly how `etcd`, `openbao`,
  `nginx-stable` and the `valkey-8.1` line all rotted unnoticed.
  - **FROZEN**: a pinned package Wolfi has not rebuilt in `STALE_AFTER_DAYS`
    (default 45). Rebuilds are how a Wolfi package picks up patched libraries, so a
    stale build is a stale dependency tree at a current version. Aged only for the
    package carrying an image's software — the base layer (`bash`, `zlib`,
    `ca-certificates-bundle`, `su-exec`) is low-churn and routinely months old
    without anything being wrong, and ageing it weekly would be noise that teaches
    you to skim the report.
  - **UNOBTAINABLE FIX**: Wolfi's advisory data names a fixed version that does not
    exist in the public index — a known CVE with an identified fix you cannot get.
    Precise enough to run across every package an image installs.
  Neither produces a bump PR, because there is nothing to bump to; both go to the
  tracking issue so the choice (accept, VEX, or build from source) is deliberate.
  On the current tree this reports `kafka-4.3` and `zookeeper-3.9` as frozen at 56
  and 57 days, and `zookeeper-3.9` as naming a fix at `3.9.5-r11` that was never
  published.

### Changed
- **`go` moves to Go 1.27, and its prod image is now shell-less.** Wolfi dropped
  `go-1.26`'s `bash` dependency at 1.26.6-r0 and `go-1.27` declares no runtime
  dependencies either, so the package set is `wolfi-baselayout`,
  `ca-certificates-bundle` and the toolchain, and nothing else. The test asserts
  that (`check_no_shell` on prod, `check_dev` on the dev variant) rather than the
  shell it used to rely on, and the README no longer documents CGO builds against
  the prod image — there is no gcc or glibc-dev there to do them. CGO builds use
  the `-dev` variant, which installs both explicitly.
  - **Consumers pinning `go:1.26` must move to `go:1.27`.**
- `zookeeper` is now **built from upstream source** with melange instead of installing
  Wolfi's `zookeeper-3.9` — acting on the first thing the freeze detector above found.
  Wolfi's package stopped at `3.9.5-r4` on 2026-06-02 while its advisory data went on
  naming fixes in `-r7`, `-r8`, `-r9`, `-r10`, `-r11` and `-r12`: six revisions and
  ~13 CVEs pointing at builds nobody can obtain. The entire Kafka/ZooKeeper family in
  public Wolfi stops on that same date, so there was no newer line to move to either.
  - **48 findings (18 High, 11 Medium, 4 Low, 15 unrated) → 2 High, both documented
    as not applicable.** The 28 `zookeeper-3.9` apk rows disappear with the package;
    the 20 java-archive rows are fixed by the dependency overrides below. Note the
    gate is `CRITICAL`, so the two survivors never blocked it and the VEX below does
    not change that — it records the reasoning and keeps the grype table honest.
  - **A plain source build would not have fixed anything.** Every one of those CVEs is
    in a bundled jar, not in ZooKeeper's own code, and upstream's 3.9.5 pom pins netty
    4.1.130 and logback 1.3.15 — both *older* than what the frozen apk already shipped.
    The build overrides netty to **4.1.136.Final** (CVE-2026-59901; upstream's own
    `branch-3.9` only reached 4.1.135), jackson to **2.18.9** (CVE-2026-54515,
    CVE-2026-59889) and logback to **1.5.37** (CVE-2026-10532, the same bump upstream
    made in ZOOKEEPER-5057). The build then *asserts* those jars are the ones shipped,
    and so does the smoke test — a future bump that silently reverts to upstream's
    versions fails instead of quietly reintroducing the CVEs.
  - **Jetty is no longer shipped.** Jetty 9.4 is EOL: 9.4.58 is the last public
    release and the 9.4.63 its advisories name is commercial-only, so those four
    findings (2 High) were unfixable by any override. ZooKeeper loads the admin server
    reflectively precisely so Jetty can be omitted, and our `zoo.cfg` disables it.
    Two consequences for a bind-mounted `zoo.cfg`, both verified: `admin.enableServer=true`
    logs a `WARN`/`NoClassDefFoundError` and keeps serving clients with no admin
    endpoint — so an HTTP probe against it fails while the server looks healthy — and
    `PrometheusMetricsProvider` exits 1 at startup. Both are in the image README.
  - The two remaining findings are JLine Telnet-server flaws that ship inside the
    `jline` uber-jar, which ZooKeeper uses only for `zkCli.sh` line editing. Fixed
    only in jline 4.2.1, an API break — waived in a new
    `images/zookeeper/vex.openvex.json`, the first per-image VEX here.
  - Runtime dependencies that used to arrive as auto-deps of the Wolfi package (the
    JRE, `bash`, `grep`, `sed`, `procps`) are now declared explicitly in the apko
    config. `VERSION_zookeeper` is gone from `config.env`; the version comes from
    `package.version`, and `check-updates` now tracks the image against
    `apache/zookeeper` tags instead of reporting it frozen.
  - **Consumers pinning `zookeeper:3.9` must move to `zookeeper:3.9.5`.**
- `scripts/propose-update.sh` takes the git tag shape from the image's melange
  `git-checkout` step instead of assuming a `v<version>` prefix. It hardcoded `v`, so
  ZooKeeper's `release-3.9.5` would have failed the lookup and fallen through to the
  tracking issue rather than opening a PR — as Kafka's bare `4.3.1` will when it moves
  from source.
- `vex/EXAMPLE.openvex.json.sample` used a `pkg:oci/...` product identifier, which
  grype does not match — copying it produced waivers that silently did nothing. The
  sample and `vex/README.md` now use a plain image reference, and the README says how
  to verify a waiver actually applies when the finding is below the gate threshold.

### Fixed
- **`nginx-acme` now reaches the CA instead of failing in lego's argument
  parser.** lego 5.x scopes issuance and renewal options to its `run` command;
  the loop placed `--accept-tos` and the remaining options before that command,
  where they were treated as unknown global flags. The smoke test now exercises
  the full option set and rejects this otherwise-silent renewal-loop failure.

## [0.2.0] - 2026-07-29

Security release. The minor bump — rather than 0.1.7 — is because consumers pinning a
floating `:<version>` tag must change it. Nine images move:

| image | old tag | new tag |
|-------|---------|---------|
| `clickhouse` | `26.1.12.23` | `26.7.1.1315` |
| `etcd` | `3.6` | `3.6.14` |
| `kafka` | `4.2` | `4.3` |
| `mailpit` | `1.30.0` | `1.30.6` |
| `manticore` | `25.0.0` | `28.4.4` |
| `minio` | `0.20260604.005411` | `0.20260717.120751` |
| `nginx` | `1.30` | `1.31` |
| `openbao` | `2.5.4` | `2.6.1` |
| `valkey` | `8.1` | `9.1` |

Immutable `:<version>-<commit>` pins and digests are unaffected.

Three images also stop shipping content they previously carried: `python-sodium` drops
pip from the runtime variant, `manticore` drops the bundled PHP tools and the
client-library source tree, and `etcd`/`openbao` are now built from source rather than
installed from Wolfi.

Two things worth reading before upgrading:

- **Several of the vulnerabilities fixed here were invisible to both grype and trivy.**
  The affected code was vendored inside a static binary or a bundled library tree, so
  the images scanned clean while carrying it — ClickHouse's OpenSSL 3.5.6 (fifteen
  CVEs) and Redpanda's krb5 (CVSS 8.7) were both found by reading binaries, not
  reports.
- **A version bump is not automatically a fix.** `kafka` 4.2 → 4.3 halves the reported
  finding count while shipping byte-identical vulnerable JARs, because Wolfi has not
  annotated the newer line. The Security section below says which changes were real.

### Security

- Swept every repackaged-source image for vendored code that ships inside a
  binary or tree the apk/Go scanners cannot see — the class of problem the
  `redpanda` krb5 and `manticore` PHP findings both belong to. Results:
  - `clickhouse` **statically links OpenSSL 3.5.6**, which is affected by fifteen
    CVEs fixed upstream in OpenSSL 3.5.7 (including CVE-2026-45447, a heap
    use-after-free in `PKCS7_verify()`, and CVE-2026-42768, a Bleichenbacher
    oracle in `CMS_decrypt()`). Both scanners report the image completely clean.
    **Fixed** by the ClickHouse upgrade below.
  - `redpanda` bundles its own glibc 2.35, OpenSSL and krb5 under
    `/opt/redpanda/lib`. Its OpenSSL is **3.5.7**, i.e. current.
  - `mailpit` and `versitygw` are pure-Go static builds, so their dependencies
    stay scanner-visible; both are patched below.
  - The config-only melange images (`kafka`, `nats`, `nginx`, `openbao`,
    `postgresql`, `zookeeper`) ship no upstream binaries — their software comes
    from Wolfi apks and is fully visible.

### Added
- `check-updates` now **opens a PR per image that is behind upstream**, with the bump
  already applied — version pin, dependent package names, and whatever the image
  derives from them (lockfile, `expected-commit`) — via a new
  `scripts/propose-update.sh`. Nothing merges automatically: the PR's own build,
  smoke test and scan are what decide whether the bump is good, which matters
  because a version bump can make findings *disappear* without fixing anything.
  It also now covers **Wolfi version lines**, not just from-source pins. The daily
  relock moves patches within a line but never the line itself, which is how
  `valkey` sat on a line Wolfi had not rebuilt in 298 days while `valkey-9.1` was a
  week old. Deliberate line pins (`node`, `node24`) are marked `# pinned-line` in
  `config.env` and reported as pinned rather than behind. Images pinning an artifact
  by sha256 (`clickhouse`, `manticore`, `redpanda`) still get a tracking issue
  rather than a half-applied PR — the artifact must be fetched and hashed, and a tag
  can exist before its artifact does.
- `check-updates` workflow (weekly) and `make check-updates`: reports from-source
  images whose pinned `package.version` has fallen behind upstream, into a single
  tracking issue updated in place. The daily relock covers apk-based images, but
  the from-source pins were checked by nothing — and **every one of them had
  drifted**, `manticore` by three major lines. It reports rather than bumps: each
  image pins a different artifact shape (deb filename + sha256, tgz sha256, git
  `expected-commit`), and a tag can exist before its artifact does, so the bump
  stays a human step.

### Changed
- `clickhouse`: 26.1.12.23 → 26.7.1.1315, moving the statically linked OpenSSL from
  3.5.6 to **3.5.7** and clearing the fifteen CVEs above. Verified by reading the
  version banner out of the built binary, not from upstream metadata.
  Two consequences worth knowing:
  - **26.7 is a `-stable` release, not LTS.** ClickHouse backports only to the three
    latest stable releases, so this line needs re-bumping roughly quarterly. The
    `update.github` `tag-filter` moves from `v26.1.` to `v26.7.` accordingly. This was
    a deliberate trade: the current LTS line (26.3.x) still ships OpenSSL 3.5.6, so no
    LTS release fixes these CVEs today.
  - The previous pin, 26.1, had already fallen out of ClickHouse's backport window.
  Consumers pinning `clickhouse:26.1.12.23` must move to `clickhouse:26.7.1.1315`.
- `etcd` and `openbao` are now **built from upstream source** with melange instead of
  installing Wolfi's `etcd-3.6` / `openbao`. Both of those packages stopped being
  rebuilt in early June 2026 while Wolfi's advisory data went on naming fixes —
  `etcd 3.6.13-r1`/`3.6.14-r0`, `openbao 2.5.5-r2`/`2.6.1-r0` — in versions that were
  never published to the public repo, so the "FIXED IN" column pointed at builds
  nobody could obtain. Building from source gets those versions and links against
  Wolfi's current Go toolchain, which is what carried the stdlib findings.
  - `etcd` 3.6.12-r1 → **3.6.14**: 12 findings (4 High) → **1 Medium**.
  - `openbao` 2.5.4-r2 → **2.6.1**: 15 findings (4 High) → **none**. 2.6.1 is exactly
    the version Wolfi's advisory names for CVE-2026-56852 (High).
  Both are pure Go with CGO disabled, so unlike the repackaged-binary images their
  module graph stays visible to grype and trivy. Both now carry `update.github`
  blocks, so `check-updates` covers them from day one — the from-source pins are
  hand-maintained, and that is precisely how every other one had rotted.
  `VERSION_etcd` and `VERSION_openbao` are gone from `config.env`; the version now
  comes from `package.version`, and each build asserts the binary reports it.
  Consumers pinning `etcd:3.6` must move to `etcd:3.6.14`, and `openbao:2.5.4` to
  `openbao:2.6.1`.
- `kafka`: 4.2 → 4.3. Read the finding count with care — it drops from 38 to 18, but
  **the vulnerable code is unchanged**: jackson-databind 2.21.2, jackson-core 2.21.2,
  jetty 12.0.34 and jline-remote-telnet 3.30.4 are byte-identical across both lines
  (only lz4-java moves, 1.10.1 → 1.10.2, and it stays flagged). The 20 rows that
  vanish are apk-level duplicates: Wolfi annotates `kafka-4.2` with those advisories
  and has not annotated `kafka-4.3` at all. The bump is still worth taking — 4.3 is
  the maintained line — but it is not a fix, and the real remedy is a Wolfi rebuild
  (`kafka-4.2.1-r3` and later, never published) that refreshes the bundled JARs.
  Consumers pinning `kafka:4.2` must move to `kafka:4.3`.
- `mailpit`: 1.30.0 → 1.30.6, clearing GHSA-28pq-6qxg-wg5r and GHSA-w4mc-hhc6-xp28
  in mailpit itself (fixed in 1.30.1 / 1.30.2), and the dependency patch now also
  bumps `x/text` and `x/image` — eight further High/Medium advisories. Scans clean.
- `manticore`: 25.0.0 → **28.4.4**, three major lines forward, and the image now ships
  considerably less. The pin had gone stale because nothing tracked upstream versions
  for from-source images (see the `check-updates` entry above); 28.4.4 is the newest
  build published to Manticore's apt channel — GitHub tags 28.5.3, but no deb exists
  for it in either the stable or dev channel.
  - The upstream bundle's **PHP tools** (`manticore-backup`, `manticore-buddy`,
    `manticore-load`) are no longer copied in. They ship their own composer `vendor/`
    trees, which carried **CVE-2026-54133 (Critical)** in `mtdowling/jmespath.php` plus
    ~19 High/Medium findings across `composer/composer`, `guzzlehttp/*` and
    `symfony/cache` — enough to fail the scan gate and block every publish since at
    least 2026-07-27. Nothing in the image could execute them: there is no PHP
    interpreter and `manticore.conf` sets no `buddy_path`. The `.so` modules sharing
    that directory (columnar, secondary, knn, galera) are retained, and the build
    asserts they survive.
  - `/usr/share/manticore/api` is gone too — client-library *source* (libsphinxclient
    C sources, a Ruby client with its specs, `sphinxapi.php`) that searchd never reads.
    99 files; the image drops from 2213 to 2114.
  - The `.php` guard added with the PHP-tool removal **never worked**: written as
    `! find … | grep -q .`, and under `set -e` a command whose status is inverted with
    `!` is exempt from triggering an exit, so it silently passed whatever it found. It
    is now an explicit `if … exit 1` covering the whole package — possible because
    `api/`, the only source of legitimate `.php`, is gone — and verified to fail the
    build when a `.php` is planted. The `.so` checks were always effective.
  - The build now asserts `searchd --version` reports `package.version`; the previous
    check was `searchd --help … || true`, which asserted nothing, while `vars.deb`
    carries its own copy of the version and could silently disagree with it.
  Consumers pinning `manticore:25.0.0` must move to `manticore:28.4.4`.
- `minio`: tagged `0.20260717.120751` — the committed lock had already picked up that
  build via relock, but `VERSION_minio` still carried the older `0.20260604.005411`,
  so the tag understated what shipped.
- `nginx`: built from Wolfi `nginx-mainline` (1.31.3) instead of `nginx-stable`, and
  tagged `1.31` instead of `1.30`. `nginx-stable` is capped at 1.30.2 in Wolfi, which
  is affected by CVE-2026-42055 (heap buffer overflow in HTTP/2 proxying, CVSS 4.0
  9.2) and CVE-2026-48142; upstream fixed both in 1.30.3 / 1.31.2, but Wolfi has so
  far only published the fix on the mainline line. This will move back to
  `nginx-stable` once its patched build lands. Consumers pinning `nginx:1.30` must
  move to `nginx:1.31`.
- `python-sodium`: **pip is no longer in the runtime image** — it moved to the `-dev`
  variant. An installer with network reach is the readiest
  arbitrary-code-fetch-and-execute primitive in an otherwise shell-less image, and
  nothing needs it once the app is built. Install dependencies in a `-dev` builder
  stage and copy `site-packages` across (see the image README). Dropping `py3.14-pip`
  also drops `py3.14-setuptools`, so `pkg_resources` / `_distutils_hack` are gone from
  the runtime image unless the app's own dependency tree installs setuptools.
  To be precise about what this does and does not buy — the image README says the
  same: `python-3.14-base` hard-depends on `py3-pip-wheel`, so
  `/usr/share/python-wheels/pip-*.whl` still ships and `python -m ensurepip --user`
  restores a working pip offline. This is defence in depth, not a boundary; it takes
  code execution an attacker must already have. What it removes is pip simply being
  *there*, on PATH, for the app user.
- `redpanda`: 26.1.9 → 26.1.14. 26.1.9 ships a bundled krb5 under `/opt/redpanda/lib`
  affected by CVE-2026-40355 and CVE-2026-40356 (NegoEx message parsing; unauthenticated
  remote crash, CVSS 8.7), which upstream patched in 26.1.10 and fully resolved by moving
  to krb5 1.22.2 in 26.1.11. Because the broker vendors its own libraries, **no apk or
  Go-module scanner surfaced this** — the image scanned clean throughout. rpk's patched
  dependency set also now bumps `x/net`, `x/text`, `klauspost/compress` and `grpc`.
- `valkey`: **8.1 → 9.1**. Not a rebuild — a whole line move. Wolfi last built
  `valkey-8.1` on 2025-10-03 (298 days), while `valkey-9.1` (9.1.1, exactly upstream
  latest) was built seven days ago. Nothing noticed because the relock only moves
  patches *within* the pinned line. Verified beyond the smoke test that data written
  by 8.1 loads under 9.1, since that is what an upgrade actually does. Consumers
  pinning `valkey:8.1` must move to `valkey:9.1`.
- `versitygw`: dependency patch added to bump `x/text` past GO-2026-5970. The image
  built from v1.6.0 sources otherwise stays as-is. Scans clean.
- CI tool installs are retried and then **verified**, and `cosign` joins the cached,
  pinned toolchain instead of `sigstore/cosign-installer`. Three separate install paths
  reddened runs in a single day: `trivy` (missing binary), `cosign` (three times), and
  `apt`, which reported success while `bubblewrap` was simply not installed — surfacing
  two steps later as an opaque `bwrap not found` from `check-tools`. Each install now
  retries, and the step asserts every tool is present and reports its pinned version,
  so a silent partial install fails where it happens rather than somewhere downstream.
  With cosign cached, a warm cache needs no network at all: 11.5s cold, 0.15s warm for
  the whole toolchain. `relock.yml` gets the same apt retry and assertion.

## [0.1.6] - 2026-07-13

### Added
- `versitygw` image: hardened, shell-less Versity S3 Gateway 1.6.0, built from
  source with melange (versitygw isn't packaged in Wolfi), pure-Go/static
  (CGO disabled). Non-root; defaults to the POSIX backend serving `/data` as S3
  with a health endpoint at `GET /_health`. No in-image TLS (terminate upstream).
  Its smoke test does an authenticated SigV4 round-trip (create bucket, PUT +
  GET object, verify body) via a new stdlib-only `scripts/s3-roundtrip.py`.

## [0.1.5] - 2026-07-04

### Added
- `openbao` image: hardened, shell-less OpenBao 2.5.4 (the Vault-compatible
  secrets manager, Wolfi `openbao`), non-root with a single-node `file`-storage
  config shipped via a small melange package. No in-image TLS (terminate
  upstream); needs no `mlock`/`CAP_IPC_LOCK`.

## [0.1.4] - 2026-06-29

### Added
- `nginx` image: runtime `envsubst` config templating, matching the official
  image's contract. A busybox entrypoint renders `*.template` files (via an
  explicit allowlist driven by `NGINX_ENVSUBST_FILTER`, so nginx's own
  `$host`/`$remote_addr` survive) into a writable `conf.d` that the config
  includes — so one immutable image is configurable per environment. No
  templates keeps the default welcome page.

### Changed
- `nginx` now ships its entrypoint/config via melange, so it resolves its package
  set fresh each build instead of from a committed apko lockfile.

## [0.1.3] - 2026-06-29

### Added
- `clickhouse` image: honor the upstream `CLICKHOUSE_*` env-var contract. A
  busybox entrypoint generates a `users.d` override from `CLICKHOUSE_USER`,
  `CLICKHOUSE_PASSWORD` (stored as `password_sha256_hex`),
  `CLICKHOUSE_DEFAULT_ACCESS_MANAGEMENT`, and `CLICKHOUSE_SKIP_USER_SETUP` — so
  the hardened image is a drop-in for deployments that set a password. No vars
  set keeps stock (passwordless) behavior; database creation stays app-side.

## [0.1.2] - 2026-06-29

### Added
- `python-sodium` image: hardened, shell-less Python 3.14 app base — same CPython as
  `python` plus the system libs web apps load at runtime (`libsodium`,
  `libmagic`, `ttf-dejavu`) and `ld-linux` so `ctypes.util.find_library` resolves
  via the apko-generated `/etc/ld.so.cache` and the `ldconfig -p` fallback. Ships
  no entrypoint (the app sets its own `CMD`) and `HOME=/tmp` for non-root gunicorn.

## [0.1.1] - 2026-06-29

### Added
- `node24` image: hardened, shell-less Node.js 24 (Wolfi `nodejs-24`), published
  alongside the existing `node` (22) image so both major lines stay available.
- `minio` image: hardened, shell-less MinIO S3-compatible object storage (Wolfi
  `minio` + `mc` client), apk-native and lock-pinned.

### Changed
- Bump GitHub Actions off the deprecated Node 20 runtime: `actions/checkout` v5,
  `actions/upload-artifact` v6, `docker/login-action` v4,
  `actions/attest-build-provenance` v3.

### Fixed
- Melange-repackaged images no longer attempt committed apko lockfiles: their
  package is signed with an ephemeral per-build key, so a committed lock's
  control hash never matches on rebuild (`control hash mismatch`). They now
  resolve fresh each build; committed lockfiles remain for apk-native images,
  and `relock` / `make lock` skip melange images.
- Harden the in-pipeline verify step so a hung cosign/Rekor fetch can't stall the
  build: bound the step with a shell timeout, bound each cosign call, skip the
  Rekor query in the self-check, and discard cosign payload stdout to clear
  log-pipe backpressure.

## [0.1.0] - 2026-06-27

### Added
- Hardened, distroless OCI images for 14 packages (nginx, node, go, python,
  postgresql, valkey, clickhouse, nats, manticore, mailpit, redpanda, kafka,
  zookeeper, etcd), built with apko/melange on Wolfi and published to
  `ghcr.io/blackshieldpt/<image>` from GitHub Actions.
- Supply-chain attestations on every image: keyless cosign signature (Fulcio
  OIDC), SLSA build provenance (`actions/attest-build-provenance`, L3), and
  CycloneDX + SPDX SBOMs.
- Blocking Grype + Trivy scan gate with an OpenVEX waiver path (`vex/`) and a
  `SCAN_GATE` toggle.
- SBOM publishing: downloadable workflow artifact per build, plus optional
  upload to Dependency-Track (secret-driven host).
- Committed apko lockfiles with `SOURCE_DATE_EPOCH` pinned to the source commit,
  for byte-reproducible builds; `make lock` / `lock-all` to regenerate them.
- Daily `relock` workflow: re-resolves lockfiles and, on a Wolfi update, commits
  the change via a deploy key, which republishes the patched (still reproducible)
  image automatically.
- Immutable per-build tag `:<version>-<commit>` alongside the floating
  `:<version>` and `:latest` tags.
- `mailpit` and `redpanda`'s `rpk` built from source (patched `x/crypto` /
  `x/net`) to clear bundled Go-dependency CVEs that the gate blocked.
- Dev variants (`-dev`): the hardened image plus a shell and toolchain, for
  debugging; built, signed, attested, and SBOM'd, with an advisory (non-gating)
  scan.
- Optional mirror to a second registry (secret-driven).

### Changed
- Build from committed lockfiles instead of re-resolving each build.
- Pin the CycloneDX SBOM to spec 1.6 for Dependency-Track compatibility.
- Made the in-pipeline verify step capped and non-blocking (real verification
  happens at consume time).
- Skip the build matrix on docs-only changes (`paths-ignore`).

### Fixed
- Re-enable unprivileged user namespaces for melange's bubblewrap sandbox on
  Ubuntu 24.04 runners.
- `make check-tools` now checks `melange` and `bwrap`; README/Makefile
  inconsistencies corrected.

[Unreleased]: https://github.com/blackshieldpt/hardened-images/compare/v0.14.0...HEAD
[0.14.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.13.0...v0.14.0
[0.13.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.12.1...v0.13.0
[0.12.1]: https://github.com/blackshieldpt/hardened-images/compare/v0.12.0...v0.12.1
[0.12.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.10.2...v0.11.0
[0.10.2]: https://github.com/blackshieldpt/hardened-images/compare/v0.10.1...v0.10.2
[0.10.1]: https://github.com/blackshieldpt/hardened-images/compare/v0.10.0...v0.10.1
[0.10.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.9.0...v0.10.0
[0.9.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.8.0...v0.9.0
[0.8.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.6.1...v0.7.0
[0.6.1]: https://github.com/blackshieldpt/hardened-images/compare/v0.6.0...v0.6.1
[0.6.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/blackshieldpt/hardened-images/compare/v0.1.6...v0.2.0
[0.1.6]: https://github.com/blackshieldpt/hardened-images/compare/v0.1.5...v0.1.6
[0.1.5]: https://github.com/blackshieldpt/hardened-images/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/blackshieldpt/hardened-images/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/blackshieldpt/hardened-images/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/blackshieldpt/hardened-images/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/blackshieldpt/hardened-images/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/blackshieldpt/hardened-images/releases/tag/v0.1.0
