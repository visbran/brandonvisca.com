---
title: "Herdr : piloter tes agents de code dans des terminaux persistants (macOS, Windows, Linux)"
description: Herdr fait tourner Claude Code et Codex dans des terminaux persistants, sur macOS, Windows et Linux. Installation, usage et limites réelles testées.
pubDatetime: "2026-12-08T11:00:14+01:00"
modDatetime: "2026-12-07T08:00:00.000Z"
author: Brandon
tags:
  - macos
  - developpement
  - terminal
  - ssh
  - tailscale
  - intermediaire
featured: false
draft: false
focusKeyword: herdr
faqs:
  - question: "Herdr fonctionne-t-il encore si je ferme mon Mac ou que je perds le Wi-Fi ?"
    answer: "Oui. Les agents tournent dans herdr-core, un serveur local indépendant de la fenêtre. Fermer le capot ou couper le réseau ne stoppe pas une session déjà lancée."
  - question: "Que devient une session si je redémarre la machine ?"
    answer: "herdr-core s'arrête avec le système. Au redémarrage, la disposition des panneaux revient dans le bon dossier, mais l'agent qui tournait dedans n'est pas relancé automatiquement."
  - question: "Herdr est-il payant ?"
    answer: "Non, l'app, herdr-core et le TUI sont open source sous licence Apache 2.0. Installation via brew install herdr ou un script curl, sans compte ni palier payant."
---
> 💡 **TL;DR**
> - Herdr fait tourner tes agents de code (Claude Code, Codex...) dans des terminaux persistants, via un petit serveur local appelé herdr-core
> - Ferme le capot, mets à jour l'app, redémarre ton Wi-Fi : les sessions continuent de tourner en arrière-plan
> - Gratuit et open source (Apache 2.0), app native macOS/Windows/Linux ou TUI terminal, installation via `brew install herdr` ou un script curl, pilotage multi-machines par SSH

## Herdr : enfin un terminal qui ne meurt pas quand tu fermes ton Mac

Tu lances Claude Code sur une grosse refacto, tu fermes ton MacBook pour aller déjeuner, et tu reviens à session coupée. Le terminal a disparu avec le reste de ta fenêtre, l'agent s'est arrêté en plein milieu d'un `npm test`, et tu dois tout relancer en réexpliquant le contexte depuis le début. Si tu bosses avec des agents de code au quotidien, cette friction, tu la connais par cœur.

Herdr part de ce constat tout simple : un agent IA qui tourne dans un terminal classique est aussi fragile que la fenêtre qui l'héberge. Ferme la fenêtre, l'agent meurt. Perds le réseau, l'agent meurt. L'outil, développé par l'organisation `herdrdev` et publié sous licence Apache 2.0, propose un modèle différent : les terminaux ne vivent plus dans l'app, ils vivent dans un petit serveur local, `herdr-core`. L'app devient juste une fenêtre qui s'y connecte.

## Table des matières

## Qu'est-ce que Herdr, concrètement

Herdr se décline en deux formes qui partagent le même moteur.

La première, c'est **Herdr TUI**, un programme terminal pur, un seul binaire pour macOS, Linux et Windows. C'est la version d'origine du projet : pas d'interface graphique, tu restes dans ton terminal habituel, mais les sessions deviennent persistantes.

La seconde, c'est l'**app Herdr**, une application de bureau native construite avec GPUI, disponible sur macOS en Apple Silicon, Linux (x86_64 et arm64) et Windows (x86_64). Il existe aussi des apps mobiles iPhone, iPad et Android pour superviser tes sessions depuis ton téléphone. Les deux versions se branchent sur `herdr-core`, le serveur qui fait tourner réellement les panneaux et les agents.

Le vrai intérêt, c'est que `herdr-core` ne dépend pas de l'app. Tu peux fermer la fenêtre, mettre à jour le binaire, ou carrément faire planter l'interface : les terminaux continuent de tourner en arrière-plan, exactement comme un `screen` ou un `tmux` resterait actif après la fermeture de ton émulateur de terminal. La différence, c'est que Herdr sait en plus ce qui tourne dedans : un agent qui attend une validation n'a pas le même statut qu'un shell qui fait juste tourner un `npm run dev`.

Pour suivre ce statut, Herdr s'appuie sur un protocole qu'il a proposé lui-même, OSC 7501. Les agents compatibles (Claude Code et Codex sont cités en exemple sur le site officiel) l'utilisent pour signaler s'ils travaillent, s'ils attendent une réponse, ou s'ils ont fini. N'importe quel programme qui tourne dans un terminal fonctionne dans Herdr, mais seuls ceux qui parlent OSC 7501 remontent ce niveau de détail.

## Installer Herdr sur macOS, Windows et Linux

Sur macOS, deux chemins possibles. Si tu as déjà Homebrew installé (sinon, c'est la première chose à mettre en place sur un Mac neuf, avant même de penser à chercher des [outils macOS gratuits](/10-outils-low-tech-macos-guide-complet/) à ajouter par-dessus) :

```bash
brew install herdr
```

Cette formule installe la version 0.9.5 au moment où j'écris ces lignes. Tu peux aussi télécharger directement le DMG de l'app depuis le site officiel, ou lancer le script d'installation du TUI :

```bash
curl -fsSL https://herdr.dev/install.sh | sh
```

Sur Windows, l'équivalent passe par PowerShell :

```powershell
irm https://herdr.dev/install.ps1 | iex
```

Sur Linux, le même script curl fonctionne, aussi bien sur x86_64 que sur arm64. Une fois installé, tu lances `herdr`, et le serveur `herdr-core` démarre en tâche de fond. À partir de là, chaque nouveau panneau que tu ouvres devient une session persistante, pas juste un onglet de plus.

⚠️ Petite précision qui compte : l'app desktop ne supporte que macOS Apple Silicon. Si tu es encore sur un Mac Intel, c'est Herdr TUI ou rien.

## Les terminaux persistants : le vrai changement d'habitude

C'est le cœur de l'outil, donc autant être précis sur ce qu'il fait vraiment et sur ce qu'il ne fait pas.

Ce qui survit : tu ouvres un panneau, tu lances Claude Code dedans, tu fermes l'app Herdr ou tu la quittes carrément, tu reviens une heure plus tard, tu rouvres l'app, ton panneau est là, avec l'historique complet et l'agent qui a continué de tourner pendant ton absence. Pareil si l'app crash ou si tu la mets à jour. `herdr-core` tourne indépendamment, donc rien de tout ça ne touche à tes sessions.

Ce qui ne survit pas : un redémarrage complet de la machine, ou l'arrêt du serveur `herdr-core` lui-même. Dans ce cas, au prochain lancement, Herdr retrouve bien la disposition de tes panneaux, dans le bon dossier, mais il ne relance pas l'agent qui tournait dedans. Tu récupères un shell vide à la bonne adresse, pas la conversation en cours. Si ton homelab tourne en continu et que tu ne redémarres jamais la machine qui héberge tes sessions, ce détail ne te touchera presque jamais. Si tu bosses sur un laptop que tu éteins le soir, c'est différent : prévois de clôturer proprement tes sessions actives avant d'arrêter la machine.

Côté organisation visuelle, Herdr te laisse composer des dispositions de panneaux à la manière d'un gestionnaire de fenêtres en tuiling, un peu comme [AeroSpace découpe ton écran en tiles façon i3](/aerospace-macos-tiling-sans-sip/) mais appliqué cette fois à l'intérieur même du terminal. Les dispositions, les raccourcis clavier (dans un esprit pas si loin de ce que propose [KeyClu depuis que CheatSheet est mort](/cheatsheet-macos-raccourcis-clavier/) pour retrouver les siens) et les thèmes sont des fichiers texte dans `~/.config/herdr-app`, modifiables en demandant à un agent de les ajuster en langage naturel.

## Suivre et piloter plusieurs agents à la fois

Ce qui m'a vraiment convaincu, c'est l'usage multi-sessions. Chez moi, j'ai en permanence deux ou trois agents qui tournent : un sur un script d'automatisation, un autre sur une doc à rédiger, parfois un troisième qui corrige un bug signalé la veille. Sans outil dédié, je perds le fil de qui attend quoi.

Avec le statut OSC 7501, chaque panneau Herdr affiche en un coup d'œil si l'agent travaille, s'il attend une validation, ou s'il a terminé. Pas besoin d'un panneau séparé dans la notch comme le fait un outil tel que [Vibe Island et son équivalent open source dans la Dynamic Island](/boring-notch-macbook-dynamic-island/) : l'info est directement dans la liste des panneaux de Herdr. Un clic te ramène au bon endroit.

La fonctionnalité qui sort vraiment du lot, c'est le pilotage multi-machines. Tu ajoutes un serveur, une VM ou une sandbox cloud via SSH, et tu gères ces sessions distantes depuis ton app locale, y compris depuis ton téléphone. Compatible aussi avec Tailscale, pratique si ta flotte de machines est déjà sur ce réseau privé. Dernier détail amusant : un agent peut en piloter un autre avec les commandes `hc run` et `hc send`, pour lui envoyer une instruction et récupérer son rapport. Bon, on va pas se mentir, ça reste un usage de niche, mais ça ouvre la porte à des chaînes d'agents qui se coordonnent sans intervention humaine entre chaque étape.

## Herdr face aux alternatives

`tmux` et `screen` font déjà de la persistance de session depuis des décennies, et honnêtement, si ton seul besoin c'est de garder un shell vivant après une déconnexion SSH, ils suffisent très bien. Ce qu'ils ne savent pas faire, c'est comprendre ce qui tourne dans le panneau. Un agent qui attend une réponse ressemble à un shell qui ne fait rien : pas de distinction visuelle, pas de statut.

Les apps de supervision comme Vibe Island (payante, 19,99 dollars) ou son équivalent open source se contentent d'observer les sessions depuis l'extérieur, dans la notch du Mac. Elles ne remplacent pas ton terminal, elles le surveillent. Herdr fait les deux à la fois : c'est ton terminal et son système de supervision en même temps, au prix de devoir migrer tes habitudes vers un nouvel outil plutôt que de superposer un simple observateur à ton setup existant.

Warp, avec son mode agent, va dans une direction proche côté intégration agent-terminal, mais reste un émulateur de terminal classique sans serveur persistant derrière : ferme l'app, la session suit le sort de n'importe quel terminal Mac standard.

La vraie question c'est de savoir si tu veux changer de terminal pour gagner la persistance, ou garder ton terminal actuel et ajouter un simple observateur par-dessus. Les deux approches sont valables, ça dépend juste de combien tu es attaché à ton setup actuel.

## Les limites et points de vigilance

Herdr reste un projet jeune, en version 0.9.5 au moment de l'écriture, donc avant le cap symbolique du 1.0. Quelques points à avoir en tête avant de tout migrer dessus :

- **Pas de reprise automatique après reboot** : déjà mentionné plus haut, mais ça vaut le rappel, un redémarrage de la machine casse les sessions d'agents, même si la disposition des panneaux revient
- **App desktop limitée à Apple Silicon sur macOS** : les Mac Intel passent par le TUI uniquement
- **Galerie de mods communautaire** : les dispositions et thèmes partagés sont des fichiers de configuration modifiables par un agent en langage naturel, donc vérifie ce qu'un mod tiers contient avant de l'installer, comme pour n'importe quel script trouvé sur internet
- **Dépendance à `herdr-core`** : si le serveur local plante ou n'est pas lancé au démarrage de la machine, l'app n'a plus rien à afficher, donc pense à le configurer en service qui démarre automatiquement si tu veux une disponibilité proche du continu

✅ Pour autant, rien de bloquant dans un usage quotidien sur une machine qui reste allumée. C'est surtout le laptop qu'on éteint chaque soir qui demande un peu d'organisation en plus.

## Conclusion

Herdr ne réinvente pas le terminal, il répare un vrai problème : la fragilité des sessions d'agents de code face à tout ce qui peut interrompre une fenêtre, un Wi-Fi, une mise à jour, une pause déjeuner. Gratuit, open source, multiplateforme, avec un vrai suivi de statut via OSC 7501 plutôt qu'un simple multiplexeur aveugle, l'outil coche les bonnes cases pour quiconque fait tourner plusieurs agents en parallèle.

Si tu utilises encore un bête `tmux` pour tes sessions d'agents, essaie Herdr sur une machine que tu n'éteins pas souvent. Spoiler : ça va marcher, et tu vas vite te demander comment tu faisais avant pour garder un œil sur trois agents en même temps.
