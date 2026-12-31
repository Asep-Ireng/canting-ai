#!/usr/bin/env bash
# BACKUP route (no Docker at all). The main route is docker.sh (rootless Docker).
# Host Canting AI on gpu3.petra.ac.id without Docker:
#   Python venv -> uvicorn on 127.0.0.2:PORT -> systemd user service -> reverse-proxy-publish (HTTPS).
#
# Run on gpu3 OVER SSH (systemctl --user needs it), from inside the cloned repo:
#   bash deploy/gpu3/setup.sh [PORT] [NAME]
# PORT: pick 2xxx..65xxx where xxx = last 3 digits of your NRP (default 3256).
# NAME: subdomain name (default canting-ai) -> https://<uid>-<NAME>.gpu3.petra.ac.id
#
# No API key is needed on the server: visitors enter their own Gemini key in the app.
# Safe to run again (it rewrites the service and updates its port in ~/services.toml).
# Use either this or docker.sh, not both: they share the port and name.
set -euo pipefail

PORT="${1:-3256}"
NAME="${2:-canting-ai}"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
UNIT_DIR="$HOME/.config/systemd/user"
UNIT="$UNIT_DIR/$NAME.service"

echo "== Canting AI on gpu3: repo=$REPO port=$PORT name=$NAME"

# 1. Python 3.10+ virtual environment with the dependencies
PY="$(command -v python3)"
"$PY" -c 'import sys; assert sys.version_info >= (3, 10), "Python 3.10+ needed"' \
  || { echo "Python 3.10+ is required (found $("$PY" --version))."; exit 1; }
if [ ! -x "$REPO/.venv/bin/python" ]; then
  "$PY" -m venv "$REPO/.venv"
fi
"$REPO/.venv/bin/python" -m pip install --quiet --upgrade pip
"$REPO/.venv/bin/python" -m pip install --quiet -r "$REPO/backend/requirements.txt"

# 2. systemd user service: keeps the app running and restarts it if it crashes
mkdir -p "$UNIT_DIR"
cat > "$UNIT" <<EOF
[Unit]
Description=Canting AI (batik design platform)
After=network.target

[Service]
WorkingDirectory=$REPO
ExecStart=$REPO/.venv/bin/python -m uvicorn app:app --host 127.0.0.2 --port $PORT --proxy-headers --forwarded-allow-ips=*
Environment=PYTHONUNBUFFERED=1
Restart=on-failure
RestartSec=3

[Install]
WantedBy=default.target
EOF
systemctl --user daemon-reload
systemctl --user enable "$NAME" >/dev/null 2>&1 || true
systemctl --user restart "$NAME"
sleep 3
if curl -fsS "http://127.0.0.2:$PORT/api/status" >/dev/null; then
  echo "== App is running on http://127.0.0.2:$PORT"
else
  echo "!! The app did not answer. Logs: journalctl --user -u $NAME -n 50"; exit 1
fi

# 3. Publish it over HTTPS with the gpu3 reverse proxy (Traefik + Let's Encrypt)
bash "$REPO/deploy/gpu3/publish.sh" "$PORT" "$NAME"

echo
echo "Done. Open the https://...gpu3.petra.ac.id link printed above."
echo "To keep it running after you log out, ask the server admin to enable 'lingering' for your account."
