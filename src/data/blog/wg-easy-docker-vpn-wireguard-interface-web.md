---
title: "wg-easy Docker : ton VPN WireGuard avec interface web"
description: "Déploie wg-easy Docker : interface web pour gérer ton VPN WireGuard, Docker Compose, wizard v15 et ajout simple des peers clients."
pubDatetime: "2026-12-04T11:01:14+01:00"
modDatetime: "2026-12-03T08:00:00.000Z"
author: Brandon
tags:
  - reseau
  - docker
  - vpn
  - wireguard
  - intermediaire
featured: false
draft: false
focusKeyword: wg-easy docker
faqs:
  - question: "wg-easy est-il gratuit et open-source ?"
    answer: "Oui, wg-easy est publié sous licence AGPL-3.0, entièrement gratuit et open-source. Le projet accepte des dons mais aucune fonctionnalité n'est payante."
  - question: "Dois-je migrer immédiatement de wg-easy v14 vers v15 ?"
    answer: "Pas dans l'urgence, mais la v14 ne reçoit plus de nouvelles fonctionnalités. Sauvegarde ton wg0.json avant de basculer, la migration change le format de stockage et n'est pas automatique."
  - question: "Puis-je exposer l'interface web de wg-easy directement sur Internet ?"
    answer: "Techniquement oui, mais ce n'est pas recommandé. Mets-la derrière un reverse proxy HTTPS avec son propre mot de passe, ou accède-y seulement une fois connecté au VPN."
---
> 💡 **TL;DR**
> - wg-easy docker enveloppe WireGuard dans une interface web : tu crées et révoques tes clients (peers) sans jamais éditer un fichier de conf à la main
> - La v15 est une réécriture complète : plus de variables `WG_HOST` ou `PASSWORD_HASH`, tout se configure dans un wizard au premier démarrage, stockage SQLite
> - Déploiement en un `docker compose up -d` avec l'image `ghcr.io/wg-easy/wg-easy:15`, ports `51820/udp` pour le tunnel et `51821/tcp` pour l'admin

## wg-easy Docker : l'interface qui enlève la friction de WireGuard

Tu as déjà lu mon guide sur [WireGuard en conteneur](/wireguard-docker-vpn-homelab/) et tu es convaincu que c'est le meilleur VPN pour ton homelab. Rapide, léger, moderne. Le souci, c'est la gestion au quotidien. Ajouter un peer, régénérer une clé, retrouver le QR code d'un téléphone perdu : avec WireGuard brut, tu jongles entre `wg genkey`, des fichiers `.conf` et des commandes `wg-quick`. Chez moi, ça finissait toujours par un fichier texte avec des clés en vrac, pas glorieux.

![Liste des clients WireGuard dans l'interface web de wg-easy, avec plusieurs appareils enregistrés et leur statut](wg-easy-docker-vpn-wireguard-interface-web-1.webp)

wg-easy règle exactement ce problème. C'est un conteneur unique qui embarque le serveur WireGuard et une interface web d'administration. Tu cliques pour ajouter un appareil, tu scannes un QR code, tu révoques un accès en un clic. Pas de ligne de commande à chaque nouveau client. Et la bonne nouvelle, c'est que le projet est toujours activement maintenu par l'organisation GitHub `wg-easy` (fondé par Emile alias WeeJeWel, repris aujourd'hui par kaaax0815 et des contributeurs réguliers), avec plus de 1 500 commits et des releases fréquentes.

## Table des matières

## wg-easy, c'est quoi exactement ?

wg-easy n'est pas une alternative à WireGuard, c'est une couche d'administration par-dessus. Le tunnel chiffré reste du WireGuard pur : Curve25519 pour l'échange de clés, ChaCha20 pour le chiffrement. wg-easy se contente de générer les clés, d'écrire la configuration `wg0` côté serveur et de te donner une page web pour piloter tout ça.

Concrètement, le conteneur fait trois choses : il monte l'interface réseau WireGuard, il expose une API et une interface web pour gérer les peers, et il te sort un QR code ou un fichier `.conf` prêt à importer pour chaque client. Si tu veux comprendre ce qui se passe réellement sous le capot côté chiffrement et performances, mon article sur WireGuard en Docker couvre le protocole en détail.

Le projet est open-source sous licence AGPL-3.0-only. Gratuit, sans version payante, sans compte à créer ailleurs que sur ton propre serveur. Le dépôt accepte des dons, mais ça reste facultatif et ça ne débloque rien.

## La v15 : une réécriture complète, pas juste une mise à jour

Si tu as déjà utilisé wg-easy il y a un an ou deux, oublie ce que tu sais. La version 15 (la dernière release stable est la 15.5.0, sortie fin octobre) a tout changé par rapport à la v14.

Avant, tu configurais wg-easy entièrement via des variables d'environnement dans ton `docker-compose.yml` : `WG_HOST`, `PASSWORD_HASH`, `WG_DEFAULT_DNS`, etc. En v15, ces variables sont ignorées. Le conteneur démarre vide et te présente un assistant de configuration (le wizard) directement dans le navigateur au premier accès. C'est là que tu crées ton compte admin et que tu renseignes ton nom d'hôte public.

Autre changement de fond : le stockage. La v14 gardait sa config dans un fichier JSON (`wg0.json`). La v15 est passée à une base SQLite. Ce n'est pas un détail : ça veut dire qu'un downgrade ou un retour en arrière après une migration n'est pas garanti propre. Si tu pars de zéro aujourd'hui, pas de souci, tu profites directement de la v15. Si tu as une v14 en prod, lis la section migration plus bas avant de toucher à quoi que ce soit.

⚠️ Petit piège sur les tags d'image : sur ce projet, le tag `:latest` pointe encore vers l'ancienne branche v14 pendant que l'équipe finit de stabiliser la v15. Pin toujours la version majeure avec `ghcr.io/wg-easy/wg-easy:15`, jamais `:latest`.

## Installer wg-easy avec Docker Compose

Avant de lancer quoi que ce soit, vérifie trois points : un serveur Docker avec le plugin Compose installé, un port UDP libre à rediriger sur ta box (par défaut `51820`), et si possible un nom de domaine qui pointe vers ton serveur. Si tu gères la redirection de port sur un routeur type [OpenWrt](/openwrt-firmware-routeur-homelab/), la section NAT/port forwarding se trouve dans l'interface Luci sous Réseau.

Crée un dossier et le fichier Compose :

```bash
mkdir -p ~/docker/wg-easy
cd ~/docker/wg-easy
```

Voici le fichier `docker-compose.yml` officiel, directement repris du dépôt du projet :

```yaml
services:
  wg-easy:
    image: ghcr.io/wg-easy/wg-easy:15
    container_name: wg-easy
    restart: unless-stopped
    volumes:
      - etc_wireguard:/etc/wireguard
      - /lib/modules:/lib/modules:ro
    ports:
      - "51820:51820/udp"
      - "51821:51821/tcp"
    cap_add:
      - NET_ADMIN
      - SYS_MODULE
    sysctls:
      - net.ipv4.ip_forward=1
      - net.ipv4.conf.all.src_valid_mark=1

volumes:
  etc_wireguard:
```

Les points qui comptent dans ce fichier wg-easy docker : `NET_ADMIN` et `SYS_MODULE` sont obligatoires pour que le conteneur crée l'interface tunnel et charge le module kernel WireGuard. Le port `51820/udp` sert au tunnel VPN lui-même, le `51821/tcp` à l'interface d'administration. Le volume nommé `etc_wireguard` conserve ta base SQLite et tes clés : ne le supprime jamais sans backup.

Lance la stack :

```bash
docker compose up -d
docker logs -f wg-easy
```

Si tu tournes sous Podman plutôt que Docker, décommente la capability `NET_RAW` dans le fichier, elle est nécessaire sur ce runtime spécifiquement.

## Premier démarrage et sécurisation de l'accès web

Une fois le conteneur up, ouvre `http://IP-DE-TON-SERVEUR:51821` dans ton navigateur. Le wizard te demande de créer un compte administrateur (identifiant et mot de passe) puis ton nom d'hôte public, celui que les clients utiliseront pour joindre le tunnel.

![Formulaire d'ajout d'un nouveau client WireGuard ouvert depuis le bouton New Client de wg-easy](wg-easy-docker-vpn-wireguard-interface-web-2.webp)

![Panneau d'administration de wg-easy, section Config, affichant l'hôte public et le port utilisés par les clients](wg-easy-docker-vpn-wireguard-interface-web-3.webp)

✅ Le détail qui change tout en v15 : la session s'appuie sur un cookie marqué `Secure`. Si tu accèdes en HTTP brut sans passer par un reverse proxy HTTPS, le navigateur jette le cookie et tu te retrouves bloqué sur l'écran de connexion même avec le bon mot de passe. Pour un test local rapide, ajoute la variable `INSECURE=true` dans ton `docker-compose.yml`. Ne la laisse jamais sur un serveur exposé à Internet.

La bonne pratique, c'est de ne pas publier le port `51821` directement sur le web public. Deux options : soit tu n'y accèdes qu'une fois connecté au VPN (le port reste fermé côté box), soit tu le mets derrière un reverse proxy avec HTTPS et, idéalement, une couche d'authentification supplémentaire devant.

Pour l'automatisation (scripts, provisioning sans interaction humaine), wg-easy lit au premier démarrage uniquement les variables `INIT_ENABLED=true`, `INIT_USERNAME`, `INIT_PASSWORD`, `INIT_HOST` et `INIT_PORT`. Retire-les du fichier Compose dès que le compte est créé : elles ne servent qu'au bootstrap, et laisser un mot de passe en clair dans ton fichier de conf n'a aucun intérêt une fois le compte créé.

Une fois dans l'admin, ajouter un client tient en trois clics : bouton "New Client", un nom, et wg-easy génère la paire de clés, te montre le QR code et propose le fichier `.conf` à télécharger. Scanne-le avec l'app WireGuard officielle sur ton téléphone, ou importe le `.conf` sur desktop. Pour garder une trace propre de qui a accès à quoi sur ton réseau, je recommande de documenter tes peers comme tes autres équipements, par exemple dans [NetBox](/netbox-docker-ipam-documentation-reseau/) si tu gères déjà ton IPAM là-dedans.

## Migrer depuis la v14 et dépanner les pépins courants

Si tu as une instance v14 qui tourne, ne fais surtout pas un simple changement de tag d'image en espérant que ça passe. La bascule recommandée :

1. Dans l'interface v14, utilise la fonction de sauvegarde pour télécharger ton `wg0.json`
2. Arrête proprement avec `docker compose down` (jamais `stop`, ça laisserait un état incohérent)
3. Remplace l'image par `ghcr.io/wg-easy/wg-easy:15` dans ton Compose et redémarre
4. Au lancement du wizard, choisis l'option d'import d'une configuration existante et donne-lui ton `wg0.json`

Quelques soucis récurrents et leurs solutions :

**Le tunnel ne s'établit pas.** Vérifie que le port UDP `51820` est bien redirigé sur ta box vers l'IP locale du serveur Docker, et que ton nom d'hôte public renseigné dans le wizard correspond bien à ton IP ou domaine réel.

**Connexion refusée sur l'interface web malgré le bon mot de passe.** C'est le coup du cookie `Secure` évoqué plus haut. Passe par HTTPS (reverse proxy) ou active temporairement `INSECURE=true` pour du test local.

**Erreur au démarrage après une mise à jour entre versions mineures de la v15.** Il y a eu des rapports de blocages liés à la migration de la base SQLite lors de montées de version mineure. Avant toute mise à jour, fais un snapshot du volume `etc_wireguard` : `docker run --rm -v etc_wireguard:/data -v $(pwd):/backup alpine tar czf /backup/wg-easy-backup.tar.gz /data`. Si le conteneur ne redémarre pas après un `pull`, reviens à l'image précédente avec ce backup plutôt que d'insister.

**Pas d'accès Internet une fois le tunnel actif.** Vérifie l'IP forwarding sur l'hôte avec `sysctl net.ipv4.ip_forward`. S'il renvoie `0`, le sysctl du Compose n'a pas été appliqué, souvent parce que Docker Desktop ou un environnement restreint bloque les sysctls réseau au niveau du conteneur.

## wg-easy face aux alternatives

wg-easy brille pour un cas précis : un VPN classique "serveur central, plusieurs clients" avec une administration visuelle. Mais ce n'est pas la seule option pour ton homelab.

Si tu veux du mesh plutôt qu'un hub central (chaque appareil parle directement aux autres, sans point de passage unique), [Headscale](/headscale-docker-tailscale-self-hosted/) est l'équivalent auto-hébergé de Tailscale et évite complètement la gestion manuelle des peers. Si ton besoin, c'est plutôt de faire passer le trafic de conteneurs Docker spécifiques par un VPN commercial (NordVPN, Mullvad, ProtonVPN) sans toucher au reste de ta stack, [Gluetun](/gluetun-docker-vpn-conteneurs/) est taillé pour ça et n'a rien à voir avec un serveur WireGuard maison.

Et si tu veux filtrer les pubs et trackers pour tous les appareils connectés via ton tunnel wg-easy docker, pousse les DNS de tes peers vers un [Pi-hole](/pihole-v6-docker-bloqueur-pubs-reseau/) déjà présent sur ton réseau plutôt que vers un DNS public générique.

## Conclusion

wg-easy docker fait gagner le temps que WireGuard brut te fait perdre en gestion de clés manuelle. Un fichier Compose, un wizard, un QR code par appareil. La v15 casse la compatibilité avec les anciennes variables d'environnement, mais le compromis vaut le coup : stockage SQLite plus robuste, interface repensée, et un projet qui reste activement maintenu derrière.

Garde en tête les deux pièges principaux : ne jamais utiliser le tag `:latest` qui pointe encore sur l'ancienne branche, et ne jamais exposer l'interface d'administration en HTTP nu sur Internet. Avec ça réglé, tu as un VPN maison fiable, et plus besoin de rouvrir un terminal juste pour ajouter le téléphone d'un proche sur ton réseau.
