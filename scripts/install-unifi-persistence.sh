#!/bin/bash
# Install on-boot persistence for Cloud Key Gen 2 / UXG-Fiber
# Creates /data/on_boot.d script so the exporter + server start after reboot/firmware update

set -euo pipefail

ON_BOOT_DIR="/data/on_boot.d"
SCRIPT_NAME="99-crowdsec-lists.sh"
INSTALL_DIR="/data/crowdsec-lists"

mkdir -p "$ON_BOOT_DIR" "$INSTALL_DIR"

cat > "$ON_BOOT_DIR/$SCRIPT_NAME" << 'EOF'
#!/bin/bash
# Auto-started by unifi-utilities / on_boot.d

LIST_DIR="/data/crowdsec-lists"
PORT=8081

# Ensure directory exists
mkdir -p "$LIST_DIR"

# Start list server in background if not already running
if ! pgrep -f "http.server $PORT" >/dev/null; then
  cd "$LIST_DIR"
  nohup python3 -m http.server "$PORT" --bind 0.0.0.0 >/var/log/crowdsec-lists-server.log 2>&1 &
fi

# Optional: trigger an immediate export if API key is configured
# Place your export logic or call export-crowdsec-lists.sh here
# Example (uncomment and set key):
# export CROWDSEC_API_KEY="your-key-here"
# /data/crowdsec-lists/export-crowdsec-lists.sh || true
EOF

chmod +x "$ON_BOOT_DIR/$SCRIPT_NAME"

echo "Installed $ON_BOOT_DIR/$SCRIPT_NAME"
echo "Copy your export script into $INSTALL_DIR and set the API key as needed."
echo "Reboot or run the script manually to start the server."
