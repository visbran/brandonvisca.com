---
title: "Tinyauth Docker : une authentification légère devant tes services"
description: "Tinyauth Docker en pratique : déploie ce forward auth minimaliste avec Traefik, protège tes apps homelab et compare-le à Authentik et Authelia."
pubDatetime: "2026-12-02T11:02:14+01:00"
modDatetime: "2026-12-01T08:00:00.000Z"
author: Brandon
tags:
  - securite
  - reverse-proxy
  - hardening
  - intermediaire
featured: false
draft: false
focusKeyword: tinyauth docker
faqs:
  - question: "Tinyauth demande-t-il de modifier mes applications existantes ?"
    answer: "Non. Tinyauth s'intercale au niveau du reverse proxy via forward auth. Traefik, Nginx ou Caddy délèguent la vérification de session à Tinyauth avant de laisser passer la requête, sans toucher au code ni à la config de l'application protégée."
  - question: "Et si je perds l'accès à mon application TOTP ?"
    answer: "Tant que tu gardes un accès SSH à ton serveur, tu peux éditer la configuration Tinyauth directement pour lever temporairement l'exigence du second facteur, le temps de reconfigurer ton app d'authentification sur un nouveau téléphone."
  - question: "Tinyauth fonctionne-t-il avec un sous-domaine DDNS public type duckdns.org ?"
    answer: "Non, la documentation officielle l'exclut explicitement. Tinyauth pose son cookie de session sur le domaine parent, ce qui casse sur un DDNS partagé par d'autres utilisateurs. Il faut un vrai sous-domaine sous ton propre nom de domaine."
---
> 💡 **TL;DR**
> - Tinyauth Docker est un serveur d'authentification forward auth minimaliste, un seul binaire Go, qui s'intercale devant Traefik, Nginx ou Caddy
> - Un conteneur, des variables d'environnement, et tes services héritent d'une authentification sans toucher à leur configuration
> - Entre le mot de passe basique d'un reverse proxy et la lourdeur d'Authentik ou Keycloak, Tinyauth Docker vise le juste milieu pour un homelab

## Qu'est-ce que Tinyauth, et pourquoi il mérite sa place devant tes services

Tu as sûrement déjà ce problème : une dizaine de services exposés sur ton domaine, et autant de pages de login différentes, quand il y en a. Portainer a son compte admin, Dashy n'a rien du tout, et ton Jellyfin traîne en accès libre parce que tu n'as jamais pris le temps de le blinder.

Tinyauth Docker règle ça d'une façon précise : il ne remplace aucune de ces authentifications, il en ajoute une devant, au niveau du reverse proxy. C'est ce qu'on appelle le forward auth. Le proxy reçoit une requête, demande à Tinyauth si la session est valide, et selon la réponse laisse passer ou redirige vers une page de connexion. Le service protégé ne sait même pas que Tinyauth existe.

Le projet est open source sous licence AGPL-3.0, développé sur GitHub par un seul mainteneur (le dépôt cherche activement des contributeurs), avec plus de 8 000 étoiles au compteur. Sa documentation officielle vit sur tinyauth.app, et l'image Docker est publiée sur `ghcr.io/tinyauthapp/tinyauth`. La branche stable actuelle est la v5, certifiée OpenID Certified sur le profil Basic OP depuis la v5.1.0.

Ce qui distingue Tinyauth Docker d'un simple auth basique de Nginx Proxy Manager, c'est qu'il porte une vraie session avec cookie, du TOTP pour la double authentification, et la possibilité de se connecter via OAuth (Google, GitHub, un fournisseur OpenID Connect générique, ou [Pocket-ID](/pocket-id-docker-sso-leger/) comme fournisseur d'identité léger). Tout ça dans un seul conteneur, configuré par variables d'environnement.

## Table des matières

## Tinyauth Docker face à Authentik et Authelia : le bon outil pour la bonne taille

La vraie question c'est : pourquoi pas directement Authentik ou Keycloak, puisqu'ils font tout ça et bien plus ?

Parce que « bien plus » a un coût. Authentik et Keycloak sont des solutions de catégorie entreprise : flows d'authentification personnalisables, property mappings, RBAC fin, outposts à déployer séparément, annuaire LDAP complet. Utile pour une boîte avec des centaines d'utilisateurs et des politiques d'accès complexes. Pour un homelab avec cinq ou dix comptes familiaux, c'est une admin UI à apprendre et un processus supplémentaire qui tourne 24h/24 pour une fraction de ses capacités.

Plusieurs retours d'utilisateurs ayant migré d'Authentik vers un duo Pocket-ID + Tinyauth décrivent le même constat : Authentik consommait des ressources conséquentes sur leur VPS pour un usage qui se limitait, au final, à du login simple et du forward auth. En séparant les deux rôles, un fournisseur d'identité OIDC minimal d'un côté, Tinyauth comme forward auth de l'autre, ils obtiennent deux petits binaires au lieu d'une plateforme complète, pour le même résultat fonctionnel.

Authelia se situe entre les deux. Si tu as déjà lu mon article sur Authelia Docker, tu sais qu'il reste proche en philosophie : fichier de config, pas de base de données externe obligatoire. La différence tient surtout à l'approche OAuth native et au fait que Tinyauth Docker pousse la simplicité un cran plus loin, avec une configuration qui tient presque entièrement dans des variables d'environnement plutôt que dans un YAML de plusieurs centaines de lignes.

| Critère | Tinyauth | Authelia | Authentik |
|---|---|---|---|
| Configuration | Variables d'environnement | Fichier YAML | Interface web + flows |
| Annuaire utilisateurs | Fichier plat ou OAuth externe | Fichier plat ou LDAP | LDAP, SAML, OIDC complets |
| Complexité de départ | Faible | Moyenne | Élevée |
| Cas d'usage visé | Homelab, forward auth simple | Homelab avec 2FA centralisée | Entreprise, SSO multi-protocole |

Si ton besoin réel, c'est bloquer l'accès anonyme à Portainer, Dashy et ton Grafana, Tinyauth Docker fait le travail sans que tu aies à comprendre ce qu'est un outpost.

## Déployer Tinyauth Docker avec Traefik

On part sur l'intégration native, celle avec Traefik, qui détecte Tinyauth via les labels Docker sans fichier de configuration séparé.

Avant de commencer, vérifie que tu as :

- Un serveur Linux avec Docker et Docker Compose v2
- Traefik déjà en place devant tes services (mon guide sur [Traefik v3](/traefik-reverse-proxy-docker/) couvre l'installation si ce n'est pas encore fait)
- Un nom de domaine avec au moins un sous-domaine dédié à Tinyauth, genre `auth.tondomaine.fr`
- Un certificat TLS valide, Let's Encrypt via Traefik ou [Certimate](/certimate-docker-renouvellement-ssl/) si tu gères déjà tes certificats séparément

⚠️ Tinyauth pose son cookie de session sur le domaine parent de l'URL configurée. Les DDNS publics directs (un `.duckdns.org` brut, par exemple) ne fonctionnent pas pour cette raison : le domaine parent appartient à quelqu'un d'autre. Utilise un vrai sous-domaine sous ton propre nom.

Le `docker-compose.yml` minimal :

```yaml
services:
  traefik:
    image: traefik:v3.3
    restart: unless-stopped
    command:
      - --providers.docker=true
      - --entrypoints.web.address=:80
    ports:
      - "80:80"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock

  tinyauth:
    image: ghcr.io/tinyauthapp/tinyauth:v5
    container_name: tinyauth
    restart: unless-stopped
    environment:
      - TINYAUTH_APPURL=https://auth.tondomaine.fr
      - TINYAUTH_AUTH_USERS=brandon:$$2a$$10$$REMPLACE_PAR_TON_HASH
      - TINYAUTH_AUTH_TRUSTEDPROXIES=172.17.0.0/16
    labels:
      - traefik.enable=true
      - traefik.http.routers.tinyauth.rule=Host(`auth.tondomaine.fr`)
      - traefik.http.middlewares.tinyauth.forwardauth.address=http://tinyauth:3000/api/auth/traefik

  whoami:
    image: traefik/whoami:latest
    restart: unless-stopped
    labels:
      - traefik.enable=true
      - traefik.http.routers.whoami.rule=Host(`whoami.tondomaine.fr`)
      - traefik.http.routers.whoami.middlewares=tinyauth
```

Les deux `$$` dans `TINYAUTH_AUTH_USERS` ne sont pas une faute de frappe : Docker Compose interprète un `$` seul comme le début d'une variable, donc le hash bcrypt doit être échappé en doublant chaque `$`.

`TINYAUTH_AUTH_TRUSTEDPROXIES` indique à Tinyauth de faire confiance aux en-têtes `X-Forwarded-*` venant du réseau Docker interne (`172.17.0.0/16` pour le réseau bridge par défaut). Sans ça, Tinyauth voit l'IP de Traefik au lieu de celle du vrai client, ce qui casse les règles d'accès basées sur l'IP.

Pour protéger un autre service, un seul label à ajouter sur son conteneur :

```yaml
labels:
  - traefik.http.routers.monservice.middlewares=tinyauth
```

C'est tout. Pas de bloc `auth_request` à copier-coller comme sur Nginx, pas de fichier de config partagé entre les deux conteneurs.

## Créer un utilisateur et activer le TOTP

Plutôt que de générer le hash bcrypt à la main, Tinyauth Docker fournit une CLI interactive intégrée à l'image :

```bash
docker run -i -t --rm ghcr.io/tinyauthapp/tinyauth:v5 user create --interactive
```

La commande te demande un identifiant, un mot de passe, et propose directement d'activer le TOTP pour ce compte. Si tu acceptes, elle affiche un QR code ASCII dans le terminal à scanner avec ton application d'authentification (Aegis, 2FAS, ou l'app par défaut de ton téléphone). Copie ensuite la ligne `username:hash[:totp]` générée dans la variable `TINYAUTH_AUTH_USERS` de ton compose.

Pour plusieurs comptes, sépare les entrées par une virgule dans la même variable d'environnement. Pas de base de données à gérer, pas de fichier YAML dédié aux utilisateurs : tout vit dans le compose, ce qui simplifie aussi la sauvegarde, une simple copie du fichier suffit.

✅ Une fois le TOTP activé sur un compte, Tinyauth exige le mot de passe puis le code à 6 chiffres à chaque nouvelle session. Si tu veux garder une trace des codes de récupération au cas où tu perdrais ton téléphone, mon guide sur [2FAuth Docker](/2fauth-docker-codes-2fa-auto-heberges/) montre comment héberger tes propres secrets TOTP plutôt que de dépendre uniquement d'une app mobile.

## OAuth, LDAP et règles d'accès : aller plus loin que le mot de passe

Le fichier plat avec TOTP couvre l'essentiel pour un usage personnel, mais Tinyauth Docker va plus loin si tu veux déléguer l'authentification ailleurs.

**OAuth et OpenID Connect.** Tinyauth sait se brancher sur Google, GitHub ou n'importe quel fournisseur OIDC générique, y compris un Pocket-ID auto-hébergé. Dans ce cas, Tinyauth ne stocke plus les mots de passe lui-même : il redirige vers le fournisseur, récupère le résultat de l'authentification, et pose son propre cookie de session local. Pratique si tu veux un seul point de vérité pour tes identités plutôt que des comptes dupliqués entre plusieurs outils.

**LDAP.** Pour les homelabs qui ont déjà un annuaire (OpenLDAP, Samba AD), Tinyauth peut authentifier contre cet annuaire plutôt que de gérer sa propre liste de comptes. Tu gardes un seul endroit pour créer ou révoquer un utilisateur.

**Règles d'accès.** Au-delà du simple binaire connecté ou pas, Tinyauth permet de restreindre certaines routes à des utilisateurs ou des groupes précis. Utile quand ton conjoint a accès à Jellyfin mais pas à Portainer, avec le même portail d'authentification pour les deux.

Le point commun de toutes ces options : rien ne touche aux services protégés eux-mêmes. Tinyauth reste le seul composant qui parle aux fournisseurs d'identité, exactement comme le ferait une solution plus lourde, juste sans le processus séparé ni l'annuaire interne à entretenir.

Si ton homelab grossit et que tu veux surveiller les tentatives d'accès refusées par Tinyauth au niveau réseau, ça se combine bien avec [Suricata Docker](/suricata-docker-ids-ips-reseau/) pour détecter un scan automatisé avant qu'il ne tente de deviner un mot de passe.

## Dépannage : les pièges classiques

**Le conteneur démarre mais toutes les requêtes renvoient 401.** Vérifie que `TINYAUTH_APPURL` correspond exactement au domaine utilisé dans le navigateur, protocole compris. Un mismatch entre `http://` et `https://` dans cette variable empêche le cookie de session de se poser correctement.

```bash
docker logs tinyauth
```

**Boucle de redirection infinie sur la page de login.** Le routeur Traefik de Tinyauth lui-même ne doit pas porter le middleware `tinyauth` en plus de servir de cible de forward auth. Vérifie la configuration des labels : seul le service à protéger référence `forwardauth.address`, pas Tinyauth qui se protégerait lui-même.

**Les règles d'accès par IP ne fonctionnent pas.** C'est presque toujours `TINYAUTH_AUTH_TRUSTEDPROXIES` mal réglé. Sans cette variable pointant vers le sous-réseau Docker de Traefik, Tinyauth voit l'IP interne du proxy au lieu de celle du client réel.

**Traefik ne détecte pas le conteneur Tinyauth.** Le socket Docker doit être monté dans Traefik (`/var/run/docker.sock`), et le provider Docker doit être activé dans sa commande de démarrage. Un `docker compose config` sur le fichier complet repère vite une faute de frappe dans les labels.

⚠️ Garde une session SSH ouverte pendant toute la phase de configuration. Si une règle d'accès mal écrite te bloque dehors, tu dois pouvoir éditer directement le fichier compose et redémarrer le conteneur sans passer par l'interface web.

💡 À lire aussi : [Anubis Docker : filtrer les crawlers IA devant ton reverse proxy](/anubis-docker-bloquer-crawlers-ia/), dans la même veine que cet article.

## Conclusion

Tinyauth Docker occupe une place que ni un auth basique de reverse proxy, ni un Authentik complet ne couvrent bien : une vraie session avec TOTP et OAuth, pour un coût de configuration proche de zéro. Tu n'as pas besoin d'apprendre un vocabulaire de flows ou d'outposts pour bloquer l'accès anonyme à tes services.

Chez moi, c'est devenu le réflexe pour tout nouveau conteneur qui n'a pas d'authentification native : un label Traefik, et c'est réglé. Si ton homelab reste à l'échelle personnelle ou familiale, commence par Tinyauth Docker avant d'envisager une plateforme d'identité plus lourde, tu pourras toujours migrer plus tard si tes besoins changent vraiment.
