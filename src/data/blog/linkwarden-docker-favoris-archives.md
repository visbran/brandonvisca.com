---
title: "Linkwarden Docker : tes favoris archivés avant qu'ils disparaissent"
description: "Guide Linkwarden Docker : archive tes favoris en HTML et PDF avant qu'ils disparaissent, avec comparatif Karakeep et configuration Postgres."
pubDatetime: "2026-12-09T11:01:14+01:00"
modDatetime: "2026-12-08T08:00:00.000Z"
author: Brandon
tags:
  - auto-hebergement
  - base-de-donnees
  - reverse-proxy
  - sauvegarde
  - intermediaire
featured: false
draft: false
focusKeyword: linkwarden docker
faqs:
  - question: "Linkwarden fonctionne-t-il sans PostgreSQL ?"
    answer: "Non. Contrairement à Linkding qui tourne en SQLite, Linkwarden a besoin d'une base Postgres. La stack Docker officielle inclut le conteneur, donc ça ne change rien pour toi au quotidien."
  - question: "Quelle est la vraie différence entre Linkwarden et Karakeep ?"
    answer: "Linkwarden archive la page avec son propre moteur de rendu, Karakeep passe par un Chrome headless et ajoute du tagging par IA plus poussé. Les deux sont solides, le choix dépend de ta stack existante."
  - question: "Et si mon conteneur Meilisearch tombe en panne, je perds mes favoris ?"
    answer: "Non, tes liens et archives restent dans Postgres et sur le disque. Meilisearch ne sert qu'à la recherche instantanée, pas au stockage des données."
---
> 💡 **TL;DR**
> - Linkwarden Docker archive chaque page en HTML complet, pas juste l'URL : si le site meurt, ta copie reste chez toi
> - Stack Docker Compose à trois conteneurs (Linkwarden, Postgres, Meilisearch), opérationnelle en une dizaine de minutes
> - Open-source sous licence AGPLv3, gratuit en self-hosting, avec un comparatif honnête face à Karakeep

## Linkwarden Docker : l'archive qui survit à la disparition d'un lien

Tu mets un lien intéressant dans tes favoris Chrome. Six mois plus tard tu veux le rouvrir : 404, ou alors le domaine a été racheté par un site de paris sportifs. Ça t'est déjà arrivé, non ? Chez moi, ça arrivait bien trop souvent pour continuer à faire confiance à un simple marque-page qui ne stocke qu'une adresse.

La vraie question c'est : pourquoi garder juste une URL quand tu peux garder la page entière ? C'est exactement le pari de **Linkwarden**, un gestionnaire de favoris open-source qui range tes liens en collections et en conserve une copie archivée en HTML. Le site meurt, change de propriétaire ou passe derrière un paywall, ta copie reste lisible chez toi.

Dans ce guide, on déploie Linkwarden Docker avec sa stack complète, on configure l'import et l'organisation des favoris, et on compare honnêtement le projet à Karakeep, l'autre poids lourd open-source de l'archivage de liens.

## Table des matières

## Pourquoi archiver tes favoris plutôt que les laisser dans le navigateur

Le lien mort n'est pas une exception, c'est la norme à long terme. Des pages de documentation technique, des tutoriels, des articles de blog que tu as mis de côté finissent par disparaître : migration de CMS, fermeture de service, rachat de domaine. Spoiler : ça va arriver à une bonne partie de tes favoris si tu attends assez longtemps.

Les services de bookmarks grand public n'aident pas vraiment. Pocket, le lecteur différé de Mozilla, a fermé ses portes en 2025. Pinboard reste payant et avance au ralenti depuis des années. Chrome synchronise bien tes favoris, mais tu confies la liste à Google sans jamais avoir une vraie copie du contenu.

**Linkwarden Docker** répond à ces deux problèmes en même temps :

- Tu héberges toi-même le service, donc personne ne peut fermer l'outil à ta place
- Chaque favori sauvegardé déclenche une capture de la page, pas juste un enregistrement de l'URL
- Le projet est open-source sous licence AGPLv3, avec plusieurs milliers d'étoiles sur [GitHub](https://github.com/linkwarden/linkwarden), ce qui donne une bonne garantie de maintenance active

Bon, on va pas se mentir : ce n'est pas aussi léger qu'un simple gestionnaire de favoris façon Linkding. Linkwarden Docker embarque une vraie base de données et un moteur de recherche, ce qui en fait un service plus costaud mais aussi plus complet.

## Le docker-compose.yml : Linkwarden, Postgres et Meilisearch

La stack officielle de Linkwarden Docker repose sur trois conteneurs qui travaillent ensemble :

- **linkwarden**, l'application elle-même, qui gère l'interface, l'archivage et l'API
- **postgres**, la base relationnelle qui stocke les liens, collections, tags et utilisateurs
- **meilisearch**, le moteur de recherche instantanée qui indexe le contenu des pages archivées

Le projet fournit un `docker-compose.yml` et un `.env.sample` prêts à l'emploi sur son dépôt. Le plus simple est de les récupérer directement :

```bash
mkdir -p ~/linkwarden && cd ~/linkwarden
curl -o docker-compose.yml https://raw.githubusercontent.com/linkwarden/linkwarden/main/docker-compose.yml
curl -o .env https://raw.githubusercontent.com/linkwarden/linkwarden/main/.env.sample
nano .env
```

Dans ce `.env`, quatre variables sont à changer obligatoirement avant le premier démarrage :

```
NEXTAUTH_SECRET=change-moi-en-valeur-aleatoire-longue
NEXTAUTH_URL=http://localhost:3000/api/v1/auth
MEILI_MASTER_KEY=change-moi-aussi
POSTGRES_PASSWORD=change-moi-encore
```

⚠️ Les trois secrets doivent être différents les uns des autres. Si tu héberges Linkwarden Docker derrière un nom de domaine public, remplace `localhost:3000` par ton domaine réel dans `NEXTAUTH_URL`, par exemple `https://favoris.tondomaine.com/api/v1/auth`. NextAuth s'en sert pour valider les redirections d'authentification, une mauvaise valeur casse la connexion.

Pense aussi à épingler une version précise de l'image plutôt que `latest` pour la mise en production : vérifie les releases sur le dépôt GitHub avant de figer ton tag.

💡 Si gérer trois conteneurs à la main te semble fastidieux une fois que ta stack grandit, [Dockge te donne une interface web pour éditer et relancer tes fichiers Compose](/dockge-docker-gestionnaire-stacks-compose/) sans ressaisir une commande à chaque modification.

## Premier démarrage, compte admin et import de favoris

Une fois le `.env` rempli, lance la stack :

```bash
docker compose up -d
docker compose ps
```

Les trois conteneurs démarrent, et Postgres doit initialiser son schéma avant que l'interface réponde complètement. Laisse-lui une à deux minutes, puis ouvre `http://localhost:3000` (ou ton domaine si tu es passé par un reverse proxy).

Le tout premier compte que tu crées devient automatiquement administrateur de l'instance. Crée-le avant d'exposer Linkwarden Docker publiquement, histoire de ne pas laisser n'importe qui prendre les droits admin à ta place.

Pour récupérer tes favoris existants :

1. Exporte tes favoris Chrome, Firefox ou Safari au format Netscape HTML (le format standard, exporté depuis le gestionnaire de favoris du navigateur)
2. Dans Linkwarden, va dans Settings > Import, choisis le fichier HTML
3. Les tags présents dans le fichier source sont conservés, les liens sans tag arrivent simplement sans étiquette

L'extension de navigateur officielle, elle aussi open-source, ajoute un bouton pour envoyer la page en cours directement vers une collection. C'est le workflow le plus rapide au quotidien, plus pratique qu'un copier-coller d'URL dans l'interface web.

## Organiser ses liens : collections, tags et recherche

Linkwarden Docker structure tes favoris autour de **collections**, l'équivalent de dossiers, que tu peux partager en lecture ou en collaboration avec d'autres comptes. Chaque collection peut être publique si tu veux exposer une liste de ressources, ou strictement privée.

Au-dessus des collections, les **tags** filtrent tes liens transversalement. Linkwarden propose aussi un étiquetage assisté par IA, mais seulement si tu branches ta propre clé d'API (fournisseur externe ou modèle local type Ollama) dans les paramètres. Sans clé configurée, tu tagues simplement à la main, ce qui reste largement suffisant pour une collection personnelle de quelques centaines de liens.

Côté recherche, c'est Meilisearch qui fait le travail : recherche quasi instantanée sur les titres, descriptions et même le texte des pages archivées. Tu retrouves un article que tu avais sauvegardé il y a deux ans en tapant juste un bout de phrase dont tu te souviens vaguement.

Quelques fonctions annexes qui méritent d'être connues :

- **Mode lecture et surlignage** : tu peux lire l'archive directement dans Linkwarden et surligner des passages, sans repasser par le site d'origine
- **Flux RSS** : une collection peut générer un flux RSS, pratique pour suivre une veille sans ouvrir l'app
- **Synchronisation Floccus** : pour garder tes favoris de navigateur alignés avec ton instance self-hostée

✅ Pour une utilisation sérieuse à plusieurs, les collections partagées remplacent assez bien un wiki de liens d'équipe, sans la lourdeur d'un vrai wiki.

## Sécuriser l'accès et sauvegarder tes données

Ne laisse jamais le port 3000 ouvert directement sur internet. Modifie le mapping du conteneur `linkwarden` pour ne l'exposer qu'en local :

```bash
# dans docker-compose.yml, section ports du service linkwarden
127.0.0.1:3000:3000
```

Puis mets un reverse proxy HTTPS devant. Avec [Caddy](/caddy-docker-reverse-proxy-guide/) par exemple, le Caddyfile tient en trois lignes :

```caddyfile
favoris.tondomaine.com {
    reverse_proxy 127.0.0.1:3000
}
```

N'oublie pas de synchroniser `NEXTAUTH_URL` dans le `.env` avec ce même domaine public, sinon l'authentification refuse de valider les redirections et tu te retrouves bloqué à l'écran de connexion.

Si un des trois conteneurs refuse de démarrer après une modification du `.env`, [Dozzle te donne une vue en temps réel des logs de chaque conteneur](/dozzle-docker-visionneuse-logs-web/) sans taper dix commandes `docker compose logs` à la suite. C'est souvent Postgres qui boude si le mot de passe a changé après la première initialisation.

**Sauvegarde** : les données qui comptent vraiment sont dans le volume Postgres (les métadonnées, tags, comptes) et dans le volume de données de Linkwarden (les archives HTML téléchargées). Un dump régulier suffit :

```bash
docker compose exec postgres pg_dump -U postgres linkwarden > linkwarden-backup-$(date +%F).sql
```

Combine ce dump avec une copie du volume de données, et tu as une sauvegarde complète, restaurable sur un autre serveur en cas de besoin.

## Linkwarden vs Karakeep : lequel choisir pour ton homelab

**Karakeep** (ex-Hoarder) est l'autre grand nom de l'archivage de favoris auto-hébergé. Les deux projets sont open-source, actifs, et partagent une bonne partie de la même philosophie : collecter, taguer, archiver.

| Critère | Linkwarden | Karakeep |
|---|---|---|
| Stack Docker | Linkwarden + Postgres + Meilisearch | Web + Chrome headless + Meilisearch |
| Archivage de page | Moteur de rendu interne | Chrome headless (via monolith) |
| Vidéos | Non géré nativement | Archivage auto via yt-dlp |
| Tagging IA | Optionnel, clé API à fournir | Intégré, compatible Ollama en local |
| Collaboration | Collections partagées | Listes partagées |
| Apps mobiles | Web responsive | Apps iOS et Android natives |
| Import depuis | Netscape HTML | Chrome, Pocket, Linkwarden, Omnivore |
| Licence | AGPLv3 | Open-source |

**Quand choisir Linkwarden Docker** : tu veux une interface de collections proche d'un gestionnaire de documents, avec du partage fin et un historique du projet déjà bien installé.

**Quand choisir Karakeep** : tu veux des apps mobiles natives, de l'archivage vidéo automatique, et un tagging par IA local plus poussé dès l'installation.

Mon avis perso après avoir testé les deux chez moi : si tu n'as jamais touché à l'un ou l'autre, Linkwarden Docker reste le choix le plus simple à justifier auprès de quelqu'un d'autre, parce que ses collections ressemblent à quelque chose que tout le monde comprend déjà. Karakeep gagne clairement sur mobile et sur l'automatisation IA locale.

💡 À lire aussi : [Ghostfolio Docker : suivre ton patrimoine sans donner tes données](/ghostfolio-docker-suivi-portefeuille/), dans la même veine que cet article.

## Conclusion

Linkwarden Docker règle un problème que tu ne remarques que trop tard : le jour où le lien que tu avais mis de côté ne répond plus. Trois conteneurs, un `.env` à remplir, et tu as une archive qui t'appartient vraiment, pas juste une liste d'adresses qui espère que les sites visités resteront en ligne indéfiniment.

Si tu construis une stack d'auto-hébergement complète pour reprendre la main sur tes données, Linkwarden s'intègre naturellement à côté d'autres briques du même esprit : [Paperless-ngx pour numériser et indexer tes documents papier](/paperless-ngx-docker-guide-auto-hebergement/), et [FreshRSS pour suivre tes flux d'actualité sans algorithme](/freshrss-docker-lecteur-rss/). Trois services, une même logique : tes données, chez toi, archivées pour durer.

Installe la stack ce week-end, importe tes favoris oubliés, et active l'archivage automatique. Tu me remercieras le jour où un de tes liens préférés disparaîtra du web sans prévenir.
