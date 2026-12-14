# TP 6 : Partage de fichiers entre Windows et Linux

**SMB sous Windows et Samba sous Linux**

Université Cheikh Anta Diop de Dakar (UCAD), École Supérieure Polytechnique (ESP), Département Génie Informatique  
Licence 3 GLSI-C, année universitaire 2026-2027  
Module : Services Réseaux Avancés, Dr. Kéba GUEYE  
Réalisé par : Sokhna Mame Seye Mbacké MBOUP

Version PDF du rapport : [Rapport_TP_SMB_Samba_Sokhna_MBOUP.pdf](Rapport_TP_SMB_Samba_Sokhna_MBOUP.pdf)

## Table des matières

- [Résumé](#résumé)
- [Introduction](#introduction)
- [I. Architecture du TP](#i-architecture-du-tp)
- [II. Partage d'un dossier Windows](#ii-partage-dun-dossier-windows)

  - [1. Profil du réseau](#1-profil-du-réseau)
  - [2. Versions du protocole SMB](#2-versions-du-protocole-smb)
  - [3. Utilisateurs et groupe](#3-utilisateurs-et-groupe)
  - [4. Partage du dossier](#4-partage-du-dossier)
- [III. Accès au partage Windows depuis Linux](#iii-accès-au-partage-windows-depuis-linux)
- [IV. Partage d'un dossier Linux avec Samba](#iv-partage-dun-dossier-linux-avec-samba)

  - [1. Installation de Samba](#1-installation-de-samba)
  - [2. Utilisateur et dossier partagé](#2-utilisateur-et-dossier-partagé)
  - [3. Déclaration du partage](#3-déclaration-du-partage)
  - [4. Vérification et démarrage](#4-vérification-et-démarrage)
- [V. Tests du partage Linux](#v-tests-du-partage-linux)
- [VI. Remarques](#vi-remarques)
- [Conclusion](#conclusion)

## Résumé

Ce rapport présente le partage de fichiers entre Windows et Linux avec le protocole SMB. Dans un premier temps, un dossier du PC Windows 11 a été partagé et consulté depuis une machine virtuelle Ubuntu avec smbclient. Dans un second temps, Samba a été installé sur Ubuntu pour partager un dossier Linux, accessible depuis Windows. Les deux sens ont fonctionné : un dossier créé depuis Linux et un dossier créé depuis Windows apparaissent dans le même partage. Le TP a été réalisé en classe le 11 décembre 2026 ; les commandes et leurs sorties proviennent de l'historique PowerShell et du journal de session enregistré sur la machine virtuelle.

## Introduction

SMB (Server Message Block) est le protocole de partage de fichiers et d'imprimantes de Windows. Il fonctionne sur le port TCP 445. Sa première version, SMB1, est obsolète et vulnérable : elle a notamment été exploitée par le rançongiciel WannaCry en 2017. Les versions actuelles, SMB2 et SMB3, apportent de meilleures performances et le chiffrement des échanges.

Samba est l'implémentation libre de SMB pour Linux. Elle permet à une machine Linux d'accéder aux partages Windows, grâce au client smbclient, et de partager ses propres dossiers avec des postes Windows, grâce au service smbd. Les utilisateurs Samba disposent d'un mot de passe propre, distinct de leur mot de passe Linux.

L'objectif du TP est de mettre en place un partage dans les deux sens : un dossier Windows accessible depuis Linux, puis un dossier Linux accessible depuis Windows, chacun réservé à des utilisateurs authentifiés.

## I. Architecture du TP

Deux machines du même réseau local ont été utilisées :

- Serveur SMB Windows : PC Windows 11 (SOKHNA-PC), adresse 192.168.1.4, qui partage le dossier Service_reseau ;
- Machine Linux : machine virtuelle Ubuntu 24.04 (sokhna-VirtualBox), carte en accès par pont, adresse 192.168.1.22 ; elle est d'abord cliente du partage Windows, puis serveur Samba du partage partagelinux.

Les noms des partages étaient libres : la classe a retenu GLSI pour le groupe Windows et Service_reseau pour le dossier partagé.

## II. Partage d'un dossier Windows

### 1. Profil du réseau

Windows applique des règles de pare-feu différentes selon le profil du réseau. En profil Public, la découverte du réseau et le partage de fichiers sont bloqués. Le réseau Wi-Fi utilisé était en profil Public ; il a été passé en profil Privé à partir de son numéro d'interface (InterfaceIndex 18). Toutes les commandes Windows ont été lancées dans PowerShell en tant qu'administrateur.

```bash
Get-NetConnectionProfile
```

<p align="center"><img src="images/figure-01.png" alt="Figure 1" width="700"></p>

<p align="center"><em>Figure 1 : Profil réseau initial : Public</em></p>

```bash
Set-NetConnectionProfile -InterfaceIndex 18 -NetworkCategory Private
```

<p align="center"><img src="images/figure-02.png" alt="Figure 2" width="700"></p>

<p align="center"><em>Figure 2 : Passage du réseau en profil Privé</em></p>

### 2. Versions du protocole SMB

La fonctionnalité SMB1 est désactivée (State : Disabled) et le serveur SMB de Windows n'accepte que SMB2 et ses successeurs (EnableSMB1Protocol : False, EnableSMB2Protocol : True). C'est la configuration recommandée : aucune action n'a été nécessaire.

```bash
Get-WindowsOptionalFeature -Online -FeatureName SMB1Protocol
Get-SmbServerConfiguration | Select-Object EnableSMB1Protocol, EnableSMB2Protocol
```

<p align="center"><img src="images/figure-03.png" alt="Figure 3" width="700"></p>

<p align="center"><em>Figure 3 : La fonctionnalité SMB1 est désactivée</em></p>

<p align="center"><img src="images/figure-04.png" alt="Figure 4" width="700"></p>

<p align="center"><em>Figure 4 : SMB1 refusé, SMB2 accepté par le serveur</em></p>

### 3. Utilisateurs et groupe

L'accès au partage est réservé à des comptes locaux. Deux utilisateurs, etudiant1 et etudiant2, ont été créés avec le mot de passe de TP « passer », puis regroupés dans un groupe local GLSI. Un groupe permet de donner les droits une seule fois pour tous ses membres.

```bash
New-LocalUser -Name "etudiant1" -Password (ConvertTo-SecureString "passer" -AsPlainText -Force)
New-LocalUser -Name "etudiant2" -Password (ConvertTo-SecureString "passer" -AsPlainText -Force)
```

<p align="center"><img src="images/figure-05.png" alt="Figure 5" width="700"></p>

<p align="center"><em>Figure 5 : Création des utilisateurs etudiant1 et etudiant2</em></p>

```bash
New-LocalGroup -Name "GLSI" -Description "groupe de partage de ressources GLSI"
Add-LocalGroupMember -Group "GLSI" -Member "etudiant1"
Add-LocalGroupMember -Group "GLSI" -Member "etudiant2"
Get-LocalGroupMember -Group "GLSI"
```

<p align="center"><img src="images/figure-06.png" alt="Figure 6" width="700"></p>

<p align="center"><em>Figure 6 : Création du groupe GLSI et ajout des deux utilisateurs</em></p>

### 4. Partage du dossier

Le dossier Service_reseau, sur le Bureau, a ensuite été partagé avec un accès complet pour etudiant1 :

```bash
New-SmbShare -Name "GLSI" -Path "C:\Users\hppro\OneDrive\Desktop\Service_reseau" -FullAccess "etudiant1"
```

## III. Accès au partage Windows depuis Linux

Sur Ubuntu, le paquet smbclient fournit un client SMB en ligne de commande, et cifs-utils permet de monter un partage dans l'arborescence Linux. Après vérification de l'accès à Internet, les deux paquets ont été installés.

```bash
ping -c 4 8.8.8.8
sudo apt install smbclient cifs-utils -y
sudo su
```

Avant de se connecter, la commande nc (netcat) a vérifié que le port 445 du PC Windows était joignable. La réponse confirme que le pare-feu Windows laisse passer SMB depuis que le réseau est en profil Privé. La connexion avec le compte etudiant1 a ensuite réussi : smbclient affiche son invite smb: \>.

```bash
nc -zv 192.168.1.4 445
smbclient //192.168.1.4/Service_reseau -U etudiant1
```

Extrait du journal de session :

```bash
Connection to 192.168.1.4 445 port [tcp/microsoft-ds] succeeded!
Password for [WORKGROUP\etudiant1]:
Try "help" to get a list of possible commands.
smb: \>
```

Dans cette invite, ls liste les fichiers du partage, get télécharge un fichier vers Linux, put envoie un fichier vers Windows, et exit ferme la session.

## IV. Partage d'un dossier Linux avec Samba

### 1. Installation de Samba

Le paquet samba fournit le service smbd, qui joue le rôle de serveur SMB. La version installée est Samba 4.19.5.

```bash
apt install samba samba-common-bin -y
smbd --version
```

```bash
Version 4.19.5-Ubuntu
```

### 2. Utilisateur et dossier partagé

Un utilisateur système sambauser a été créé sans dossier personnel (-M) et sans shell de connexion (-s /usr/sbin/nologin) : il ne peut pas ouvrir de session sur Linux et sert uniquement à l'authentification Samba. Le dossier /srv/samba/partagelinux lui appartient. Les droits 2770 donnent tous les droits au propriétaire et au groupe, aucun aux autres, et le bit setgid (le 2) fait hériter le groupe du dossier à tous les fichiers créés dedans.

```bash
useradd -M -s /usr/sbin/nologin sambauser
mkdir -p /srv/samba/partagelinux
chown sambauser:sambauser /srv/samba/partagelinux
chmod 2770 /srv/samba/partagelinux
```

Samba tient sa propre base de mots de passe. smbpasswd -a ajoute sambauser à cette base avec un mot de passe Samba, et smbpasswd -e active le compte.

```bash
smbpasswd -a sambauser
smbpasswd -e sambauser
```

Extrait du journal de session :

```bash
New SMB password:
Retype new SMB password:
Added user sambauser.
Enabled user sambauser.
```

### 3. Déclaration du partage

Le partage a été déclaré à la fin du fichier /etc/samba/smb.conf, dans une section dont le nom entre crochets est le nom du partage vu par les clients :

```bash
cd /etc/samba
nano smb.conf
```

```bash
[partagelinux]
   comment = dossier partage par linux
   path = /srv/samba/partagelinux
   available = yes
   valid users = sambauser
   read only = no
   browseable = yes
   writable = yes
   create mask = 0660
   directory mask = 2770
```

- path : dossier Linux partagé ;
- valid users : seuls les utilisateurs listés peuvent se connecter ;
- read only = no et writable = yes : le partage est accessible en écriture ;
- browseable = yes : le partage apparaît dans la liste des partages du serveur ;
- create mask et directory mask : droits donnés aux fichiers (0660) et dossiers (2770) créés par les clients.

### 4. Vérification et démarrage

La commande testparm vérifie la syntaxe de smb.conf et affiche la configuration réellement chargée.

```bash
testparm
```

Extrait du journal de session :

```bash
Load smb config files from /etc/samba/smb.conf
Unknown parameter encountered: "valid user"
Ignoring unknown parameter "valid user"
Loaded services file OK.
WARNING: The 'netbios name' is too long (max. 15 chars).
Server role: ROLE_STANDALONE
...
[partagelinux]
        comment = dossier partage par linux
        create mask = 0660
        directory mask = 02770
        path = /srv/samba/partagelinux
        read only = No
```

Deux remarques ressortent de cette vérification. D'abord, le paramètre avait été saisi « valid user » en classe : testparm l'a signalé comme inconnu et l'a ignoré, si bien que la restriction d'accès à sambauser ne s'appliquait pas. Le nom correct est valid users, avec un s, comme indiqué plus haut. Ensuite, l'avertissement sur le nom NetBIOS vient du nom d'hôte sokhna-VirtualBox, qui compte 17 caractères alors que NetBIOS en accepte 15 ; il est sans conséquence pour le partage. On remarque aussi que testparm n'affiche que les paramètres différents des valeurs par défaut : browseable = yes, par exemple, n'apparaît pas.

Le service a ensuite été redémarré pour prendre en compte la configuration, puis activé au démarrage de la machine.

```bash
systemctl restart smbd
systemctl enable smbd
systemctl status smbd
```

Extrait du journal de session :

```bash
● smbd.service - Samba SMB Daemon
     Loaded: loaded (/usr/lib/systemd/system/smbd.service; enabled; preset: enabled)
     Active: active (running) since Fri 2026-12-11 16:04:48 GMT; 47s ago
     Status: "smbd: ready to serve connections..."
```

## V. Tests du partage Linux

Le partage a d'abord été testé sur la machine Linux elle-même, en se connectant avec smbclient en tant que sambauser. Un dossier testwindows a été créé dans le partage.

```bash
smbclient //localhost/partagelinux -U sambauser
```

Extrait du journal de session :

```bash
smb: \> mkdir testwindows
smb: \> ls
  .                    D        0  Fri Dec 11 16:07:31 2026
  ..                   D        0  Fri Dec 11 16:07:31 2026
  testwindows          D        0  Fri Dec 11 16:07:31 2026
```

Le partage a ensuite été ouvert depuis le PC Windows, à l'adresse \\192.168.1.22\partagelinux, avec le compte sambauser et son mot de passe Samba, et un dossier testlinux y a été créé. Un nouveau ls dans la session smbclient montre ce dossier, créé à 16 h 09, à côté de testwindows :

```bash
smb: \> ls
  .                    D        0  Fri Dec 11 16:10:11 2026
  ..                   D        0  Fri Dec 11 16:10:11 2026
  testwindows          D        0  Fri Dec 11 16:07:31 2026
  testlinux            D        0  Fri Dec 11 16:09:54 2026
```

Le partage fonctionne donc dans les deux sens : les fichiers créés d'un côté sont visibles de l'autre.

Les commandes tapées côté Windows pour cette étape ne sont pas enregistrées : l'invite de commandes (CMD) ne conserve pas son historique sur le disque. Les commandes équivalentes sont les suivantes :

```bash
net use Z: \\192.168.1.22\partagelinux /user:sambauser
mkdir Z:\testlinux
dir Z:\
net use Z: /delete
```

## VI. Remarques

- Captures : la machine a dû être éteinte brutalement pendant la séance, ce qui a empêché d'enregistrer l'historique bash. Les commandes Linux et leurs sorties ont été retrouvées dans le journal de session que la machine virtuelle enregistre en temps réel depuis le TP d'administration système ; elles sont reproduites ici sous forme d'extraits ;
- Mots de passe : le mot de passe « passer » est un mot de passe de TP ; il ne doit pas être utilisé en dehors d'un laboratoire ;
- Sécurité : SMB1 doit rester désactivé, et un partage ne doit être accessible qu'à des utilisateurs authentifiés, ce que permettent les comptes Windows du groupe GLSI et le paramètre valid users de Samba.

## Conclusion

Ce TP a permis de mettre en place un partage de fichiers entre Windows et Linux dans les deux sens. Côté Windows, il a fallu passer le réseau en profil Privé, vérifier que seul SMB2 était actif, créer des utilisateurs et un groupe, puis partager le dossier. Côté Linux, smbclient a donné accès au partage Windows, et Samba a permis de partager un dossier Linux avec des droits maîtrisés. La commande testparm s'est montrée indispensable : elle a révélé une faute de frappe dans un paramètre que Samba ignorait sans autre avertissement.
