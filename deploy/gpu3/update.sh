#!/usr/bin/env bash
# Backup (venv) route only: pull the latest code and restart.  bash deploy/gpu3/update.sh [NAME]
# Docker route instead: git pull && bash deploy/gpu3/docker.sh PORT NAME
set -euo pipefail
NAME="${1:-canting-ai}"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
git -C "$REPO" pull --ff-only
"$REPO/.venv/bin/python" -m pip install --quiet -r "$REPO/backend/requirements.txt"
systemctl --user restart "$NAME"
sleep 2
systemctl --user --no-pager status "$NAME" | head -n 5
