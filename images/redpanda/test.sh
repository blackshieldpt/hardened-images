#!/usr/bin/env bash
# Smoke test for the hardened redpanda image. Expects $IMAGE (full tag).
# redpanda intentionally ships bash+busybox (the SASL superuser bootstrap is a
# /bin/sh entrypoint and the broker launcher is a bash wrapper). Resource flags
# are passed through the entrypoint's "$@" so they don't change image behavior.
source "$(dirname "$0")/../../scripts/test-lib.sh"
CONTAINER="hardened-test-redpanda${DEV:+-dev}"

start -p 19092:9092 -p 19644:9644 -e REDPANDA_SUPERUSER_PASSWORD=testpass123 \
    "$IMAGE" --smp 1 --memory 1G --reserve-memory 0M --overprovisioned
check_running

i=0
while [ "$i" -lt 90 ]; do
    docker exec "$CONTAINER" rpk cluster health 2>/dev/null | grep -q 'Healthy:.*true' && break
    sleep 2; i=$((i + 1))
done

assert_contains "cluster is healthy" "Healthy:.*true" "$(docker exec "$CONTAINER" rpk cluster health 2>&1)"
assert_contains "superuser created" "admin" "$(docker exec "$CONTAINER" rpk acl user list 2>&1)"
assert_rc0 "rpk topic create" docker exec "$CONTAINER" rpk topic create test-topic \
    --user admin --password testpass123 --sasl-mechanism SCRAM-SHA-256
assert_contains "topic created" "test-topic" "$(docker exec "$CONTAINER" rpk topic list \
    --user admin --password testpass123 --sasl-mechanism SCRAM-SHA-256 2>&1)"
# rpk's MCP server (mcp-go) answers on stdio without a Cloud login. The legacy
# handshake and tools/list must keep working across mcp-go upgrades, and the
# 2026-07-28 server/discover method exists from mcp-go v1. The GO-2026-6911
# redirect fix (mcp-go v1.6.0) is checked by its policy function being linked.
MCP_INIT='{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"test","version":"0"}}}'
MCP_LIST='{"jsonrpc":"2.0","id":2,"method":"tools/list"}'
MCP_DISCOVER='{"jsonrpc":"2.0","id":3,"method":"server/discover","params":{"_meta":{"io.modelcontextprotocol/protocolVersion":"2026-07-28","io.modelcontextprotocol/clientInfo":{"name":"test","version":"0"},"io.modelcontextprotocol/clientCapabilities":{}}}}'
mcp_out=$(printf '%s\n' "$MCP_INIT" '{"jsonrpc":"2.0","method":"notifications/initialized"}' "$MCP_LIST" \
    | timeout 30 docker exec -i -e HOME=/tmp "$CONTAINER" rpk cloud mcp stdio 2>&1)
assert_contains "mcp initialize" '"id":1,"result":\{.*"protocolVersion":"2025-06-18"' "$mcp_out"
assert_contains "mcp tools/list" '"id":2,"result":\{.*"tools":\[\{' "$mcp_out"
assert_contains "mcp server/discover (mcp-go v1)" '"id":3,"result":.*"2026-07-28"' \
    "$(printf '%s\n' "$MCP_DISCOVER" | timeout 30 docker exec -i -e HOME=/tmp "$CONTAINER" rpk cloud mcp stdio 2>&1)"
assert_contains "mcp-go same-origin redirect policy linked (GO-2026-6911)" '^[1-9]' \
    "$(docker exec "$CONTAINER" grep -c mcp-go/client/transport.sameOriginRedirectPolicy /usr/bin/rpk 2>&1)"
check_user
[ -n "${DEV:-}" ] && check_dev curl jq
finish
