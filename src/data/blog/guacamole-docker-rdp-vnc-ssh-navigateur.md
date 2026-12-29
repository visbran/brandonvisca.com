---
title: "Apache Guacamole Docker : RDP, VNC et SSH dans un onglet du navigateur"
description: Apache Guacamole Docker permet RDP, VNC et SSH depuis un navigateur, sans client installé. Installation Docker Compose pas à pas.
pubDatetime: "2026-12-29T11:01:44+01:00"
modDatetime: "2026-12-28T08:00:00.000Z"
author: Brandon
tags:
  - linux
  - docker
  - ssh
  - reverse-proxy
  - intermediaire
featured: false
draft: false
focusKeyword: guacamole docker
faqs:
  - question: "Apache Guacamole Docker nécessite-t-il d'installer un client sur le poste qui se connecte ?"
    answer: "Non, c'est tout l'intérêt de l'outil. Guacamole restitue l'affichage RDP, VNC ou SSH en HTML5 pur dans le navigateur, sans extension ni client lourd. Un ordinateur, une tablette ou même un Chromebook suffisent pour prendre la main sur un serveur distant."
  - question: "Combien de RAM faut-il prévoir pour faire tourner Guacamole Docker sur un petit serveur ?"
    answer: "Les conteneurs guacd et guacamole restent légers au repos, autour de 200 à 400 Mo cumulés. La vraie consommation vient du nombre de sessions RDP ou VNC actives en simultané, chacune ajoutant son propre flux vidéo à encoder."
  - question: "Que se passe-t-il si je perds l'accès à la base de données MySQL ou PostgreSQL liée à Guacamole ?"
    answer: "Sans base de données accessible, l'application web ne démarre plus et affiche une erreur de connexion dans ses logs. Sauvegarde cette base au même titre que tes volumes Docker, c'est elle qui contient tous tes utilisateurs et toutes tes connexions configurées."
---
> 💡 **TL;DR**
> - Apache Guacamole Docker ouvre des sessions RDP, VNC, SSH et Telnet directement dans un onglet de navigateur, sans client ni extension à installer
> - Le déploiement tient dans un fichier Docker Compose avec trois conteneurs : guacd, une base MySQL ou PostgreSQL, et l'application web guacamole
> - Le schéma SQL ne se crée pas tout seul : il faut générer et exécuter un script `initdb.sh` avant le premier démarrage
> - Cet article couvre l'installation complète, l'initialisation de la base, la sécurisation et le dépannage des pannes les plus fréquentes

## Apache Guacamole Docker : un bureau distant qui vit dans ton navigateur

Tu as un serveur Windows à administrer depuis ton canapé, un Raspberry Pi en VNC planqué derrière un routeur, et trois VM Linux qui ne répondent qu'en SSH. Avant Guacamole, ça voulait dire trois clients différents installés sur chaque machine que tu utilises pour t'y connecter, plus la galère quand tu dépannes depuis un poste qui n'est pas le tien.

Apache Guacamole règle ce problème d'une façon radicale : il déplace tout le travail côté serveur. Le projet est maintenu par l'Apache Software Foundation sous licence Apache 2.0, gratuit, et repose sur deux briques. D'un côté `guacd`, un démon écrit en C qui parle nativement RDP, VNC, SSH et Telnet aux machines distantes. De l'autre, une application web Java qui traduit ce flux en HTML5 pur et l'envoie dans ton navigateur. Aucun plugin, aucun ActiveX, aucun client propriétaire : juste une page web qui affiche un bureau distant en direct.

Chez moi, c'est devenu la porte d'entrée pour tout ce qui n'est pas du SSH pur. Je garde [Termix](/termix-docker-terminal-ssh-web/) pour la gestion fine de mes serveurs SSH au quotidien, et Guacamole Docker pour les sessions RDP vers mes VM Windows ou VNC vers les machines qui n'ont pas de vrai terminal accessible autrement. La version courante au moment où j'écris ces lignes est la 1.6.0, publiée par le projet en juin 2025, avec les images officielles `guacamole/guacd` et `guacamole/guacamole` disponibles sur Docker Hub pour amd64 et arm64.

### Ce que Guacamole apporte concrètement

- **Multi-protocole natif** : RDP, VNC, SSH et Telnet sortent de la même interface, sans basculer d'outil selon la machine ciblée
- **Zéro agent côté cible** : tu te connectes à un serveur RDP ou VNC standard, Guacamole ne demande rien de spécial à installer dessus
- **Partage de session** et enregistrement vidéo des connexions, utile pour l'audit ou la formation d'un collègue
- **Authentification centralisée** avec gestion d'utilisateurs, de groupes et de permissions par connexion, stockée en base MySQL ou PostgreSQL

## Table des matières

## Installation d'Apache Guacamole avec Docker Compose

Le déploiement officiel repose sur trois conteneurs qui doivent se parler : `guacd` pour le protocole, une base de données pour les utilisateurs et les connexions, et `guacamole` pour l'interface web. Rien de tout ça ne communique correctement sans un réseau Docker commun.

### Prérequis

- Un hôte Linux avec Docker et Docker Compose installés
- Un port disponible pour l'interface web (8080 par défaut)
- Un reverse proxy si tu comptes exposer Guacamole en dehors de ton réseau local, abordé plus bas dans la partie sécurité

### Le fichier docker-compose.yml

Voici une configuration complète avec MySQL comme base de données :

```yaml
services:
  guacd:
    image: guacamole/guacd:1.6.0
    container_name: guacd
    restart: unless-stopped
    volumes:
      - guacd-drive:/drive:rw
      - guacd-record:/record:rw

  mysql:
    image: mysql:8.4
    container_name: guacamole-mysql
    restart: unless-stopped
    environment:
      MYSQL_ROOT_PASSWORD: "change_moi_en_prod"
      MYSQL_DATABASE: guacamole_db
      MYSQL_USER: guacamole_user
      MYSQL_PASSWORD: "change_moi_aussi"
    volumes:
      - guacamole-mysql:/var/lib/mysql

  guacamole:
    image: guacamole/guacamole:1.6.0
    container_name: guacamole
    restart: unless-stopped
    depends_on:
      - guacd
      - mysql
    environment:
      GUACD_HOSTNAME: guacd
      MYSQL_HOSTNAME: mysql
      MYSQL_DATABASE: guacamole_db
      MYSQL_USER: guacamole_user
      MYSQL_PASSWORD: "change_moi_aussi"
    ports:
      - "8080:8080"

volumes:
  guacd-drive:
  guacd-record:
  guacamole-mysql:
```

### Les points qui comptent dans cette configuration

**`GUACD_HOSTNAME: guacd`** remplace l'ancien `--link` historique des exemples Docker : les trois conteneurs d'un même fichier Compose partagent déjà un réseau interne, donc ils se résolvent par leur nom de service. Si tu oublies cette variable, Guacamole cherche `guacd` sur `localhost` et échoue silencieusement à chaque tentative de connexion.

**Les volumes `guacd-drive` et `guacd-record`** servent respectivement au transfert de fichiers vers les sessions RDP et à l'enregistrement vidéo des connexions, si tu actives cette option plus tard. Ils ne sont pas obligatoires pour démarrer, mais autant les prévoir dès le premier déploiement plutôt que de recréer le conteneur ensuite.

**Le mot de passe MySQL en clair** dans ce fichier n'est acceptable que pour un test rapide. Passe par un fichier `.env` ignoré de tout versionnement dès que ce conteneur touche un réseau partagé.

⚠️ Guacamole ne vérifie jamais, au démarrage, que `guacd` répond réellement sur le bon port. Si le conteneur `guacamole` se lance avant que `guacd` soit prêt, les premières tentatives de connexion échouent même si tout redémarre correctement quelques secondes plus tard.

## Initialiser le schéma de la base de données

C'est l'étape que presque tout le monde oublie en suivant un tutoriel trop vite : l'image `guacamole/guacamole` ne crée aucune table toute seule. Sans ce script, l'interface web s'affiche, mais la moindre tentative de connexion ou de création d'utilisateur échoue avec une erreur SQL en arrière-plan.

### Générer le script SQL

```bash
docker run --rm guacamole/guacamole:1.6.0 /opt/guacamole/bin/initdb.sh --mysql > initdb.sql
```

Pour PostgreSQL, remplace `--mysql` par `--postgres`.

### Créer la base, l'utilisateur, puis charger le schéma

```bash
docker exec -i guacamole-mysql mysql -uroot -p"change_moi_en_prod" guacamole_db < initdb.sql
```

Si tu es parti sur PostgreSQL, la séquence change légèrement : tu crées d'abord la base avec `createdb`, tu charges `initdb.sql` dessus avec `psql`, puis tu accordes à l'utilisateur applicatif les droits sur les tables et les séquences créées, sinon les premières écritures échouent même une fois le schéma en place.

Une fois ce script exécuté une seule fois, redémarre le conteneur `guacamole` et ouvre `http://IP_DU_SERVEUR:8080/guacamole/` dans ton navigateur.

```bash
docker compose up -d
docker compose logs -f guacamole
```

## Premiers pas après le lancement

Le compte par défaut est `guacadmin` / `guacadmin`. La vraie question, c'est de combien de temps ce mot de passe par défaut va rester en place si tu ne le changes pas tout de suite.

### Change le mot de passe administrateur immédiatement

Connecte-toi, va dans les paramètres du compte `guacadmin`, et change le mot de passe avant de créer la moindre connexion. Ce compte a tous les droits sur toutes les connexions et tous les utilisateurs de l'instance.

### Crée ta première connexion RDP, VNC ou SSH

Dans les paramètres, section Connexions, tu choisis le protocole, puis tu renseignes l'adresse, le port et les identifiants de la machine cible :

- **RDP** : port 3389 par défaut, identifiant et mot de passe Windows, avec options de résolution et de redirection de presse-papiers
- **VNC** : port 5900 par défaut, mot de passe VNC si le serveur en demande un
- **SSH** : port 22 par défaut, clé privée ou mot de passe, avec un vrai terminal dans le navigateur une fois connecté

Chaque connexion peut ensuite être affectée à un ou plusieurs groupes d'utilisateurs, avec des droits différents selon la personne : lecture seule, contrôle complet, ou droit de partager la session avec quelqu'un d'autre.

✅ Pour une dizaine de machines ou plus, regroupe tes connexions par groupe de connexions (dossiers) plutôt que de laisser une liste plate. Tu t'y retrouves plus vite, et l'attribution des droits par groupe devient bien plus simple à gérer dans la durée.

## Sécuriser ton instance Guacamole Docker exposée au navigateur

Une instance Guacamole mal protégée donne accès à tout ce qu'elle contrôle : des serveurs Windows en RDP jusqu'à des bastions SSH internes. Trois réflexes avant d'y toucher sérieusement.

**Jamais le port 8080 brut sur Internet.** Place un reverse proxy TLS devant, avec un certificat Let's Encrypt renouvelé automatiquement. Nginx Proxy Manager ou Caddy font l'affaire, et le trafic WebSocket utilisé par Guacamole pour streamer l'affichage doit être explicitement autorisé dans la configuration du proxy, sinon les sessions se figent après quelques secondes.

**Restreins l'accès réseau au strict nécessaire** avec le pare-feu de l'hôte. Si tu veux un contrôle plus fin que de simples règles `ufw`, un pare-feu basé sur [nftables](/nftables-docker-pare-feu-linux/) te permet de limiter l'accès au port 8080 à ton seul VLAN d'administration, sans ouvrir la porte au reste du réseau local.

```bash
sudo ufw allow from 192.168.1.0/24 to any port 8080
sudo ufw deny 8080/tcp
```

**Active l'authentification à deux facteurs.** Guacamole propose une extension TOTP officielle à installer dans le dossier `extensions` du conteneur web. Pour une instance qui centralise l'accès à ton infra entière, c'est un minimum, surtout si plusieurs personnes partagent la même instance.

⚠️ Guacamole ne limite pas nativement le nombre de tentatives de connexion échouées sans configuration supplémentaire. Si ton instance est accessible depuis Internet, mets un fail2ban ou une règle de limitation de débit en amont dans ton reverse proxy, sinon un compte faible devient une porte d'entrée évidente.

Une fois Guacamole en place, pense aussi à surveiller qu'il reste joignable. Une page de statut comme [Gatus](/gatus-docker-page-statut-health-check/) te prévient dès que le conteneur ou le port 8080 ne répond plus, ce qui évite de découvrir la panne seulement au moment où tu en as besoin pour dépanner autre chose.

## Guacamole face aux alternatives : client RDP natif, VNC classique et Termix

« Pourquoi pas juste un client RDP normal ? » C'est la question légitime à se poser avant de déployer trois conteneurs de plus sur ton serveur.

| Critère | Guacamole Docker | Client RDP/VNC natif | Termix |
|---|---|---|---|
| **Installation côté client** | Aucune, juste un navigateur | Un client par OS et par protocole | Aucune, navigateur ou app dédiée |
| **Protocoles supportés** | RDP, VNC, SSH, Telnet | Un seul protocole par client | SSH, RDP, VNC via plugins |
| **Centralisation multi-serveurs** | Oui, nativement | Non, profils gérés localement | Oui, dossiers et partage |
| **Partage de session en direct** | Oui | Rare, dépend du client | Partage d'hôtes, pas de session live |
| **Base de données requise** | Oui, MySQL ou PostgreSQL | Non | Non, SQLite par défaut |
| **Coût** | Gratuit, open source | Variable selon le client | Gratuit |

Un client RDP natif reste plus simple pour un usage ponctuel depuis ta propre machine. Guacamole devient intéressant à partir du moment où plusieurs personnes doivent accéder aux mêmes machines, depuis des postes différents, sans distribuer des mots de passe RDP à tout le monde. Pour le pur SSH au quotidien, je continue à préférer l'expérience plus légère de Termix, sans base de données à maintenir. Les deux outils ne se font pas vraiment concurrence : Guacamole couvre le bureau distant graphique, Termix couvre le terminal.

## Cas d'usage concrets et dépannage

### Bastion d'accès pour une équipe qui n'a pas tous les mêmes droits

Tu crées un compte par personne, tu attribues les connexions par groupe, et personne n'a besoin de connaître le mot de passe RDP réel du serveur de production. Si quelqu'un quitte l'équipe, tu supprimes son compte Guacamole, pas le mot de passe de dix machines différentes.

### Accès de secours depuis un poste qui n'est pas le tien

Un navigateur suffit. Si tu dépannes un serveur Windows depuis un ordinateur public ou le poste d'un collègue, tu n'installes rien et tu ne laisses aucun client RDP configuré derrière toi en repartant.

### Le conteneur guacamole démarre mais affiche une erreur de connexion à la base

```bash
docker compose logs --tail 50 guacamole
```

Si les logs mentionnent `Unable to connect to database`, vérifie que les noms des variables `MYSQL_HOSTNAME`, `MYSQL_DATABASE`, `MYSQL_USER` et `MYSQL_PASSWORD` correspondent exactement à ceux du conteneur de base de données, et que le schéma a bien été chargé avec `initdb.sql`.

### L'écran reste noir à la connexion RDP

C'est presque toujours une histoire de niveau de sécurité RDP côté serveur Windows. Dans les paramètres de connexion Guacamole, essaie de forcer `security-mode` sur `nla` ou `rdp` selon la configuration du serveur cible, et vérifie que le compte utilisé a bien le droit de connexion Bureau à distance sur la machine Windows.

### Les sessions se coupent après quelques secondes derrière un reverse proxy

C'est le symptôme classique d'un proxy qui ne transmet pas les connexions WebSocket. Vérifie que ta configuration Nginx ou Caddy inclut bien les en-têtes `Upgrade` et `Connection` pour le chemin `/guacamole/`, sinon le flux vidéo de la session se coupe dès que le navigateur tente de basculer en WebSocket.

### Les performances se dégradent avec plusieurs sessions simultanées

Chaque session RDP ou VNC encode un flux vidéo côté `guacd`. Si tu montes en charge avec une dizaine de connexions actives en même temps, surveille le CPU du conteneur `guacd` plutôt que celui de l'application web. Un vrai tableau de bord avec historique, comme celui que permet [Grafana couplé à Prometheus](/grafana-prometheus-docker-monitoring-pro/), aide à repérer si c'est le CPU, la bande passante ou la base de données qui sature en premier.

## Conclusion

Apache Guacamole Docker demande un peu plus d'installation qu'un simple client RDP, entre `guacd`, la base de données et le schéma à initialiser à la main. En échange, tu obtiens un point d'accès unique vers tous tes serveurs RDP, VNC et SSH, utilisable depuis n'importe quel navigateur, avec des droits granulaires par utilisateur et aucun client à distribuer ou mettre à jour sur les postes de ton équipe.

Pour un homelab qui accumule les VM Windows et les machines sans vrai terminal, ou pour une petite équipe qui a besoin d'un accès contrôlé sans exposer de mots de passe RDP, c'est le genre de service qui se déploie en une après-midi et qui simplifie vraiment la suite.
