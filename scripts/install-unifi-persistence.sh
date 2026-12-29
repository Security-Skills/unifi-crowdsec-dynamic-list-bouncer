#!/bin/bash
# Install on-boot persistence for Cloud Key Gen 2 / UXG-Fiber
# Creates a self-healing /data/on_boot.d script that:
#   - reinstalls missing packages (jq, curl, python3)
#   - runs the exporter
#   - waits, then self-checks list files and re-runs if empty
#   - starts the local HTTP server
# Survives firmware updates because everything lives under /data and rebuilds on boot.

set -euo pipefail

ON_BOOT_DIR="/data/on_boot.d"
SCRIPT_NAME="99-crowdsec-lists.sh"
INSTALL_DIR="/data/crowdsec-lists"
KEY_FILE="$INSTALL_DIR/api-key"

mkdir -p "$ON_BOOT_DIR" "$INSTALL_DIR"

# Ensure exporter and serve scripts are present under /data
if [[ -f "./export-crowdsec-lists.sh" ]]; then
  cp -f ./export-crowdsec-lists.sh "$INSTALL_DIR/"
  chmod +x "$INSTALL_DIR/export-crowdsec-lists.sh"
fi
if [[ -f "./serve-lists.sh" ]]; then
  cp -f ./serve-lists.sh "$INSTALL_DIR/"
  chmod +x "$INSTALL_DIR/serve-lists.sh"
fi

cat > "$ON_BOOT_DIR/$SCRIPT_NAME" << 'EOF'
#!/bin/bash
# Auto-started by on_boot.d (unifi-utilities or equivalent)
# Rebuilds packages, exports lists, self-heals, and starts the server.

set -euo pipefail

LIST_DIR="/data/crowdsec-lists"
PORT=8081
KEY_FILE="$LIST_DIR/api-key"
EXPORT_SCRIPT="$LIST_DIR/export-crowdsec-lists.sh"
DELAY_AFTER_EXPORT=15   # seconds to wait before checking files
MAX_HEAL_ATTEMPTS=2

log() { echo "$(date '+%Y-%m-%d %H:%M:%S') $*" >> /var/log/crowdsec-lists-boot.log; }

# --- Package rebuild ---
install_missing() {
  local pkg="$1"
  if command -v "$pkg" >/dev/null 2>&1; then
    return 0
  fi
  log "Installing missing package: $pkg"
  if command -v apt-get >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive apt-get update -qq || true
    DEBIAN_FRONTEND=noninteractive apt-get install -y "$pkg" || log "apt install $pkg failed"
  elif command -v opkg >/dev/null 2>&1; then
    opkg update || true
    opkg install "$pkg" || log "opkg install $pkg failed"
  else
    log "No known package manager found; cannot install $pkg"
  fi
}

install_missing curl
install_missing jq
install_missing python3

mkdir -p "$LIST_DIR"

# --- API key ---
if [[ ! -f "$KEY_FILE" ]]; then
  log "API key file $KEY_FILE not found; skipping export"
else
  export CROWDSEC_API_KEY="$(cat "$KEY_FILE")"
fi

# --- Export + self-heal ---
run_export() {
  if [[ -x "$EXPORT_SCRIPT" && -n "${CROWDSEC_API_KEY:-}" ]]; then
    log "Running exporter"
    "$EXPORT_SCRIPT" || log "Exporter returned non-zero"
  else
    log "Exporter or API key missing; skipping"
  fi
}

lists_have_data() {
  # True if at least one .txt file exists and has more than 0 lines
  local f
  for f in "$LIST_DIR"/crowdsec-v4-*.txt; do
    [[ -f "$f" ]] || continue
    if [[ $(wc -l < "$f") -gt 0 ]]; then
      return 0
    fi
  done
  return 1
}

run_export
sleep "$DELAY_AFTER_EXPORT"

attempt=1
while ! lists_have_data && (( attempt <= MAX_HEAL_ATTEMPTS )); do
  log "List files empty or missing (attempt $attempt); re-running exporter"
  run_export
  sleep "$DELAY_AFTER_EXPORT"
  ((attempt++)) || true
done

if lists_have_data; then
  log "List files contain data"
else
  log "WARNING: list files still empty after heal attempts"
fi

# --- Start HTTP server ---
if ! pgrep -f "http.server $PORT" >/dev/null; then
  cd "$LIST_DIR"
  nohup python3 -m http.server "$PORT" --bind 0.0.0.0 >/var/log/crowdsec-lists-server.log 2>&1 &
  log "Started HTTP server on port $PORT"
else
  log "HTTP server already running"
fi
