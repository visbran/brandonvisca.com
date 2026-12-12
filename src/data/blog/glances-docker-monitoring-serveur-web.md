---
title: "Glances Docker : surveiller ton serveur depuis le navigateur"
description: Installe Glances Docker pour monitorer CPU, RAM, disques et conteneurs en temps réel depuis ton navigateur, sans configuration lourde.
pubDatetime: "2026-12-12T11:01:14+01:00"
modDatetime: "2026-12-11T08:00:00.000Z"
author: Brandon
tags:
  - linux
  - monitoring
  - dashboard
  - intermediaire
featured: false
draft: false
focusKeyword: glances docker
faqs:
  - question: "Glances Docker consomme combien de ressources sur un petit serveur ?"
    answer: "Très peu en usage normal : quelques pour cent de CPU et une poignée de dizaines de Mo de RAM pour l'image Alpine minimale. C'est négligeable même sur un NAS ou un Raspberry Pi."
  - question: "Faut-il payer une licence pour utiliser Glances ?"
    answer: "Non. Glances est un projet open-source sous licence LGPL, développé par Nicolas Hennion. Aucune fonctionnalité verrouillée, aucune version payante à débloquer."
  - question: "Glances Docker peut-il remplacer un vrai système d'alertes comme Prometheus Alertmanager ?"
    answer: "Pas vraiment. Glances colore ses seuils dans le dashboard mais ne notifie personne par email ou Discord nativement. Pour des alertes actives, ajoute un outil dédié derrière."
---
> 💡 **TL;DR**
> - Glances Docker donne un dashboard web complet (CPU, RAM, disques, réseau, conteneurs) en un seul conteneur, sans base de données à gérer.
> - Installation en 5 minutes avec `nicolargo/glances` et la variable `GLANCES_OPT=-w`, dashboard sur le port 61208.
> - Open-source et gratuit, mais à ne jamais exposer tel quel sur Internet sans protection.

T'as un serveur qui tourne tranquille depuis des mois, et un jour il se met à ramer sans prévenir. CPU en vrac ? RAM saturée ? Un conteneur qui boucle et bouffe tout le disque ? Sans outil de monitoring, tu passes dix minutes à taper `top`, `df -h` et `docker stats` dans trois terminaux différents, en espérant repérer le coupable avant que ça plante pour de bon.

Glances Docker résout ce problème avec un seul conteneur. Pas de base de données à provisionner, pas de dashboards à importer, pas de requêtes à écrire. Tu lances l'image, tu ouvres ton navigateur, et t'as déjà tout sous les yeux.

## Table des matières

## Pourquoi Glances Docker pour surveiller ton serveur

Glances est un outil Python développé par Nicolas Hennion (alias nicolargo), open-source sous licence LGPL-3.0. À l'origine, c'était un remplaçant de `htop` dans le terminal, en mode curses. Avec le temps, le projet a ajouté un serveur web intégré et une API REST, ce qui en fait aujourd'hui bien plus qu'une simple alternative à `top`.

Ce qui change la donne avec la version Docker, c'est que tu n'as plus besoin d'installer Python ni de gérer des dépendances système. L'image officielle `nicolargo/glances` embarque tout, et le projet est maintenu activement : une refonte majeure est sortie début décembre 2026, preuve que le développement continue.

Concrètement, Glances Docker te donne en une page :

- L'usage CPU, par cœur et agrégé, avec le load average
- La RAM et le swap, avec un code couleur qui passe à l'orange puis au rouge selon les seuils
- Les disques, en lecture/écriture et en espace restant par partition
- Le réseau, interface par interface
- Les capteurs de température si le matériel les expose
- Les processus les plus gourmands, triés en direct
- Les conteneurs Docker, un par un, s'il a accès au socket

Rien à configurer pour obtenir ça. Spoiler : ça va marcher dès le premier démarrage, c'est tout l'intérêt du truc.

## Installer Glances Docker avec Docker Compose

Crée un dossier `glances` et un fichier `docker-compose.yml` dedans :

```yaml
services:
  glances:
    image: nicolargo/glances:latest-full
    container_name: glances
    restart: unless-stopped
    pid: host
    ports:
      - "61208-61209:61208-61209"
    environment:
      - GLANCES_OPT=-w
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock:ro
```

Lance-le :

```bash
docker compose up -d
```

Attends quelques secondes, puis ouvre `http://IP-DU-SERVEUR:61208` dans ton navigateur. Le dashboard s'affiche directement, sans écran de login, sans assistant d'installation. Mon setup perso tourne avec exactement ce compose depuis plusieurs semaines sans accroc.

### Les options GLANCES_OPT à connaître

La variable d'environnement `GLANCES_OPT` transmet des arguments à la commande de démarrage :

- `-w` : démarre le serveur web, c'est l'option indispensable pour cet usage
- `-t 3` : change l'intervalle de rafraîchissement, ici toutes les 3 secondes
- `--disable-plugin sensors` : désactive un module précis si tu n'en as pas besoin

Tu peux combiner plusieurs options séparées par un espace, toujours dans la même variable.

### pid: host et le socket Docker, à quoi ça sert

`pid: host` permet à Glances de voir les processus réels de la machine hôte, pas seulement ceux du conteneur. Sans ça, tu ne verrais que ton propre processus Glances dans la liste.

Le montage `/var/run/docker.sock:ro` active le panneau conteneurs. En lecture seule, Glances peut lister et lire les métriques de chaque conteneur, sans pouvoir en démarrer ou en arrêter aucun. Pas de cap_add exotique à ajouter, contrairement à d'autres outils de monitoring plus intrusifs.

### Choisir la bonne image : alpine vs ubuntu, light vs full

Le dépôt propose plusieurs tags :

- `latest` : Alpine, dépendances minimales, la plus légère
- `latest-full` : Alpine avec tous les plugins (export, capteurs, API complète)
- `ubuntu-latest` et `ubuntu-latest-full` : mêmes variantes sur base Ubuntu, utile si tu as besoin de paquets système spécifiques (certains capteurs matériels par exemple)

Pour un usage dashboard web classique, `latest-full` suffit largement et reste raisonnablement léger.

## Le dashboard web : ce que Glances Docker affiche

L'interface web reprend l'essentiel de la version terminal, en plus lisible. En haut de page, tu as l'heure de dernière mise à jour et le nom d'hôte. En dessous, les blocs s'enchaînent :

![Tableau de bord Glances affichant en une page le CPU, la RAM, le réseau et les disques du serveur](glances-docker-monitoring-serveur-web-1.webp)

- **CPU** : pourcentage global, détail utilisateur/système/IO wait, et un historique en mini-graphique
- **Mémoire** : utilisée, disponible, cache, swap, avec les mêmes seuils colorés qu'en terminal
- **Réseau** : débit entrant et sortant par interface, en temps réel
- **Disque I/O** : lecture et écriture par périphérique
- **Système de fichiers** : espace utilisé et restant par point de montage
- **Processus** : triés par CPU ou RAM selon ce qui a déclenché l'alerte

✅ Le gros avantage : chaque métrique a un seuil par défaut (vert, orange, critique) qui te permet de repérer un problème d'un coup d'œil, sans apprendre à lire des graphiques Prometheus en PromQL.

⚠️ Le point faible : l'historique reste limité. Glances garde les données en mémoire pour la session en cours, pas de rétention long terme façon time-series database. Si tu veux comparer ta charge d'aujourd'hui avec celle d'il y a trois semaines, ce n'est pas l'outil.

## Monitorer tes conteneurs avec Glances Docker

C'est la partie qui compte vraiment dans un homelab, parce que tu n'as jamais un seul service qui tourne, t'en as toujours une bonne dizaine.

![Panneau Glances listant les conteneurs Docker actifs avec leur CPU, leur RAM et leur trafic réseau](glances-docker-monitoring-serveur-web-2.webp)

Avec le socket Docker monté, Glances Docker ajoute un panneau dédié qui liste chaque conteneur actif avec :

- Son nom et son image
- Le CPU et la RAM consommés
- Le trafic réseau entrant et sortant
- Les lectures/écritures disque
- Son statut (running, paused, exited)

Tu vois en une seconde quel conteneur est en train de saturer le CPU, sans ouvrir une session dans chacun pour lancer un `top` à la main. Le tout est aussi accessible via l'API REST du conteneur, par exemple sur `/api/4/containers`, pratique si tu veux brancher ça dans un script ou un tableau de bord maison.

Glances te montre combien chaque conteneur consomme, mais pas ce qu'il écrit dans ses journaux. Pour ça, [Dozzle](/dozzle-docker-visionneuse-logs-web/) fait exactement ce qu'il faut : les logs de tous tes conteneurs, en direct, dans le navigateur, sans commande `docker logs -f` à répéter.

## Sécuriser l'accès à Glances Docker

Le dashboard affiche des informations assez sensibles : noms de conteneurs, charge réelle, parfois des chemins de fichiers dans les lignes de commande des processus. Bon, on va pas se mentir, ce n'est pas un truc à laisser grand ouvert sur Internet.

Quelques options concrètes :

- **Reverse proxy avec authentification** : place Glances derrière Nginx ou Traefik, avec une authentification basique ou un middleware d'auth devant
- **Tunnel VPN** : la solution la plus simple, tu n'ouvres aucun port public, tu accèdes au dashboard uniquement depuis ton réseau local ou via un tunnel
- **Port non standard en interne** : limite le port exposé au réseau local uniquement dans ta configuration de pare-feu

Si ce que tu veux, c'est une page publique qui annonce juste « tout va bien » sans exposer tes métriques détaillées, ne mets pas Glances en vitrine. Une page comme celle que génère [Gatus](/gatus-docker-page-statut-health-check/) est pensée pour ça : des health checks simples en YAML, affichés publiquement sans révéler la charge réelle de ta machine.

## Glances Docker vs Netdata, Zabbix et Grafana

La vraie question c'est : est-ce que Glances Docker suffit à ton usage, ou est-ce que tu as besoin de plus ?

- **Face à Netdata** : les deux font du monitoring temps réel en un seul conteneur. Netdata va plus loin sur les alertes natives et le nombre de métriques collectées par défaut. Glances reste plus simple à lire et plus léger en ressources.
- **Face à Grafana + Prometheus** : si tu veux de l'historique long terme, des dashboards personnalisables et des alertes envoyées sur Discord ou Slack, la stack [Grafana Prometheus Docker](/grafana-prometheus-docker-monitoring-pro/) fait ce que Glances ne fait pas. En contrepartie, tu passes d'un conteneur à plusieurs services à maintenir.
- **Face à Zabbix** : à partir de 5 serveurs ou plus, centraliser devient pénible avec un dashboard par machine. [Zabbix Docker](/zabbix-docker-monitoring-infrastructure/) est pensé pour surveiller un parc entier depuis un seul endroit, avec des alertes configurables et un historique structuré.

Pour un serveur unique ou deux-trois machines dans un homelab, Glances Docker couvre l'essentiel sans te faire perdre une soirée en configuration. Au-delà, tu bascules naturellement vers une stack centralisée.

## Glances Docker ou Glance ? Ne confonds pas les deux

Petit piège courant en cherchant sur le web : il existe un autre projet qui s'appelle **Glance** (sans « s »), et qui n'a rien à voir. C'est un dashboard de démarrage personnalisable, le genre de page d'accueil homelab avec widgets météo, flux RSS et liens vers tes services. Si c'est ce que tu cherchais, direction [Glance Docker](/glance-docker-dashboard-homelab/) plutôt.

Glances (avec le « s »), celui de cet article, c'est un outil de supervision système : CPU, RAM, disques, réseau, conteneurs. Les deux noms se ressemblent, les deux projets sont excellents, mais ils ne répondent pas du tout au même besoin. Chez moi, j'utilise les deux côte à côte, pas en remplacement l'un de l'autre.

## Dépannage : les erreurs les plus fréquentes

Quelques soucis classiques au démarrage :

- **Le dashboard web ne répond pas** : vérifie que `GLANCES_OPT=-w` est bien présent dans les variables d'environnement. Sans cette option, Glances démarre en mode terminal et n'ouvre aucun port web.
- **Le panneau conteneurs reste vide** : le socket Docker n'est pas monté, ou le chemin est mal orthographié dans le volume. Vérifie `docker logs glances` pour voir si une erreur de permission apparaît.
- **Les processus affichés ne sont pas ceux de l'hôte** : `pid: host` manque dans ta configuration, le conteneur ne voit alors que ses propres processus internes.
- **Port déjà utilisé** : un autre service écoute déjà sur 61208. Change le mapping du port exposé dans le compose, par exemple `"8080-8081:61208-61209"`.

## Conclusion

Glances Docker, c'est l'outil qu'on installe en cinq minutes un soir où le serveur a eu un comportement bizarre, et qu'on garde finalement pour de bon. Léger, gratuit, pas de base de données à entretenir, et un dashboard assez lisible pour qu'un coup d'œil matinal suffise à savoir si tout va bien.

Si tu veux pousser plus loin côté réseau, [ntopng](/ntopng-docker-analyse-trafic-reseau/) te montrera qui consomme réellement ta bande passante, conteneur par conteneur. Et pour être prévenu automatiquement quand une image change sur ton registre plutôt que de le découvrir en ouvrant Glances, jette un œil à [DIUN](/diun-docker-notification-image-registry/). Trois outils légers, trois angles différents, et toujours zéro euro dépensé.
