---
title: "Termix Docker : un terminal SSH et tes serveurs dans le navigateur"
description: Termix Docker centralise SSH, bureau distant et fichiers de tes serveurs dans un navigateur. Installation Docker Compose et comparatif avec Termius.
pubDatetime: "2026-12-14T11:00:57+01:00"
modDatetime: "2026-12-13T08:00:00.000Z"
author: Brandon Visca
tags:
  - linux
  - docker
  - ssh
  - terminal
  - intermediaire
featured: false
draft: false
focusKeyword: termix docker
faqs:
  - question: "Termix Docker consomme-t-il beaucoup de ressources sur mon serveur ?"
    answer: "Non. Le cœur applicatif tourne sur Node.js avec SQLite par défaut, et tu actives seulement les plugins dont tu as besoin. Pour une dizaine de serveurs SSH, ça reste très raisonnable face à des outils comme Grafana ou une stack de monitoring complète."
  - question: "Est-ce que je peux gérer plusieurs serveurs SSH depuis une seule instance Termix ?"
    answer: "Oui, c'est le principe même de l'outil. Tu organises tes hôtes en dossiers imbriqués avec des tags, tu réutilises les mêmes identifiants ou clés SSH entre serveurs, et tu passes de l'un à l'autre en quelques clics depuis la même interface web."
  - question: "Que se passe-t-il si je perds l'accès à mon compte Termix ou à mon appareil de confiance ?"
    answer: "Les sessions sont révocables et les appareils de confiance sont listés dans ton profil. Si tu perds un appareil, connecte-toi depuis un autre et révoque la session compromise dans le journal d'audit avant de changer ton mot de passe."
---
> 💡 **TL;DR**
> - Termix Docker regroupe terminal SSH, bureau distant, gestionnaire de fichiers et métriques dans une seule interface web auto-hébergée
> - L'installation tient en un fichier Docker Compose avec une image officielle et un seul volume de données
> - Face à Termius, tu gagnes le contrôle total de tes données et zéro abonnement, au prix d'un serveur à maintenir toi-même
> - Cet article couvre l'installation complète, la sécurisation et le dépannage des cas les plus courants

## Table des matières

## Termix, c'est quoi exactement ?

Tu as combien de terminaux ouverts là, maintenant ? Un pour le serveur Nextcloud, un pour le NAS, un troisième pour le Raspberry Pi qui fait tourner Pi-hole. Chaque session SSH dans son propre onglet, ses propres clés, et aucune vue d'ensemble si tu dois montrer ton infra à quelqu'un d'autre.

Termix résout exactement ce problème. C'est une plateforme auto-hébergée et open source qui centralise la gestion de serveurs derrière une seule interface web : terminal SSH, bureau à distance (RDP, VNC, Telnet), gestionnaire de fichiers, supervision Docker et Podman, et métriques système. Le projet est maintenu par l'organisation Termix-SSH sous licence Apache 2.0, avec un cœur applicatif léger et une architecture par plugins : tu actives ce qui te sert, tu ignores le reste.

Chez moi, c'est devenu le point d'entrée unique vers mon homelab. Plus besoin de jongler entre iTerm, un client RDP et un gestionnaire SFTP séparé. Un onglet navigateur, une URL, et tous mes serveurs sont à portée de clic.

### Ce que Termix apporte concrètement

Le cœur de Termix (hôtes, dossiers, identifiants, utilisateurs, partage) est présent sur toute installation. Autour, plus de 25 plugins officiels couvrent :

- **Terminal SSH** avec onglets, écran partagé et historique de commandes
- **Bureau à distance** intégré pour RDP, VNC et Telnet, sans logiciel client séparé
- **Gestionnaire de fichiers** par SFTP, pour éditer un fichier de config sans ouvrir [tmux](/tmux-guide-multiplexeur-terminal/) juste pour lancer un éditeur en CLI
- **Supervision Docker et Podman** avec logs, stats et console directement depuis l'hôte distant
- **Partage** d'hôtes et d'identifiants entre comptes, avec des niveaux d'accès (connexion, lecture, édition, gestion)
- **Sécurité** : TOTP, passkeys, SSO via OpenID Connect, GitHub ou Google, et un journal d'audit complet

Tu l'utilises depuis un navigateur, mais aussi via une application de bureau, une app mobile, ou une CLI dédiée qui ouvre une session SSH en ligne de commande à travers la même connexion que l'interface web.

## Installation de Termix Docker avec Docker Compose

Passons à la partie pratique : déployer Termix Docker sur ton serveur. L'image officielle est publiée sur GitHub Container Registry et sur Docker Hub, et couvre les architectures amd64 et arm64.

### Prérequis

- Un hôte Linux avec Docker et Docker Compose installés
- Un port disponible pour l'interface web (8080 par défaut)
- Idéalement un reverse proxy devant Termix si tu comptes l'exposer en dehors de ton réseau local

### Le fichier docker-compose.yml

Voici la configuration minimale pour lancer Termix Docker :

```yaml
services:
  termix:
    image: ghcr.io/termix-ssh/termix:latest
    container_name: termix
    restart: unless-stopped
    ports:
      - "8080:8080"
    volumes:
      - termix-data:/app/data
    environment:
      PORT: "8080"

volumes:
  termix-data:
```

Lance le conteneur :

```bash
cd /chemin/vers/ton/docker-compose
sudo docker compose up -d
```

Vérifie que tout tourne :

```bash
sudo docker logs termix
```

Ouvre ensuite `http://IP_DU_SERVEUR:8080` dans ton navigateur. Le premier lancement te guide pour créer ton compte administrateur local.

### Explications sur les options

**Le volume `termix-data:/app/data`** est le point critique de ce déploiement Termix Docker. Il contient la base de données (SQLite par défaut), les clés de chiffrement, les plugins installés, les fichiers envoyés et les enregistrements de session. Sans ce volume persistant, tu perds tous tes hôtes et identifiants au moindre redémarrage du conteneur.

**Si tu préfères un bind mount** plutôt qu'un volume nommé (par exemple `./termix-data:/app/data`), le dossier doit appartenir à l'utilisateur du conteneur. Ajoute les variables `PUID` et `PGID` (généralement `1000` sur un hôte avec un seul utilisateur) pour éviter les erreurs de permissions au démarrage.

**Pour activer HTTPS directement dans le conteneur**, sans reverse proxy, ajoute `ENABLE_SSL: "true"` et expose le port `8443` (modifiable via `SSL_PORT`). En pratique, je préfère laisser cette tâche à un reverse proxy comme Caddy ou Nginx Proxy Manager, qui gère aussi le renouvellement des certificats Let's Encrypt.

⚠️ Si tu gères déjà plusieurs serveurs auto-hébergés chez toi, pense à superviser leur disponibilité en parallèle de Termix. Une page de statut comme [Gatus](/gatus-docker-page-statut-health-check/) te prévient dès qu'un service tombe, pendant que Termix te sert à t'y connecter pour corriger le problème.

### Bases de données alternatives

SQLite convient très bien pour un usage perso ou une petite équipe. Si tu gères des dizaines de comptes partagés ou que tu veux sauvegarder la base à chaud sans arrêter le conteneur, Termix supporte aussi PostgreSQL et MySQL en remplacement, via des variables d'environnement dédiées dans la documentation officielle.

## Configuration de base après le premier lancement

Une fois connecté à ton instance Termix Docker, trois choses à faire avant d'ajouter le moindre serveur.

### Active l'authentification à deux facteurs

Dans les paramètres de ton compte, active TOTP ou une passkey. Ton instance Termix centralise les identifiants de tous tes serveurs : c'est la pire cible possible pour un compte sans protection supplémentaire. Si tu gères déjà du SSO en interne (Authentik, Authelia), connecte Termix dessus via OpenID Connect plutôt que de créer un compte local de plus.

### Ajoute tes premiers hôtes

Crée un dossier par environnement (production, homelab, tests), puis ajoute tes serveurs avec leur IP ou nom d'hôte, le port SSH, et soit un mot de passe, soit une clé privée. Les identifiants peuvent être réutilisés entre plusieurs hôtes, ce qui évite de ressaisir la même clé dix fois pour dix VM derrière le même bastion.

### Choisis tes plugins

Le terminal SSH est activé par défaut. Ajoute le gestionnaire de fichiers si tu édites souvent des configs à distance, et le plugin Docker si tu administres déjà des conteneurs sur tes hôtes. Si tu fais du monitoring plus poussé, le plugin métriques de Termix donne un aperçu rapide, mais pour un vrai tableau de bord avec historique, je reste sur [Grafana et Prometheus](/grafana-prometheus-docker-monitoring-pro/) en complément.

## Termix vs Termius : le comparatif

« Termix vs Termius » revient souvent dans les recherches, et c'est normal : les noms se ressemblent, mais les deux outils ne jouent pas dans la même catégorie.

| Critère | Termix | Termius |
|---|---|---|
| **Hébergement** | Auto-hébergé, tu contrôles le serveur | SaaS, identifiants synchronisés chez l'éditeur sur les plans payants |
| **Licence** | Open source (Apache 2.0) | Propriétaire |
| **Terminal SSH** | Oui, plugin natif | Oui, natif |
| **Bureau à distance** | RDP, VNC, Telnet intégrés | Non |
| **Gestion de fichiers** | Plugin SFTP intégré | Oui, SFTP |
| **Partage d'équipe** | Rôles et partage granulaire inclus | Réservé aux offres payantes |
| **Coût** | Gratuit, aucune offre payante | Gratuit limité, puis abonnement mensuel par offre croissante |
| **Dépendance réseau** | Fonctionne en local, zéro cloud tiers | Nécessite le cloud Termius pour la synchro |

La vraie question c'est : veux-tu héberger toi-même ou payer pour la synchronisation et le support ? Termius reste excellent si tu veux une app native soignée sur mobile et desktop sans jamais toucher à un serveur. Termix Docker demande que tu maintiennes un conteneur, mais tes identifiants et tes sessions ne quittent jamais ton infrastructure, et tu n'as pas de ligne d'abonnement récurrente.

Pour une petite équipe qui a déjà un homelab ou un VPS, Termix Docker devient vite le choix logique : les fonctionnalités de partage et de rôles, payantes ailleurs, sont incluses d'office.

## Sécuriser ton instance Termix

Ton instance Termix Docker détient potentiellement les clés d'accès à tout ton parc de serveurs. Ne la traite pas comme un service accessoire.

**Ne jamais exposer le port 8080 brut sur Internet.** Place un reverse proxy TLS devant, avec HSTS activé. Si tu n'as pas d'IP fixe ou que tu veux éviter d'ouvrir des ports entrants, un tunnel sortant type Cloudflare Tunnel ou [Tailscale](/networkmanager-cli-configurer-reseau/) fait très bien l'affaire pour n'exposer Termix qu'à tes propres appareils.

**Limite l'accès réseau au strict nécessaire** avec le pare-feu de l'hôte :

```bash
sudo ufw allow from 192.168.1.0/24 to any port 8080
sudo ufw deny 8080/tcp
```

**Active le chiffrement de la base sur disque** si l'option est disponible dans tes paramètres avancés. Combiné au chiffrement des secrets par utilisateur déjà présent par défaut, ça limite les dégâts si quelqu'un met la main sur ton volume `termix-data`.

**Surveille le journal d'audit** régulièrement. Chaque connexion, chaque modification d'hôte ou de rôle y est enregistrée. C'est le premier endroit où regarder si un comportement te semble anormal sur un de tes serveurs.

✅ Sauvegarde ton volume `termix-data` au même titre que n'importe quelle base critique. C'est le seul endroit où vivent tes hôtes, tes identifiants et tes clés. Une simple archive planifiée suffit :

```bash
docker run --rm -v termix-data:/data -v $(pwd):/backup alpine \
  tar czf /backup/termix-backup.tar.gz -C /data .
```

## Cas d'usage concrets pour ton homelab

### Accéder à tes serveurs depuis un iPad ou un Chromebook

Tu n'as pas toujours ton laptop sous la main. Avec Termix Docker, un navigateur suffit : tu ouvres l'URL, tu te connectes, et tu as un terminal SSH complet vers n'importe lequel de tes hôtes. Pratique pour redémarrer un conteneur en panne depuis un canapé.

### Gérer Docker sur plusieurs hôtes sans multiplier les outils

Si tu as des services répartis sur plusieurs machines (un hôte pour les médias, un autre pour les bases de données), le plugin Docker de Termix te donne les logs et les stats de chaque conteneur distant, sans installer Portainer partout. Pour le suivi dans la durée, ça reste complémentaire d'un vrai monitoring comme celui que je décris pour un [serveur NTP Chrony](/chrony-docker-serveur-ntp-homelab/) et le reste de la stack d'observabilité d'un homelab.

### Onboarder un collègue ou un ami qui t'aide sur l'infra

Plutôt que de distribuer une clé SSH partagée (mauvaise pratique classique), tu crées un compte Termix avec un rôle limité : accès en lecture sur certains dossiers d'hôtes, sans droit de suppression. Chaque action reste tracée séparément dans le journal d'audit.

## Dépannage des problèmes courants

### Le conteneur démarre mais l'interface reste inaccessible

Vérifie que le port mappé correspond bien à la variable `PORT` définie dans l'environnement. Si tu as changé l'un sans l'autre, le conteneur écoute sur un port différent de celui exposé.

```bash
sudo docker logs --tail 50 termix
sudo ss -tlnp | grep 8080
```

### Erreur de permissions sur le volume après un bind mount

C'est le cas classique où `PUID` et `PGID` ne correspondent pas au propriétaire réel du dossier monté. Vérifie l'UID de ton utilisateur avec `id ton-utilisateur`, ajuste les variables, et relance le conteneur.

### Une session SSH se coupe sans raison apparente

Avant de blâmer Termix, vérifie les logs côté serveur distant, avec [journalctl](/journalctl-guide-logs-systemd-linux/) pour repérer une coupure sshd ou un timeout réseau. Les connexions longues bénéficient aussi d'un multiplexeur côté serveur distant : si tu lances des tâches longues, garde l'habitude d'ouvrir ta session dans un tmux pour qu'elle survive à une déconnexion, que tu passes par Termix ou par un terminal classique.

### Impossible de se reconnecter après une mise à jour

Avant toute montée de version, exporte tes hôtes depuis les paramètres (fonction d'import/export du cœur) et sauvegarde le volume `termix-data`. En cas de souci après un `docker compose pull`, tu reviens à l'image précédente le temps de diagnostiquer :

```bash
docker compose down
docker compose pull
docker compose up -d
```

💡 À lire aussi : [Apache Guacamole Docker : RDP, VNC et SSH dans un onglet du navigateur](/guacamole-docker-rdp-vnc-ssh-navigateur/), dans la même veine que cet article.

## Conclusion

Termix Docker n'est pas qu'un terminal SSH de plus dans ton navigateur. C'est un point d'entrée unique vers tout ton parc de serveurs, avec le bureau à distance, le gestionnaire de fichiers et la supervision Docker en bonus, sans jamais faire transiter tes identifiants par un cloud tiers. Face à Termius, le compromis est clair : tu maintiens un conteneur de plus, mais tu gardes la main sur où vivent tes clés et tes mots de passe, sans facture mensuelle qui grimpe avec le nombre d'utilisateurs.

Pour un homelab ou une petite équipe qui a déjà l'habitude de Docker, c'est un service qui se met en place en quelques minutes et qui change vraiment la façon dont tu accèdes au reste de ton infrastructure au quotidien.
