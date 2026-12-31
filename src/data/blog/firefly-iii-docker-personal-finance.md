---
title: "Firefly III Docker : budget par enveloppes, règles et import CSV"
description: "Firefly III docker : installe ce gestionnaire de budget open-source avec Compose, configure les enveloppes, les règles et l'import CSV de tes relevés."
pubDatetime: "2026-12-31T13:08:11+01:00"
modDatetime: "2026-12-31T08:00:00.000Z"
author: Brandon
tags:
  - auto-hebergement
  - base-de-donnees
  - sauvegarde
  - reverse-proxy
  - intermediaire
featured: false
draft: false
focusKeyword: firefly iii docker
faqs:
  - question: "Firefly III fonctionne-t-il sans le Data Importer ?"
    answer: "Oui. Tu peux saisir chaque transaction à la main ou passer par l'API REST. Le Data Importer n'est qu'un confort pour automatiser l'import CSV ou CAMT, il tourne dans un conteneur séparé pour des raisons de sécurité et de maintenance."
  - question: "Combien de RAM pour faire tourner Firefly III en Docker ?"
    answer: "Les prérequis officiels annoncent au moins 512 Mo de RAM disponible et 1 Go d'espace disque, en plus de ta base MariaDB ou PostgreSQL. Compte plus large si tu ajoutes le Data Importer et un reverse proxy sur la même machine."
  - question: "Je perds l'accès à mon compte administrateur, comment je fais ?"
    answer: "Tu peux relancer une procédure de réinitialisation de mot de passe via les commandes artisan exécutées dans le conteneur app, ou modifier directement la table des utilisateurs en base en dernier recours."
---
> 💡 **TL;DR**
> - Firefly III docker se déploie avec trois fichiers officiels : `docker-compose.yml`, `.env` et `.db.env`, prêt en une quinzaine de minutes
> - C'est un vrai outil de comptabilité en partie double (budgets, catégories, tags, règles, tirelires) et pas un simple tracker de dépenses comme Actual Budget
> - L'import de relevés bancaires passe par un second conteneur dédié, le Data Importer, qui lit tes fichiers CSV ou CAMT.053
> - Les règles de transaction catégorisent tout automatiquement une fois configurées, et je te montre comment les écrire
> - Tableau comparatif avec YNAB et Actual Budget, checklist de sauvegarde et dépannage courant inclus plus bas

## Firefly III docker : reprendre le contrôle de tes comptes sans payer d'abonnement

Tu as déjà ouvert ton appli bancaire en te demandant où était passée la moitié de ton salaire ? Moi oui, pendant des années. Le relevé te dit ce que tu as dépensé, jamais ce qu'il te reste à dépenser. Et quand t'as trois comptes, un livret et une carte de crédit pro, bon courage pour avoir une vue d'ensemble sans tableur bricolé le dimanche soir.

**Firefly III** règle ce problème différemment de la plupart des outils de budget grand public. C'est un gestionnaire de finances personnelles open-source et auto-hébergé, développé par James (connu sous le pseudo grumpydictator sur GitHub, aussi référencé sous JC5). Le code est publié sous licence AGPL-3.0, gratuit, sans version payante cachée derrière un mur de fonctionnalités. Contrairement à un simple carnet de dépenses, Firefly III tient une vraie comptabilité en partie double : chaque transaction a une source et une destination, chaque euro est tracé.

Dans mon [guide Actual Budget Docker](/actual-budget-docker-gestion-budget/), je recommandais cet outil pour sa simplicité et sa méthode d'enveloppes façon YNAB. Firefly III vise un public différent : celui qui veut du détail comptable, des règles d'automatisation poussées, et qui accepte une courbe d'apprentissage plus raide en échange. Si tu gères plusieurs comptes, des factures récurrentes et que tu veux des rapports fins par catégorie, c'est probablement l'outil qu'il te faut.

## Table des matières

## Firefly III vs YNAB vs Actual Budget : quel outil choisir

Les trois outils partagent une philosophie : chaque euro doit avoir un rôle précis. Mais l'exécution diverge fortement.

| Critère | Firefly III | Actual Budget | YNAB |
|---------|-------------|----------------|------|
| Prix | Gratuit (AGPL-3.0) | Gratuit (BSD-3-Clause) | Payant, abonnement cloud |
| Hébergement | Auto-hébergé uniquement | Auto-hébergé uniquement | Cloud obligatoire |
| Modèle | Comptabilité en partie double + budgets par période | Budget par enveloppes (zero-based) | Budget par enveloppes (zero-based) |
| Import bancaire | CSV, CAMT.052/053, connecteurs tiers via le Data Importer | OFX, QFX, QIF, CSV, GoCardless | Connecteurs US/UK/CA |
| Règles d'automatisation | Moteur de règles avancé (conditions multiples, actions enchaînées) | Règles simples par mot-clé | Règles simples |
| Tirelires / objectifs | Piggy banks avec date cible | Objectifs par catégorie | Objectifs par catégorie |
| Image Docker officielle | `fireflyiii/core` | `actualbudget/actual-server` | Aucune, SaaS uniquement |
| Complexité | Intermédiaire à avancée | Débutant | Débutant |

Ma lecture honnête : si tu veux juste un budget simple et une interface léchée, Actual Budget te servira plus vite. Si tu veux comprendre où va vraiment ton argent, avec des rapports par catégorie, des règles qui s'enchaînent et une vraie notion de double entrée comptable, Firefly III docker a plus de profondeur. YNAB reste hors course dès que tu veux garder tes données chez toi.

## Prérequis et installation de Firefly III docker avec Docker Compose

### Ce qu'il te faut avant de commencer

- Un serveur Linux avec Docker Engine et le plugin Compose installés
- Au moins 512 Mo de RAM disponibles et 1 Go d'espace disque libre, en plus de ta base de données
- Un reverse proxy (Caddy, Traefik ou Nginx Proxy Manager) si tu veux exposer l'interface en HTTPS
- Dix minutes tranquilles, le temps que la base de données termine ses migrations au premier démarrage

Firefly III officiel distribue trois fichiers séparés : le `docker-compose.yml`, un `.env` pour l'application et un `.db.env` pour la base. C'est volontairement découpé pour que tu puisses versionner le compose sans y coller tes secrets.

```bash
mkdir -p ~/firefly-iii && cd ~/firefly-iii
```

Voici un `docker-compose.yml` basé sur la structure officielle, avec MariaDB comme base de données :

```yaml
services:
  app:
    image: fireflyiii/core:latest
    container_name: firefly_iii_core
    restart: always
    volumes:
      - firefly_iii_upload:/var/www/html/storage/upload
    env_file: .env
    ports:
      - "80:8080"
    depends_on:
      - db
    networks:
      - firefly_iii

  db:
    image: mariadb:lts
    container_name: firefly_iii_db
    restart: always
    env_file: .db.env
    volumes:
      - firefly_iii_db:/var/lib/mysql
    networks:
      - firefly_iii

  cron:
    image: alpine
    container_name: firefly_iii_cron
    restart: always
    init: true
    env_file: .env
    command: >
      sh -c "apk add --no-cache tzdata curl &&
      echo \"0 3 * * * curl -s -H 'Authorization: Bearer $$STATIC_CRON_TOKEN' http://app:8080/api/v1/cron/$$STATIC_CRON_TOKEN\" > /etc/crontabs/root &&
      crond -f -l 2"
    depends_on:
      - app
    networks:
      - firefly_iii

volumes:
  firefly_iii_upload:
  firefly_iii_db:

networks:
  firefly_iii:
```

Dans `.env`, les variables qui comptent vraiment : `APP_KEY` (une chaîne aléatoire de 32 caractères qui chiffre tes sessions, à générer une fois et ne jamais perdre), `APP_URL` (l'adresse publique de ton instance), `DB_CONNECTION` réglé sur `mysql` pour MariaDB ou `pgsql` pour PostgreSQL, `TRUSTED_PROXIES` si tu passes par un reverse proxy, `TZ` pour ton fuseau horaire, et `STATIC_CRON_TOKEN`, un jeton de 32 caractères exactement que le conteneur `cron` utilise pour déclencher les tâches planifiées (factures récurrentes, règles automatiques) chaque nuit.

Le `.db.env` contient simplement les identifiants MariaDB : nom de la base, utilisateur, mot de passe, et le mot de passe root. Génère des valeurs fortes, ce fichier ne doit jamais traîner dans un dépôt Git public.

Lance la stack :

```bash
docker compose up -d
docker compose logs -f app
```

Attends le message qui confirme que l'installation est terminée, puis ouvre `http://ton-serveur` dans ton navigateur pour créer ton premier compte utilisateur.

Si tu gères déjà plusieurs stacks Compose sur ta machine et que jongler entre les dossiers commence à peser, jette un œil à [Dockge Docker : gérer tes stacks Compose depuis une interface web](/dockge-docker-gestionnaire-stacks-compose/). Ça évite de retaper des `cd` toute la journée pour relancer un service.

### Avec un reverse proxy Caddy

```caddyfile
budget.tondomaine.com {
    reverse_proxy localhost:80
}
```

N'oublie pas d'ajuster `TRUSTED_PROXIES=**` dans `.env` si Caddy tourne dans un autre conteneur, sinon Firefly III voit l'IP du proxy au lieu de la tienne dans les journaux de connexion.

## Budgets par enveloppes, comptes et règles de transaction

### Créer tes comptes et tes premières enveloppes

À la première connexion, Firefly III te propose un assistant de configuration. Crée d'abord tes comptes financiers (compte courant, livret, carte de crédit), en renseignant le solde de départ de chacun. Puis va dans l'onglet Budgets : c'est là que la logique d'enveloppes prend forme. Tu définis un montant disponible par période (mensuelle le plus souvent) pour chaque budget, "Courses", "Transport", "Loisirs", et Firefly III calcule en temps réel ce qu'il te reste à dépenser dans chacun.

La différence avec Actual Budget ou YNAB : Firefly III ne t'oblige pas à répartir 100 % de ton revenu dès le départ. Tu peux laisser de l'argent "non budgétisé" et l'assigner plus tard. Pratique si tu préfères garder une marge de manœuvre plutôt que de tout planifier au centime près.

### Catégories, tags et tirelires

Les catégories et les budgets sont deux notions distinctes dans Firefly III, ce qui perturbe souvent les nouveaux venus depuis Actual Budget. Le budget répond à "combien je peux dépenser", la catégorie répond à "dans quel type de dépense ça tombe". Une transaction au supermarché peut avoir le budget "Courses" et la catégorie "Alimentation", tandis qu'une autre au même endroit (achat d'un cadeau) garde le budget "Loisirs" avec la même catégorie "Alimentation" si tu y as acheté des chocolats.

Les tirelires (piggy banks) servent aux objectifs d'épargne : fonds d'urgence, vacances, apport immobilier. Tu leur assignes un montant cible et une date, et Firefly III te dit combien économiser chaque mois pour y arriver.

### Écrire des règles de transaction efficaces

C'est la fonctionnalité qui justifie à elle seule de passer du temps sur Firefly III docker plutôt que sur un outil plus simple. Dans l'onglet Rules, tu crées des groupes de règles avec des conditions multiples et des actions enchaînées :

- **Condition** : le nom du bénéficiaire contient "CARREFOUR" ou "LECLERC"
- **Action 1** : assigner la catégorie "Alimentation"
- **Action 2** : assigner le budget "Courses"
- **Action 3** : ajouter le tag "supermarché"

Une seule règle peut donc catégoriser, budgétiser et étiqueter en un passage, ce qu'Actual Budget fait en plusieurs règles séparées. Tu peux aussi déclencher des règles sur des montants ("si le montant dépasse 500 €, notifier"), des dates, ou des mots-clés dans la description. Une fois tes dix ou quinze règles principales posées, l'essentiel de ton import bancaire se catégorise tout seul.

⚠️ Attention à l'ordre des groupes de règles : Firefly III les applique dans l'ordre affiché, du haut vers le bas. Si deux règles se contredisent, c'est la première qui gagne. Range tes règles les plus spécifiques en haut.

## Importer tes relevés bancaires avec le Data Importer

Firefly III sépare volontairement l'import de données de l'application principale, pour des raisons de sécurité et de maintenance. Ça se fait via un second conteneur, le Data Importer, qui lit des fichiers CSV, des formats bancaires CAMT.052/053, ou se connecte à des fournisseurs tiers selon ta banque.

Ajoute ce service à ton compose, ou lance-le dans un dossier séparé :

```yaml
services:
  data-importer:
    image: fireflyiii/data-importer:latest
    container_name: firefly_iii_importer
    restart: always
    ports:
      - "8081:8080"
    environment:
      FIREFLY_III_URL: "http://app:8080"
      FIREFLY_III_ACCESS_TOKEN: "ton-jeton-personnel"
    networks:
      - firefly_iii

networks:
  firefly_iii:
    external: true
```

Le `FIREFLY_III_URL` pointe vers l'adresse interne du conteneur `app` sur le réseau Docker, pas vers ton nom de domaine public. Le `FIREFLY_III_ACCESS_TOKEN` est un Personal Access Token que tu génères dans Firefly III, section Profile > OAuth. Si tu préfères exposer le Data Importer derrière ton domaine public, ajoute une variable `VANITY_URL` distincte pour les redirections OAuth.

Une fois lancé, le Data Importer tourne sur le port 8081. Tu uploades ton fichier CSV exporté depuis ta banque, tu fais correspondre les colonnes (date, montant, libellé, compte) à l'assistant d'import, et tu valides. Les règles que tu as écrites plus haut s'appliquent automatiquement aux transactions importées.

Si tu archives aussi les PDF de tes relevés et factures à côté, ça vaut le coup de coupler ça avec [Paperless-ngx : votre bureau numérique auto-hébergé avec OCR](/paperless-ngx-docker-guide-auto-hebergement/). Tu gardes le CSV pour Firefly III et le PDF scanné dans Paperless-ngx, avec recherche en texte intégral sur les deux.

## Sauvegarde, mises à jour et dépannage courant

### Sauvegarder tes données financières

Tes données vivent dans deux endroits : le volume `firefly_iii_db` pour la base MariaDB, et le volume `firefly_iii_upload` pour les pièces jointes. Un dump SQL régulier suffit pour la base :

```bash
docker compose exec db mariadb-dump -u root -p firefly > backup-$(date +%Y%m%d).sql
```

Automatise ce dump avec une tâche cron côté hôte, et copie le résultat vers un stockage externe. Si tu veux une solution plus complète avec chiffrement et rétention automatique, j'en parle dans mes autres guides de sauvegarde auto-hébergée.

### Mettre à jour Firefly III

```bash
docker compose pull
docker compose up -d
```

Fais toujours un dump avant une mise à jour majeure (changement de version X vers X+1). Les migrations de base de données se lancent automatiquement au démarrage du conteneur `app`, mais un rollback est plus simple avec un backup frais sous la main.

### Le conteneur app redémarre en boucle

**Cause fréquente** : `APP_KEY` manquant ou mal formé dans `.env`. Génère-le avec `docker compose exec app php artisan key:generate --show` et colle la valeur retournée dans ton fichier `.env`, puis relance.

### Le Data Importer n'arrive pas à joindre Firefly III

**Cause fréquente** : `FIREFLY_III_URL` pointe vers ton nom de domaine public au lieu de l'adresse interne Docker (`http://app:8080`). Les deux conteneurs doivent partager le même réseau Docker pour communiquer en interne.

### Les montants importés sont faux (virgule vs point)

**Cause fréquente** : ton relevé bancaire français utilise la virgule comme séparateur décimal. Dans l'assistant du Data Importer, vérifie le format de nombre sélectionné avant de valider l'import, sinon 45,30 € devient 4530 €.

Pour suivre tout ça sans multiplier les `docker compose logs -f` dans dix terminaux différents, [Dozzle Docker : visionneuse de logs Docker en temps réel via web](/dozzle-docker-visionneuse-logs-web/) te donne une vue centralisée sur les trois conteneurs de la stack Firefly III, pratique pour repérer vite une erreur de migration au démarrage.

## Conclusion

Firefly III docker demande un peu plus d'investissement au démarrage qu'un simple tracker de dépenses. Trois fichiers de configuration, un conteneur séparé pour l'import, un moteur de règles qu'il faut prendre le temps d'apprendre. Mais une fois les dix premières règles posées et tes budgets définis, l'essentiel de ta comptabilité tourne tout seul, chaque transaction importée tombe dans la bonne case sans que tu y touches.

Si tu veux juste un budget simple pour ne plus finir à découvert, Actual Budget reste plus rapide à prendre en main. Si tu veux vraiment comprendre la structure de tes finances, avec des rapports détaillés et une vraie comptabilité en partie double chez toi plutôt que dans le cloud de quelqu'un d'autre, Firefly III vaut largement les dix minutes d'installation.

Ouvre ton terminal, crée ton dossier `~/firefly-iii`, et commence par les trois ou quatre règles qui couvrent 80 % de tes dépenses du mois. Le reste suivra.
