#!/bin/bash
# Upload the data.pocketbothy.com redirect Worker (infra/data-redirect.js) as script "bothy-data"
# through the Cloudflare API (no wrangler: it writes config files into the repo).
#   scripts/worker-deploy.sh            upload the script (reachable at bothy-data.<subdomain>.workers.dev)
#   scripts/worker-deploy.sh --domain   also attach data.pocketbothy.com (detach the R2 custom domain first)
set -euo pipefail
set -a; . ~/.config/bothy-cloudflare.env; set +a
API=https://api.cloudflare.com/client/v4/accounts/$CLOUDFLARE_ACCOUNT_ID
H=(-H "Authorization: Bearer $CLOUDFLARE_API_TOKEN")
JS=$(dirname "$0")/../infra/data-redirect.js
curl -s "${H[@]}" -X PUT "$API/workers/scripts/bothy-data" \
  -F 'metadata={"main_module":"data-redirect.js","compatibility_date":"2026-12-01"};type=application/json' \
  -F "data-redirect.js=@$JS;filename=data-redirect.js;type=application/javascript+module" \
  | python3 -c 'import sys,json; j=json.load(sys.stdin); print("upload", j["success"], j["errors"])'
curl -s "${H[@]}" -X POST "$API/workers/scripts/bothy-data/subdomain" -H 'Content-Type: application/json' \
  -d '{"enabled":true}' | python3 -c 'import sys,json; print("workers.dev", json.load(sys.stdin)["success"])'
if [ "${1:-}" = --domain ]; then
  ZONE=$(curl -s "${H[@]}" "https://api.cloudflare.com/client/v4/zones?name=pocketbothy.com" | python3 -c 'import sys,json; print(json.load(sys.stdin)["result"][0]["id"])')
  curl -s "${H[@]}" -X PUT "$API/workers/domains" -H 'Content-Type: application/json' \
    -d "{\"hostname\":\"data.pocketbothy.com\",\"service\":\"bothy-data\",\"zone_id\":\"$ZONE\",\"environment\":\"production\"}" \
    | python3 -c 'import sys,json; j=json.load(sys.stdin); print("domain", j["success"], j["errors"])'
fi
