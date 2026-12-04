# TP 3 : Configuration et utilisation de VNC et noVNC

**Prise de contrôle à distance sous Linux**

Université Cheikh Anta Diop de Dakar (UCAD), École Supérieure Polytechnique (ESP), Département Génie Informatique  
Licence 3 GLSI-C, année universitaire 2026-2027  
Module : Services Réseaux Avancés, Dr. Kéba GUEYE  
Réalisé par : Sokhna Mame Seye Mbacké MBOUP

Version Word du rapport : [Rapport_TP_VNC_noVNC_Sokhna_MBOUP.docx](Rapport_TP_VNC_noVNC_Sokhna_MBOUP.docx)

## Table des matières

- [Résumé](#résumé)
- [Introduction](#introduction)
- [I. Environnement de travail](#i-environnement-de-travail)
- [II. TP VNC : installation et configuration du serveur](#ii-tp-vnc-installation-et-configuration-du-serveur)
  - [1. Mise à jour du système](#1-mise-à-jour-du-système)
  - [2. Installation de TigerVNC et de XFCE](#2-installation-de-tigervnc-et-de-xfce)
  - [3. Initialisation du serveur VNC](#3-initialisation-du-serveur-vnc)
  - [4. Configuration du fichier xstartup](#4-configuration-du-fichier-xstartup)
  - [5. Mise à jour complète et correction](#5-mise-à-jour-complète-et-correction)
  - [6. Relancement du serveur VNC](#6-relancement-du-serveur-vnc)
- [III. TP VNC : connexion depuis le client Windows](#iii-tp-vnc-connexion-depuis-le-client-windows)
  - [1. Vérifications réseau](#1-vérifications-réseau)
  - [2. Installation du client TigerVNC](#2-installation-du-client-tigervnc)
  - [3. Connexion et tests](#3-connexion-et-tests)
- [IV. TP VNC : sécurisation par un tunnel SSH](#iv-tp-vnc-sécurisation-par-un-tunnel-ssh)
  - [1. Fermeture du port VNC au réseau](#1-fermeture-du-port-vnc-au-réseau)
  - [2. Connexion à travers le tunnel](#2-connexion-à-travers-le-tunnel)
  - [3. Vérification du chiffrement](#3-vérification-du-chiffrement)
- [V. TP noVNC : installation](#v-tp-novnc-installation)
  - [1. Installation de noVNC](#1-installation-de-novnc)
  - [2. Installation de Websockify](#2-installation-de-websockify)
- [VI. TP noVNC : accès depuis le navigateur](#vi-tp-novnc-accès-depuis-le-navigateur)
  - [1. Lancement de noVNC](#1-lancement-de-novnc)
  - [2. Connexion depuis le navigateur](#2-connexion-depuis-le-navigateur)
  - [3. Sécurisation avec un tunnel SSH](#3-sécurisation-avec-un-tunnel-ssh)
- [VII. Stabilité au redémarrage](#vii-stabilité-au-redémarrage)
  - [1. Constat](#1-constat)
  - [2. Création des services systemd](#2-création-des-services-systemd)
  - [3. Vérification](#3-vérification)
- [VIII. Questions de réflexion](#viii-questions-de-réflexion)
  - [1. Utilité de Websockify dans l'architecture de noVNC](#1-utilité-de-websockify-dans-larchitecture-de-novnc)
  - [2. Différences entre noVNC et les clients VNC classiques](#2-différences-entre-novnc-et-les-clients-vnc-classiques)
  - [3. Avantages et inconvénients de noVNC par rapport à une application native](#3-avantages-et-inconvénients-de-novnc-par-rapport-à-une-application-native)
- [Conclusion](#conclusion)

## Résumé

Ce rapport présente la mise en place d'une prise de contrôle à distance d'un bureau Linux avec VNC et noVNC. Un serveur TigerVNC a été installé sur une machine virtuelle Ubuntu 24.04 avec l'environnement de bureau XFCE. La connexion a d'abord été testée avec le client TigerVNC Viewer, puis directement dans un navigateur avec noVNC. Dans les deux cas, l'accès a été sécurisé par un tunnel SSH, avec une vérification concrète du chiffrement, et les services ont été configurés avec systemd pour démarrer automatiquement en n'écoutant qu'en local. Plusieurs problèmes réels ont été résolus en chemin : affichage :1 déjà occupé, comportement de xstartup avec TigerVNC 1.13, dépendance à D-Bus, interférence avec Wayland, refus de pip imposé par la règle PEP 668 et blocage de l'affichage local après une mise à jour du noyau, contourné grâce à SSH.

## Introduction

VNC (Virtual Network Computing) est un système de prise de contrôle à distance d'un environnement graphique. Il repose sur le protocole RFB (Remote Framebuffer) : le serveur envoie l'image de l'écran au client, et le client renvoie les actions du clavier et de la souris. Un serveur VNC écoute sur le port 5900 + n, où n est le numéro de l'affichage : l'affichage :1 correspond au port 5901, l'affichage :2 au port 5902.

noVNC est un client VNC écrit en JavaScript, qui fonctionne directement dans un navigateur web. Il s'appuie sur Websockify, une passerelle qui traduit les WebSockets du navigateur en connexion TCP vers le serveur VNC.

L'objectif de ces deux TP est d'installer et de configurer un serveur VNC sur une machine Linux, de s'y connecter depuis un client VNC puis depuis un navigateur avec noVNC, de sécuriser ces accès avec des tunnels SSH, et enfin de faire démarrer automatiquement les services.

## I. Environnement de travail

Le serveur est la machine virtuelle Ubuntu 24.04 `sokhna-VirtualBox`, déjà utilisée pour le TP SSH, avec sa carte réseau en mode pont. Le client est l'ordinateur hôte sous Windows 11.

Le TP a été réalisé en plusieurs séances. Lors de la première, faite à l'école avec un partage de connexion du téléphone, la VM avait l'adresse 10.179.92.183. Les séances suivantes ont été faites sur le Wi-Fi de la maison : la VM avait alors l'adresse 192.168.1.22 et le client Windows l'adresse 192.168.1.19. Ces changements viennent de la distribution automatique des adresses par DHCP.

Un dossier de travail a été créé pour le TP dans le répertoire personnel.

```bash
mkdir -p ~/SRA/TP_VNC
cd ~/SRA/TP_VNC
ip a
```

<p align="center"><img src="images/figure-01.png" alt="Figure 1" width="700"></p>

<p align="center"><em>Figure 1 : Dossier de travail et adresse de la VM lors de la première séance</em></p>

## II. TP VNC : installation et configuration du serveur

### 1. Mise à jour du système

Le sujet demande de mettre le système à jour avec `sudo apt update && sudo apt upgrade -y`. Lors de la première séance, la mise à jour complète téléchargeait de nombreux paquets de micrologiciels (`linux-firmware`) et n'avait atteint que 10 % au bout d'une heure, avec la connexion mobile. Elle a été interrompue pendant la phase de téléchargement, ce qui est sans risque puisque rien n'était encore installé, et seuls les paquets nécessaires au TP ont été installés. La mise à jour complète a été faite plus tard, sur le Wi-Fi.

<p align="center"><img src="images/figure-02.png" alt="Figure 2" width="700"></p>

<p align="center"><em>Figure 2 : Mise à jour complète interrompue pendant le téléchargement</em></p>

### 2. Installation de TigerVNC et de XFCE

Le serveur TigerVNC a été installé en version 1.13.1. Les lignes `update-alternatives` montrent que les commandes `vncserver`, `vncpasswd` et `Xvnc` pointent désormais vers TigerVNC.

```bash
sudo apt install tigervnc-standalone-server -y
```

<p align="center"><img src="images/figure-03.png" alt="Figure 3" width="700"></p>

<p align="center"><em>Figure 3 : Installation de TigerVNC 1.13.1</em></p>

Le bureau GNOME d'Ubuntu ne fonctionne pas correctement dans une session VNC. On installe donc l'environnement de bureau léger XFCE. Pour limiter la consommation de données mobiles, une version minimale a d'abord été installée avec l'option `--no-install-recommends` : elle comprend le gestionnaire de fenêtres xfwm4, le panneau, le bureau xfdesktop, le gestionnaire de fichiers Thunar et le gestionnaire de session.

```bash
sudo apt install xfce4 --no-install-recommends -y
```

<p align="center"><img src="images/figure-04.png" alt="Figure 4" width="700"></p>

<p align="center"><em>Figure 4 : Installation de XFCE 4.18 en version minimale</em></p>

### 3. Initialisation du serveur VNC

La commande `vncserver :1` du sujet a échoué : l'affichage :1 était déjà occupé.

```bash
vncserver :1
```

<p align="center"><img src="images/figure-05.png" alt="Figure 5" width="700"></p>

<p align="center"><em>Figure 5 : L'affichage :1 est déjà utilisé</em></p>

La session graphique d'Ubuntu utilise l'affichage :0. Le dossier `/tmp/.X11-unix/`, qui contient un fichier par affichage X en cours d'utilisation, montre que :0, :1, :1024 et :1025 sont occupés par le système (session graphique et écran de connexion GDM). La commande `vncserver -list` confirme qu'aucune ancienne session VNC n'est en cause. L'affichage :2 étant libre, il a été utilisé pour tout le TP, avec le port 5902 au lieu du 5901 du sujet.

```bash
echo $DISPLAY
ls /tmp/.X11-unix/
vncserver -list
```

<p align="center"><img src="images/figure-06.png" alt="Figure 6" width="700"></p>

<p align="center"><em>Figure 6 : Affichages X déjà utilisés par le système</em></p>

Au premier lancement, `vncserver :2` demande de définir le mot de passe VNC. Aucun mot de passe en lecture seule n'a été défini : un tel mot de passe permettrait de voir l'écran sans pouvoir le contrôler.

```bash
vncserver :2
```

<p align="center"><img src="images/figure-07.png" alt="Figure 7" width="700"></p>

<p align="center"><em>Figure 7 : Définition du mot de passe VNC</em></p>

Le serveur a démarré, mais la session s'est arrêtée aussitôt. En l'absence de fichier `~/.vnc/xstartup`, TigerVNC a lancé la session par défaut du système (GNOME), qui ne fonctionne pas dans VNC. Le message « cleanly exited too early » le confirme. Les avertissements `Could not resolve keysym` concernent des touches de clavier inconnues et sont sans conséquence. C'est précisément la raison des étapes 5 et 6 du sujet.

<p align="center"><img src="images/figure-08.png" alt="Figure 8" width="700"></p>

<p align="center"><em>Figure 8 : Arrêt de la session faute de fichier xstartup</em></p>

Le dossier `~/.vnc` contient le fichier `passwd`, lisible par sa seule propriétaire. Ce fichier ne fait que 8 octets, car l'authentification VNC classique ne prend en compte que les 8 premiers caractères du mot de passe. C'est une faiblesse de sécurité connue du protocole.

```bash
ls -la ~/.vnc
vncserver -list
```

<p align="center"><img src="images/figure-09.png" alt="Figure 9" width="700"></p>

<p align="center"><em>Figure 9 : Fichier du mot de passe VNC et absence de session active</em></p>

### 4. Configuration du fichier xstartup

Le fichier `~/.vnc/xstartup` a d'abord été écrit d'après le sujet, en remplaçant toutefois `startxfce4 &` par `exec startxfce4`. Avec le `&`, le script se termine immédiatement, et TigerVNC 1.13 arrête le serveur dès que ce script se termine. Avec `exec`, XFCE remplace le script et reste actif pendant toute la session. Les lignes `unset` évitent que XFCE se rattache à la session GNOME ouverte dans la VM. Le fichier `~/.Xresources`, lu par `xrdb`, a été créé vide, et le script a été rendu exécutable.

```bash
nano ~/.vnc/xstartup
touch ~/.Xresources
chmod +x ~/.vnc/xstartup
```

<p align="center"><img src="images/figure-10.png" alt="Figure 10" width="700"></p>

<p align="center"><em>Figure 10 : Fichier xstartup rendu exécutable</em></p>

Au relancement, xfdesktop, le programme qui affiche le bureau XFCE, plantait en boucle. Le gestionnaire de session le relançait à chaque fois, et l'outil de signalement d'erreurs d'Ubuntu (Apport) ouvrait une fenêtre à chaque plantage, au point de bloquer l'écran de la VM.

<p align="center"><img src="images/figure-11.png" alt="Figure 11" width="700"></p>

<p align="center"><em>Figure 11 : Signalement du plantage de xfdesktop</em></p>

<p align="center"><img src="images/figure-12.png" alt="Figure 12" width="700"></p>

<p align="center"><em>Figure 12 : Fenêtres de signalement répétées bloquant l'écran</em></p>

La main a été reprise à distance, en SSH depuis Windows : la session VNC a été arrêtée, ce qui a stoppé la boucle, et Apport a été désactivé. Cette situation illustre l'intérêt de SSH pour dépanner une machine dont l'interface graphique est bloquée.

```bash
ssh sokhna@192.168.1.22
vncserver -kill :2
sudo systemctl disable --now apport
sudo sed -i 's/enabled=1/enabled=0/' /etc/default/apport
```

<p align="center"><img src="images/figure-13.png" alt="Figure 13" width="700"></p>

<p align="center"><em>Figure 13 : Dépannage de la VM à distance par SSH</em></p>

Une nouvelle tentative a permis de lire les causes exactes dans le journal de la session. D'une part, `dbus-launch` était introuvable : XFCE a besoin de D-Bus pour faire communiquer ses composants, et le paquet `dbus-x11` n'avait pas été installé avec la version minimale. D'autre part, le gestionnaire de fenêtres xfwm4 essayait de s'afficher sur l'écran Wayland de la session GNOME (`cannot open display: wayland-0`) au lieu de l'écran VNC. L'avertissement sur `.Xauthority` vient de la session SSH et n'a pas d'effet.

<p align="center"><img src="images/figure-14.png" alt="Figure 14" width="700"></p>

<p align="center"><em>Figure 14 : Causes de l'échec : dbus-launch absent et affichage Wayland</em></p>

Le même échec s'est produit avec l'option `-localhost no`. On remarque toutefois qu'avec cette option, le serveur propose deux types de sécurité, VncAuth et TLSVnc, ce dernier ajoutant un chiffrement TLS.

### 5. Mise à jour complète et correction

Une fois sur le Wi-Fi, la mise à jour complète du système a été réalisée, puis XFCE a été installé en version complète avec le paquet `dbus-x11`.

```bash
sudo apt update && sudo apt upgrade -y
sudo apt install xfce4 xfce4-goodies dbus-x11 -y
```

<p align="center"><img src="images/figure-15.png" alt="Figure 15" width="700"></p>

<p align="center"><em>Figure 15 : Fin de la mise à jour complète, avec un nouveau noyau Linux</em></p>

<p align="center"><img src="images/figure-16.png" alt="Figure 16" width="700"></p>

<p align="center"><em>Figure 16 : Installation de XFCE complet et de dbus-x11</em></p>

La mise à jour ayant installé un nouveau noyau (7.0.0-44), la VM a été redémarrée. Après le redémarrage, l'affichage local est resté bloqué sur le logo Ubuntu : l'écran de connexion graphique ne démarre pas avec ce noyau dans VirtualBox. Le système fonctionnait pourtant normalement, puisque la connexion SSH a réussi, et `uname -r` confirme le nouveau noyau. Ce blocage ne gêne pas le TP, car le serveur VNC crée son propre écran virtuel, indépendant de l'affichage local de la VM : la situation correspond même à celle d'un serveur sans interface graphique, administré à distance.

```bash
sudo reboot
```

<p align="center"><img src="images/figure-17.png" alt="Figure 17" width="700"></p>

<p align="center"><em>Figure 17 : Affichage local de la VM bloqué au démarrage</em></p>

<p align="center"><img src="images/figure-18.png" alt="Figure 18" width="700"></p>

<p align="center"><em>Figure 18 : Le système est accessible en SSH avec le nouveau noyau</em></p>

Le fichier `xstartup` a ensuite été complété. Les lignes `unset WAYLAND_DISPLAY`, `XDG_SESSION_TYPE=x11` et `GDK_BACKEND=x11` obligent XFCE à s'afficher sur l'écran X du serveur VNC. La commande `dbus-launch --exit-with-session` démarre une instance de D-Bus propre à la session VNC, qui s'arrête avec elle.

<p align="center"><img src="images/figure-19.png" alt="Figure 19" width="700"></p>

<p align="center"><em>Figure 19 : Version finale du fichier xstartup</em></p>

### 6. Relancement du serveur VNC

Le serveur a été relancé avec l'option `-localhost no`, nécessaire pour la connexion directe de la partie suivante. Cette fois, la session reste active. La commande `vncserver -list` affiche la session :2 sur le port 5902, et `ss` montre que le serveur Xtigervnc écoute sur toutes les interfaces (0.0.0.0 et ::).

```bash
vncserver :2 -localhost no
vncserver -list
ss -tlnp | grep 590
```

<p align="center"><img src="images/figure-20.png" alt="Figure 20" width="700"></p>

<p align="center"><em>Figure 20 : Démarrage réussi du serveur VNC</em></p>

<p align="center"><img src="images/figure-21.png" alt="Figure 21" width="700"></p>

<p align="center"><em>Figure 21 : Session VNC :2 active sur le port 5902</em></p>

<p align="center"><img src="images/figure-22.png" alt="Figure 22" width="700"></p>

<p align="center"><em>Figure 22 : Le serveur VNC écoute sur toutes les interfaces</em></p>

## III. TP VNC : connexion depuis le client Windows

### 1. Vérifications réseau

Le pare-feu ufw de la VM est inactif, donc aucune règle ne bloque le port 5902. Depuis Windows, `Test-NetConnection` confirme que ce port est joignable.

```bash
sudo ufw status
Test-NetConnection 192.168.1.22 -Port 5902
```

<p align="center"><img src="images/figure-23.png" alt="Figure 23" width="700"></p>

<p align="center"><em>Figure 23 : Pare-feu de la VM inactif</em></p>

<p align="center"><img src="images/figure-24.png" alt="Figure 24" width="700"></p>

<p align="center"><em>Figure 24 : Le port 5902 de la VM est joignable depuis Windows</em></p>

### 2. Installation du client TigerVNC

Le client TigerVNC Viewer 1.16.0 a été téléchargé depuis la page officielle du projet, puis installé sur Windows. L'entrée « Listening TigerVNC » correspond à un mode particulier où le client attend que le serveur se connecte à lui ; elle n'est pas utilisée ici.

<p align="center"><img src="images/figure-25.png" alt="Figure 25" width="700"></p>

<p align="center"><em>Figure 25 : Lancement du client TigerVNC</em></p>

### 3. Connexion et tests

La connexion a été établie sur `192.168.1.22:2`, puis le mot de passe VNC a été saisi. Le bureau XFCE de la VM s'affiche. Ce bureau est une session indépendante, créée par le serveur VNC, et non l'écran local de la VM.

<p align="center"><img src="images/figure-26.png" alt="Figure 26" width="700"></p>

<p align="center"><em>Figure 26 : Bureau XFCE de la VM affiché dans TigerVNC Viewer</em></p>

Des tests d'interaction ont été réalisés : ouverture du dossier `~/SRA/TP_VNC` dans le gestionnaire de fichiers, ouverture du gestionnaire de paramètres, puis ouverture d'un terminal. Dans ce terminal, `echo $DISPLAY` affiche :2.0, ce qui prouve que l'on travaille bien dans la session VNC, distincte de l'affichage :0 de la VM.

<p align="center"><img src="images/figure-27.png" alt="Figure 27" width="700"></p>

<p align="center"><em>Figure 27 : Ouverture du dossier de travail dans Thunar</em></p>

<p align="center"><img src="images/figure-28.png" alt="Figure 28" width="700"></p>

<p align="center"><em>Figure 28 : Ouverture du gestionnaire de paramètres</em></p>

<p align="center"><img src="images/figure-29.png" alt="Figure 29" width="700"></p>

<p align="center"><em>Figure 29 : Terminal dans la session VNC</em></p>

## IV. TP VNC : sécurisation par un tunnel SSH

### 1. Fermeture du port VNC au réseau

Dans la connexion directe, le trafic VNC circule en clair sur le réseau. Pour imposer le passage par SSH, le serveur a été relancé sans l'option `-localhost no`. Il écoute alors uniquement sur 127.0.0.1 et ::1, et ne propose plus que l'authentification VncAuth. Depuis Windows, le port 5902 n'est plus joignable, alors que la VM répond toujours au ping.

```bash
vncserver -kill :2
vncserver :2
ss -tlnp | grep 590
```

<p align="center"><img src="images/figure-30.png" alt="Figure 30" width="700"></p>

<p align="center"><em>Figure 30 : Serveur VNC limité aux connexions locales</em></p>

<p align="center"><img src="images/figure-31.png" alt="Figure 31" width="700"></p>

<p align="center"><em>Figure 31 : Le port 5902 n'est plus accessible depuis le réseau</em></p>

### 2. Connexion à travers le tunnel

Le tunnel a été ouvert depuis Windows. Il relie le port 5902 de Windows au port 5902 local de la VM, à travers la connexion SSH chiffrée.

```bash
ssh -L 5902:localhost:5902 sokhna@192.168.1.22
```

<p align="center"><img src="images/figure-32.png" alt="Figure 32" width="700"></p>

<p align="center"><em>Figure 32 : Ouverture du tunnel SSH</em></p>

Dans TigerVNC Viewer, la connexion a été faite sur `localhost:2`, c'est-à-dire sur le port 5902 de Windows. Le bureau XFCE de la VM s'affiche : le flux VNC passe à l'intérieur de la connexion SSH.

<p align="center"><img src="images/figure-33.png" alt="Figure 33" width="700"></p>

<p align="center"><em>Figure 33 : Connexion du client VNC à localhost:2</em></p>

<p align="center"><img src="images/figure-34.png" alt="Figure 34" width="700"></p>

<p align="center"><em>Figure 34 : Bureau de la VM obtenu à travers le tunnel</em></p>

### 3. Vérification du chiffrement

Dans la VM, `ss` montre que le serveur Xtigervnc est connecté à un port local qui appartient au processus sshd. Le serveur VNC ne communique donc qu'avec sshd, en local.

```bash
sudo ss -tnp | grep 5902
```

<p align="center"><img src="images/figure-35.png" alt="Figure 35" width="700"></p>

<p align="center"><em>Figure 35 : Connexion locale entre sshd et le serveur VNC</em></p>

Les journaux SSH indiquent que la connexion a été acceptée pour sokhna depuis 192.168.1.19, port 56208. L'authentification s'est faite par clé publique, grâce à une clé du client Windows déjà présente dans `authorized_keys`.

```bash
sudo journalctl -u ssh --since "30 min ago" | tail -n 10
```

<p align="center"><img src="images/figure-36.png" alt="Figure 36" width="700"></p>

<p align="center"><em>Figure 36 : Journaux SSH de la connexion du tunnel</em></p>

Côté Windows, `netstat` montre que le port 5902 local est ouvert par le processus du client SSH, et que le client VNC s'y connecte localement. Les seules connexions entre Windows et la VM passent par le port 22, dont celle du port 56208 vue dans les journaux. Aucun trafic VNC en clair ne circule sur le réseau.

```bash
netstat -ano | findstr 5902
netstat -an | findstr 192.168.1.22
```

<p align="center"><img src="images/figure-37.png" alt="Figure 37" width="700"></p>

<p align="center"><em>Figure 37 : Connexions côté Windows : seul le port 22 est utilisé vers la VM</em></p>

## V. TP noVNC : installation

### 1. Installation de noVNC

Git a été installé, puis le dépôt noVNC a été cloné dans `/opt/noVNC`. Le dossier contient notamment la page `vnc.html` et le script `utils/novnc_proxy`.

```bash
sudo apt install git -y
cd /opt
sudo git clone https://github.com/novnc/noVNC.git
cd /opt/noVNC
ls
```

<p align="center"><img src="images/figure-38.png" alt="Figure 38" width="700"></p>

<p align="center"><em>Figure 38 : Clonage de noVNC dans /opt</em></p>

### 2. Installation de Websockify

La commande `pip3` n'étant pas présente, le paquet `python3-pip` a été installé comme le prévoit le sujet. L'installation de Websockify avec pip a ensuite été refusée avec l'erreur `externally-managed-environment`. Depuis Ubuntu 23.04, la règle PEP 668 interdit d'installer des paquets Python dans l'environnement du système avec pip, pour éviter les conflits avec les paquets gérés par apt. Le message propose d'utiliser apt, un environnement virtuel ou pipx.

```bash
sudo pip3 install websockify
sudo apt install python3-pip -y
sudo pip3 install websockify
```

<p align="center"><img src="images/figure-39.png" alt="Figure 39" width="700"></p>

<p align="center"><em>Figure 39 : Installation de python3-pip</em></p>

<p align="center"><img src="images/figure-40.png" alt="Figure 40" width="700"></p>

<p align="center"><em>Figure 40 : Refus de pip : environnement géré par le système</em></p>

Websockify a donc été installé depuis les dépôts Ubuntu, en version 0.10.0. Le serveur VNC configuré dans le TP précédent, avec son fichier `xstartup`, est réutilisé tel quel : les étapes 2.1 à 2.3 du sujet sont déjà faites.

```bash
sudo apt install websockify -y
websockify --help | head -n 3
vncserver -list
```

<p align="center"><img src="images/figure-41.png" alt="Figure 41" width="700"></p>

<p align="center"><em>Figure 41 : Installation de Websockify avec apt</em></p>

## VI. TP noVNC : accès depuis le navigateur

### 1. Lancement de noVNC

noVNC a été lancé en indiquant le serveur VNC `localhost:5902`. Le journal montre que le script utilise le Websockify installé, qu'il sert les fichiers de `/opt/noVNC` et qu'il relaie les connexions du port 6080 vers le port 5902. Faute de certificat (`self.pem`), il fonctionne sans SSL/TLS. Les dernières lignes montrent la connexion du client 192.168.1.19 par une WebSocket non chiffrée (`ws://`).

```bash
./utils/novnc_proxy --vnc localhost:5902
```

<p align="center"><img src="images/figure-42.png" alt="Figure 42" width="700"></p>

<p align="center"><em>Figure 42 : Journal de noVNC lors d'une connexion</em></p>

### 2. Connexion depuis le navigateur

Depuis Windows, la page `http://192.168.1.22:6080/vnc.html` s'ouvre dans le navigateur. Le bandeau rouge et la mention « Non sécurisé » signalent que la page et le flux VNC circulent en HTTP, donc en clair. Après saisie du mot de passe VNC, le bureau XFCE s'affiche dans le navigateur, sans aucun client installé.

<p align="center"><img src="images/figure-43.png" alt="Figure 43" width="700"></p>

<p align="center"><em>Figure 43 : Page d'accueil de noVNC, servie sans HTTPS</em></p>

<p align="center"><img src="images/figure-44.png" alt="Figure 44" width="700"></p>

<p align="center"><em>Figure 44 : Demande du mot de passe VNC</em></p>

<p align="center"><img src="images/figure-45.png" alt="Figure 45" width="700"></p>

<p align="center"><em>Figure 45 : Bureau XFCE affiché dans le navigateur</em></p>

<p align="center"><img src="images/figure-46.png" alt="Figure 46" width="700"></p>

<p align="center"><em>Figure 46 : Terminal ouvert dans la session noVNC</em></p>

### 3. Sécurisation avec un tunnel SSH

noVNC a été relancé pour n'écouter que sur l'interface locale de la VM. `ss` confirme que Websockify écoute sur 127.0.0.1:6080. L'adresse `http://192.168.1.22:6080/vnc.html` n'est plus accessible depuis Windows (ERR_CONNECTION_REFUSED). Lors d'un premier essai, la page s'affichait encore à cause de la mémoire cache du navigateur ; un rechargement forcé a confirmé le refus de connexion.

```bash
./utils/novnc_proxy --vnc localhost:5902 --listen localhost:6080
ss -tlnp | grep 6080
```

<p align="center"><img src="images/figure-47.png" alt="Figure 47" width="700"></p>

<p align="center"><em>Figure 47 : noVNC limité à l'interface locale</em></p>

<p align="center"><img src="images/figure-48.png" alt="Figure 48" width="700"></p>

<p align="center"><em>Figure 48 : Websockify écoute sur 127.0.0.1:6080</em></p>

<p align="center"><img src="images/figure-49.png" alt="Figure 49" width="700"></p>

<p align="center"><em>Figure 49 : L'accès direct depuis le réseau est refusé</em></p>

Le tunnel SSH relie le port 6080 de Windows au port 6080 local de la VM. La page `http://localhost:6080/vnc.html` s'affiche alors sans bandeau d'avertissement : le navigateur considère `localhost` comme une origine sûre, et le trafic est en réalité chiffré par SSH.

```bash
ssh -L 6080:localhost:6080 sokhna@192.168.1.22
```

<p align="center"><img src="images/figure-50.png" alt="Figure 50" width="700"></p>

<p align="center"><em>Figure 50 : Ouverture du tunnel SSH pour noVNC</em></p>

<p align="center"><img src="images/figure-51.png" alt="Figure 51" width="700"></p>

<p align="center"><em>Figure 51 : Page noVNC chargée à travers le tunnel</em></p>

Après connexion, le bureau affiche le terminal laissé ouvert lors de la connexion précédente. La session VNC vit sur le serveur, indépendamment du client : la fermeture du navigateur ou du client VNC ne ferme que la fenêtre de visualisation. Le navigateur propose aussi le partage du presse-papiers, possible seulement avec une origine sûre comme `localhost`.

<p align="center"><img src="images/figure-52.png" alt="Figure 52" width="700"></p>

<p align="center"><em>Figure 52 : Session retrouvée à travers le tunnel, avec la demande d'accès au presse-papiers</em></p>

## VII. Stabilité au redémarrage

### 1. Constat

Après un redémarrage de la VM, aucune session VNC n'existe et les ports 5902 et 6080 sont fermés : les services lancés à la main ne démarrent pas automatiquement.

```bash
sudo reboot
vncserver -list
ss -tlnp | grep -E '5902|6080'
```

<p align="center"><img src="images/figure-53.png" alt="Figure 53" width="700"></p>

<p align="center"><em>Figure 53 : Aucun service VNC ou noVNC après le redémarrage</em></p>

### 2. Création des services systemd

Ubuntu fournit un modèle de service, `tigervncserver@.service`, qui lit le fichier `/etc/tigervnc/vncserver.users` pour savoir quel utilisateur possède chaque affichage. L'affichage :2 y a été attribué à sokhna, puis le service a été activé et démarré. Sans option particulière, le serveur garde le comportement par défaut et n'écoute qu'en local.

```bash
ls /usr/lib/systemd/system/ | grep -i vnc
echo ":2=sokhna" | sudo tee -a /etc/tigervnc/vncserver.users
sudo systemctl enable --now tigervncserver@:2.service
```

<p align="center"><img src="images/figure-54.png" alt="Figure 54" width="700"></p>

<p align="center"><em>Figure 54 : Modèle de service fourni par TigerVNC</em></p>

<p align="center"><img src="images/figure-55.png" alt="Figure 55" width="700"></p>

<p align="center"><em>Figure 55 : Attribution de l'affichage :2 à sokhna</em></p>

<p align="center"><img src="images/figure-56.png" alt="Figure 56" width="700"></p>

<p align="center"><em>Figure 56 : Service TigerVNC activé et démarré</em></p>

Pour noVNC, un service a été écrit dans `/etc/systemd/system/novnc.service`. Il démarre après le serveur VNC (`After`, `Wants`), tourne sous le compte sokhna et non en root, n'écoute qu'en local pour imposer le tunnel SSH, redémarre en cas d'échec et se lance automatiquement au démarrage (`WantedBy=multi-user.target`).

<p align="center"><img src="images/figure-57.png" alt="Figure 57" width="700"></p>

<p align="center"><em>Figure 57 : Fichier de service de noVNC</em></p>

```bash
sudo systemctl daemon-reload
sudo systemctl enable --now novnc.service
```

<p align="center"><img src="images/figure-58.png" alt="Figure 58" width="700"></p>

<p align="center"><em>Figure 58 : Service noVNC activé et démarré</em></p>

### 3. Vérification

Après un nouveau redémarrage, les deux services sont actifs sans aucune intervention, avec de nouveaux numéros de processus. Le serveur VNC écoute sur 127.0.0.1:5902 et Websockify sur 127.0.0.1:6080. L'accès par le tunnel SSH fonctionne directement. Le terminal ouvert auparavant n'apparaît plus : une session VNC survit à la déconnexion du client, mais pas au redémarrage du serveur.

```bash
systemctl is-active tigervncserver@:2 novnc
ss -tlnp | grep -E '5902|6080'
```

<p align="center"><img src="images/figure-59.png" alt="Figure 59" width="700"></p>

<p align="center"><em>Figure 59 : Services actifs et ports en écoute après le redémarrage</em></p>

<p align="center"><img src="images/figure-60.png" alt="Figure 60" width="700"></p>

<p align="center"><em>Figure 60 : Bureau XFCE accessible sans intervention après le redémarrage</em></p>

## VIII. Questions de réflexion

### 1. Utilité de Websockify dans l'architecture de noVNC

Un navigateur ne peut pas ouvrir une connexion TCP directe vers un serveur VNC : il ne communique qu'en HTTP et en WebSocket. Websockify joue le rôle de passerelle. Il reçoit les WebSockets envoyées par noVNC depuis le navigateur et les transforme en connexion TCP classique vers le serveur VNC, dans les deux sens. Il sert également les fichiers de noVNC (la page `vnc.html` et le code JavaScript), et c'est lui qui peut ajouter le chiffrement TLS si on lui fournit un certificat. Le journal du TP le montre : `Web root: /opt/noVNC`, `proxying from :6080 to localhost:5902`.

### 2. Différences entre noVNC et les clients VNC classiques

Un client classique, comme TigerVNC Viewer, est un programme installé sur le poste, qui communique directement avec le serveur en protocole RFB sur TCP, par le port 590x. noVNC est un client écrit en JavaScript qui s'exécute dans le navigateur, sans installation. Il ne parle pas directement au serveur VNC : il passe par Websockify, sur le port 6080, ce qui ajoute un composant côté serveur.

### 3. Avantages et inconvénients de noVNC par rapport à une application native

Les avantages de noVNC sont l'absence d'installation sur le poste client, la compatibilité avec tout appareil disposant d'un navigateur, y compris un poste sans droits d'administration ou une tablette, la facilité d'intégration dans une page web, et le fait de n'exposer qu'un port web, simple à protéger derrière HTTPS ou un tunnel.

Ses inconvénients sont la nécessité d'installer et de maintenir Websockify sur le serveur, des performances souvent un peu inférieures à celles d'un client natif, des fonctions limitées par le navigateur (le presse-papiers n'était disponible qu'avec `localhost`), et un trafic non chiffré par défaut (`ws://`) tant qu'aucun certificat ni tunnel n'est mis en place, comme l'indiquait le bandeau d'avertissement.

## Conclusion

Ces deux TP ont permis de mettre en place une prise de contrôle à distance d'un bureau Linux avec VNC, d'abord avec un client natif, puis depuis un simple navigateur avec noVNC. Dans les deux cas, l'accès direct faisait circuler le trafic en clair, et le tunnel SSH a permis de fermer les ports au réseau tout en gardant l'accès, avec une vérification concrète du chiffrement. Les services ont enfin été configurés avec systemd pour démarrer automatiquement, en n'écoutant qu'en local.

Le travail a aussi soulevé plusieurs problèmes réels, liés aux versions récentes des logiciels : affichage :1 déjà occupé, comportement de `xstartup` avec TigerVNC 1.13, dépendance à D-Bus et interférence avec Wayland, refus de pip imposé par la règle PEP 668, et blocage de l'affichage local après la mise à jour du noyau. Leur résolution, en grande partie à distance par SSH, fait partie intégrante de l'administration d'un service de prise de contrôle à distance.
