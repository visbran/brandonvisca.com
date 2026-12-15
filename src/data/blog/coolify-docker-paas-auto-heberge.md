---
title: "Coolify Docker : déployer tes apps et tes bases sans compose à la main"
description: "Coolify Docker : installe ce PaaS open source en 5 minutes sur ton serveur, déploie apps et bases de données sans écrire de compose."
pubDatetime: "2026-12-15T11:00:56+01:00"
modDatetime: "2026-12-14T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - reverse-proxy
  - ci-cd
  - base-de-donnees
  - intermediaire
featured: false
draft: false
focusKeyword: coolify docker
faqs:
  - question: "Coolify demande combien de RAM pour tourner correctement ?"
    answer: "La doc officielle recommande 2 vCPU, 2 Go de RAM et 10 Go de disque minimum. Ça tourne sur moins (1 cœur, 512 Mo), mais c'est juste pour tester, pas pour héberger quoi que ce soit de sérieux."
  - question: "Que se passe-t-il si le serveur qui héberge Coolify tombe en panne ?"
    answer: "Tes applications continuent de tourner, elles vivent dans Docker sur leurs propres serveurs. Tu perds juste le tableau de bord le temps de relancer Coolify, à condition d'avoir sauvegardé sa base de données."
  - question: "Coolify peut-il remplacer Vercel ou Heroku pour un vrai projet en production ?"
    answer: "Pour l'essentiel oui : build depuis Git, HTTPS automatique, bases de données, scaling manuel. Ce qui manque, c'est le CDN mondial et l'auto-scaling élastique géré par un tiers."
---
> 💡 **TL;DR**
> - Coolify est un PaaS open source auto-hébergé : tu push ton code, il build et déploie, comme Heroku ou Vercel mais chez toi
> - Installation en une commande sur ton propre serveur, licence Apache-2.0, gratuit pour toujours en self-hosted
> - Bases de données en un clic, plus de 360 services prêts à l'emploi, HTTPS automatique, sauvegardes S3 : tout dans une seule interface

## Coolify Docker : le PaaS qui te sauve des docker-compose à rallonge

Tu connais la scène. Tu veux déployer une app perso, tu ouvres un `docker-compose.yml`, tu copies-colles un bout trouvé sur GitHub, tu rajoutes un reverse proxy, tu configures le HTTPS à la main, tu gères les volumes, et deux heures plus tard t'as toujours pas lancé ton app. Et je ne parle même pas du jour où tu dois faire pareil sur un deuxième serveur.

De l'autre côté t'as Vercel, Heroku, Railway. Tu push, ça déploie, c'est magique. Jusqu'à la facture mensuelle qui grimpe dès que ton projet dépasse le hobby plan, ou jusqu'au jour où la plateforme change ses règles sans prévenir.

**Coolify fait le pont entre les deux.** Un PaaS avec l'expérience de Vercel, mais qui tourne sur ton propre serveur. Chez moi, je m'en sers pour héberger des petits projets Node et des APIs internes sans avoir à relire ma syntaxe YAML à chaque déploiement. Spoiler : ça va marcher, et ça va te faire gagner un paquet d'heures.

## Table des matières

## Coolify, c'est quoi exactement ?

Coolify est développé par coolLabs Solutions Kft., sous licence Apache-2.0. Le code est public sur GitHub (`coollabsio/coolify`), avec une communauté active et des releases régulières, la dernière stable au moment où j'écris étant la v4.7.11.

Le principe : tu installes Coolify sur un serveur (le tien ou une VPS), et cette instance devient ton tableau de bord. Depuis là, tu connectes un ou plusieurs serveurs cibles en SSH, et Coolify Docker pilote le moteur Docker de chacun pour builder, déployer et superviser tes applications.

Ce que ça gère nativement :

- **Déploiement depuis Git** (push to deploy) avec build automatique via Nixpacks, Railpack, un Dockerfile existant ou un `docker-compose.yml`
- **Bases de données en un clic** : PostgreSQL, MySQL, MariaDB, MongoDB, Redis et d'autres
- **Plus de 360 services préconfigurés**, plus n'importe quel service compatible Docker que tu ajoutes toi-même
- **Certificats SSL Let's Encrypt** générés et renouvelés automatiquement
- **Sauvegardes automatiques** vers un stockage compatible S3
- **API complète, webhooks, notifications** par e-mail, Slack, Discord, Telegram

**Le modèle économique, lui, est simple :** le self-hosted est gratuit pour toujours, sans fonctionnalité bridée ni limite d'utilisateurs. Coolify Cloud existe en parallèle pour ceux qui ne veulent pas gérer l'instance eux-mêmes : à partir de 5 $/mois pour deux serveurs connectés, plus 3 $/mois par serveur additionnel, avec une réduction sur la facturation annuelle. Cloud ne fait qu'héberger le tableau de bord, tes applications restent sur tes propres serveurs (Hetzner, DigitalOcean, OVH, peu importe).

## Installation : un script, un serveur, cinq minutes

Avant de te lancer, vérifie que ton serveur répond aux prérequis officiels :

- **CPU** : 2 cœurs minimum
- **RAM** : 2 Go minimum (ça tourne avec moins, mais déconseillé en dehors d'un test rapide)
- **Disque** : 10 Go libres minimum, plus de marge pour les images Docker et les volumes de tes futures apps
- **OS** : Debian, Ubuntu LTS, les familles Red Hat, SUSE, Arch, Alpine ou Raspberry Pi OS 64 bits
- **Accès** : un accès root (ou sudo) en SSH

⚠️ Coolify installe et pilote directement Docker Engine sur la machine. Ne le mets pas sur un serveur qui fait déjà tourner autre chose en production sans y réfléchir, ou prévois une VM dédiée.

L'installation tient en une seule commande, à lancer sur le serveur qui va héberger le tableau de bord Coolify :

```bash
curl -fsSL https://cdn.coollabs.io/coolify/install.sh | sudo bash
```

Le script installe Docker si besoin, configure les réseaux internes, lance les conteneurs de Coolify lui-même (sa propre base PostgreSQL, Redis, et l'interface web), et t'affiche à la fin l'URL et les identifiants pour te connecter. Compte entre deux et cinq minutes selon la bande passante du serveur.

Une fois connecté sur `http://<IP_DU_SERVEUR>:8000`, la première chose à faire est de créer ton compte admin, puis d'ajouter ton serveur comme « Destination » si ce n'est pas déjà fait automatiquement. Si tu comptes déployer sur un serveur distinct de celui qui héberge le dashboard, tu génères une clé SSH depuis Coolify et tu l'ajoutes aux clés autorisées du serveur cible.

## Déployer ta première app depuis Git

C'est là que Coolify Docker prend tout son sens. Depuis le dashboard :

1. **Nouveau projet** → **Nouvelle ressource** → choisis la source (dépôt public, GitHub App connectée, GitLab, Gitea, ou simplement une image Docker).
2. Sélectionne la branche à déployer.
3. Coolify détecte automatiquement le type de projet (Node, Python, PHP, Go, Rust, etc.) via Nixpacks ou Railpack et propose une configuration de build. Tu peux aussi fournir ton propre Dockerfile si tu veux garder la main.
4. Renseigne les variables d'environnement, le port exposé par ton app, et un domaine si tu veux du HTTPS automatique.
5. Clique sur **Deploy**.

Le build se lance dans un terminal intégré, tu vois les logs en direct. Une fois terminé, ton app est accessible, certificat SSL inclus si tu as mis un domaine qui pointe déjà vers ton serveur.

✅ Pour automatiser la suite, connecte un webhook GitHub ou GitLab sur ton dépôt : chaque push sur la branche surveillée déclenche un nouveau déploiement sans que tu aies à retourner dans l'interface. C'est littéralement le push to deploy que tu payais sur Vercel, mais gratuit et sur ton infra.

Si ton projet a besoin de plusieurs services qui tournent ensemble (une API, un worker, une base), tu peux aussi importer directement un `docker-compose.yml` existant. Coolify le parse et expose chaque service comme une ressource déployable indépendamment, avec ses propres logs et son propre statut.

## Bases de données et catalogue de services en un clic

C'est la partie qui fait gagner le plus de temps par rapport à un déploiement Docker Compose manuel. Dans l'onglet « Databases », tu choisis PostgreSQL, MySQL, MariaDB, MongoDB ou Redis, tu valides, et Coolify provisionne le conteneur avec un volume persistant, génère les identifiants, et t'affiche la chaîne de connexion prête à coller dans ta variable d'environnement. Pas de `docker run` à copier depuis une doc, pas de volume à déclarer toi-même.

Le catalogue de services en un clic va bien au-delà des bases de données. Tu y trouves des centaines d'outils self-hosted prêts à installer, dont beaucoup que j'ai déjà couverts ici :

- [Ollama + Open WebUI Docker : ton ChatGPT 100 % local](/ollama-open-webui-docker-ia-locale/) si tu veux une IA locale derrière ton propre domaine
- [Paperless-ngx : votre bureau numérique auto-hébergé avec OCR](/paperless-ngx-docker-guide-auto-hebergement/) pour numériser et classer tes documents
- [Listmonk Docker : newsletters auto-hébergées (alternative Mailchimp)](/listmonk-docker-newsletter-auto-hebergee/) si tu gères une liste de diffusion
- [Vikunja Docker : gestionnaire de tâches auto-hébergé (alternative Todoist)](/vikunja-docker-gestionnaire-taches/) pour ton organisation perso
- [2FAuth Docker : tes codes 2FA hors du téléphone](/2fauth-docker-codes-2fa-auto-heberges/) pour sortir tes TOTP de ton smartphone

Chacun de ces services se déploie en quelques clics, avec son propre sous-domaine et son certificat SSL généré automatiquement. T'as plus besoin d'ouvrir un terminal SSH pour chaque nouvel outil que tu veux tester.

## Coolify vs Dokploy : lequel choisir ?

Dokploy est l'autre PaaS auto-hébergé open source qui revient souvent dans les comparatifs. Les deux outils partagent une bonne partie de la philosophie : déploiement depuis Git, Nixpacks/Railpack, Dockerfile, Docker Compose, bases de données en un clic, sauvegardes vers S3, auto-hébergement gratuit.

La vraie différence se joue sur l'orchestration multi-serveurs. Dokploy intègre Docker Swarm nativement pour répartir les charges sur plusieurs nœuds et gérer Traefik via un éditeur de configuration dédié. Coolify, de son côté, mise sur une gestion serveur par serveur via SSH, plus simple à comprendre quand tu démarres, mais moins taillée pour du multi-nœud complexe dès le départ.

**En pratique :**

- Tu as un seul serveur ou quelques serveurs indépendants, tu veux la prise en main la plus rapide ? **Coolify**, sa communauté et son catalogue de services sont plus fournis.
- Tu vises du multi-serveurs avec de l'orchestration Swarm dès le premier jour, ou tu veux gérer Traefik finement ? **Dokploy** a l'avantage.

Les deux restent open source et gratuits en self-hosted, donc rien ne t'empêche de tester les deux sur une VM de quelques euros avant de trancher.

## Reverse proxy, HTTPS, sauvegardes : les bons réflexes

Coolify embarque son propre reverse proxy (Traefik en interne) et génère les certificats Let's Encrypt automatiquement dès qu'un domaine valide pointe vers ton serveur. Tu n'as rien à configurer côté Nginx ou Caddy en plus : c'est géré par la plateforme elle-même, contrairement à une stack Docker Compose classique où tu dois assembler un [reverse proxy séparé](/nginx-proxy-manager-docker-guide/) toi-même.

Quelques points de vigilance avant de mettre quoi que ce soit en prod derrière Coolify :

- **Sauvegarde la base de données de Coolify lui-même**, pas seulement celles de tes apps. Si tu perds cette base, tu perds la configuration de toutes tes ressources. Configure une destination S3 (ou compatible, type MinIO, Backblaze B2) dès le premier jour dans les paramètres d'instance.
- **Note l'IP ou le domaine du serveur qui héberge le dashboard** quelque part en dehors de Coolify lui-même. Si le serveur tombe, tu veux pouvoir retrouver rapidement comment y accéder pour restaurer.
- **Limite l'accès au port du dashboard** (8000 par défaut) à ton IP ou derrière un VPN si le serveur est exposé sur Internet. Le tableau de bord a les clés SSH de tous tes serveurs connectés, ce n'est pas une surface à laisser grande ouverte.
- **Mets à jour régulièrement** : Coolify propose les mises à jour directement depuis l'interface, en un clic, avec un changelog affiché avant de valider.

⚠️ Une fois que tu as plusieurs applications critiques dessus, Coolify Docker devient un point de défaillance central pour ton infra de déploiement. Ça reste moins risqué qu'un `docker-compose.yml` éparpillé sur cinq serveurs sans trace écrite, mais ça mérite les mêmes réflexes de sauvegarde que n'importe quel service qui a les clés de tout le reste.

## Conclusion

Coolify Docker comble un vrai trou : t'as l'expérience de déploiement d'un PaaS managé, sans la facture ni la dépendance à un tiers qui peut changer ses conditions demain. L'installation tient en une commande, le catalogue de services couvre déjà une grande partie de ce qu'un homelab ou une petite équipe veut héberger, et tu gardes la main sur l'infra du début à la fin.

Pour un projet perso ou une petite équipe qui veut arrêter d'écrire des `docker-compose.yml` à la main pour chaque nouvel outil, c'est clairement l'option la plus rapide à mettre en place aujourd'hui. Teste-le sur une VM de quelques euros, tu verras si le compromis te convient avant de migrer quoi que ce soit de sérieux dessus.
