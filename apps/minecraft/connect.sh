#!/usr/bin/env bash
# Starts Claude Code with the Minecraft world on lud connected. The bridge only
# listens inside lud, so a port-forward runs for as long as Claude does.
#
# The add-on's half of the sign-in is data/config/default/secrets.json in the
# world's folder on the NAS: {"bridge_agent_token": "Bearer <agent_token>"},
# with agent_token from Vault secrets/minecraft. The server reads it at start.
set -euo pipefail
cfg=$(mktemp)
kubectl -n minecraft port-forward deploy/bedrock 8765:8765 >/dev/null &
forward=$!
trap 'kill $forward; rm -f "$cfg"' EXIT
token=$(kubectl -n minecraft get secret bridge-tokens -o jsonpath='{.data.client}' | base64 -d)
printf '{"mcpServers":{"minecraft":{"type":"http","url":"http://127.0.0.1:8765/mcp","headers":{"Authorization":"Bearer %s"}}}}' "$token" > "$cfg"
claude --mcp-config "$cfg" "$@"
