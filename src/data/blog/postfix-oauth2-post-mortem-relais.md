---
title: "Relais Postfix OAuth2 : cinq minutes après le redémarrage"
description: "Post-mortem d'un relais Postfix OAuth2 vers Microsoft 365 : refresh accepté, écriture du jeton refusée dans le chroot, trois jours de courrier bloqué."
pubDatetime: "2026-12-25T14:36:17+01:00"
author: Brandon Visca
tags:
  - linux
  - sysadmin
  - monitoring
  - avance
featured: false
draft: false
focusKeyword: relais Postfix OAuth2
faqs:
  - question: "Que signifie un refresh OAuth2 réussi suivi d'un TokenStore::Write Permission denied ?"
    answer: "Microsoft a rendu un jeton neuf, et le plugin n'a pas pu l'écrire sur le disque. Le processus smtp tourne sous l'utilisateur postfix et doit pouvoir écrire dans le dossier qui contient le jeton, pas seulement dans le fichier : il crée un fichier temporaire puis le renomme."
  - question: "Pourquoi Postfix ne dit-il que generic failure dans le journal ?"
    answer: "Le plugin rend un échec SASL sans détail et Postfix le traduit en message générique. La cause réelle se lit une ou deux lignes au-dessus, dans les traces TokenStore du plugin, à condition que log_full_trace_on_failure soit actif."
  - question: "Un message d'avertissement de retard peut-il relancer la boucle d'échecs ?"
    answer: "Oui, quand sender_canonical_maps réécrit aussi l'expéditeur vide des avertissements. L'avertissement part vers le compte relais, par le relais en panne, reste en file et devient un message différé qui produira un autre avertissement."
---
> 💡 **TL;DR**
> - Un relais Postfix OAuth2 a cessé d'envoyer juste après un déploiement validé par un envoi réussi
> - Le refresh passait chez Microsoft, l'écriture du jeton dans le chroot échouait, et Postfix ne rendait que `generic failure`
> - Près de trois jours de courrier bloqué, une boucle d'avertissements qui gonflait la file, et une supervision qui a parlé grâce à cette boucle

Ce post-mortem revient sur une panne d'envoi de près de trois jours sur un relais Postfix OAuth2 vers Microsoft 365. La particularité tient au décalage entre les contrôles et la panne : la configuration était intacte, le jeton valide, le refresh accepté par Microsoft, et le courrier ne sortait plus. La cause était une permission de fichier posée par un script de démarrage, quelques minutes après un test d'envoi réussi.

## Table des matières

## Le contexte : un relais Postfix OAuth2 chrooté

Un serveur Debian 12, Postfix 3.7.11, relais vers `smtp.office365.com:587` authentifié en XOAUTH2 par le plugin `sasl-xoauth2`. Le processus `smtp` tourne chrooté dans `/var/spool/postfix`. L'installation complète est dans le [guide du relais Postfix vers Microsoft 365](/relais-postfix-oauth2-microsoft-365/). Le jeton OAuth2 est généré par device flow dans `/etc/tokens/$COMPTE` et recopié dans `/var/spool/postfix/etc/tokens/$COMPTE`, la seule copie que Postfix voit.

Le relais porte peu de trafic : notifications applicatives, réinitialisations de mot de passe, mails de cron. Quelques dizaines de mails par jour au plus.

Ce faible trafic avait déjà coûté une panne : le refresh_token avait expiré après environ trois mois sans refresh (`AADSTS700082`), découvert par un mail de réinitialisation jamais reçu. Le jeton a été régénéré le 11 décembre, et la panne commence ce jour-là.

## Chronologie

Le 11 décembre, jeton régénéré par device flow, envoi de contrôle `status=sent` en 1,2 s, contrôle mensuel ajouté par cron. Puis, pour ne plus dépendre d'une copie manuelle, un drop-in systemd recopie le jeton dans le chroot au démarrage de Postfix. Le script appelé posait :

```bash
t="/etc/tokens/$COMPTE"          # jeton de la graine
install -d -o root -g postfix -m 0750 /var/spool/postfix/etc/tokens
install -o root -g postfix -m 0640 "$t" /var/spool/postfix/etc/tokens/
```

Ça ressemble à une bonne pratique : root propriétaire, groupe `postfix` en lecture, rien pour les autres. C'est le défaut.

| Date et heure | Fait |
|---|---|
| 11 décembre, 14:37 | Postfix redémarre avec le drop-in, les droits `0750/0640` s'appliquent |
| 11 décembre, 14:42 | premier message en échec, `generic failure` |
| 11 décembre, 14:42 | premier `TokenStore::Write: ... Permission denied` |
| 12 décembre, 19:57 | alerte Zabbix : file Postfix au-dessus de 50 messages depuis 10 minutes |
| 14 décembre, 08:50 | 115 messages en file, 773 Ko, trois jours de courrier sortant bloqué |
| 14 décembre, 09:12 | droits corrigés, file purgée, envoi de contrôle `status=sent` en 1,3 s |

Avant 14:37, la copie chroot venait d'une copie manuelle en `0770/0660`, donc inscriptible par `postfix`. Le redémarrage destiné à valider le drop-in a appliqué les nouveaux droits et cassé le relais dans la même minute.

## Pourquoi le relais Postfix OAuth2 a échoué au premier envoi

Cinq minutes séparent le redémarrage du premier échec. Le plugin a rafraîchi dès ce premier envoi, et le journal en donne la raison : `TokenStore::GetAccessToken: token expired. refreshing.`

Pourtant la graine `/etc`, recopiée à 14:37, datait de 14:12, et un access token Microsoft vit 60 à 90 minutes. L'explication probable est dans l'outil : dans le code des versions 0.25 et 0.27, `get-token` écrit une expiration à 0, donc le premier envoi fait toujours un refresh. Le redémarrage a remis en place cette graine jamais rafraîchie, dans un dossier devenu non inscriptible.

Deux points n'ont pas été relevés dans les notes d'incident : l'heure exacte du dernier envoi réussi avant la pose du drop-in, et la valeur du champ `expiry` dans un jeton qui sort de `get-token` sur ce serveur. Si ces deux points se confirment, l'envoi de contrôle avait bien testé le refresh, mais avec les anciens droits. Le défaut est d'avoir validé le redémarrage sans refaire un envoi.

## Ce que disaient les tests

Le 14 au matin, relevé en lecture seule :

| Constat | Résultat |
|---|---|
| `postconf -n` | configuration du relais intacte |
| `sasl-xoauth2-tool test-token-refresh /etc/tokens/$COMPTE` en root | `Token refresh succeeded.` |
| `mailq` | 115 messages, tous en `SASL authentication failed ... generic failure` |

Jeton valide, configuration bonne, refresh qui passe, et rien ne sort.

`test-token-refresh` lancé en root sur la copie `/etc` ne dit rien du chroot. Il ne tourne pas sous l'utilisateur `postfix`, il n'écrit pas dans `/var/spool/postfix/etc/tokens`. Il prouve seulement que Microsoft accepte le refresh_token. Il a aussi un défaut qui ne se voit pas dans sa sortie : il force la trace complète vers stderr quel que soit le réglage de `log_full_trace_on_failure` (`test_config.cc:80-82`). En cas d'échec, jusqu'à la 0.28 comprise, les deux jetons s'affichent en clair sur le terminal et restent dans son défilement.

## Ce que disait le journal

```text
postfix/smtp: [sasl-xoauth2] TokenStore::Refresh: code=200, response={"token_type":"Bearer",...}
postfix/smtp: [sasl-xoauth2] TokenStore::Refresh: response includes updated refresh token
postfix/smtp: [sasl-xoauth2] TokenStore::Write: failed to open file /etc/tokens/relais@example.com.108912.1796996549067 for writing: Permission denied
postfix/smtp: [sasl-xoauth2] Client::DoStep: new state 0 and err -1
postfix/smtp: SASL authentication failed; cannot authenticate to server smtp.office365.com: generic failure
```

Lire de haut en bas (les filtres sont dans le [guide journalctl](/journalctl-guide-logs-systemd-linux/)). Microsoft répond 200 avec un jeton neuf. Le plugin veut l'écrire dans un fichier temporaire du dossier des jetons, chemin vu depuis le chroot. Refus. Le plugin rend un échec SASL, Postfix le traduit en `generic failure`. Le message final parle d'authentification. La cause est une permission de fichier.

Le processus `smtp` tourne sous `postfix`. Avec `root:postfix 0750` sur le dossier et `0640` sur le fichier, il lit, il n'écrit pas. Le plugin écrit un fichier temporaire puis le renomme, donc il lui faut l'écriture sur le dossier, pas seulement sur le fichier.

## Le diagnostic en trois commandes

```bash
# 1. Ce que dit le plugin, pas Postfix
journalctl -u postfix@- --since "-2h" --no-pager | grep -E 'TokenStore::(Refresh|Write)|AADSTS'

# 2. L'écriture, sous l'utilisateur qui écrit vraiment
runuser -u postfix -- test -w /var/spool/postfix/etc/tokens \
  && runuser -u postfix -- test -w "/var/spool/postfix/etc/tokens/$COMPTE" \
  && echo ecriture-ok

# 3. Le refresh côté Microsoft, en sachant qu'il ne prouve rien sur le chroot
sasl-xoauth2-tool test-token-refresh "/etc/tokens/$COMPTE"
```

| Commande 1 rend | Cause |
|---|---|
| `Refresh: code=200` puis `Write: ... Permission denied` | droits du chroot, le cas de cet incident |
| `invalid_grant` ou `AADSTS700082` | refresh_token expiré (90 jours sans refresh) ou révoqué, régénérer par device flow |

La troisième commande obtient un nouveau refresh_token mais ne l'enregistre pas : la copie `/etc` reste inchangée. Voir le [guide](/relais-postfix-oauth2-microsoft-365/), section 8.

La première commande suppose `log_full_trace_on_failure` actif. Dans toutes les versions publiées, 0.28 comprise, cette trace écrit les jetons en clair dans le journal : nettoyer tout extrait avant de le partager. Le masquage (`RedactSecret`) est dans la branche principale depuis le 14 octobre 2026, deux jours après la 0.28.

## La réparation

```bash
chown -R postfix:postfix /var/spool/postfix/etc/tokens
chmod 0700 /var/spool/postfix/etc/tokens
chmod 0600 "/var/spool/postfix/etc/tokens/$COMPTE"
runuser -u postfix -- touch /var/spool/postfix/etc/tokens/.test \
  && rm /var/spool/postfix/etc/tokens/.test
```

Et le script de démarrage corrigé, qui pose les bons droits et n'écrase plus une copie existante :

```bash
#!/usr/bin/env bash
set -e
install -d -o postfix -g postfix -m 0700 /var/spool/postfix/etc/tokens
for t in /etc/tokens/*; do
  [ -f "$t" ] || continue
  dest="/var/spool/postfix/etc/tokens/$(basename "$t")"
  [ -e "$dest" ] && continue
  install -o postfix -g postfix -m 0600 "$t" "$dest"
done
```

Pas de `postqueue -f` tout de suite. D'abord la file.

## Effet de bord 1 : la boucle d'avertissements

Sur 115 messages en file, 5 étaient du vrai courrier. Les 110 autres étaient des `Delayed Mail (still being retried)` générés par Postfix lui-même, adressés au compte relais.

Postfix envoie un avertissement de retard à l'expéditeur de chaque message différé. Ces avertissements ne partent que si `delay_warning_time` est non nul, et sa valeur par défaut est `0h` : le réglage était donc actif ici, sans que sa valeur soit relevée. L'expéditeur de tous les messages étant réécrit en `$COMPTE` par `sender_canonical_maps = static:`, l'avertissement part vers le compte relais, par le relais en panne, et reste en file. Il devient à son tour un message différé. Normalement l'expéditeur d'enveloppe d'un avertissement est vide, ce qui empêche un avertissement d'en produire un autre. La table `static:` répond à toute recherche, y compris pour l'expéditeur vide, et le remplace par le compte relais. Le code de Postfix va dans ce sens.

Résultat mesuré : 110 avertissements en un peu moins de trois jours, pour 5 messages réels.

L'alerte de file à 50 messages s'est déclenchée grâce à la boucle. Avec 5 messages réels, elle ne se serait jamais déclenchée.

Purger les avertissements avant de relancer la file, sinon ils partent tous dans la boîte du compte relais :

```bash
postqueue -j | COMPTE="$COMPTE" python3 -c '
import os, sys, json
compte = os.environ["COMPTE"]
for line in sys.stdin:
    m = json.loads(line)
    if any(r["address"] == compte for r in m["recipients"]):
        print(m["queue_id"])
' | xargs -r -n1 postsuper -d
postqueue -p | tail -1
```

Le `-n1` de `xargs` compte. Sans lui, `postsuper` reçoit plusieurs identifiants, prend le premier pour l'argument de `-d` et les suivants pour des noms de répertoire : `postsuper: fatal: invalid directory name`. La première purge a échoué à moitié pour cette raison.

Le décompte ne se referme pas exactement, et l'écart s'explique. Sur les 5 messages réels, 4 étaient des mails de cron adressés à `root`, refusés par Microsoft à cause de `/etc/mailname` (effet de bord 3) : un autre destinataire et un autre correctif. Le filtre ci-dessus ne supprime que les messages dont le destinataire est exactement le compte relais. Celui utilisé le jour de l'incident testait la présence de l'adresse, pas l'égalité, et emportait donc davantage de messages.

Ce filtre supprime aussi un vrai message adressé au compte relais, s'il y en a un. Sur un compte d'envoi pur, ce n'est pas un problème. Sinon, filtrer en plus sur le sujet.

## Effet de bord 2 : la graine figée

Le plugin écrit le chemin que lui donne `sasl_passwd`, et dans un processus chrooté ce chemin désigne la copie du chroot. Ce n'est pas lui qui choisit. La copie `/etc/tokens/$COMPTE`, celle que le script de démarrage recopie quand le chroot est vide, reste à sa date de génération.

Chaque refresh renvoie un nouveau refresh_token. La graine garde donc un refresh_token de plus en plus ancien. Le jour où le chroot est vidé, le script réinjecte cette graine. Si son refresh_token a expiré entre-temps, le relais tombe en `invalid_grant` sans qu'aucune configuration n'ait changé. La documentation Microsoft indique qu'un ancien refresh_token n'est pas révoqué par la rotation, mais qu'il expire après 90 jours d'inactivité. C'est le risque que le timer couvre, pas une panne vécue.

Correctif : un [timer systemd](/systemd-timers-alternative-cron-linux/) recopie toutes les 5 minutes la copie chroot vers `/etc/tokens` quand elle est plus récente. Le code est dans le guide, section « Garder la graine à jour ».

## Effet de bord 3 : la mise à jour du même jour

Le même 11 décembre, une montée de version de la plateforme a réécrit `/etc/mailname` avec une adresse au lieu d'un nom d'hôte. Les mails de cron adressés à `root` repartaient vers `"root@relay01"@example.com`, refusés par Microsoft. Quatre d'entre eux étaient dans la file. Le lien avec la mise à jour est déduit de l'horodatage du fichier, constaté une fois.

Sans rapport avec la panne principale, mais deux défauts sur le même relais le même jour brouillent le diagnostic. La liste de contrôle après mise à jour est dans le guide.

## La supervision posée ensuite

Un healthcheck tournait déjà, posé le jour même de la panne : un script qui sort un JSON, collecté par [Zabbix](/zabbix-docker-monitoring-infrastructure/). Il lisait un jeton présent, un JSON valide, une configuration correcte, et rendait tout au vert pendant que le refresh échouait. Seule la taille de la file a parlé.

Ce qui manquait, et qui a été ajouté le 14 décembre : l'écriture sous `postfix`, et un envoi réel.

### Le healthcheck

Un script lancé en root par l'agent Zabbix via `sudo`, qui sort une ligne JSON. Extrait, le contrôle ajouté :

```bash
COMPTE="relais@example.com"
TOKEN_CHROOT="/var/spool/postfix/etc/tokens/$COMPTE"
TOKEN_DIR="$(dirname "$TOKEN_CHROOT")"
chroot_writable=0
# test -w en root ne prouve rien, d'où runuser
if runuser -u postfix -- test -w "$TOKEN_DIR" 2>/dev/null \
   && runuser -u postfix -- test -w "$TOKEN_CHROOT" 2>/dev/null; then
  chroot_writable=1
fi
```

Et la lecture de l'état du canari :

```bash
CANARY_STATE="/var/lib/smtp-canary/state"
canary_ok=0
canary_age_h=-1                      # -1 : le canari n'a jamais tourné
if [ -r "$CANARY_STATE" ]; then
  c_ts="$(sed -n 's/.*ts=\([0-9][0-9]*\).*/\1/p' "$CANARY_STATE" | head -1)"
  c_status="$(sed -n 's/.*status=\([a-zA-Z]*\).*/\1/p' "$CANARY_STATE" | head -1)"
  [ -n "$c_ts" ] && canary_age_h=$(( ( $(date +%s) - c_ts ) / 3600 ))
  [ "$c_status" = "sent" ] && canary_ok=1
fi
```

Sortie, une ligne :

```json
{"sasl_map_ok":1,"sasl_passwd_lines":1,"plugin_present":1,"token_present":1,"token_valid":1,"token_age_days":0,"token_warn_days":60,"chroot_writable":1,"canary_ok":1,"canary_age_h":3,"fatal_1h":0,"throttle_432_1h":0,"mailq_count":0,"mailq_kb":0}
```

La structure est celle du script en production. Les valeurs de cet exemple sont illustratives.

### Le canari qui se nettoie

Un envoi réel chaque matin, suivi dans le journal par son identifiant de file. S'il n'est pas parti en 60 secondes, le canari supprime son propre message. Sans cette suppression, chaque canari en échec amorcerait la boucle d'avertissements décrite plus haut.

```bash
FROM="canary@example.com"            # expéditeur du canari
TO="relais@example.com"              # destinataire, surveillé dans la file
STATE="/var/lib/smtp-canary/state"   # fichier d'état relu par le healthcheck

NONCE="canary-$(date +%s)"
printf 'From: %s\nTo: %s\nSubject: %s\nDate: %s\n\nTest du relais SMTP\n' \
  "$FROM" "$TO" "$NONCE" "$(date -R)" | sendmail -f "$FROM" "$TO"
sleep 5

# identifiant de file du message le plus récent pour ce destinataire
QID="$(postqueue -j | TO="$TO" python3 -c 'import sys,json,os
to=os.environ["TO"]; best=None
for l in sys.stdin:
    m=json.loads(l)
    if any(r.get("address")==to for r in m.get("recipients",[])):
        if best is None or m.get("arrival_time",0)>=best.get("arrival_time",0): best=m
print(best["queue_id"] if best else "")')"

status=unknown
if [ -n "$QID" ]; then
  for i in $(seq 1 30); do
    sleep 2
    if journalctl -u postfix@- --since "-5 min" --no-pager | grep -F "$QID: " | grep -q "status=sent"; then
      status=sent; break
    fi
  done
  if [ "$status" != "sent" ]; then
    postsuper -d "$QID" >/dev/null 2>&1    # ne pas amorcer la boucle
    status=failed
  fi
fi

tmp="$STATE.$$"
printf 'ts=%s status=%s nonce=%s qid=%s\n' "$(date +%s)" "$status" "$NONCE" "$QID" > "$tmp"
mv -f "$tmp" "$STATE"
```

Le cas `QID` vide arrive quand le message est parti avant la lecture de la file : le script complet le traite en relisant le journal par destinataire.

Le cron :

```text
MAILTO=""
17 7 * * * root /usr/local/bin/smtp-canary.sh >/dev/null 2>&1
```

`MAILTO=""` est volontaire : un mail de cron partirait par le relais cassé, ou nourrirait la boucle.

Recul : le canari tourne depuis le 14 décembre. Le délai de 60 secondes face aux lenteurs ponctuelles de Microsoft reste à éprouver sur quelques semaines.

### Le câblage Zabbix

Un item maître de type texte collecte le JSON toutes les 5 minutes. Des items dépendants en extraient chaque champ par prétraitement JSONPath (`$.chroot_writable`, `$.canary_ok`, `$.canary_age_h`, `$.mailq_count`...). Un seul appel au script, autant de métriques que de champs.

`$.canary_age_h` vaut -1 quand le canari n'a jamais tourné : l'item dépendant doit accepter les valeurs négatives, donc être de type entier signé ou numérique. Un entier non signé rejette la valeur.

```text
# /etc/zabbix/zabbix_agent2.d/smtp-relay.conf
UserParameter=smtp.relay.healthcheck,sudo /usr/local/bin/smtp-healthcheck.sh

# /etc/sudoers.d/zabbix-smtp-relay
zabbix ALL=(root) NOPASSWD: /usr/local/bin/smtp-healthcheck.sh
```

Les quatre triggers qui comptent pour ce relais :

```text
# HIGH : le prochain refresh échouera
last(/relay01/smtp.relay.chroot_writable)=0

# HIGH : le canari n'est pas parti (la seconde condition évite l'alerte avant le premier passage)
last(/relay01/smtp.relay.canary_ok)=0 and last(/relay01/smtp.relay.canary_age_h)>=0

# WARNING : le canari n'a pas tourné depuis plus d'une journée
last(/relay01/smtp.relay.canary_age_h)>26

# WARNING : la file grossit
min(/relay01/smtp.relay.mailq,10m)>50
```

Le trigger de file est en place et s'est déjà déclenché. Les trois autres sont préparés dans les scripts, avec d'autres noms de clés ; leur création sur l'hôte n'est pas relevée.

Le seuil de 50 messages vaut pour ce trafic. Sans la boucle d'avertissements, il ne se serait pas déclenché sur 5 messages bloqués : c'est le canari qui couvre désormais ce cas. Un seuil plus bas sur une file qui ne baisse pas serait à essayer.

Trois pièges rencontrés en créant les items par l'API Zabbix 7 :

- `item.create` attend `master_itemid`, l'identifiant de l'item maître, pas `master_item` : `Invalid parameter: unexpected parameter "master_item"`.
- le prétraitement JSONPath doit porter un `error_handler` explicite dans `item.create` : la documentation de l'API 7.0 le déclare obligatoire pour ce type. Le script de création le recopie d'un item existant. Le message d'erreur exact en cas d'oubli n'est pas relevé.
- créer les items, attendre une collecte, puis créer les triggers : un item dépendant sans valeur rend le trigger instable au premier calcul. Constaté une fois.

Un détail propre à ce réseau : l'item maître est en « Zabbix agent (active) », le port 10050 entrant étant bloqué entre VLAN. En agent passif, il serait resté sans valeur.

## Ce que nous en retenons

Un test ne vaut que pour l'état qu'il a testé : celui du 11 décembre a précédé le redémarrage qui a changé les droits. Et tant que l'access token est valide, le plugin n'écrit rien : un défaut d'écriture reste invisible. Valider un relais Postfix OAuth2, c'est redémarrer Postfix, laisser passer plus d'une heure, envoyer un message, puis lire `TokenStore::Write` dans le journal.

Un script qui pose des droits doit reprendre la règle qu'il applique, pas la resserrer par réflexe. `install -m 0640` avait l'air prudent, c'était la panne.

`generic failure` n'est pas un diagnostic. La ligne du plugin juste au-dessus en est un.

Une supervision qui vérifie que les pièces sont en place ne prouve pas que le courrier sort. Seul un envoi réel le prouve, à condition qu'il nettoie derrière lui.

## Ce que ce post-mortem ne couvre pas

Un seul incident, sur un seul serveur, avec un seul compte d'envoi : rien ici ne fait statistique. La chronologie exacte entre le dernier envoi réussi et le redémarrage de 14:37 reste à établir. Le comportement de Microsoft sur un ancien refresh_token après rotation n'a pas été observé, seulement lu dans sa documentation. Le rythme de la boucle d'avertissements dépend de `delay_warning_time`, dont la valeur n'est pas relevée. Le canari et le test d'écriture ont quelques heures de recul au moment de la rédaction de ce post-mortem. Les cinq vrais messages bloqués trois jours n'ont pas fait l'objet d'un bilan d'impact côté utilisateurs.
