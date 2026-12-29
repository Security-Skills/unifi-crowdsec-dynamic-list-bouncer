# unifi-crowdsec-dynamic-list-bouncer

Pull CrowdSec Local API (LAPI) decisions and serve them as plain-text files that UniFi Dynamic Network Lists can consume. Firewall rules are then created in UniFi that reference those lists.

This approach avoids the capacity limits of traditional ipset-based CrowdSec bouncers on UniFi gateways (especially UXG-Fiber and similar hardware) and reduces direct API usage against the UniFi controller.

## Why this project

UniFi gateways have hard limits on the number of entries that can be loaded into ipset/iptables-based firewall rules. Traditional CrowdSec UniFi bouncers hit those limits when the ban list grows large (tens of thousands of IPs).

UniFi Network 11 introduced **Dynamic Network Lists**:
- Up to 100,000 entries per list
- Up to 500,000 entries total across lists
- Lists are pulled from a URL (HTTP or HTTPS) on a schedule (24/48/72 hours)
- Firewall policies can reference the lists natively

This project takes advantage of that feature:

1. A lightweight exporter queries CrowdSec LAPI and writes plain-text IP (and optionally domain) lists.
2. A small local HTTP server serves those files.
3. UniFi Dynamic Network Lists point at the local URLs.
4. Firewall rules reference the Dynamic Lists instead of (or in addition to) classic ipset rules.

The result is higher capacity, fewer UniFi API calls, and the ability to run the exporter + server on a Cloud Key Gen 2 or the gateway itself with persistence across reboots and firmware updates.

## Architecture

```
CrowdSec LAPI
     │
     ▼
export-crowdsec-lists.sh   (pull decisions → plain-text files)
     │
     ▼
/data/crowdsec-lists/*.txt
     │
     ▼
serve-lists.sh             (local HTTP server)
     │
     ▼
UniFi Dynamic Network Lists (URL pull)
     │
     ▼
Firewall policies that reference the lists
```

## Hardware targets

- Cloud Key Gen 2 / Gen 2 Plus (preferred for the exporter + server)
- UXG-Fiber (can also run the scripts if desired)
- Works with any UniFi gateway that supports Dynamic Network Lists (Network 11+)

## Repository layout

- `scripts/` — exporter, HTTP server, and UniFi OS persistence installer
- `references/official-api/` — UniFi Network, Site Manager, and CrowdSec LAPI API references
- `references/official-api/llms.txt` — current UniFi developer index

## Quick start (high level)

1. Generate a CrowdSec bouncer API key:
   ```bash
   sudo cscli bouncers add unifi-list-exporter
   ```
2. Configure `scripts/config.example.env` (or export the variables).
3. Run the exporter to generate the lists.
4. Start the local server (or use the on-boot installer for persistence).
5. In UniFi, create Dynamic Network Lists that point at the local URLs (e.g. `http://<cloudkey-ip>:8081/crowdsec-v4-1.txt`).
6. Create firewall policies that use those lists.

See the scripts for details and comments.

## Status

Early-stage. Core exporter and server scripts are present. Firewall-rule automation via the UniFi API is planned but not yet implemented.

## License

MIT (add a LICENSE file if desired)
