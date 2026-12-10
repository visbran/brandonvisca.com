---
title: "Orca ADE : l'IDE open source qui fait tourner Claude Code et Codex en parallèle"
description: Orca ADE fait tourner Claude Code, Codex et Cursor en parallèle dans des worktrees Git isolés. Installation macOS, workflow et limites à connaître.
pubDatetime: "2026-12-10T11:01:14+01:00"
modDatetime: "2026-12-09T08:00:00.000Z"
author: Brandon
tags:
  - macos
  - developpement
  - git
  - terminal
  - homebrew
  - intermediaire
featured: false
draft: false
focusKeyword: orca ade
faqs:
  - question: "Orca ADE remplace-t-il mon IDE habituel comme VS Code ou Cursor ?"
    answer: "Pas vraiment. Orca orchestre des agents CLI et leurs worktrees, mais tu gardes ton éditeur pour relire le diff final. Certains s'en servent en complément, pas en remplacement."
  - question: "Orca ADE envoie-t-il mon code vers un serveur distant de Stably AI ?"
    answer: "Non, le code et les commandes restent sur ta machine ou sur ton hôte distant si tu utilises le mode SSH. Tu utilises tes propres abonnements Claude Code ou Codex, pas une API de Stably AI."
  - question: "Que se passe-t-il si deux agents modifient le même fichier en parallèle ?"
    answer: "Rien de cassé : chaque agent travaille dans son propre worktree et sa propre branche. Les conflits n'apparaissent qu'au moment du merge, comme avec deux développeurs humains sur deux branches."
---
> 💡 **TL;DR**
> - Orca ADE est une app open source (MIT) de Stably AI qui fait tourner plusieurs agents de code CLI en parallèle, chacun dans son propre worktree Git
> - Tu lances le même prompt sur Claude Code, Codex et Cursor en même temps, tu compares les résultats, tu merges le meilleur
> - Gratuit, macOS/Windows/Linux, installable en binaire depuis orca.dev/download ou via `brew install --cask stablyai/orca/orca`

## Le problème quand tu fais tourner plusieurs agents à la fois

Tu as commencé avec un seul agent dans un terminal. Puis deux. Puis tu t'es retrouvé avec quatre onglets tmux, chacun avec un Claude Code ou un Codex en train de bosser sur une branche différente, et toi qui jongles entre les fenêtres pour savoir lequel attend une validation. Ça marche, mais c'est artisanal. Tu gères les worktrees Git à la main, tu renommes tes branches `feature-x-v2-vraiment-cette-fois`, et dès qu'un agent casse un fichier partagé, c'est la chasse au coupable.

Orca ADE part de ce constat précis. Ce n'est pas un éditeur de code de plus. C'est ce que son créateur appelle un ADE, un agent development environment : une app pensée pour un humain qui supervise une flotte d'agents plutôt que pour un humain qui tape du code avec une complétion IA à côté. La différence est subtile sur le papier, elle change tout une fois que tu as cinq sessions actives en même temps.

## Table des matières

## Orca ADE : qu'est-ce que c'est exactement

Orca ADE est développé par **Stably AI**, une boîte passée par Y Combinator. L'app est **open source sous licence MIT**, disponible sur macOS, Windows et Linux, avec des apps compagnon iOS et Android pour suivre tes sessions depuis ton téléphone. Le dépôt officiel est sur [github.com/stablyai/orca](https://github.com/stablyai/orca), le site de référence est [orca.dev](https://orca.dev/).

Le principe : tu ne payes rien pour l'app elle-même. Orca ne vend ni modèle, ni hébergement, ni abonnement. Tu branches tes propres accès à Claude Code, Codex CLI, Cursor, Gemini CLI, GitHub Copilot, OpenCode, Amp, Goose, Cline, Continue, Kiro et une bonne trentaine d'autres agents CLI, et Orca se contente d'orchestrer tout ça. Le modèle économique, c'est l'offre entreprise : revue de sécurité, auto-hébergement, accompagnement de déploiement. Pour un usage perso ou en petite équipe, tu n'as rien à sortir de ta carte.

Ce qui distingue Orca d'un simple multiplexeur de terminal, c'est la couche d'orchestration : tâches, dispatches vers plusieurs agents, portes de décision avant un merge, et un agent coordinateur qui peut répartir le travail. Tu peux aussi piloter des hôtes distants en SSH si tes agents tournent sur une machine de dev plutôt que sur ton Mac.

## Installation sur macOS : binaire ou Homebrew

Installer Orca ADE prend deux chemins, aussi simples l'un que l'autre.

**Téléchargement direct** : va sur la page [download du site officiel](https://orca.dev/), prends le `.dmg` Apple Silicon ou Intel selon ta machine, glisse l'app dans Applications.

**Homebrew**, si tu préfères tout gérer en ligne de commande, comme pour la plupart des [outils macOS que j'installe en premier](/10-outils-low-tech-macos-guide-complet/) :

```bash
brew install --cask stablyai/orca/orca
```

⚠️ Attention au nom complet. Le cask `orca` tout court, dans le tap principal de Homebrew, correspond à un tout autre logiciel et il est désactivé depuis le 1er septembre 2026 pour échec de vérification Gatekeeper. Si tu tapes juste `brew install --cask orca`, tu n'auras ni l'un ni l'autre qui fonctionne. Utilise toujours le tap complet `stablyai/orca/orca`.

Pour les mises à jour :

```bash
brew upgrade --cask stablyai/orca/orca
```

Une version candidate existe aussi (`stablyai/orca/orca@rc`), mais elle est incompatible avec la version stable : il faut désinstaller l'une avant d'installer l'autre. Sur Arch Linux, le paquet AUR `stably-orca-bin` fait le travail, ou `stably-orca-git` si tu veux compiler depuis les sources.

Au premier lancement, macOS va te demander des autorisations d'accessibilité et de contrôle d'autres apps, puisque Orca pilote des terminaux et parfois un navigateur. Autorise-le, sinon la moitié des fonctionnalités restent grisées.

## Les worktrees Git : le cœur du système

Si tu ne connais pas encore les worktrees Git, c'est le concept qui rend tout le reste possible. Un worktree, c'est un second dossier de travail lié au même dépôt, avec sa propre branche checkout, sans dupliquer l'historique complet. Tu peux avoir `repo/`, `repo-worktrees/feature-auth-claude/` et `repo-worktrees/feature-auth-codex/` qui partagent le même `.git`, mais avec des fichiers sur le disque totalement indépendants.

Orca ADE automatise exactement ça. Quand tu lances un prompt sur plusieurs agents, l'app crée un worktree par agent :

```bash
orca worktree create
```

Agent A (Claude Code) travaille sur `feature-auth-claude` dans son propre dossier, Agent B (Codex) travaille sur `feature-auth-codex` dans le sien. Aucun des deux ne voit les fichiers de l'autre pendant qu'il tourne. Pas de conflit en cours de route, pas de fichier écrasé par erreur parce qu'un agent a décidé de reformater un module que l'autre était en train de modifier.

✅ L'avantage concret : tu peux comparer deux implémentations de la même fonctionnalité côte à côte, sans jamais avoir eu à gérer un stash ou un commit temporaire pour basculer de contexte.

## Faire tourner plusieurs agents en parallèle : le workflow concret

Dans la pratique, une session type ressemble à ça. Tu ouvres Orca, tu rédiges ta demande, par exemple « ajoute un rate limiter sur l'endpoint de login ». Tu choisis les agents que tu veux tester : Claude Code et Codex, disons. Orca crée deux worktrees, lance les deux agents en parallèle, et tu regardes les deux terminaux avancer côte à côte dans l'interface.

Quand les deux ont fini, tu as deux diffs. Tu lis le premier, tu lis le second, tu vois lequel a géré proprement les cas limites (requêtes concurrentes, en-têtes manquants) et lequel a pris un raccourci discutable. Tu choisis le meilleur, et Orca pousse une pull request à partir de ce worktree, exactement comme si un collègue humain avait ouvert une branche. Le changement arrive en revue, pas directement sur `main`.

C'est là que Orca ADE se distingue d'un simple « lance deux terminaux ». La revue systématique par pull request force une discipline que beaucoup de setups artisanaux d'agents n'ont pas : rien ne part en prod sans être passé par une étape de validation humaine, même quand c'est une IA qui a écrit le code.

Si tu fais tourner quatre ou cinq worktrees en même temps sur ton Mac, la gestion des fenêtres devient vite un sujet. C'est typiquement le genre de situation où un tiling window manager comme [AeroSpace](/aerospace-macos-tiling-sans-sip/) change la donne : chaque worktree dans sa propre colonne, visible d'un coup d'œil, sans avoir à alt-tab entre dix fenêtres empilées.

## Orca ADE face aux autres outils de l'écosystème agents

Orca ADE ne couvre pas tout. Il orchestre des agents et gère leurs worktrees, mais il ne te dit pas, depuis ta barre de menu, qu'une session attend une validation pendant que tu es sur un autre bureau virtuel. Pour ça, des apps plus petites et focalisées existent, comme le panneau [Boring notch](/boring-notch-macbook-dynamic-island/) qui récupère la notch de ton MacBook pour afficher des informations contextuelles, un terrain où des outils dédiés au suivi d'agents de code se sont installés.

De la même façon, quand un agent termine une tâche et t'ouvre un lien vers une pull request ou une doc, le navigateur qui s'ouvre n'est pas toujours celui que tu voulais. Si ça te gêne, [Velja](/velja-macos-choisir-navigateur/) te laisse choisir le navigateur cible selon le lien, pratique quand tu sépares ton navigateur perso de celui réservé au travail.

Orca ADE reste la pièce centrale : l'orchestration, les worktrees, la revue par pull request. Les autres outils de ta barre de menu complètent la vue d'ensemble sans jamais remplacer ce rôle.

## Limites et points de vigilance

Quelques frictions à connaître avant de te lancer à fond :

- **Consommation de ressources** : faire tourner quatre ou cinq agents CLI en parallèle, chacun avec son propre processus et parfois son propre navigateur piloté, ça sollicite le CPU et la RAM. Sur un Mac avec peu de mémoire, mieux vaut limiter à deux ou trois agents simultanés.
- **Dépendance à tes propres abonnements** : Orca ADE ne fournit aucun accès à un modèle. Si ton abonnement Claude Code ou Codex a atteint sa limite d'usage, l'agent correspondant s'arrête, et ce n'est pas un problème d'Orca.
- **Nommage des agents en évolution rapide** : la liste des agents CLI supportés change vite, nouveaux venus ajoutés, anciens abandonnés. Vérifie la documentation à jour avant de miser sur un agent précis pour un usage pro.
- **Courbe d'apprentissage sur les worktrees** : si tu n'as jamais touché aux worktrees Git, les premières sessions demandent un peu d'adaptation, surtout pour comprendre où chaque agent a réellement écrit ses fichiers sur le disque.
- **Mode entreprise opaque sur le prix** : l'offre self-hosted et SOC 2 passe par un contact commercial, sans grille tarifaire publique. Pour un usage perso ou une petite équipe, ça n'a aucune importance.

⚠️ Un point à ne pas négliger : donner à plusieurs agents un accès en écriture et en exécution de commandes sur ta machine mérite la même vigilance que pour un seul agent. Les permissions demandées (écrire un fichier, lancer un script, pousser une branche) restent à valider au cas par cas, worktree par worktree.

## Conclusion

Orca ADE répond à un problème précis : la gestion artisanale de plusieurs agents de code tournant en parallèle devient vite ingérable à la main. En automatisant la création de worktrees, en forçant une revue par pull request, et en restant gratuit et open source, l'app enlève la friction sans ajouter une couche d'abonnement de plus sur tes outils déjà payants.

Si tu es du genre à lancer un seul agent et à attendre patiemment qu'il finisse, tu n'as pas besoin de ça aujourd'hui. Mais dès que tu te retrouves avec plusieurs sessions simultanées et plusieurs terminaux à surveiller, Orca ADE vaut largement les cinq minutes d'installation. Commence petit, deux agents sur une tâche simple, et juge par toi-même si le gain de temps justifie d'en faire ton point d'entrée quotidien.
