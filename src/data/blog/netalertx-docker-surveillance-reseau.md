---
title: "NetAlertX Docker : savoir en continu qui est connecté à ton réseau"
description: Déploie NetAlertX Docker pour surveiller en continu les appareils connectés à ton réseau et recevoir une alerte à la moindre intrusion.
pubDatetime: "2026-12-16T11:02:45+01:00"
modDatetime: "2026-12-15T08:00:00.000Z"
author: Brandon
tags:
  - reseau
  - docker
  - monitoring
  - dashboard
  - intermediaire
featured: false
draft: false
focusKeyword: netalertx docker
faqs:
  - question: "NetAlertX est-il gratuit et open-source ?"
    answer: "Oui, NetAlertX est publié sous licence GPL-3.0 par l'organisation netalertx sur GitHub, entièrement gratuit, sans palier payant ni compte à créer ailleurs que sur ton propre serveur."
  - question: "Pourquoi le conteneur doit-il tourner en mode réseau host ?"
    answer: "Le scan ARP a besoin de voir directement les trames du réseau local, ce qu'un réseau Docker en bridge isole. Sans network_mode host, NetAlertX ne détecte que lui-même et rien d'autre."
  - question: "Je ne vois que 2 ou 3 appareils détectés après le premier scan, pourquoi ?"
    answer: "C'est un souci de permissions fréquent sur certains NAS comme Synology : passe la variable PUID à 0 dans ton docker-compose.yml, ou vérifie que l'interface indiquée dans SCAN_SUBNETS est la bonne."
---
> 💡 **TL;DR**
> - NetAlertX docker scanne ton réseau local en continu (ARP, imports Pi-hole, UniFi, SNMP) et t'alerte dès qu'un appareil inconnu se connecte
> - Le conteneur doit tourner en `network_mode: host`, c'est non négociable pour que le scan ARP voie le trafic réel
> - Déploiement en un `docker compose up -d` avec l'image `ghcr.io/netalertx/netalertx:latest`, interface web sur le port `20211`

## NetAlertX Docker : garder un œil sur qui se connecte chez toi

Un soir, un appareil que tu ne reconnais pas apparaît dans la liste DHCP de ta box. Pas de notification, pas d'alerte. Tu le découvres seulement si tu as le réflexe d'aller fouiller l'interface de ton routeur, ce que personne ne fait une fois par semaine. C'est exactement le trou que NetAlertX docker vient combler : un scan permanent de ton réseau local, avec une alerte dès qu'un nouvel équipement pointe le bout de son nez.

Le projet vient de loin. Il descend de Pi.Alert, créé par pucherot, repris et largement étendu sous le nom NetAlertX par jokob-sk et l'organisation GitHub `netalertx`. Aujourd'hui ce n'est plus un simple scanner ARP : c'est devenu une plateforme de visibilité réseau avec gestion de parc, workflows d'automatisation et export Prometheus. Et oui, tout ça tourne très bien en conteneur.

## Table des matières

## NetAlertX, c'est quoi exactement ?

NetAlertX surveille ton réseau local et garde une trace de chaque appareil qui s'y connecte : adresse MAC, adresse IP, fabricant déduit de l'OUI, nom d'hôte, première et dernière apparition. Dès qu'un équipement inconnu se présente, qu'un appareil habituellement présent disparaît, ou que l'IP publique de ta connexion change, NetAlertX te prévient.

Techniquement, le scan principal repose sur `arp-scan`, qui interroge directement la table ARP du segment réseau local. Mais le projet va plus loin : il sait importer les baux DHCP d'un Pi-hole, lire la base d'un contrôleur UniFi, interroger un routeur compatible SNMP, ou récupérer des baux DHCP génériques. Chaque méthode devient un module de scan que tu actives ou désactives dans les paramètres, et tu peux en combiner plusieurs pour croiser les sources.

Le projet est distribué sous licence GPL-3.0, gratuit et open-source, sans version payante ni palier premium. Les données restent sur ton serveur : aucune télémétrie externe, sauf si tu configures toi-même des notifications vers un service tiers.

Si tu cherches plutôt à documenter durablement ton parc réseau (qui possède quoi, quel VLAN, quel rack), NetAlertX n'est pas un IPAM complet. Pour ça, [NetBox](/netbox-docker-ipam-documentation-reseau/) reste la bonne source de vérité ; NetAlertX, lui, détecte en temps réel ce qui bouge sur le fil.

## Installer NetAlertX avec Docker Compose

Avant de lancer quoi que ce soit, prépare un dossier dédié avec deux sous-dossiers distincts pour la config et la base de données, NetAlertX refuse qu'ils soient imbriqués l'un dans l'autre :

```bash
mkdir -p ~/docker/netalertx/data/config ~/docker/netalertx/data/db
cd ~/docker/netalertx
```

Voici un fichier `docker-compose.yml` fonctionnel, basé sur celui publié par le projet :

```yaml
services:
  netalertx:
    image: ghcr.io/netalertx/netalertx:latest
    container_name: netalertx
    network_mode: host
    restart: unless-stopped
    cap_add:
      - NET_RAW
      - NET_ADMIN
      - NET_BIND_SERVICE
    environment:
      - PUID=20211
      - PGID=20211
      - PORT=20211
      - GRAPHQL_PORT=20212
    volumes:
      - ./data/config:/data/config
      - ./data/db:/data/db
      - /etc/localtime:/etc/localtime:ro
    tmpfs:
      - /tmp
```

Les points qui comptent dans ce fichier netalertx docker : `network_mode: host` n'est pas une option de confort, c'est une obligation. Le scan ARP a besoin de voir directement les trames du segment local, ce qu'un réseau Docker en bridge isole complètement. Sans ça, NetAlertX ne détectera que lui-même. Les capacités `NET_RAW` et `NET_ADMIN` sont nécessaires pour construire et envoyer les paquets ARP bruts, `NET_BIND_SERVICE` pour écouter sur certains ports privilégiés selon la configuration.

Aligne les permissions des dossiers locaux sur l'UID/GID par défaut (20211) avant le premier démarrage :

```bash
sudo chown -R 20211:20211 ~/docker/netalertx/data
```

Puis lance la stack :

```bash
docker compose up -d
docker logs -f netalertx
```

⚠️ Comme le conteneur tourne en `network_mode: host`, les lignes `ports:` d'un Compose classique n'ont ici aucun effet : le port `20211` (interface web) et `20212` (API GraphQL interne) sont directement ceux de l'hôte. Vérifie qu'ils sont libres avant de démarrer.

## Premier scan et configuration du réseau à surveiller

Ouvre `http://IP-DE-TON-SERVEUR:20211` une fois le conteneur démarré. Le premier scan peut prendre cinq à dix minutes le temps que NetAlertX cartographie tout ce qui répond sur le segment, patiente avant de conclure que ça ne fonctionne pas.

Par défaut, NetAlertX essaie de deviner le sous-réseau à scanner, mais le plus fiable reste de le préciser toi-même via la variable `APP_CONF_OVERRIDE`, au format JSON, directement dans ton `docker-compose.yml` :

```yaml
    environment:
      - APP_CONF_OVERRIDE={"SCAN_SUBNETS":"['192.168.1.0/24 --interface=eth0']"}
```

Remplace `192.168.1.0/24` par ton sous-réseau réel et `eth0` par l'interface réseau du serveur qui fait tourner le conteneur. Si tu surveilles plusieurs VLANs ou un second réseau, tu peux lister plusieurs entrées séparées par une virgule dans ce même tableau.

✅ Une fois la configuration de base posée depuis l'interface (section Settings), NetAlertX écrit un `app.conf` et une base SQLite dans `/data/config` et `/data/db`. Ce sont ces deux dossiers qu'il faut sauvegarder, pas le conteneur lui-même, qui est entièrement jetable.

Pour du homelab multi-site, le projet propose aussi des Sync Nodes : une instance centrale agrège les détections de plusieurs instances NetAlertX déployées sur des sites distants, pratique si tu gères le réseau de plusieurs proches ou plusieurs locaux professionnels depuis un seul tableau de bord.

## Être alerté dès qu'un appareil inconnu apparaît

La détection ne sert à rien si personne ne la voit passer. NetAlertX s'appuie sur Apprise pour pousser des notifications vers plus de 80 services (Telegram, Discord, Slack, email...), avec en plus des intégrations natives pour NTFY, Pushover et Pushsafer si tu veux éviter de passer par une couche d'abstraction supplémentaire.

La configuration se fait dans **Settings > Notifications**. Tu choisis les événements qui déclenchent une alerte : nouvel appareil, appareil habituellement présent qui disparaît, changement d'IP, changement de l'IP publique de ta connexion internet. Chaque type d'événement peut partir vers un canal différent, histoire de ne pas noyer un vrai signal d'intrusion sous le bruit d'un simple changement de bail DHCP.

Le module Workflows va plus loin : tu peux automatiser le tri. Par exemple, assigner automatiquement tout nouvel appareil d'un fabricant connu (typiquement tes propres ampoules connectées ou ta TV) à un groupe "IoT domestique" sans alerte, et ne garder le signal fort que pour les appareils qui ne matchent aucun fabricant attendu. C'est ce qui transforme NetAlertX d'un simple flux d'alertes en un vrai filtre.

💡 Si ton réseau tourne déjà derrière un [Pi-hole](/pihole-v6-docker-bloqueur-pubs-reseau/), active l'import de sa base DHCP dans les modules de scan NetAlertX : tu récupères instantanément les noms d'hôtes que Pi-hole connaît déjà, sans attendre qu'un second scan ARP les redécouvre à l'aveugle.

## NetAlertX vs Fing : deux philosophies différentes

La question netalertx vs fing revient souvent, et la réponse tient en une phrase : ce ne sont pas les mêmes outils pour les mêmes gens. Fing est une application mobile et un service cloud, pensée pour un scan ponctuel depuis ton téléphone, avec une interface très soignée et un abonnement pour débloquer certaines fonctions avancées de surveillance continue.

NetAlertX docker est pensé à l'opposé : auto-hébergé, tourne en permanence sur ton serveur, zéro dépendance à un service cloud tiers pour la détection elle-même. Tu perds le côté "scan instantané depuis mon téléphone en quinze secondes", tu gagnes une surveillance continue qui tourne 24h/24 sans sollicitation, une base de données historique que tu possèdes, et un système d'automatisation (workflows, webhooks, export Prometheus) qui n'a pas d'équivalent dans une appli mobile grand public.

Si tu veux pousser l'analyse plus loin que "qui est connecté", par exemple voir qui consomme réellement ta bande passante, [ntopng](/ntopng-docker-analyse-trafic-reseau/) complète bien NetAlertX : l'un te dit qui est présent, l'autre te dit ce qu'il fait du réseau. Et si une partie de ton infrastructure tourne derrière un VPN maison comme [wg-easy](/wg-easy-docker-vpn-wireguard-interface-web/), pense à inclure le sous-réseau du tunnel dans tes modules de scan NetAlertX pour aussi surveiller les peers qui s'y connectent.

## Dépannage : les pièges classiques

**Seulement 2 ou 3 appareils détectés après le premier scan.** C'est le symptôme classique d'un souci de permissions sur certains NAS, Synology en tête. Passe la variable `PUID` à `0` (root) dans ton `docker-compose.yml`, ou vérifie que l'interface réseau renseignée dans `SCAN_SUBNETS` correspond bien à celle qui porte réellement ton sous-réseau local, pas une interface virtuelle du NAS.

**Le conteneur ne voit rien du tout.** Vérifie en premier lieu que `network_mode: host` est bien présent. Une ligne `ports:` ou un réseau `bridge` par erreur suffit à isoler complètement le conteneur du trafic ARP réel.

**Erreur au démarrage, `/data/config` et `/data/db` imbriqués.** NetAlertX exige deux dossiers distincts, pas un sous-dossier de l'autre. Si tu avais monté un seul volume `/data` avant une mise à jour, migre vers deux montages séparés comme dans le Compose plus haut.

**Mise à jour qui casse la configuration.** Avant tout `docker compose pull`, fais une copie des deux dossiers `config` et `db`. Un simple `cp -r` suffit, ce sont des fichiers plats, pas des volumes Docker opaques.

**Trop de bruit, une alerte à chaque redémarrage de routeur.** Utilise les Workflows pour archiver automatiquement les appareils qui disparaissent puis réapparaissent sous 24 heures au lieu de générer une alerte à chaque cycle.

💡 À lire aussi : [LibreNMS Docker : la supervision réseau qui découvre tes équipements seule](/librenms-docker-supervision-reseau-snmp/), dans la même veine que cet article.

## Conclusion

NetAlertX docker fait le travail qu'aucune box internet ne fait correctement de base : te dire, sans que tu aies à demander, qui est connecté chez toi en ce moment. Le réglage le plus important à retenir, c'est le mode réseau host, sans lui rien ne fonctionne. Une fois ce point réglé et le sous-réseau correctement renseigné dans `SCAN_SUBNETS`, le reste tient en quelques clics dans l'interface web.

Entre le scan ARP natif, les imports Pi-hole ou UniFi, et les notifications vers une quarantaine de canaux différents via Apprise, tu as largement de quoi construire une surveillance réseau qui te ressemble, sans dépendre d'une appli mobile ni d'un abonnement cloud.
