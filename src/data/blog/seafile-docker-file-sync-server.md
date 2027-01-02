---
title: "Seafile Docker : synchronisation par bibliothèques et déduplication côté client"
description: "Seafile Docker : installe ce serveur de synchronisation par bibliothèques, avec déduplication côté client, face à Nextcloud et Syncthing."
pubDatetime: "2027-01-02T11:02:58+01:00"
modDatetime: "2027-01-01T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - auto-hebergement
  - stockage
  - intermediaire
featured: false
draft: false
focusKeyword: seafile docker
faqs:
  - question: "Si j'active le chiffrement d'une bibliothèque Seafile et que j'oublie la phrase secrète, je perds tout ?"
    answer: "Oui, c'est voulu : le chiffrement est zero-knowledge, le serveur ne connaît jamais ta phrase. Seafile te propose une clé de récupération à générer et à ranger à part au moment de la création, c'est ta seule porte de sortie si tu oublies le mot de passe."
  - question: "La déduplication côté client de Seafile Docker change quoi par rapport à un simple rsync ?"
    answer: "Chaque fichier est découpé en blocs, et seuls les blocs modifiés voyagent et se stockent à nouveau. Un gros fichier PDF corrigé sur une seule page ne resynchronise pas les autres pages, ce qui économise de la bande passante et de l'espace disque serveur."
  - question: "Seafile Docker en édition Community reste-t-il gratuit sur la durée ?"
    answer: "Oui, l'édition Community est open source et le reste, sans limite de comptes ni de bibliothèques. L'édition Pro, payante par utilisateur et par an, ajoute LDAP/AD, SSO, les journaux d'audit et la haute disponibilité, réservée aux besoins d'entreprise."
---
> 💡 **TL;DR**
> - Seafile Docker synchronise tes fichiers par bibliothèques indépendantes, avec déduplication par blocs côté client et chiffrement optionnel zero-knowledge
> - Depuis la version 13, la Community Edition s'installe uniquement via Docker Compose : MariaDB, Memcached et le service Seafile dans une seule stack
> - Face à Nextcloud, Seafile Docker reste plus léger et plus rapide sur les gros volumes, au prix d'un écosystème d'applications bien plus restreint

Tu as déjà passé une soirée entière à attendre qu'un Nextcloud resynchronise un dossier de 40 Go après une simple réorganisation de sous-dossiers ? Chez moi, c'est exactement ce qui m'a poussé à regarder ailleurs. Seafile Docker part d'un principe différent : au lieu de traiter tous tes fichiers comme une seule masse à synchroniser, il les range dans des bibliothèques indépendantes et ne retransmet que les blocs qui ont vraiment changé.

## Table des matières

## Seafile Docker, c'est quoi exactement

Seafile est développé par Seafile Ltd., une société qui publie le cœur du projet en open source sur GitHub (`haiwen/seafile`, plus de 15 000 stars) sous licence GPL côté serveur. L'idée centrale, c'est la bibliothèque : plutôt qu'un gros dossier racine partagé entre tous tes appareils, tu crées autant de bibliothèques que tu as de besoins distincts, chacune avec ses propres droits de partage, son propre historique de versions, et éventuellement son propre chiffrement.

Techniquement, chaque fichier déposé dans une bibliothèque est découpé en blocs de quelques mégaoctets, un peu comme le fait Git avec ses objets. Seafile Docker calcule une empreinte de chaque bloc et ne retransmet que ceux qui ont changé depuis la dernière synchronisation. Modifie une ligne dans un fichier de 2 Go, et seul le bloc concerné repart sur le réseau, pas le fichier entier. C'est cette déduplication côté client qui fait la réputation de rapidité de l'outil sur les gros volumes, là où une synchronisation naïve retransmettrait tout à chaque changement.

Autre brique importante : le chiffrement optionnel par bibliothèque. Tu peux décider qu'une bibliothèque donnée reste chiffrée de bout en bout, avec une clé dérivée de ta phrase secrète que le serveur ne voit jamais. Pratique pour des documents sensibles, à condition de ne jamais perdre cette phrase : sans la clé de récupération générée à la création, personne, pas même toi en tant qu'admin, ne peut déchiffrer la bibliothèque.

## Seafile Docker face à Nextcloud et Syncthing

Ces trois outils répondent à des besoins qui se ressemblent en surface, mais leurs architectures divergent nettement.

| Critère | Seafile Docker | Nextcloud | Syncthing |
|---|---|---|---|
| Modèle | Serveur central, bibliothèques indépendantes | Serveur central, dossier unique par compte | P2P sans serveur central |
| Déduplication | Par blocs, côté client | Non (sync fichier entier) | Par blocs, côté client |
| Chiffrement par dossier | Oui, optionnel, zero-knowledge | Via une app tierce | Non (chiffre le transport, pas le stockage serveur) |
| Écosystème d'apps | Restreint (wiki, édition collaborative en Pro) | Très large (calendrier, contacts, photos...) | Aucun, c'est juste de la synchro |
| Installation Docker officielle | Oui, Docker Compose obligatoire depuis la v13 | Oui | Oui |
| Ressources pour un petit serveur | Modérées (MariaDB + Memcached) | Plus lourdes (PHP + base + cron) | Très légères (~50 Mo RAM) |

Dans les faits, je choisis Nextcloud quand le client veut un vrai bureau numérique avec calendrier et contacts en plus du stockage. Je choisis Seafile Docker quand le besoin est d'abord un serveur de fichiers d'équipe rapide, avec une vraie notion de bibliothèques séparées par projet. Et je garde [Syncthing](/syncthing-docker-synchronisation-fichiers/) pour la synchro peer-to-peer entre mes propres machines, sans serveur central à maintenir.

Si ta vraie motivation derrière tout ça, c'est de sortir tes données des clouds américains, mon [guide complet de l'indépendance numérique](/independance-numerique-2025-guide-complet/) remet ce choix dans un cadre plus large, au-delà du seul stockage de fichiers.

## Installation de Seafile Docker avec Docker Compose

Depuis la version 13.0, l'édition Community ne propose plus de paquet binaire : Docker est devenu la seule méthode d'installation supportée par l'éditeur. C'est en fait une bonne nouvelle pour quiconque gère déjà ses services en conteneurs, puisque ça élimine les vieux soucis de dépendances Python et de versions de MariaDB incompatibles qui pourrissaient les installations manuelles.

Crée un dossier dédié et le fichier `docker-compose.yml` :

```yaml
services:
  db:
    image: mariadb:10.11
    container_name: seafile-mysql
    environment:
      - MYSQL_ROOT_PASSWORD=change-moi-en-mot-de-passe-solide
      - MYSQL_LOG_CONSOLE=true
    volumes:
      - /opt/seafile-mysql/db:/var/lib/mysql
    restart: unless-stopped

  memcached:
    image: memcached:1.6
    container_name: seafile-memcached
    entrypoint: memcached -m 256
    restart: unless-stopped

  seafile:
    image: seafileltd/seafile-mc:latest
    container_name: seafile
    ports:
      - "80:80"
      # - "443:443"        # decommente si SEAFILE_SERVER_LETSENCRYPT=true
    volumes:
      - /opt/seafile-data:/shared
    environment:
      - DB_HOST=db
      - DB_ROOT_PASSWD=change-moi-en-mot-de-passe-solide
      - SEAFILE_ADMIN_EMAIL=admin@tondomaine.fr
      - SEAFILE_ADMIN_PASSWORD=change-moi-aussi
      - SEAFILE_SERVER_HOSTNAME=seafile.tondomaine.fr
      - SEAFILE_SERVER_LETSENCRYPT=false
      - TIME_ZONE=Europe/Paris
    depends_on:
      - db
      - memcached
    restart: unless-stopped
```

Quelques points qui méritent d'être clarifiés avant de lancer quoi que ce soit :

- `DB_ROOT_PASSWD` doit être identique à `MYSQL_ROOT_PASSWORD` du service `db`, sans quoi Seafile ne pourra pas créer ses bases au premier démarrage.
- `/opt/seafile-data` contient toute la configuration, les logs et, si tu actives Let's Encrypt, les certificats. Le manuel officiel déconseille d'en changer le chemin une fois l'instance en production.
- `SEAFILE_SERVER_HOSTNAME` doit correspondre au nom de domaine réel par lequel tu comptes accéder au service, sinon les liens de partage générés pointeront vers la mauvaise adresse.

Démarre la stack :

```bash
mkdir -p /opt/seafile && cd /opt/seafile
docker compose up -d
docker compose logs -f seafile
```

Le premier démarrage prend quelques minutes le temps que Seafile initialise ses tables. L'interface web est ensuite accessible sur `http://seafile.tondomaine.fr`, avec le compte admin défini dans `SEAFILE_ADMIN_EMAIL` et `SEAFILE_ADMIN_PASSWORD`.

💡 Si tu gères déjà plusieurs stacks Compose sur le même serveur, ajouter celle-ci à [Dockge](/dockge-docker-gestionnaire-stacks-compose/) t'évite de retaper les commandes SSH à chaque mise à jour d'image.

## Créer et organiser des bibliothèques

Une fois connecté à l'interface, la première chose à faire est de créer tes bibliothèques plutôt que de tout mettre dans un dossier unique.

### Créer une bibliothèque

- Clique sur **Mes bibliothèques → Nouvelle bibliothèque**
- Donne un nom explicite par usage ou par projet (`compta-2027`, `dossiers-clients`, `photos-famille`)
- Coche **Chiffrer cette bibliothèque** si le contenu est sensible, et note la clé de récupération affichée tout de suite après
- Choisis le propriétaire si tu crées la bibliothèque pour un autre utilisateur

### Synchroniser avec le client desktop

Le client officiel (Windows, macOS, Linux) se connecte à ton serveur via son URL et ton compte. Tu choisis ensuite, bibliothèque par bibliothèque, lesquelles synchroniser localement et dans quel dossier. C'est la grosse différence avec un Nextcloud classique : tu ne synchronises pas « tout ou rien », tu composes ton propre sous-ensemble par appareil. Le laptop peut n'embarquer que `dossiers-clients`, pendant que le serveur NAS garde tout en local pour la sauvegarde.

### Cas d'usage concret : un petit serveur de fichiers d'équipe

Pour une équipe de cinq à vingt personnes, je structure en général une bibliothèque par service ou par projet, avec des droits de lecture/écriture distincts par groupe. Chaque membre ne synchronise localement que ce qui le concerne, et les gros fichiers figés (archives, exports comptables anciens) restent dans des bibliothèques consultées uniquement via l'interface web, jamais synchronisées en local. Si cette équipe numérise aussi des documents papier, brancher [Paperless-ngx](/paperless-ngx-docker-guide-auto-hebergement/) en amont et y stocker les PDF finaux dans une bibliothèque Seafile dédiée donne un classement propre sans dupliquer le travail d'OCR.

## Sécuriser Seafile Docker

⚠️ Le fichier Compose ci-dessus expose le port 80 en clair par défaut. Ne le laisse jamais tel quel sur un serveur accessible depuis Internet.

### Passer en HTTPS

Deux options réalistes : activer `SEAFILE_SERVER_LETSENCRYPT=true` pour que le conteneur gère lui-même le certificat, ou laisser cette variable à `false` et placer un reverse proxy devant, avec `FORCE_HTTPS_IN_CONF=true` pour que Seafile sache qu'il est servi en HTTPS même si le conteneur lui-même ne voit que du trafic HTTP interne. Un Caddy ou un Nginx Proxy Manager devant la stack fait parfaitement l'affaire si tu gères déjà d'autres services ainsi.

### Ne jamais exposer la base de données

Le service `db` ci-dessus ne publie aucun port vers l'hôte, ce qui est volontaire : MariaDB ne doit être joignable que depuis le réseau Docker interne, jamais depuis Internet. Vérifie que ton fichier final ne contient pas de ligne `ports:` ajoutée par erreur sous ce service.

### Sauvegarder ce qui compte vraiment

`/opt/seafile-data` et le volume MySQL sont les deux seuls éléments à sauvegarder pour pouvoir restaurer une instance complète après un crash disque. Les bibliothèques chiffrées restent illisibles sans la phrase secrète de l'utilisateur, donc une sauvegarde de la base ne remplace pas la conservation des clés de récupération ailleurs, sur un support séparé.

### Authentification à deux facteurs

✅ Active la double authentification sur les comptes admin au minimum, depuis **Paramètres système → Sécurité**. Une bibliothèque chiffrée protège le contenu, mais un compte admin compromis permet de tout supprimer ou de tout partager publiquement sans jamais toucher au chiffrement.

## Dépannage rapide

**Le conteneur `seafile` redémarre en boucle juste après le lancement**

Vérifie en premier lieu que `DB_ROOT_PASSWD` correspond exactement à `MYSQL_ROOT_PASSWORD`. C'est de loin la cause la plus fréquente d'un échec au premier démarrage, avant même un souci réseau entre les conteneurs.

**Les liens de partage pointent vers la mauvaise adresse**

`SEAFILE_SERVER_HOSTNAME` se fige dans la configuration interne dès le premier démarrage. Si tu le changes après coup, édite aussi directement `seahub_settings.py` dans le volume de données, une simple variable d'environnement modifiée ne suffit pas à corriger les liens déjà générés.

**Je veux suivre ce qui se passe en temps réel sur les trois conteneurs**

```bash
docker compose logs -f
```

Si tu fais tourner d'autres services à côté et que jongler entre plusieurs `docker compose logs` devient pénible, [Dozzle](/dozzle-docker-visionneuse-logs-web/) centralise l'affichage de tous tes conteneurs dans une seule interface web, sans config lourde.

**Un utilisateur ne voit plus sa bibliothèque après une mise à jour**

Regarde d'abord les droits de partage dans l'interface admin avant de suspecter un bug : une bibliothèque retirée par erreur d'un groupe redevient invisible côté client, sans message d'erreur explicite.

## Conclusion

Seafile Docker n'a pas vocation à remplacer un Nextcloud qui te sert aussi de calendrier et de carnet d'adresses. Il vise un besoin plus étroit et le couvre très bien : synchroniser des fichiers par bibliothèques séparées, avec une déduplication par blocs qui évite de retransmettre des gigaoctets pour une modification mineure, et un chiffrement optionnel qui tient la route même face à un admin curieux. Pour une petite équipe qui veut juste un serveur de fichiers rapide et bien rangé, sans l'empilement d'applications d'un Nextcloud complet, c'est exactement la bonne taille d'outil.
