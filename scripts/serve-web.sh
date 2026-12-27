#!/bin/sh
# Serve the browser build with a static HTTP server: http://localhost:8080/ (pass a port to change).
set -eu
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
port="${1:-8080}"
if [ ! -f "$root/apps/web/surface.wasm" ]; then
  echo "apps/web/surface.wasm is missing — run scripts/build-web.sh first" >&2
  exit 1
fi
echo "BloodLoss web: http://localhost:${port}/  (serving $root/apps/web)"
exec python3 -m http.server "$port" --directory "$root/apps/web"
