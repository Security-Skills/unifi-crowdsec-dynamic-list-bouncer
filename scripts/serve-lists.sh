#!/bin/bash
# Simple HTTP server to serve CrowdSec lists for UniFi Dynamic Network Lists
# Uses Python 3 http.server (available on most UniFi OS images)

set -euo pipefail

LIST_DIR="${LIST_DIR:-/data/crowdsec-lists}"
PORT="${PORT:-8081}"
BIND="${BIND:-0.0.0.0}"

if [[ ! -d "$LIST_DIR" ]]; then
  echo "List directory $LIST_DIR does not exist" >&2
  exit 1
fi

cd "$LIST_DIR"
echo "Serving lists from $LIST_DIR on http://${BIND}:${PORT}/"
exec python3 -m http.server "$PORT" --bind "$BIND"
