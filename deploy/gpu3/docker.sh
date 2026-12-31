#!/usr/bin/env bash
# Host Canting AI on gpu3.petra.ac.id with ROOTLESS DOCKER + the gpu3 reverse proxy (HTTPS).
#
# One-time first (over SSH, see saturn.petra.ac.id -> gpu3 -> Rootless Docker):
#   install rootless Docker so that `docker run --rm hello-world` works.
#
# Then, over SSH, from inside the cloned repo:
#   bash deploy/gpu3/docker.sh [PORT] [NAME]
# PORT: pick 2xxx..65xxx where xxx = last 3 digits of your NRP (default 3256).
# NAME: subdomain name (default canting-ai) -> https://<uid>-<NAME>.gpu3.petra.ac.id
# Run it again after `git pull` to rebuild and restart with the new code.
#
# No API key is needed on the server: visitors enter their own Gemini key in the app.
set -euo pipefail

PORT="${1:-3256}"
NAME="${2:-canting-ai}"
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export DOCKER_HOST="${DOCKER_HOST:-unix:///run/user/$(id -u)/docker.sock}"

echo "== Canting AI (rootless Docker): repo=$REPO port=$PORT name=$NAME"
docker info >/dev/null 2>&1 || {
  echo "!! Docker is not reachable at $DOCKER_HOST."
  echo "   Follow the gpu3 Rootless Docker guide first, then: systemctl --user start docker"; exit 1; }

# 1. Build the image (Dockerfile in deploy/gpu3, context = repo root).
# Docker Hub's auth server is blocked on some networks (gpu3 included), so fall back to Google's Hub mirror.
BASE="python:3.12-slim"
if ! docker pull -q "$BASE" >/dev/null 2>&1; then
  BASE="mirror.gcr.io/library/python:3.12-slim"
  echo "== Docker Hub unreachable, using $BASE"
  docker pull -q "$BASE" >/dev/null
fi
docker build --build-arg BASE_IMAGE="$BASE" -f "$REPO/deploy/gpu3/Dockerfile" -t "$NAME" "$REPO"

# 2. Replace the old container. Bind ONLY to the gpu3 loopback 127.0.0.2, as the guide requires.
docker rm -f "$NAME" >/dev/null 2>&1 || true
docker run -d --name "$NAME" --restart unless-stopped -p "127.0.0.2:$PORT:8000" "$NAME"

for i in $(seq 1 15); do
  curl -fsS "http://127.0.0.2:$PORT/api/status" >/dev/null 2>&1 && break
  sleep 1
done
if curl -fsS "http://127.0.0.2:$PORT/api/status" >/dev/null; then
  echo "== App is running on http://127.0.0.2:$PORT"
else
  echo "!! The app did not answer. Logs: docker logs $NAME"; exit 1
fi

# 3. Publish it over HTTPS with the gpu3 reverse proxy (Traefik + Let's Encrypt)
bash "$REPO/deploy/gpu3/publish.sh" "$PORT" "$NAME"

echo
echo "Done. Open the https://...gpu3.petra.ac.id link printed above."
echo "To keep it up after reboots/logout: systemctl --user enable docker, and ask the admin to enable lingering."
