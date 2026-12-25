---
title: "Docmost Docker : un wiki d'équipe en édition collaborative temps réel"
description: "Docmost en Docker : wiki collaboratif open source avec édition temps réel, commentaires et permissions, une alternative à Notion et Confluence."
pubDatetime: "2026-12-25T11:01:03+01:00"
modDatetime: "2026-12-24T08:00:00.000Z"
author: Brandon Visca
tags:
  - auto-hebergement
  - wiki
  - reverse-proxy
  - intermediaire
featured: false
draft: false
focusKeyword: docmost
faqs:
  - question: "Docmost est-il vraiment gratuit en auto-hébergement ?"
    answer: "Oui. Le coeur de Docmost est sous licence AGPL-3.0, gratuit et sans limite d'utilisateurs en self-hosting. Seules quelques fonctionnalités avancées (SSO entreprise, options d'audit poussées) vivent dans une édition Enterprise sous licence commerciale séparée."
  - question: "L'édition collaborative de Docmost fonctionne-t-elle vraiment comme Google Docs ?"
    answer: "Oui, c'est le vrai argument de vente : plusieurs personnes modifient la même page en même temps, tu vois les curseurs des autres en direct et les changements se synchronisent sans recharger la page."
  - question: "Si mon serveur plante, est-ce que je perds tout mon wiki Docmost ?"
    answer: "Seulement si tu n'as pas sauvegardé. Tout vit dans deux volumes Docker (PostgreSQL et le stockage de fichiers) : un pg_dump et une archive tar réguliers suffisent à tout restaurer ailleurs."
---
> 💡 **TL;DR**
> - Docmost est un wiki d'équipe open source (licence AGPL-3.0) qui ressemble à Notion, avec édition collaborative en temps réel
> - Déploiement en trois conteneurs avec Docker Compose : Docmost, PostgreSQL, Redis
> - Gratuit et illimité en self-hosting, les intégrations SSO entreprise restent sous licence Enterprise séparée

## Docmost : un wiki d'équipe open source qui ressemble à Notion

Tu documentes ton infra dans Notion ou Confluence, et un truc te gratte depuis un moment. Tes procédures, tes runbooks, ton onboarding, tout ce savoir d'équipe vit sur un serveur qui n'est pas le tien. Le prix grimpe avec chaque nouvel utilisateur, et le jour où l'éditeur change ses conditions ou ferme un compte par erreur, ta base de connaissances part avec.

Docmost répond à ce problème précis. C'est un wiki et une base de connaissances open source, développé par Docmost, Inc., qui reprend les codes visuels de Notion : éditeur en blocs, espaces organisés en arborescence, permissions fines. Sauf que tu l'héberges toi-même, sur ton propre serveur. La fonctionnalité qui le distingue vraiment des autres wikis auto-hébergés comme [BookStack Docker : wiki pour équipes](/bookstack-docker-wiki-equipe/), c'est l'édition collaborative en temps réel : plusieurs personnes écrivent sur la même page en même temps, avec les curseurs des autres visibles en direct, exactement comme dans Google Docs.

Dans ce guide, on déploie Docmost avec Docker Compose, on configure le reverse proxy pour que le temps réel fonctionne correctement, et on compare Docmost à ses concurrents directs pour que tu saches lequel correspond à ton usage.

## Table des matières

## Qu'est-ce que Docmost, concrètement

Docmost est un projet open source sous licence AGPL-3.0, hébergé sur GitHub, qui revendique plusieurs millions de téléchargements de son image Docker. Le dépôt sépare clairement le coeur du produit (AGPL-3.0, gratuit, sans restriction en self-hosting) et quelques fonctionnalités avancées rangées dans des dossiers `ee/` (Enterprise Edition), sous licence commerciale distincte. Pour une équipe qui auto-héberge sans passer par une offre entreprise payante, l'essentiel des fonctions reste accessible gratuitement.

![Page "Guide de contribution" ouverte dans l'éditeur de blocs de Docmost, avec les espaces Documentation, Infrastructure et Onboarding dans la barre latérale](docmost-docker-wiki-collaboratif-temps-reel-1.webp)

![Espace Infrastructure dans Docmost listant ses pages, illustrant l'organisation du wiki en espaces séparés](docmost-docker-wiki-collaboratif-temps-reel-2.webp)

Voici ce que Docmost propose concrètement :

- **Édition collaborative en temps réel** : curseurs en direct, synchronisation instantanée entre utilisateurs et entre appareils, sans conflit de version à résoudre manuellement.
- **Espaces et permissions** : tu organises le wiki en espaces d'équipe, chacun avec ses propres droits de lecture, d'édition et d'administration.
- **Commentaires et validation de pages** : des workflows de relecture avant publication, utiles si tu veux garder un niveau de qualité sur les procédures critiques.
- **Diagrammes intégrés** : Draw.io, Excalidraw et Mermaid directement dans l'éditeur, pratique pour documenter une architecture réseau sans changer d'outil.
- **Partage public** : certaines pages peuvent être exposées publiquement sans donner accès au reste du wiki.
- **Import** : depuis Confluence, Notion, HTML ou Markdown brut, pour migrer une base existante sans tout retaper.
- **Authentification d'entreprise** : SAML 2.0, OpenID Connect et LDAP, avec certaines variantes avancées réservées à l'édition Enterprise.

Si ton besoin est plutôt un bloc-notes personnel léger et pas un wiki d'équipe, jette un oeil à [TriliumNext Docker : knowledge base personnelle auto-hébergée](/triliumnext-knowledge-base-auto-heberge/), qui vise un usage solo bien plus simple à faire tourner.

## Installer Docmost avec Docker Compose

Avant de lancer quoi que ce soit, prévois les quelques éléments suivants :

- Un serveur Linux avec Docker Engine et le plugin Compose installés
- Un nom de domaine ou sous-domaine qui pointe vers ce serveur
- Un reverse proxy qui laisse passer les WebSockets : l'éditeur temps réel de Docmost en dépend entièrement, un proxy mal configuré et la collaboration en direct ne fonctionne tout simplement pas

Côté ressources, inutile de prévoir un serveur surdimensionné. Le trio Docmost + PostgreSQL + Redis tourne confortablement sur un petit VPS, largement suffisant pour une équipe de taille normale.

Crée un dossier dédié et récupère le fichier Compose officiel :

```bash
mkdir docmost && cd docmost
curl -O https://raw.githubusercontent.com/docmost/docmost/main/docker-compose.yml
```

Voici le contenu de ce fichier, tel que publié par le projet :

```yaml
services:
  docmost:
    image: docmost/docmost:latest
    depends_on:
      - db
      - redis
    environment:
      APP_URL: 'http://localhost:3000'
      APP_SECRET: 'REPLACE_WITH_LONG_SECRET'
      DATABASE_URL: 'postgresql://docmost:STRONG_DB_PASSWORD@db:5432/docmost'
      REDIS_URL: 'redis://redis:6379'
    ports:
      - "3000:3000"
    restart: unless-stopped
    volumes:
      - docmost:/app/data/storage

  db:
    image: postgres:18
    environment:
      POSTGRES_DB: docmost
      POSTGRES_USER: docmost
      POSTGRES_PASSWORD: STRONG_DB_PASSWORD
    restart: unless-stopped
    volumes:
      - db_data:/var/lib/postgresql

  redis:
    image: redis:8
    command: ["redis-server", "--appendonly", "yes", "--maxmemory-policy", "noeviction"]
    restart: unless-stopped
    volumes:
      - redis_data:/data

volumes:
  docmost:
  db_data:
  redis_data:
```

Avant de démarrer, édite trois valeurs :

1. **`APP_URL`** : ton domaine réel, par exemple `https://wiki.tondomaine.fr`. En local avec `localhost:3000`, certaines intégrations (partage de liens, prévisualisations) ne fonctionneront pas correctement.
2. **`APP_SECRET`** : une clé longue, générée avec `openssl rand -hex 32`. Avec la valeur par défaut laissée telle quelle, Docmost refuse de démarrer.
3. **`STRONG_DB_PASSWORD`** : à remplacer à la fois dans `POSTGRES_PASSWORD` et dans `DATABASE_URL`, les deux doivent rester identiques.

Lance ensuite le stack :

```bash
docker compose up -d
```

Au bout de quelques dizaines de secondes, PostgreSQL termine son initialisation et Docmost répond. Vérifie que tout tourne via le point de contrôle de santé intégré :

```bash
curl http://localhost:3000/api/health
```

Ouvre ensuite ton domaine dans un navigateur : la page de configuration te propose de créer ton premier espace de travail et ton compte propriétaire.

### Reverse proxy et WebSockets

Avec [Caddy en Docker](/caddy-docker-reverse-proxy-guide/), le support des WebSockets est automatique, aucune configuration supplémentaire :

```caddy
wiki.tondomaine.fr {
    reverse_proxy docmost:3000
}
```

Avec [Nginx Proxy Manager](/nginx-proxy-manager-docker-guide/), pense à activer explicitement l'option "Websockets Support" dans l'onglet Details du proxy host, sinon l'édition en temps réel plante silencieusement dès que deux personnes ouvrent la même page.

Si tu gères déjà plusieurs stacks Compose sur ton serveur, [Dockge Docker : gérer tes stacks Compose depuis une interface web](/dockge-docker-gestionnaire-stacks-compose/) te permet de piloter les mises à jour de Docmost depuis une interface, plutôt qu'en SSH à chaque fois.

## Sécuriser et sauvegarder ton wiki Docmost

Un wiki d'équipe contient vite des informations sensibles : accès réseau, procédures de sécurité, contrats. Quelques réflexes à poser dès le déploiement.

> ⚠️ **Attention** : ne laisse jamais Docmost en HTTP direct sur Internet. Ton reverse proxy doit forcer HTTPS, avec un certificat valide, et idéalement HSTS activé.

Toutes les données vivent dans deux endroits : le volume `db_data` (la base PostgreSQL, donc le contenu des pages) et le volume `docmost` (le stockage des fichiers et images uploadées). Un script de sauvegarde simple couvre les deux :

```bash
#!/bin/bash
# backup-docmost.sh
DATE=$(date +%Y%m%d_%H%M%S)
docker exec docmost-db-1 pg_dump -U docmost docmost > "/backup/docmost_db_$DATE.sql"
tar czf "/backup/docmost_files_$DATE.tar.gz" -C /var/lib/docker/volumes docmost
```

Planifie-le en tâche cron quotidienne, et teste une restauration de temps en temps. Une sauvegarde jamais restaurée n'est qu'une hypothèse.

Pour les mises à jour, deux approches :

```bash
# Rester sur la dernière version
docker compose pull docmost
docker compose up -d --force-recreate docmost

# Épingler une version précise (recommandé en production)
# remplace l'image par docmost/docmost:0.98.2 dans le docker-compose.yml, puis :
docker compose up -d
```

Sauvegarde toujours ta base avant une mise à jour, surtout sur un projet qui publie des versions fréquentes comme Docmost : une migration de schéma ratée se répare bien plus vite avec un `pg_dump` récent sous la main.

Si Docmost est exposé sur Internet, protège la page de connexion contre le bruteforce avec [Fail2ban Docker : sécurité serveur](/fail2ban-docker-securite-serveur/), qui surveille les logs de ton reverse proxy et bannit les IP abusives.

## Docmost face à Outline, BookStack et Notion

| Critère | Docmost | Outline | BookStack | Notion |
|---|---|---|---|---|
| Licence | AGPL-3.0 (coeur) | BSL | MIT | Propriétaire |
| Auto-hébergé | Oui | Oui | Oui | Non |
| Édition temps réel | Oui, native | Non | Non | Oui (cloud) |
| Diagrammes intégrés | Draw.io, Excalidraw, Mermaid | Non natif | Non | Limité |
| SSO | SAML, OIDC, LDAP (EE pour certaines options) | Google, Slack, OIDC, SAML | LDAP, SAML2, OIDC | Google, SAML (payant) |
| Conteneurs à gérer | 3 (app, PostgreSQL, Redis) | 4 (app, PostgreSQL, Redis, MinIO) | 2 (app, MariaDB) | 0 (SaaS) |
| Coût | Gratuit en self-hosting | Gratuit en self-hosting | Gratuit | Abonnement par utilisateur |

Le vrai critère de choix, c'est l'édition collaborative en temps réel. [Outline Docker : wiki auto-hébergé](/outline-docker-wiki-auto-heberge/) est proche visuellement, mais chaque page se verrouille pendant l'édition d'un autre utilisateur, sans curseurs partagés. BookStack va encore plus loin dans la simplicité, avec seulement deux conteneurs à faire tourner, mais sans collaboration simultanée ni diagrammes natifs : c'est un choix pertinent pour une documentation moins technique, rédigée surtout en solo.

Notion reste imbattable sur la fluidité et le mobile natif, mais tu restes locataire de tes propres données et tu payes à la tête d'utilisateur. Docmost est le compromis pour une équipe technique qui veut l'expérience Notion sans dépendre d'un tiers.

## Cas d'usage pour ton homelab ou ton équipe

**Documentation d'infrastructure.** Runbooks, procédures d'astreinte, schémas réseau avec Mermaid directement dans la page. Quand un incident arrive à 3h du matin, la personne d'astreinte ouvre une page, pas un PDF égaré sur un partage réseau.

![Runbook de panne réseau dans Docmost avec les sections Symptômes, Étapes de diagnostic et Procédure de basculement sous forme de liste à cocher](docmost-docker-wiki-collaboratif-temps-reel-3.webp)

**Onboarding technique.** Un espace dédié, avec les accès à demander, les outils internes, les premiers tickets à prendre. Les nouveaux arrivants éditent directement leurs notes de progression, et le reste de l'équipe voit l'avancement en direct.

**Documentation de projet, en complément d'un outil de suivi.** Docmost documente le pourquoi et le comment, pendant qu'un outil comme [Plane Docker : un Jira auto-hébergé pour piloter tes projets](/plane-docker-gestion-projet-auto-heberge/) suit le qui-fait-quoi-et-pour-quand. Les deux se complètent sans se marcher dessus.

**Suivi de tâches personnelles liées à la doc.** Si une page Docmost génère des actions à faire (mettre à jour un schéma, revoir une procédure), [Vikunja Docker : gestionnaire de tâches auto-hébergé](/vikunja-docker-gestionnaire-taches/) prend le relais pour ne rien perdre entre la rédaction et l'exécution.

## Limites et points de vigilance

Docmost n'est pas parfait, et quelques points méritent d'être connus avant de s'engager dessus pour une équipe entière.

- **Rythme de développement rapide** : les versions se suivent vite, ce qui est bon signe pour un projet jeune mais implique de surveiller les notes de version avant chaque mise à jour en production, et d'épingler un tag précis plutôt que de rester sur `latest` sur un serveur critique.
- **Frontière AGPL / Enterprise à vérifier au cas par cas** : certaines options d'authentification avancée ou d'audit vivent dans l'édition Enterprise sous licence commerciale. Avant de t'appuyer sur une fonctionnalité précise pour un déploiement en entreprise, vérifie dans la documentation officielle si elle fait partie du coeur gratuit.
- **Dépendance stricte aux WebSockets** : un proxy, un pare-feu applicatif ou un CDN qui coupe les connexions persistantes casse silencieusement l'édition temps réel, sans message d'erreur explicite côté utilisateur.
- **Pas de solution magique pour la migration depuis Confluence** : l'import Markdown fonctionne, mais la structure complexe (macros, pages liées, permissions héritées) se reconstruit en grande partie à la main.

✅ Rien de bloquant pour un déploiement interne, mais ce sont les points à tester avant d'y migrer toute la documentation critique d'une équipe.

## Conclusion

Docmost comble un vrai trou dans le paysage de l'auto-hébergement : un wiki qui a l'ergonomie de Notion, la collaboration en temps réel en plus, et qui tourne entièrement chez toi avec trois conteneurs Docker. Le déploiement prend quelques minutes, la licence AGPL-3.0 couvre l'essentiel des usages d'équipe sans frais, et les points de vigilance (WebSockets, rythme de versions, frontière Enterprise) se gèrent facilement une fois identifiés.

Si ta documentation d'équipe vit encore dans un Notion payant ou un vieux wiki qui prend la poussière, c'est clairement le moment de tester Docmost sur un sous-domaine de test, avant de basculer pour de bon.
