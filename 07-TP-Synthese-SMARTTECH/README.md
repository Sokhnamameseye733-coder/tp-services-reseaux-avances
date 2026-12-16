# TP de synthèse : infrastructure automatisée de SMARTTECH (glsi.lan)

Module Services Réseaux Avancés, Dr. Kéba GUEYE, L3 GLSI-C, ESP/UCAD, 2026-2027.
Réalisé par Sokhna Mame Seye Mbacké MBOUP (TP fait en solo).

Ce dépôt fait fonctionner ensemble les services déjà installés dans les TP précédents (DHCP Kea, DNS BIND9, SSH, RDP, noVNC) autour d'un partage de fichiers SMB/Samba, pour la PME fictive SMARTTECH. Les comptes et les droits sont décrits dans un seul fichier YAML, appliqués par un script relançable, et vérifiés par une suite de tests lancée en une commande depuis cli-linux.

## Schéma

```
                         Internet
                            |
                      box Wi-Fi (DHCP)
                            |
          +-----------------+-----------------+
          | Wi-Fi                             | pont (enp0s3, DHCP de la box)
   +------+----------------+          +-------+-------------------------------+
   | PC-WIN (Windows 11)   |          | srv (Ubuntu 24.04)                    |
   | partage Direction     |          | Kea, BIND9, Samba, SSH, xrdp, noVNC   |
   +------+----------------+          +-------+-------------------------------+
          | hote uniquement                   | hote uniquement (enp0s8)
          | 192.168.56.1                      | 192.168.56.10
   =======+===================================+==================  192.168.56.0/24
                                              |
                                      +-------+--------+
                                      | cli-linux      |
                                      | 192.168.56.50  |  (adresse reservee par Kea)
                                      +----------------+
```

Kea n'écoute que sur `enp0s8` (carte hôte uniquement), jamais sur la carte en pont, pour ne pas distribuer d'adresses sur le réseau de la box. Le serveur DHCP intégré de VirtualBox est désactivé sur le réseau hôte uniquement.

## Plan d'adressage

| Machine | Nom DNS | Adresse | Attribution |
| --- | --- | --- | --- |
| PC-WIN | pc-win.glsi.lan | 192.168.56.1 | fixe (carte hôte uniquement VirtualBox) |
| srv | srv.glsi.lan | 192.168.56.10 | fixe (netplan) |
| cli-linux | cli-linux.glsi.lan | 192.168.56.50 | réservation Kea (MAC 08:00:27:55:cc:d6) |
| autres clients | | 192.168.56.100 à 150 | pool Kea |

Alias : `fichiers.glsi.lan` et `bureau.glsi.lan` pointent vers `srv` (CNAME). Kea distribue le DNS 192.168.56.10 et le domaine `glsi.lan`.

## Matrice des droits

Source unique : [`spec/matrice-droits.yaml`](spec/matrice-droits.yaml).

| Utilisateur | Groupes | projets | direction | homes |
| --- | --- | --- | --- | --- |
| bouki | glsi | écriture | aucun | son dossier uniquement |
| toto | glsi | écriture | lecture | son dossier uniquement |
| dg | glsi, direction | écriture | écriture | son dossier uniquement |

Sécurité Samba : SMB3 minimum, signature obligatoire, chiffrement exigé sur `direction`, aucun accès invité ou anonyme, écoute limitée à `enp0s8` et au réseau 192.168.56.0/24, NetBIOS (port 139) désactivé.

## Contenu du dépôt

| Chemin | Rôle |
| --- | --- |
| `spec/matrice-droits.yaml` | qui accède à quoi, en lecture ou en écriture |
| `config/srv/` | fichiers de configuration versionnés : `kea/kea-dhcp4.conf`, `bind/` (options, zones), `samba/smb.conf` et `partages.conf` (généré), `ssh/sshd_config.d/10-smarttech.conf`, `netplan/`, `systemd/novnc.service` |
| `config/cli/fstab-direction.txt` | montage permanent du partage Windows sur cli-linux |
| `scripts/srv/deploy.sh` | installe les configurations sur srv, les vérifie et redémarre les services |
| `scripts/srv/provision.py` | lit la matrice et crée ou met à jour groupes, utilisateurs, comptes Samba, dossiers et partages (relançable) |
| `scripts/cli/setup-client.sh` | prépare cli-linux et monte le partage Windows |
| `scripts/windows/setup-pcwin.ps1` | configure PC-WIN (SMBv1, utilisateur, groupe, NTFS, partage, pare-feu, NRPT) |
| `scripts/windows/restore-pcwin.ps1` | remet PC-WIN en état |
| `tests/run_tests.sh` | tous les tests, en une commande, depuis cli-linux |
| `tests/preuve_chiffrement.sh` | preuve du chiffrement par capture tcpdump avant/après |
| `docs/preuves/` | rapport de tests et preuve de chiffrement générés |

Aucun mot de passe n'est versionné : les mots de passe Samba sont générés dans `/etc/smarttech/secrets` sur srv (droits 600), celui du compte Windows est saisi au lancement du script et rangé sur cli-linux dans `/root/.smbcredentials-pcwin` (droits 600).

## Mise en route

1. VirtualBox : réseau hôte uniquement 192.168.56.1/24 avec son serveur DHCP désactivé ; carte 2 de srv et carte de cli-linux sur ce réseau.
2. srv : `git clone` du dépôt, puis `sudo bash scripts/srv/deploy.sh`.
3. Clés SSH depuis PC-WIN et cli-linux (`ssh-keygen -t ed25519`, puis copie de la clé publique dans `~/.ssh/authorized_keys` de srv), puis `sudo bash scripts/srv/deploy.sh --ssh` pour n'autoriser que les clés. Le script refuse de le faire si aucune clé n'est enregistrée.
4. srv : `sudo python3 scripts/srv/provision.py`.
5. PC-WIN, PowerShell en administrateur : `.\scripts\windows\setup-pcwin.ps1`.
6. cli-linux : copie du dépôt depuis srv (`scp -r`), puis `sudo bash scripts/cli/setup-client.sh`.
7. cli-linux : `bash tests/run_tests.sh`, puis `sudo bash tests/preuve_chiffrement.sh`.
8. Fin du TP : `.\scripts\windows\restore-pcwin.ps1` sur PC-WIN.

## Démonstration : ajout d'un utilisateur

```bash
# sur srv : ajouter par exemple
#   - nom: awa
#     groupes: [glsi]
nano spec/matrice-droits.yaml
sudo python3 scripts/srv/provision.py      # crée awa, son compte Samba, met à jour les partages
# sur cli-linux
bash tests/run_tests.sh               # les tests de awa sont générés à partir du YAML
```

Le rapport de tests le plus récent est dans [`docs/preuves/rapport-tests.txt`](docs/preuves/rapport-tests.txt).
