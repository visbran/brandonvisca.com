---
title: "Bazarr Docker : sous-titres automatiques pour Sonarr et Radarr"
description: Installe Bazarr avec Docker pour automatiser le téléchargement des sous-titres. Guide bazarr docker complet avec docker-compose, Sonarr et Radarr.
pubDatetime: "2026-12-05T11:01:14+01:00"
modDatetime: "2026-12-04T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - auto-hebergement
  - sonarr
  - radarr
  - mediacenter
  - intermediaire
featured: false
draft: false
focusKeyword: bazarr docker
faqs:
  - question: "Faut-il un compte OpenSubtitles pour que Bazarr fonctionne ?"
    answer: "Non, certains providers marchent sans compte, mais un compte OpenSubtitles gratuit ou VIP débloque beaucoup plus de requêtes par jour et de meilleurs résultats de recherche."
  - question: "Bazarr fonctionne-t-il aussi avec les sous-titres déjà présents dans mes fichiers ?"
    answer: "Oui, Bazarr scanne ta bibliothèque existante et peut remplacer un sous-titre déjà présent si tu actives la mise à niveau automatique vers une meilleure source."
  - question: "Bazarr consomme-t-il beaucoup de ressources sur mon serveur ?"
    answer: "Non, Bazarr tourne confortablement avec moins de 256 Mo de RAM. Les pics de CPU n'arrivent que pendant un scan complet de bibliothèque ou une recherche massive sur les providers."
---
> 💡 **TL;DR**
> - Bazarr cherche et télécharge automatiquement les sous-titres de tes séries et films, dans la langue de ton choix.
> - Un conteneur Docker Compose, deux clés API (Sonarr, Radarr), et ta bibliothèque entière se sous-titre toute seule.
> - Spoiler : branché à Jellyfin ou Plex, tu lances l'épisode direct, plus de recherche manuelle d'un `.srt` introuvable.

Tu as déjà [Sonarr](/sonarr-docker-gestion-series/) et [Radarr](/radarr-docker-gestion-films/) qui gèrent tes séries et tes films. Les fichiers arrivent, bien renommés, bien rangés. Sauf que la moitié d'entre eux n'ont pas de sous-titres français, ou alors une piste du mauvais format, mal synchronisée, qu'il faut remplacer à la main épisode par épisode. Bazarr règle ce problème précis : il surveille ta bibliothèque et télécharge automatiquement le bon sous-titre, dans la bonne langue, dès qu'un fichier arrive.

## Table des matières

## Qu'est-ce que Bazarr Docker et pourquoi l'ajouter à ton stack

Bazarr Docker est un outil open source qui s'installe à côté de Sonarr et Radarr pour une seule mission : gérer les sous-titres. Concrètement, il :

- Surveille ta bibliothèque de films et de séries via la connexion à Sonarr et Radarr.
- Cherche sur une dizaine de providers (OpenSubtitles, Subscene, Addic7ed, Podnapisi, et d'autres) le sous-titre correspondant à la release exacte que tu possèdes.
- Télécharge, renomme et place le fichier `.srt` au bon endroit, à côté de la vidéo.
- Synchronise automatiquement le timing si le sous-titre est décalé par rapport à l'audio.
- Mémorise tes préférences de langue par série ou par film, avec un ordre de priorité si plusieurs langues t'intéressent.
- Remplace un sous-titre existant par une meilleure version si une source plus fiable apparaît.

Le projet est maintenu activement sur GitHub par son auteur, `morpheus65535`, et son site officiel `bazarr.media` documente l'installation, les providers compatibles et les releases. Le code est gratuit et open source, sans version payante. L'idée derrière Bazarr Docker, c'est que tu n'as plus jamais à chercher un sous-titre toi-même : tu lances un épisode, il est déjà là, déjà synchronisé.

## Prérequis avant d'installer Bazarr Docker

Avant de lancer le conteneur, vérifie que tu as :

- Un hôte avec Docker et Docker Compose installés.
- [Sonarr](/sonarr-docker-gestion-series/) et/ou [Radarr](/radarr-docker-gestion-films/) déjà déployés et fonctionnels, avec ta bibliothèque de médias accessible.
- Les mêmes chemins de montage que Sonarr et Radarr pour `/tv` et `/movies`. C'est le point le plus important : si Sonarr voit `/data/series` et que Bazarr voit `/data/tv`, Bazarr ne retrouvera jamais les fichiers correspondants dans sa base.
- Un réseau Docker commun pour ton stack mediacenter, le même que celui utilisé pour Sonarr, Radarr et [Prowlarr](/prowlarr-docker-indexeur-trackers/).
- Idéalement, un compte gratuit sur OpenSubtitles.com : la plupart des autres providers fonctionnent sans inscription, mais le quota de requêtes journalier grimpe nettement avec un compte.

## Installation de Bazarr Docker avec Docker Compose

Crée un dossier dédié et place ton fichier `docker-compose.yml` à l'intérieur pour lancer Bazarr Docker :

```bash
mkdir -p ~/docker/bazarr
cd ~/docker/bazarr
```

Voici la configuration recommandée, basée sur l'image LinuxServer officiellement documentée sur `docs.linuxserver.io` :

```yaml
services:
  bazarr:
    image: lscr.io/linuxserver/bazarr:latest
    container_name: bazarr
    restart: unless-stopped
    environment:
      - PUID=1000
      - PGID=1000
      - TZ=Europe/Paris
    volumes:
      - ./config:/config
      - /data/movies:/movies
      - /data/series:/tv
    ports:
      - "6767:6767"
    networks:
      - mediacenter

networks:
  mediacenter:
    external: true
```

**Ce que chaque ligne fait :**

- `PUID` / `PGID` : récupère les tiens avec `id $USER`, et utilise les mêmes valeurs que pour Sonarr et Radarr. Un décalage ici, et Bazarr ne pourra pas écrire les fichiers `.srt` dans tes dossiers médias.
- `./config` : persiste la base de données SQLite de Bazarr, les providers configurés et l'historique des téléchargements.
- `/data/movies` et `/data/series` : montés sur les mêmes points que dans Sonarr et Radarr, mais attention au nom du dossier interne au conteneur. Bazarr attend `/movies` et `/tv` par défaut, pas `/series`.
- Le port `6767` donne accès à l'interface web.
- Le réseau `mediacenter` permet à Bazarr de joindre Sonarr et Radarr par leur nom de conteneur, sans exposer de port supplémentaire entre eux.

Lance le conteneur :

```bash
docker compose up -d
```

Bazarr est accessible sur `http://<IP_SERVEUR>:6767` quelques secondes plus tard.

## Configuration initiale : langues et providers de sous-titres

Une fois Bazarr Docker installé et accessible sur son port, il reste trois réglages avant qu'il parte chercher le premier sous-titre : la connexion à Sonarr/Radarr, les langues voulues, et les providers activés.

### Connecter Sonarr et Radarr

Dans **Settings > Sonarr**, active l'intégration, renseigne l'adresse (`http://sonarr:8989` si même réseau Docker) et la clé API, disponible dans Sonarr sous **Settings > General**. Répète l'opération dans **Settings > Radarr** avec l'adresse `http://radarr:7878`. Clique sur **Test** avant de sauvegarder : une connexion qui échoue ici bloque tout le reste, Bazarr ne verra aucun fichier à sous-titrer.

### Choisir tes langues

Dans **Settings > Languages**, ajoute les langues que tu veux voir arriver automatiquement, par exemple Français et Anglais. Tu peux définir un **profil de langue** : "Français uniquement", "Français puis Anglais en secours", ou un profil distinct par série si certaines sont en VO sous-titrée et d'autres doublées.

### Ajouter des providers

Dans **Settings > Providers**, active les sources qui t'intéressent. OpenSubtitles.com reste le plus fiable en volume et en qualité de synchronisation, mais Bazarr sait interroger en parallèle une dizaine de sources : Subscene, Addic7ed, Podnapisi, LegendasDivx pour le portugais, et d'autres selon les langues visées. Plus tu actives de providers, plus tu as de chances de trouver un sous-titre pour une release rare, mais chaque provider ajoute une requête réseau par recherche. Pour une bibliothèque de quelques centaines d'épisodes, 3 à 5 providers bien choisis suffisent largement.

### Lancer la première synchronisation

Une fois Sonarr et Radarr connectés et les providers activés, Bazarr importe toute ta bibliothèque existante et te montre, série par série et film par film, l'état des sous-titres déjà présents. Tu peux lancer une recherche manuelle globale depuis **Series** ou **Movies** pour rattraper d'un coup tout ton historique, plutôt que d'attendre l'arrivée d'un nouveau fichier.

## Connecter Bazarr à Sonarr, Radarr et Jellyfin

### Le déclenchement automatique

Une fois branché, Bazarr Docker n'a plus besoin que tu fasses quoi que ce soit. Dès que [Sonarr](/sonarr-docker-gestion-series/) ou [Radarr](/radarr-docker-gestion-films/) termine un téléchargement et renomme le fichier, il notifie Bazarr via l'intégration configurée plus haut. Bazarr :

1. Détecte le nouveau fichier vidéo.
2. Identifie la release exacte (nom du groupe, résolution, source).
3. Cherche le sous-titre correspondant sur les providers activés.
4. Télécharge le fichier `.srt` le plus proche de la release pour garantir une bonne synchronisation.
5. Ajuste le timing automatiquement si un léger décalage est détecté.
6. Range le fichier à côté de la vidéo, avec le bon suffixe de langue (`.fr.srt`, `.en.srt`).

### Avec Jellyfin ou Plex

Bazarr ne communique pas directement avec ton serveur média. Il dépose simplement le fichier `.srt` à côté de la vidéo. Jellyfin ou Plex le détecte au scan suivant de la bibliothèque, exactement comme pour un nouveau fichier vidéo. Si tu veux éviter d'attendre le prochain scan planifié, configure un scan ciblé déclenché par un webhook, comme expliqué dans le guide [Sonarr Docker](/sonarr-docker-gestion-series/), et le sous-titre apparaîtra dans les minutes suivantes.

### Avec Prowlarr et le reste du stack

Bazarr n'a rien à voir avec les indexeurs gérés par [Prowlarr](/prowlarr-docker-indexeur-trackers/) : il n'a pas besoin de trackers, il ne télécharge pas de torrents. Il vient après dans la chaîne, une fois le fichier vidéo déjà en place. Ton stack complet ressemble alors à ça : Prowlarr centralise les indexeurs, Sonarr et Radarr téléchargent et organisent, Bazarr sous-titre, Jellyfin ou Plex lit. Chaque brique fait une seule chose et la fait bien.

## Pièges courants et dépannage

La plupart des soucis avec Bazarr Docker viennent de deux endroits : les chemins de montage mal alignés avec Sonarr/Radarr, ou un provider mal configuré.

### Bazarr Docker ne trouve aucun sous-titre

Vérifie dans l'ordre : que la connexion à Sonarr/Radarr est verte dans **Settings**, que les chemins de montage correspondent exactement entre les deux conteneurs, et que les providers activés couvrent bien la langue demandée. Un chemin mal aligné est la cause numéro un : Bazarr voit un fichier dans sa base, mais ne le retrouve pas sur le disque au moment d'écrire le sous-titre.

### Les sous-titres téléchargés sont désynchronisés

Active la synchronisation automatique dans **Settings > Subtitles**, section **Automatic Subtitles Synchronization**. Bazarr compare les pistes audio et ajuste le timing du fichier texte. Pour les releases rares où aucun sous-titre bien synchronisé n'existe, c'est souvent la seule option qui fonctionne correctement.

### Erreur "database is locked"

Ce message apparaît presque toujours quand le dossier `/config` est monté sur un partage réseau NFS ou SMB. SQLite, la base utilisée par Bazarr, ne supporte pas bien les verrous sur ce type de stockage. Garde `/config` sur un disque local ou un volume Docker natif, jamais sur un NAS monté en réseau.

### Un provider renvoie des erreurs ou un quota dépassé

Les providers gratuits comme OpenSubtitles limitent le nombre de requêtes par jour sans compte. Crée un compte gratuit, ou passe en VIP si ta bibliothèque est large et que tu rattrapes beaucoup d'historique d'un coup. Dans **Settings > Providers**, Bazarr affiche l'état de chaque source et te prévient en cas de limite atteinte.

### Permissions refusées à l'écriture

Même logique que pour Sonarr et Radarr : si `PUID`/`PGID` ne correspond pas à l'utilisateur propriétaire des dossiers médias sur l'hôte, Bazarr ne pourra pas écrire le fichier `.srt` à côté de la vidéo. Aligne les trois conteneurs sur le même utilisateur, ou ajuste les permissions avec un `chmod 775` sur les dossiers partagés.

## Conclusion

Bazarr Docker ferme la dernière brique manquante d'un mediacenter automatisé : après le téléchargement et le rangement, il s'assure que chaque fichier a un sous-titre propre et synchronisé dans la langue que tu veux, sans que tu aies à ouvrir un navigateur pour chercher un `.srt`. Connecté à Sonarr et Radarr via leurs clés API, il tourne en silence et ne se manifeste que dans les logs ou l'interface web, quand tu veux vérifier l'état de ta bibliothèque.

Bon, on va pas se mentir : la première synchronisation sur une grosse bibliothèque prend du temps, surtout si tu actives plusieurs providers. Mais une fois rattrapé, Bazarr devient invisible, exactement ce qu'on attend d'un bon outil d'automatisation. Associe-le à [Sonarr](/sonarr-docker-gestion-series/) et [Radarr](/radarr-docker-gestion-films/) pour l'acquisition, [Prowlarr](/prowlarr-docker-indexeur-trackers/) pour les indexeurs, et ton stack mediacenter n'a plus besoin de toi pour tourner.
