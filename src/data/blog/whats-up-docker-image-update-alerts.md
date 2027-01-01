---
title: "Whats Up Docker (WUD) : être alerté des nouvelles images, conteneur par conteneur"
description: Whats Up Docker (WUD) surveille chaque conteneur, notifie les nouvelles images et peut même les déployer. Installation, config et comparatif.
pubDatetime: "2027-01-01T11:01:38+01:00"
modDatetime: "2026-12-31T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - monitoring
  - automation
  - intermediaire
featured: false
draft: false
focusKeyword: whats up docker
faqs:
  - question: "Whats Up Docker peut-il mettre à jour mes conteneurs tout seul ?"
    answer: "Oui si tu actives le mode update, mais par défaut il se contente de notifier. Tu choisis conteneur par conteneur s'il doit juste prévenir ou agir."
  - question: "Quelle est la différence entre Whats Up Docker et Watchtower ?"
    answer: "Watchtower ne fait que mettre à jour en silence. Whats Up Docker ajoute une interface web, une API REST, le support Kubernetes et un mode notification pure, au choix."
  - question: "Whats Up Docker fonctionne-t-il avec Kubernetes ou juste Docker ?"
    answer: "Les deux. Un watcher Docker classique existe depuis le début, et un watcher Kubernetes a rejoint le projet en 2026 pour surveiller des pods et deployments."
---
> 💡 **TL;DR**
> - Whats Up Docker (WUD) surveille chaque conteneur individuellement et t'envoie une notification dès qu'une nouvelle image sort sur le registre
> - Contrairement à DIUN, il a une interface web avec tableau de bord, une API REST, des métriques Prometheus, et peut en option déclencher la mise à jour lui-même
> - Installation en un `docker-compose.yml`, image `getwud/wud`, projet open source MIT maintenu par fmartinou sous l'organisation getwud

## Whats Up Docker : la station de contrôle qui voit tout

Tu as DIUN qui te notifie en silence, Watchtower qui met à jour sans prévenir, et toi au milieu qui voudrais bien un truc qui fasse les deux, au choix, conteneur par conteneur. Bon, on va pas se mentir, c'est exactement le vide que comble Whats Up Docker.

Le projet, maintenu par fmartinou sous licence MIT, s'appelle officiellement **What's Up Docker** mais tout le monde l'écrit WUD, ou whats up docker tout court dans une barre de recherche. Le dépôt a bougé cette année de `fmartinou/whats-up-docker` vers l'organisation `getwud/wud` sur GitHub, et l'image Docker a suivi le même chemin vers `getwud/wud`. Rien d'inquiétant : c'est une réorganisation, pas un abandon. Le projet tourne toujours, les commits continuent, et une version Kubernetes watcher est même arrivée en 2026.

## Table des matières

## Ce que fait vraiment WUD

WUD se connecte au socket Docker (ou à l'API Kubernetes, ou à un fichier Compose), liste tes conteneurs, interroge leur registre d'origine, et compare les digests. Jusque-là, c'est exactement le principe de DIUN. La différence commence après la détection.

Chaque conteneur a son propre comportement configurable. Tu peux dire à WUD : pour celui-là, contente-toi de notifier. Pour celui-là, notifie et mets à jour tout seul. Pour cet autre, ignore-le complètement. C'est le même outil qui fait le boulot de DIUN et celui de Watchtower, service par service.

Les watchers supportés couvrent large :

- **Docker** : le daemon local, via le socket
- **Docker Compose** : lecture directe de tes fichiers `docker-compose.yml`
- **Kubernetes** : pods et deployments, ajouté au projet en 2026
- **Registres** : Docker Hub, GHCR, AWS ECR, GCP Artifact Registry, Azure ACR, Quay, GitLab, Gitea, et tout registre OCI compatible

L'interface web, accessible sur le port 3000 par défaut, affiche un tableau avec chaque conteneur, son image, son tag, s'il est à jour ou non, et un bouton pour forcer une vérification ou une mise à jour manuelle. C'est le gros plus par rapport à DIUN, qui reste purement CLI et logs. Si ton homelab tourne déjà avec [Ollama et Open WebUI](/ollama-open-webui-docker-ia-locale/) ou un autre service qu'on veut garder à l'œil sans ouvrir un terminal, WUD s'intègre naturellement dans la même logique de supervision visuelle.

## Installation : Docker Compose, port 3000 et premier lancement

L'image officielle est `getwud/wud` sur Docker Hub. Crée un dossier dédié et un fichier `docker-compose.yml` :

![Tableau de bord de Whats Up Docker indiquant 3 mises à jour disponibles parmi les conteneurs surveillés](whats-up-docker-image-update-alerts-1.webp)

```bash
mkdir -p ~/docker/wud && cd ~/docker/wud
```

```yaml
services:
  wud:
    image: getwud/wud:latest
    container_name: wud
    restart: unless-stopped
    ports:
      - "3000:3000"
    volumes:
      - "./store:/store"
      - "/var/run/docker.sock:/var/run/docker.sock:ro"
    environment:
      - "TZ=Europe/Paris"
      - "WUD_AUTH_ADMIN_USER=admin"
      - "WUD_AUTH_ADMIN_PASSWORD=change-moi"
```

Le socket en lecture seule suffit pour le mode notification pure. Si tu actives plus tard les mises à jour automatiques sur certains conteneurs, WUD a besoin d'écrire sur le socket pour recréer les conteneurs concernés : retire alors le `:ro`, au moins pour l'hôte qui porte ces services-là.

Le volume `./store` garde l'état connu de chaque conteneur (derniers digests vus, historique des versions). Sans lui, chaque redémarrage repart de zéro et renvoie une vague de notifications sur tout ce qu'il redécouvre.

Lance le tout et surveille les logs :

```bash
docker compose up -d
docker compose logs -f wud
```

Ouvre ensuite `http://ton-serveur:3000`, connecte-toi avec les identifiants définis plus haut, et tu dois voir apparaître la liste de tes conteneurs en cours d'analyse. La première passe peut prendre quelques minutes si tu as beaucoup d'images, le temps d'interroger chaque registre.

⚠️ Change le mot de passe par défaut avant d'exposer le port 3000 au-delà de ton réseau local. L'interface donne accès à des informations sur ton infra et, si tu actives les mises à jour, un bouton qui peut recréer des conteneurs.

## Configurer la surveillance : registres, triggers et notifications

Par défaut, Whats Up Docker surveille tous les conteneurs qu'il voit sur le socket. Tu peux restreindre ou affiner ce comportement avec des labels posés directement dans le `docker-compose.yml` de chaque service, exactement comme avec DIUN :

![Détail du conteneur web-frontend dans Whats Up Docker, onglet Triggers listant les notifications configurées](whats-up-docker-image-update-alerts-2.webp)

```yaml
services:
  paperless:
    image: ghcr.io/paperless-ngx/paperless-ngx:latest
    container_name: paperless
    labels:
      - "wud.watch=true"
      - "wud.watch.digest=true"
      - "wud.tag.include=^\\d+\\.\\d+\\.\\d+$$"
```

Si tu fais déjà tourner [Paperless-ngx](/paperless-ngx-docker-guide-auto-hebergement/) chez toi, ce genre de filtre évite de te faire alerter sur chaque tag `beta` ou `nightly` publié entre deux versions stables.

Les labels les plus utiles :

- `wud.watch=true` ou `false` : active ou désactive explicitement la surveillance d'un conteneur
- `wud.watch.digest=true` : compare aussi le digest de l'image, pas seulement le tag, utile pour les images qui republient sous `latest` sans changer de tag
- `wud.tag.include` et `wud.tag.exclude` : expressions régulières pour ne garder que les tags qui t'intéressent
- `wud.link.template` : construit un lien direct vers le changelog ou la release GitHub correspondante, affiché dans l'interface et dans les notifications
- `wud.display.icon` : personnalise l'icône affichée dans le tableau de bord, pur confort visuel

Pour les registres qui appliquent un rate limit, comme Docker Hub avec ses 100 requêtes par 6 heures pour un compte anonyme, configure des identifiants via les variables `WUD_REGISTRY_DOCKERHUB_LOGIN` et `WUD_REGISTRY_DOCKERHUB_PASSWORD`. Avec une trentaine d'images surveillées, tu le dépasses plus vite que tu ne le penses, surtout si tu as aussi [Vikunja](/vikunja-docker-gestionnaire-taches/) et [2FAuth](/2fauth-docker-codes-2fa-auto-heberges/) qui tapent sur le même registre à chaque cycle.

La fréquence de vérification se règle avec `WUD_WATCHER_DOCKER_CRON` au format cron classique. Toutes les 6 heures reste un bon compromis entre réactivité et quota de requêtes.

Côté notifications, Whats Up Docker annonce une trentaine de triggers de notification, un niveau de couverture proche de DIUN : Discord, Telegram, Slack, Gotify, ntfy, Pushover, Apprise, webhook générique, SMTP, mais aussi MQTT et Kafka pour qui pousse ses événements vers une stack de monitoring plus large. Exemple pour ntfy :

```yaml
environment:
  - "WUD_TRIGGER_NTFY_URL=https://ntfy.mondomaine.fr/wud"
  - "WUD_TRIGGER_NTFY_TOPIC=wud"
```

Chaque trigger peut aussi être restreint à certains conteneurs via des labels, pour éviter qu'un service de test fasse sonner le même canal Telegram qu'une base de données en prod.

L'API REST expose en plus les mêmes données que l'interface web, en JSON, ce qui ouvre la porte à des scripts maison ou à une intégration dans un dashboard existant comme [Redis](/redis-docker-base-donnees-cle-valeur/) si tu veux centraliser l'état de ta stack ailleurs. Les métriques au format Prometheus sont exposées sur le même port, pratique si tu as déjà Grafana branché sur ton homelab et que tu veux un panneau de plus sans outil supplémentaire.

✅ Astuce : force un cycle de vérification immédiat depuis l'interface web avec le bouton de rafraîchissement sur un conteneur, plutôt que d'attendre le prochain créneau cron, quand tu testes une nouvelle config de trigger.

## Le mode update : laisser WUD agir à ta place

C'est la fonction qui distingue vraiment WUD de DIUN. Par défaut, aucun conteneur n'est mis à jour automatiquement, seulement notifié. Pour activer l'action sur un service précis, ajoute :

![Détail du conteneur cache-redis dans Whats Up Docker, avec le tag actuel, la version disponible et le bouton de mise à jour manuelle](whats-up-docker-image-update-alerts-3.webp)

```yaml
labels:
  - "wud.watch=true"
  - "wud.update=true"
```

Quand WUD détecte une nouvelle image sur un conteneur marqué `wud.update=true`, il télécharge l'image, recrée le conteneur avec les mêmes paramètres (volumes, réseaux, variables d'environnement), et envoie une notification pour te dire ce qui vient de se passer. C'est le comportement de Watchtower, mais activable service par service plutôt que tout ou rien sur l'hôte entier.

⚠️ Garde ce mode éteint sur tes bases de données et tout ce qui dépend d'une version précise d'une lib. Une migration majeure non préparée casse un volume de données bien plus vite qu'elle ne te fait gagner du temps. Le réflexe qui marche : `wud.watch=true` partout pour être prévenu, `wud.update=true` seulement sur les services jetables ou sans état, comme un reverse proxy ou un outil de test.

Tu peux aussi brancher une commande personnalisée à la place de la recréation automatique, via `wud.update.command`, pour appeler ton propre script de déploiement plutôt que de laisser WUD recréer le conteneur lui-même. Pratique si ta mise à jour passe par un pipeline CI/CD existant plutôt que par un simple `docker compose up -d`.

## Whats Up Docker vs DIUN vs Watchtower : quel outil pour quel besoin

Les trois outils répondent à la même question (une nouvelle image est sortie, et alors ?) avec des curseurs différents sur le contrôle laissé à l'admin.

| Critère | Whats Up Docker | DIUN | Watchtower |
|---|---|---|---|
| Action par défaut | Notifie seulement | Notifie seulement | Met à jour et relance |
| Action configurable par conteneur | Oui, label par label | Non, notification uniquement | Non, tout ou exclusion |
| Interface web | Oui, tableau de bord complet | Non, CLI et logs | Non |
| API REST / métriques | Oui, Prometheus inclus | Non | Non |
| Providers | Docker, Compose, Kubernetes | Docker, Swarm, Kubernetes, Nomad, Containerd | Docker, Swarm |
| Statut du projet | Actif, migré vers getwud/wud | Actif, maintenu par crazy-max | Archivé, fork communautaire maintenu |

Si tu veux une seule brique pour couvrir à la fois la supervision passive et l'automatisation ciblée, WUD évite de faire tourner deux outils en parallèle. Si tu veux juste du texte brut dans tes logs et le moins de surface d'attaque possible, DIUN reste plus minimaliste, sans interface web exposée. Watchtower, lui, répond à un besoin différent : tout automatiser sans distinction, ce qui convient à un homelab jetable mais devient risqué dès que des services critiques entrent dans la liste.

Spoiler : ça va marcher avec une combinaison des trois selon tes services, mais avoir trois outils différents pour un besoin qu'un seul couvre, c'est surtout trois configs à maintenir. Mon setup actuel fait tourner WUD seul, avec `wud.update=true` sur une poignée de services non critiques et `wud.watch=true` partout ailleurs.

## Dépannage : erreurs courantes et solutions

### L'interface web reste vide après le démarrage

Vérifie d'abord que le socket Docker est bien monté et accessible :

```bash
docker compose logs -f wud
```

Un message d'erreur de permission sur `/var/run/docker.sock` signifie que l'utilisateur dans le conteneur n'a pas les droits de lecture. Sur certaines distributions, le socket appartient à un groupe `docker` dont l'UID diffère du conteneur par défaut. Ajoute `group_add` avec le GID du groupe `docker` de ton hôte si besoin.

### Erreur 429 ou rate limit sur Docker Hub

Comme pour DIUN, le quota anonyme de Docker Hub se dépasse vite avec plusieurs dizaines d'images surveillées. Renseigne un compte Docker Hub via `WUD_REGISTRY_DOCKERHUB_LOGIN` et un token d'accès généré depuis les paramètres de sécurité du compte, jamais ton mot de passe en clair.

### Un conteneur marqué update=true ne se met jamais à jour

Vérifie que le label `wud.watch=true` est bien présent en plus de `wud.update=true` : sans surveillance active, aucune détection ne déclenche jamais l'action. Vérifie aussi que le tag utilisé est fixe et suit bien un schéma régulier (`1.2.3` plutôt que `latest` combiné à un digest qui ne change jamais côté registre pour cette balise).

### Le store grossit sans fin

Le dossier `./store` garde l'historique de chaque conteneur analysé. Sur plusieurs mois avec des dizaines d'images, ça reste de l'ordre de quelques dizaines de Mo. Si tu changes radicalement ta stack, arrête le conteneur, vide le dossier, relance : WUD reconstruit son état au prochain cycle, au prix d'une vague de notifications sur tout ce qu'il redécouvre.

## Conclusion

Whats Up Docker comble exactement l'espace entre DIUN et Watchtower : une interface pour voir d'un coup d'œil l'état de tous tes conteneurs, une API pour l'intégrer ailleurs, et un interrupteur par service pour choisir entre notification pure et mise à jour automatique. Le déménagement vers l'organisation getwud ne change rien à l'usage, c'est la même image sous une autre bannière, toujours maintenue activement avec un watcher Kubernetes ajouté cette année.

Si tu gères un homelab avec une dizaine de services et plus, l'interface web seule justifie le changement par rapport à DIUN : tu arrêtes de fouiller des logs pour savoir ce qui est à jour. Installe-le en lecture seule sur le socket pour commencer, active la mise à jour automatique uniquement là où une recréation ratée ne te coûtera rien, et laisse le reste en simple notification le temps de prendre confiance.
