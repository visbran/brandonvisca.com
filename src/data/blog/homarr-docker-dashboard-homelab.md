---
title: "Homarr Docker : un dashboard homelab qui se configure à la souris"
description: Guide complet pour installer Homarr docker avec Docker Compose, configurer ses widgets et le comparer à Homepage et Homer sur ton homelab.
pubDatetime: "2026-12-13T11:01:14+01:00"
modDatetime: "2026-12-12T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - auto-hebergement
  - dashboard
  - intermediaire
featured: false
draft: false
focusKeyword: homarr docker
faqs:
  - question: "Homarr consomme combien de ressources sur un homelab ?"
    answer: "Compte environ 200 Mo de RAM pour le conteneur Homarr, contre une cinquantaine pour un dashboard statique comme Homer. Sur un Raspberry Pi ou un NAS vraiment limité, ça se sent. Un CPU modeste suffit largement pour l'usage courant d'une page d'accueil."
  - question: "Faut-il monter le socket Docker pour que Homarr fonctionne ?"
    answer: "Non, c'est optionnel. Sans /var/run/docker.sock, Homarr reste un dashboard de liens classique avec ses widgets. Avec, il affiche l'état de tes conteneurs et peut les piloter depuis l'interface, mais ça donne un accès direct au démon Docker, donc à protéger derrière de l'authentification."
  - question: "Que se passe-t-il si je perds la SECRET_ENCRYPTION_KEY de Homarr ?"
    answer: "Les identifiants et jetons d'intégration stockés en base deviennent illisibles. Tu dois recréer les comptes et reconfigurer les intégrations qui utilisent des clés API. Sauvegarde cette variable au même endroit que ton fichier compose, pas seulement dans ta mémoire."
---
> 💡 **TL;DR**
> - **C'est quoi ?** Un dashboard homelab qui se configure en glisser-déposer dans le navigateur, avec widgets, authentification multi-utilisateurs et intégrations natives (plus de 96 services)
> - **Pourquoi ?** Parce que t'en as marre d'éditer un fichier YAML à la main pour déplacer une icône de deux pixels
> - **Comment ?** Un conteneur Docker, un volume `appdata`, une clé de chiffrement, et t'as un cockpit homelab complet en moins de dix minutes

## Un dashboard qui se pilote à la souris, pas à coups de YAML

Tu connais la scène. Tu as monté un [Homer Dashboard](/homer-dashboard-docker-homelab/) ou un équivalent statique, tout est propre, mais dès que tu veux déplacer une tuile ou ajouter un service, tu rouvres un éditeur de texte, tu modifies un fichier YAML, tu relances le conteneur. Trois minutes pour un changement cosmétique. Sur la durée, ça use.

**Homarr Docker part du principe inverse.** Tu cliques, tu glisses, tu lâches, et c'est enregistré tout de suite. Pas de redémarrage, pas de fichier à rouvrir dans un terminal SSH depuis ton canapé. En plus de ça, ce dashboard embarque une authentification multi-utilisateurs native, un système de permissions et des intégrations qui vont au-delà du simple lien cliquable. Bon, on va pas se mentir, ça a un coût en ressources. On y revient.

## Table des matières

## Qu'est-ce que Homarr, et pour qui ?

Homarr Docker est un dashboard auto-hébergé open source, sous licence Apache-2.0, développé en TypeScript par l'équipe du projet `homarr-labs` sur GitHub. Le projet compte plusieurs milliers d'étoiles et une cadence de sorties soutenue, avec une version majeure 2.x qui a largement remplacé l'ancienne base 1.0.

**Point d'attention historique :** si tu as installé Homarr avant la version 1.0 avec l'ancienne image `ghcr.io/ajnart/homarr`, ce dépôt est archivé. L'image actuelle `ghcr.io/homarr-labs/homarr` n'est pas compatible avec les anciens montages de volumes. Il faut repartir d'une install Homarr Docker propre et réimporter ta configuration via l'export JSON, pas juste changer le tag d'image.

Ce qui distingue Homarr d'un dashboard statique :

- **Édition visuelle en direct** : tu organises tes tuiles, boards et widgets directement dans le navigateur
- **Plus de 96 intégrations** répertoriées : les *arr (Sonarr, Radarr), Plex, Jellyfin, Portainer, Proxmox, Home Assistant, Pi-hole, et bien d'autres
- **Widgets interactifs** : contrôle de téléchargements, statut de conteneurs, calendrier, météo, flux RSS
- **Authentification intégrée** : identifiants locaux, OIDC ou LDAP, avec gestion fine des droits par utilisateur
- **Plusieurs boards** : tu peux créer un tableau pour toi, un autre pour ta famille, avec des accès différents

## Homarr Docker vs Homepage vs Homer : lequel choisir ?

La vraie question c'est : qu'est-ce que tu veux gérer, un fichier YAML versionnable ou une interface qui fait tout le travail à ta place ?

[Homer](/homer-dashboard-docker-homelab/) est une page HTML statique, ultra-légère, sans backend. Tu l'édites à la main, elle n'a ni authentification ni widgets dynamiques. Parfait sur un Raspberry Pi qui tourne déjà quinze autres services.

Homepage (le projet concurrent, pas la page d'accueil de ton navigateur) reste dans la même philosophie : configuration entièrement en fichiers YAML montés en volume, très rapide, un excellent catalogue de widgets avec découverte automatique des conteneurs Docker. Mais aucune authentification native : si quelqu'un atteint le port, il voit tout, y compris les clés API que tes widgets utilisent pour interroger tes services.

Homarr se positionne ailleurs : un vrai backend Node.js, une base de données embarquée, de l'authentification multi-utilisateurs, et un éditeur visuel qui écrit la configuration pour toi. C'est plus proche d'un panneau de contrôle que d'une page de favoris.

| Critère | Homer | Homepage | Homarr |
|---------|-------|----------|--------|
| Configuration | HTML/YAML manuel | YAML manuel | Interface visuelle |
| RAM | ~20 Mo | ~50 Mo | ~200 Mo |
| Authentification | Aucune | Aucune | Native (locale, OIDC, LDAP) |
| Multi-utilisateurs | Non | Non | Oui, avec permissions |
| Intégrations Docker | Non | Découverte auto | Statut + contrôle des conteneurs |
| Config versionnable en Git | Oui | Oui | Partiellement (export JSON) |

Si tu gères déjà tout en Git et que tu veux l'empreinte la plus légère possible, Homepage ou Homer restent pertinents. Si tu veux une interface que ta famille peut utiliser sans toucher à un terminal, et des comptes séparés avec des droits différents, Homarr docker est le choix logique.

## Installer Homarr Docker avec Docker Compose

Avant de lancer ton install Homarr Docker, il te faut Docker Engine et le plugin Compose sur ta machine, et un accès SSH ou terminal. Aucune exigence particulière de RAM n'est documentée officiellement, mais compte un bon demi-gigaoctet de marge pour rester confortable, surtout si tu actives beaucoup d'intégrations.

Crée un répertoire dédié :

```bash
mkdir -p ~/docker/homarr && cd ~/docker/homarr
```

Génère une clé de chiffrement unique, elle protège les identifiants et jetons stockés en base :

```bash
openssl rand -hex 32
```

Crée le fichier `compose.yml` :

```yaml
services:
  homarr:
    container_name: homarr
    image: ghcr.io/homarr-labs/homarr:latest
    restart: unless-stopped
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock # optionnel, intégration Docker
      - ./appdata:/appdata
    environment:
      - SECRET_ENCRYPTION_KEY=colle_ici_ta_cle_generee
    ports:
      - "7575:7575"
```

Lance le conteneur :

```bash
docker compose up -d
```

Ouvre `http://IP_DU_SERVEUR:7575` dans ton navigateur. Le premier écran de Homarr Docker te demande de créer ton compte administrateur, c'est ta première authentification locale.

⚠️ **Sur le tag d'image.** `:latest` peut sauter à une version majeure sans prévenir et casser ta config du jour au lendemain. Si tu veux rester prudent, épingle un tag précis comme `v2.16.0`, ou au minimum la branche majeure `v2`.

⚠️ **Sur le socket Docker.** La ligne qui monte `/var/run/docker.sock` est facultative. Elle sert uniquement à afficher et piloter l'état de tes conteneurs depuis le dashboard. Si tu n'en as pas besoin, retire-la : donner accès au socket Docker à un conteneur, c'est lui donner un accès quasi équivalent à root sur l'hôte. Si tu veux déjà un outil dédié à la gestion de tes conteneurs avec ce même niveau d'accès, regarde plutôt [Portainer](/portainer-docker-interface-web-conteneurs/), pensé spécifiquement pour ça avec des contrôles d'accès plus fins.

## Configurer les widgets, intégrations et apps Docker

Une fois connecté à ton instance Homarr Docker, tu arrives sur un board vide. Clique sur l'icône d'édition en haut à droite, le mode édition s'active et tu peux glisser des tuiles depuis le panneau latéral.

**Ajouter une app** se fait en trois clics : nom, URL, icône (Homarr pioche automatiquement dans une large bibliothèque d'icônes de services connus). Pour une intégration plus poussée, Homarr propose un catalogue de plus de 96 services reconnus. Tu colles l'URL et, si le service le demande, une clé API, et le widget correspondant apparaît avec ses données en direct : progression de téléchargement pour qBittorrent, état de santé Plex, requêtes bloquées par Pi-hole, etc.

Depuis la version 2.15, un widget d'app peut être directement associé à un conteneur Docker détecté via le socket. Tu vois alors son statut (running, arrêté, en échec de santé) et tu peux le redémarrer sans sortir du dashboard.

✅ **Astuce multi-board.** Crée un board « Admin » avec tes outils sensibles (Portainer, reverse proxy, sauvegardes) accessible uniquement à ton compte, et un board « Famille » avec Jellyfin et le calendrier, accessible à un compte invité. C'est là que le multi-utilisateurs de Homarr prend tout son sens, contrairement à un dashboard statique où tout le monde voit tout.

Si tu gères plusieurs stacks Compose en parallèle de Homarr, jette un œil à [Dockge](/dockge-docker-gestionnaire-stacks-compose/) : ça te donne une interface web pour éditer et relancer tes fichiers compose sans repasser par un terminal à chaque modification.

## Authentification et sécurisation

Par défaut, Homarr Docker te demande de créer un compte admin au premier lancement. Pas de mode « accès invité ouvert » caché par défaut comme sur certains dashboards statiques, ça change la donne pour l'exposition sur Internet.

Pour une authentification d'entreprise ou de homelab avancé, Homarr supporte l'OIDC (Keycloak, Authentik, Pocket ID) et le LDAP, en plus des comptes locaux. Tu configures ça dans les paramètres d'administration, section authentification, sans toucher au fichier compose.

Si tu exposes Homarr Docker sur Internet, place-le derrière un reverse proxy en HTTPS plutôt que d'ouvrir le port 7575 directement. Désactive le port mapping direct si ton reverse proxy tourne sur le même réseau Docker, pour éviter un accès parallèle non chiffré.

## Mise à jour, sauvegarde et dépannage

Mettre à jour Homarr Docker suit le même réflexe que n'importe quel conteneur :

```bash
cd ~/docker/homarr
docker compose pull
docker compose up -d
```

Le dossier `./appdata` contient la base de données et toute ta configuration. C'est lui qu'il faut sauvegarder, pas le conteneur. Ajoute-le à ta routine de backup habituelle, au même titre que tes autres volumes homelab.

**Le dashboard reste vide ou perd mes réglages après un redémarrage.** Vérifie que le volume `./appdata:/appdata` est bien monté et pas juste créé dans le conteneur. Sans ce montage, chaque recréation du conteneur repart de zéro.

**Les widgets d'intégration n'affichent aucune donnée.** Vérifie que l'URL du service est joignable depuis le conteneur Homarr, pas seulement depuis ton navigateur. Si le service tourne dans un réseau Docker isolé, mets Homarr sur le même réseau ou utilise l'IP de l'hôte avec le port exposé.

**Le statut Docker des apps reste gris.** Le socket `/var/run/docker.sock` n'est probablement pas monté, ou le conteneur cible n'a pas de nom correspondant à celui attendu par l'app configurée dans Homarr.

**Je change de serveur et je veux tout migrer.** Utilise la fonction d'export de la configuration (format JSON) dans les paramètres, copie le fichier sur la nouvelle machine, et importe-le après la première installation. Garde la même `SECRET_ENCRYPTION_KEY` si tu veux que les jetons chiffrés restent lisibles.

💡 À lire aussi : [Plane Docker : un Jira auto-hébergé pour piloter tes projets](/plane-docker-gestion-projet-auto-heberge/), dans la même veine que cet article.

## Conclusion

Homarr docker, c'est le dashboard homelab pour qui préfère cliquer plutôt qu'éditer. Tu perds en légèreté face à Homer ou Homepage, tu gagnes en confort d'usage, en authentification native et en intégrations qui vont jusqu'à piloter tes conteneurs. Si ton homelab a dépassé le stade de la page de favoris et que plusieurs personnes y mettent les pieds, c'est exactement le genre d'outil qui justifie les 200 Mo de RAM qu'il demande.

Monte-le avec le compose ci-dessus, sauvegarde ton dossier `appdata` et ta clé de chiffrement, et tu as un cockpit homelab qui tient la route sur la durée.
