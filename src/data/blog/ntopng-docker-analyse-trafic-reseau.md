---
title: "ntopng Docker : voir qui consomme ta bande passante"
description: "ntopng Docker affiche en direct qui consomme ta bande passante : installation, interface, comparatif avec Wireshark et pièges à éviter."
pubDatetime: "2026-11-30T11:02:14+01:00"
modDatetime: "2026-11-29T08:00:00.000Z"
author: Brandon
tags:
  - reseau
  - docker
  - monitoring
  - intermediaire
featured: false
draft: false
focusKeyword: ntopng docker
faqs:
  - question: "ntopng Docker consomme combien de ressources sur un petit serveur ?"
    answer: "Ça dépend du débit réel à analyser et du nombre d'hôtes suivis. Sur un lien domestique classique, un conteneur avec 1 à 2 Go de RAM suffit largement. Surveille avec docker stats pendant quelques jours avant de dimensionner plus large."
  - question: "ntopng peut-il remplacer mon pare-feu ou mon routeur ?"
    answer: "Non. ntopng observe le trafic, il ne filtre ni ne route rien. Il te montre qui parle à qui et combien ça pèse, mais le blocage reste le travail de ton pare-feu ou de ton routeur."
  - question: "Pourquoi ntopng Docker n'affiche aucun hôte dans son interface ?"
    answer: "C'est presque toujours un problème d'interface réseau mal choisie ou de mode bridge au lieu de host. Vérifie l'interface avec ip -br a et relance le conteneur en --net=host sur la bonne carte."
---
> 💡 **TL;DR**
> - ntopng Docker analyse ton trafic réseau en temps réel et te montre quel hôte, quelle appli et quel protocole bouffe ta bande passante
> - Édité par ntop, la version Community est gratuite et open source sous licence GPLv3, avec nDPI pour la détection de protocole en couche 7
> - Contrairement à Wireshark qui capture et dissèque chaque paquet à la main, ntopng tourne en continu et donne une vue d'ensemble immédiate, sans fichier de capture à charger

## ntopng Docker : qu'est-ce que ça surveille réellement

Ton routeur te donne un débit global. Ton fournisseur d'accès te donne une facture. Entre les deux, il y a un angle mort énorme : qui, chez toi ou sur ton infra, consomme quoi. Un backup qui part en pleine journée, une appli qui tape sur une API à l'étranger en boucle, un conteneur qui sature l'interface sans que personne ne le voie venir. C'est exactement ce que ntopng Docker rend visible.

ntopng est développé par ntop, un projet open source qui existe depuis 1998 (ntop, la version historique, précède ntopng). L'outil écoute une interface réseau, décode le trafic protocole par protocole grâce à sa bibliothèque nDPI, et construit une vue en direct : hôtes actifs, flux, applications détectées, volumes par interface. Tout ça dans une interface web, sans tableau de bord à construire à la main.

Pour un homelab ou un petit réseau d'entreprise, le conteneur reste la méthode la plus propre pour tester ntopng Docker. Rien à compiler, rien à installer en dur sur l'hôte, et un `docker rm` suffit si l'essai ne convainc pas. C'est cette approche que je détaille ici, avec en prime le comparatif avec Wireshark que tout le monde se pose en découvrant l'outil.

## Table des matières

## ntopng vs Wireshark : deux outils, pas le même métier

La question revient à chaque fois qu'on présente ntopng Docker à quelqu'un qui connaît déjà Wireshark : pourquoi pas juste Wireshark ? Réponse courte : ce ne sont pas les mêmes usages, même si les deux lisent le même trafic.

Wireshark capture chaque paquet et te laisse l'inspecter octet par octet. C'est l'outil du diagnostic ponctuel : un bug TLS précis, une négociation DHCP qui échoue, un paquet malformé à comprendre. Tu lances une capture, tu l'arrêtes, tu l'analyses, puis tu fermes le fichier. Ce n'est pas pensé pour tourner des semaines en continu, et le fichier de capture grossit vite si tu oublies de l'arrêter.

ntopng fait l'inverse. Il tourne en permanence, agrège les flux au lieu de garder chaque paquet, et te donne une photo du réseau à n'importe quel moment : qui consomme, depuis quand, avec quel protocole. Tu n'ouvres pas un fichier de plusieurs gigaoctets pour savoir que ton serveur de sauvegarde a saturé le lien cette nuit, l'info est déjà dans le tableau de bord.

En pratique, les deux se complètent très bien. ntopng Docker repère l'hôte ou le flux suspect dans la masse, Wireshark zoome ensuite sur ce flux précis pour comprendre le détail. Utiliser Wireshark pour surveiller un réseau entier en continu, c'est possible en théorie, épuisant en pratique.

## Installer ntopng Docker étape par étape

L'image officielle maintenue par ntop s'appelle `ntop/ntopng` sur Docker Hub. Une image nightly séparée existe aussi si tu veux suivre le développement de près, mais pour un usage normal reste sur la version stable.

Avant de lancer le conteneur, identifie l'interface qui porte le trafic que tu veux observer :

```bash
ip -br a
```

Repère le nom de l'interface principale de ton hôte (souvent `eth0` ou `ens18` selon ta distribution), puis lance ntopng Docker en mode host :

```bash
docker run -d --name ntopng \
  --net=host \
  -v ntopng-data:/var/lib/ntopng \
  ntop/ntopng:latest -i eth0 -w 3000
```

Le `--net=host` est la partie qui compte le plus. Un conteneur en réseau bridge ne voit que son propre trafic interne, pas celui qui circule sur l'interface physique de ton hôte. Sans ce mode, ntopng Docker démarre très bien, affiche une interface vide, et tu passes du temps à chercher un bug qui n'existe pas. L'option `-i eth0` indique l'interface à capturer, remplace-la par la tienne. `-w 3000` fixe le port web, et le volume `ntopng-data` conserve l'historique entre deux redémarrages du conteneur.

Si tu possèdes une licence ntopng Pro ou Enterprise, monte-la en lecture seule :

```bash
docker run -d --name ntopng \
  --net=host \
  -v ntopng-data:/var/lib/ntopng \
  -v $(pwd)/ntopng.license:/etc/ntopng.license:ro \
  ntop/ntopng:latest -i eth0 -w 3000
```

En édition Community, ce montage n'est pas nécessaire : tout fonctionne sans fichier de licence. Une fois le conteneur lancé, rends-toi sur `http://<ip-de-ton-hote>:3000`. Les identifiants par défaut sont `admin` / `admin`, change le mot de passe dès la première connexion.

⚠️ Si ton hôte tourne déjà d'autres conteneurs exposés sur le port 3000, change le `-w` avant de lancer la commande plutôt qu'après : ntopng Docker ne réagit pas bien à un remap de port une fois démarré, un redémarrage propre du conteneur est plus simple.

## Lire l'interface : hôtes, flux, et qui bouffe ta bande passante

Une fois connecté, trois écrans suffisent pour répondre à la question qui t'a amené ici.

**Hosts** liste chaque machine détectée sur le réseau, avec le volume envoyé et reçu, triable en un clic. C'est l'écran qui répond directement à « qui consomme ma bande passante ». Un hôte qui grimpe en haut de la liste sans raison évidente mérite un clic pour voir le détail.

**Flows** montre chaque connexion active ou récente : IP source, IP destination, protocole détecté par nDPI, volume, durée. C'est là que tu vois qu'un hôte parle en HTTPS à une IP que tu ne reconnais pas, ou qu'un conteneur fait des requêtes DNS en boucle.

**Interfaces** donne la vue globale : débit entrant et sortant dans le temps, répartition par protocole applicatif. Utile pour repérer un pic récurrent, genre une sauvegarde qui démarre toutes les nuits à la même heure et sature le lien pendant une heure.

La détection de protocole, via nDPI, va plus loin qu'un simple numéro de port. Elle reconnaît l'application derrière le flux même sur un port inhabituel, ce qui distingue ntopng Docker d'un simple compteur de débit. Tu vois « Netflix » ou « SSH » plutôt qu'un vague « port 443 » ou « port 22 ».

Pour une vue complémentaire côté SNMP, plutôt orientée équipements réseau (switchs, routeurs, imprimantes) que flux applicatifs, [SNMPd Docker](/snmpd-docker-monitorer-reseau/) couvre un angle que ntopng ne traite pas directement.

## Alertes et limites de la version Community

ntopng Docker peut déclencher des alertes sur des seuils : volume anormal, nouvel hôte détecté, flux vers un pays inattendu. La configuration se fait depuis l'interface web, dans la section Alerts, sans redémarrer le conteneur.

La version Community couvre déjà beaucoup : visibilité temps réel, nDPI, alertes de base, séries temporelles, découverte réseau. Ce qui change avec les éditions payantes, Pro et Enterprise, c'est surtout l'historique long terme, les rapports exportables, l'authentification LDAP, et pour l'édition Enterprise le support SNMP étendu et la gestion d'identités avec VPN. Les tarifs listés sur la boutique officielle de ntop placent la licence Pro à 299,95 EUR et l'édition Enterprise à partir de 699,95 EUR, en licence perpétuelle avec un an de maintenance inclus.

Pour un homelab ou un petit réseau, la Community fait largement le travail. Les fonctions payantes visent surtout les parcs plus gros, avec plusieurs sites ou un vrai besoin de conformité sur la durée de rétention des données.

✅ Si tu documentes déjà ton réseau ailleurs, pense à croiser les données : ntopng Docker te dit qui consomme, mais c'est un outil comme [NetBox Docker](/netbox-docker-ipam-documentation-reseau/) qui te dit à qui appartient chaque adresse IP et pourquoi elle existe.

## Pièges fréquents avec ntopng Docker

- **Mode bridge au lieu de host.** C'est le piège numéro un, et il revient dans presque tous les retours sur ntopng Docker : le conteneur tourne, l'interface web répond, mais la liste des hôtes reste vide. Le réseau par défaut de Docker isole le conteneur du trafic réel de l'hôte.
- **Mauvaise interface passée en `-i`.** Sur une machine avec plusieurs cartes (filaire, Wi-Fi, VPN), capturer la mauvaise ne donne aucune erreur visible, juste un flux incomplet ou vide. Recroise toujours avec `ip -br a` et avec le trafic que tu sais actif.
- **Volume de données non persisté.** Sans le volume `/var/lib/ntopng`, tu perds l'historique à chaque recréation du conteneur. Les séries temporelles redémarrent de zéro, ce qui complique la lecture des tendances sur plusieurs semaines.
- **Confondre détection et blocage.** ntopng Docker voit et journalise, il ne coupe rien. Pour agir automatiquement sur un comportement détecté, il faut coupler avec un pare-feu ou un outil de réaction, pas attendre que ntopng le fasse à ta place.
- **DNS non couvert.** ntopng voit les requêtes DNS passer, mais ne filtre pas les domaines. Si une partie de ton problème de bande passante vient de pub ou de trafic indésirable au niveau DNS, [Pi-hole Docker](/pihole-v6-docker-bloqueur-pubs-reseau/) complète ntopng sur cet axe précis.

💡 Pour centraliser les métriques de ntopng et d'autres services dans un seul écran, [Glance Docker](/glance-docker-dashboard-homelab/) fait un bon tableau de bord d'accueil pour ton homelab.

💡 À lire aussi : [NetAlertX Docker : savoir en continu qui est connecté à ton réseau](/netalertx-docker-surveillance-reseau/), dans la même veine que cet article.

## Conclusion

ntopng Docker répond à une question simple et mal couverte par la plupart des outils réseau grand public : qui consomme quoi, maintenant, sur mon réseau. L'édition Community, gratuite et open source, couvre déjà l'essentiel pour un homelab ou une petite infra, et le conteneur officiel se lance en une commande une fois l'interface réseau identifiée et le mode host activé.

Il ne remplace pas Wireshark pour le diagnostic fin paquet par paquet, et il ne remplace pas ton pare-feu pour le blocage. Il occupe sa propre case : la visibilité continue, celle qui te permet de repérer le problème avant qu'un utilisateur ne vienne se plaindre que « le réseau est lent ».
