#!/bin/bash
# Attendre que WUD réponde, puis que la première passe de vérification des 3
# conteneurs de démo soit terminée, avant d'enregistrer la session de connexion.
set -e

for i in $(seq 1 60); do
  curl -sf http://localhost:3000/ >/dev/null && break
  sleep 2
done

for i in $(seq 1 60); do
  ready=$(curl -s -u admin:demo-captures-2026 http://localhost:3000/api/containers | python3 -I -c "
import json, sys
data = json.load(sys.stdin)
names = {'web-frontend', 'cache-redis', 'base-postgres'}
print(sum(1 for c in data if c.get('name') in names and c.get('updateAvailable') is not None))
" 2>/dev/null || echo 0)
  [ "$ready" = "3" ] && break
  sleep 3
done

# Formulaire Vuetify sans id dédié : on remplit les deux premiers champs visibles,
# après avoir laissé le temps à l'app Vue de monter le composant de login.
/opt/shots-venv/bin/python3 -I - <<'PY'
import sys
from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    b = p.chromium.launch()
    ctx = b.new_context(viewport={"width": 1440, "height": 900})
    pg = ctx.new_page()
    pg.goto("http://localhost:3000/", wait_until="networkidle")
    try:
        pg.wait_for_selector("input:visible", timeout=15000)
    except Exception:
        print(f"DEBUG url={pg.url!r}", file=sys.stderr)
        print(f"DEBUG body={pg.inner_text('body')[:1000]!r}", file=sys.stderr)
        raise
    fields = pg.locator("input:visible").all()
    if len(fields) < 2:
        print(f"DEBUG url={pg.url!r} nb_champs={len(fields)}", file=sys.stderr)
        print(f"DEBUG body={pg.inner_text('body')[:1000]!r}", file=sys.stderr)
        raise SystemExit("pas assez de champs de connexion visibles")
    fields[0].fill("admin")
    fields[1].fill("demo-captures-2026")
    pg.get_by_role("button", name="Login").click()
    pg.wait_for_timeout(2000)
    ctx.storage_state(path="/opt/shots/auth/whats-up-docker-image-update-alerts.json")
    b.close()
PY
