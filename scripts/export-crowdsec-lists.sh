#!/bin/bash
# Export CrowdSec decisions to plain-text IP lists for UniFi Dynamic Network Lists
# Requires: curl, jq, and a bouncer API key

set -euo pipefail

# Configuration (override via environment or edit here)
LAPI_URL="${LAPI_URL:-http://127.0.0.1:8080}"
API_KEY="${CROWDSEC_API_KEY:-}"
OUTPUT_DIR="${OUTPUT_DIR:-/data/crowdsec-lists}"
MAX_PER_FILE=99999

if [[ -z "$API_KEY" ]]; then
  echo "Error: Set CROWDSEC_API_KEY environment variable" >&2
  exit 1
fi

mkdir -p "$OUTPUT_DIR"

# Pull full decision list (stream mode with startup=true for initial full dump)
RAW=$(curl -sf -H "X-Api-Key: $API_KEY" \
  "${LAPI_URL}/v1/decisions/stream?startup=true" || true)

if [[ -z "$RAW" ]]; then
  echo "Failed to fetch from LAPI" >&2
  exit 1
fi

# Extract IPv4 bans (adjust filters as needed)
IPS=$(echo "$RAW" | jq -r '.new[]? | select(.type=="ban" and .scope=="Ip" and (.value | test("^[0-9.]+$"))) | .value' | sort -u)

if [[ -z "$IPS" ]]; then
  echo "No IPv4 bans found"
  exit 0
fi

# Split into files of <= MAX_PER_FILE
count=0
file_num=1
current_file="$OUTPUT_DIR/crowdsec-v4-$file_num.txt"
> "$current_file"

while IFS= read -r ip; do
  echo "$ip" >> "$current_file"
  ((count++)) || true
  if (( count >= MAX_PER_FILE )); then
    count=0
    ((file_num++))
    current_file="$OUTPUT_DIR/crowdsec-v4-$file_num.txt"
    > "$current_file"
  fi
done <<< "$IPS"

echo "Exported $(echo "$IPS" | wc -l) IPs into $file_num file(s) under $OUTPUT_DIR"
