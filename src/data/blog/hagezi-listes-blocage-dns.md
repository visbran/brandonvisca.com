---
title: "HaGeZi : choisir ses listes de blocage DNS sans tout casser"
description: "HaGeZi propose plusieurs listes de blocage DNS, de Light à Ultimate : comment choisir la bonne, l'installer et éviter de casser tes sites favoris."
pubDatetime: "2026-12-07T11:02:14+01:00"
modDatetime: "2026-12-06T08:00:00.000Z"
author: Brandon Visca
tags:
  - securite
  - reseau
  - dns
  - intermediaire
featured: false
draft: false
focusKeyword: listes de blocage dns
faqs:
  - question: "Quelle liste HaGeZi choisir pour débuter sans risquer de casser un site ?"
    answer: "Commence par Light ou Normal. Le risque de casse est minimal, et tu montes vers Pro (le choix recommandé par HaGeZi lui-même) une fois que tu as vérifié que rien ne pète chez toi."
  - question: "Faut-il combiner TIF avec ma liste Multi HaGeZi ?"
    answer: "Oui, c'est la combinaison recommandée officiellement : une liste Multi (Light à Ultimate) pour la pub et le tracking, plus TIF pour les menaces actives comme le phishing et le malware."
  - question: "Comment débloquer un domaine faussement bloqué par une liste HaGeZi ?"
    answer: "Ajoute le domaine à ta liste blanche locale dans Pi-hole ou AdGuard Home plutôt que de désactiver toute la liste. Vérifie aussi si c'est la liste DNS Rebind Protection qui bloque un nom local."
---
> 💡 **TL;DR**
> - HaGeZi maintient des listes de blocage DNS gratuites et open source (GPL-3.0), à utiliser avec Pi-hole, AdGuard Home ou Technitium.
> - Les listes Multi (Light, Normal, Pro, Pro++, Ultimate) s'excluent mutuellement : tu en choisis une seule, en fonction du risque de casse que tu es prêt à accepter.
> - Le point de départ recommandé par le projet lui-même : Multi Pro, complétée par la liste TIF pour les menaces actives.

## HaGeZi : à quoi servent ses listes de blocage DNS

Tu as installé Pi-hole ou AdGuard Home, tu es content, et puis tu tombes sur le dépôt HaGeZi avec une dizaine de listes différentes, des noms comme « Pro++ » et « Ultimate », et aucune idée de laquelle prendre. Spoiler : c'est exactement le piège dans lequel la plupart des gens tombent. Ils prennent la plus grosse liste en pensant « plus c'est gros, mieux c'est protégé », et trois jours plus tard leur banque en ligne ou leur appli de visio ne charge plus.

HaGeZi, c'est le pseudonyme derrière le dépôt GitHub `hagezi/dns-blocklists`, publié sous licence GPL-3.0, entièrement gratuit. Le principe : des listes de blocage DNS qui empêchent ton résolveur de répondre aux domaines de pub, de tracking, de télémétrie, de phishing et de malware. Contrairement à une extension de navigateur, ça bloque au niveau du réseau entier, chaque appareil connecté en profite, sans rien installer sur chaque machine.

La difficulté, c'est que ces listes de blocage DNS ne sont pas toutes équivalentes. Certaines sont taillées pour ne jamais rien casser, d'autres sont volontairement agressives et acceptent un peu de casse en échange d'un filtrage plus large. Mon setup chez moi a mis du temps à se stabiliser, et je vais t'épargner les allers-retours que j'ai faits.

## Table des matières

## Light, Normal, Pro, Pro++, Ultimate : quelle liste choisir

Les listes « Multi » de HaGeZi forment une échelle progressive. Tu en choisis une seule, jamais plusieurs en même temps, puisque chaque niveau inclut déjà le précédent.

| Liste | Entrées (environ) | Risque de casse |
|---|---|---|
| Light | 105 000 | Minimal |
| Normal | 180 000 | Faible |
| Pro | 235 000 | Faible à modéré |
| Pro++ | 250 000 | Modéré |
| Ultimate | 278 000 | Élevé |

**Light** convient si tu débutes ou si tu gères un réseau familial où le moindre site cassé te vaut un appel inquiet. **Normal** ajoute du tracking plus large sans grand risque. **Pro** est le choix que HaGeZi recommande lui-même comme point de départ : un bon compromis entre filtrage sérieux et compatibilité. **Pro++** et **Ultimate** visent les gens qui veulent un filtrage maximal et qui savent déjà comment débloquer un domaine quand ça pète.

Chaque niveau existe aussi en version « mini », avec moins d'entrées, pensée pour les appareils contraints en mémoire : un routeur, un Raspberry Pi Zero, une box qui tourne Pi-hole sans trop de marge. Si ton AdGuard Home ou ton Pi-hole tourne déjà au ralenti, pars sur une version mini plutôt que d'ajouter de la RAM pour une liste que tu n'exploiteras jamais à 100 %.

La vraie question, c'est de savoir combien de temps tu es prêt à passer à débugger un faux positif. Si la réponse est « zéro », reste sur Light ou Normal. Si tu es du genre à fouiller un query log pour comprendre pourquoi une appli ne se connecte plus, Pro++ ou Ultimate te conviendront très bien.

## TIF et les listes complémentaires à combiner

Les listes Multi filtrent la pub et le tracking. Elles ne sont pas conçues pour arrêter une menace active. C'est le rôle de **TIF**, Threat Intelligence Feeds : une liste de domaines de phishing, de malware et de commande-contrôle, agrégée à partir de multiples flux de renseignement sur les menaces.

TIF se combine avec n'importe quel niveau Multi, c'est même la recommandation officielle du projet : Multi Pro plus TIF comme point de départ standard. TIF existe en trois tailles, Full, Medium et Mini. La version Full est volumineuse, et sur AdGuard Home elle réclame une marge mémoire confortable, de l'ordre de 2 Go de RAM disponible. La version Medium reste plus raisonnable, autour de 1 Go. Si ton serveur DNS tourne sur une petite VM ou un conteneur limité, commence par Medium ou Mini plutôt que de viser la Full d'entrée.

Au-delà de TIF, HaGeZi propose une collection de listes optionnelles, à n'activer que si le besoin existe vraiment :

- **Fake** et **Pop-Up Ads** : arnaques et fenêtres pop-up frauduleuses.
- **Native** : télémétrie propre à un fabricant (Amazon, Apple, Samsung, Xiaomi, TikTok...), utile si tu veux couper la télémétrie d'un appareil précis sans toucher au reste.
- **NRD/DGA** : domaines récemment enregistrés ou générés par algorithme, souvent liés à des campagnes de malware. HaGeZi prévient lui-même que ces listes sont volumineuses et coûteuses en ressources.
- **Gambling**, **NSFW**, **Social**, **Anti Piracy** : filtrage de contenu par catégorie, à activer selon ton contexte (contrôle parental, politique réseau).
- **DNS Rebind Protection** : bloque les tentatives de rebind DNS, mais uniquement compatible AdGuard/AdGuard Home. Attention, elle peut bloquer tes propres noms locaux si tu n'ajoutes pas d'exception.

Une exception à connaître : la liste **Most Abused TLDs** est pensée pour Pi-hole et Technitium en priorité, dans sa version Adblock, pas forcément dans le même format que les listes Multi. Si tu l'ajoutes, vérifie que tu prends bien le fichier `adblock` et pas le `wildcard`.

## Installer les listes de blocage DNS dans Pi-hole, AdGuard Home et Technitium

Chaque outil attend un format différent, et c'est souvent là que les gens se trompent d'URL.

**Pi-hole** utilise le format Adblock. Dans l'interface, va dans **Group Management > Adlists**, colle l'URL, sauvegarde, puis lance une mise à jour de la gravité :

```
https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/pro.txt
https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/tif.txt
```

```bash
pihole -g
```

**AdGuard Home** utilise le même format Adblock. Dans **Filters > DNS blocklists > Add blocklist**, colle l'URL de la liste Pro et celle de TIF. Si tu ajoutes la liste IP de TIF (`adblock/tif-ips.txt`), désactive la résolution IPv6 dans **Settings > DNS settings**, sinon certains domaines malveillants peuvent passer par une résolution IPv6 non filtrée.

**TechnitiumDNS** attend le format Wildcard Domains, pas Adblock. Dans l'app de blocage avancé, utilise plutôt :

```
https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/pro-onlydomains.txt
https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/wildcard/tif-onlydomains.txt
```

Si ton DNS tourne derrière un [Suricata](/suricata-docker-ids-ips-reseau/) pour l'inspection réseau, ces listes de blocage DNS et l'IDS/IPS se complètent bien : le DNS coupe la résolution du domaine malveillant, Suricata inspecte ce qui passe quand même par une IP brute, sans passer par un nom de domaine filtrable.

Si le CDN jsDelivr est capricieux chez toi, HaGeZi maintient des miroirs sur GitHub, GitLab et Codeberg, et un générateur de liens direct (Direct Link Generator) qui produit l'URL correcte selon l'outil choisi. Pratique pour éviter une faute de frappe dans le nom du fichier.

## Débloquer un faux positif sans tout désactiver

Tu vas tomber sur un faux positif, c'est statistiquement garanti avec des listes de cette taille. La vraie question c'est : qu'est-ce que tu fais quand ça arrive ?

⚠️ Ne désactive jamais toute la liste pour un seul domaine bloqué par erreur. Tu perds toute la protection pour régler un problème qui ne concerne qu'un nom de domaine.

La bonne méthode :

1. Identifie le domaine exact qui bloque. Dans Pi-hole, le query log montre directement quelle liste a bloqué la requête. Dans AdGuard Home, le journal de requêtes affiche « Blocked by filter » avec le nom du filtre en cause.
2. Ajoute uniquement ce domaine à ta liste blanche locale (whitelist Pi-hole, ou liste d'exceptions AdGuard Home avec `@@||domaine^`).
3. Si les faux positifs s'accumulent, c'est souvent le signe que tu es sur un niveau trop agressif pour ton usage. Redescends d'un cran, de Ultimate vers Pro++ par exemple, plutôt que de passer ton temps à whitelister un domaine par jour.

✅ Un cas fréquent : la liste DNS Rebind Protection bloque tes propres noms de domaine internes, parce qu'elle part du principe qu'un domaine public ne doit jamais répondre une IP privée. Si ta box Fritz!Box ou ton NAS a un nom local qui déclenche ce blocage, ajoute une exception explicite plutôt que de retirer toute la liste.

Pense aussi au moteur de mise à jour. Une liste HaGeZi qui n'est jamais mise à jour perd progressivement de son intérêt, puisque les domaines de phishing tournent vite. Pi-hole met à jour la gravité sur le planning que tu définis, AdGuard Home rafraîchit ses filtres automatiquement selon l'intervalle configuré dans **Filters**. Vérifie que cet intervalle n'est pas resté sur une valeur ridicule du type « jamais ».

## Protéger et sauvegarder ton admin DNS

Une fois tes listes de blocage DNS en place, ton serveur Pi-hole ou AdGuard Home devient une pièce centrale de ton réseau. Si quelqu'un met la main sur son interface d'administration, il peut rediriger n'importe quel domaine vers une IP de son choix pour tout le réseau. Bon, on va pas se mentir, ce n'est pas le genre de truc que tu laisses ouvert sans protection derrière un simple mot de passe.

Mets une couche d'authentification devant l'interface web. [Tinyauth](/tinyauth-docker-authentification-legere/) fait ça très simplement en reverse proxy, sans configuration lourde. Si tu veux centraliser les accès à plusieurs services de ton homelab, [Pocket-ID](/pocket-id-docker-sso-leger/) te donne du SSO via OpenID Connect, pratique si Pi-hole, AdGuard Home et tes autres outils d'admin partagent déjà une authentification unique.

N'oublie pas non plus la sauvegarde. La configuration de ton blocage DNS (ta liste de domaines whitelistés, tes groupes, tes listes activées) représente des heures de réglages fins. Perdre ça un jour de panne disque, c'est reconstruire tout ton filtrage DNS à la main. Un outil comme [Kopia](/kopia-docker-sauvegarde-chiffree/) sauvegarde ce répertoire de configuration de façon chiffrée et dédupliquée, sur un planning automatique, sans que tu aies à y penser.

Dernier point, et c'est un piège classique : si tu partages l'accès admin de ton DNS avec quelqu'un d'autre sur ton réseau (un proche, un collègue de homelab), ne file jamais le mot de passe par message en clair. Passe par un outil fait pour ça, comme ceux comparés dans [Partager un mot de passe sécurisé : 3 outils comparés](/partager-mot-de-passe-securise-comparatif/).

💡 À lire aussi : [Blocky DNS Docker : un bloqueur de pub ultra léger en un seul binaire](/blocky-docker-dns-bloquant-leger/), dans la même veine que cet article.

## Conclusion

Les listes de blocage DNS HaGeZi ne sont pas un bouton magique « bloquer tout le mauvais, garder tout le bon ». C'est un curseur que tu règles toi-même, entre protection large et risque de casse, et le bon réglage dépend entièrement de ton réseau, de tes usages, et de ta tolérance au débogage un dimanche soir.

Commence par Multi Pro et TIF, laisse tourner une semaine, regarde ce qui casse vraiment chez toi, puis ajuste. C'est beaucoup plus efficace que de viser Ultimate dès le premier jour et de passer les trois semaines suivantes à whitelister tout ce qui bloque. Et pense à protéger l'accès admin de ton DNS : une fois qu'il contrôle la résolution de tout ton réseau, c'est devenu une cible, pas juste un gadget de confort.
