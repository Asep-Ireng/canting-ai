#!/usr/bin/env bash
# Add/refresh a service in ~/services.toml and apply it with the gpu3 reverse proxy.
#   bash deploy/gpu3/publish.sh PORT NAME
# Used by docker.sh and setup.sh. If NAME already exists, its local-port is updated to PORT.
set -euo pipefail
PORT="$1"
NAME="$2"
CONF="$HOME/services.toml"

[ -f "$CONF" ] || reverse-proxy-publish generate

if grep -q "^\[services\.$NAME\]" "$CONF"; then
  # Update local-port inside this service's block only
  awk -v sec="[services.$NAME]" -v port="$PORT" '
    $0 == sec { inside = 1; print; next }
    /^\[/     { inside = 0 }
    inside && /^[[:space:]]*local-port[[:space:]]*=/ { print "local-port = " port; next }
    { print }
  ' "$CONF" > "$CONF.tmp" && mv "$CONF.tmp" "$CONF"
else
  grep -q '^\[services\]' "$CONF" || printf '\n[services]\n' >> "$CONF"
  cat >> "$CONF" <<EOF

[services.$NAME]
name = '$NAME'
local-port = $PORT
EOF
fi

echo "== $CONF:"
cat "$CONF"
echo "(If an example service you don't use is listed above, delete its block and run: reverse-proxy-publish apply)"
reverse-proxy-publish apply
