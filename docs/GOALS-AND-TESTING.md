# Goals and Testing Plan

## Project Goals

1. **Pull CrowdSec decisions** via LAPI and export them as plain-text IP lists (sharded at 99,999 entries).
2. **Serve the lists locally** so UniFi Dynamic Network Lists can pull them by URL.
3. **Keep the exporter + server persistent** across reboots and firmware updates on Cloud Key Gen 2 / UXG-Fiber.
4. **Reference the lists from UniFi firewall policies** without hitting ipset capacity limits.
5. **Minimize UniFi API usage** — prefer Dynamic Network List URL pulls over repeated API writes.
6. **Support both HTTP (initial testing) and HTTPS (production)**.
7. **Optional: trigger Dynamic Network List refresh on demand** instead of waiting for the 24/48/72-hour schedule.

## Testing Plan

### Phase 1 — HTTP (manual validation)

**Goal**: Confirm the full path works with plain HTTP before adding TLS.

| Step | Action | Success criteria |
|------|--------|------------------|
| 1.1 | On the Cloud Key / UXG, confirm `curl`, `jq`, and `python3` are available. Install `jq` if missing. | All three commands run. |
| 1.2 | Generate a CrowdSec bouncer API key (`cscli bouncers add unifi-list-exporter`) and place it in a mode-600 file or export it as `CROWDSEC_API_KEY`. | Key exists and is not world-readable. |
| 1.3 | Copy the scripts to a persistent location (e.g. `/data/crowdsec-lists/`). | Files are present under `/data`. |
| 1.4 | Run `export-crowdsec-lists.sh` manually with the API key set. | One or more `*.txt` files appear containing IPv4 addresses, one per line. |
| 1.5 | Start `serve-lists.sh` (or `python3 -m http.server 8081`) bound to the list directory. | `curl http://127.0.0.1:8081/<list>.txt` returns the file contents. |
| 1.6 | From another host on the LAN, confirm the lists are reachable (e.g. `curl http://<cloudkey-ip>:8081/crowdsec-v4-1.txt`). | File downloads successfully. |
| 1.7 | In UniFi Network UI, create a Dynamic Network List that points at the HTTP URL. | List is created and shows a successful (or pending) pull. |
| 1.8 | Create a firewall policy that references the Dynamic Network List. | Policy is saved and the list is attached. |
| 1.9 | Trigger or wait for a list refresh and verify the entry count in UniFi matches the file. | Entry count is non-zero and consistent with the exported file. |

### Phase 2 — HTTPS

**Goal**: Serve the lists over HTTPS so UniFi does not warn about insecure URLs.

| Step | Action | Success criteria |
|------|--------|------------------|
| 2.1 | Decide certificate source: reuse the Cloud Key’s existing cert, or generate a self-signed cert (with SAN for the Cloud Key IP/hostname). | Cert + key files exist and are readable by the server process. |
| 2.2 | Replace the plain `python3 -m http.server` with a small HTTPS server (or nginx/caddy if preferred) that uses the certificate. | `curl -k https://127.0.0.1:8443/<list>.txt` succeeds. |
| 2.3 | Update the UniFi Dynamic Network List URL to the HTTPS endpoint. | UniFi accepts the URL (self-signed may require trusting the cert or using `-k` equivalent). |
| 2.4 | Confirm list refresh still works and entry counts remain correct. | No TLS errors in UniFi logs; list populates. |

### Phase 3 — On-demand Dynamic Network List refresh

**Goal**: Trigger a list pull from UniFi without waiting for the scheduled interval.

| Step | Action | Success criteria |
|------|--------|------------------|
| 3.1 | Inspect the UniFi Network API (v11.1.65) and Site Manager API for endpoints related to Dynamic Network Lists / traffic-matching lists. Look for update, refresh, or force-sync operations. | Candidate endpoint(s) identified. |
| 3.2 | Test the candidate endpoint(s) with `curl` against the local UniFi API (or via Site Manager) using an API key. | HTTP 200/204 and the list’s last-updated timestamp changes. |
| 3.3 | If no dedicated refresh endpoint exists, test whether updating the list object (e.g. re-PUT the same URL) forces a re-pull. | List is re-fetched. |
| 3.4 | Wrap the working call in a small script that can be run after the exporter finishes. | Manual or cron invocation refreshes the list. |
| 3.5 | Document the exact API call (method, path, headers, body) in this repo. | Future automation can reuse the call. |

### Phase 4 — Persistence, rebuild & self-heal

| Step | Action | Success criteria |
|------|--------|------------------|
| 4.1 | Place the CrowdSec API key in `/data/crowdsec-lists/api-key` (mode 600). | File exists and is not world-readable. |
| 4.2 | Run `install-unifi-persistence.sh` (from the scripts directory so it copies the exporter). | `/data/on_boot.d/99-crowdsec-lists.sh` is created and executable. |
| 4.3 | Reboot the Cloud Key / UXG (or run the on-boot script manually). | Log shows package checks, exporter run, delay, self-check, and server start. |
| 4.4 | Confirm list files under `/data/crowdsec-lists/` contain data after boot. | At least one `crowdsec-v4-*.txt` has > 0 lines. |
| 4.5 | (Optional) Force an empty state and reboot again to verify self-heal re-runs the exporter. | Second exporter run occurs and lists are repopulated. |
| 4.6 | After a firmware update, confirm the on-boot script still runs and rebuilds missing packages. | `jq` (etc.) is reinstalled if wiped; server and lists come back. |

The on-boot script now:
- Reinstalls `curl`, `jq`, and `python3` if missing (apt or opkg).
- Runs the exporter using the key from `/data/crowdsec-lists/api-key`.
- Waits 15 seconds, then checks that list files contain data.
- Re-runs the exporter up to 2 more times if the files are empty.
- Starts the HTTP server.

## Open questions / risks

- Does UniFi Dynamic Network List refresh honor a custom interval shorter than 24 h, or is the schedule fixed?
- Will UniFi accept a self-signed certificate without manual trust, or must the cert be added to the controller’s trust store?
- Are there rate limits or lockout behaviors on the local UniFi API when repeatedly updating list objects?
- On UXG-Fiber, is `/data` large enough and writable for the list files + on-boot scripts?

## References

- UniFi Network API: `references/official-api/network/v11.1.65/`
- UniFi Site Manager API: `references/official-api/site-manager/v1.0.0/`
- CrowdSec LAPI: `references/official-api/crowdsec/localapi_swagger.yaml`
- Scripts: `scripts/`
