---
title: "Homebrew macOS : Guide d'Installation Complet (2026)"
description: Installer Homebrew sur macOS en 1 commande et le mettre à jour en ligne de commande (brew update, brew upgrade). Commandes essentielles et dépannage.
pubDatetime: 2025-03-31 15:28:09+02:00
modDatetime: "2026-12-01T18:00:00+01:00"
author: Brandon Visca
tags:
  - macos
  - developpement
  - homebrew
  - terminal
  - guide
  - debutant
featured: false
draft: false
focusKeyword: homebrew
faqs:
  - question: "Homebrew est-il gratuit ?"
    answer: "Oui, Homebrew est un projet open source entièrement gratuit. Il est officiellement supporté sur macOS 14 (Sonoma) et plus récent, et peut encore fonctionner sur les versions antérieures jusqu'à Catalina, sans support."
  - question: "Comment mettre à jour Homebrew ?"
    answer: "Lance brew update pour mettre à jour Homebrew, puis brew upgrade pour mettre à jour tous les paquets installés. Un brew cleanup ensuite supprime les vieilles versions."
  - question: "Homebrew ralentit-il le Mac ?"
    answer: "Non. Homebrew ne tourne pas en arrière-plan. Il s'exécute uniquement quand tu lances une commande brew. Aucun daemon, aucun impact sur les performances au repos."
---
> 💡 **TL;DR**
> - Homebrew s'installe macOS en une seule commande `curl`, 2-3 minutes montre en main
> - Deux types de paquets : Formulae (CLI) et Casks (apps graphiques), tout depuis le terminal
> - Une fois en place, `brew install --cask` remplace la recherche manuelle d'installeurs .dmg

## Table des matières

T'as besoin d'installer un outil sur macOS et tu tombes sur une doc qui commence par "first, install Homebrew" ? Homebrew macOS s'installe en une commande :

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

Ça prend 2-3 minutes, ça demande ton mot de passe macOS, et c'est réglé. Mais si tu veux comprendre ce que tu fais et maîtriser l'outil, lis la suite.

## Qu'est-ce que Homebrew macOS ?

Homebrew, c'est le gestionnaire de paquets de facto sur macOS. Tu peux installer des outils en ligne de commande (git, ffmpeg, node...) et des applications graphiques depuis le terminal, sans passer par le Mac App Store ni traîner sur des pages de téléchargement.

Deux types de packages :

- **Formulae** : outils CLI (git, wget, python, ffmpeg...)
- **Casks** : applications macOS avec interface graphique (iTerm2, Docker, Firefox...)

## Prérequis

- macOS 14 (Sonoma) ou plus récent : c'est le minimum officiellement supporté. De Catalina (10.15) à Ventura (13), Homebrew peut encore fonctionner mais sans support ; Mojave et plus ancien ne passent plus
- Un Mac Apple Silicon ou Intel 64 bits
- Connexion internet
- Les Xcode Command Line Tools (Homebrew les installe automatiquement si absents)

> 💡 **Astuce** : Sur Apple Silicon (puces M), Homebrew s'installe dans `/opt/homebrew/` au lieu de `/usr/local/`. Le comportement reste identique.

## Installer Homebrew sur macOS

Ouvre le Terminal (ou [iTerm2](/iterm2-guide-configuration-macos-2025/) si tu l'as déjà) et colle cette commande :

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

L'installateur va :

1. Télécharger et installer les Xcode Command Line Tools si nécessaires
2. Créer le répertoire Homebrew
3. Configurer ton PATH

Sur Apple Silicon, une étape supplémentaire apparaît à la fin du script. Suis les instructions affichées pour ajouter Homebrew à ton PATH (une ligne à copier dans ton `.zprofile`).

### Vérifier l'installation

```bash
brew doctor
```

La réponse attendue : `Your system is ready to brew.` Les warnings en jaune sont souvent inoffensifs. Les erreurs en rouge méritent attention.

```bash
brew --version
```

Affiche la version installée. Homebrew se met à jour automatiquement à chaque commande `brew install`.

## Les commandes Homebrew essentielles

| Commande | Action |
|---|---|
| `brew search <terme>` | Rechercher un paquet |
| `brew install <paquet>` | Installer un outil CLI |
| `brew install --cask <app>` | Installer une app graphique |
| `brew uninstall <paquet>` | Désinstaller |
| `brew update` | Mettre à jour Homebrew |
| `brew upgrade` | Mettre à jour tous les paquets |
| `brew upgrade <paquet>` | Mettre à jour un paquet précis |
| `brew list` | Lister ce qui est installé |
| `brew info <paquet>` | Infos sur un paquet |
| `brew cleanup` | Supprimer les vieilles versions |
| `brew autoremove` | Supprimer les dépendances orphelines |

> ⚠️ **Attention** : `brew upgrade` met à jour tout ce qui est installé. Sur des projets qui dépendent d'une version précise (Python, Node), préfère `brew upgrade <paquet>` pour cibler uniquement ce que tu veux.

## Comment mettre à jour Homebrew en ligne de commande ?

Lance `brew update` pour récupérer la dernière version de Homebrew et de la liste des formules, puis `brew upgrade` pour mettre à jour tous les paquets installés. Deux commandes, dans cet ordre, c'est tout.

```bash
brew update
brew outdated   # optionnel : voir ce qui va bouger
brew upgrade
brew cleanup    # optionnel : virer les anciennes versions
```

Un paquet épinglé avec `brew pin <paquet>` est ignoré par `brew upgrade` : pratique pour bloquer une version de Node ou de Python. Et si tu oublies `brew update`, pas de drame : Homebrew le lance tout seul avant un `brew install` ou un `brew upgrade` quand le dernier passage date un peu (réglable avec `HOMEBREW_AUTO_UPDATE_SECS`).

## Premières apps à installer

Homebrew en place, voici ce qui mérite d'être là dès le départ. Sur mes machines, ce sont les 5 premiers `brew install` que je lance juste après une install propre de macOS.

**[iTerm2](/iterm2-guide-configuration-macos-2025/)**, le terminal qui remplace Terminal.app :

```bash
brew install --cask iterm2
```

**[Thaw](/ice-macos-gestionnaire-barre-menu-gratuit-2025/)**, pour gérer la barre de menu (alternative gratuite à Bartender). C'est le fork d'Ice, qui n'est plus maintenu :

```bash
brew install --cask thaw
```

Le cask `thaw` demande macOS 26 Tahoe ou plus récent. Sur Sonoma ou Sequoia, Ice fait toujours le job : `brew install --cask jordanbaird-ice`.

**[AppCleaner](/appcleaner-mac-alternative-gratuite-cleanmymac/)**, pour désinstaller proprement tes apps sans laisser de fichiers fantômes :

```bash
brew install --cask appcleaner
```

**Wget**, parce qu'il manque sur macOS par défaut :

```bash
brew install wget
```

**Git** en version à jour (macOS livre une vieille version) :

```bash
brew install git
```

> 💡 **Astuce** : Tu préfères une interface graphique pour gérer tes packages ? [WailBrew](/wailbrew-interface-graphique-homebrew/) est une app open source qui visualise et met à jour tout ça sans toucher au terminal.

## Dépannage courant

**`brew: command not found` après installation**

Sur Apple Silicon, le PATH n'est pas configuré automatiquement. Ajoute cette ligne dans ton `~/.zprofile` :

```bash
echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
source ~/.zprofile
```

**Permission denied lors de l'installation**

Homebrew ne se lance pas en `sudo`. Si tu as ce message, vérifie que ton utilisateur a les droits admin macOS.

**Conflit entre Homebrew et des outils système**

`brew doctor` identifie la plupart des problèmes. Lance-le, lis les messages, et suis les corrections proposées. La majorité sont des warnings sans impact réel.

**Mettre à jour une seule formule sans tout casser**

```bash
brew upgrade <nom-paquet>
```

Si quelque chose ne marche pas, c'est souvent un PATH mal configuré ou un conflit avec un outil installé manuellement avant Homebrew.

## Conclusion

Homebrew macOS en place, reste à l'exploiter. Des outils comme `ffmpeg`, `yt-dlp` ou `mas` (pour le Mac App Store en ligne de commande) changent complètement le rapport au Mac. Si tu cherches d'autres outils pour booster ton MacBook, j'ai publié un guide sur [Boring.Notch](/boring-notch-macbook-dynamic-island/) qui transforme la notch en Dynamic Island fonctionnelle, un autre must-have gratuit et open-source. Lance `brew search` et explore le catalogue, tu vas y passer du temps.

