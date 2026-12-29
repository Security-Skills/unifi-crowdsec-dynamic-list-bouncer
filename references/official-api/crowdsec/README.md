# CrowdSec Local API (LAPI) reference

Official Swagger 2.0 specification for the CrowdSec Local API.

- **Source**: https://github.com/crowdsecurity/crowdsec/blob/master/pkg/models/localapi_swagger.yaml
- **Hosted docs**: https://crowdsecurity.github.io/api_doc/lapi/
- **Pulled**: 2026-12-29

## Relevant for this project

The exporter primarily uses:

- `GET /v1/decisions/stream?startup=true` — full decision dump (bouncer API key)
- `GET /v1/decisions` — filtered query (scope, type, ip, etc.)

Authentication for bouncers/remediation components is via the `X-Api-Key` header (created with `cscli bouncers add`).
