---
title: "Frigate Docker : vidéosurveillance avec détection d'objets locale"
description: "Installe Frigate Docker pour une vidéosurveillance NVR open source avec détection d'objets locale, sans cloud ni abonnement caméra."
pubDatetime: "2026-12-06T11:02:18+01:00"
modDatetime: "2026-12-05T08:00:00.000Z"
author: Brandon
tags:
  - auto-hebergement
  - docker
  - monitoring
  - stockage
  - intermediaire
featured: false
draft: false
focusKeyword: frigate docker
faqs:
  - question: "Combien de RAM et de CPU faut-il pour faire tourner Frigate Docker ?"
    answer: "Sans détection GPU, Frigate sature vite un CPU dès 3-4 caméras. Avec un Coral ou un GPU en accélération matérielle, le CPU ne fait plus que le décodage et la RAM reste raisonnable, de l'ordre de quelques centaines de Mo plus le shm_size défini dans ton compose."
  - question: "Faut-il absolument un GPU ou un Coral pour la détection d'objets ?"
    answer: "Non, Frigate tourne en pur CPU avec le détecteur openvino ou cpu, mais le nombre d'images analysées par seconde chute fort. Un Coral USB à prix raisonnable ou un iGPU Intel avec QuickSync changent complètement l'expérience dès 2-3 caméras."
  - question: "Les flux et enregistrements Frigate sortent-ils vers internet ?"
    answer: "Non, par défaut tout reste local : décodage, inférence, stockage. Seul Frigate+ (optionnel et payant) envoie des images vers le cloud de l'éditeur pour entraîner des modèles personnalisés, et tu peux l'ignorer complètement."
---
> 💡 **TL;DR**
> - Frigate Docker transforme tes flux RTSP existants en NVR avec détection d'objets locale, zéro cloud, zéro abonnement obligatoire
> - L'image officielle `ghcr.io/blakeblackshear/frigate` tourne derrière un simple `docker-compose.yml`, avec Coral USB ou GPU en option pour accélérer l'inférence
> - Zones, masques et filtres par type d'objet réduisent les fausses alertes et l'intégration Home Assistant arrive quasi gratuitement via MQTT

## Frigate Docker : la vidéosurveillance qui reste chez toi

Tu as des caméras IP qui filment ton jardin, ton garage ou l'entrée de ton local technique, et jusqu'ici elles balancent leur flux vers une appli propriétaire qui te demande un abonnement pour garder plus de 3 jours d'historique. Bon, on va pas se mentir, c'est le modèle économique classique du matériel de surveillance grand public : le capteur est presque donné, l'historique cloud est le vrai produit.

Frigate casse ce modèle. C'est un NVR (Network Video Recorder) open source qui tourne dans un conteneur Docker, qui analyse tes flux avec un modèle de détection d'objets, et qui ne t'envoie aucune facture mensuelle. Le projet est maintenu par Blake Blackshear sous licence MIT, l'image Docker est publiée sur `ghcr.io/blakeblackshear/frigate`, et une release majeure (0.18) est sortie en septembre 2026 avec une configuration pilotable entièrement depuis l'interface web. La détection, l'enregistrement et le stockage restent sur ta machine. Le vrai confort, c'est que Frigate ne se contente pas d'enregistrer en continu : il sait reconnaître une personne, une voiture, un chien ou un paquet, et il ne te notifie que quand ça compte vraiment.

## Table des matières

## Pourquoi Frigate Docker plutôt qu'une caméra cloud propriétaire

La vraie question c'est : pourquoi s'embêter avec Docker et un fichier YAML quand une caméra connectée se configure en 5 minutes depuis une appli mobile ? Parce que le confort initial cache trois problèmes qui finissent toujours par te rattraper.

D'abord la détection côté caméra, dans le meilleur des cas, repose sur des modèles génériques mal calibrés : tu reçois une alerte « mouvement détecté » à chaque feuille qui bouge ou chaque reflet de phare. Ensuite l'historique complet de tes vidéos vit sur un serveur qui n'est pas le tien, avec les conditions d'utilisation qui vont avec. Et enfin, le jour où le fabricant arrête le support ou change sa politique de prix, ton matériel redevient une caméra IP basique, privée de tout le traitement intelligent qui justifiait l'achat.

Frigate Docker inverse ces trois points :

- **Détection fine par objet** : tu dis à Frigate de ne suivre que les personnes et les véhicules sur telle caméra, et d'ignorer le reste
- **Stockage 100 % local** : tes clips vivent dans un dossier que tu contrôles, avec la rétention que tu choisis
- **Compatibilité large** : n'importe quelle caméra qui expose un flux RTSP fonctionne, pas besoin d'une marque précise
- **Intégration Home Assistant native** : les détections deviennent des capteurs et des automatisations possibles

Chez moi, c'est passé de « notification à 3h du matin parce qu'un chat traverse le jardin » à « notification uniquement quand une personne entre dans la zone de l'allée ». La différence de confort au quotidien est énorme, et ça ne coûte rien de plus que l'électricité du serveur qui fait tourner le conteneur.

## Le docker-compose.yml pour Frigate Docker

Avant de lancer quoi que ce soit, prévois un serveur Linux (Debian ou Ubuntu font très bien l'affaire), Docker et Docker Compose installés, et surtout de l'espace disque : les enregistrements vidéo bouffent vite plusieurs dizaines de Go par caméra et par semaine selon la résolution choisie.

Voici la base que j'utilise, volontairement simple pour démarrer :

```yaml
services:
  frigate:
    container_name: frigate
    image: ghcr.io/blakeblackshear/frigate:stable
    restart: unless-stopped
    stop_grace_period: 30s
    shm_size: "512mb"
    devices:
      - /dev/dri/renderD128:/dev/dri/renderD128
    volumes:
      - /etc/localtime:/etc/localtime:ro
      - ./config:/config
      - ./storage:/media/frigate
      - type: tmpfs
        target: /tmp/cache
        tmpfs:
          size: 1000000000
    ports:
      - "8971:8971"
      - "8554:8554"
      - "8555:8555/tcp"
      - "8555:8555/udp"
    environment:
      - TZ=Europe/Paris
```

Quelques points qui comptent vraiment :

- **`shm_size`** : la valeur par défaut de Docker (64 Mo) est trop basse. Frigate utilise la mémoire partagée pour faire transiter les images entre processus, et une valeur trop faible plante le conteneur avec une erreur `Bus error`. 512 Mo convient pour démarrer avec 2 à 3 caméras en résolution raisonnable, à augmenter si tu en ajoutes
- **Le port `8971`** donne accès à l'interface web et à l'API, désormais protégées par une authentification intégrée
- **Le port `8554`** sert le flux RTSP relayé par go2rtc, pratique si tu veux rebrancher ce flux ailleurs (Home Assistant, un second NVR, une appli mobile)
- **`/dev/dri/renderD128`** correspond au GPU Intel intégré pour le décodage matériel, à adapter ou retirer selon ton matériel (on y revient juste après)

Si tu gères déjà plusieurs stacks Compose sur ton serveur, inutile de rester sur un simple `docker compose up -d` en SSH à chaque modification. [Dockge](/dockge-docker-gestionnaire-stacks-compose/) permet d'éditer et de relancer ce fichier depuis une interface web, ce qui devient confortable le jour où tu ajoutes une quatrième ou cinquième caméra et que tu dois retoucher la config régulièrement.

Une fois le fichier prêt :

```bash
mkdir -p frigate/config frigate/storage
cd frigate
docker compose up -d
```

Au premier démarrage, le conteneur crée un fichier `config.yaml` minimal dans `./config`. C'est ce fichier qu'on va remplir maintenant.

## Configurer la détection d'objets dans config.yaml

Le fichier de configuration est le cœur de Frigate Docker. C'est là que tu déclares tes caméras, les objets à suivre, et le comportement d'enregistrement. Un exemple pour une caméra d'entrée :

```yaml
detectors:
  cpu1:
    type: cpu
    num_threads: 3

cameras:
  entree:
    ffmpeg:
      inputs:
        - path: rtsp://utilisateur:motdepasse@192.168.1.50:554/stream1
          roles:
            - detect
            - record
    detect:
      width: 1280
      height: 720
      fps: 5
    objects:
      track:
        - person
        - car
        - dog
      filters:
        person:
          min_score: 0.6
          threshold: 0.7
    record:
      enabled: true
      retain:
        days: 3
        mode: motion
      alerts:
        retain:
          days: 14
    snapshots:
      enabled: true
      retain:
        default: 14
```

Les champs qui changent vraiment le comportement :

- **`objects.track`** : limite la liste aux objets qui t'intéressent réellement. Suivre 40 catégories par défaut gaspille du calcul pour rien, surtout en CPU
- **`filters.person.min_score` et `threshold`** : montent la barre de confiance avant qu'un objet soit retenu comme détection valide. Si tu reçois trop de faux positifs sur une caméra mal cadrée, c'est le premier réglage à relever
- **`record.retain.mode: motion`** : ne garde que les segments avec mouvement en rétention longue, le reste du flux continu est purgé plus vite. Ça change énormément le volume de stockage consommé
- **`detect.fps`** : 5 images par seconde suffisent largement pour de la détection, pas besoin d'analyser 25 ou 30 images par seconde. L'enregistrement, lui, continue au débit natif du flux

⚠️ Le détecteur `cpu` fonctionne mais reste lent. Dès que tu ajoutes une deuxième ou troisième caméra, le temps d'inférence par image grimpe et la détection prend du retard sur le flux réel. C'est le signe qu'il est temps de regarder l'accélération matérielle.

## Accélération matérielle : GPU, Coral et pourquoi ça change tout

Le décodage vidéo et la détection d'objets sont deux calculs distincts, et chacun bénéficie d'un type d'accélération différent.

**Pour le décodage matériel** (transformer le flux H.264/H.265 en images exploitables sans saturer le CPU), un GPU Intel intégré avec QuickSync suffit largement. Tu passes `/dev/dri/renderD128` en `devices` dans le compose, comme dans l'exemple plus haut, et tu actives `hwaccel_args` côté ffmpeg dans la config Frigate Docker selon ta génération de CPU.

**Pour l'inférence de détection d'objets**, plusieurs options cohabitent :

- **Coral USB ou PCIe** (Google) : un petit accélérateur dédié, peu coûteux, qui traite l'inférence en quelques millisecondes par image sans toucher au CPU. C'est l'option la plus répandue dans la communauté Frigate pour un budget serré
- **GPU Nvidia** : via l'image `stable-tensorrt` et le runtime `nvidia` de Docker, utile si tu as déjà une carte graphique dans ton serveur pour d'autres usages (transcodage Jellyfin, par exemple)
- **GPU AMD** : via l'image `stable-rocm`
- **CPU pur avec OpenVINO** : sur un CPU Intel récent, le détecteur `openvino` tire parti du GPU intégré pour l'inférence sans accélérateur externe, une option correcte si tu ne veux pas acheter de matériel supplémentaire

✅ Mon setup tourne avec un Coral USB sur un mini-PC avec iGPU Intel : le GPU gère le décodage, le Coral gère la détection, et le CPU reste quasiment inactif même avec 4 caméras actives en simultané. C'est la combinaison la plus citée dans la communauté parce qu'elle sépare bien les deux charges de travail.

Pour suivre si le conteneur tient la charge sans attendre que l'interface Frigate Docker affiche un souci, garder un œil sur les logs aide. [Dozzle](/dozzle-docker-visionneuse-logs-web/) affiche les logs de tous tes conteneurs en direct dans un navigateur, plus pratique qu'un `docker logs -f frigate` répété à chaque redémarrage de caméra.

## Zones, masques et fausses alertes

Une fois la détection d'objets fonctionnelle, le vrai travail de réglage commence : réduire les notifications inutiles sans rater les vraies.

**Les masques de mouvement** excluent des zones de l'image où le mouvement ne doit jamais déclencher d'analyse : une rue passante en arrière-plan, un arbre qui bouge au vent, l'horloge d'un visiocasque de voisin qui clignote. Tu définis des polygones en coordonnées relatives directement depuis l'éditeur visuel de l'interface Frigate Docker, pas besoin de calculer les pixels à la main.

**Les zones** vont plus loin : elles définissent une portion précise de l'image où une détection doit se produire pour compter. Exemple concret, l'allée devant ton garage :

```yaml
cameras:
  entree:
    zones:
      allee:
        coordinates: 0.1,0.8,0.5,0.8,0.5,1.0,0.1,1.0
        objects:
          - person
          - car
```

Avec cette zone, une personne qui traverse l'arrière-plan du jardin sans jamais entrer dans l'allée ne génère aucune alerte. Seule une détection dans ce polygone précis compte. C'est la différence entre « quelque chose a bougé » et « quelqu'un est entré par l'allée », et c'est exactement ce qui rend une alerte réellement utile plutôt qu'un bruit de fond qu'on finit par ignorer.

## Stockage, rétention et intégration Home Assistant

Le stockage est le vrai coût caché d'un NVR local. Avec `record.retain.mode: motion` et une rétention de 3 à 7 jours sur le flux continu, plus 14 à 30 jours sur les événements avec détection, une caméra 1080p consomme en général entre 5 et 15 Go par semaine selon l'activité de la scène. Prévois large, un disque qui se remplit silencieusement en arrière-plan est le genre de panne qu'on découvre toujours trop tard.

Pour parcourir ces clips autrement que via l'interface Frigate Docker, par exemple depuis un téléphone ou un autre poste, [Filestash](/filestash-docker-navigateur-fichiers-web/) ouvre le dossier `storage` monté par le conteneur comme un gestionnaire de fichiers web classique, avec prévisualisation vidéo directement dans le navigateur.

**Côté Home Assistant**, l'intégration passe par MQTT. Ajoute un broker Mosquitto à ta stack, active `mqtt` dans `config.yaml` de Frigate en pointant vers ce broker, puis installe l'intégration officielle Frigate dans Home Assistant. Chaque caméra devient automatiquement une entité caméra, chaque objet suivi devient un capteur binaire, et tu peux déclencher une automatisation du type « si une personne est détectée dans la zone allée après le coucher du soleil, allume la lumière extérieure et envoie une notification ». C'est là que la détection d'objets locale prend tout son sens : pas de latence cloud, pas de dépendance à un service tiers pour une alerte qui doit arriver en quelques secondes.

Un dernier point sur le coût : Frigate Docker lui-même est entièrement gratuit et open source. Frigate+ est une offre séparée et optionnelle, environ 50 $ par an, qui permet d'envoyer tes propres images pour entraîner des modèles de détection personnalisés plus précis sur ton matériel et ton environnement spécifique. Elle n'est utile que si les modèles par défaut ratent trop de détections sur tes caméras, et tu peux ignorer complètement cette option sans perdre aucune fonctionnalité de base.

## Conclusion

Frigate Docker, c'est le genre de projet qui change concrètement ton rapport à la vidéosurveillance : tu passes d'un flux brut qu'il faut survoler manuellement à des événements qualifiés, filtrés par zone et par type d'objet, qui restent chez toi du premier au dernier octet. L'installation Docker tient en un fichier compose et un fichier de config, et le vrai investissement de temps se fait sur le réglage des zones, des masques et de l'accélération matérielle.

Spoiler : ça va marcher, mais prévois une soirée pour affiner les zones plutôt qu'une demi-heure. C'est ce réglage fin, pas l'installation elle-même, qui fait la différence entre un NVR qui te notifie pour rien et un système sur lequel tu peux vraiment compter.
