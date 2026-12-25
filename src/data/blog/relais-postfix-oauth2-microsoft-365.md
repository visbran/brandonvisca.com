---
title: "Postfix OAuth2 vers Microsoft 365 : le relais qui tient"
description: "Relais Postfix OAuth2 vers Microsoft 365 sous Debian 12 : droits du jeton dans le chroot, configuration sasl-xoauth2, tests et supervision."
pubDatetime: "2026-12-25T14:29:51+01:00"
author: Brandon Visca
tags:
  - linux
  - sysadmin
  - messagerie
  - avance
featured: false
draft: false
focusKeyword: Postfix OAuth2
faqs:
  - question: "Pourquoi un relais Postfix OAuth2 cesse-t-il d'envoyer après un redémarrage ?"
    answer: "Le processus smtp tourne chrooté et écrit le jeton renouvelé dans /var/spool/postfix/etc/tokens. Si ce dossier n'est pas inscriptible par l'utilisateur postfix, Microsoft accepte le refresh, l'écriture locale échoue, et Postfix ne rend qu'un message d'authentification générique."
  - question: "Faut-il recopier sasl-xoauth2.conf dans le chroot de Postfix ?"
    answer: "La copie n'est peut-être pas nécessaire, parce que Postfix initialise SASL avant d'entrer dans le chroot et que le plugin lit sa configuration à ce moment. Elle ne coûte rien et évite de dépendre de cet ordre d'initialisation."
  - question: "Combien de temps un refresh_token Microsoft 365 reste-t-il valable ?"
    answer: "Un refresh_token n'est pas révoqué quand il sert à en obtenir un nouveau, mais il expire après 90 jours sans utilisation. Un relais qui envoie au moins une fois par mois reste donc sous le seuil, et un envoi quotidien de contrôle rend l'expiration visible."
---
> 💡 **TL;DR**
> - Relais Postfix OAuth2 vers Microsoft 365 avec `sasl-xoauth2`, sous Debian 12, sur une application Entra mono-tenant en device flow
> - Ce qui casse après l'installation tient presque toujours au chroot : le processus `smtp` doit pouvoir réécrire le jeton à chaque refresh
> - Les droits du dossier des jetons, deux tests qui prouvent quelque chose, et une supervision qui voit la panne avant les utilisateurs

Monter un relais Postfix OAuth2 vers Microsoft 365 prend environ une heure. Le relais casse rarement pendant cette heure-là. Il casse au premier refresh qui suit un redémarrage, quand le processus `smtp` n'a plus le droit d'écrire le jeton renouvelé. Ce guide reprend l'installation, corrige les droits, et décrit les tests et la supervision qui montrent que le relais tient au-delà de la première heure.

## Table des matières

## Point de départ

L'article [Relay MS365 OAuth sous Debian 13](https://std.rocks/fr/relay-ms365-oauth-debian-13.html), chez std.rocks, sert de base de départ. Le relais décrit ici tourne sous Debian 12, et cette version de l'article n'a pas été déroulée. Pour héberger le serveur de messagerie complet, voir plutôt [Postfix sous Docker](/postfix-docker-serveur-mail-auto-heberge/). Ce guide ajoute quatre choses que l'article ne traite pas : les droits du jeton recopié au démarrage, la resynchronisation de la graine, la portée réelle de chaque test, et la supervision.

| Élément | Valeur |
|---|---|
| OS | Debian 12 (bookworm) |
| Postfix | 3.7.11 |
| Transport `smtp` | `smtp unix - - y - - smtp`, chroot actif |
| Plugin | `sasl-xoauth2` compilé depuis les sources |
| Flux OAuth | device flow, application Entra mono-tenant, permission déléguée `SMTP.Send` |
| Usage | notifications applicatives, réinitialisations de mot de passe, mails de cron, faible volume |

Debian 13 n'a pas été testé. Tout ce qui suit vaut pour bookworm.

Conventions de lecture : domaine `example.com`, hôte `relay01.example.com`. Les blocs de commande utilisent quatre variables, à définir une fois dans le shell qui les exécute :

```bash
COMPTE="relais@example.com"                       # compte d'envoi
DEST="destinataire@example.com"                   # boîte de contrôle
CLIENT_ID="00000000-0000-0000-0000-000000000000"  # application Entra
TENANT_ID="00000000-0000-0000-0000-000000000000"  # tenant Entra
```

## 1. Application Entra

Dans Entra, **App registrations > New registration** :

| Champ | Valeur |
|---|---|
| Supported account types | Single tenant |
| Redirect URI | Public client/native, `https://login.microsoftonline.com/common/oauth2/nativeclient` |

L'article de référence ne mentionne pas d'URI de redirection. En device flow, le flux ne revient pas sur une URL de l'application : la valeur indiquée ici est celle du client natif Microsoft, et le flux fonctionne avec.

Puis :

- **API permissions > Microsoft Graph > Delegated > `SMTP.Send`**, avec consentement administrateur.
- **Authentication > Advanced settings > Allow public client flows : Yes**. Le device flow est un flux public, sans secret.

Côté Exchange Online, SMTP AUTH doit être autorisé sur la boîte d'envoi, même en OAuth2 :

```powershell
$Compte = "relais@example.com"
Set-CASMailbox -Identity $Compte -SmtpClientAuthenticationDisabled $false
Get-CASMailbox -Identity $Compte | Select SmtpClientAuthenticationDisabled
```

L'activation a été faite par le centre d'administration Exchange (boîte > Mail flow settings > Authenticated SMTP). La forme PowerShell ci-dessus est celle de la documentation Microsoft, pas celle qui a été lancée. L'article de référence indique avoir réussi sans cette activation.

Le compte d'envoi est un compte utilisateur avec une licence Exchange Online. Le device flow est délégué : il agit au nom d'un utilisateur réel, pas d'une application.

## 2. Compiler sasl-xoauth2

Le plugin n'est pas dans les dépôts bookworm.

```bash
apt-get install -y git cmake build-essential pkg-config \
  libcurl4-openssl-dev libjsoncpp-dev libsasl2-dev sasl2-bin
cd /usr/local/src
git clone https://github.com/tarickb/sasl-xoauth2.git
cd sasl-xoauth2 && mkdir build && cd build
cmake -DCMAKE_INSTALL_PREFIX=/usr -DBUILD_DOCS=OFF ..
make && make install
ls /usr/lib/x86_64-linux-gnu/sasl2/ | grep xoauth2   # libsasl-xoauth2.so
```

`sasl-xoauth2-tool` demande la bibliothèque Python `msal`, installée ici par `pip3 install msal --break-system-packages`. Le paquet `python3-msal` existe dans bookworm en 1.21.0 et serait plus propre, mais l'outil n'a pas été testé avec cette version.

L'article de référence liste `python3-distutils-extra` dans les dépendances pour Debian 13. Le paquet existe bien dans trixie. La compilation n'a pas été testée sur cette version.

## 3. Configuration du plugin, deux fois

Un relais Postfix OAuth2 se configure à deux endroits : le fichier du plugin, puis sa copie dans le chroot.

```bash
cat > /etc/sasl-xoauth2.conf << EOF
{
  "client_id": "$CLIENT_ID",
  "client_secret": "",
  "log_full_trace_on_failure": true,
  "token_endpoint": "https://login.microsoftonline.com/$TENANT_ID/oauth2/v2.0/token"
}
EOF
```

`token_endpoint` est indispensable pour Microsoft. Sans lui, le plugin vise l'endpoint Google par défaut et le refresh rend `invalid_client`.

`log_full_trace_on_failure` accepte le booléen `true` comme la chaîne `"yes"` en minuscules. En majuscules, `"YES"` est refusé : le code des versions 0.25 à 0.28 appelle bien un `to_lower` sur la valeur, mais il en jette le résultat (`config.cc:57`), donc la comparaison reste sensible à la casse. La configuration décrite ici utilise le booléen. Cette trace donne les lignes `TokenStore::` dont tout le diagnostic dépend, et elle a un prix : elle écrit l'access token et le refresh_token en clair dans le journal à chaque échec. L'activer le temps du diagnostic, restreindre l'accès au journal, et nettoyer tout extrait avant de le partager. Ce risque vaut pour toutes les versions publiées, 0.28 comprise. Le masquage des jetons (`RedactSecret`) et la correction du `to_lower` sont arrivés dans la branche principale le 14 octobre 2026, deux jours après la 0.28. Le `git clone` de la section 2 compile cette branche : une compilation postérieure à cette date en profite, une version étiquetée ou un paquet non.

Le processus `smtp` est chrooté dans `/var/spool/postfix`, et `/etc/sasl-xoauth2.conf` y est recopié. La copie n'est peut-être pas nécessaire : d'après le code du plugin, Postfix initialise SASL avant d'entrer dans le chroot et la configuration est lue à ce moment-là. Elle ne coûte rien, et elle évite de dépendre de cet ordre d'initialisation.

```bash
grep -E '^smtp\s+unix' /etc/postfix/master.cf   # 5e colonne à y : chroot actif
install -d -m 0755 /var/spool/postfix/etc
install -m 0644 /etc/sasl-xoauth2.conf /var/spool/postfix/etc/sasl-xoauth2.conf
```

## 4. Le jeton : générer, puis donner les droits

Générer le jeton par device flow, dans `/etc/tokens`, hors chroot. Cette copie sert de graine.

```bash
install -d -o root -g postfix -m 0770 /etc/tokens
sasl-xoauth2-tool get-token \
  --client-id "$CLIENT_ID" \
  --tenant "$TENANT_ID" \
  --use-device-flow \
  outlook \
  "/etc/tokens/$COMPTE"
```

Ouvrir la page de connexion par code affichée par l'outil, saisir le code, se connecter avec le compte d'envoi. Le terminal rend `Acquired token.`

Puis la copie chroot. C'est l'étape qui compte :

```bash
install -d -o postfix -g postfix -m 0700 /var/spool/postfix/etc/tokens
install -o postfix -g postfix -m 0600 \
  "/etc/tokens/$COMPTE" \
  "/var/spool/postfix/etc/tokens/$COMPTE"
```

Pourquoi `postfix` comme propriétaire, du dossier et du fichier : à chaque refresh, le plugin écrit le nouveau jeton dans un fichier temporaire du même dossier, puis le renomme. Le processus `smtp` tourne sous l'utilisateur `postfix`. S'il ne peut pas écrire dans le dossier, le refresh réussit côté Microsoft, l'écriture échoue, et l'authentification aussi.

Le nom du fichier temporaire observé dans les journaux, `$COMPTE.108912.1796996549067`, porte le PID et l'horodatage en millisecondes, ce que confirme le code du plugin.

Un jeton créé en `0644` reste lisible par tout compte local qui peut traverser le dossier, alors qu'il contient le refresh_token. C'est le défaut à éviter, même quand le dossier appartient à `postfix` : un `chown -R postfix:postfix` lancé avant que le fichier existe ne s'applique pas à lui. Le mode exact produit par `get-token` dépend du umask de la session, d'où la vérification qui suit.

Un contrôle qui ne ment pas, sous l'utilisateur `postfix` et pas en root :

```bash
runuser -u postfix -- test -w /var/spool/postfix/etc/tokens \
  && runuser -u postfix -- test -w "/var/spool/postfix/etc/tokens/$COMPTE" \
  && echo ecriture-ok
```

## 5. Configuration Postfix OAuth2

```bash
postconf -e 'relayhost = [smtp.office365.com]:587'
postconf -e 'smtp_sasl_auth_enable = yes'
postconf -e 'smtp_sasl_type = cyrus'
postconf -e 'smtp_sasl_mechanism_filter = xoauth2'
postconf -e 'smtp_sasl_password_maps = hash:/etc/postfix/sasl_passwd'
postconf -e 'smtp_sasl_security_options = noanonymous'
postconf -e 'smtp_tls_security_level = encrypt'
postconf -e 'smtp_tls_CAfile = /etc/ssl/certs/ca-certificates.crt'
postconf -e "sender_canonical_maps = static:$COMPTE"
```

`sender_canonical_maps = static:` force tout ce qui sort à partir du compte autorisé. Microsoft refuse les expéditeurs qui ne correspondent pas au compte authentifié. Ce réglage a un effet de bord en panne, décrit dans le post-mortem : il réécrit aussi l'expéditeur vide des avertissements de retard de Postfix.

Le fichier `sasl_passwd` associe le relais au chemin du jeton. Le chemin est vu depuis l'intérieur du chroot, sans le préfixe `/var/spool/postfix` :

```bash
cat > /etc/postfix/sasl_passwd << EOF
[smtp.office365.com]:587 $COMPTE:/etc/tokens/$COMPTE
EOF
chmod 600 /etc/postfix/sasl_passwd
postmap /etc/postfix/sasl_passwd
```

La clé en tête de ligne doit être identique à `relayhost`, crochets et port compris, sinon Microsoft répond `530 5.7.57 Client not authenticated to send mail`. Ne pas lancer `postmap` sur un fichier vide : on fige un `.db` vide.

Un mot sur `mynetworks`. L'article de référence propose d'y ajouter le LAN. Un relais authentifié vers Microsoft ouvert à tout un réseau local devient un relais ouvert pour ce réseau : n'importe quel poste compromis envoie au nom du compte. Limiter aux adresses qui ont besoin d'envoyer.

## 6. Survivre au redémarrage

Le chroot a besoin des CA, du jeton et de la configuration du plugin. Sur Debian 12, l'instance Postfix tourne dans `postfix@-.service`.

`/etc/systemd/system/postfix@-.service.d/10-chroot.conf` :

```ini
[Service]
ExecStartPost=/usr/local/sbin/postfix-chroot-sync.sh
```

`/usr/local/sbin/postfix-chroot-sync.sh` :

```bash
#!/usr/bin/env bash
set -e
C=/var/spool/postfix

install -d -m 0755 "$C/etc/ssl/certs"
install -m 0644 /etc/ssl/certs/ca-certificates.crt "$C/etc/ssl/certs/ca-certificates.crt"
install -m 0644 /etc/sasl-xoauth2.conf "$C/etc/sasl-xoauth2.conf"

install -d -o postfix -g postfix -m 0700 "$C/etc/tokens"
for t in /etc/tokens/*; do
  [ -f "$t" ] || continue
  dest="$C/etc/tokens/$(basename "$t")"
  [ -e "$dest" ] && continue          # ne jamais écraser une copie rafraîchie
  install -o postfix -g postfix -m 0600 "$t" "$dest"
done
```

Sur ce serveur, la recopie des CA et celle du jeton passent par deux drop-ins distincts, posés à des dates différentes. Le script ci-dessus les regroupe en un seul point d'entrée.

La ligne `[ -e "$dest" ] && continue` est volontaire. Le plugin n'ouvre en écriture que le chemin que lui donne `sasl_passwd`, et dans un processus chrooté ce chemin désigne la copie chroot. Ce n'est pas le plugin qui choisit. Si le script l'écrase à chaque démarrage par la graine `/etc`, il réinjecte un refresh_token plus ancien. La documentation Microsoft indique que l'ancien refresh_token n'est pas révoqué quand il sert à en obtenir un nouveau, mais qu'il expire après 90 jours d'inactivité. Une graine vieille de plus de 90 jours est donc à considérer comme morte.

L'article de référence affirme que les CA du chroot sont effacées à chaque redémarrage. Ici, le dossier `etc/tokens` du chroot a survécu à un redémarrage le 14 décembre. Pour les CA, le script de démarrage du paquet Debian 12 donne une explication : quand `smtp_tls_CApath` est défini, ce que fait l'article, il reconstruit `etc/ssl/certs` dans le chroot avec les seuls fichiers `*.pem`, et `ca-certificates.crt` disparaît. C'est une lecture du script, pas une reproduction. Le script ci-dessus recopie le fichier dans tous les cas.

Ordre des opérations : copier les CA avant le premier test d'envoi. L'article de référence redémarre Postfix puis copie les CA ; le premier envoi entre les deux n'a pas de CA dans le chroot.

## 7. Garder la graine à jour

Le plugin ne réécrit que le chemin de `sasl_passwd`, donc la copie chroot. `/etc/tokens/$COMPTE` reste à sa date de génération. Si un jour le chroot est vidé, la graine figée revient, avec un refresh_token peut-être expiré après 90 jours d'inactivité. On retombe en `invalid_grant` sans changement visible.

Un [timer systemd](/systemd-timers-alternative-cron-linux/) qui recopie le chroot vers la graine quand il est plus récent :

`/usr/local/bin/postfix-token-seed.sh` :

```bash
#!/usr/bin/env bash
set -eu
SRC=/var/spool/postfix/etc/tokens
DST=/etc/tokens
[ -d "$SRC" ] && [ -d "$DST" ] || exit 0
for t in "$SRC"/*; do
  [ -f "$t" ] || continue
  n="$(basename "$t")"
  if [ ! -e "$DST/$n" ] || [ "$t" -nt "$DST/$n" ]; then
    tmp="$(mktemp "$DST/.$n.XXXXXX")"
    cat "$t" > "$tmp"
    chown root:postfix "$tmp"
    chmod 0660 "$tmp"
    mv -f "$tmp" "$DST/$n"
  fi
done
```

`/etc/systemd/system/postfix-token-seed.service` :

```ini
[Unit]
Description=Recopie le jeton OAuth2 rafraichi du chroot vers /etc/tokens

[Service]
Type=oneshot
ExecStart=/usr/local/bin/postfix-token-seed.sh
```

`/etc/systemd/system/postfix-token-seed.timer` :

```ini
[Unit]
Description=Recopie periodique du jeton OAuth2 vers /etc/tokens

[Timer]
OnBootSec=5min
OnUnitActiveSec=5min
AccuracySec=1min
Unit=postfix-token-seed.service

[Install]
WantedBy=timers.target
```

```bash
systemctl daemon-reload
systemctl enable --now postfix-token-seed.timer
```

Le code est déployé depuis le 14 décembre 2026. Au moment de la rédaction, le recul d'exploitation se limitait à quelques heures.

## 8. Tester un relais Postfix OAuth2, et savoir ce que chaque test prouve

| Test | Ce qu'il prouve | Ce qu'il ne prouve pas |
|---|---|---|
| `sasl-xoauth2-tool test-token-refresh /etc/tokens/$COMPTE` en root | le refresh_token est accepté par Microsoft | rien sur le chroot, ni sur les droits de `postfix` |
| Envoi juste après le device flow, `status=sent` | configuration, plugin, TLS, CA dans le chroot, et probablement un premier refresh : `get-token` écrit une expiration à 0 dans le code des versions 0.25 et 0.27 | que les droits tiendront au prochain redémarrage, ni les refresh suivants |
| `runuser -u postfix -- test -w` sur dossier et fichier | le refresh pourra écrire | que Microsoft accepte le refresh |
| Envoi après un redémarrage de Postfix, puis un second envoi une fois l'access token expiré, journal sans `TokenStore::Write ... denied` | la chaîne complète | la tenue dans le temps, d'où la supervision |

À propos de `test-token-refresh` : le refresh renvoie un nouveau refresh_token, le journal le dit (`response includes updated refresh token`), mais l'outil ne l'enregistre pas. Il ouvre le jeton en lecture seule dans le code des versions 0.25 et 0.27, et ici la date de `/etc/tokens/$COMPTE` n'a pas bougé après le test. Il ne fait donc pas diverger la graine et la copie chroot. La documentation Microsoft précise que l'ancien refresh_token reste valable après usage.

Un piège avant de le lancer : l'outil force la trace complète vers stderr quel que soit le réglage de `log_full_trace_on_failure` (`test_config.cc:80-82`). En cas d'échec, jusqu'à la 0.28 comprise, l'access token et le refresh_token s'affichent en clair sur le terminal, et restent dans son défilement ou dans l'enregistrement de session s'il y en a un. Rediriger stderr vers un fichier en `0600` qu'on efface ensuite.

Reste le refresh réel, celui qui écrit. La voie longue, sans manipulation de fichier : envoyer un message, attendre plus d'une heure, envoyer un second message, puis lire le journal. Un access token Microsoft vit 60 à 90 minutes, donc le second envoi rafraîchit nécessairement le jeton. La ligne utile est `TokenStore::GetAccessToken: token expired. refreshing.` suivie, si tout va bien, d'un `status=sent`.

```bash
echo test | mail -s "test refresh" "$DEST"
# attendre plus d'une heure
echo test | mail -s "test refresh 2" "$DEST"
journalctl -u postfix@- --since "-2h" --no-pager | grep -E 'TokenStore::(Refresh|Write)|status='
```

C'est la seule voie qui a été jouée ici. Elle est lente, et c'est son intérêt : elle ne modifie ni le jeton ni les droits, et elle reproduit exactement ce que fera le relais en production.

## 9. Lire le journal

Sur Debian 12 sans rsyslog, pas de `/var/log/mail.log`. Tout passe par journald, dont les filtres sont détaillés dans le [guide journalctl](/journalctl-guide-logs-systemd-linux/).

```bash
journalctl -u postfix@- --since "-2h" --no-pager | grep -E 'TokenStore::(Refresh|Write)|AADSTS|generic failure'
```

`SASL authentication failed; cannot authenticate to server smtp.office365.com` a au moins deux causes, que seul le plugin distingue. Le suffixe `generic failure` a été relevé sur la première ; la seconde rend peut-être un autre libellé.

| Ligne du plugin | Cause |
|---|---|
| `TokenStore::Refresh: code=200` puis `TokenStore::Write: ... Permission denied` | la copie chroot n'est pas inscriptible par `postfix` |
| `code=400` avec `invalid_grant` ou `AADSTS700082` | `AADSTS700082` : refresh_token expiré, 90 jours sans refresh. `invalid_grant` seul : expiré ou révoqué |

Les deux lignes ont été vues, chacune sur un incident en production. Sur un relais Postfix OAuth2, ces deux entrées suffisent au diagnostic. Le détail est dans le post-mortem.

## 10. Superviser

Sans supervision, ce relais est resté muet trois mois une première fois, refresh_token expiré par inactivité. La seconde fois, une alerte sur la file est arrivée au bout de vingt-neuf heures, et la panne a duré près de trois jours. Ce qui l'aurait vue plus tôt :

1. un envoi réel quotidien, le canari ;
2. le test d'écriture du jeton sous `postfix` ;
3. la taille de la file.

Un relais Postfix OAuth2 muet ne se voit pas dans un healthcheck qui contrôle la présence des fichiers. Les scripts et le câblage Zabbix sont détaillés dans le post-mortem. Un envoi au moins mensuel repousse l'expiration par inactivité du refresh_token, fixée à 90 jours par la documentation Microsoft. L'expiration a été constatée une fois.

## 11. Après chaque mise à jour

Une montée de version de la plateforme qui héberge Postfix a réécrit `/etc/mailname` le jour de la mise à jour. Les mails de cron sont repartis vers `"root@relay01"@example.com`, une adresse refusée par Microsoft. Le lien de cause avec la mise à jour est déduit de l'horodatage du fichier.

Le remède tient en deux règles : `/etc/mailname` doit contenir un nom d'hôte, pas une adresse, et l'alias `root` doit pointer vers une adresse que le relais a le droit d'utiliser.

```bash
printf 'relay01.example.com\n' > /etc/mailname
postconf -e 'myorigin = /etc/mailname'
grep -q '^root:' /etc/aliases || printf 'root: %s\n' "$COMPTE" >> /etc/aliases
newaliases
```

Liste à repasser :

```bash
cat /etc/mailname                                    # un nom d'hôte, pas une adresse
grep ^root: /etc/aliases
postconf -n | grep -E 'relayhost|sasl|canonical|myorigin'
grep -c relayhost /etc/postfix/main.cf               # 1
cat /etc/postfix/sasl_passwd                          # non vide
ls -l /usr/lib/x86_64-linux-gnu/sasl2/libsasl-xoauth2.so
ls -la /var/spool/postfix/etc/ /var/spool/postfix/etc/tokens/
runuser -u postfix -- test -w /var/spool/postfix/etc/tokens && echo ecriture-ok
```

Si la plateforme génère `main.cf` depuis des gabarits, ce qui est fréquent sur les appliances et les IPBX, la configuration du relais va dans le gabarit, pas dans `main.cf` : la prochaine régénération efface tout le reste.

💡 À lire aussi : [Relais Postfix OAuth2 : cinq minutes après le redémarrage](/postfix-oauth2-post-mortem-relais/), dans la même veine que cet article.

## Ce que ce guide ne couvre pas

Debian 13 : non testé. Le flux client credentials (application sans utilisateur, sans device flow) : non testé, alors qu'il éviterait l'expiration par inactivité. Les limites d'envoi de Microsoft 365 sur SMTP AUTH : touchées une fois lors d'une reprise de file, sans mesure. Un volume d'envoi important : ce relais envoie quelques dizaines de mails par jour au plus. La procédure de régénération du jeton quand le device flow tombe sur une MFA ou un accès conditionnel : faite à la main, pas documentée ici. Le comportement de `sasl-xoauth2` sur plusieurs comptes en parallèle : un seul compte sur ce relais Postfix OAuth2.
