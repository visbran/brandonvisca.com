---
title: "Penpot Docker : concevoir des interfaces sans Figma"
description: Installe Penpot Docker en self-hosted avec le docker-compose.yaml officiel, configure PENPOT_PUBLIC_URI et importe tes maquettes Figma sans soucis.
pubDatetime: "2026-12-27T11:01:03+01:00"
modDatetime: "2026-12-26T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - intermediaire
featured: false
draft: false
focusKeyword: penpot docker
faqs:
  - question: "Penpot Docker tourne avec combien de RAM minimum ?"
    answer: "Compte au moins 2 Go de RAM libres pour la stack complète (backend, PostgreSQL, Valkey, frontend), et plutôt 4 Go si plusieurs personnes travaillent en même temps."
  - question: "Peut-on importer un fichier Figma existant dans Penpot ?"
    answer: "Oui, Penpot importe les fichiers .fig directement depuis l'interface. Les composants simples passent bien, les plugins et certains effets avancés demandent des retouches manuelles."
  - question: "Faut-il un nom de domaine pour utiliser Penpot Docker ?"
    answer: "Non pour un usage solo en local via localhost ou une IP interne. Un domaine et un reverse proxy TLS deviennent nécessaires dès que tu ouvres l'accès à d'autres personnes."
---
> 💡 **TL;DR**
> - Penpot Docker tourne en Docker Compose avec PostgreSQL et Valkey (un fork de Redis), le tout piloté depuis un seul fichier `docker-compose.yaml` officiel
> - Licence MPL-2.0, projet porté par Kaleidos : zéro dépendance à un éditeur qui peut couper l'accès ou changer les prix du jour au lendemain
> - Import direct des fichiers `.fig`, édition collaborative en temps réel, export en SVG natif : la bascule depuis Figma se fait sans tout recommencer à zéro

## Penpot Docker : reprendre la main sur tes maquettes

Figma a changé ses tarifs plusieurs fois ces dernières années chez les équipes que je croise, et la facture grimpe sans qu'on ait rien demandé de plus. Si tu gères déjà tes propres services avec Docker, la question se pose vite : pourquoi laisser tes maquettes, tes design systems et tes specs produit sur un serveur qui ne t'appartient pas ? Penpot Docker répond exactement à ce problème. C'est un outil de design d'interface open source, pensé dès le départ pour être auto-hébergé, qui couvre à peu près tout ce que tu fais aujourd'hui dans Figma : wireframes, prototypes interactifs, design systems partagés, export de specs pour les devs.

Le projet est porté par Kaleidos, une entreprise espagnole qui développe Penpot en public depuis plusieurs années, sous licence MPL-2.0. Pas de version gratuite limitée à trois projets, pas de palier payant caché derrière une fonctionnalité qu'on utilisait hier sans y penser. Tu l'installes, tu héberges, tu gardes le contrôle du code et des données.

## Table des matières

## Penpot, c'est quoi exactement

Penpot Docker regroupe plusieurs briques sous le capot : un frontend qui affiche le canvas de design dans ton navigateur, un backend qui stocke les fichiers et gère les permissions, une base PostgreSQL pour les données structurées, et Valkey, un fork communautaire de Redis, pour la mise en cache et les files d'attente d'export. Si le fonctionnement d'une base clé-valeur façon Redis t'intrigue, j'ai un article dédié sur [Redis Docker](/redis-docker-base-donnees-cle-valeur/) qui détaille à quoi ça sert concrètement.

Contrairement à pas mal d'alternatives open source qui copient Figma avec du retard sur les fonctionnalités, Penpot Docker mise sur un argument différent : le format SVG natif. Tes designs sont stockés comme du SVG standard, pas comme un format propriétaire illisible ailleurs. Ça veut dire qu'un développeur peut inspecter le code généré directement, sans extension ni plugin payant.

Le même réflexe qui te pousse à troquer ton gestionnaire de tâches SaaS contre [Vikunja](/vikunja-docker-gestionnaire-taches/) ou ton scanner de documents contre [Paperless-ngx](/paperless-ngx-docker-guide-auto-hebergement/) s'applique ici. Tu reprends la main sur un outil que tu utilises tous les jours, sans dépendre d'une roadmap ou d'une politique de prix décidée ailleurs.

## Installer Penpot Docker avec Docker Compose

L'installation officielle tient en trois commandes. Pas besoin de cloner tout le dépôt GitHub, juste le fichier `docker-compose.yaml` publié par l'équipe :

```bash
mkdir penpot && cd penpot
wget https://raw.githubusercontent.com/penpot/penpot/main/docker/images/docker-compose.yaml
docker compose -p penpot -f docker-compose.yaml up -d
```

Ce fichier compose instancie à lui seul huit services : le frontend (`penpotapp/frontend`), le backend (`penpotapp/backend`), une console d'administration, un serveur MCP pour les intégrations IA, un exporteur pour les exports PDF/PNG, PostgreSQL, Valkey, et Mailpit pour capturer les e-mails de test sans vrai serveur SMTP. Tout ça démarre en une seule commande, avec des volumes nommés qui conservent tes données entre deux redémarrages.

Une fois les containers lancés, ouvre `http://localhost:9001`. Le frontend écoute en interne sur le port 8080, mais le compose le republie sur 9001 côté hôte, exactement comme Open WebUI republie son port 8080 interne en 3000 dans ma stack [Ollama + Open WebUI Docker](/ollama-open-webui-docker-ia-locale/).

⚠️ Le fichier par défaut fixe `PENPOT_SECRET_KEY` à une valeur de démonstration (`change-this-insecure-key`) et la version Penpot à `2.18` via la variable `PENPOT_VERSION`. Change cette clé avant toute mise en prod, et épingle une version précise plutôt que de laisser le tag par défaut dériver au fil des mises à jour du fichier amont.

## Configurer PENPOT_PUBLIC_URI, le reverse proxy et les e-mails

Par défaut, `PENPOT_PUBLIC_URI` pointe vers `http://localhost:9001`. Cette variable doit correspondre exactement à l'adresse que tapent tes utilisateurs dans leur navigateur, sinon les liens de partage et les notifications WebSocket cassent de façon assez frustrante à déboguer.

Pour un accès au-delà de ton réseau local, place un reverse proxy devant Penpot Docker et mets à jour la variable en conséquence :

```yaml
environment:
  PENPOT_PUBLIC_URI: &public-uri https://design.tondomaine.fr
```

Le proxy doit router tout le trafic vers le port 9001 du frontend sans réécrire le chemin, et surtout conserver les en-têtes de mise à niveau WebSocket (`Upgrade` et `Connection`), faute de quoi les notifications en temps réel et la collaboration multi-curseurs de Penpot Docker ne fonctionnent plus du tout.

Côté e-mails, le compose par défaut branche Penpot Docker sur Mailpit, un faux serveur SMTP qui capture les messages dans une interface web sur le port 8025, pratique pour tester les invitations sans vrai domaine. Pour une instance réelle, remplace les variables `PENPOT_SMTP_HOST`, `PENPOT_SMTP_PORT`, `PENPOT_SMTP_USERNAME` et `PENPOT_SMTP_PASSWORD` par les identifiants de ton propre relais SMTP. Sans ça, aucune invitation d'équipe ni aucune réinitialisation de mot de passe ne part réellement.

## Premiers pas : compte admin, équipe et import Figma

Au premier accès, Penpot Docker t'invite à créer un compte. Ce compte devient automatiquement le premier administrateur de l'instance, à surveiller depuis la console admin dédiée qui tourne en interne sur le service `penpot-admin-console`.

Crée ensuite une équipe (« Team ») avant de monter ton premier projet. Les équipes gèrent les permissions, les invitations et les bibliothèques de composants partagées. Un freelance qui travaille seul peut rester sur l'équipe par défaut, mais dès que deux personnes collaborent, une équipe dédiée par client évite que les fichiers se mélangent.

Pour importer un design existant, ouvre un projet et utilise le bouton d'import, qui accepte directement les fichiers `.fig` exportés depuis Figma. Les frames, les composants simples et la plupart des styles de texte passent sans accroc. Les plugins Figma, certains effets de flou avancés et les interactions complexes de prototypage demandent en revanche une reprise manuelle une fois dans Penpot Docker : l'import couvre la structure, pas la totalité du comportement.

✅ Astuce : importe un petit fichier test avant de migrer un design system entier. Ça te donne une idée réaliste du temps de reprise avant de t'engager sur une migration complète dans Penpot Docker.

## Sécuriser, sauvegarder et mettre à jour ta stack Penpot Docker

Penpot Docker stocke trois choses qui méritent une vraie stratégie de sauvegarde : la base PostgreSQL (les métadonnées, les permissions, la structure des fichiers), le volume `penpot_assets` (les images et polices importées), et éventuellement un bucket S3 si tu as basculé le stockage d'objets de `fs` vers `s3` dans la configuration. Oublier l'un des trois et une restauration ne redonne qu'une instance à moitié fonctionnelle.

Pour surveiller les sorties de nouvelles images sans scroller GitHub chaque semaine, [DIUN](/diun-docker-notification-image-registry/) envoie une notification dès qu'une nouvelle version de `penpotapp/frontend` ou `penpotapp/backend` atterrit sur le registre. Tu décides ensuite du moment de la mise à jour de Penpot Docker au lieu de la découvrir par accident.

Pour mettre à jour, change la valeur de `PENPOT_VERSION` dans ton fichier compose puis relance la commande `up -d` : Docker ne tire que les images qui ont changé et redémarre les containers concernés. Teste d'abord sur une copie de ta base si l'instance héberge des projets clients actifs. Une migration de schéma ratée entre deux versions majeures de Penpot Docker est nettement plus pénible à rattraper qu'un simple rollback d'image.

⚠️ Ne publie jamais le port 9001 directement sur internet sans TLS devant. Les identifiants de connexion et les tokens de session transiteraient en clair, un vrai souci sur un réseau non maîtrisé comme un Wi-Fi public.

## Penpot vs Figma : ce que tu gagnes, ce que tu perds

Le vrai compromis se joue sur quelques points concrets.

Ce que tu gagnes avec Penpot Docker : la propriété totale de tes fichiers, aucune dépendance à la santé financière d'une boîte tierce, un format SVG ouvert que n'importe quel outil peut relire dans vingt ans, et une facture qui se limite au serveur que tu fais déjà tourner pour le reste de ton homelab ou de ton infra pro.

Ce que tu perds, pour être honnête : l'écosystème de plugins Figma, construit depuis une décennie par une communauté massive, n'a pas d'équivalent en taille côté Penpot. Les performances sur des fichiers énormes avec des milliers de calques restent en retrait face à l'optimisation poussée de Figma. Et si ton équipe de design travaille déjà avec des designers externes habitués à Figma, le changement d'outil a un coût de formation réel, même si l'interface de Penpot Docker reste volontairement proche de celle qu'ils connaissent déjà.

Penpot propose aussi une version cloud hébergée directement par Kaleidos, avec une offre gratuite et des paliers payants pour les équipes qui ne veulent pas gérer l'infrastructure elles-mêmes. Mais si tu lis cet article, c'est probablement que cette option-là ne t'intéresse pas vraiment : l'intérêt de Penpot Docker, c'est justement de sortir du calcul coût-par-utilisateur et de remettre la main sur l'hébergement.

## Conclusion

Penpot Docker ne remplace pas Figma à l'identique, fonction pour fonction. Il remplace la dépendance. Tu montes la stack avec un seul fichier compose, tu branches ton propre domaine, tu importes tes fichiers `.fig` existants, et tu gardes la maîtrise de l'endroit où vivent tes maquettes.

Si ton équipe utilise déjà Docker pour le reste de son infra, l'effort d'ajouter Penpot Docker à côté est minime comparé à ce que tu reprends en échange. Lance la stack sur un environnement de test, importe un vieux fichier Figma, et juge par toi-même si la bascule vaut le coup pour ton usage.
