---
title: "Reactive Resume Docker : ton CV en ligne, versionné et sans tracker"
description: "Reactive Resume Docker : installe ton créateur de CV open source, sans tracker, avec export PDF illimité et sauvegarde versionnée sur ton serveur."
pubDatetime: "2026-12-17T11:02:21+01:00"
modDatetime: "2026-12-16T08:00:00.000Z"
author: Brandon
tags:
  - auto-hebergement
  - docker
  - guide
  - sauvegarde
  - intermediaire
featured: false
draft: false
focusKeyword: reactive resume docker
faqs:
  - question: "Reactive Resume Docker, ça consomme combien de ressources sur un petit serveur ?"
    answer: "C'est une appli Node.js plus une base Postgres, rien de lourd. Un petit VPS ou un Raspberry Pi 4 suffit largement pour un usage perso, même avec plusieurs comptes."
  - question: "Que se passe-t-il si je perds ou change AUTH_SECRET après la mise en prod ?"
    answer: "Tout le monde est déconnecté, et les secrets 2FA ainsi que les jetons API deviennent illisibles. Note-le dans ton gestionnaire de mots de passe dès la génération, ne le régénère jamais sans raison."
  - question: "Peut-on migrer ses CV depuis rxresu.me (la version cloud) vers une instance Reactive Resume Docker ?"
    answer: "Oui, via l'export JSON de ton CV sur la version cloud puis l'import sur ton instance auto-hébergée. Les champs, sections et mises en page sont conservés."
---
> 💡 **TL;DR**
> - Reactive Resume est un créateur de CV open source (licence MIT) signé Amruth Pillai : zéro tracker, zéro pub, zéro abonnement.
> - Reactive Resume Docker s'installe avec un simple Docker Compose : l'appli plus une base Postgres, trois variables d'environnement obligatoires, et un volume pour les fichiers.
> - Tu gardes tes CV, tes lettres de motivation et le suivi de tes candidatures chez toi, versionnés, sauvegardables, sans dépendre d'un service tiers qui peut fermer demain.

## Reactive Resume : le créateur de CV qui ne vend pas tes données

Tu as déjà rempli un CV sur un site qui te demande ta carte bancaire au moment d'exporter le PDF ? Moi oui, et ça m'a suffisamment énervé pour chercher une alternative. Spoiler : elle existe, elle est open source, et elle tourne très bien en Docker chez toi.

Reactive Resume est un créateur de CV et de lettres de motivation développé par Amruth Pillai, publié sous licence MIT sur GitHub. Le projet affiche plus de 46 000 étoiles, ce qui n'est pas rien pour un outil aussi spécifique. Pas de compte premium, pas de fonctionnalité verrouillée derrière un paywall, pas de watermark sur le PDF. Tu peux t'en servir gratuitement sur la version hébergée officielle à rxresu.me, ou prendre le contrôle complet en le déployant toi-même avec Reactive Resume Docker.

La vraie question c'est : pourquoi s'embêter à l'auto-héberger si la version cloud est déjà gratuite ? Bonne question, on y répond juste après.

## Table des matières

## Pourquoi auto-héberger Reactive Resume plutôt que la version cloud

La version cloud officielle est honnête : pas de tracking publicitaire, code ouvert, rien à cacher. Mais ça reste un service tiers. Tes données personnelles (adresse, numéro de téléphone, historique professionnel complet) transitent et reposent sur une infrastructure que tu ne contrôles pas. Si le service change de politique, ferme, ou se fait racheter, tu dépends de leur bonne volonté pour récupérer tes données.

Chez moi, la logique est simple : tout ce qui touche à mon identité réelle, j'essaie de le garder sur mon infra. C'est la même philosophie qui m'a poussé vers [Paperless-ngx pour mes documents administratifs](/paperless-ngx-docker-guide-auto-hebergement/) plutôt que de tout scanner vers un cloud. Un CV, c'est ton nom, ton adresse, parfois ta date de naissance, ton parcours complet. Autant que ça reste chez toi.

Il y a aussi un argument plus terre-à-terre : avec ta propre instance, tu n'as aucune limite de CV créés, aucune limite d'export PDF, et tu peux brancher ton propre fournisseur d'IA si tu veux une relecture automatisée, sans dépendre des quotas partagés d'un service gratuit qui doit bien financer ses serveurs quelque part.

⚠️ Ceci dit, s'auto-héberger implique une responsabilité : c'est toi qui gères les sauvegardes, les mises à jour de sécurité et la disponibilité. Si tu cherches juste à faire un CV vite fait une fois dans l'année, la version cloud suffit amplement.

## Reactive Resume vs Novoresume et les autres créateurs de CV

Novoresume revient souvent dans les recherches de créateurs de CV, et pour cause : interface léchée, modèles premium soignés. Mais c'est une application propriétaire avec abonnement pour débloquer l'export illimité et les modèles avancés. Le code n'est pas ouvert, tu ne peux pas l'auto-héberger, et tes données vivent sur leur infrastructure sans alternative.

Reactive Resume joue dans une autre catégorie :

- **Licence** : MIT (Reactive Resume) contre propriétaire fermée (Novoresume)
- **Auto-hébergement** : possible et documenté pour Reactive Resume, inexistant pour Novoresume
- **Export PDF** : illimité des deux côtés sur Reactive Resume, souvent limité en gratuit chez les concurrents SaaS
- **Suivi de candidatures** : intégré nativement dans Reactive Resume, une fonctionnalité qu'on ne trouve pas toujours ailleurs
- **Vie privée** : zéro tracker chez Reactive Resume, modèle publicitaire ou analytics côté concurrents cloud classiques

Bon, on va pas se mentir : si tu veux des designs hyper léchés façon agence de pub, les outils SaaS premium ont parfois une longueur d'avance esthétique. Mais pour un CV propre, personnalisable, qui t'appartient vraiment, Reactive Resume gagne largement la comparaison.

## Installer Reactive Resume Docker avec Docker Compose

Passons au concret. L'image officielle est publiée sous deux noms : `amruthpillai/reactive-resume` sur Docker Hub, ou `ghcr.io/reactive-resume/reactive-resume` sur le registre GitHub. Les deux pointent vers le même projet.

Avant de lancer quoi que ce soit, tu as besoin de Docker et Docker Compose installés sur ta machine. Si tu débutes complètement avec les conteneurs, j'ai écrit un guide sur les [bases de Docker pour auto-héberger tes premiers services](/docker-debutant-services-auto-heberger/) qui couvre l'essentiel avant d'aller plus loin ici.

Crée un dossier dédié, puis un fichier `.env` et un fichier `compose.yml` à côté.

```bash
mkdir -p /opt/reactive-resume && cd /opt/reactive-resume
```

Dans le `.env`, trois variables sont strictement obligatoires :

```bash
APP_URL=https://cv.tondomaine.com
POSTGRES_PASSWORD=change_moi_ce_mot_de_passe
DATABASE_URL=postgresql://postgres:change_moi_ce_mot_de_passe@postgres:5432/postgres
AUTH_SECRET=remplace_par_le_resultat_de_openssl
```

Génère `AUTH_SECRET` toi-même, ne laisse jamais une valeur par défaut :

```bash
openssl rand -hex 32
```

Note bien : le mot de passe utilisé dans `POSTGRES_PASSWORD` doit être exactement le même que celui encodé dans `DATABASE_URL`, et l'hôte dans `DATABASE_URL` doit être le nom du service Docker (`postgres`), jamais `localhost`. C'est l'erreur classique qui fait planter le démarrage.

Le `compose.yml` complet :

```yaml
services:
  postgres:
    image: postgres:18
    container_name: reactive-resume-db
    restart: unless-stopped
    environment:
      - POSTGRES_PASSWORD=${POSTGRES_PASSWORD}
    volumes:
      - reactive_resume_db:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 5s
      timeout: 5s
      retries: 10

  reactive-resume:
    image: amruthpillai/reactive-resume:latest
    container_name: reactive-resume
    restart: unless-stopped
    ports:
      - "3000:3000"
    env_file:
      - .env
    volumes:
      - reactive_resume_data:/app/data
    depends_on:
      postgres:
        condition: service_healthy

volumes:
  reactive_resume_db:
  reactive_resume_data:
```

Lance la stack :

```bash
docker compose up -d --wait --wait-timeout 180
```

Le flag `--wait` attend que les deux conteneurs soient réellement prêts avant de te rendre la main, pratique pour des scripts de déploiement ou pour éviter d'accéder à l'interface trop tôt. Ouvre ensuite l'adresse définie dans `APP_URL`, crée ton compte admin, et tu es connecté immédiatement, sans étape de validation supplémentaire.

✅ Pour gérer cette stack (et les autres) depuis une interface web plutôt qu'en ligne de commande, [Dockge permet d'éditer et relancer tes fichiers Compose](/dockge-docker-gestionnaire-stacks-compose/) sans rouvrir un terminal SSH à chaque fois.

## Variables d'environnement : secrets, stockage et SMTP

Pour une instance Reactive Resume Docker minimale, les trois variables obligatoires suffisent pour démarrer. Mais quelques optionnelles changent vraiment l'expérience.

**`ENCRYPTION_SECRET`** chiffre les clés IA et de recherche web que tes utilisateurs enregistrent dans leur profil. Sans elle, impossible de sauvegarder une clé personnelle d'API. Génère-la avec la même commande `openssl rand -hex 32`, et choisis une valeur différente de `AUTH_SECRET`.

**Le stockage des fichiers** se fait par défaut en local sur le volume `/app/data`, ce qui suffit pour un usage personnel. Si tu veux stocker les photos de profil et pièces jointes sur un bucket S3 (ou compatible comme MinIO), ajoute `S3_ACCESS_KEY_ID`, `S3_SECRET_ACCESS_KEY`, `S3_BUCKET`, et éventuellement `S3_ENDPOINT` si tu n'utilises pas AWS. Les deux backends cohabitent mal : changer de méthode ne déplace pas les fichiers déjà existants.

**SMTP** reste optionnel mais je te le conseille fortement. Sans `SMTP_HOST`, `SMTP_USER`, `SMTP_PASS` et `SMTP_FROM` tous renseignés, la réinitialisation de mot de passe et la vérification d'e-mail ne fonctionnent tout simplement pas. Si un utilisateur oublie son mot de passe sans SMTP configuré, il est bloqué, point final.

**`TRUSTED_PROXIES`** mérite une mention si tu mets un reverse proxy devant l'instance (ce que je recommande, voir section suivante). Sans cette variable, le serveur ne sait pas distinguer les vrais visiteurs derrière le proxy, et tout le monde partage les mêmes limites de débit pour les connexions ou les mots de passe de CV publics. Renseigne l'adresse exacte de ton proxy, jamais une plage ouverte comme `0.0.0.0/0`.

## Reverse proxy, HTTPS et premier lancement

Exposer le port 3000 de ton instance Reactive Resume Docker directement sur internet n'est pas une bonne idée. J'ai déjà un reverse proxy Caddy devant mes services, et le bloc à ajouter est minimal :

```text
cv.tondomaine.com {
    reverse_proxy reactive-resume:3000
}
```

Caddy gère le certificat Let's Encrypt automatiquement. Le point qui plante le plus de monde : `APP_URL` dans ton `.env` doit correspondre exactement à l'adresse tapée dans le navigateur, protocole compris. Si tu mets `https://cv.tondomaine.com` dans `APP_URL` mais que ton proxy sert encore du HTTP en interne sans transmettre les bons en-têtes, les redirections de connexion échouent en boucle.

Une fois l'instance en ligne, vérifie sa santé à tout moment avec :

```bash
curl -s https://cv.tondomaine.com/api/health
```

Une réponse `200` veut dire que l'appli, la base et le stockage répondent correctement. Un `503` signale un souci, généralement la base de données qui n'a pas fini de démarrer ou un chemin de stockage inaccessible en écriture.

💡 Si tu gères plusieurs comptes ou que plusieurs personnes utilisent ton instance (famille, petite équipe), pense au flag `FLAG_DISABLE_SIGNUPS` une fois tout le monde inscrit, pour fermer les créations de compte publiques sans toucher au reste de la configuration.

## Sauvegarde, mise à jour et dépannage

Une instance Reactive Resume Docker repose sur deux choses à sauvegarder : la base Postgres et le volume de fichiers. Oublie l'une des deux et tu perds soit les CV eux-mêmes, soit les photos et pièces jointes associées.

```bash
docker exec reactive-resume-db pg_dump -U postgres postgres > reactive_resume_backup.sql
```

Pense aussi à conserver une copie de ton fichier `.env`. Si tu restaures une sauvegarde sur une nouvelle instance sans les mêmes `AUTH_SECRET` et `ENCRYPTION_SECRET`, tous les comptes sont déconnectés et les secrets 2FA deviennent illisibles. Pour automatiser tout ça proprement plutôt que de lancer la commande à la main, j'utilise un conteneur de sauvegarde planifiée branché sur le volume Postgres, un peu comme je le fais pour mes autres stacks auto-hébergées.

Pour la mise à jour, rien d'exotique :

```bash
docker compose pull reactive-resume
docker compose up -d reactive-resume
```

Fais toujours une sauvegarde juste avant, surtout en passant d'une version majeure à une autre : le projet a connu une réécriture importante entre les versions, et un saut de plusieurs versions d'un coup peut nécessiter une migration de schéma qui se passe mieux en partant d'un backup récent.

Si un conteneur refuse de démarrer ou boucle en erreur, les logs sont ton premier réflexe :

```bash
docker compose logs -f reactive-resume
```

⚠️ Les causes les plus courantes : un mot de passe différent entre `POSTGRES_PASSWORD` et `DATABASE_URL`, un `AUTH_SECRET` trop court (il doit faire au moins 32 caractères en production), ou un dossier de données monté sans les bons droits d'écriture pour l'utilisateur du conteneur. Pour suivre plusieurs stacks à la fois sans multiplier les `docker compose logs` dans dix terminaux différents, [Dozzle affiche les logs de tous tes conteneurs en temps réel dans une interface web](/dozzle-docker-visionneuse-logs-web/), ça fait gagner un temps fou en dépannage.

## Conclusion

Reactive Resume Docker coche toutes les cases que je cherche dans un outil auto-hébergé : open source réel sous licence MIT, pas de tracker planqué, installation qui tient dans un seul fichier Compose, et des options avancées (S3, SMTP, IA, OAuth) qui ne sont jamais obligatoires pour démarrer. Trois variables d'environnement, une base Postgres, un volume, et tu as un créateur de CV complet qui t'appartient entièrement.

Face à Novoresume et consorts, la différence n'est pas que cosmétique : c'est la question de savoir qui héberge tes données personnelles et qui décide si le service continue d'exister demain. Avec ta propre instance, cette décision reste la tienne.

Si cette logique d'auto-hébergement te parle, elle s'applique à bien plus que ton CV. J'ai la même approche pour organiser mes tâches avec [Vikunja en remplacement de Todoist](/vikunja-docker-gestionnaire-taches/), histoire de garder la main sur un maximum de services du quotidien. Installe Reactive Resume ce week-end, importe ton ancien CV, et tu ne chercheras plus jamais un créateur de CV en ligne qui te réclame ta carte bancaire pour télécharger un PDF.
