---
title: "Gatus Docker : page de statut et health checks en YAML"
description: Gatus Docker transforme tes health checks HTTP, DNS et TCP en page de statut YAML, avec alertes et un comparatif face à Uptime Kuma.
pubDatetime: "2026-12-03T11:02:19+01:00"
modDatetime: "2026-12-02T08:00:00.000Z"
author: Brandon Visca
tags:
  - docker
  - linux
  - monitoring
  - intermediaire
featured: false
draft: false
focusKeyword: gatus docker
faqs:
  - question: "Gatus fonctionne-t-il derrière Traefik ou Nginx Proxy Manager ?"
    answer: "Oui, sans aucun souci. Gatus écoute sur le port 8080 en HTTP simple, tu le mets derrière ton reverse proxy habituel comme n'importe quel autre service Docker, avec TLS géré en amont."
  - question: "Quelle différence entre un health check HTTP et un health check TCP ?"
    answer: "Le check HTTP vérifie le code de statut, le corps de la réponse et le temps de latence d'une URL. Le check TCP vérifie juste qu'un port répond, utile pour une base de données ou un service sans interface web."
  - question: "Gatus consomme combien de RAM sur un petit serveur ou un Raspberry Pi ?"
    answer: "Très peu. C'est un binaire Go unique, sans dépendance lourde. Compte entre 20 et 50 Mo de RAM pour une dizaine d'endpoints surveillés toutes les minutes, ça tourne sans souci sur un Raspberry Pi 4."
---
> 💡 **TL;DR**
> - Gatus surveille tes services en HTTP, DNS, TCP et une dizaine d'autres protocoles, et affiche le résultat sur une page de statut publique ou privée
> - Toute la config tient dans un seul fichier YAML versionnable dans ton dépôt git, pas de clic dans une interface web
> - Image officielle `ghcr.io/twin/gatus:stable`, port 8080, plus de 40 intégrations d'alerte (Slack, Discord, Telegram, ntfy, PagerDuty...)

## Gatus Docker : ta page de statut qui tient dans un seul fichier YAML

Tu connais la scène : un service tombe chez toi, personne ne s'en rend compte avant que ta femme te dise que Jellyfin ne marche plus. Une page de statut change ça. Le souci, c'est que la plupart des outils de monitoring demandent une base de données, un agent sur chaque machine et une interface web à configurer à la souris pendant une heure.

**Gatus Docker** prend le problème à l'envers. C'est un projet Go maintenu par TwiN, publié sous licence Apache-2.0, avec plus de 11 000 étoiles sur GitHub. Tu décris tes endpoints dans un fichier YAML, tu lances le conteneur Gatus Docker, et tu as une page de statut avec historique, uptime et alertes. Pas de souris, pas de clic, juste du texte que tu peux versionner comme le reste de ton infra.

## Table des matières

## Pourquoi une page de statut auto-hébergée plutôt qu'un bookmark Uptime Robot

Les services SaaS de monitoring style Uptime Robot font le job basique : ils pingent une URL et t'envoient un mail si ça répond mal. Mais dès que tu veux vérifier un enregistrement DNS, un port TCP interne, ou que tu veux que l'historique reste chez toi, tu te heurtes vite à leurs limites gratuites.

Gatus Docker règle ça en trois points :

- **Tout en YAML** : chaque endpoint, chaque condition, chaque alerte est une ligne de texte. Tu fais un `git diff` pour voir qui a changé quoi.
- **Protocoles multiples** : HTTP, DNS, TCP, ICMP (ping), TLS, SSH, et même des requêtes gRPC ou WebSocket. Pas que du web.
- **Rien ne sort de chez toi** : les métriques restent dans ton conteneur, avec un stockage SQLite ou PostgreSQL si tu veux la persistance entre redémarrages.

Pour la précision des timestamps affichés sur ta page de statut, encore faut-il que l'horloge de ton serveur soit juste. Si tu n'as pas déjà une source de temps fiable sur ton homelab, mon guide sur [Chrony Docker, serveur NTP précis pour ton homelab](/chrony-docker-serveur-ntp-homelab/) couvre exactement ce point en dix minutes.

## Installer Gatus avec Docker Compose

Crée un répertoire `gatus` avec un fichier `config.yaml` à côté de ton `docker-compose.yml`. Voici la base Gatus Docker que j'utilise :

```yaml
services:
  gatus:
    image: ghcr.io/twin/gatus:stable
    container_name: gatus
    restart: unless-stopped
    ports:
      - "8080:8080"
    volumes:
      - ./config.yaml:/config/config.yaml
      - gatus_data:/data
    environment:
      - TZ=Europe/Paris

volumes:
  gatus_data:
```

Lance-le :

```bash
docker compose up -d
```

La page de statut est accessible sur `http://IP-DU-SERVEUR:8080`. Si tu préfères isoler Gatus sans daemon root sur l'hôte, l'image fonctionne aussi bien sous Podman qu'avec Docker, et mon comparatif [Podman vs Docker, conteneurs rootless sans daemon](/podman-vs-docker-rootless/) détaille les différences concrètes si tu veux migrer ce service en particulier.

### Rendre l'historique persistant

Par défaut, Gatus garde les résultats en mémoire. Pour conserver l'historique après un redémarrage du conteneur, ajoute un bloc `storage` dans ton `config.yaml` :

```yaml
storage:
  type: sqlite
  path: /data/gatus.db
```

Le volume `gatus_data` monté plus haut couvre exactement ce chemin. Sans ça, chaque restart repart avec un historique vide, ce qui fausse tes graphes d'uptime sur la durée.

## Configurer tes premiers health checks en YAML

Le cœur de Gatus Docker, c'est la liste `endpoints`. Chaque entrée définit une cible, un intervalle, et des conditions qui doivent toutes être vraies pour que l'endpoint soit considéré sain.

### Health check HTTP

![Page de détail de l'endpoint HTTP site-vitrine dans Gatus, avec le temps de réponse moyen et l'historique des dernières vérifications](gatus-docker-page-statut-health-check-2.webp)

```yaml
endpoints:
  - name: site-web
    url: "https://tondomaine.fr"
    interval: 1m
    conditions:
      - "[STATUS] == 200"
      - "[RESPONSE_TIME] < 300"
      - "[BODY].status == UP"
```

`[STATUS]`, `[RESPONSE_TIME]` et `[BODY]` sont des placeholders Gatus. Le dernier exemple suppose que ton service répond un JSON avec un champ `status`. Si ce n'est pas le cas, retire simplement cette condition.

### Health check DNS

```yaml
  - name: resolution-dns
    url: "8.8.8.8"
    interval: 5m
    dns:
      query-name: "tondomaine.fr"
      query-type: "A"
    conditions:
      - "[BODY] == pat(*.*.*.*)"
      - "[DNS_RCODE] == NOERROR"
```

Ici, Gatus interroge le serveur DNS `8.8.8.8` pour résoudre `tondomaine.fr` et vérifie que la réponse ressemble à une IPv4, avec un code de retour `NOERROR`. Pratique pour détecter un enregistrement DNS cassé avant que tes utilisateurs ne tombent sur une page blanche.

### Health check TCP

![Page de détail de l'endpoint TCP base-postgres dans Gatus, utilisé pour vérifier qu'un port de base de données reste ouvert](gatus-docker-page-statut-health-check-3.webp)

```yaml
  - name: base-postgres
    url: "tcp://postgresql:5432"
    interval: 30s
    conditions:
      - "[CONNECTED] == true"
```

⚠️ `[CONNECTED] == true` garantit juste qu'un service écoute sur le port donné, pas que la base de données répond correctement aux requêtes. Pour un vrai health check applicatif, préfère un endpoint HTTP qui interroge une route `/health` de ton appli.

### Regrouper les endpoints

Quand ta liste grandit, un champ `group` range tes endpoints par catégorie sur la page de statut :

![Page de statut Gatus listant les endpoints surveillés, regroupés par catégorie web, donnees et reseau](gatus-docker-page-statut-health-check-1.webp)

```yaml
  - name: jellyfin
    group: media
    url: "https://jellyfin.tondomaine.fr/health"
    interval: 1m
    conditions:
      - "[STATUS] == 200"
```

✅ Les endpoints partageant le même `group` s'affichent regroupés visuellement, ce qui rend la page lisible même avec 30 services surveillés.

## Les alertes : Slack, Discord, Telegram et 40 autres intégrations

Une page de statut que personne ne regarde ne sert à rien. Gatus Docker envoie des notifications dès qu'un endpoint bascule en échec, via plus de 40 intégrations : Slack, Discord, Telegram, Teams, PagerDuty, Opsgenie, Ntfy, Gotify, SMTP classique, ou un webhook custom pour brancher n'importe quoi d'autre.

Exemple avec un webhook Discord :

```yaml
alerting:
  discord:
    webhook-url: "https://discord.com/api/webhooks/XXXX/YYYY"

endpoints:
  - name: site-web
    url: "https://tondomaine.fr"
    interval: 1m
    alerts:
      - type: discord
        failure-threshold: 3
        success-threshold: 2
        send-on-resolved: true
    conditions:
      - "[STATUS] == 200"
```

`failure-threshold: 3` évite les faux positifs liés à un pic de latence isolé : il faut trois échecs consécutifs avant l'alerte. `send-on-resolved: true` t'envoie aussi un message quand le service revient en ligne, ce qui évite de rester dans le flou en te demandant si c'est réglé.

## Sécuriser et exposer ta page de statut

Une page de statut Gatus Docker révèle quels services tu héberges, leurs noms internes et parfois des URLs sensibles. Deux options raisonnables pour l'exposer.

### Derrière un reverse proxy avec authentification

Place Gatus derrière ton reverse proxy habituel et ajoute une couche d'authentification basique ou OIDC si ta page doit rester privée. Le port 8080 du conteneur n'a pas besoin d'être publié directement sur l'hôte, seul ton reverse proxy touche le réseau externe.

Si tu exposes des ports Docker sur un serveur Linux, vérifie que ton pare-feu applique vraiment ses règles : Docker modifie iptables de son côté, et un port que tu crois fermé peut rester joignable. Mon guide [UFW Docker, configurer le pare-feu sans casser les conteneurs](/ufw-docker-pare-feu-linux/) explique le piège et la correction.

### Ne rien exposer du tout

L'option la plus sûre pour un homelab reste de garder Gatus accessible uniquement via un VPN ou un tunnel vers ton réseau local. Zéro port ouvert sur Internet, zéro scan automatique à subir.

Si malgré tout ta page publique attire des tentatives de brute-force sur une route d'administration, [Fail2Ban Docker, bloquer les attaques brute-force automatiquement](/fail2ban-docker-securite-serveur/) complète bien ce dispositif en bannissant les IP qui s'acharnent.

## Gatus vs Uptime Kuma : lequel choisir pour ton homelab

C'est la question qui revient le plus souvent. Les deux sont gratuits, open-source, et couvrent le même besoin de base : vérifier qu'un service répond. La vraie question c'est comment tu préfères configurer les choses.

- **Uptime Kuma** : interface web complète, tu cliques pour ajouter un moniteur, tu vois tout de suite le résultat. Idéal si tu détestes le YAML ou si tu gères ça en équipe avec des gens qui ne touchent jamais un terminal.
- **Gatus Docker** : tout en fichier texte, versionnable, reproductible d'un serveur à l'autre en recopiant un seul fichier. Idéal si ton infra est déjà pilotée par du Docker Compose et du git, et que tu veux éviter une base SQLite qui grossit dans l'ombre d'une interface.

Bon, on va pas se mentir : Gatus Docker demande un peu plus de rigueur au départ parce qu'il n'y a pas de bouton « ajouter ». Mais une fois le fichier écrit, ajouter un dixième endpoint prend dix secondes copier-coller, alors qu'Uptime Kuma te fait recliquer chaque champ.

Les deux ne remplacent pas un vrai stack de métriques. Si tu veux creuser l'usage CPU, RAM et réseau de chaque conteneur dans le détail, pas juste savoir s'il répond, direction [Grafana Prometheus Docker, monitoring pro pour 0€](/grafana-prometheus-docker-monitoring-pro/) qui couvre cette couche-là en complément de ta page de statut.

💡 À lire aussi : [Glances Docker : surveiller ton serveur depuis le navigateur](/glances-docker-monitoring-serveur-web/), dans la même veine que cet article.

## Conclusion

Chez moi, Gatus Docker tourne depuis des mois avec une trentaine d'endpoints répartis entre web, DNS et bases de données, dans un seul fichier YAML versionné à côté de mes autres `docker-compose.yml`. Spoiler : ça va marcher pareil chez toi.

Commence petit. Trois ou quatre endpoints critiques, un webhook Discord, et tu as déjà une vraie visibilité sur ton homelab sans base de données à administrer en plus. Tu ajusteras les seuils et les groupes au fil de l'eau, une fois que tu verras où sont tes vrais points de fragilité.
