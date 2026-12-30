#!/bin/bash
# Attendre Grafana : /api/health répond "ok" bien avant la fin des migrations SQLite
# du premier démarrage (plusieurs minutes), donc on attend plutôt que /login rende
# vraiment sa page, ce qui est le même chemin de code que le navigateur emprunte.
# On génère ensuite du trafic sur les conteneurs de démo pour qu'Alloy ait des
# lignes à pousser vers Loki, puis on enregistre la session Grafana.
set -e
ready=""
for i in $(seq 1 180); do
  if curl -sf http://localhost:3000/login >/dev/null 2>&1; then ready=1; break; fi
  sleep 3
done
[ -n "$ready" ] || { echo "Grafana jamais prêt" >&2; exit 1; }
docker exec web-frontend sh -c 'for i in $(seq 1 10); do wget -q -O /dev/null http://localhost/; done' 2>/dev/null || true
docker exec cache-redis sh -c 'redis-cli set demo ok >/dev/null; redis-cli get demo >/dev/null' 2>/dev/null || true
sleep 20

/opt/shots-venv/bin/python3 - <<'PY'
import time
from playwright.sync_api import sync_playwright
with sync_playwright() as p:
    b = p.chromium.launch(); ctx = b.new_context(viewport={"width": 1440, "height": 900}); pg = ctx.new_page()
    for attempt in range(3):
        try:
            pg.goto("http://localhost:3000/login", wait_until="networkidle")
            break
        except Exception:
            if attempt == 2:
                raise
            time.sleep(5)
    # Grafana est une SPA : le formulaire se monte en React après le "networkidle" du chargement initial.
    pg.wait_for_selector("input[type='password']:visible", timeout=30000)
    f = pg.locator("input:visible").all(); f[0].fill("admin"); f[1].fill("demo-captures-2026")
    pg.keyboard.press("Enter"); pg.wait_for_url(lambda u: "/login" not in u, timeout=20000)
    pg.wait_for_timeout(1500)
    ctx.storage_state(path="/opt/shots/auth/loki-docker-centraliser-logs-conteneurs.json"); b.close()
PY
