---
title: "Ghostfolio Docker : suivre ton patrimoine sans donner tes données"
description: "Déployer Ghostfolio Docker avec PostgreSQL et Redis pour suivre tes investissements et ton patrimoine sans dépendre d'un cloud tiers."
pubDatetime: "2026-12-11T11:02:14+01:00"
modDatetime: "2026-12-10T08:00:00.000Z"
author: Brandon
tags:
  - auto-hebergement
  - base-de-donnees
  - sauvegarde
  - reverse-proxy
  - intermediaire
featured: false
draft: false
focusKeyword: ghostfolio docker
faqs:
  - question: "Ghostfolio est-il vraiment gratuit en version auto-hébergée ?"
    answer: "Oui. Le code est sous licence AGPL-3.0, l'auto-hébergement ne coûte rien et n'a aucune limite de comptes ou de transactions. Seule l'offre cloud Ghostfolio Premium est payante, et elle reste optionnelle."
  - question: "Combien de ressources consomme Ghostfolio Docker sur un petit serveur ?"
    answer: "Le strict minimum tourne avec 1 vCPU et 512 Mo de RAM pour les trois conteneurs (app, Postgres, Redis). Pour un usage confortable au quotidien, compte plutôt 1 Go de RAM et 5 Go de disque."
  - question: "Comment importer mes transactions existantes dans Ghostfolio ?"
    answer: "Via l'import au format JSON ou CSV depuis l'interface, ou directement par l'API publique si tu as déjà un export structuré depuis ton ancien outil de suivi de portefeuille."
---
> 💡 **TL;DR**
> - Ghostfolio est un gestionnaire de patrimoine open source (AGPL-3.0) qui calcule performance, dividendes et répartition de ton portefeuille sans remonter tes données chez un tiers
> - Déploiement en trois conteneurs avec Ghostfolio Docker : l'app, PostgreSQL et Redis, pilotés par un seul fichier `.env`
> - Gratuit et sans limite en auto-hébergé, une offre cloud payante existe en option pour qui ne veut pas gérer de serveur

## Ghostfolio Docker : reprends la main sur le suivi de ton patrimoine

Tu utilises un tableur pour suivre tes actions, tes cryptos et ton PEA ? Ou pire, une appli mobile gratuite qui se paie en revendant la liste exacte de tes avoirs à des annonceurs ? Les deux approches ont un défaut commun : soit c'est fastidieux à maintenir, soit tes données financières les plus sensibles finissent sur des serveurs que tu ne contrôles pas.

**Ghostfolio** règle ce dilemme. C'est un gestionnaire de patrimoine open source que tu héberges toi-même, qui calcule la performance réelle de ton portefeuille (dividendes inclus), qui gère plusieurs comptes et plusieurs devises, et qui ne partage rien avec personne. Avec **Ghostfolio Docker**, l'installation prend une vingtaine de minutes, et tes chiffres restent chez toi.

## Table des matières

## Qu'est-ce que Ghostfolio exactement

Avant de dérouler l'installation de Ghostfolio Docker, voyons ce que fait réellement le logiciel. Ghostfolio est développé et maintenu par l'organisation du même nom sur GitHub, en open source sous licence **AGPL-3.0**. Le projet rassemble plusieurs milliers d'étoiles sur GitHub et des mises à jour régulières, signe d'un développement actif plutôt que d'un dépôt abandonné. La stack technique est du TypeScript de bout en bout : Angular côté frontend, NestJS côté backend, Prisma pour l'accès à la base, PostgreSQL pour le stockage et Redis pour le cache.

![Tableau de bord Ghostfolio affichant la valeur totale du portefeuille, sa performance et ses positions](ghostfolio-docker-suivi-portefeuille-1.webp)

Côté fonctionnalités, le logiciel couvre large :

- **Suivi multi-comptes et multi-devises** : actions, ETF, cryptomonnaies, liquidités, immobilier en saisie manuelle. Tu regroupes tout dans un seul tableau de bord.
- **Calcul de performance réel** : rendement pondéré dans le temps, dividendes réinvestis inclus, sur des périodes allant d'aujourd'hui à la vie entière du portefeuille.
- **Analyse de répartition** : par secteur, par zone géographique, par type d'actif, pour repérer si tu es trop concentré sur une seule valeur ou un seul marché.
- **Import et export de transactions** aux formats JSON et CSV, pratique pour migrer depuis un tableur ou un autre outil.
- **Mode sombre et mode Zen**, une interface pensée pour consulter ses chiffres sans tableau de bord anxiogène plein de notifications.
- **API publique documentée**, avec authentification par security token, utile si tu veux brancher un script maison dessus.

Il existe une offre cloud, **Ghostfolio Premium**, qui finance le développement et donne accès à des sources de données supplémentaires sans que tu aies à gérer de serveur. Mais la version auto-hébergée reste **100 % gratuite et sans fonctionnalité bridée** pour l'usage personnel : c'est elle qu'on installe ici.

Si tu gères déjà un dossier de relevés bancaires et de factures scannées dans [Paperless-ngx](/paperless-ngx-docker-guide-auto-hebergement/), Ghostfolio devient le complément naturel : les documents d'un côté, les chiffres et la performance de l'autre.

## Installer Ghostfolio Docker avec Postgres et Redis

Le dépôt officiel de Ghostfolio Docker fournit un `docker-compose.yml` prêt à l'emploi avec trois services : l'application, PostgreSQL et Redis. Commence par créer un dossier dédié et y récupérer la configuration :

```bash
mkdir -p ~/ghostfolio && cd ~/ghostfolio
```

Crée un fichier `.env` à côté de ton futur `docker-compose.yml`. C'est ce fichier qui porte tous les secrets, donc chaque valeur par défaut doit être remplacée avant le premier démarrage :

```bash
# .env
COMPOSE_PROJECT_NAME=ghostfolio

REDIS_HOST=redis
REDIS_PORT=6379
REDIS_PASSWORD=change-moi-en-chaine-aleatoire

POSTGRES_DB=ghostfolio-db
POSTGRES_USER=ghostfolio
POSTGRES_PASSWORD=change-moi-aussi

ACCESS_TOKEN_SALT=colle-ici-une-chaine-aleatoire-longue
JWT_SECRET_KEY=colle-ici-une-autre-chaine-aleatoire-longue

DATABASE_URL=postgresql://${POSTGRES_USER}:${POSTGRES_PASSWORD}@postgres:5432/${POSTGRES_DB}?connect_timeout=300
```

⚠️ `ACCESS_TOKEN_SALT` et `JWT_SECRET_KEY` doivent être des chaînes aléatoires longues, jamais vides. Une variable laissée vide revient au même qu'une variable non définie pour Docker Compose, et Ghostfolio refuse de démarrer proprement dans ce cas. Génère-les avec `openssl rand -hex 32`.

Voici le `docker-compose.yml` correspondant, repris de la configuration officielle :

```yaml
services:
  ghostfolio:
    image: docker.io/ghostfolio/ghostfolio:latest
    container_name: ghostfolio
    restart: unless-stopped
    init: true
    env_file:
      - .env
    ports:
      - "3333:3333"
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    healthcheck:
      test: ["CMD-SHELL", "curl -f http://localhost:3333/api/v1/health"]
      interval: 10s
      timeout: 5s
      retries: 5

  postgres:
    image: docker.io/library/postgres:15-alpine
    container_name: gf-postgres
    restart: unless-stopped
    env_file:
      - .env
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -d ${POSTGRES_DB} -U ${POSTGRES_USER}"]
      interval: 10s
      timeout: 5s
      retries: 5
    volumes:
      - postgres:/var/lib/postgresql/data

  redis:
    image: docker.io/library/redis:8-alpine
    container_name: gf-redis
    restart: unless-stopped
    env_file:
      - .env
    command: >
      /bin/sh -c "redis-server --requirepass $${REDIS_PASSWORD}"
    healthcheck:
      test: ["CMD-SHELL", "redis-cli --pass ${REDIS_PASSWORD} ping | grep PONG"]
      interval: 10s
      timeout: 5s
      retries: 5

volumes:
  postgres:
```

Lance la stack :

```bash
docker compose up -d
```

Ghostfolio attend que Postgres et Redis passent en état `healthy` avant de démarrer, donc patiente une minute si tu vérifies trop vite. Suis les logs pour t'en assurer :

```bash
docker compose logs -f ghostfolio
```

Une fois le message de démarrage affiché, l'interface est accessible sur `http://IP_DU_SERVEUR:3333`.

### Avec un reverse proxy pour l'HTTPS

Exposer Ghostfolio directement sur Internet en HTTP n'a aucun sens pour un outil qui affiche la valeur exacte de ton patrimoine. Place un reverse proxy devant, par exemple avec Caddy :

```caddyfile
patrimoine.tondomaine.com {
    reverse_proxy localhost:3333
}
```

Si tu gères déjà plusieurs stacks Compose à la main, [Dockge](/dockge-docker-gestionnaire-stacks-compose/) te donne une interface web pour éditer et redémarrer ce genre de services sans ressortir le terminal à chaque ajustement.

## Configuration initiale et import de tes comptes

Ton instance Ghostfolio Docker tourne, reste à la configurer. Au premier accès, Ghostfolio te propose de créer ton compte. Le premier utilisateur créé reçoit automatiquement le rôle administrateur. Si tu veux activer la connexion par security token plutôt qu'un mot de passe classique, c'est une option à définir via les variables d'environnement avant ce premier lancement.

### Créer tes comptes et saisir tes positions

Dans l'interface, commence par créer un compte par courtier ou par banque : compte-titres, PEA, wallet crypto, livret. Pour chaque compte, choisis la devise de référence. Ghostfolio gère nativement le multi-devises, donc un compte en dollars et un compte en euros cohabitent sans souci dans le tableau de bord global.

![Liste des comptes Ghostfolio avec leurs soldes respectifs en euros](ghostfolio-docker-suivi-portefeuille-2.webp)

Ensuite, ajoute tes transactions une à une (achat, vente, dividende) ou utilise l'import en masse :

1. Exporte tes transactions depuis ton courtier ou ton tableur au format CSV
2. Mets-les en forme selon le modèle attendu par Ghostfolio (type d'opération, date, quantité, prix, devise)
3. Importe le fichier depuis le menu dédié de l'interface

L'import JSON est plus direct si tu migres depuis une autre instance Ghostfolio ou si tu génères le fichier via un script, puisqu'il reprend exactement la structure interne de l'application.

### Sources de prix et actualisation

Les cours sont récupérés automatiquement via Yahoo Finance pour les actions et ETF, et via CoinGecko pour les cryptomonnaies. Ces appels se font à intervalle régulier avec un délai d'expiration configurable (`REQUEST_TIMEOUT`, 3 secondes par défaut). Aucune clé API n'est obligatoire pour démarrer : les clés CoinGecko restent facultatives et servent surtout à éviter les limitations de l'API gratuite si ton portefeuille contient beaucoup de lignes crypto.

![Répartition du portefeuille Ghostfolio par type d'actif et par position](ghostfolio-docker-suivi-portefeuille-3.webp)

## Ghostfolio vs Actual Budget : lequel choisir

La question revient souvent une fois Ghostfolio Docker installé, parce que les deux outils sont open source, auto-hébergés et parlent d'argent. Mais ils ne répondent pas au même besoin.

| Critère | Ghostfolio | Actual Budget |
|---|---|---|
| Objectif | Suivi de patrimoine et performance d'investissement | Budget mensuel par enveloppes |
| Données suivies | Actions, ETF, crypto, liquidités | Dépenses, revenus, catégories |
| Calcul phare | Rendement pondéré, dividendes inclus | Solde disponible par catégorie |
| Sync bancaire | Non, import manuel CSV/JSON | Oui, via GoCardless (banques FR) |
| Licence | AGPL-3.0 | BSD-3-Clause |
| Base de données | PostgreSQL + Redis | SQLite (ou Postgres) |

En clair : Actual Budget répond à « est-ce que je peux encore dépenser ce mois-ci », Ghostfolio répond à « est-ce que mon patrimoine progresse sur la durée ». Rien n'empêche de faire tourner les deux côte à côte sur le même serveur, ils ne se recoupent presque pas.

## Sécuriser et sauvegarder ton instance

⚠️ Une instance Ghostfolio Docker mal protégée expose le détail de tes investissements à quiconque trouve l'adresse. Quelques réflexes avant d'ouvrir l'accès au-delà de ton réseau local :

- **HTTPS obligatoire** derrière un reverse proxy (Caddy, Traefik, Nginx Proxy Manager), jamais de port 3333 exposé en clair sur Internet.
- **Secrets uniques** : `ACCESS_TOKEN_SALT`, `JWT_SECRET_KEY`, `POSTGRES_PASSWORD` et `REDIS_PASSWORD` doivent chacun avoir leur propre chaîne aléatoire, jamais la même partout.
- **Firewall** : si l'instance reste à usage interne, bloque le port à l'extérieur de ton réseau avec `ufw` ou l'équivalent sur ta box.
- **Mises à jour régulières** : `docker compose pull && docker compose up -d` applique la nouvelle image et les migrations de schéma automatiquement au redémarrage.

✅ Tes données vivent entièrement dans le volume `postgres` du conteneur `gf-postgres`. C'est la seule chose à sauvegarder sérieusement, Redis n'étant qu'un cache reconstruit à chaque démarrage. Un dump planifié suffit :

```bash
docker exec gf-postgres pg_dump -U ghostfolio ghostfolio-db > ghostfolio-$(date +%Y%m%d).sql
```

Automatise cette commande via une tâche cron quotidienne, et copie le résultat hors de la machine qui héberge Ghostfolio. Un portefeuille suivi depuis trois ans et perdu faute de backup, ça fait mal.

## Dépannage courant

**Ton installation de Ghostfolio Docker tourne en boucle au démarrage.** Le conteneur `ghostfolio` reste en `Restarting`. Regarde les logs avant tout : `docker compose logs ghostfolio`. La cause la plus fréquente est une variable `ACCESS_TOKEN_SALT` ou `JWT_SECRET_KEY` vide plutôt qu'absente, ce qui revient au même pour Docker Compose mais fait planter l'application au démarrage.

**Les healthchecks de Postgres ou Redis ne passent jamais au vert.** Vérifie que `POSTGRES_USER`, `POSTGRES_DB` et `REDIS_PASSWORD` sont identiques dans le `.env` et dans les commandes de test des healthchecks. Une faute de frappe dans l'un des deux fichiers bloque tout l'enchaînement de démarrage, puisque Ghostfolio attend que les deux autres services soient `healthy`.

**L'interface web répond, mais les cours ne se mettent pas à jour.** Vérifie que le serveur a bien un accès sortant vers Internet : Yahoo Finance et CoinGecko sont interrogés directement par le conteneur `ghostfolio`, pas par ton navigateur. Un pare-feu sortant trop strict casse cette actualisation sans afficher d'erreur visible côté interface.

**Besoin d'observer ce qui se passe en temps réel pendant un diagnostic ?** Plutôt que de répéter `docker compose logs -f` sur chaque service, [Dozzle](/dozzle-docker-visionneuse-logs-web/) affiche les logs de tous tes conteneurs dans une interface web unique, pratique quand tu débogues plusieurs stacks à la fois sur le même serveur.

💡 À lire aussi : [Firefly III Docker : budget par enveloppes, règles et import CSV](/firefly-iii-docker-personal-finance/), dans la même veine que cet article.

## Conclusion

Ghostfolio Docker comble un vide assez net entre le tableur fait maison et les applis mobiles qui monétisent tes données financières. Trois conteneurs, un fichier `.env` bien rempli, et tu obtiens un suivi de patrimoine complet, multi-devises, avec un calcul de performance sérieux, sans jamais faire remonter un seul chiffre vers un tiers.

L'installation ne prend pas plus de temps qu'un déploiement Compose classique. La vraie discipline à tenir dans la durée, c'est la sauvegarde régulière du volume PostgreSQL : c'est le seul endroit où vit tout l'historique de tes investissements. Programme le dump, vérifie-le une fois, et ton suivi de patrimoine devient aussi fiable que n'importe quel service cloud payant, sans l'abonnement ni le partage de données.
