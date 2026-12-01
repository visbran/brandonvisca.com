---
title: "Ice macOS et Thaw : l'alternative à Bartender gratuite pour ta barre de menu"
description: "Ice macOS n'est plus maintenu : Thaw, son fork gratuit, prend le relais. Installation, configuration de ta barre de menu et comparatif avec Bartender."
pubDatetime: "2025-09-22T22:25:45+02:00"
modDatetime: "2026-12-01T16:35:00+01:00"
author: Brandon Visca
tags:
  - macos
  - productivite
  - guide
  - debutant
featured: false
draft: false
focusKeyword: ice macOS
faqs:
  - question: "Ice est-il vraiment gratuit ?"
    answer: "Oui, 100% gratuit et open-source (GPL-3.0). Aucune version payante, aucun abonnement. Même chose pour Thaw, son successeur, sous la même licence."
  - question: "Ice est-il compatible macOS Sequoia ?"
    answer: "Oui, Ice 0.11.12 tourne sur macOS 14 Sonoma et 15 Sequoia. Pour macOS 26 Tahoe et macOS 27, Ice n'a sorti que des préversions de test et n'est plus maintenu : passe à Thaw."
  - question: "Quelle différence entre Ice et Bartender ?"
    answer: "Bartender est payant (tarifs sur macbartender.com). Ice est gratuit et open-source mais à l'arrêt depuis 2025. Thaw, son fork, offre les mêmes bases gratuitement et reste maintenu."
  - question: "Ice ralentit-il macOS ?"
    answer: "Non. Ice est développé en Swift natif, très léger. Aucun impact perceptible sur les performances, même sur MacBook Intel."
  - question: "Ice fonctionne-t-il avec l'encoche du MacBook Pro ?"
    answer: "Oui. La fonctionnalité Ice Bar affiche les icônes cachées par l'encoche dans une barre à part. Thaw propose la même chose avec la Thaw Bar."
  - question: "Thaw remplace-t-il Ice ?"
    answer: "Oui. Thaw 2 est un fork d'Ice, gratuit et sous GPL-3.0, maintenu activement. Thaw 2.1 cible macOS 26 Tahoe, Thaw 3 (en bêta) macOS 27. Installation : brew install --cask thaw."
---
> 💡 **TL;DR**
> - Ice macOS remplace Bartender gratuitement : sections cachées, hotkeys, personnalisation visuelle
> - Ice n'est plus maintenu (dernier commit en septembre 2025) : sur macOS 26 et 27, passe à Thaw, son fork open source
> - Installation en 30 secondes via Homebrew : `jordanbaird-ice` jusqu'à Sequoia, `thaw` sur Tahoe

---

## Pourquoi ta barre de menu mérite mieux

Si ta **barre de menu macOS** ressemble à une rave party d'icônes, t'es pas seul. Entre les apps de monitoring, les outils de productivité et les utilitaires système, l'interface Apple se transforme vite en bazar numérique.

Le problème est concret : **chaque pixel compte**, surtout sur les MacBook Pro avec leur encoche. Quand ta barre de menu déborde, tu perds du temps à chercher l'icône qui te manque et l'interface devient illisible.

Bartender résolvait ça depuis des années. Payant, et plombé par la controverse de 2024 sur son rachat opaque, il a perdu pas mal de fans. Ice s'est imposé comme l'alternative évidente : gratuit, open-source, et aussi complet. Petit souci : Ice est aujourd'hui à l'arrêt, et c'est Thaw, son fork, qui prend la relève.

## Table des matières

## Ice macOS : ce qui change vraiment

**Ice** est développé par Jordan Baird, un développeur indépendant. Lancé en open-source sous licence GPL-3.0, le projet a pris rapidement de l'ampleur après les polémiques autour de Bartender.

J'utilise Ice au quotidien depuis la version 0.8 sur mon MacBook Pro M3. La progression a été régulière jusqu'à la 0.11.12 (octobre 2024), puis le projet s'est arrêté. On en reparle plus bas.

Ce que Ice fait que le macOS natif ne fait pas :

| Fonctionnalité | macOS natif | Ice macOS |
|---|---|---|
| **Masquer des icônes** | ❌ | ✅ Sections multiples |
| **Révéler au survol/clic** | ❌ | ✅ Configurable |
| **Hotkeys par section** | ❌ | ✅ Illimités |
| **Personnalisation visuelle** | ❌ | ✅ Tint, shadow, border |
| **Ice Bar (encoche)** | ❌ | ✅ Optimisé MacBook Pro |
| **Prix** | Gratuit | Gratuit |

## Installation rapide : 3 méthodes

### Méthode 1 : Homebrew (recommandée)

Si t'as déjà [installé Homebrew](/installation-homebrew-macos/) :

```bash
brew install --cask jordanbaird-ice
```

Pour vérifier l'installation :

```bash
brew list --cask | grep ice
```

### Méthode 2 : Téléchargement direct (GitHub)

1. Va sur [GitHub Releases](https://github.com/jordanbaird/Ice/releases)
2. Télécharge `Ice.zip` (dernière version)
3. Décompresse et glisse dans `/Applications`

### Méthode 3 : Site officiel

Téléchargement direct sur [icemenubar.app](https://icemenubar.app/).

> ⚠️ **Gatekeeper** : Au premier lancement, macOS va bloquer l'app. Va dans **Réglages > Confidentialité et sécurité** pour l'autoriser. C'est le comportement normal pour toute app hors App Store.

## Configuration essentielle en 5 minutes

### Première connexion

Lance Ice. L'app demande quelques permissions :

1. **Accessibilité** : pour manipuler les icônes
2. **Enregistrement d'écran** (optionnel) : pour les fonctionnalités de prévisualisation
3. **Automatisation** : pour les interactions système

Accorde les trois. Sans Accessibilité, Ice ne peut pas faire grand-chose.

### Configuration de base

1. **Crée ta première section cachée** : clic droit sur une icône → `Move to Hidden Section`
2. **Configure l'affichage** dans `Ice Settings` :
   - `Show on Hover` : révèle les icônes au survol
   - `Show on Click` : affichage sur clic
   - `Auto-hide delay` : délai de masquage (3-5 secondes recommandé)
3. **Définis un raccourci global** pour révéler/masquer rapidement

## Fonctionnalités avancées

### 1. Sections multiples

Ice organise ta barre en trois zones distinctes :

- **Section visible** : apps essentielles toujours affichées
- **Section cachée** : apps secondaires révélées à la demande
- **Section Always Hidden** : apps rarement utilisées, jamais visibles sauf en mode gestion

Tu peux glisser-déposer les icônes entre sections directement dans la barre de menu en maintenant `⌘`.

### 2. Personnalisation visuelle

Ouvre `Ice Settings > Menu Bar Appearance` pour customiser l'apparence de ta barre :

- **Tinting** : couleur de fond ou dégradé
- **Shadow** : ombre sous la barre
- **Border** : bordures autour de la barre
- **Shape** : coins arrondis ou barre séparée du reste de l'écran

Le résultat peut être spectaculaire sur un setup bien calibré. J'ai opté pour un léger tint sombre avec coins arrondis sur mon setup. Résultat : une cohérence visuelle que le macOS natif n'offre pas.

### 3. Hotkeys intelligents

Ice supporte plusieurs raccourcis claviers configurables :

```text
⌘ + `       → Toggle section principale (affiche/masque)
⌃ + ⌘ + I   → Recherche Ice
⌥ + Clic    → Réorganisation rapide des icônes
⌘ + ⇧ + M   → Masquer/Afficher tout
```

Définis tes propres raccourcis dans **Ice Settings > Hotkeys**. Évite les conflits avec les raccourcis système (`⌘+Espace` est pris par Spotlight/Raycast).

### 4. Ice Bar pour MacBook Pro

Si t'as un MacBook Pro avec encoche, la fonctionnalité **Ice Bar** est ta meilleure amie. Elle crée une barre secondaire qui optimise l'espace de chaque côté de l'encoche.

Active dans **Ice Settings > Ice Bar** → `Enable Ice Bar`.

L'encoche disparaît visuellement dans la mise en page. Les icônes s'organisent proprement des deux côtés sans chevauchement.

### 5. Gestion intelligente

Ice propose quelques comportements automatiques pratiques :

- **Auto-rehide** : masque automatiquement les icônes après X secondes d'inactivité
- **Show on fullscreen exit** : révèle toutes les icônes quand tu sors du plein écran
- **Menu bar tint match** : synchronise la couleur de la barre avec ton fond d'écran

Tout ça dans **Ice Settings > General**.

## Thaw : le successeur d'Ice

Ice n'avance plus. Dernière version stable : 0.11.12, en octobre 2024. Deux préversions de test pour Tahoe ont suivi en 2025, puis plus rien : dernier commit le 20 septembre 2025.

La relève s'appelle **[Thaw](https://www.getthaw.app)**. Sa propre FAQ le dit sans détour : Thaw 2 est un fork d'Ice, Thaw 3 est une réécriture. Jordan Baird reste d'ailleurs le premier contributeur de l'historique du [dépôt GitHub](https://github.com/thaw-app/Thaw). Même licence GPL-3.0, toujours gratuit, sans compte ni abonnement. Et là, ça bouge : Thaw 2.0 en août 2026, 2.1 en octobre, la 3.0 en bêta.

### Quelle version pour ton Mac

| macOS | Version de Thaw | Installation |
|---|---|---|
| **macOS 27** | Thaw 3 (bêta) | `brew install --cask thaw@beta` |
| **macOS 26 Tahoe** | Thaw 2.1 | `brew install --cask thaw` |
| **macOS 14 ou 15** | Thaw 1.3.0-beta.1 | [GitHub Releases](https://github.com/thaw-app/Thaw/releases) |

Sur Sequoia ou Sonoma, Ice 0.11.12 marche toujours. Thaw n'y propose qu'une vieille bêta, donc rien ne presse.

Avant d'installer Thaw, quitte et désinstalle Ice : les deux se marchent dessus, et Thaw détecte Ice comme app en conflit.

```bash
brew uninstall --cask jordanbaird-ice
brew install --cask thaw
```

### Ce qui change par rapport à Ice

- **Thaw Bar** : l'équivalent de l'Ice Bar. Les icônes que l'encoche masquerait s'affichent dans une barre à part, juste en dessous.
- **Groupes** : des icônes qui bougent et se cachent ensemble, même d'une section à l'autre.
- **Profils** : tu enregistres tout un réglage et tu bascules d'un raccourci, ou tu le lies à un écran.
- **Déclencheurs** (2.1) : une icône apparaît quand la batterie baisse, qu'une app tourne, qu'un VPN monte ou qu'un Focus s'active.
- **Zen Mode** : ferme toute la barre de menu avec un seul raccourci.
- **Recherche au clavier** : retrouve n'importe quelle icône, même cachée.
- **Liens `thaw://`** : chaque action se pilote depuis Raycast, Raccourcis ou un script shell.
- **Enregistrement d'écran optionnel** depuis la 2.1 : sans cette permission, Thaw affiche l'icône de l'app au lieu d'un aperçu.

## Ice vs Bartender : lequel choisir ?

Bartender (version 7 pour macOS 27, version 6 pour Tahoe) est payant : licence unique par version majeure ou abonnement Pro annuel, au prix affiché sur [macbartender.com](https://www.macbartender.com/purchase/). Ice est gratuit et open source (GPL-3.0), mais son développement est à l'arrêt : dernière version stable 0.11.12 en octobre 2024, aucun commit depuis septembre 2025, et les correctifs pour macOS 27 attendent toujours en pull request.

| Critère | Ice | Thaw | Bartender | Hidden Bar |
|---|---|---|---|---|
| **Prix** | Gratuit | Gratuit | Payant | Gratuit |
| **Open-source** | ✅ GPL-3.0 | ✅ GPL-3.0 | ❌ | ✅ MIT |
| **Sections multiples** | ✅ 3 sections | ✅ + groupes | ✅ | ❌ 1 seule |
| **Personnalisation visuelle** | ✅ | ✅ | ✅ | ❌ |
| **Hotkeys** | ✅ | ✅ | ✅ | Basique |
| **Barre sous l'encoche** | ✅ Ice Bar | ✅ Thaw Bar | ❌ | ❌ |
| **Compatibilité Sequoia** | ✅ | ⚠️ Bêta 1.3 | ✅ | ⚠️ Partiel |
| **macOS 26 / 27** | ⚠️ Préversions de test | ✅ 2.1 / 3.0 bêta | ✅ 6 / 7 | Non testé |
| **Développement actif** | ❌ À l'arrêt depuis 2025 | ✅ | ✅ | ✅ |

Hidden Bar est trop limité pour un usage sérieux. Bartender est solide mais payant, et la controverse du rachat en 2024 a refroidi beaucoup d'utilisateurs. Ice a longtemps été la meilleure option par défaut. Sur Sequoia, il fait encore le job. Sur Tahoe et macOS 27, c'est Thaw qu'il te faut : même base, gratuit, et maintenu.

## Tips pour optimiser ton workflow

### 1. Organisation par contexte

Ne cache pas au hasard. Organise tes sections par fréquence d'utilisation :
- **Visible** : horloge, WiFi, batterie, app active
- **Cachée** : Raycast, AltTab, outils dev
- **Always Hidden** : Bluetooth, AirDrop, tout ce que tu n'utilises jamais

### 2. Raccourcis optimaux

Un seul raccourci suffit pour 80% des usages : `⌘+\`` pour toggle. Garde les mains sur le clavier, évite la souris pour accéder à la barre cachée.

### 3. Automatisation avec Shortcuts

Combine Ice avec l'app Raccourcis macOS pour des workflows contextuels :

- **Mode Focus** : masque tout sauf l'essentiel via un raccourci
- **Mode Dev** : affiche uniquement les outils de développement
- **Mode Présentation** : interface ultra-épurée pour les démos

### 4. Intégration avec ton setup

Si t'utilises [iTerm2](/iterm2-guide-configuration-macos-2025/) et [Oh My Zsh](/installation-oh-my-zsh-powerlevel10k-guide-complet/), Ice complète bien l'environnement. Et si tu cherches à nettoyer aussi les apps installées, [AppCleaner](/appcleaner-mac-alternative-gratuite-cleanmymac/) fait ça gratuitement.

## Troubleshooting

### Ice ne démarre pas

**Fix** : **Réglages > Confidentialité et sécurité** → vérifie que la permission Accessibilité est accordée. Si déjà accordée, révoque et réaccorde.

### Les icônes disparaissent sans raison

**Fix** : Redémarre Ice (`⌘+Q` depuis la barre de menu, puis relance). Si le problème persiste, désactive `Auto-rehide` temporairement pour isoler le problème.

### Incompatibilité avec Bartender

**Fix** : Tu peux pas utiliser Bartender et Ice simultanément : ils se conflictent. Désinstalle Bartender avant d'utiliser Ice.

### Performances dégradées

**Fix** : Réduis le nombre d'apps en section « toujours visible ». Plus t'as d'icônes actives à surveiller, plus Ice sollicite les ressources.

## Conclusion

Ice macOS, c'est l'outil que la communauté attendait après les polémiques Bartender. Gratuit, open-source, et fonctionnellement équivalent à ce que tu payais avant. Seul hic : il n'est plus maintenu.

Sur Sequoia, Ice fait toujours le travail. Sur Tahoe ou macOS 27, installe Thaw via Homebrew, passe 5 minutes à configurer tes sections, et ta barre de menu ne ressemblera plus jamais à un bazar.

## FAQ Ice macOS

**Ice est-il vraiment gratuit ?**

Oui, 100% gratuit et open-source (GPL-3.0). Aucune version Pro, aucun abonnement. Thaw, son successeur, garde la même licence et reste gratuit.

**Ice est-il compatible macOS Sequoia ?**

Oui, Ice 0.11.12 tourne sur macOS 14 Sonoma et 15 Sequoia. Pour macOS 26 Tahoe et macOS 27, Ice n'a sorti que des préversions de test et n'est plus maintenu : passe à Thaw.

**Quelle différence entre Ice et Bartender ?**

Bartender est payant (tarifs sur [macbartender.com](https://www.macbartender.com/purchase/)) et a connu une controverse lors de son rachat en 2024. Ice est gratuit et open-source, avec en plus l'Ice Bar pour l'encoche, mais il est à l'arrêt depuis 2025. Thaw, son fork, reprend les mêmes bases gratuitement et reste maintenu.

**Ice ralentit-il macOS ?**

Non. Ice est développé en Swift natif, très léger. Aucun impact perceptible sur les performances, même sur les vieux MacBook Intel.

**Puis-je utiliser Ice avec l'encoche du MacBook Pro ?**

Oui. La fonctionnalité Ice Bar affiche les icônes cachées par l'encoche dans une barre à part. Thaw fait pareil avec la Thaw Bar. Hidden Bar ne propose pas ça.

**Thaw remplace-t-il Ice ?**

Oui. Thaw 2 est un fork d'Ice, gratuit et sous GPL-3.0, maintenu activement. Thaw 2.1 cible macOS 26 Tahoe, Thaw 3 (en bêta) macOS 27. Installation : `brew install --cask thaw`.
