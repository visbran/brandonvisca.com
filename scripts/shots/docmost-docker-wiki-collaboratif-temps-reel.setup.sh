#!/bin/bash
# Instance jetable : voir docmost-docker-wiki-collaboratif-temps-reel.compose.yml
# Crée le compte propriétaire via le formulaire /setup/register (seule façon d'obtenir
# un workspace : la route API équivalente est gardée par SetupGuard, qui exige l'absence
# totale de workspace), puis injecte des pages de démo via l'API REST avec le jeton
# récupéré dans le cookie de session Playwright.
set -euo pipefail
BASE=http://localhost:3000

for i in $(seq 1 60); do
  curl -sf -o /dev/null "$BASE/api/health" && break
  sleep 3
done

/opt/shots-venv/bin/python3 - <<'PY'
import json
import urllib.error
import urllib.request

from playwright.sync_api import sync_playwright

BASE = "http://localhost:3000"
NAME = "Équipe Wiki"
EMAIL = "wiki@example.com"
PASSWORD = "Demo-Captures-2026!"
WORKSPACE = "Documentation"

GUIDE_MD = """# Guide de contribution au wiki

Merci de suivre ces quelques règles avant de publier une page dans cet espace.

## Avant de publier

- [ ] Relire une fois à voix haute
- [ ] Vérifier les liens internes vers les autres pages
- [x] Ajouter le label correspondant à l'espace

## Ton et structure

Privilégie des phrases courtes et des **listes** plutôt que de longs paragraphes. Un lecteur pressé doit trouver l'information utile en moins de 30 secondes.

> Une page qui n'est jamais relue finit toujours par devenir fausse.

### Exemple de commande à documenter

```bash
docker compose logs -f docmost
```

N'oublie pas de préciser le contexte : sur quel serveur, pour quel usage, et depuis quelle version.
"""

RUNBOOK_MD = """# Runbook : panne du switch principal

## Symptômes

- Perte de connectivité sur le VLAN serveurs
- Les switches d'accès ne remontent plus dans le monitoring

## Étapes de diagnostic

1. Vérifier l'alimentation du switch principal (baie 2, U18)
2. Contrôler les LED des ports uplink
3. Tester l'agrégation LACP depuis le coeur de réseau

## Procédure de basculement

- [ ] Basculer le trafic sur le switch de secours
- [ ] Prévenir l'astreinte réseau
- [x] Ouvrir un ticket d'incident

> Coordonnées d'astreinte à jour dans l'espace Onboarding.
"""

ONBOARDING_MD = """# Accès de démarrage

Bienvenue dans l'équipe. Voici les premières étapes avant ta première astreinte.

## À demander dès le premier jour

- [ ] Accès au gestionnaire de mots de passe
- [ ] Accès au dépôt Git de l'infrastructure
- [ ] Inscription à l'astreinte réseau

## Premiers tickets

Commence par les tickets marqués **bon-premier-ticket** dans le suivi de projet.
"""

with sync_playwright() as p:
    browser = p.chromium.launch()
    ctx = browser.new_context(viewport={"width": 1440, "height": 900})
    page = ctx.new_page()

    page.goto(f"{BASE}/setup/register", wait_until="networkidle")
    page.fill("#workspaceName", WORKSPACE)
    page.fill("#name", NAME)
    page.fill("#email", EMAIL)
    page.locator('input[type="password"]').first.fill(PASSWORD)
    page.locator('button[type="submit"]').first.click()
    page.wait_for_url(lambda u: "/setup" not in u, timeout=20000)
    page.wait_for_timeout(1500)

    token = next(c["value"] for c in ctx.cookies() if c["name"] == "authToken")

    def api(path, payload):
        req = urllib.request.Request(
            f"{BASE}/api{path}",
            data=json.dumps(payload).encode(),
            headers={
                "Authorization": f"Bearer {token}",
                "Content-Type": "application/json",
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=20) as resp:
                result = json.loads(resp.read())
        except urllib.error.HTTPError as exc:
            raise RuntimeError(f"{path} -> {exc.code} {exc.read().decode(errors='replace')}")
        # Toutes les réponses de l'API Docmost sont enveloppées dans {"data": ...}.
        if isinstance(result, dict) and "data" in result:
            return result["data"]
        return result

    spaces = api("/spaces/", {})
    if isinstance(spaces, list):
        space_items = spaces
    elif isinstance(spaces.get("items"), list):
        space_items = spaces["items"]
    else:
        raise RuntimeError(f"forme de réponse inattendue pour /spaces/ : {spaces}")
    general_id = space_items[0]["id"]

    infra = api(
        "/spaces/create",
        {
            "name": "Infrastructure",
            "slug": "infrastructure",
            "description": "Runbooks et procédures réseau",
        },
    )
    onboarding = api(
        "/spaces/create",
        {
            "name": "Onboarding",
            "slug": "onboarding",
            "description": "Accès et premiers pas pour les nouveaux arrivants",
        },
    )

    guide = api(
        "/pages/create",
        {
            "spaceId": general_id,
            "title": "Guide de contribution",
            "format": "markdown",
            "content": GUIDE_MD,
        },
    )
    runbook = api(
        "/pages/create",
        {
            "spaceId": infra["id"],
            "title": "Runbook : panne du switch principal",
            "format": "markdown",
            "content": RUNBOOK_MD,
        },
    )
    api(
        "/pages/create",
        {
            "spaceId": onboarding["id"],
            "title": "Accès de démarrage",
            "format": "markdown",
            "content": ONBOARDING_MD,
        },
    )

    # Revisite la page du guide pour que la session enregistrée ne pointe pas sur
    # l'écran de setup au moment où shot-scraper la réutilisera.
    page.goto(f"{BASE}/s/general/p/{guide['slugId']}", wait_until="networkidle")
    page.wait_for_timeout(1500)

    ctx.storage_state(
        path="/opt/shots/auth/docmost-docker-wiki-collaboratif-temps-reel.json"
    )
    browser.close()

with open("/tmp/docmost-shots-slugs.json", "w") as f:
    json.dump({"guide": guide["slugId"], "runbook": runbook["slugId"]}, f)
PY

GUIDE_SLUG=$(python3 -c "import json;print(json.load(open('/tmp/docmost-shots-slugs.json'))['guide'])")
RUNBOOK_SLUG=$(python3 -c "import json;print(json.load(open('/tmp/docmost-shots-slugs.json'))['runbook'])")
test -n "$GUIDE_SLUG" || { echo "ÉCHEC : slug du guide vide" >&2; exit 1; }
test -n "$RUNBOOK_SLUG" || { echo "ÉCHEC : slug du runbook vide" >&2; exit 1; }
sed -i "s#__GUIDE_SLUG__#${GUIDE_SLUG}#" shots.yml
sed -i "s#__RUNBOOK_SLUG__#${RUNBOOK_SLUG}#" shots.yml
