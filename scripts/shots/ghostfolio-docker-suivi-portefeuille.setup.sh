#!/bin/bash
# Compte admin (security token, pas de mot de passe) via Playwright, puis données de
# démo (2 comptes, 3 positions manuelles) injectées par l'API avec le token obtenu.
set -euo pipefail
BASE=http://localhost:3333

# Les migrations Prisma + le seed tournent avant que l'API ne réponde : ça peut
# dépasser largement la minute sur un runner chargé.
ready=0
for i in $(seq 1 90); do
  if curl -sf -o /dev/null "$BASE/api/v1/health"; then
    ready=1
    break
  fi
  sleep 3
done
if [ "$ready" -ne 1 ]; then
  echo "Ghostfolio n'a jamais répondu sur /api/v1/health" >&2
  exit 1
fi

TOKEN=$(/opt/shots-venv/bin/python3 - <<'PY'
from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    b = p.chromium.launch()
    ctx = b.new_context(
        viewport={"width": 1440, "height": 900},
        permissions=["clipboard-read", "clipboard-write"],
    )
    pg = ctx.new_page()
    pg.goto("http://localhost:3333/", wait_until="networkidle")
    pg.get_by_text("Get Started").first.click()
    pg.get_by_role("button", name="Create Account").click()
    dialog = pg.get_by_role("dialog")
    dialog.get_by_role("checkbox").click()
    dialog.get_by_role("button", name="Continue").click()
    dialog.get_by_role("button", name="Copy to clipboard").click()
    pg.wait_for_timeout(500)
    dialog.get_by_role("button", name="Create Account").click()
    pg.wait_for_url(lambda u: "register" not in u, timeout=20000)
    pg.wait_for_timeout(1500)
    token = pg.evaluate("localStorage.getItem('auth-token')")
    ctx.storage_state(path="/opt/shots/auth/ghostfolio-docker-suivi-portefeuille.json")
    b.close()
    print(token)
PY
)

if [ -z "$TOKEN" ] || [ "$TOKEN" = "None" ]; then
  echo "pas de jeton d'authentification récupéré" >&2
  exit 1
fi

AUTH="Authorization: Bearer $TOKEN"

# Devise de base en EUR : sinon Ghostfolio tente de convertir depuis EUR vers
# USD (devise par défaut) et échoue sans accès sortant vers un fournisseur de
# taux de change, laissant les montants à 0 dans le tableau de bord.
curl -sS -X PUT "$BASE/api/v1/user/setting" -H "$AUTH" -H "Content-Type: application/json" \
  -d '{"baseCurrency":"EUR"}' > /dev/null

# Supprime le compte par défaut créé à l'inscription ("My Account", 0 USD) :
# sinon il traîne dans la liste des comptes de la capture.
DEFAULT_ACC=$(curl -sS "$BASE/api/v1/accounts" -H "$AUTH" \
  | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["accounts"][0]["id"])')
curl -sS -X DELETE "$BASE/api/v1/accounts/$DEFAULT_ACC" -H "$AUTH" > /dev/null

create_account() {
  curl -sS -X POST "$BASE/api/v1/accounts" -H "$AUTH" -H "Content-Type: application/json" -d "$1"
}

ACC1_JSON=$(create_account '{"name":"Compte-titres","currency":"EUR","platformId":null,"balance":1800}')
echo "$ACC1_JSON"
ACC2_JSON=$(create_account '{"name":"Portefeuille Crypto","currency":"EUR","platformId":null,"balance":450}')
echo "$ACC2_JSON"

ACC1=$(echo "$ACC1_JSON" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
ACC2=$(echo "$ACC2_JSON" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')

S1=$(python3 -c 'import uuid; print(uuid.uuid4())')
S2=$(python3 -c 'import uuid; print(uuid.uuid4())')
S3=$(python3 -c 'import uuid; print(uuid.uuid4())')

IMPORT_JSON=$(python3 - "$ACC1" "$ACC2" "$S1" "$S2" "$S3" <<'PY'
import json, sys

acc1, acc2, s1, s2, s3 = sys.argv[1:6]
payload = {
    "assetProfiles": [
        {"dataSource": "MANUAL", "symbol": s1, "currency": "EUR",
         "name": "ETF Actions Monde", "assetClass": "EQUITY", "assetSubClass": "ETF"},
        {"dataSource": "MANUAL", "symbol": s2, "currency": "EUR",
         "name": "Action Nautilia SA", "assetClass": "EQUITY", "assetSubClass": "STOCK"},
        {"dataSource": "MANUAL", "symbol": s3, "currency": "EUR",
         "name": "Portefeuille Bitcoin", "assetClass": "LIQUIDITY", "assetSubClass": "CRYPTOCURRENCY"}
    ],
    "activities": [
        {"accountId": acc1, "dataSource": "MANUAL", "symbol": s1, "type": "BUY",
         "date": "2025-02-10T00:00:00.000Z", "currency": "EUR",
         "quantity": 40, "unitPrice": 92.30, "fee": 5},
        {"accountId": acc1, "dataSource": "MANUAL", "symbol": s1, "type": "BUY",
         "date": "2025-07-05T00:00:00.000Z", "currency": "EUR",
         "quantity": 15, "unitPrice": 101.80, "fee": 5},
        {"accountId": acc1, "dataSource": "MANUAL", "symbol": s2, "type": "BUY",
         "date": "2025-04-18T00:00:00.000Z", "currency": "EUR",
         "quantity": 12, "unitPrice": 214.50, "fee": 8},
        {"accountId": acc2, "dataSource": "MANUAL", "symbol": s3, "type": "BUY",
         "date": "2025-09-02T00:00:00.000Z", "currency": "EUR",
         "quantity": 0.4, "unitPrice": 48500, "fee": 12}
    ]
}
print(json.dumps(payload))
PY
)

IMPORT_RESULT=$(curl -sS -X POST "$BASE/api/v1/import" -H "$AUTH" -H "Content-Type: application/json" -d "$IMPORT_JSON")
echo "$IMPORT_RESULT"
echo "$IMPORT_RESULT" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert len(d.get("activities", [])) == 4, d'

# Le graphique de la page d'accueil (Overview) lit /api/v2/portfolio/performance,
# calculé en tâche de fond après l'import : on attend une valeur non nulle avant
# de laisser shot-scraper capturer, sinon la capture tombe sur "0.00" pendant
# que le calcul tourne encore.
for i in $(seq 1 20); do
  VALUE=$(curl -sS "$BASE/api/v2/portfolio/performance?range=max" -H "$AUTH" \
    | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("performance",{}).get("currentValueInBaseCurrency",0))' 2>/dev/null || echo 0)
  python3 -c "import sys; sys.exit(0 if float('$VALUE' or 0) > 0 else 1)" && break
  sleep 1
done
