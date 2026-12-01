---
title: "Proxmox VE 9.3 : migrer un cluster à deux nœuds"
description: "Passer les deux nœuds de mon cluster homelab en Proxmox VE 9.3 : sauvegardes vérifiées, simulations apt, unité systemd et Vault scellé au retour."
pubDatetime: "2026-12-01T13:02:10+01:00"
author: Brandon
tags:
  - homelab
  - sysadmin
  - sauvegarde
  - monitoring
  - intermediaire
featured: false
draft: false
focusKeyword: proxmox ve 9.3
faqs:
  - question: "Peut-on revenir de Proxmox VE 9.3 à 9.2 après la mise à jour ?"
    answer: "Pas proprement. Proxmox ne documente pas de retour de 9.3 vers 9.2 et le dépôt ne sert plus l'ancienne version. Le retour passe par le noyau précédent dans GRUB, la restauration des invités depuis vzdump, ou la réinstallation du nœud avec restauration de /etc/pve."
  - question: "Un cluster Proxmox peut-il tourner avec un nœud en 9.3 et l'autre en 9.2 ?"
    answer: "Oui, des versions mixtes sont supportées le temps d'une montée glissante. C'est ce qui m'a permis de tester la 9.3 sur le nœud secondaire le matin, puis de monter le nœud principal l'après-midi."
  - question: "Comment mettre à jour un nœud Proxmox quand l'outil qui lance la mise à jour tourne dans un invité de ce nœud ?"
    answer: "Il faut confier la suite au nœud lui-même. J'ai installé une unité systemd oneshot persistante sur l'hôte et je l'ai démarrée sans attendre la fin : l'invité qui l'a lancée peut s'arrêter, la mise à jour continue et l'unité reprend son travail après le reboot."
---
> 💡 **TL;DR**
> - Les deux nœuds de mon cluster homelab sont en Proxmox VE 9.3 depuis le 29 novembre 2026, `pve-manager` 9.3.1 et noyau `7.0.14-31-pve`
> - `pve` d'abord, en deux essais : la 9.3 voulait supprimer un plugin Netdata que j'avais oublié, puis 146 paquets en 9 min 25
> - `pve-p720` ensuite, en trois dépôts : l'outil d'approbation vit sur le nœud, la suite est passée à une unité systemd
> - Au retour, Vault est revenu scellé et External Secrets est resté bloqué jusqu'à une revalidation du store

## Proxmox VE 9.3 : deux nœuds, deux problèmes

Proxmox VE 9.3 est sortie le 25 novembre 2026. Quatre jours plus tard, les deux nœuds de mon cluster étaient montés, mais pas de la même façon. Le premier a demandé deux essais, à cause d'un paquet tiers que j'avais oublié. Le second a demandé trois dépôts, parce que l'outil qui lance les mises à jour tourne sur le nœud à mettre à jour.

Deux problèmes différents pour une seule opération, et Proxmox n'a gêné ni l'un ni l'autre. Ce qui a coincé, c'est ce que j'avais construit autour.

## Table des matières

## Le cluster avant la montée

Mon cluster s'appelle homelab : deux nœuds et un QDevice sur Raspberry Pi 3B+, donc trois votes pour le quorum.

Le nœud principal, `pve-p720`, est une ThinkStation P720 (Xeon, 64 Go de RAM, ZFS RAIDZ1 sur `vm-pool`). Onze invités allumés : le conteneur des agents qui pilote mes mises à jour, le DNS primaire sous [Technitium](/technitium-dns-server/), Caddy, WireGuard, Home Assistant, un worker k3s, la VM média et quelques annexes. Un douzième, un bac à sable Docker, reste arrêté (`onboot=0`). Le nœud tournait à 40,66 Gio utilisés sur 62,54, soit 65 %.

Le secondaire, `pve`, est un ThinkCentre M720Q de 6 cœurs. Sept invités : le contrôleur UniFi, un subnet router, Tianji, le DNS secondaire, la VM média avec passthrough de l'iGPU Intel, et deux VM k3s. Tous en `onboot=1`. Lui tournait à 27,5 Gio utilisés sur 31,1 visibles (32 Go physiques), soit 88 %.

Les deux étaient en `pve-manager` 9.2.24, noyau `7.0.14-26-pve`.

## Ce que Proxmox VE 9.3 a demandé avant de toucher au cluster

J'avais fait faire une étude de compatibilité avant de commencer. Verdict : compatible avec réserves. Rien de bloquant, et ZFS comme LXC étaient déjà aux versions attendues. Les réserves portaient sur les sauvegardes, le passthrough iGPU avec QEMU 11.1, un doublon de sources APT et la RAM.

Deux de ces points ont décidé de la méthode.

Le premier, c'est la copie indépendante. Le stockage de sauvegarde partagé, `backup-central`, est un export NFS d'un répertoire du P720 lui-même, sur le même pool ZFS que les disques des VM. Une panne de ce pool emporte les images et les sauvegardes. Le NAS est la seule copie qui quitte la machine. Contrôlé le jour même : montage vivant, volume à 70,1 % avec 607 Gio libres, dernière copie froide terminée en code 0 la veille à 19:39.

Le second, c'est la RAM. À 88 % sur `pve`, aucun moyen d'évacuer les invités vers l'autre nœud. Il fallait les arrêter sur place, sur les deux machines.

Autre trou : trois invités du P720 n'avaient aucune sauvegarde, ni job ni copie, le conteneur de la compétence Alexa, celui des captures du blog et la sortie AirVPN. Le script les sauvegarde avant la montée. Le trou est couvert pour l'opération, pas durablement.

Proxmox ne documente pas de retour de 9.3 vers 9.2, et le dépôt ne sert plus la 9.2.24. Si ça casse : noyau précédent dans GRUB, restauration des invités depuis les dumps, ou réinstallation du nœud avec `/etc/pve`. J'ai capturé cet état avant chaque montée, dans `/root/pre-9.3-*` et sur `backup-central`.

> **À retenir** : une sauvegarde posée sur le même pool physique que tes VM n'est pas une deuxième copie. Vérifie où elle vit vraiment avant une mise à jour sans retour arrière.

## Premier nœud : deux essais, et un garde-fou qui parle

J'ai commencé par `pve`, celui qui ne porte ni le DNS primaire, ni Caddy, ni Home Assistant, ni les agents. Le cluster accepte des versions mixtes le temps d'une montée glissante, ce qui permet exactement ça.

Le script de montée a été écrit par un de mes agents, puis relu. Il refuse de démarrer si une seule condition manque : root sur le bon hôte, version de départ exactement 9.2.24, quorum OK, aucun invité allumé, aucun vzdump en cours, aucun paquet en hold, 6 G libres sur `/`, empreinte sha256 conforme. Puis il capture l'état, simule un `dist-upgrade`, refuse si le candidat n'est pas en 9.3.x ou si un paquet doit être supprimé, monte et contrôle. Il ne redémarre pas et n'arrête aucun invité : ces décisions restent humaines.

### Le script ne tournait pas au bon endroit

Ma file d'approbation exécute les scripts sur le conteneur des agents, pas sur le nœud. Celui-ci vérifiait le nom d'hôte en première ligne et aurait refusé. Une enveloppe l'envoie donc sur le nœud par SSH avec le compte de service habituel. Le script lui-même n'a pas changé.

J'ai ensuite approuvé trop tôt, à 11h53, alors que les invités tournaient encore. Refus immédiat, rien de touché, et un test à blanc gratuit du transport SSH.

### Netdata, le paquet que j'avais oublié

Premier vrai essai à 12h40. Les sept invités s'arrêtent en 2 min 50, puis la simulation affiche une ligne que je ne voulais pas voir :

```text
The following packages will be REMOVED:
  netdata-plugin-otel-signal-viewer
```

Garde-fou déclenché, montée annulée, invités relancés. Coupure totale de 3 min 20, rien de modifié sur le nœud. Netdata tournait sur la machine sans que je l'aie documenté : Proxmox VE 9.3 cassait l'un de ses plugins. Sans la règle « aucune suppression de paquet », apt l'aurait retiré sans que je le remarque.

Deux corrections. J'ai autorisé cette suppression précise, par son nom, toute autre bloquant toujours. Et j'ai déplacé la simulation avant l'arrêt des invités.

> **Astuce** : lance la simulation apt avant de couper quoi que ce soit. J'ai arrêté sept services pendant plus de trois minutes pour découvrir un blocage que la simulation montrait à froid.

### Le second essai

À 12h51, la simulation passe : 146 paquets, une seule suppression, celle que j'avais admise. apt tourne de 12:53:58 à 13:03:23, soit 9 min 25, sans aucune unité en échec. `pve-manager` est en 9.3.1.

Reboot à 13h05. Le nœud répond au bout de 75 secondes, les sept invités sont `running` après 103 secondes grâce à `onboot`.

Un mot sur la VM média, qui n'avait aucun job de sauvegarde. Je lui avais pris un vzdump à la demande en mode snapshot, compression zstd : 120 Gio lus, 20,86 Go écrits, `TASK OK` après 4 min 39. C'est son seul filet. La sauvegarde des VM et des conteneurs est un sujet à part, détaillé dans [Proxmox Backup Server](/proxmox-backup-server-sauvegarde-vm-lxc/).

## Second nœud : quand l'outil de mise à jour vit sur la cible

L'après-midi, même opération, autre problème. Le conteneur des agents porte la file d'approbation qui lance les mises à jour. Un script lancé depuis lui se tue au moment d'arrêter ce conteneur. Le nœud resterait à mi-chemin, invités éteints, paquets pas posés, et plus personne pour relancer.

Trois pistes ont été écartées : une unité systemd transitoire ne survit pas au reboot, `nohup` depuis une session SSH ne garantit pas la reprise, et garder le conteneur allumé ne règle rien puisque le reboot l'arrête de toute façon.

### Une unité systemd persistante sur l'hôte

Depuis le conteneur, un script se connecte au nœud par SSH avec le compte de service du matin. Il lance un pré-vol en lecture seule (version, quorum, holds, espace, heartbeat NAS, candidat, simulation apt), copie le script de montée et une unité `oneshot` persistante, vérifie les empreintes puis démarre l'unité avec `systemctl start --no-block`. Il rend ensuite la main, et le conteneur peut disparaître.

Sur le nœud, le script est une petite machine à états. Il sauvegarde les onze invités, refait une simulation, arrête les invités, lance `apt dist-upgrade`, note qu'il redémarre, reboote. Au retour, l'unité repart seule, contrôle le quorum, relance les invités manquants, écrit un rapport et se désactive. La fenêtre allait de 14h00 à 16h30, contrôlée au lancement seulement pour ne pas couper la montée.

L'ordre d'arrêt était pensé : annexes d'abord, worker k3s assez tôt pour laisser partir ses pods, grosses VM, puis Caddy, WireGuard et le DNS primaire. Le conteneur des agents en dernier.

### Une empreinte à un espace près

Premier dépôt à 14h01. Le pré-vol passe au vert : 133 paquets, seul le plugin Netdata serait retiré, la résolution DNS du nœud pointe sur le primaire et le secondaire. À 14h21, refus à l'armement : l'empreinte attendue ne correspondait pas, à un espace près. Aucun invité n'avait bougé.

### Une option de vzdump que le vrai outil refuse

Deuxième dépôt à 14h21, armé à 14h25. Le script démarre sur le nœud et s'arrête à l'étape de sauvegarde : l'option `--mailnotification never` a été refusée par vzdump. L'arrêt a eu lieu avant le premier arrêt d'invité, donc sans effet.

Mes tests en bac à sable remplaçaient `vzdump` par une fausse commande, qui a laissé passer une option que le vrai outil refuse. Un test avec des bouchons ne valide pas la syntaxe des vrais outils.

### Le DNS primaire est sur ce nœud

En relisant le paquet avant le troisième dépôt, un détail est ressorti : le DNS primaire tourne sur ce nœud et le script l'arrête avant apt. Les paquets sont donc téléchargés avec `apt-get -d` avant l'arrêt des invités, pendant que le DNS répond encore. Trois autres corrections suivent : pièces jointes à plat, détection des suppressions sur les lignes `Remv`, unité désactivée si le script échoue tôt.

Dépôt à 14h45, validé avec ma YubiKey. Le conteneur des agents s'arrête en dernier. Pendant environ 25 minutes, plus d'agents, plus de relecture, plus de file d'approbation. Le nœud a travaillé seul et fini à 16h29:43.

## Ce que Proxmox VE 9.3 a donné après reboot

Sur `pve` : `pve-manager` 9.3.1, `proxmox-ve` 9.3.0, Debian 13.8. Le noyau est un `7.0.14-31-pve`, l'étude attendait un `-30` qui avait été remplacé entre-temps. ZFS sain, aucune unité systemd en échec, aucun paquet restant.

Pour le quorum, `pvecm status` affiche `Expected votes: 3`, `Total votes: 3` et les flags `Quorate Qdevice`. Le QDevice vote toujours. L'API Proxmox `/cluster/status` n'expose pas le QDevice, elle ne suffit donc pas pour ce contrôle.

Sur `pve-p720` : `pve-manager` 9.3.1, `proxmox-ve` 9.3.0, même noyau. Les onze invités prévus sont `running`, le bac à sable reste arrêté, les deux pools ZFS sont `ONLINE`, `dpkg --audit` est vide. Le conteneur des agents a gardé ses options (`fuse=1,mount=nfs;cifs,nesting=1`), et sa file d'approbation est active. À 16h35, les deux DNS répondaient, en local comme vers l'extérieur, et les sites en 200.

Côté invités, la VM média de `pve` tourne toujours avec `hostpci0: 0000:00:02.0,pcie=1` en machine q35, et `/dev/dri/card0` comme `renderD128` sont visibles dedans. L'hôte a son iGPU `8086:3e92` lié à `vfio-pci`. Proxmox VE 9.3 fait passer `pve-qemu-kvm` de 11.0.3 à 11.1.3, et QEMU écrit au passage `Device ROM size is zero at 0000:00:02.0`, un avertissement bénin en passthrough d'iGPU.

Côté k3s, le cluster a mis du temps à se remettre du reboot de `pve`, le matin. Trente secondes après, le master et le worker-2 étaient encore `NotReady`. À 13h40, les trois nœuds étaient `Ready` en `v1.36.2+k3s1`. Les pods en `Completed` ou `Error` dataient de redémarrages de 4 à 27 jours, sans lien.

Le journal de boot contient quelques erreurs sans suite : `pmxcfs` qui ne joint pas corosync au tout début, `corosync-qdevice` en connect timeout puis rattaché, et `vfio_virqfd` introuvable, ce module ayant été fusionné dans le noyau 7.

Netdata, enfin. Version 2.13.0 sur `pve` après la montée, unité active, écoute sur `:19999`. Sur `pve-p720`, il était en 2.10.3 avant et en 2.13.0 après. L'outil est présenté dans [Netdata Docker](/netdata-docker/) si tu ne le connais pas.

Le doublon de sources APT n'a pas disparu avec la montée. `pve-no-subscription.list` et `proxmox.sources` décrivaient le même dépôt sur `pve-p720`. Sans gravité, apt fusionne, mais le fichier `.list` a été retiré après pour garder le format deb822, avec son `Signed-By` explicite.

## Vault scellé, External Secrets bloqué

Le worker k3s du P720 a redémarré avec le reste, et le Vault du cluster k3s est revenu scellé.

Je m'y attendais. Mon Vault utilise un scellement Shamir, sans unseal automatique : chaque redémarrage du pod le remet en `Sealed true`. Une semaine plus tôt, un gel de VM pendant une sauvegarde avait produit le même effet, et Vault était resté scellé du 23 au 29 novembre.

Je l'ai descellé vers 16h50, avec deux clés, dans mon propre terminal. Ces clés n'ont rien à faire dans une session d'agent.

External Secrets ne suivait pas. Son `ClusterSecretStore` restait en `InvalidProviderConfig`, avec le dernier échec mémorisé : « Vault is sealed ». Forcer la synchronisation échouait aussi, le store n'étant pas prêt. Ce qui a marché :

```bash
# 1. Forcer la revalidation du store
kubectl annotate clustersecretstore vault-backend force-revalidate=$(date +%s) --overwrite
kubectl get clustersecretstore vault-backend   # doit afficher Valid

# 2. Forcer la synchro des ExternalSecret rattachés au store
kubectl get externalsecrets -A --no-headers \
  | awk '$3=="ClusterSecretStore"{print $1, $2}' \
  | while read ns n; do
      kubectl -n "$ns" annotate externalsecret "$n" force-sync=$(date +%s) --overwrite
    done
```

Résultat : store `Valid`, 8 ExternalSecrets sur 8 en `SecretSynced`. La procédure complète est dans le runbook de reprise Longhorn. Le détail de l'installation k3s est dans [K3s Docker](/k3s-docker-kubernetes-leger-homelab/).

> **Astuce** : après un unseal, ne regarde pas seulement Vault. Vérifie l'état du store ESO. Un store qui a vu Vault scellé peut rester bloqué alors que Vault va très bien.

## Ce que je changerais

1. Faire la simulation apt avant d'arrêter les invités, dès le premier essai de Proxmox VE 9.3. Ça paraît évident après coup, ça ne l'était pas à 12h40.
2. Tester la syntaxe réelle des commandes risquées, pas seulement des bouchons. C'est ce qui a coûté le deuxième dépôt du P720.
3. Vérifier où s'exécute un script approuvé avant de le valider. Un garde-fou sur le nom d'hôte ne sert à rien si le script ne tourne jamais sur cet hôte.
4. Mettre le contrôle Vault et ESO dans la procédure de montée, au lieu de le faire à la main après.

## Les chiffres

| Étape | `pve` (M720Q) | `pve-p720` |
|---|---|---|
| Premier essai | 12h40, refus à la simulation, 3 min 20 de coupure | 14h01, refus à l'armement, rien touché |
| Deuxième essai | 12h51, 146 paquets, 9 min 25 | 14h25, arrêté au vzdump, rien touché |
| Troisième essai | non | 14h45, fin du script à 16h29:43 |
| Rebond | nœud joignable en 75 s, 7/7 invités en 103 s | 11/11 invités `running` |
| Coupure | environ 16 min d'invités arrêtés | environ 25 min sans agents ni approbation |

Le premier essai raté de Proxmox VE 9.3 sur `pve` a coûté trois minutes et m'a obligé à regarder ce que la 9.3 supprimait au lieu de le découvrir plus tard. Les deux dépôts ratés du P720 ont coûté du temps, pas une panne.

## Ce qui reste ouvert

- Le transcodage QSV dans la VM média. Le GPU est visible, mais la vérification par l'agent invité QEMU a expiré au post-check de 13h40, et une première lecture n'a déclenché aucun transcodage. Tant que ce n'est pas prouvé, je ne considère pas le passthrough comme validé.
- Une vraie sauvegarde pour les trois invités du P720 qui n'en ont toujours pas.
- Un unseal automatique pour Vault, la seule vraie parade aux redémarrages.
- Le port 19999 de Netdata, ouvert sur toutes les interfaces.

Le cluster entier tourne en Proxmox VE 9.3. La prochaine opération de ce genre, je la commencerai par la simulation et par la question « qui pilote ce script, et où vit-il ». Le reste, les garde-fous l'ont attrapé deux fois.
