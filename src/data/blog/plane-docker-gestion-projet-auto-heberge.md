---
title: "Plane Docker : un Jira auto-hébergé pour piloter tes projets"
description: "Plane Docker : installe cette alternative open source à Jira et Linear, gère tes projets, cycles et modules sans payer d'abonnement mensuel."
pubDatetime: "2026-12-20T11:00:57+01:00"
modDatetime: "2026-12-19T08:00:00.000Z"
author: Brandon Visca
tags:
  - auto-hebergement
  - docker
  - dashboard
  - wiki
  - intermediaire
featured: false
draft: false
focusKeyword: plane docker
faqs:
  - question: "Plane Docker consomme combien de RAM en usage réel ?"
    answer: "Compte 4 Go de RAM au minimum pour l'édition Community, et 8 Go recommandés dès que plusieurs équipes travaillent dessus en même temps, selon la documentation officielle du projet."
  - question: "Peut-on migrer ses tickets Jira ou Linear vers Plane ?"
    answer: "Plane propose des imports pour certains outils, mais la bascule reste manuelle sur beaucoup de champs personnalisés : prévois un test sur un projet pilote avant de migrer toute une équipe dessus."
  - question: "Faut-il une base de données externe pour faire tourner Plane Docker ?"
    answer: "Non pour démarrer. Le script d'installation officiel embarque PostgreSQL et Redis directement dans le docker-compose.yaml généré, sans aucune configuration externe obligatoire au départ."
---
> 💡 **TL;DR**
> - Plane Docker est un gestionnaire de projet open source (AGPL-3.0) avec work items, cycles, modules et vues multiples, pensé comme alternative à Jira et Linear
> - Le script officiel `setup.sh` télécharge un `docker-compose.yaml` complet avec PostgreSQL et Redis intégrés, installable en quelques minutes
> - Édition Community gratuite et illimitée en self-hosted, édition commerciale en option pour qui veut une installation gérée avec licence

## Plane Docker : un Jira auto-hébergé sans l'abonnement mensuel

Jira, c'est la référence depuis quinze ans, mais c'est aussi devenu lourd, cher dès qu'on dépasse quelques comptes, et franchement pas agréable à utiliser au quotidien. Linear a corrigé l'ergonomie, mais reste un SaaS fermé où tes tickets vivent chez quelqu'un d'autre. Entre les deux, **Plane Docker** propose un compromis sérieux : une interface moderne, des fonctionnalités de suivi de projet complètes, et tout ça chez toi.

Chez moi, j'ai testé Plane Docker sur une petite VM du homelab pour remplacer un vieux tableau Trello qui traînait depuis trop longtemps. Résultat : une install propre en une vingtaine de minutes, et un outil qui tient largement la comparaison avec ce que proposent les gros éditeurs SaaS. Ce guide couvre l'installation, la configuration, la sécurisation, et une comparaison honnête avec Jira et Linear.

## Table des matières

## Plane docker, c'est quoi exactement

Plane est un logiciel de gestion de projet open source développé par l'organisation **makeplane**, publié sous licence **AGPL-3.0**. Le code est public sur GitHub, le projet rassemble plus de 60 000 étoiles, et rien n'empêche de tout faire tourner sur ton propre serveur sans jamais toucher à l'offre cloud payante.

Côté fonctionnalités, Plane couvre ce qu'on attend d'un outil de suivi de projet sérieux :

- **Work items** : l'équivalent des tickets ou issues, avec éditeur de texte riche, pièces jointes et sous-tâches
- **Cycles** : des sprints à durée fixe avec suivi de vélocité et graphiques de burndown
- **Modules** : pour découper un projet complexe en sous-ensembles cohérents, utile dès que plusieurs équipes se croisent sur le même produit
- **Vues multiples** : Board façon Kanban, Spreadsheet, Liste et Gantt, basculables sur le même jeu de données
- **Pages** : une sorte de wiki intégré pour la documentation de projet, transformable en tâches directement
- **Analytics** : des tableaux de bord en temps réel sur l'avancement, pratiques pour un point d'équipe hebdomadaire

La différence entre la version gratuite et les offres payantes se joue sur des fonctions avancées : formulaires d'intake par email, suivi du temps poussé, automatisations de workflow complexes, et quelques fonctions IA côté cloud. Pour un usage perso ou une petite équipe, l'édition Community couvre largement le besoin, sans palier artificiel sur le nombre de projets ou de tickets.

## Installer Plane Docker avec Docker Compose

Avant de te lancer, vérifie que ta machine tient la route. L'éditeur recommande **2 cœurs CPU** et **4 Go de RAM** au minimum, **8 Go** conseillés dès qu'une vraie équipe s'en sert au quotidien. Docker Compose doit être installé en version récente.

Si Docker n'est pas encore présent sur ta machine, le script officiel s'en charge :

```bash
curl -fsSL https://get.docker.com | sh -
```

Crée ensuite un dossier dédié et télécharge le script d'installation de Plane Docker :

```bash
mkdir plane-selfhost
cd plane-selfhost
curl -fsSL -o setup.sh https://github.com/makeplane/plane/releases/latest/download/setup.sh
chmod +x setup.sh
./setup.sh
```

Le script ouvre un menu interactif. Choisis `1` pour **Install** : il télécharge les fichiers de configuration dans un sous-dossier `plane-app`, avec un `docker-compose.yaml` et un fichier `plane.env`. Une fois le téléchargement terminé, saisis `8` pour quitter le menu sans démarrer les conteneurs tout de suite, histoire d'ajuster la config avant le premier lancement.

À ce stade, l'arborescence ressemble à ceci :

```
plane-selfhost/
├── setup.sh
└── plane-app/
    ├── docker-compose.yaml
    └── plane.env
```

Les volumes de données (`pgdata`, `redisdata`, `uploads`) sont créés automatiquement au premier démarrage, pas besoin de les préparer à la main.

## Configurer et sécuriser ton instance Plane Docker

Avant de démarrer, ouvre `plane-app/plane.env` et ajuste au minimum ces variables :

```bash
LISTEN_HTTP_PORT=80
LISTEN_HTTPS_PORT=443
WEB_URL=http://IP_DU_SERVEUR:8080
CORS_ALLOWED_ORIGINS=http://IP_DU_SERVEUR:8080
```

`WEB_URL` doit correspondre exactement à l'adresse par laquelle tu accèdes à Plane Docker. Une valeur mal alignée avec `CORS_ALLOWED_ORIGINS` casse silencieusement certaines requêtes côté frontend, typiquement l'upload de fichiers ou les notifications qui n'arrivent jamais.

Relance ensuite le script pour démarrer les services :

```bash
./setup.sh
```

Saisis `2` pour **Start**. Les images se téléchargent, puis PostgreSQL, Redis et les services Plane démarrent dans l'ordre. Ouvre ensuite `http://IP_DU_SERVEUR:8080` dans un navigateur et crée ton premier compte administrateur.

⚠️ Une fois ton instance Plane Docker en ligne, quelques réflexes avant de l'exposer sur internet :

- Passe par un reverse proxy avec TLS plutôt que d'ouvrir les ports HTTP bruts vers l'extérieur.
- Désactive l'inscription publique si ton instance n'a pas vocation à accueillir n'importe qui, et crée les comptes toi-même.
- Si l'accès reste interne au réseau, bloque les ports au firewall en plus de l'authentification applicative :

```bash
sudo ufw deny 8080/tcp
sudo ufw allow from 192.168.1.0/24 to any port 8080
```

✅ Si tu gères déjà plusieurs conteneurs à la main sur ce serveur, [Dockge](/dockge-docker-gestionnaire-stacks-compose/) simplifie nettement l'édition et la mise à jour de ce genre de stack Compose, sans ressortir le SSH à chaque modification du `docker-compose.yaml` de Plane. Et pour suivre ce qui se passe sous le capot pendant les premiers tests, [Dozzle](/dozzle-docker-visionneuse-logs-web/) donne une vue en direct sur les logs de tous les conteneurs Plane, bien plus confortable qu'un `docker logs -f` répété sur chaque service.

## Plane vs Jira vs Linear : ce qui change vraiment

La question qui revient dès que je montre mon instance : "c'est vraiment comparable à Jira ou Linear ?" Oui sur le fond, avec des nuances importantes selon ce que tu cherches.

| Critère | Plane Docker | Jira | Linear |
|---|---|---|---|
| Coût | Gratuit, auto-hébergé | Payant par utilisateur au-delà d'un petit seuil | Payant, SaaS uniquement |
| Contrôle des données | Total, chez toi | Chez Atlassian | Chez Linear |
| Vues disponibles | Board, Spreadsheet, Liste, Gantt | Board, backlog, roadmap | Board, cycles |
| Maintenance | À ta charge | Aucune | Aucune |
| Courbe d'apprentissage | Modérée | Élevée, beaucoup d'options | Faible, interface épurée |
| Auto-hébergement | Natif, gratuit | Réservé aux offres Data Center coûteuses | Impossible |

Mon avis après usage réel : Linear reste plus fluide et plus rapide au quotidien, c'est un détail d'ergonomie qu'on sent dès les premières minutes. Jira, lui, encaisse mieux des processus très complexes avec des dizaines d'équipes, mais au prix d'une interface qui a pris de l'âge et d'une facture qui grimpe vite. Pour une petite équipe ou un usage perso qui veut du Kanban, des cycles et un Gantt sans dépendre d'un SaaS, Plane Docker couvre largement le besoin, gratuitement.

Si ton équipe gère aussi du code en parallèle du suivi de projet, [GitLab CE](/gitlab-ce-docker-forge-cicd-complete/) complète bien Plane Docker : les work items d'un côté, les dépôts et les pipelines CI/CD de l'autre, chacun dans son outil dédié plutôt qu'un seul logiciel qui tente de tout faire moyennement bien. Et si ta priorité est surtout une liste de tâches perso sans la couche gestion de projet d'équipe, [Vikunja](/vikunja-docker-gestionnaire-taches/) reste plus léger à faire tourner sur un petit serveur.

## Sauvegardes, mises à jour et dépannage

Sauvegarde ton instance régulièrement : le menu du script `./setup.sh` propose une option **Backup Data** qui archive la base PostgreSQL et les fichiers uploadés en un seul geste. Programme-la en tâche cron hebdomadaire, et copie l'archive générée hors de la machine qui héberge Plane Docker. Une base de tickets perdue fait toujours plus mal qu'on ne l'imagine au moment de la planifier.

Pour mettre à jour, le script propose directement l'option **Upgrade** dans son menu interactif : il tire les nouvelles images et relance les conteneurs sans toucher aux volumes de données. Avant une mise à jour majeure, vérifie quand même les notes de version du projet sur GitHub : certaines migrations de base de données se font automatiquement au démarrage, d'autres demandent une étape manuelle.

Côté dépannage, trois situations reviennent souvent :

**L'upload de fichiers échoue silencieusement.** Vérifie que `WEB_URL` et `CORS_ALLOWED_ORIGINS` pointent vers la même adresse, au caractère près, protocole compris. Un mélange HTTP/HTTPS entre les deux variables casse les requêtes sans message d'erreur clair côté interface.

**Le conteneur web redémarre en boucle juste après l'installation.** Dans la grande majorité des cas, PostgreSQL n'a pas fini son initialisation. Regarde les logs du service de base de données avant ceux de l'application, le souci vient presque toujours de là.

**L'interface reste accessible uniquement en local.** Si tu accèdes à Plane Docker depuis une autre machine du réseau et que ça ne répond pas, vérifie d'abord que le port configuré dans `LISTEN_HTTP_PORT` correspond à celui ouvert au firewall, puis seulement ensuite la configuration du reverse proxy si tu en utilises un.

## Conclusion

Plane Docker fait le pari qu'on peut avoir un outil de gestion de projet moderne sans sacrifier le contrôle de ses données ni payer un abonnement par utilisateur. L'édition Community reste gratuite, sans palier artificiel sur le nombre de projets ou de work items, et le script d'installation officiel évite le calvaire de configurer PostgreSQL et Redis à la main.

Ce n'est pas aussi poli que Linear sur certains détails d'interface, et Jira garde l'avantage sur des process très complexes à l'échelle d'une grosse boîte. Mais pour une petite équipe, un projet perso ou un homelab qui veut sortir son suivi de tâches d'un silo propriétaire, l'installation d'une soirée se rentabilise vite. Le reste, c'est juste une image Docker, un fichier `plane.env` bien rempli, et un port à ouvrir correctement.
