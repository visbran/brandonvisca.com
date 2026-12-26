---
title: "Infisical Docker : sortir les secrets de tes fichiers .env"
description: "Infisical Docker : déploie ce gestionnaire de secrets open source avec Docker Compose, remplace tes .env et connecte-le à ta CI/CD."
pubDatetime: "2026-12-26T11:02:19+01:00"
modDatetime: "2026-12-25T08:00:00.000Z"
author: Brandon
tags:
  - securite
  - docker
  - ci-cd
  - hardening
  - intermediaire
featured: false
draft: false
focusKeyword: infisical docker
faqs:
  - question: "Infisical est-il vraiment gratuit si je l'auto-héberge ?"
    answer: "Le cœur de la plateforme est open source sous licence MIT et gratuit à vie en auto-hébergement. Certaines briques entreprise comme le SSO imposé, le LDAP, le SCIM ou le KMIP restent payantes même en self-hosted."
  - question: "Que se passe-t-il si je perds ma clé ENCRYPTION_KEY ?"
    answer: "Tu perds l'accès à tous les secrets chiffrés, même avec la base de données restaurée. Cette clé ne se régénère pas après coup : sauvegarde-la ailleurs que sur le serveur qui héberge Infisical Docker."
  - question: "Infisical Docker remplace-t-il complètement HashiCorp Vault ?"
    answer: "Pour la gestion de secrets applicatifs et CI/CD, oui dans la majorité des cas d'usage homelab et PME. Vault garde l'avantage sur des scénarios très spécifiques comme le chiffrement en tant que service ou les moteurs de secrets dynamiques exotiques."
---
> 💡 **TL;DR**
> - Infisical Docker centralise tes secrets (API keys, mots de passe, tokens) hors des fichiers `.env` dispersés sur tes serveurs et dans ton code
> - Déploiement en un `docker-compose.prod.yml` fourni par le projet, avec PostgreSQL et Redis inclus
> - Open source sous licence MIT, gratuit en auto-hébergement, et une vraie alternative à Vault pour qui ne veut pas sa complexité

## Infisical Docker : sortir les secrets de tes fichiers .env

Tu as sûrement déjà ce dossier-là quelque part sur ton serveur : trois `.env` différents selon l'environnement, un `.env.prod` qu'on copie-colle à la main en SSH, et au moins un secret qui a fini par atterrir dans un commit Git par accident. Ça fonctionne, jusqu'au jour où un stagiaire a accès au dépôt entier, ou où tu dois révoquer une clé API en urgence sans savoir sur combien de machines elle traîne encore.

**Infisical Docker** règle ce problème en sortant les secrets du code et des fichiers texte. C'est une plateforme de gestion de secrets développée par Infisical Inc., une société américaine basée en Californie qui a levé 40 millions de dollars en série B fin 2026. Le cœur du produit reste open source sous licence MIT, avec le code public sur GitHub, pendant que quelques fonctionnalités entreprise (SSO imposé, LDAP, SCIM, KMIP, HSM) restent réservées à l'offre commerciale. Pour un homelab ou une petite structure, la version gratuite auto-hébergée couvre déjà l'essentiel : projets illimités, plusieurs environnements, gestion d'équipe.

Chez moi, le déclic est venu en regardant un `git log` et en tombant sur une ancienne clé AWS en clair dans un commit vieux de deux ans, révoquée depuis mais toujours lisible dans l'historique. Centraliser les secrets dans Infisical Docker plutôt que dans des fichiers versionnés aurait simplement rendu ce scénario impossible.

## Table des matières

## Qu'est-ce qu'Infisical, concrètement

Infisical n'est pas qu'un coffre-fort de variables d'environnement. Le projet couvre quatre familles de fonctionnalités, même si la gestion de secrets reste de loin l'usage le plus courant en homelab :

- **Secrets Management** : stocker, versionner et distribuer des identifiants vers tes applications, ta CI/CD et tes scripts, sans qu'ils transitent par un fichier `.env` lisible par n'importe qui ayant accès au serveur
- **Agent Vault** : permettre à des agents ou workflows automatisés d'appeler des API tierces sans jamais détenir eux-mêmes les identifiants bruts
- **Certificate Management (PKI)** : gérer tes propres autorités de certification internes et automatiser le renouvellement des certificats
- **Privileged Access Management (PAM)** : accorder un accès temporaire et journalisé à des bases de données ou des serveurs, plutôt que des accès permanents

Pour la majorité des lecteurs de ce blog, c'est la première brique qui compte : remplacer des `.env` dispersés par un endroit unique, chiffré, avec de l'historique et des permissions par environnement. Techniquement, Infisical Docker s'appuie sur PostgreSQL pour la persistance et Redis pour les files d'attente et le cache, le tout orchestré derrière un backend Node.js packagé en image Docker officielle.

Ce qu'Infisical Docker ne fait pas : il ne remplace pas un gestionnaire de mots de passe personnel, et il ne protège pas de lui-même l'accès réseau à son interface. Comme pour n'importe quel service qui concentre des secrets, le reverse proxy et le pare-feu devant restent ton travail.

## Déployer Infisical Docker avec Docker Compose

Le projet fournit un fichier Compose de production prêt à l'emploi, ce qui évite d'écrire toi-même la stack PostgreSQL et Redis. Compte un minimum de 2 vCPU et 4 Go de RAM pour un usage homelab, 4 vCPU et 8 Go si plusieurs équipes ou pipelines CI/CD tapent dessus en continu.

Crée un dossier dédié, puis récupère les deux fichiers officiels :

```bash
mkdir infisical && cd infisical
curl -o docker-compose.prod.yml https://raw.githubusercontent.com/Infisical/infisical/main/docker-compose.prod.yml
curl -o .env https://raw.githubusercontent.com/Infisical/infisical/main/.env.example
chmod 600 .env
```

Le `.env` téléchargé contient des valeurs d'exemple publiques pour `ENCRYPTION_KEY`, `AUTH_SECRET` et `POSTGRES_PASSWORD`. Ne les laisse jamais telles quelles, même pour un test rapide :

```bash
sed -i.bak \
  -e "s|^ENCRYPTION_KEY=.*|ENCRYPTION_KEY=$(openssl rand -base64 32)|" \
  -e "s|^AUTH_SECRET=.*|AUTH_SECRET=$(openssl rand -base64 32)|" \
  -e "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$(openssl rand -hex 32)|" \
  .env && rm .env.bak
```

> ⚠️ Utilise bien une valeur hexadécimale pour `POSTGRES_PASSWORD` : un `/` généré par un mot de passe aléatoire classique casse le format de `DB_CONNECTION_URI` et empêche le backend de se connecter à la base.

Édite ensuite `SITE_URL` dans le `.env` : `http://localhost` pour un premier test local, ou ton domaine réel si tu déploies directement derrière un reverse proxy. Lance ensuite la stack :

```bash
docker compose -f docker-compose.prod.yml up -d
docker compose -f docker-compose.prod.yml ps
```

Les trois services (`backend`, `db`, `redis`) doivent passer en état `Up`. Un rapide contrôle que l'API répond :

```bash
curl -s http://localhost:80/api/status
```

Ouvre ensuite `http://localhost` dans ton navigateur. Le premier compte créé devient administrateur de l'instance entière, donc fais-le avant d'ouvrir le port vers l'extérieur, exactement comme sur la plupart des outils auto-hébergés de ce genre.

✅ Si tu gères déjà plusieurs stacks sur ton serveur, mettre Infisical Docker derrière [Traefik v3](/traefik-reverse-proxy-docker/) te permet de router le domaine automatiquement avec un certificat Let's Encrypt, sans toucher au port 80 exposé en clair.

## Première configuration : organisations, environnements et CI/CD

Une fois le compte administrateur créé, Infisical te fait créer une organisation, puis un premier projet. Chaque projet embarque par défaut trois environnements (développement, staging, production), ce qui colle bien à la façon dont la plupart des équipes séparent déjà leurs `.env`.

La logique à l'intérieur d'un projet Infisical Docker tient en trois niveaux :

1. **Organisation** : le conteneur global, utile si tu héberges les secrets de plusieurs clients ou projets distincts avec des membres différents
2. **Projet** : l'équivalent d'un dépôt Git, un projet par application ou par service
3. **Environnement et dossiers** : dev, staging, prod, avec la possibilité de créer des sous-dossiers pour ranger les secrets par composant (base de données, API tierces, clés de chiffrement)

Pour récupérer les secrets côté application, deux approches cohabitent. La première, via le SDK ou l'API REST, pour injecter les valeurs directement dans ton code au démarrage. La seconde, plus simple à adopter sur un projet existant, passe par Infisical CLI : la commande `infisical run -- ta-commande` injecte les secrets du projet comme variables d'environnement, sans rien changer à ton application.

Côté CI/CD, le principe reste le même : une machine authentique (pas un humain) a besoin d'un accès programmatique. Infisical gère ça avec des **identités machine**, authentifiées par token ou par méthode OIDC si ta plateforme CI le supporte, avec des permissions scoppées à un environnement précis. Concrètement, ton pipeline GitLab CI ou GitHub Actions appelle l'API Infisical avec une identité dédiée au déploiement, récupère uniquement les secrets de l'environnement concerné, et ne voit jamais ceux des autres environnements.

💡 Le vrai gain ici n'est pas juste pratique, il est aussi en termes d'audit : chaque lecture de secret est journalisée, avec l'identité qui l'a demandée et l'environnement concerné. Impossible à obtenir avec un `.env` copié par `scp`.

## Infisical Docker vs HashiCorp Vault : quelle alternative choisir

La question revient systématiquement dès qu'on parle de gestion de secrets auto-hébergée : pourquoi pas directement Vault, l'outil historique du secteur ?

**La complexité opérationnelle.** Vault impose de comprendre ses moteurs de secrets, son système de scellement (unseal), sa syntaxe de policies en HCL, et une architecture pensée pour des infrastructures larges. Infisical Docker, de son côté, se déploie avec un `docker-compose.prod.yml` et une interface web pensée pour qu'une équipe de développeurs s'y retrouve sans formation dédiée.

**L'interface utilisateur.** Vault reste d'abord une API et une CLI, avec une interface web minimale. Infisical mise sur une UI complète dès le départ : recherche de secrets, historique des versions, diff entre environnements, tout est visible sans taper une seule commande.

**Les cas d'usage très spécifiques.** Vault garde l'avantage sur des scénarios que la plupart des homelabs ne rencontrent jamais : moteurs de secrets dynamiques pour générer des identifiants de base de données à la volée avec expiration automatique, chiffrement en tant que service (transit engine) pour des applications qui veulent déléguer le chiffrement sans gérer de clé elles-mêmes, ou intégration native avec des HSM physiques.

**Le coût d'entrée.** Les deux outils sont open source et gratuits à l'auto-hébergement. La différence se joue sur le temps d'apprentissage : Infisical Docker est opérationnel en une session, Vault demande généralement plusieurs jours avant une mise en production sereine.

Pour une gestion de secrets cicd classique, qui couvre 90 % des besoins d'un homelab ou d'une PME, Infisical Docker coche les cases sans la charge mentale de Vault. Si tu gères déjà une infrastructure Vault en place avec des moteurs dynamiques actifs, la migration n'a probablement pas de sens.

## Sécuriser et sauvegarder ton instance Infisical Docker

Un gestionnaire de secrets mal protégé devient la pire cible possible pour un attaquant : un accès réussi donne les clés de tout le reste. Quelques réflexes avant de considérer le déploiement terminé.

**Ne laisse jamais le port 80 exposé directement.** Mets un reverse proxy HTTPS devant, avec un certificat valide. Si tu veux ajouter une couche d'authentification en amont, une brique comme [Pocket-ID](/pocket-id-docker-sso-leger/) pour centraliser les connexions OpenID Connect s'intègre bien devant une instance Infisical Docker exposée à plusieurs collaborateurs.

**Isole le réseau Docker.** La base PostgreSQL et Redis d'Infisical ne doivent jamais être accessibles depuis un réseau partagé avec des conteneurs que tu ne maîtrises pas. Un réseau Docker dédié, avec seulement le reverse proxy en face du backend, limite la surface d'attaque en cas de conteneur tiers compromis. Si tu gères déjà ton pare-feu au niveau du système, [nftables](/nftables-docker-pare-feu-linux/) complète bien cette isolation au niveau réseau de l'hôte.

**Sauvegarde `ENCRYPTION_KEY` en priorité absolue.** Cette clé chiffre tous les secrets au repos. Perds-la, et même une restauration complète de la base PostgreSQL ne te rendra pas tes données en clair. Garde-la dans un endroit distinct du serveur lui-même, par exemple un gestionnaire de mots de passe séparé.

```bash
docker compose -f docker-compose.prod.yml exec db pg_dump -U infisical infisical > backup_$(date +%Y%m%d).sql
```

**Fais tourner un audit système régulier.** [Lynis](/lynis-docker-audit-securite-linux/) te donne un état des lieux de la configuration du serveur qui héberge Infisical Docker : permissions, services exposés, mises à jour en attente. Sur une machine qui concentre des secrets sensibles, ce n'est pas du luxe.

> ⚠️ Change le mot de passe PostgreSQL et la clé Redis par défaut même en test local. Le fichier `.env.example` téléchargé depuis GitHub est public, et un scan automatisé d'Internet finit toujours par tomber sur les instances qui ont gardé les valeurs d'origine.

## Dépannage : les erreurs les plus courantes

**Le backend refuse de démarrer après modification du `.env`.** Une fois `ENCRYPTION_KEY` définie au premier lancement, elle ne peut plus être changée librement : seule une procédure de rotation dédiée permet d'en changer sans perdre l'accès aux secrets existants. Vérifie que tu n'as pas édité cette valeur après coup par erreur.

**Connexion à la base de données impossible.** Vérifie le format de `DB_CONNECTION_URI` dans le `.env`, en particulier si `POSTGRES_PASSWORD` contient un caractère spécial comme `/` ou `@` non échappé. Une valeur hexadécimale générée par `openssl rand -hex 32` évite ce problème par construction.

```bash
docker compose -f docker-compose.prod.yml logs -f backend
```

**L'interface reste bloquée sur l'écran de chargement.** Vérifie que le service Redis est bien démarré et accessible depuis le backend :

```bash
docker compose -f docker-compose.prod.yml ps redis
docker compose -f docker-compose.prod.yml logs redis
```

**Un token d'identité machine refusé en CI/CD.** Vérifie que l'identité a bien un accès attribué à l'environnement exact que ton pipeline demande. Un accès donné sur l'environnement « staging » ne s'applique pas automatiquement à « production », et c'est voulu : c'est cette séparation stricte qui évite qu'une fuite de token CI ne compromette l'ensemble de tes environnements.

**Mise à jour qui casse l'instance.** Sauvegarde toujours la base avant de changer le tag d'image. Si une montée de version échoue, reviens au tag précédent et restaure le dump plutôt que de tenter une réparation manuelle de la base.

## Conclusion

Infisical Docker ne demande pas une refonte complète de ton infrastructure pour remplacer tes `.env` dispersés. Un `docker-compose.prod.yml`, trois variables à générer correctement, et tu passes d'un secret copié-collé en SSH à un accès scoppé, journalisé et révocable en un clic.

Bon, on va pas se mentir : ça ajoute un service de plus à maintenir et à sauvegarder sur ton homelab. Mais pour tout ce qui touche à des clés API, des tokens CI/CD ou des mots de passe de base de données, le compromis penche largement du bon côté. Garde `ENCRYPTION_KEY` en lieu sûr, mets un reverse proxy HTTPS devant, et Infisical Docker devient rapidement le genre de service dont tu te demandes comment tu t'en passais avant.
</content>
