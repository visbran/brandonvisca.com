---
title: "Anubis Docker : filtrer les crawlers IA devant ton reverse proxy"
description: "Anubis Docker bloque les crawlers IA par preuve de travail devant Traefik, Caddy ou nginx : installation, policy bots et dépannage complets."
pubDatetime: "2026-12-21T11:01:21+01:00"
modDatetime: "2026-12-20T08:00:00.000Z"
author: Brandon
tags:
  - securite
  - reverse-proxy
  - hardening
  - intermediaire
featured: false
draft: false
focusKeyword: anubis docker
faqs:
  - question: "Anubis Docker bloque-t-il aussi les visiteurs humains qui désactivent JavaScript ?"
    answer: "Oui, et c'est une limite connue et assumée par le projet. Le défi proof-of-work tourne en JavaScript dans le navigateur : sans lui, aucune page protégée n'est accessible, humain ou pas. C'est la raison pour laquelle LWN a choisi de ne pas déployer Anubis sur son propre site."
  - question: "Quelle charge ça ajoute sur mon serveur si je mets Anubis devant plusieurs sites ?"
    answer: "La documentation officielle parle d'une empreinte mémoire de l'ordre de quelques dizaines de Mo par instance, et recommande une instance par service protégé. Sur un petit VPS ou un homelab, ça reste négligeable comparé au reverse proxy ou aux applications derrière."
  - question: "Anubis Docker laisse-t-il passer Googlebot et les archives du web ?"
    answer: "Par défaut oui. La policy livrée avec Anubis autorise Googlebot, Bingbot, Applebot et les crawlers d'Internet Archive en vérifiant leur user-agent et leur plage d'IP publiée, et exempte aussi Common Crawl pour réduire l'incitation à scraper ailleurs."
---
> 💡 **TL;DR**
> - Anubis place un défi de preuve de travail devant ton reverse proxy pour renchérir le scraping à grande échelle, pendant qu'un humain ne voit quasiment rien passer
> - Un seul conteneur Docker, une variable `TARGET` vers ton backend et un fichier `botPolicy.yaml` suffisent à démarrer
> - Les crawlers IA connus (GPTBot, ClaudeBot, Bytespider, PerplexityBot...) sont refusés par une liste intégrée, pas seulement par le calcul

## Anubis Docker : filtrer les crawlers IA devant ton reverse proxy

Les robots.txt, les gens s'assoient dessus depuis toujours, mais depuis deux ou trois ans c'est devenu systématique côté crawlers IA. GPTBot, ClaudeBot, Bytespider et une bonne dizaine d'autres aspirent des pages entières pour nourrir des modèles, parfois plusieurs fois par jour sur le même contenu, sans respecter la moindre directive de `robots.txt`. Sur un petit serveur qui sert un wiki, un forum ou un blog comme celui-ci, la facture se voit directement dans les métriques : du CPU brûlé pour du rendu qui ne profite à personne.

Anubis attaque le problème autrement qu'un simple filtre par user-agent, facile à contourner. C'est un pare-feu applicatif open source, développé par Techaro, qui s'intercale entre ton reverse proxy et ton site pour imposer un petit calcul cryptographique (une preuve de travail, le même principe que le minage) avant de laisser passer une requête suspecte. Un navigateur humain résout ça en une fraction de seconde, sans qu'on s'en rende compte. Un scraper qui tape des milliers d'URLs par minute, lui, voit son coût de calcul exploser.

Petite ironie en préparant cet article : la documentation officielle d'Anubis Docker tourne elle-même derrière Anubis, et mon premier essai de récupération automatique de la page s'est pris un « Access Denied » en bonne et due forme. Ça valide au moins une chose avant même d'avoir ouvert un terminal : l'outil fait bien ce qu'il annonce.

## Table des matières

## Comment Anubis bloque les crawlers IA sans bloquer tes visiteurs

Anubis Docker combine deux mécanismes, et c'est le second qui fait le plus gros du travail. Le premier, celui qui a fait sa réputation, c'est le défi de preuve de travail : une page intermédiaire charge un script qui cherche un hash SHA-256 avec un certain nombre de zéros en tête, une opération quasi instantanée sur un appareil récent mais répétée à l'échelle devient vite coûteuse pour un scraper qui ouvre des milliers de sessions.

Le second mécanisme, moins visible mais plus efficace au quotidien, c'est une politique de bots fournie par défaut. Elle importe une liste qui ressemble à un who's who du scraping IA : `GPTBot`, `ClaudeBot`, `Claude-Web`, `Bytespider`, `PerplexityBot`, `Amazonbot`, `Chrome headless` et des dizaines d'autres signatures de user-agent. Ces crawlers s'identifient honnêtement dans leurs en-têtes, donc Anubis les reconnaît et les refuse directement, sans même leur proposer de résoudre le calcul. À l'inverse, Googlebot, Bingbot, Applebot, DuckDuckGo et les robots d'Internet Archive sont autorisés par défaut, vérifiés à la fois sur leur user-agent et sur leur plage d'adresses IP publiée, pour éviter qu'un scraper usurpe juste l'en-tête d'un moteur légitime.

Ce choix a un revers assumé par le projet : un navigateur qui tourne sans JavaScript ne peut pas résoudre le défi, donc il ne passe jamais. C'est d'ailleurs la raison précise pour laquelle LWN, le site d'actualité Linux, a renoncé à déployer Anubis Docker malgré le même problème de crawlers : une partie de son lectorat navigue justement avec JS coupé. Si ton audience est dans ce cas, c'est un vrai compromis à peser avant de basculer, pas un détail.

Anubis Docker est publié sous licence MIT, donc librement réutilisable et gratuit. Il existe aussi une offre de support commercial et une version « unbranded » côté Techaro, pensée pour les entreprises qui veulent retirer la mascotte et avoir un contrat de support, mais rien de tout ça n'est nécessaire pour protéger un site perso ou un homelab : la version open source fait le travail.

## Prérequis avant de déployer Anubis Docker

Avant de toucher au `docker-compose.yml`, vérifie que tu coches ces cases :

- Docker et Docker Compose v2 installés sur le serveur qui héberge déjà ton site ou ton application
- Un reverse proxy en place devant ce service, que ce soit [Traefik](/traefik-reverse-proxy-docker/), Caddy, nginx ou Apache : Anubis Docker vient s'intercaler, il ne remplace pas ce rôle
- La capacité de laisser passer sans filtre les chemins `/.within.website/x/xess/` et `/.within.website/x/cmd/anubis` au niveau de ton reverse proxy, sinon Anubis ne peut tout simplement pas servir ses propres pages de défi
- Un certificat HTTPS déjà géré en amont ou en aval, par exemple via [Certimate](/certimate-docker-renouvellement-ssl/) si tu veux automatiser le renouvellement des certificats plutôt que de les suivre à la main

> ⚠️ Anubis gère mal les WebSockets et les connexions longues maintenues ouvertes. Si ton application s'appuie dessus (chat en temps réel, terminal web, certains tableaux de bord), teste d'abord sur un sous-domaine séparé avant de généraliser.

Le conteneur Anubis tourne avec l'UID et le GID 1000, pas en root. Si tu montes un volume pour le fichier de policy ou pour une base persistante, garde ça en tête pour les permissions, sinon le conteneur refuse simplement d'écrire dedans.

## Déployer Anubis Docker avec Docker Compose

L'image officielle est publiée sur `ghcr.io/techarohq/anubis`, avec un tag `latest` pour la dernière version stable, un tag `pre` pour les préversions, et des tags `v<numéro>` si tu veux figer une version précise. Voici une base de `docker-compose.yml` qui place Anubis Docker devant un backend nginx :

```yaml
services:
  anubis:
    image: ghcr.io/techarohq/anubis:latest
    container_name: anubis
    restart: unless-stopped
    environment:
      BIND: ":8080"
      TARGET: "http://nginx"
      DIFFICULTY: "4"
      METRICS_BIND: ":9090"
      SERVE_ROBOTS_TXT: "true"
      POLICY_FNAME: "/data/cfg/botPolicy.yaml"
      COOKIE_SECURE: "true"
    ports:
      - "8080:8080"
    volumes:
      - "./botPolicy.yaml:/data/cfg/botPolicy.yaml:ro"
    healthcheck:
      test: ["CMD", "anubis", "--healthcheck"]
      interval: 5s
      timeout: 30s
      retries: 5

  nginx:
    image: nginx
    container_name: nginx
    restart: unless-stopped
    volumes:
      - "./www:/usr/share/nginx/html:ro"
```

`TARGET` pointe vers le service que tu protèges, en HTTP ou via un socket Unix (`unix:///chemin/vers/socket.sock`) si ton backend en expose un. `BIND` fixe l'adresse d'écoute d'Anubis lui-même, par défaut `:8923` si tu ne la précises pas. `POLICY_FNAME` charge ton fichier de règles personnalisé : sans lui, Anubis applique sa politique par défaut, déjà correcte pour bloquer les crawlers IA connus.

Un point qui change selon la version : `DIFFICULTY` a longtemps réglé directement le nombre de zéros exigés dans le hash, mais depuis la 1.20, le projet pousse vers un système de seuils personnalisés par règle de policy plutôt que ce réglage global, qui finira par devenir sans effet. Ne base pas ton réglage de sécurité uniquement sur cette variable à long terme.

Démarre ensuite normalement :

```bash
docker compose up -d
docker compose logs -f anubis
```

Si tu veux une défense en profondeur plutôt qu'une seule couche applicative, un [pare-feu nftables](/nftables-docker-pare-feu-linux/) en amont pour limiter les connexions simultanées par IP complète bien Anubis : lui gère la couche HTTP, nftables gère la couche réseau.

## Brancher Anubis Docker derrière Traefik ou Caddy

Avec Caddy, le montage est direct : Caddy reçoit le trafic TLS et le transmet à Anubis Docker, qui filtre puis relaie vers ton backend.

```caddyfile
mondomaine.exemple.com {
  reverse_proxy anubis:3000
}
```

Avec [Traefik](/traefik-reverse-proxy-docker/), l'intégration passe par un middleware `forwardAuth` plutôt que par un simple relais : Traefik interroge Anubis sur son endpoint de vérification avant de laisser la requête continuer vers le service réel.

```yaml
labels:
  - "traefik.http.middlewares.anubis.forwardauth.address=http://anubis:8080/.within.website/x/cmd/anubis/api/check"
  - "traefik.http.routers.monsite.middlewares=anubis@docker"
```

Dans ce schéma, Anubis Docker a besoin de connaître l'adresse publique à laquelle il répond, via `PUBLIC_URL`, ainsi que le domaine sur lequel poser son cookie de validation via `COOKIE_DOMAIN`. Sans ces deux variables correctement renseignées, le navigateur résout le défi mais la requête suivante repart au tapis, parce que le cookie n'a jamais été posé sur le bon domaine.

> ✅ Tu peux protéger certains routeurs Traefik et pas d'autres : applique le middleware `anubis@docker` uniquement aux services exposés publiquement, et laisse tes services internes ou déjà protégés par un VPN tranquilles.

## Écrire ta politique de bots pour cibler les crawlers IA

Le fichier `botPolicy.yaml` définit des règles évaluées dans l'ordre, chacune avec un critère de correspondance (chemin, user-agent, en-tête ou adresse IP) et une action : `ALLOW` laisse passer sans condition, `DENY` refuse en renvoyant une réponse qui a l'air normale côté scraper, et `CHALLENGE` déclenche la preuve de travail. Si aucune règle ne correspond, la requête passe, le comportement par défaut reste permissif.

```yaml
- name: deny-known-ai-scrapers
  user_agent_regex: "GPTBot|ClaudeBot|Bytespider|PerplexityBot|Amazonbot"
  action: DENY

- name: allow-well-known
  path_regex: "^/(robots\\.txt|favicon\\.ico|\\.well-known/)"
  action: ALLOW

- name: challenge-browsers
  user_agent_regex: "Mozilla"
  action: CHALLENGE
  challenge:
    difficulty: 4
    algorithm: fast
```

Tu peux aussi monter la difficulté pour une règle précise en passant `algorithm` à `slow`, qui consomme volontairement plus de temps CPU côté client. La documentation officielle signale un taux de faux positifs plus élevé avec ce réglage, donc à réserver à des sources vraiment problématiques plutôt qu'à l'appliquer partout.

Si tu veux visualiser ce qui se fait bloquer côté réseau en plus de la couche applicative, un [IDS comme Suricata](/suricata-docker-ids-ips-reseau/) donne une vue complémentaire sur le trafic qui arrive jusqu'à ton serveur, pas seulement sur ce qu'Anubis a refusé au niveau HTTP. Et pour vérifier que le serveur qui héberge tout ça reste sainement configuré à côté, [Lynis](/lynis-docker-audit-securite-linux/) complète l'audit côté système.

## Dépannage d'Anubis Docker

**Les visiteurs légitimes voient « Access Denied ».** Vérifie en premier que ton reverse proxy laisse bien passer les chemins `/.within.website/x/` sans les filtrer ni les rediriger ailleurs. Deuxième cause fréquente : un visiteur avec JavaScript désactivé ou un bloqueur de scripts agressif, auquel cas le défi ne peut tout simplement pas se résoudre.

**Le cookie de validation ne tient pas, le défi recommence en boucle.** Ça sent une variable `COOKIE_DOMAIN` absente ou mal renseignée par rapport au domaine réellement utilisé, surtout dans un montage Traefik avec `forwardAuth`. Vérifie aussi `PUBLIC_URL` : s'il ne correspond pas à l'URL publique réelle, le cookie se pose sur le mauvais domaine.

**Erreur de permissions au démarrage.** Le conteneur tourne en UID/GID 1000, pas en root :

```bash
sudo chown -R 1000:1000 ./botPolicy.yaml
```

**Impossible de savoir ce qu'Anubis bloque réellement.** Les métriques Prometheus exposées sur `METRICS_BIND` (port 9090 dans l'exemple plus haut) détaillent les requêtes par règle de policy, nommée en kebab-case. C'est le moyen le plus fiable de vérifier qu'une règle fait vraiment son travail plutôt que de deviner en lisant les logs bruts.

```bash
docker exec anubis wget -qO- http://localhost:9090/metrics | grep anubis_
```

## Conclusion

Anubis Docker ne remplace ni ton reverse proxy ni un vrai pare-feu réseau, mais il comble un trou que ni l'un ni l'autre ne couvrait : filtrer un trafic qui s'identifie honnêtement comme un crawler IA et qui se fiche complètement du `robots.txt`. Le déploiement Docker tient en un service, une variable `TARGET` et un fichier de policy, et la configuration par défaut bloque déjà la plupart des gros noms du scraping IA sans y toucher.

La vraie question c'est moins « faut-il le déployer » que « où le placer dans ta chaîne existante ». Devant Traefik via `forwardAuth`, derrière Caddy en relais direct, ou en frontal pur : le bon choix dépend de ce que tu protèges, et du compromis que tu acceptes sur les visiteurs sans JavaScript. Sur un blog ou un wiki perso qui se fait aspirer en boucle, ce compromis se prend vite tout seul.
