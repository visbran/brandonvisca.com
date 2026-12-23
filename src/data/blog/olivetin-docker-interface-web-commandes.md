---
title: "OliveTin Docker : des boutons web pour tes scripts shell"
description: "OliveTin Docker donne une interface web à tes scripts shell : boutons sécurisés, arguments, config.yaml versionnable et contrôle d'accès pour ton homelab."
pubDatetime: "2026-12-19T11:02:57+01:00"
modDatetime: "2026-12-18T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - sysadmin
  - automation
  - intermediaire
featured: false
draft: false
focusKeyword: olivetin docker
faqs:
  - question: "OliveTin Docker consomme combien de ressources sur un petit serveur ?"
    answer: "Très peu. C'est un binaire Go unique sans base de données ni dépendance lourde, quelques Mo de RAM et un CPU qui reste à zéro tant qu'aucune action ne tourne, même sur un Raspberry Pi."
  - question: "Faut-il exposer olivetin docker directement sur internet ?"
    answer: "Non. La documentation officielle recommande de le placer derrière un reverse proxy ou un pare-feu applicatif, jamais en accès direct depuis l'extérieur de ton réseau local."
  - question: "Comment valider mon config.yaml sans relancer tout le conteneur ?"
    answer: "La commande OliveTin -configdir /etc/OliveTin -syntaxcheck analyse le fichier et renvoie 0 si tout est correct, 1 si une erreur bloque le démarrage."
---
> 💡 **TL;DR**
> - OliveTin Docker transforme tes scripts shell en boutons cliquables dans une interface web, avec arguments et logs, sans jamais exposer un terminal complet
> - Installation en un `docker create` et un dossier `/etc/OliveTin` contenant un `config.yaml`, port 1337, image `jamesread/olivetin` sous licence AGPL-3.0
> - Contrôle d'accès par en-têtes de proxy, ACL par groupe ou OAuth2 (Authelia, Authentik, Pocket ID), à ne jamais laisser accessible tel quel depuis internet

## OliveTin Docker : transforme tes scripts shell en boutons cliquables

Tu as un dossier `~/scripts` qui déborde. Un coup pour redémarrer un conteneur qui plante tous les trois jours, un autre pour lancer la sauvegarde manuelle quand tu n'as pas envie d'attendre le cron du soir, un troisième pour réveiller le NAS en Wake-on-LAN. Tous utiles, tous tapés en SSH, et tous invisibles pour quiconque n'a pas tes accès ou tes réflexes de ligne de commande.

OliveTin règle exactement ce problème. C'est une interface web qui affiche tes commandes shell sous forme de boutons, avec des formulaires pour les arguments et un historique d'exécution. Tu écris la logique une fois dans un fichier YAML, et olivetin docker se charge d'afficher ça proprement, sans jamais donner un shell ouvert à qui clique dessus. Chez moi, c'est devenu le point d'entrée que je donne à ma conjointe pour relancer Jellyfin sans me demander de le faire.

## Table des matières

## Qu'est-ce qu'OliveTin exactement

OliveTin est un projet open source hébergé sur [GitHub](https://github.com/OliveTin/OliveTin), sous licence AGPL-3.0, avec une documentation complète sur docs.olivetin.app et une page de présentation sur olivetin.app. Le code est écrit en Go, ce qui explique sa légèreté : pas de machine virtuelle à démarrer, pas de framework web lourd, un binaire unique qui sert une interface web monopage.

Le principe est volontairement restreint. Tu ne donnes pas un terminal à l'utilisateur, tu lui donnes une liste de boutons que toi seul as définis. Chaque bouton correspond à une commande shell précise, avec éventuellement des champs à remplir avant exécution. C'est pensé pour des usages très concrets : redémarrer un conteneur fatigué, lancer un script de sauvegarde avec un nom de dossier en paramètre, déclencher un Wake-on-LAN vers une machine éteinte, ou relancer un service qu'un collègue non technique doit pouvoir toucher sans qu'il n'ouvre jamais un terminal.

OliveTin est gratuit, sans version payante ni palier premium. Le projet vit de dons et de sponsoring, visibles sur sa page GitHub, mais rien n'est verrouillé derrière un abonnement.

## Installer OliveTin Docker en quelques minutes

L'installation officielle passe par un dossier de configuration monté en lecture seule dans le conteneur. Rien d'exotique, mais un détail compte : le fichier doit s'appeler exactement `config.yaml`, un `config.yml` ne sera pas lu.

```bash
mkdir /etc/OliveTin/
docker pull jamesread/olivetin
docker create --name olivetin \
  -p 1337:1337 \
  -v /etc/OliveTin/:/config:ro \
  docker.io/jamesread/olivetin
docker start olivetin
```

L'interface est ensuite disponible sur `http://ton-serveur:1337`. Si tu préfères Docker Compose pour garder ta stack versionnée avec le reste de ton homelab, la traduction est directe :

```yaml
services:
  olivetin:
    image: jamesread/olivetin
    container_name: olivetin
    ports:
      - "1337:1337"
    volumes:
      - /etc/OliveTin:/config:ro
    restart: unless-stopped
```

Les images sont publiées à la fois sur Docker Hub (`jamesread/olivetin`) et sur le GitHub Container Registry (`ghcr.io/olivetin/olivetin`), identiques au binaire près. OliveTin tourne aussi tel quel sous Podman, si tu as basculé ton homelab de ce côté : mon comparatif [Podman vs Docker](/podman-vs-docker-rootless/) détaille les différences qui comptent vraiment quand tu migres une stack rootless.

⚠️ N'oublie pas d'ouvrir le port 1337/tcp sur ton pare-feu si tu accèdes à olivetin docker depuis une autre machine de ton réseau. Mon guide [nftables](/nftables-docker-pare-feu-linux/) couvre la syntaxe moderne si tu gères déjà tes règles de filtrage avec ça plutôt qu'avec iptables.

Deux variables d'environnement classiques ne font rien ici : `PUID` et `PGID` sont ignorées, passe plutôt par l'option `--user` de Docker si tu veux faire tourner le conteneur sous un utilisateur précis. `TZ` est également ignorée, le fuseau horaire suit celui de l'hôte via un montage bind si besoin.

## Configurer tes premières actions dans config.yaml

Tout le comportement d'olivetin docker tient dans un seul fichier YAML. Voici un exemple minimal avec deux actions, l'une sans paramètre, l'autre avec un argument saisi par l'utilisateur :

```yaml
actions:
  - title: "Hello world!"
    icon: smile
    shell: echo 'Hello World!'
    timeout: 10

  - title: "Ping une machine"
    icon: hugeicons:CommandLineIcon
    shell: ping -c 3 {{ host }}
    timeout: 15
    arguments:
      - name: host
        title: "Adresse à pinger"
        type: ascii
        default: "127.0.0.1"
```

La clé `actions` est une liste, chaque élément commence par un tiret. `title` est le libellé du bouton, `icon` accepte des alias Unicode ou des alias `hugeicons:`, `shell` est la commande réellement exécutée, et `timeout` fixe la durée maximale avant qu'OliveTin ne tue le processus. Les `arguments` sont réinjectés dans la commande via la syntaxe `{{ nom }}`, avec un `type` qui restreint les caractères acceptés et un `default` pour préremplir le champ.

C'est là que olivetin docker devient vraiment utile dans un homelab chargé de conteneurs. Tu peux par exemple exposer un bouton qui relance ton partage [Samba](/samba-docker-partage-fichiers/) après une modification de config, un autre qui force une resynchronisation de ton serveur [Chrony](/chrony-docker-serveur-ntp-homelab/) si l'horloge dérive, ou encore un bouton qui déclenche un boot PXE via [Netboot.xyz](/netboot-xyz-docker-pxe-boot/) sans avoir à retrouver la commande exacte à chaque fois.

Avant de redémarrer le conteneur à chaque modification, vérifie ta syntaxe directement :

```bash
docker exec olivetin OliveTin -configdir /config -syntaxcheck
```

La commande renvoie `0` si le fichier est valide, `1` sinon, ce qui évite de découvrir une faute de frappe seulement après coup, boutons disparus de l'interface.

## Arguments, icônes et personnalisation des boutons

Le champ `type` d'un argument n'est pas cosmétique. C'est la seule barrière entre un champ de formulaire et une commande shell exécutée sur ton serveur. Un type `ascii` restreint les caractères acceptés, ce qui limite fortement le risque d'injection de commande via un champ texte mal pensé.

⚠️ Ne construis jamais une action qui interpole un argument directement dans une sous-commande shell sans réfléchir à ce qu'un utilisateur malveillant pourrait y glisser. Même avec des comptes de confiance, un champ libre non typé reste une porte ouverte. Garde les champs `ascii` ou numériques dès que c'est possible, et réserve les champs plus permissifs aux actions sans risque réel.

✅ Un bon réflexe : commence chaque nouvelle action avec un `timeout` court et un `shell` qui fait juste un `echo` de test, puis remplace progressivement par la vraie commande une fois que le bouton apparaît correctement dans l'interface. Ça évite de debugger une erreur de syntaxe YAML et un bug de commande en même temps.

Côté suivi, olivetin docker affiche les logs d'exécution de chaque action directement dans l'interface, avec le code de sortie et la durée. Si tu veux une vision plus large de l'état de tes services déclenchés par ces boutons, couple ça avec une page de statut comme [Gatus](/gatus-docker-page-statut-health-check/) ou un tableau de bord [Grafana et Prometheus](/grafana-prometheus-docker-monitoring-pro/) : OliveTin déclenche l'action, ces outils-là te disent si elle a vraiment résolu le problème.

## Sécuriser l'accès à OliveTin Docker

Un bouton qui lance une commande shell sur ton serveur mérite la même attention qu'un accès SSH, pas moins. La documentation officielle est claire là-dessus et recommande plusieurs mécanismes, à combiner selon ton contexte.

La **Trusted Header Authorization** convient si tu as déjà un reverse proxy qui gère l'authentification en amont. Tu configures ton proxy pour envoyer un en-tête `X-Username` (et optionnellement `X-Usergroup`), et OliveTin fait confiance à cette valeur. Le piège : n'importe qui capable d'injecter ces en-têtes directement vers OliveTin peut usurper n'importe quel utilisateur. Ce mode n'a de sens que si le conteneur n'est joignable que via ton proxy, jamais en accès direct.

Les **Access Control Lists** permettent de restreindre qui voit et qui déclenche quoi, avec des champs comme `matchUsergroups` et des permissions séparées pour la visibilité (`view`), l'exécution (`exec`) et la consultation des logs (`logs`). C'est la brique qui te permet de donner un accès lecture seule à certains comptes et un accès complet à d'autres, sur les mêmes actions.

Pour une authentification plus robuste, OliveTin s'intègre avec des fournisseurs OAuth2/OIDC comme Authelia, Authentik ou Pocket ID, avec un accès conditionné aux groupes renvoyés par le fournisseur. C'est l'option à privilégier si tu as déjà un SSO en place pour le reste de ton homelab.

✅ Le conseil qui revient dans la documentation officielle : ne jamais exposer OliveTin directement sur internet, toujours derrière un reverse proxy, idéalement avec un pare-feu applicatif en plus. OliveTin reste un outil complémentaire à ton terminal, pas un remplaçant : dans le même esprit que [Termix](/termix-docker-terminal-ssh-web/) qui te donne un vrai terminal SSH dans le navigateur, olivetin docker ne prétend pas remplacer l'accès shell, il te donne juste une façade pour les actions répétitives qui ne demandent pas un terminal complet.

## OliveTin Docker face à Cockpit, Portainer et au bon vieux cron

La question revient vite : pourquoi pas simplement un cron, ou l'outil d'admin que tu as déjà ?

Le cron (ou les timers systemd) reste imbattable pour tout ce qui doit tourner sans intervention humaine, à heure fixe. Olivetin docker vise l'inverse : des actions qu'un humain déclenche volontairement, au moment où il en a besoin, avec un formulaire plutôt qu'une ligne de commande à retrouver. Les deux se complètent très bien, un cron pour la routine, OliveTin pour l'exception.

Face à Portainer, la différence de périmètre est nette. Portainer gère le cycle de vie complet de tes conteneurs : images, volumes, réseaux, stacks Compose. OliveTin ne sait rien faire de tout ça nativement, il exécute juste les commandes que tu lui donnes, y compris des commandes Docker si tu les écris toi-même dans `config.yaml`. C'est plus bas niveau, mais plus flexible : rien n'empêche un bouton qui ne touche même pas à Docker.

Face à Cockpit, l'écart est similaire à celui avec Portainer sur le fond : Cockpit expose l'administration système dans son ensemble (stockage, réseau, comptes, logs), avec un module dédié aux conteneurs. OliveTin ne gère rien de système par défaut, il se contente d'afficher des boutons pour des commandes arbitraires que tu définis. Les deux peuvent très bien cohabiter sur le même serveur, chacun répondant à un besoin différent.

💡 À lire aussi : [Semaphore UI Docker : tes playbooks Ansible pilotés depuis une interface web](/semaphore-ui-docker-ansible-interface-web/), dans la même veine que cet article.

## Conclusion

OliveTin ne remplace ni ton terminal, ni ton système de supervision, ni ton reverse proxy. Ce qu'il fait, c'est combler l'écart entre « j'ai un script qui marche » et « quelqu'un d'autre peut l'utiliser sans me déranger ». Un fichier YAML, un conteneur, et tes commandes shell deviennent accessibles à qui tu veux, avec les bons garde-fous d'accès.

Si ton homelab a déjà trois scripts que tu lances à la main toutes les semaines, installer olivetin docker prend moins de temps que d'écrire cet article. Commence petit : une action, un bouton, un test, et ajoute le reste au fur et à mesure que tu identifies ce qui mérite vraiment un clic plutôt qu'un SSH.
