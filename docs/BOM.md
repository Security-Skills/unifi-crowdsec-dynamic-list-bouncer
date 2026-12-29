# Bill of Materials (BOM)

Items required by this project that are **not** native to UniFi OS / Cloud Key Gen 2 / UXG-Fiber.

## Software / Tools

| Component | Purpose | Typically pre-installed? | Notes |
|-----------|---------|--------------------------|-------|
| **CrowdSec** (engine + Local API) | Source of decisions / ban list | No | Must be installed and running somewhere reachable (same device or another host on the network). Generate a bouncer API key with `cscli bouncers add`. |
| **curl** | Pull decisions from CrowdSec LAPI | Usually yes | Used by `export-crowdsec-lists.sh`. |
| **jq** | Parse JSON decision stream | Usually **no** | Required by the exporter. Install via `apt` / `opkg` / whatever package manager is available on the UniFi OS version. |
| **python3** | Local HTTP server for the list files | Usually yes | Only the standard-library `http.server` module is used (`python3 -m http.server`). No extra packages needed. |

## Optional / Recommended

| Component | Purpose | Notes |
|-----------|---------|-------|
| Self-signed or existing UniFi certificate | Serve lists over HTTPS | Not required (HTTP works), but recommended if the Cloud Key / gateway is not fully trusted. Can reuse the device’s existing cert or generate a self-signed one. |
| Persistent storage under `/data` | Survive reboots and firmware updates | Native to UniFi OS, but the scripts explicitly target `/data` so the lists and on-boot scripts persist. |

## Not required

- Any CrowdSec bouncer that injects into ipset/nftables (this project deliberately avoids that path).
- UniFi API client libraries (firewall-rule automation is not yet implemented).
- Docker, Go, Node.js, or other runtimes.

## Minimal install checklist (Cloud Key Gen 2 / UXG)

1. Ensure CrowdSec LAPI is reachable and you have a bouncer API key.
2. Confirm `curl` and `python3` are present.
3. Install `jq` if missing.
4. Place the scripts and (optionally) the API key under `/data`.
5. Use the on-boot installer so the server restarts after reboot/firmware update.
