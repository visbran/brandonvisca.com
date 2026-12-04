#!/bin/bash
# Le compte admin est déjà créé par INIT_*. On attend que l'interface réponde,
# on crée quelques clients de démo via l'API, puis on se connecte pour enregistrer
# la session de shot-scraper.
set -euo pipefail

for i in $(seq 1 60); do
  curl -sf -o /dev/null http://localhost:51821/login && break
  sleep 2
done

AUTH="demo-admin:demo-captures-2026"
curl -sf -u "$AUTH" -X POST http://localhost:51821/api/client \
  -H "Content-Type: application/json" \
  -d '{"name":"Telephone-Perso","expiresAt":null}' >/dev/null
curl -sf -u "$AUTH" -X POST http://localhost:51821/api/client \
  -H "Content-Type: application/json" \
  -d '{"name":"Laptop-Voyage","expiresAt":"2027-06-01"}' >/dev/null
curl -sf -u "$AUTH" -X POST http://localhost:51821/api/client \
  -H "Content-Type: application/json" \
  -d '{"name":"Tablette-Salon","expiresAt":null}' >/dev/null
curl -sf -u "$AUTH" -X POST http://localhost:51821/api/client \
  -H "Content-Type: application/json" \
  -d '{"name":"Raspberry-Homelab","expiresAt":"2028-01-01"}' >/dev/null

/opt/shots-venv/bin/python3 - <<'PY'
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    b = p.chromium.launch(); ctx = b.new_context(viewport={"width": 1440, "height": 900}); pg = ctx.new_page()
    pg.goto("http://localhost:51821/login", wait_until="networkidle")
    pg.wait_for_selector("input[name='username']", timeout=20000)
    pg.fill("input[name='username']", "demo-admin")
    pg.fill("input[name='password']", "demo-captures-2026")
    pg.keyboard.press("Enter")
    pg.wait_for_url(lambda u: "/login" not in u, timeout=20000)
    pg.wait_for_timeout(1500)
    ctx.storage_state(path="/opt/shots/auth/wg-easy-docker-vpn-wireguard-interface-web.json")
    b.close()
PY
