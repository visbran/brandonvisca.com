---
title: "LibreNMS Docker : la supervision réseau qui découvre tes équipements seule"
description: "LibreNMS Docker : autodiscovery SNMP, dashboards et alertes pour superviser ton réseau, avec un comparatif LibreNMS vs Zabbix pour bien choisir."
pubDatetime: "2026-12-28T11:00:58+01:00"
modDatetime: "2026-12-27T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - reseau
  - monitoring
  - dashboard
  - intermediaire
featured: false
draft: false
focusKeyword: librenms
faqs:
  - question: "LibreNMS consomme combien de ressources pour tourner correctement ?"
    answer: "Pour un petit réseau (moins de 50 équipements), compte 2 vCPU et 2 à 4 Go de RAM pour le stack complet avec MariaDB et Redis. Le poller devient le goulot d'étranglement quand le nombre d'équipements grimpe, pas l'interface web."
  - question: "Peut-on superviser des équipements qui ne supportent pas SNMPv3 ?"
    answer: "Oui, LibreNMS accepte SNMPv1, v2c et v3 sur le même serveur, équipement par équipement. Beaucoup de switchs d'entrée de gamme ne proposent que v2c, et ça fonctionne très bien pour de la supervision basique."
  - question: "LibreNMS peut-il remplacer complètement Zabbix sur une infra existante ?"
    answer: "Ça dépend de ce que tu surveilles. Pour du réseau pur (switchs, routeurs, pare-feux), LibreNMS va plus vite grâce à l'autodiscovery. Pour du monitoring applicatif ou serveur poussé, Zabbix reste plus complet et plus personnalisable."
---
> 💡 **TL;DR**
> - LibreNMS est un système de supervision réseau open-source sous licence GPLv3 qui découvre tes équipements tout seul via SNMP, CDP, LLDP, OSPF, BGP et ARP.
> - Le stack officiel se déploie avec Docker Compose : MariaDB, Redis, msmtpd et les conteneurs LibreNMS, prêt en moins de 30 minutes.
> - Face à Zabbix, LibreNMS mise sur la simplicité de mise en route et l'autodiscovery, quitte à être un peu moins flexible sur l'alerting très avancé.

Tu as combien de switchs, de routeurs et de pare-feux chez toi dont tu ne connais même plus l'adresse IP exacte ? Chez moi, la réponse honnête c'était "trop", avant que je mette LibreNMS en place. Le genre d'outil qui part dans ton réseau, trouve tout seul ce qui y traîne, et te sort des graphes de bande passante sans que tu aies eu à remplir un inventaire à la main.

Dans ce guide je t'installe LibreNMS en Docker, je t'explique comment fonctionne l'autodiscovery SNMP, et je compare LibreNMS à Zabbix pour que tu saches lequel correspond à ton cas. Spoiler : ça va marcher, et tu vas probablement découvrir deux ou trois appareils que tu avais oubliés.

## Table des matières

## LibreNMS Docker : l'outil qui cartographie ton réseau tout seul

LibreNMS est un système de supervision réseau open-source, sous licence GPLv3, né d'un fork du projet Observium en 2013. Depuis, c'est une communauté de contributeurs qui le fait vivre, sans éditeur commercial derrière. Pas d'abonnement, pas de limite de nœuds, le code est public sur GitHub et tu peux l'auditer ou contribuer si l'envie te prend.

Ce qui distingue LibreNMS de la plupart des outils de supervision, c'est sa capacité à **découvrir ton réseau tout seul**. Tu lui donnes une plage d'adresses IP et une communauté SNMP, et il va :

- interroger chaque hôte en SNMP pour identifier le modèle, l'OS et les interfaces
- suivre les voisinages **CDP** (Cisco), **LLDP** (standard) et **FDP** pour remonter la topologie
- lire les tables de routage **OSPF** et **BGP** pour cartographier les liens entre sites
- exploiter les tables **ARP** pour repérer de nouveaux hôtes sur les segments déjà connus

Résultat : tu ajoutes un ou deux équipements "racine" (ton cœur de réseau, ta box opérateur), et LibreNMS remonte le reste du réseau de proche en proche à chaque cycle de découverte. C'est ce qui change tout par rapport à un outil où tu dois saisir chaque IP à la main.

Côté fonctionnalités, LibreNMS couvre large :

- 📊 **Graphes RRD** par interface (débit, erreurs, discards) et par capteur (température, ventilateurs, alimentations)
- 🔔 **Alertes** configurables par règle, avec des transports vers mail, Slack, Discord, Telegram ou un webhook générique
- 🧭 **Cartographie réseau** automatique basée sur les voisinages découverts
- 🔌 **API REST complète** pour scripter l'ajout d'équipements ou extraire des métriques
- 📱 **Facturation de bande passante**, pratique si tu héberges pour des tiers ou si tu veux juste suivre une consommation 4G/Starlink plafonnée

Si ton besoin est avant tout de **documenter** ce que LibreNMS vient de découvrir plutôt que de le surveiller en continu, jette un œil à [NetBox Docker pour centraliser ton IPAM et ton DCIM](/netbox-docker-ipam-documentation-reseau/) : les deux outils se complètent bien, l'un supervise, l'autre documente.

## Installation avec Docker Compose

### Prérequis

Avant de lancer quoi que ce soit, il te faut :

- une machine Linux avec Docker et le plugin Docker Compose installés
- au moins 2 Go de RAM disponibles (4 Go si tu comptes superviser plus d'une trentaine d'équipements)
- un accès réseau en SNMP (UDP/161) vers les équipements que tu veux surveiller

LibreNMS fournit des images officielles multi-arch sur Docker Hub et Quay, donc un Raspberry Pi 4 ou 5 en ARM64 fait très bien l'affaire pour un petit homelab.

### Le compose.yml officiel

Le projet maintient son propre dépôt `librenms/docker` avec un exemple de stack complet. Crée un dossier, puis ce `compose.yml` :

```yaml
services:
  db:
    image: mariadb:12
    container_name: librenms_db
    command:
      - --innodb-file-per-table=1
      - --lower-case-table-names=0
      - --character-set-server=utf8mb4
      - --collation-server=utf8mb4_unicode_ci
    restart: always
    environment:
      TZ: Europe/Paris
      MARIADB_RANDOM_ROOT_PASSWORD: "yes"
      MYSQL_DATABASE: librenms
      MYSQL_USER: librenms
      MYSQL_PASSWORD: change_moi
    volumes:
      - ./db:/var/lib/mysql

  redis:
    image: redis:7.2-alpine
    container_name: librenms_redis
    restart: always
    environment:
      TZ: Europe/Paris

  librenms:
    image: librenms/librenms:latest
    container_name: librenms
    hostname: librenms
    cap_add:
      - NET_ADMIN
      - NET_RAW
    restart: always
    ports:
      - "8000:8000"
    depends_on:
      - db
      - redis
    volumes:
      - ./librenms:/data
    environment:
      TZ: Europe/Paris
      PUID: 1000
      PGID: 1000
      DB_HOST: db
      DB_NAME: librenms
      DB_USER: librenms
      DB_PASSWORD: change_moi
      DB_TIMEOUT: 60

  dispatcher:
    image: librenms/librenms:latest
    container_name: librenms_dispatcher
    hostname: librenms-dispatcher
    cap_add:
      - NET_ADMIN
      - NET_RAW
    restart: always
    depends_on:
      - librenms
      - redis
    volumes:
      - ./librenms:/data
    environment:
      TZ: Europe/Paris
      PUID: 1000
      PGID: 1000
      DB_HOST: db
      DB_NAME: librenms
      DB_USER: librenms
      DB_PASSWORD: change_moi
      DB_TIMEOUT: 60
      DISPATCHER_NODE_ID: dispatcher1
      SIDECAR_DISPATCHER: 1
```

Lance le tout :

```bash
cd /opt/librenms && docker compose up -d
```

> ⚠️ **Attention** : `PUID` et `PGID` doivent correspondre à un utilisateur qui existe sur ta machine hôte, sinon le conteneur plante au démarrage avec des erreurs de permissions sur `/data`. Vérifie avec `id` sur l'hôte avant de lancer le stack.

Le conteneur `librenms` sert l'interface web et exécute les tâches web classiques. Le `dispatcher` est le véritable **poller** : c'est lui qui va effectivement interroger tes équipements en SNMP à intervalle régulier. Si tu veux aussi recevoir des traps SNMP ou des logs syslog, le dépôt officiel propose deux services additionnels, `snmptrapd` et `syslogng`, construits sur la même image avec une variable `SIDECAR_*` différente.

### Premier lancement et assistant d'installation

Rends-toi sur `http://IP_DU_SERVEUR:8000`. LibreNMS déroule un assistant qui vérifie la connexion à la base de données, applique les migrations, puis te demande de créer un compte administrateur. Compte une bonne minute pour la première migration, le temps que MariaDB termine son initialisation.

Une fois connecté, le tableau de bord est vide. C'est normal, LibreNMS ne surveille encore rien.

### Ajouter ton premier équipement SNMP

Côté équipement, active SNMP et crée une communauté en lecture seule (par exemple sur un switch Cisco ou un pare-feu pfSense/OPNsense). Ensuite, deux chemins possibles côté LibreNMS.

Par l'interface web : menu **Devices > Add Device**, renseigne l'IP ou le nom d'hôte, la version SNMP et la communauté, puis valide.

Par la ligne de commande, directement dans le conteneur :

```bash
docker compose exec librenms lnms device:add --v2c -c public switch-core.lan
```

Si LibreNMS arrive à joindre l'équipement en SNMP, il l'ajoute et déclenche aussitôt une première découverte. Les graphes d'interface mettent quelques minutes à se remplir, le temps d'accumuler deux ou trois points de mesure en RRD.

## Autodiscovery SNMP : CDP, LLDP, OSPF, BGP et ARP

C'est le cœur du sujet, et la vraie raison de choisir LibreNMS plutôt que de saisir chaque équipement à la main.

Une fois ton premier équipement "racine" ajouté, active l'autodiscovery globale dans **Global Settings > Autodiscovery**. À chaque cycle (configurable, généralement toutes les six heures via le dispatcher), LibreNMS va :

1. Lire les voisinages **CDP/LLDP** annoncés par l'équipement pour trouver ses voisins directs
2. Suivre les tables de routage **OSPF** et **BGP** si l'équipement en fait tourner, pour remonter les routeurs adjacents
3. Scanner les tables **ARP** des VLAN connus pour repérer les hôtes qui y répondent
4. Tenter une requête SNMP sur chaque nouvelle adresse trouvée, avec les communautés et profils SNMPv3 déjà enregistrés

⚠️ Un piège classique : si tes équipements n'ont pas tous la **même communauté SNMP**, l'autodiscovery échoue silencieusement sur ceux qu'elle ne reconnaît pas. Dans **Global Settings > SNMP**, tu peux déclarer plusieurs communautés et profils SNMPv3 à tester dans l'ordre, LibreNMS essaiera chacun jusqu'à en trouver un qui fonctionne.

✅ Pour du matériel qui le supporte, préfère **SNMPv3** : authentification et chiffrement évitent de balader une communauté en clair sur le réseau. LibreNMS gère les deux mondes sans souci, équipement par équipement, donc tu peux migrer progressivement ton parc sans tout casser.

Si ton objectif dépasse le simple SNMP et que tu veux aussi voir **qui consomme** ta bande passante, poste par poste, [ntopng Docker fait très bien ce travail d'analyse de trafic](/ntopng-docker-analyse-trafic-reseau/) en complément des graphes d'interface de LibreNMS. Et si tu veux surtout savoir **qui se connecte** à ton réseau sans forcément router tout le trafic, [NetAlertX surveille en continu la présence des appareils](/netalertx-docker-surveillance-reseau/), ce que l'autodiscovery SNMP de LibreNMS ne fait pas nativement.

## Alertes, dashboards et API

Une fois tes équipements découverts, la vraie valeur de LibreNMS, c'est de ne plus avoir à ouvrir le dashboard tous les jours pour vérifier que tout va bien.

Les **règles d'alerte** se configurent dans **Alerts > Alert Rules**. Tu choisis une condition (interface down, utilisation CPU au-dessus d'un seuil, température trop haute, disque plein), le périmètre d'équipements concernés, et un ou plusieurs **transports** : email, Slack, Discord, Telegram, ou un webhook générique si tu veux router ça ailleurs. Les règles supportent une logique de macros assez riche, ce qui permet par exemple d'alerter différemment un switch de cœur de réseau et un simple point d'accès Wi-Fi.

Les **dashboards** sont personnalisables par widgets : graphes d'interfaces, carte réseau, liste des alertes actives, top talkers par bande passante. Chaque utilisateur peut avoir le sien, pratique si tu partages l'accès avec quelqu'un qui ne doit voir que certains équipements.

L'**API REST** expose à peu près tout ce que fait l'interface web : lister les équipements, récupérer des métriques, ajouter un hôte par script. Utile si tu veux automatiser l'ajout de nouveaux serveurs dès leur provisionnement, ou extraire des données vers un autre outil.

> 💡 Si tu exposes ce dashboard sur Internet pour y accéder depuis l'extérieur, évite d'ouvrir un port directement sur ta box. [Cloudflare Tunnel Docker permet d'y accéder sans aucune IP publique ni port ouvert](/cloudflare-tunnel-docker-homelab/), ce qui réduit pas mal la surface d'attaque d'un outil qui, par nature, connaît tout ton réseau.

## LibreNMS vs Zabbix : lequel choisir pour ton homelab

C'est la question qui revient le plus souvent dès qu'on parle supervision réseau open-source. Les deux sont gratuits, les deux sont matures, mais ils ne répondent pas au même besoin de départ.

| Critère | LibreNMS | Zabbix |
|---|---|---|
| Mise en route | Rapide, autodiscovery SNMP dès le premier équipement | Plus de configuration initiale, templates à assigner manuellement |
| Autodiscovery réseau | Native via CDP/LLDP/OSPF/BGP/ARP | Possible mais nécessite des règles de découverte dédiées |
| Monitoring serveur/applicatif | Correct mais pensé d'abord pour le réseau | Très poussé, agents natifs riches en métriques |
| Alerting avancé | Règles avec macros, reste assez simple | Moteur d'escalade et de dépendances beaucoup plus fin |
| Courbe d'apprentissage | Douce, interface pensée réseau | Plus raide, mais très payante sur le long terme |

En clair : si ton objectif principal c'est de **superviser des switchs, routeurs et pare-feux** sans y passer ton week-end, LibreNMS te fait gagner du temps dès le premier jour grâce à l'autodiscovery. Si tu veux une plateforme de supervision unique pour du réseau **et** des serveurs **et** des applicatifs métier, avec un moteur d'alerting capable de gérer des dépendances complexes entre services, Zabbix ira plus loin, au prix d'un temps de prise en main plus long.

Chez moi, les deux cohabitent : LibreNMS pour la partie réseau pure, parce que je n'ai jamais eu à lui dire où chercher, et un autre outil pour le monitoring serveur plus fin. Rien n'empêche de faire pareil.

## Dépannage : les erreurs les plus fréquentes

**Le dispatcher ne poll rien.** Vérifie dans les logs (`docker compose logs dispatcher`) que `DISPATCHER_NODE_ID` est bien défini et unique, et que le conteneur arrive à joindre Redis. Sans dispatcher fonctionnel, les équipements restent ajoutés mais jamais interrogés.

**Erreurs de permissions sur `/data` au démarrage.** C'est presque toujours un mauvais `PUID`/`PGID`. Arrête le stack, corrige les valeurs dans ton `compose.yml` pour qu'elles correspondent à un utilisateur réel de l'hôte, relance.

**Un équipement reste en "SNMP timeout".** Avant de blâmer LibreNMS, vérifie que le port UDP/161 est bien ouvert entre le conteneur et l'équipement (un pare-feu entre les deux, un VLAN mal routé), et que la communauté SNMP déclarée correspond exactement à celle configurée côté équipement, espaces compris.

**L'autodiscovery ne trouve aucun nouveau voisin.** Les tables ARP ne remontent que les hôtes déjà "vus" récemment par l'équipement interrogé. Si un segment vient d'être branché, lance une découverte manuelle (**Devices > Discover Now**) après avoir généré un peu de trafic dessus plutôt que d'attendre le prochain cycle automatique.

## Conclusion

LibreNMS ne réinvente pas la supervision réseau, mais il fait une chose très bien : te donner une vue sur ton réseau sans que tu aies à le connaître par cœur d'avance. L'autodiscovery SNMP fait le gros du travail, le stack Docker officiel se déploie en une poignée de minutes avec MariaDB et Redis, et tu repars avec des graphes, des alertes et une API exploitable.

Si ton homelab se limite à quelques switchs et une box, LibreNMS sera largement suffisant. Si tu grandis vers du multi-sites avec du monitoring applicatif poussé, garde Zabbix en tête comme option complémentaire plutôt que comme remplaçant. Et maintenant que tu sais ce qui traîne sur ton réseau, la suite logique c'est souvent de le documenter proprement, ou de voir qui en consomme la bande passante au quotidien.
