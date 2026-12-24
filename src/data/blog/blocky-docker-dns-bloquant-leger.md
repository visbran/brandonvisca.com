---
title: "Blocky DNS Docker : un bloqueur de pub ultra léger en un seul binaire"
description: "Déploie Blocky DNS Docker pour bloquer pub et trackers sur tout ton réseau : config YAML simple, listes externes, comparatif avec Pi-hole et AdGuard Home."
pubDatetime: "2026-12-24T11:00:57+01:00"
modDatetime: "2026-12-23T08:00:00.000Z"
author: Brandon
tags:
  - reseau
  - dns
  - monitoring
  - vpn
  - intermediaire
featured: false
draft: false
focusKeyword: blocky dns docker
faqs:
  - question: "Combien de RAM consomme Blocky en usage normal ?"
    answer: "Très peu. Le binaire Go fait quelques dizaines de Mo et tourne confortablement sur un Raspberry Pi ou un LXC avec 128 à 256 Mo de RAM alloués, même avec plusieurs listes de blocage chargées."
  - question: "Que se passe-t-il si le conteneur Blocky tombe ?"
    answer: "Plus de résolution DNS pour les appareils qui pointent dessus. Configure toujours un DNS de secours sur ton routeur, ou prévois une deuxième instance Blocky sur une autre machine pour la haute disponibilité."
  - question: "Blocky fonctionne-t-il avec DNS-over-HTTPS côté client ?"
    answer: "Oui, Blocky peut exposer un endpoint DoH local pour tes navigateurs configurés en DoH, et il peut lui-même interroger ses résolveurs amont en DoH, DoT ou DoQ selon ce que tu configures."
---
> 💡 **TL;DR**
> - Blocky DNS Docker est un proxy DNS écrit en Go qui bloque pub, trackers et malware pour tout ton réseau, en un seul binaire sans base de données externe.
> - Config entièrement en YAML, image `ghcr.io/0xerr0r/blocky`, conteneur de quelques dizaines de Mo.
> - Il encaisse DoH, DoT, DoQ, le DNSSEC, la réécriture de domaines et expose des métriques Prometheus natives.
> - Comparé à Pi-hole ou AdGuard Home, pas d'interface web obligatoire : tout se pilote par fichier de config versionnable.

## Table des matières

## Pourquoi Blocky DNS Docker fait le job en un seul binaire

Tu as déjà un Pi-hole qui tourne quelque part, ou tu en as entendu parler cent fois. Bonne nouvelle, et mauvaise nouvelle en même temps : Pi-hole et AdGuard Home ne sont pas les seules options pour bloquer la pub au niveau DNS. Il existe une troisième voie, moins connue, plus austère, mais redoutablement efficace : Blocky.

Bon, on va pas se mentir, Blocky n'a pas l'interface web clinquante de ses concurrents. Il n'a même pas d'interface web du tout par défaut, juste une API REST et un endpoint Prometheus. Pour un admin sys qui préfère un fichier YAML versionné dans Git à une base SQLite qu'on sauvegarde à la main, c'est exactement le genre de compromis qui fait mouche.

Chez moi, Blocky remplace un vieux Pi-hole qui tournait sur une VM dédiée avec FTL, Lighttpd et une base SQLite. Un seul binaire Go, une config YAML, et c'est reparti. La migration m'a pris moins de temps que la rédaction de ce paragraphe.

**La vraie question c'est** : est-ce que tu as besoin d'un dashboard pour vérifier que ton DNS bloque bien les pubs, ou est-ce que tu préfères un outil qui fait une chose et la fait bien, pilotable par API et scrapable par Prometheus ? Si c'est la deuxième réponse, reste, on va installer ça ensemble.

## Qu'est-ce que Blocky exactement ?

Blocky est un **proxy DNS récursif avec filtrage intégré**, développé en Go par 0xERR0R et publié sous licence Apache 2.0 sur GitHub. Il ne collecte aucune télémétrie, aucune statistique envoyée à un tiers : tout reste chez toi.

![Réponse JSON de l'API REST de Blocky sur /api/stats, listant les domaines bloqués et les requêtes DNS traitées](blocky-docker-dns-bloquant-leger-2.webp)

Concrètement, Blocky s'intercale entre tes appareils et Internet. Quand ton téléphone demande `pub.exemple.com`, Blocky vérifie si le domaine figure dans une de ses listes de blocage. Si oui, il répond par un refus ou une adresse nulle. Sinon, il transmet la requête à un résolveur amont de ton choix, met la réponse en cache, et te la renvoie.

Les fonctionnalités qui le distinguent d'un simple bloqueur :

- **Listes externes multiples**, avec groupes de clients : tu peux appliquer des règles différentes selon l'IP ou le réseau qui interroge le serveur.
- **Redirection conditionnelle** : utile pour résoudre les noms internes de ton homelab sans toucher à ton DNS public.
- **Réécriture de domaines**, support des expressions régulières dans les règles de blocage.
- **Protocoles modernes** : DNS classique en UDP/TCP, DoH, DoT, et DoQ (DNS-over-QUIC) aussi bien côté client que côté résolveurs amont.
- **Cache avec préchargement** : les domaines interrogés fréquemment sont rafraîchis avant expiration, pour éviter la latence du premier lookup.
- **Validation DNSSEC**, journalisation des requêtes en CSV ou en base (MySQL, PostgreSQL, Timescale), et métriques Prometheus prêtes pour un dashboard Grafana.

Tout ça dans un binaire qui tient dans une poignée de Mo. Pas de FTL, pas de Lighttpd embarqué, pas de base SQLite qui grossit avec les mois.

## Blocky vs Pi-hole vs AdGuard Home : le comparatif

Les trois outils font la même chose à la base : répondre aux requêtes DNS et bloquer les domaines indésirables. Ce qui change, c'est la philosophie.

| Critère | Blocky | Pi-hole v6 | AdGuard Home |
|---|---|---|---|
| Interface web | Aucune par défaut (API REST) | Oui, complète | Oui, moderne |
| Config | Fichier YAML | Base + wizard web | Fichier YAML + wizard |
| Taille image Docker | Quelques dizaines de Mo | ~90 Mo | ~27 Mo |
| DHCP intégré | Non | Oui | Oui |
| DoH / DoT / DoQ amont | Natif | Besoin d'Unbound ou cloudflared | Natif |
| Métriques Prometheus | Natives | Via exporter externe | Non natif |
| Journalisation en base SQL | Oui (MySQL/Postgres/Timescale) | SQLite interne | Non |
| Courbe d'apprentissage | Plus raide, tout en YAML | Faible, wizard guidé | Faible, wizard guidé |

**Mon avis** : si tu veux un dashboard clé en main pour toute la famille, [Pi-hole v6](/pihole-v6-docker-bloqueur-pubs-reseau/) ou AdGuard Home restent plus accessibles. Si tu gères déjà ton infra en Infrastructure-as-Code, que tu scrapes déjà du Prometheus, et que tu veux un DNS versionnable dans Git sans base de données à sauvegarder, Blocky DNS Docker est clairement le choix le plus propre. C'est un outil pensé pour des gens qui éditent des fichiers de config, pas pour des gens qui cliquent dans une interface.

Il n'a pas de DHCP intégré : si tu veux ce service, il faudra le laisser à ta box ou à un outil dédié. Ce n'est pas une faiblesse, c'est un choix : Blocky fait du DNS, point.

## Installation Docker

### Prérequis

- Docker et Docker Compose installés sur ton hôte.
- Les ports 53/tcp et 53/udp **libres** (attention à `systemd-resolved` sur Debian/Ubuntu qui écoute déjà dessus).
- Un accès réseau sortant pour joindre tes résolveurs amont (Cloudflare, Quad9, ou un [résolveur récursif Unbound](/unbound-docker-dns-recursif/) que tu héberges toi-même si tu veux éviter de dépendre d'un tiers).

> ⚠️ **Attention** : sur Ubuntu/Debian, libère le port 53 avant de lancer le conteneur :
> ```bash
> sudo systemctl stop systemd-resolved
> sudo systemctl disable systemd-resolved
> ```
> Sans ça, Docker refusera de binder le port avec une erreur `address already in use`.

### Structure des dossiers

```bash
mkdir -p ~/docker/blocky
cd ~/docker/blocky
touch config.yml
```

### Le docker-compose.yml

```yaml
services:
  blocky:
    image: ghcr.io/0xerr0r/blocky
    container_name: blocky
    restart: unless-stopped
    ports:
      - "53:53/tcp"
      - "53:53/udp"
      - "4000:4000/tcp"
    environment:
      - TZ=Europe/Paris
    volumes:
      - ./config.yml:/app/config.yml:ro
      - /etc/localtime:/etc/localtime:ro
```

Le port `4000` sert à l'API REST et aux métriques Prometheus, pas à une interface web d'administration façon Pi-hole. Tu peux le fermer au firewall si tu n'exploites ni l'un ni l'autre.

### Un config.yml minimal qui marche tout de suite

![Réponse JSON de l'API REST de Blocky sur /api/blocking/status, confirmant que le blocage est actif](blocky-docker-dns-bloquant-leger-1.webp)

```yaml
upstreams:
  groups:
    default:
      - https://dns.cloudflare.com/dns-query
      - https://dns.quad9.net/dns-query

blocking:
  blackLists:
    ads:
      - https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts
    malware:
      - https://urlhaus.abuse.ch/downloads/hostfile/
  clientGroupsBlock:
    default:
      - ads
      - malware

ports:
  dns: 53
  http: 4000
```

Lance le conteneur :

```bash
docker compose up -d
docker logs -f blocky
```

Si tu vois `server is up and running` dans les logs, c'est bon. Valide ta config à tout moment sans redémarrer le conteneur :

```bash
docker exec blocky blocky validate --config /app/config.yml
```

## Configuration : upstreams, listes de blocage et réécriture DNS

### Choisir ses résolveurs amont

Blocky pioche au hasard parmi les résolveurs que tu lui donnes dans un groupe, ce qui répartit la charge et évite de confier toutes tes requêtes à un seul fournisseur. Tu peux mélanger DNS classique, DoH et DoT dans la même liste :

```yaml
upstreams:
  groups:
    default:
      - https://dns.cloudflare.com/dns-query
      - tcp-tls:dns.quad9.net
```

Si tu préfères ne dépendre d'aucun tiers, pointe directement vers un résolveur récursif que tu héberges, par exemple [Unbound](/unbound-docker-dns-recursif/), qui interroge les serveurs racine lui-même au lieu de relayer vers Cloudflare ou Google.

### Groupes de clients et règles différenciées

Tu peux appliquer des listes de blocage différentes selon qui interroge le serveur :

```yaml
blocking:
  clientGroupsBlock:
    default:
      - ads
    kids:
      - ads
      - malware
      - social-media
  clientLookup:
    clients:
      192.168.1.50: kids
```

Pratique pour laisser passer les réseaux sociaux sur ton PC de travail tout en les bloquant sur la tablette des enfants.

### Résolution interne et redirection conditionnelle

Pour que Blocky réponde aux noms internes de ton homelab sans frapper Internet :

```yaml
customDNS:
  mapping:
    nas.lan: 192.168.1.10
    proxmox.lan: 192.168.1.20

conditional:
  mapping:
    interne.monreseau.fr: 192.168.1.1
```

✅ C'est ce genre de mapping qui te permet de retrouver tous tes services maison par nom plutôt que par IP, sans monter un serveur DNS primaire complet.

## Intégration réseau : routeur, VPN et monitoring

### Pointer ton réseau vers Blocky

Change les DNS primaire et secondaire de ta box pour l'IP de ton serveur Blocky. Tous les appareils du réseau passeront par lui automatiquement, sans rien installer sur chaque téléphone ou chaque TV.

Garde un DNS de secours (`1.1.1.1` par exemple) en deuxième position sur ta box, pour que la maison garde Internet si le conteneur redémarre.

### Accès distant via VPN

Si tu veux profiter du blocage Blocky même en dehors de chez toi, en 4G ou depuis un café, la solution la plus simple reste un VPN maison. Avec [wg-easy](/wg-easy-docker-vpn-wireguard-interface-web/), tu montes un serveur WireGuard avec interface web en quelques minutes et tu pousses l'IP de Blocky comme DNS de la configuration client. Résultat : ton téléphone reste protégé même loin du réseau local.

### Monitoring avec Prometheus

L'endpoint `4000` expose des métriques prêtes à scraper :

![Métriques Prometheus exposées par Blocky sur l'endpoint /metrics, avec les compteurs de requêtes DNS](blocky-docker-dns-bloquant-leger-3.webp)

```yaml
scrape_configs:
  - job_name: 'blocky'
    static_configs:
      - targets: ['blocky:4000']
```

Tu récupères le nombre de requêtes, le taux de blocage, la latence des upstreams, sans exporter tiers à maintenir. Couplé à un dashboard Grafana, tu vois en un coup d'oeil si un appareil IoT se met soudainement à spammer des requêtes vers des domaines louches, un signal classique de compromission. Pour aller plus loin sur la visibilité réseau, [NetAlertX](/netalertx-docker-surveillance-reseau/) te dit en continu quels appareils sont connectés, en complément des métriques DNS de Blocky.

> ⚠️ **Attention** : Blocky n'a pas de DHCP intégré, contrairement à Pi-hole ou AdGuard Home. Si tu veux forcer l'usage du DNS sans toucher à chaque appareil manuellement, c'est ta box ou un serveur DHCP dédié qui doit pousser l'IP de Blocky comme DNS.

## FAQ

### Combien de RAM consomme Blocky en usage normal ?

Très peu. Le binaire Go fait quelques dizaines de Mo et tourne confortablement sur un Raspberry Pi ou un LXC avec 128 à 256 Mo de RAM alloués, même avec plusieurs listes de blocage chargées.

### Que se passe-t-il si le conteneur Blocky tombe ?

Plus de résolution DNS pour les appareils qui pointent dessus. Configure toujours un DNS de secours sur ton routeur, ou prévois une deuxième instance Blocky sur une autre machine pour la haute disponibilité.

### Blocky fonctionne-t-il avec DNS-over-HTTPS côté client ?

Oui, Blocky peut exposer un endpoint DoH local pour tes navigateurs configurés en DoH, et il peut lui-même interroger ses résolveurs amont en DoH, DoT ou DoQ selon ce que tu configures.

## Conclusion

Blocky DNS Docker n'essaie pas de te vendre un dashboard. Il fait une chose, bloquer la pub et les trackers au niveau DNS pour tout ton réseau, et il la fait avec un seul binaire, un fichier YAML, et des métriques Prometheus natives. Si ton homelab vit déjà dans des fichiers de config versionnés, c'est l'outil qui s'intègre le mieux dans ce flux de travail, sans base SQLite à sauvegarder ni interface web à sécuriser.

Si tu veux un wizard graphique et un dashboard pour toute la famille, reste sur Pi-hole ou AdGuard Home. Si tu veux un DNS qui se déploie comme n'importe quel autre service de ton infra, avec `docker compose up -d` et un `config.yml` dans Git, Blocky mérite clairement le week-end que tu vas lui consacrer.
