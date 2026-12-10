---
title: "SketchyBar macOS : la barre des menus entièrement scriptable"
description: SketchyBar macOS remplace ta barre de menus par une interface scriptable en bash ou Lua, avec widgets, icônes et intégration yabai ou AeroSpace.
pubDatetime: "2026-11-29T11:01:24+01:00"
modDatetime: "2026-11-28T08:00:00.000Z"
author: Brandon
tags:
  - macos
  - menu-bar
  - terminal
  - homebrew
  - intermediaire
featured: false
draft: false
focusKeyword: sketchybar macos
faqs:
  - question: "SketchyBar macOS remplace-t-il complètement la barre native d'Apple ?"
    answer: "Oui, visuellement : SketchyBar se superpose à la barre système et tu peux masquer celle d'Apple. Les menus des apps restent gérés par macOS en arrière-plan."
  - question: "Faut-il savoir coder pour configurer SketchyBar macOS ?"
    answer: "Des bases en bash aident beaucoup, et un peu de Lua si tu passes par SbarLua. Partir d'une config communautaire sur GitHub réduit la courbe d'apprentissage."
  - question: "SketchyBar macOS fonctionne-t-il sans yabai ou AeroSpace ?"
    answer: "Oui, il tourne seul sans problème. Un tiling window manager ajoute juste des indicateurs d'espaces de travail en plus, ce n'est pas une dépendance obligatoire."
---
> 💡 **TL;DR**
> - SketchyBar macOS remplace ta barre des menus par une interface scriptable en bash ou en Lua via SbarLua
> - Open source sous licence GPL-3.0, développé par FelixKratz, installation en deux commandes avec Homebrew
> - Gratuit, pensé pour cohabiter avec un tiling window manager comme yabai ou AeroSpace, widgets et icônes personnalisables à volonté

## SketchyBar macOS : la barre des menus qui t'appartient

Tu regardes ta barre des menus depuis dix ans et elle fait toujours la même chose. Horloge, Wi-Fi, batterie, trois icônes d'apps tierces qui s'entassent. Chez moi, ce constat a duré un bon moment avant que je tombe sur SketchyBar macOS, et depuis je ne reviens pas en arrière.

SketchyBar n'est pas un réglage caché dans les Préférences Système. C'est un binaire qui tourne en arrière-plan et qui dessine sa propre barre, pixel par pixel, pilotée entièrement par des scripts que tu écris toi-même. Tu veux une icône qui change de couleur selon la charge CPU ? Un indicateur d'espace de travail synchronisé avec ton gestionnaire de fenêtres ? Un widget météo qui ne ressemble à rien d'autre sur le marché ? Tu l'écris, et SketchyBar macOS l'affiche.

La vraie question c'est de savoir si tu es prêt à mettre les mains dans du bash pour ça. Spoiler : ça va marcher, mais ça demande un peu plus d'investissement qu'un simple `brew install --cask`.

## Table des matières

## Qu'est-ce que SketchyBar macOS, concrètement

SketchyBar est développé par FelixKratz, publié en open source sous licence GPL-3.0 sur GitHub, où le dépôt dépasse les 12 700 étoiles. C'est un fork de spacebar, un projet plus ancien de cmacrae, lui-même inspiré par la barre d'état qui existait autrefois directement intégrée à yabai avant d'en être retirée.

Le principe tient en une phrase : SketchyBar dessine une barre à la place de celle de macOS, et chaque élément de cette barre (une icône, un texte, un graphique) est créé et mis à jour par une commande shell que tu lances toi-même, ou par un événement système auquel tu t'abonnes. Pas d'interface de configuration avec des cases à cocher. Pas de fichier JSON à remplir. Du shell, des scripts exécutables, et un fichier `sketchybarrc` qui orchestre le tout au démarrage.

Ce choix radical a un coût : il n'y a pas de mode graphique de secours. Mais il a aussi un avantage énorme, celui qui fait que des centaines de configs circulent sur GitHub : absolument rien n'est figé. Position, taille, police, couleurs, animations, comportement au clic, tout est à toi.

## Installation : Homebrew, tap et premiers pas

Avant de lancer quoi que ce soit, un prérequis système à vérifier : l'option « Displays have separate Spaces » doit rester activée dans Réglages Système, section Bureau et Dock. Elle l'est par défaut, mais si tu as bricolé tes réglages multi-écrans dans le passé, jette un œil.

SketchyBar macOS n'est pas dans le dépôt principal de Homebrew. Il faut d'abord ajouter le tap officiel de FelixKratz :

```bash
brew tap FelixKratz/formulae
brew install sketchybar
```

Une fois le binaire installé, tu as besoin d'une configuration de départ. Le paquet Homebrew embarque des exemples prêts à copier :

```bash
mkdir -p ~/.config/sketchybar/plugins
cp $(brew --prefix)/share/sketchybar/examples/sketchybarrc ~/.config/sketchybar/sketchybarrc
cp -r $(brew --prefix)/share/sketchybar/examples/plugins/ ~/.config/sketchybar/plugins/
chmod +x ~/.config/sketchybar/plugins/*.sh
```

La police par défaut utilisée par la config d'exemple est Hack Nerd Font, celle qui fournit les petites icônes vectorielles que tu vois dans les configs partagées en ligne. Sans elle, certains symboles s'afficheront comme des carrés vides :

```bash
brew install --cask font-hack-nerd-font
```

Pour démarrer SketchyBar automatiquement à chaque session :

```bash
brew services start sketchybar
```

Si tu préfères voir ce qui se passe en direct pendant que tu bricoles ta config, lance-le simplement dans un terminal avec `sketchybar`, sans le passer par `brew services`. Tu verras chaque erreur de syntaxe remonter en direct, ce qui change tout quand tu débogues un plugin fraîchement écrit.

Tu n'es pas obligé de passer par Homebrew. Le projet se compile aussi depuis les sources, après avoir installé les outils en ligne de commande Xcode :

```bash
xcode-select --install
git clone https://github.com/FelixKratz/SketchyBar.git
cd SketchyBar
make
```

Des cibles `make arm64` et `make x86` existent si tu veux forcer une architecture précise plutôt que le binaire universel.

## Configuration : bash, events et SbarLua en Lua

Le fichier `sketchybarrc` est le point d'entrée. C'est un script shell classique qui appelle la commande `sketchybar` avec des paramètres pour créer chaque item de la barre. Un exemple minimal pour afficher l'heure :

```bash
sketchybar --add item clock right \
           --set clock update_freq=10 \
                       script="echo \"$(date '+%d/%m %H:%M')\"" \
           --subscribe clock system_woke
```

Chaque item peut aussi réagir à des événements plutôt qu'à un minuteur. Le réseau qui change, le Mac qui se réveille, le volume qui bouge : tu t'abonnes à l'événement avec `--subscribe`, et ton script ne s'exécute que quand il se produit vraiment, ce qui évite de réveiller le CPU pour rien toutes les secondes.

Pour les configurations qui grossissent, écrire chaque item en bash devient vite répétitif. FelixKratz maintient en parallèle SbarLua, une API Lua officielle qui communique avec SketchyBar macOS via des messages Mach plutôt que par des appels `fork`/`exec` répétés. Concrètement, ta config devient un script Lua unique qui importe le module avec `local sbar = require("sketchybar")`, ce qui réduit la latence au démarrage sur les configs chargées en dizaines d'items. C'est l'approche que FelixKratz utilise lui-même dans ses propres dotfiles, et une bonne partie des configs communautaires récentes partagées sur le dépôt GitHub du projet suivent désormais ce chemin plutôt que le bash pur.

Les deux approches restent valides : bash pour démarrer vite et comprendre chaque ligne, Lua via SbarLua quand ta config dépasse la trentaine d'items et que tu sens le démarrage ralentir.

## Widgets, icônes et intégration avec yabai ou AeroSpace

Côté icônes, trois sources coexistent dans l'écosystème SketchyBar macOS : les glyphes Nerd Font installés plus haut, les SF Symbols natifs d'Apple accessibles directement en Homebrew, et une police communautaire d'icônes d'applications maintenue à part pour afficher le logo exact de chaque app plutôt qu'un symbole générique.

Les widgets les plus répandus dans les configs partagées : CPU et RAM via un script qui parse `top` ou `vm_stat`, batterie via `pmset`, réseau via les compteurs d'interface, et surtout un indicateur d'espaces de travail. C'est là que l'intégration avec un tiling window manager prend tout son sens. Si tu utilises [AeroSpace](/aerospace-macos-tiling-sans-sip/), le gestionnaire de fenêtres façon i3 qui ne demande pas de désactiver SIP, SketchyBar macOS peut afficher en direct quel espace est actif et basculer d'un clic sur l'icône correspondante. yabai propose la même mécanique via son propre système de requêtes. Dans les deux cas, SketchyBar reste un simple client qui interroge le gestionnaire de fenêtres et redessine ses icônes en fonction de la réponse.

Pour les setups multi-écrans, il est possible de lancer plusieurs instances de SketchyBar en parallèle, chacune avec sa propre config, via un lien symbolique vers le binaire sous un autre nom. Pratique si tu gères des résolutions et des positions d'écran externes avec un outil comme [BetterDisplay](/betterdisplay-macos-hidpi-ddc/) et que tu veux une barre différente sur chaque moniteur plutôt qu'un simple miroir.

⚠️ Une config SketchyBar qui déborde de widgets sans discipline finit par ressembler à l'ancienne barre des menus saturée que tu voulais justement quitter. Commence minimal, ajoute un item à la fois, et vérifie que chacun apporte vraiment une info que tu regardes.

## Performance et dépannage

SketchyBar macOS reste léger par défaut, mais une config mal pensée peut faire grimper la consommation CPU sans que tu comprennes pourquoi. Quelques réflexes qui font une vraie différence :

- Regrouper plusieurs appels à `sketchybar` en une seule invocation plutôt que d'en enchaîner dix à la suite au démarrage
- Préférer `updates=when_shown` pour les items qui ne sont visibles que dans certains contextes, plutôt que de les laisser tourner en permanence
- Augmenter `update_freq` sur les widgets qui n'ont pas besoin d'une précision à la seconde, comme la batterie
- Piloter par événements (`--subscribe`) plutôt que par minuteur chaque fois que c'est possible
- Depuis la version 2.9.0, utiliser les binaires `mach_helper` compilés à part pour les tâches sensibles à la latence, plutôt qu'un script interprété

Côté dépannage, deux soucis reviennent le plus souvent. Si un item n'apparaît pas du tout, lance `sketchybar` directement dans un terminal : les messages d'erreur détaillés indiquent presque toujours un script non exécutable (`chmod +x` oublié) ou un chemin relatif qui ne pointe nulle part une fois lancé en tant que daemon. Si une icône reste figée avec une valeur périmée, vérifie qu'aucun espace parasite ne traîne après un antislash de continuation de ligne dans ton `sketchybarrc`, c'est l'erreur de syntaxe bash la plus fréquente sur ce type de config.

Pour repartir de zéro ou désinstaller proprement :

```bash
brew uninstall sketchybar
brew untap FelixKratz/formulae
```

## SketchyBar macOS face aux alternatives

Si l'idée de maintenir des scripts bash ou Lua pour afficher une horloge te semble disproportionnée, c'est un point de vue légitime. [One Switch](/one-switch-macos-panneau-controle/) couvre une partie des mêmes besoins (bascules système rapides, accès direct depuis la barre des menus) sans écrire une seule ligne de code, au prix d'une personnalisation évidemment plus limitée.

Autre approche radicalement différente : [Boring Notch](/boring-notch-macbook-dynamic-island/) ne remplace pas la barre des menus, il transforme l'espace de l'encoche du MacBook en zone utile façon Dynamic Island. Les deux outils ne se font pas concurrence, ils répondent à deux frustrations distinctes sur le même écran.

Si SketchyBar macOS t'a donné le goût de creuser l'écosystème des outils macOS qui sortent des sentiers battus d'Apple, j'ai réuni [10 outils macOS gratuits que j'utilise](/10-outils-low-tech-macos-guide-complet/) dans un tour d'horizon qui couvre bien plus large que la seule barre des menus.

La comparaison honnête avec la barre native d'Apple tient en une phrase : macOS fait le minimum et le fait sans réglage, SketchyBar fait exactement ce que tu lui demandes et rien de plus, au prix du temps que tu mets à l'écrire. Pour un admin sys ou un dev qui passe ses journées devant son Mac, ce temps se rentabilise vite.

💡 À lire aussi : [Orca ADE : l'IDE open source qui fait tourner Claude Code et Codex en parallèle](/orca-ade-agents-code-worktrees/), dans la même veine que cet article.

## Conclusion

SketchyBar macOS n'est pas un outil pour quelqu'un qui veut juste une jolie horloge en haut de l'écran. C'est un outil pour quelqu'un qui en a marre des limites de la barre native et qui préfère écrire dix lignes de bash plutôt que d'attendre une mise à jour d'Apple qui ne viendra jamais. Chez moi, la config a mis plusieurs week-ends à se stabiliser, et elle continue de changer au fil de mes besoins.

Commence par les exemples fournis avec Homebrew, garde-les tels quels pendant quelques jours pour comprendre la logique événementielle, puis remplace un item à la fois par ta propre version. Tu n'as pas besoin de tout réécrire le premier soir. Mon setup actuel ressemble à peu de choses près à celui que j'avais il y a six mois, avec juste deux ou trois widgets en plus ajoutés au fil de l'eau, chacun répondant à un vrai besoin et pas à l'envie de remplir de la place vide.
