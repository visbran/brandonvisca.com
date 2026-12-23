---
title: "Semaphore UI Docker : tes playbooks Ansible pilotés depuis une interface web"
description: "Semaphore UI en Docker permet de piloter tes playbooks Ansible depuis un navigateur, sans l'usine à gaz d'AWX. Installation et configuration pas à pas."
pubDatetime: "2026-12-23T11:06:39+01:00"
modDatetime: "2026-12-23T08:00:00.000Z"
author: Brandon
tags:
  - sysadmin
  - docker
  - automation
  - intermediaire
featured: false
draft: false
focusKeyword: semaphore ui
faqs:
  - question: "Semaphore UI nécessite-t-il une licence payante pour fonctionner ?"
    answer: "Non, la version Community est open source sous licence MIT et couvre l'essentiel : projets, inventaires, templates de tâches et planification. La licence Pro ajoute du RBAC avancé et du support."
  - question: "Semaphore UI peut-il remplacer AWX ou Ansible Tower ?"
    answer: "Dans beaucoup de homelabs et petites infras oui. Semaphore UI est bien plus léger à héberger, mais AWX reste plus complet pour des environnements Red Hat très normés."
  - question: "Où sont stockés mes playbooks et l'historique des exécutions dans Semaphore UI ?"
    answer: "Les playbooks viennent d'un dépôt Git que Semaphore clone à chaque exécution, et l'historique des tâches vit dans ta base de données SQLite, MySQL ou PostgreSQL : pense à la sauvegarder."
---
> 💡 **TL;DR**
> - Semaphore UI est une interface web open source (MIT) pour piloter Ansible, Terraform, OpenTofu et des scripts depuis un navigateur, sans agent à installer sur les cibles
> - Tu le déploies en 5 minutes avec Docker, tu connectes un dépôt Git contenant tes playbooks, et tu lances tes tâches en cliquant au lieu de taper des commandes SSH
> - Gratuit dans sa version Community, alternative beaucoup plus légère à AWX pour un homelab ou une petite infra

## Semaphore UI : l'interface web qui manquait à Ansible

Tu as franchi le cap. Tes playbooks Ansible tournent, ton inventaire est propre, tu as même des rôles bien rangés dans des dossiers. Et pourtant, à chaque déploiement, tu ouvres un terminal, tu tapes `ansible-playbook -i inventory.ini deploy.yml`, tu croises les doigts, tu scrolles les logs à la main.

Ça marche. Mais ce n'est pas ce que tu donnerais à un collègue qui ne connaît pas la CLI. Et c'est là que **Semaphore UI** entre en jeu : une interface web qui transforme tes playbooks en boutons cliquables, avec historique, planification et droits d'accès par projet.

Chez moi, c'est devenu le point d'entrée unique pour tout ce qui touche à l'automatisation du homelab. Plus besoin de SSH dans la machine de contrôle pour lancer un déploiement, je passe par le navigateur, depuis mon téléphone s'il le faut.

## Table des matières

## Semaphore UI c'est quoi exactement

Semaphore UI est un projet open source maintenu par la communauté sous licence MIT, disponible sur GitHub sous l'organisation `semaphoreui`. C'est un binaire Go unique (ou une image Docker) qui expose une interface web et une API au-dessus de tes outils d'automatisation : Ansible en premier lieu, mais aussi Terraform, OpenTofu, Terragrunt, Bash et PowerShell.

Le principe est simple : tu décris un **projet**, tu lui attaches un **dépôt Git** (celui qui contient tes playbooks), un **inventaire**, et des **templates de tâches**. Chaque template correspond à un playbook précis, avec ses propres variables, son propre inventaire cible, et ses propres droits d'exécution. Ensuite tu cliques sur « Run », et Semaphore clone le dépôt, exécute la tâche, et garde la sortie complète en historique.

Pas d'agent à installer sur les machines cibles. Semaphore UI reste fidèle au principe agentless d'Ansible : la connexion se fait en SSH depuis le conteneur Semaphore vers tes serveurs, exactement comme tu le ferais en CLI.

La version Community est gratuite et couvre déjà énormément : projets illimités, inventaires, planification cron, notifications d'échec, intégration Git. Une version Pro payante existe, avec du contrôle d'accès plus fin et du support, mais pour un homelab ou une petite équipe, la Community suffit largement.

## Installer Semaphore UI avec Docker

Le plus rapide pour tester, c'est une seule commande avec SQLite :

```bash
docker run -d --name semaphore \
  -p 3000:3000 \
  -e SEMAPHORE_DB_DIALECT=sqlite \
  -e SEMAPHORE_ADMIN=admin \
  -e SEMAPHORE_ADMIN_PASSWORD=changeme \
  -e SEMAPHORE_ADMIN_NAME=Admin \
  -e SEMAPHORE_ADMIN_EMAIL=admin@localhost \
  semaphoreui/semaphore:latest
```

Pratique pour tâter le terrain, mais SQLite n'est pas fait pour durer si tu as plusieurs utilisateurs ou beaucoup d'historique. En production homelab, je préfère un `docker-compose.yml` avec PostgreSQL :

```yaml
services:
  postgres:
    image: postgres:14
    restart: unless-stopped
    environment:
      POSTGRES_USER: semaphore
      POSTGRES_PASSWORD: change_moi_db
      POSTGRES_DB: semaphore
    volumes:
      - semaphore-postgres:/var/lib/postgresql/data

  semaphore:
    image: semaphoreui/semaphore:latest
    restart: unless-stopped
    ports:
      - "3000:3000"
    environment:
      SEMAPHORE_DB_DIALECT: postgres
      SEMAPHORE_DB_HOST: postgres
      SEMAPHORE_DB_PORT: 5432
      SEMAPHORE_DB_USER: semaphore
      SEMAPHORE_DB_PASS: change_moi_db
      SEMAPHORE_DB: semaphore
      SEMAPHORE_ADMIN: admin
      SEMAPHORE_ADMIN_NAME: Admin
      SEMAPHORE_ADMIN_EMAIL: admin@localhost
      SEMAPHORE_ADMIN_PASSWORD: change_moi_admin
      SEMAPHORE_ACCESS_KEY_ENCRYPTION: "<clé_base64>"
      TZ: Europe/Paris
    depends_on:
      - postgres

volumes:
  semaphore-postgres:
```

La variable `SEMAPHORE_ACCESS_KEY_ENCRYPTION` chiffre les clés SSH et secrets stockés par Semaphore. Génère-la avec :

```bash
head -c32 /dev/urandom | base64
```

Lance le tout :

```bash
docker compose up -d
```

Et rends-toi sur `http://ton-ip:3000`. Connecte-toi avec les identifiants admin définis dans le compose. Si tu exposes ça au-delà de ton LAN, passe par un reverse proxy en HTTPS : j'ai déjà un article sur [nftables Docker pour verrouiller tes ports exposés](/nftables-docker-pare-feu-linux/) si tu veux filtrer l'accès en amont.

## Premiers pas : projet, dépôt et inventaire

Une fois connecté, Semaphore te demande de créer un **projet**. C'est le conteneur logique pour tout ce qui suit : un projet = une infra, ou un ensemble de services cohérents.

Dans ce projet, tu configures trois briques :

- **Key Store** : la ou les clés SSH que Semaphore utilisera pour se connecter à tes machines cibles. Génère une paire dédiée, n'utilise jamais ta clé personnelle.
- **Repository** : l'URL de ton dépôt Git contenant les playbooks (GitHub, Gitea, Forgejo, peu importe). Semaphore le clone à chaque exécution, donc tout changement poussé sur la branche est pris en compte immédiatement.
- **Inventory** : soit tu colles un inventaire statique directement dans l'interface, soit tu pointes vers un fichier `inventory.ini` présent dans ton dépôt.

⚠️ Un piège classique : si ton dépôt est privé, Semaphore a besoin d'une clé de déploiement en lecture seule, séparée de la clé SSH vers tes serveurs. Mélange les deux et tu te retrouves à donner un accès trop large à un simple credential de clonage Git.

## Créer ton premier template de tâche

Le template est l'unité de travail dans Semaphore UI. Il associe :

- un playbook précis (`deploy.yml`, `update-docker.yml`, peu importe le nom)
- l'inventaire à cibler
- la clé SSH à utiliser
- des variables supplémentaires (surcharge de `vars`, tags Ansible à exécuter, mode `--check` pour un dry-run)

Imagine que tu veuilles exposer le playbook Docker de ton article sur l'installation d'Ansible en homelab. Tu crées un template « Déploiement stack Docker », tu le pointes vers `playbooks/install-docker.yml`, tu choisis le groupe `homelab` dans ton inventaire, et tu sauvegardes.

À partir de là, lancer ce playbook, c'est un clic. Et surtout : chaque exécution est journalisée, avec la sortie complète, l'heure, l'utilisateur qui a lancé la tâche, et le statut (succès, échec, en cours). Fini le `script | tee log.txt` artisanal.

✅ Tu peux aussi planifier un template avec une syntaxe cron, directement dans l'interface. Pratique pour un playbook de mise à jour de paquets qui tourne toutes les nuits, sans toucher à la crontab du serveur de contrôle.

Si tu veux garder un œil sur l'état de tes stacks après chaque déploiement automatisé, pense à brancher [Gatus pour une page de statut en YAML](/gatus-docker-page-statut-health-check/) : tu sais en un coup d'œil si ton dernier run Semaphore a cassé un service.

## Semaphore UI vs AWX : l'alternative plus légère

AWX (la version open source d'Ansible Tower) fait le même métier : interface web, inventaires, planification, RBAC. C'est aussi la référence historique citée dès qu'on cherche une alternative graphique à la CLI Ansible.

Mais AWX vient avec son lot de contraintes : déploiement via Kubernetes ou Docker Compose multi-conteneurs (base de données, Redis, task runner, web), consommation RAM nettement plus élevée, et une complexité d'installation qui décourage pas mal de monde en homelab.

| Critère | Semaphore UI | AWX |
|---|---|---|
| Installation | Un seul conteneur + DB | Plusieurs conteneurs, stack plus lourde |
| RAM au repos | Légère | Nettement plus gourmande |
| Outils pris en charge | Ansible, Terraform, OpenTofu, Bash, PowerShell | Principalement Ansible |
| Licence | MIT, Community gratuite + Pro payante | Open source (GPL), projet upstream de Red Hat |
| Public cible | Homelab, petites équipes, multi-outils | Grandes infras, écosystème Red Hat déjà en place |

Si ton infra tient sur quelques VMs et conteneurs, Semaphore UI te donne 90 % du confort d'AWX pour une fraction de la charge d'exploitation. Si tu es déjà dans un environnement Red Hat avec Satellite et consorts, AWX reste plus cohérent avec le reste de la stack.

## Sécuriser l'accès à Semaphore UI

Semaphore UI détient des clés SSH vers tout ton parc. Autant dire que si quelqu'un met la main sur ton instance, il a potentiellement les clés de tout le homelab. Quelques réflexes à prendre dès l'installation :

- Change le mot de passe admin généré à l'installation, et crée des comptes nominatifs pour chaque utilisateur plutôt que de partager un compte unique.
- Ne mets jamais Semaphore directement sur le port 3000 exposé à internet. Passe par un reverse proxy avec authentification en amont, ou limite l'accès via VPN. Si tu as déjà du Tailscale ou WireGuard en place, c'est l'occasion de ne rendre Semaphore joignable que depuis ton tunnel.
- Sauvegarde régulièrement ta base de données (PostgreSQL ou MySQL) et la variable `SEMAPHORE_ACCESS_KEY_ENCRYPTION`. Sans cette clé, impossible de déchiffrer les secrets stockés, même si tu restaures la base.
- Surveille les accès réseau avec [nftables en conteneur](/nftables-docker-pare-feu-linux/) si Semaphore tourne sur une machine qui héberge aussi d'autres services exposés.
- Pour l'accès distant aux machines cibles en dépannage manuel, [Termix te donne un terminal SSH complet dans le navigateur](/termix-docker-terminal-ssh-web/), en complément de Semaphore qui gère plutôt l'exécution automatisée que l'exploration interactive.

## Astuces et pièges courants

**Le clonage Git échoue en boucle** : vérifie que la clé de déploiement a bien les droits sur la bonne branche, et que l'URL utilise le protocole SSH (`git@...`) si tu utilises une clé privée plutôt qu'un token HTTPS.

**Les tâches restent bloquées en « Running »** : ça arrive si le conteneur Semaphore redémarre pendant une exécution. Un simple `docker restart semaphore` nettoie généralement l'état, mais vérifie aussi que tu n'as pas un playbook qui attend une confirmation interactive, ce qu'Ansible en mode non-interactif ne gère pas bien.

**Terraform et OpenTofu dans le même projet qu'Ansible** : Semaphore gère ça très bien, tu crées juste des templates de type différent dans le même projet. Utile si tu provisionnes des VMs avec Terraform puis que tu les configures avec Ansible, le tout déclenché depuis la même interface.

**Monitoring de la stack elle-même** : Semaphore n'a pas de dashboard de métriques intégré poussé. Si tu veux suivre la charge CPU/RAM du conteneur sur la durée, un [Grafana + Prometheus en Docker](/grafana-prometheus-docker-monitoring-pro/) à côté complète bien le tableau, surtout si Semaphore pilote des dizaines de tâches planifiées chaque nuit.

**Variables sensibles** : ne mets jamais de mot de passe en clair dans un template. Semaphore propose un **Key Store** pour les secrets et un système de variables d'environnement par template, à privilégier systématiquement face à une variable en dur dans le playbook.

## Conclusion

Semaphore UI ne remplace pas Ansible, il l'habille. Tes playbooks restent les mêmes, ton inventaire reste le même, mais tu gagnes une couche de confort : exécution en un clic, historique consultable, planification, et des droits d'accès pour que toute l'équipe (ou toute la famille de machines virtuelles de ton homelab) ne passe plus par un seul terminal partagé.

L'installation Docker prend dix minutes, la configuration du premier projet un peu plus si tu pars de zéro. Mais une fois en place, c'est le genre d'outil qui change la façon dont tu perçois tes propres automatisations : moins une collection de scripts à mémoriser, plus un vrai panneau de contrôle pour ton infra.

Si tu hésites encore entre Semaphore UI et AWX pour ton homelab, pars sur Semaphore. Tu pourras toujours migrer plus tard si tes besoins explosent, mais pour 95 % des setups personnels, c'est largement suffisant.
