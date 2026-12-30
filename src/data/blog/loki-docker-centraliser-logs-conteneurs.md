---
title: "Grafana Loki Docker : centraliser les logs de tes conteneurs avec LogQL"
description: "Loki Docker pas à pas : centraliser les logs de tes conteneurs, interroger avec LogQL, et pourquoi Promtail est remplacé par Grafana Alloy."
pubDatetime: "2026-12-30T11:03:33+01:00"
modDatetime: "2026-12-29T08:00:00.000Z"
author: Brandon
tags:
  - docker
  - monitoring
  - dashboard
  - intermediaire
featured: false
draft: false
focusKeyword: loki docker
faqs:
  - question: "Loki Docker consomme combien de RAM sur un homelab ?"
    answer: "Pour une dizaine de conteneurs, compte 150 à 300 Mo pour Loki et autant pour Alloy. Ça grimpe avec la rétention et le volume de logs ingérés par jour."
  - question: "Promtail est mort, dois-je migrer tout de suite ?"
    answer: "Promtail fonctionne encore sur les installations existantes, mais il n'est plus maintenu depuis mars 2026. Pour un nouveau déploiement, pars directement sur Grafana Alloy."
  - question: "LogQL remplace-t-il complètement grep sur mes fichiers de logs ?"
    answer: "Oui pour la recherche multi-conteneurs et les filtres par label, non pour le debug fin d'un seul fichier où `grep` reste plus rapide à lancer."
---
> 💡 **TL;DR**
> - Loki Docker, c'est Grafana Loki + un collecteur (Grafana Alloy, plus Promtail qui lui a pris sa place) pour centraliser les logs de tous tes conteneurs dans une seule interface
> - LogQL te permet de filtrer par label, par conteneur, par motif texte, sans jamais `ssh` sur trois serveurs pour comparer des fichiers
> - Promtail est en fin de vie depuis le 2 mars 2026, donc on configure directement Alloy pour un déploiement neuf
> - Stack 100 % open source, gratuite en auto-hébergement, et déployable en Docker Compose en moins de 20 minutes

## Loki Docker : pourquoi centraliser les logs de tes conteneurs

Tu as combien de services qui tournent sur ton serveur en ce moment ? Chez moi c'est une bonne trentaine de conteneurs. Reverse proxy, base de données, apps auto-hébergées, jobs de sauvegarde. Le jour où un truc casse, la vraie question c'est : dans quel conteneur ça merde, et depuis quand ?

![Tableau de bord Grafana affichant le flux de logs centralisé de tous les conteneurs Docker et le nombre d'erreurs par minute](loki-docker-centraliser-logs-conteneurs-1.webp)

Sans outil centralisé, tu fais `docker logs nom_du_conteneur` un par un, tu scrolles, tu compares des timestamps à la main. Ça marche à trois conteneurs. Ça devient ingérable à trente.

C'est exactement le problème que Loki Docker résout. Grafana Loki est un système d'agrégation de logs développé par Grafana Labs, pensé pour être léger : contrairement à Elasticsearch, il n'indexe pas le contenu complet de chaque ligne, seulement des labels (nom du conteneur, service, niveau de log). Résultat : une empreinte disque et mémoire bien plus légère pour un usage homelab ou petite infra.

Le combo classique :

- **Loki** : stocke les logs et les indexe par label
- **Un collecteur** (Grafana Alloy aujourd'hui, Promtail hier) : lit les logs de chaque conteneur et les pousse vers Loki
- **Grafana** : affiche tout ça dans une interface web, avec LogQL pour interroger

Si tu as déjà mis en place du [monitoring avec Prometheus et Grafana](/grafana-prometheus-docker-monitoring-pro/), bonne nouvelle : Loki s'intègre dans le même Grafana. Pas besoin d'un second dashboard, pas besoin d'apprendre un nouvel outil de visu. Juste une nouvelle source de données à ajouter.

## Table des matières

## Loki, Alloy et LogQL : la stack en bref

Avant de copier du YAML, pose les bases. Trois briques, trois rôles bien distincts :

**Loki** reçoit les flux de logs, les range par label, et les stocke dans un système de fichiers ou un object storage (S3, MinIO). Il est sous licence AGPLv3, open source, et la version auto-hébergée est gratuite. Grafana Labs propose aussi une offre cloud managée avec un palier gratuit limité en volume mensuel, mais ce n'est pas ce qui nous intéresse ici : on reste 100 % auto-hébergé.

**Grafana Alloy** est le collecteur officiel. Il tourne sur ta machine (ou en sidecar Docker), lit les logs des conteneurs via le socket Docker, ajoute des labels (nom du conteneur, image, projet Compose) et pousse le tout vers Loki. Alloy ne fait pas que des logs : il peut aussi scraper des métriques Prometheus et des traces, ce qui en fait un agent unique pour toute ton observabilité.

**LogQL** est le langage de requête. Si tu as déjà touché à PromQL pour interroger Prometheus, tu reconnaîtras la syntaxe. Une requête LogQL de base ressemble à ça :

```logql
{container="paperless-ngx"} |= "error"
```

Ça veut dire : tous les logs du conteneur `paperless-ngx` qui contiennent le mot `error`. Simple, lisible, et tu peux empiler les filtres.

## Promtail est en fin de vie : ce qui change pour toi

Si tu as déjà lu un tuto Loki Docker datant d'avant 2026, il te parle sûrement de Promtail comme collecteur par défaut. C'est devenu faux. Grafana a officiellement mis fin à Promtail le 2 mars 2026 : plus de correctifs, plus de nouvelles fonctionnalités, tout le développement se concentre désormais sur Alloy.

⚠️ Si tu as un Promtail qui tourne déjà en prod, pas de panique, rien ne casse du jour au lendemain. Mais pour un déploiement neuf, partir sur Promtail en 2026 n'a plus de sens : tu repars avec un outil qui ne recevra plus jamais de mise à jour.

La bonne nouvelle, c'est que la migration est balisée. Grafana fournit un outil de conversion qui transforme une config Promtail existante en config Alloy :

```bash
docker run --rm -v $(pwd):/config grafana/alloy:latest \
  convert --source-format=promtail \
  --output /config/config.alloy /config/promtail-config.yaml
```

Pour ce tutoriel, on part directement sur Alloy. Pas de dette technique à gérer plus tard, et la config Alloy est en réalité plus lisible que l'ancien YAML de Promtail une fois qu'on a pris le coup de main.

## Installer Loki avec Docker Compose

Direction un dossier dédié, par exemple `~/loki-stack/`. Tu y crées ce `docker-compose.yml` :

```yaml
services:
  loki:
    image: grafana/loki:3.7.11
    container_name: loki
    restart: unless-stopped
    ports:
      - "3100:3100"
    volumes:
      - ./loki-config.yaml:/etc/loki/local-config.yaml
      - loki_data:/loki
    command: -config.file=/etc/loki/local-config.yaml
    networks:
      - logging

  alloy:
    image: grafana/alloy:latest
    container_name: alloy
    restart: unless-stopped
    volumes:
      - ./config.alloy:/etc/alloy/config.alloy
      - /var/run/docker.sock:/var/run/docker.sock:ro
      - /var/lib/docker/containers:/var/lib/docker/containers:ro
    command: run --server.http.listen-addr=0.0.0.0:12345 /etc/alloy/config.alloy
    ports:
      - "12345:12345"
    depends_on:
      - loki
    networks:
      - logging

  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    restart: unless-stopped
    environment:
      - GF_SECURITY_ADMIN_USER=admin
      - GF_SECURITY_ADMIN_PASSWORD=change-moi-stp
    ports:
      - "3000:3000"
    volumes:
      - grafana_data:/var/lib/grafana
    depends_on:
      - loki
    networks:
      - logging

volumes:
  loki_data:
  grafana_data:

networks:
  logging:
    driver: bridge
```

⚠️ Change `GF_SECURITY_ADMIN_PASSWORD` avant de lancer quoi que ce soit. Un mot de passe par défaut sur une interface exposée, c'est une porte ouverte.

Le fichier `loki-config.yaml` minimal pour un usage homelab (stockage local, pas de clustering) :

```yaml
auth_enabled: false

server:
  http_listen_port: 3100

common:
  path_prefix: /loki
  storage:
    filesystem:
      chunks_directory: /loki/chunks
      rules_directory: /loki/rules
  replication_factor: 1
  ring:
    kvstore:
      store: inmemory

schema_config:
  configs:
    - from: 2024-01-01
      store: tsdb
      object_store: filesystem
      schema: v13
      index:
        prefix: index_
        period: 24h

limits_config:
  retention_period: 720h
```

La ligne `retention_period: 720h` te donne 30 jours de rétention. Ajuste selon ton espace disque : des logs verbeux sur une dizaine de conteneurs, ça grossit vite.

Lance la stack :

```bash
docker compose up -d
```

## Collecter les logs des conteneurs avec Grafana Alloy

Maintenant le fichier `config.alloy`, celui qui définit comment Alloy lit les conteneurs et pousse vers Loki :

![Interface de débogage de Grafana Alloy listant les composants discovery.docker et loki.source.docker avec un état de santé sain](loki-docker-centraliser-logs-conteneurs-2.webp)

![Page de configuration de la source de données Loki dans Grafana, provisionnée automatiquement avec l'URL http://loki:3100](loki-docker-centraliser-logs-conteneurs-3.webp)

```alloy
discovery.docker "containers" {
  host = "unix:///var/run/docker.sock"
}

discovery.relabel "containers" {
  targets = discovery.docker.containers.targets

  rule {
    source_labels = ["__meta_docker_container_name"]
    regex         = "/(.*)"
    target_label  = "container"
  }

  rule {
    source_labels = ["__meta_docker_container_log_stream"]
    target_label  = "stream"
  }
}

loki.source.docker "default" {
  host       = "unix:///var/run/docker.sock"
  targets    = discovery.docker.containers.targets
  relabel_rules = discovery.relabel.containers.rules
  forward_to = [loki.write.default.receiver]
}

loki.write "default" {
  endpoint {
    url = "http://loki:3100/loki/api/v1/push"
  }
}
```

Ce bloc fait trois choses : il découvre tous les conteneurs Docker du host, il ajoute le nom du conteneur et le flux (`stdout`/`stderr`) comme labels, puis il pousse tout vers Loki.

Redémarre Alloy pour prendre en compte le fichier :

```bash
docker compose restart alloy
```

Va sur `http://IP_SERVEUR:12345` pour voir l'interface de debug d'Alloy. Si `loki.source.docker` affiche un statut sain et que des cibles apparaissent dans `discovery.docker`, tu es bon.

✅ Ajoute Loki comme source de données dans Grafana : **Connections → Data sources → Add data source → Loki**, URL `http://loki:3100`, Save & Test. Si ça passe au vert, direction **Explore** pour commencer à chercher dans tes logs.

Si ton homelab tourne plusieurs apps critiques comme [Ollama + Open WebUI](/ollama-open-webui-docker-ia-locale/) ou [Paperless-ngx](/paperless-ngx-docker-guide-auto-hebergement/), c'est maintenant que ça devient intéressant : tous leurs logs arrivent dans la même interface, avec les mêmes labels cohérents.

## Les requêtes LogQL qui servent vraiment

LogQL se découpe en deux temps : un sélecteur de flux (les labels), puis des filtres. Voici les requêtes que j'utilise le plus souvent sur mon setup Loki Docker.

Tous les logs d'un conteneur précis :

```logql
{container="2fauth"}
```

Filtrer sur un mot-clé, insensible à la casse :

```logql
{container="vikunja"} |~ "(?i)error"
```

Compter le nombre d'erreurs par minute sur les cinq dernières minutes, pratique pour une alerte Grafana :

```logql
sum(count_over_time({container="listmonk"} |= "error" [5m]))
```

Extraire un champ JSON si ton conteneur log en JSON structuré (beaucoup d'apps modernes le font) :

```logql
{container="redis"} | json | level="error"
```

Comparer plusieurs conteneurs d'un coup avec une regex sur le label :

```logql
{container=~"penpot.*"}
```

C'est là que Loki Docker gagne par rapport à `docker logs` : tu peux regrouper, filtrer, extraire des champs, sans jamais quitter le navigateur. Et comme les requêtes se sauvegardent en dashboard, tu construis petit à petit ton propre centre de contrôle.

💡 Astuce : crée un panel Grafana en mode "Logs" avec la requête `{job="docker"}` tout court. Tu obtiens un flux temps réel de tous les conteneurs, trié par timestamp, exactement comme un `docker compose logs -f` géant mais filtrable.

## Dépannage : les pannes classiques

**Alloy ne remonte aucun log.** Vérifie que le socket Docker est bien monté en lecture seule dans le conteneur Alloy, et que `discovery.docker` cible le bon host dans le fichier `.alloy`. Un oubli de montage du socket est la cause numéro un.

**Grafana affiche "no data" dans Explore.** Teste la data source avec Save & Test. Si ça échoue, vérifie que les deux conteneurs sont bien sur le même réseau Docker (`logging` dans notre compose) et que l'URL utilise le nom du service, pas `localhost`.

**Les timestamps des logs sont décalés.** Loki rejette les entrées trop anciennes ou dans le futur par rapport à l'horloge du serveur. Si ton host dérive, les logs d'un conteneur peuvent carrément disparaître silencieusement. Un [serveur NTP comme Chrony en Docker](/chrony-docker-serveur-ntp-homelab/) réglé correctement évite ce genre de surprise, et c'est souvent la cause oubliée quand "la moitié des logs n'arrive pas".

**La base Loki grossit trop vite.** Réduis `retention_period` dans `loki-config.yaml`, ou exclue les conteneurs les plus verbeux (jobs de sauvegarde, health checks) via une règle de relabeling dans Alloy qui les `drop`.

**Le conteneur Loki redémarre en boucle.** Regarde `docker logs loki` : neuf fois sur dix, c'est un chemin de volume incohérent entre `path_prefix` dans la config et le volume monté dans le compose.

## Conclusion

Loki Docker, c'est le genre de setup qui ne paraît pas indispensable jusqu'au jour où un conteneur plante à 3h du matin et où tu dois comprendre pourquoi en cherchant dans douze fichiers de logs différents. Une fois en place, tu ne reviens pas en arrière.

Le setup de base tourne en moins de 20 minutes avec Docker Compose. Passe sur Alloy directement, Promtail n'a plus d'avenir depuis mars 2026. Ajoute tes labels, construis deux ou trois dashboards Grafana avec des requêtes LogQL qui comptent les erreurs par service, et configure une alerte sur les pics anormaux.

Bon, on va pas se mentir : la vraie valeur de Loki Docker ne se voit pas le premier jour, mais le jour où elle t'évite une heure de recherche dans des logs éparpillés sur dix conteneurs différents.
