# TP 2 : Configuration et utilisation de RDP

**Bureau à distance Windows, client Remmina et serveur RDP de VirtualBox**

Université Cheikh Anta Diop de Dakar (UCAD), École Supérieure Polytechnique (ESP), Département Génie Informatique  
Licence 3 GLSI-C, année universitaire 2026-2027  
Module : Services Réseaux Avancés, Dr. Kéba GUEYE  
Réalisé par : Sokhna Mame Seye Mbacké MBOUP

Version Word du rapport : [Rapport_TP_RDP_Sokhna_MBOUP.docx](Rapport_TP_RDP_Sokhna_MBOUP.docx)

## Table des matières

- [Résumé](#résumé)
- [Introduction](#introduction)
- [I. Environnement de travail](#i-environnement-de-travail)
- [II. Activation du Bureau à distance sur le serveur Windows](#ii-activation-du-bureau-à-distance-sur-le-serveur-windows)
  - [1. Vérification de la version de Windows](#1-vérification-de-la-version-de-windows)
  - [2. Activation du Bureau à distance](#2-activation-du-bureau-à-distance)
  - [3. Configuration de l'accès des utilisateurs](#3-configuration-de-laccès-des-utilisateurs)
  - [4. Vérification du pare-feu](#4-vérification-du-pare-feu)
- [III. Connexion depuis un client Windows](#iii-connexion-depuis-un-client-windows)
  - [1. Vérification de la connectivité](#1-vérification-de-la-connectivité)
  - [2. Options de connexion](#2-options-de-connexion)
  - [3. Saisie des informations de connexion](#3-saisie-des-informations-de-connexion)
  - [4. Prise de contrôle à distance](#4-prise-de-contrôle-à-distance)
- [IV. Connexion depuis un client Linux](#iv-connexion-depuis-un-client-linux)
  - [1. Préparation du client](#1-préparation-du-client)
  - [2. Installation de Remmina](#2-installation-de-remmina)
  - [3. Configuration de la connexion](#3-configuration-de-la-connexion)
  - [4. Test de la connexion](#4-test-de-la-connexion)
- [V. Serveur RDP de VirtualBox](#v-serveur-rdp-de-virtualbox)
  - [1. Installation de l'Extension Pack](#1-installation-de-lextension-pack)
  - [2. Configuration de la machine virtuelle](#2-configuration-de-la-machine-virtuelle)
  - [3. Test de connexion](#3-test-de-connexion)
- [Conclusion](#conclusion)

## Résumé

Ce rapport présente la configuration et l'utilisation du protocole RDP. Un ordinateur sous Windows 11 Professionnel a été configuré comme serveur, avec l'authentification au niveau du réseau (NLA), un compte local dédié sans droits d'administration et une vérification du pare-feu. La connexion a été testée depuis un second ordinateur Windows avec mstsc, puis depuis une machine virtuelle Debian avec Remmina. Ces tests ont mis en évidence la limite d'une seule session à la fois sous Windows 11 Professionnel, le rôle du certificat auto-signé et l'importance de la négociation du protocole de sécurité. Enfin, le serveur RDP intégré à VirtualBox a été activé sur le port 5000, le port 3389 étant déjà utilisé par Windows, pour accéder à l'écran d'une machine virtuelle à travers l'adresse de l'hôte.

## Introduction

RDP (Remote Desktop Protocol) est le protocole de Microsoft qui permet d'utiliser un ordinateur à distance avec son interface graphique complète. Le client envoie les actions du clavier et de la souris, et le serveur lui renvoie l'image de l'écran. Le service écoute par défaut sur le port 3389, en TCP pour la connexion et en UDP pour améliorer la fluidité, et les échanges sont chiffrés.

Là où SSH donne accès à un terminal, RDP donne accès à un bureau complet : applications, fichiers et paramètres du système. Il est très utilisé pour l'administration de serveurs Windows et l'assistance à distance.

L'objectif de ce TP est de configurer un ordinateur Windows comme serveur RDP, de s'y connecter depuis un client Windows puis depuis un client Linux, et enfin d'utiliser le serveur RDP intégré à VirtualBox pour accéder à l'écran d'une machine virtuelle.

## I. Environnement de travail

Le TP a été réalisé avec les machines suivantes :

- serveur RDP : ordinateur portable sous Windows 11 Professionnel, nommé `SOKHNA-PC`, d'adresse 192.168.1.8 ;
- client Windows : un deuxième ordinateur sous Windows, d'adresse 192.168.1.7, connecté au même réseau Wi-Fi ;
- client Linux : machine virtuelle Debian 12 (`debian-Sokhna`) installée sur le deuxième ordinateur, en mode pont, d'adresse 192.168.1.10.
La partie 4 a été réalisée un autre jour, depuis l'école, avec un partage de connexion du téléphone. L'ordinateur avait alors l'adresse 10.179.92.193, attribuée par le téléphone. Ce changement d'adresse est normal, puisque les adresses sont distribuées automatiquement par DHCP.

## II. Activation du Bureau à distance sur le serveur Windows

### 1. Vérification de la version de Windows

Seules les éditions Professionnel, Entreprise et Éducation de Windows peuvent servir de serveur RDP. L'édition Famille ne peut être que cliente. La commande `systeminfo` confirme que l'ordinateur fonctionne sous Windows 11 Professionnel.

```bash
systeminfo | findstr /B /C:"Nom du système d'exploitation"
```

<p align="center"><img src="images/figure-01.png" alt="Figure 1" width="700"></p>

<p align="center"><em>Figure 1 : Édition de Windows du serveur : Windows 11 Professionnel</em></p>

### 2. Activation du Bureau à distance

Le Bureau à distance a été activé dans Paramètres > Système > Bureau à distance. La page indique le port utilisé (3389) et le nom de l'ordinateur (SOKHNA-PC), qui peut servir à la connexion à la place de l'adresse IP.

L'option « Exiger que les appareils utilisent l'authentification au niveau du réseau » (NLA) est cochée. Avec le NLA, l'utilisateur doit s'authentifier avant que le serveur n'ouvre une session graphique. Un attaquant ne peut donc pas consommer les ressources du serveur ni voir l'écran de connexion sans identifiants valides.

<p align="center"><img src="images/figure-02.png" alt="Figure 2" width="700"></p>

<p align="center"><em>Figure 2 : Bureau à distance activé, avec NLA, sur le port 3389</em></p>

L'adresse IP du serveur a été relevée avec `ipconfig` : 192.168.1.8, sur la carte Wi-Fi.

<p align="center"><img src="images/figure-03.png" alt="Figure 3" width="700"></p>

<p align="center"><em>Figure 3 : Adresse IP du serveur RDP sur le réseau Wi-Fi</em></p>

### 3. Configuration de l'accès des utilisateurs

Par défaut, seuls les membres du groupe Administrateurs peuvent se connecter en RDP. Le compte principal de l'ordinateur est un compte Microsoft administrateur. Pour respecter le principe du moindre privilège, et ne pas exposer ce compte, un compte local dédié `rdpuser` a été créé. La commande `net user rdpuser` montre que ce compte appartient seulement au groupe Utilisateurs.

```bash
net user rdpuser Passer123 /add
net user rdpuser
```

<p align="center"><img src="images/figure-04.png" alt="Figure 4" width="700"></p>

<p align="center"><em>Figure 4 : Création du compte local rdpuser</em></p>

Le compte a ensuite été ajouté dans la fenêtre « Utilisateurs du Bureau à distance ». La fenêtre précise que le compte hppro a déjà un accès, car il est administrateur.

<p align="center"><img src="images/figure-05.png" alt="Figure 5" width="700"></p>

<p align="center"><em>Figure 5 : Ajout de rdpuser aux utilisateurs du Bureau à distance</em></p>

La commande `net localgroup` confirme que `rdpuser` est membre du groupe local « Utilisateurs du Bureau à distance ».

```bash
net localgroup "Utilisateurs du Bureau à distance"
```

<p align="center"><img src="images/figure-06.png" alt="Figure 6" width="700"></p>

<p align="center"><em>Figure 6 : Membres du groupe Utilisateurs du Bureau à distance</em></p>

### 4. Vérification du pare-feu

Dans la console du pare-feu Windows Defender (`wf.msc`), les règles de trafic entrant « Bureau à distance - Mode utilisateur » en TCP et en UDP sont activées.

<p align="center"><img src="images/figure-07.png" alt="Figure 7" width="700"></p>

<p align="center"><em>Figure 7 : Règles du pare-feu pour le Bureau à distance</em></p>

La vérification a été complétée en PowerShell. Les trois règles du groupe « Bureau à distance » sont activées pour tous les profils réseau (Any). Le Wi-Fi est en profil Public, mais les règles s'appliquent quand même. Enfin, `netstat` montre que le port 3389 est en écoute en TCP et en UDP, en IPv4 et en IPv6.

```bash
Get-NetFirewallRule -DisplayGroup "Bureau à distance" | Format-Table DisplayName, Enabled, Profile, Direction
Get-NetConnectionProfile
netstat -an | findstr 3389
```

<p align="center"><img src="images/figure-08.png" alt="Figure 8" width="700"></p>

<p align="center"><em>Figure 8 : Règles du pare-feu, profil réseau et port 3389 en écoute</em></p>

## III. Connexion depuis un client Windows

### 1. Vérification de la connectivité

Le client Windows a l'adresse 192.168.1.7, sur le même réseau que le serveur. La commande `Test-NetConnection` vérifie que le port 3389 du serveur est joignable : le résultat `TcpTestSucceeded : True` le confirme.

<p align="center"><img src="images/figure-09.png" alt="Figure 9" width="700"></p>

<p align="center"><em>Figure 9 : Adresse IP du client Windows</em></p>

```bash
Test-NetConnection 192.168.1.8 -Port 3389
```

<p align="center"><img src="images/figure-10.png" alt="Figure 10" width="700"></p>

<p align="center"><em>Figure 10 : Le port 3389 du serveur est joignable depuis le client</em></p>

### 2. Options de connexion

La Connexion Bureau à distance a été lancée avec la commande `mstsc`. Le bouton « Afficher les options » donne accès aux réglages de la connexion.

L'onglet Affichage permet de choisir la taille du bureau distant et la qualité des couleurs. Ici, la session est en plein écran, en qualité optimale (32 bits).

<p align="center"><img src="images/figure-11.png" alt="Figure 11" width="700"></p>

<p align="center"><em>Figure 11 : Onglet Affichage de la Connexion Bureau à distance</em></p>

L'onglet Ressources locales configure le son, les raccourcis clavier Windows et le partage de ressources. Les imprimantes et le presse-papiers sont partagés. Le bouton « Autres » permet aussi de partager les lecteurs du client, ce qui sert à transférer des fichiers vers la session distante.

<p align="center"><img src="images/figure-12.png" alt="Figure 12" width="700"></p>

<p align="center"><em>Figure 12 : Onglet Ressources locales</em></p>

<p align="center"><img src="images/figure-13.png" alt="Figure 13" width="700"></p>

<p align="center"><em>Figure 13 : Ressources supplémentaires, dont les lecteurs locaux</em></p>

L'onglet Expérience adapte les effets visuels à la qualité de la connexion. La détection automatique est sélectionnée, ainsi que la reconnexion automatique en cas de coupure.

<p align="center"><img src="images/figure-14.png" alt="Figure 14" width="700"></p>

<p align="center"><em>Figure 14 : Onglet Expérience</em></p>

### 3. Saisie des informations de connexion

L'adresse du serveur, 192.168.1.8, a été saisie dans le champ Ordinateur. À la connexion, les identifiants du compte autorisé ont été entrés sous la forme `SOKHNA-PC\rdpuser`, c'est-à-dire le nom de l'ordinateur suivi du nom du compte local.

<p align="center"><img src="images/figure-15.png" alt="Figure 15" width="700"></p>

<p align="center"><em>Figure 15 : Saisie des identifiants du compte rdpuser</em></p>

Un avertissement de certificat s'est ensuite affiché. Le serveur présente un certificat auto-signé au nom de SOKHNA-PC, qui n'est délivré par aucune autorité de certification reconnue. La connexion est bien chiffrée, mais le client ne peut pas vérifier l'identité du serveur. En entreprise, on installe un certificat signé par une autorité interne pour supprimer cet avertissement.

<p align="center"><img src="images/figure-16.png" alt="Figure 16" width="700"></p>

<p align="center"><em>Figure 16 : Avertissement sur le certificat auto-signé du serveur</em></p>

### 4. Prise de contrôle à distance

Pendant ces manipulations, la session du serveur était verrouillée ou déconnectée par la connexion RDP, et le client affichait la session distante en plein écran : il n'était donc pas possible de faire des captures d'écran sur ces machines. Les écrans de cette partie ont été photographiés avec un téléphone pour montrer chaque étape telle qu'elle s'est affichée.

Windows 11 Professionnel n'accepte qu'une seule session interactive à la fois. Comme le compte hppro était déjà connecté sur le serveur, la connexion de rdpuser a d'abord attendu la réponse de hppro, puis le client a été prévenu que l'autre utilisateur serait déconnecté.

<p align="center"><img src="images/figure-17.jpg" alt="Figure 17" width="700"></p>

<p align="center"><em>Figure 17 : Le client attend la réponse de l'utilisateur connecté sur le serveur</em></p>

<p align="center"><img src="images/figure-18.jpg" alt="Figure 18" width="700"></p>

<p align="center"><em>Figure 18 : Avertissement : l'utilisateur connecté sera déconnecté</em></p>

Sur le serveur, une fenêtre a demandé à hppro d'autoriser la connexion de rdpuser. Sans réponse, la session locale est déconnectée au bout de 30 secondes.

<p align="center"><img src="images/figure-19.jpg" alt="Figure 19" width="700"></p>

<p align="center"><em>Figure 19 : Demande d'autorisation affichée sur le serveur</em></p>

Comme c'était la première connexion de rdpuser, Windows a créé son profil et affiché les paramètres de confidentialité. Le bureau du serveur s'est ensuite affiché sur le client, dans la fenêtre dont la barre indique 192.168.1.8. Le menu Démarrer montre que la session est celle de rdpuser. Les applications, les fichiers et les paramètres du serveur sont utilisables comme sur place.

<p align="center"><img src="images/figure-20.jpg" alt="Figure 20" width="700"></p>

<p align="center"><em>Figure 20 : Première ouverture de session de rdpuser</em></p>

<p align="center"><img src="images/figure-21.jpg" alt="Figure 21" width="700"></p>

<p align="center"><em>Figure 21 : Bureau du serveur affiché sur le client, session rdpuser</em></p>

Quand l'utilisateur hppro s'est reconnecté directement sur le serveur, le même avertissement est apparu dans l'autre sens, et le client a été déconnecté. Pour accepter plusieurs sessions simultanées, il faudrait Windows Server avec les services Bureau à distance (RDS) et les licences correspondantes.

<p align="center"><img src="images/figure-22.jpg" alt="Figure 22" width="700"></p>

<p align="center"><em>Figure 22 : Reconnexion locale de hppro sur le serveur</em></p>

<p align="center"><img src="images/figure-23.jpg" alt="Figure 23" width="700"></p>

<p align="center"><em>Figure 23 : Le client est déconnecté par la reconnexion locale</em></p>

## IV. Connexion depuis un client Linux

### 1. Préparation du client

Le client Linux est une machine virtuelle Debian 12, exécutée dans VirtualBox sur le deuxième ordinateur. Sa carte réseau est en mode « Accès par pont » sur la carte Wi-Fi, pour que la VM soit directement sur le réseau local.

<p align="center"><img src="images/figure-24.png" alt="Figure 24" width="700"></p>

<p align="center"><em>Figure 24 : Carte réseau de la VM Debian en accès par pont</em></p>

La VM a obtenu l'adresse 192.168.1.10. La commande `nc` montre que le port 3389 du serveur est ouvert et identifie le service `ms-wbt-server`, le nom officiel du port RDP.

```bash
ip a
nc -zv 192.168.1.8 3389
```

<p align="center"><img src="images/figure-25.png" alt="Figure 25" width="700"></p>

<p align="center"><em>Figure 25 : Adresse IP du client Linux</em></p>

<p align="center"><img src="images/figure-26.png" alt="Figure 26" width="700"></p>

<p align="center"><em>Figure 26 : Le port 3389 du serveur est ouvert depuis le client Linux</em></p>

### 2. Installation de Remmina

Remmina est un client de bureau à distance pour Linux. Il gère RDP grâce au greffon `remmina-plugin-rdp`, basé sur FreeRDP. La version installée est la 1.4.29.

```bash
sudo apt update
sudo apt install remmina remmina-plugin-rdp -y
remmina --version
```

<p align="center"><img src="images/figure-27.png" alt="Figure 27" width="700"></p>

<p align="center"><em>Figure 27 : Version de Remmina installée</em></p>

### 3. Configuration de la connexion

Un nouveau profil a été créé depuis la fenêtre principale de Remmina, avec le protocole RDP, le serveur 192.168.1.8, l'utilisateur rdpuser et le domaine SOKHNA-PC. Le profil enregistré apparaît ensuite dans la liste des connexions.

<p align="center"><img src="images/figure-28.png" alt="Figure 28" width="700"></p>

<p align="center"><em>Figure 28 : Profil de connexion RDP vers SOKHNA-PC</em></p>

<p align="center"><img src="images/figure-29.png" alt="Figure 29" width="700"></p>

<p align="center"><em>Figure 29 : Profil enregistré dans Remmina</em></p>

Remmina affiche les détails du certificat du serveur. Le sujet et l'émetteur sont identiques (CN = SOKHNA-PC), ce qui confirme que le certificat est auto-signé. L'empreinte affichée permet de vérifier qu'on se connecte au bon serveur, sur le même principe que le fichier `known_hosts` de SSH.

<p align="center"><img src="images/figure-30.png" alt="Figure 30" width="700"></p>

<p align="center"><em>Figure 30 : Certificat du serveur présenté par Remmina</em></p>

### 4. Test de la connexion

Après acceptation du certificat, le même avertissement de session unique qu'avec le client Windows est apparu, puis le bureau du serveur s'est affiché dans Remmina.

<p align="center"><img src="images/figure-31.png" alt="Figure 31" width="700"></p>

<p align="center"><em>Figure 31 : Avertissement de session unique dans Remmina</em></p>

<p align="center"><img src="images/figure-32.png" alt="Figure 32" width="700"></p>

<p align="center"><em>Figure 32 : Bureau du serveur affiché dans Remmina</em></p>

Les options de la barre d'outils de Remmina ont été testées. Le redimensionnement adapte le bureau distant à la taille de la fenêtre, et le mode plein écran affiche la session sur tout l'écran. Le menu Démarrer confirme que la session est celle de rdpuser.

<p align="center"><img src="images/figure-33.png" alt="Figure 33" width="700"></p>

<p align="center"><em>Figure 33 : Bureau distant adapté à la fenêtre</em></p>

<p align="center"><img src="images/figure-34.png" alt="Figure 34" width="700"></p>

<p align="center"><em>Figure 34 : Session en plein écran</em></p>

<p align="center"><img src="images/figure-35.png" alt="Figure 35" width="700"></p>

<p align="center"><em>Figure 35 : Navigation dans la session rdpuser depuis Linux</em></p>

L'onglet Avancé du profil regroupe les réglages de qualité et de sécurité. La qualité était par défaut sur « Mauvaise (le plus rapide) », qui réduit les couleurs et les effets pour économiser la bande passante. Le mode de sortie audio étant désactivé, la session indiquait qu'aucun périphérique audio n'était installé. La qualité a été passée à « Bonne ».

<p align="center"><img src="images/figure-36.png" alt="Figure 36" width="700"></p>

<p align="center"><em>Figure 36 : Réglages avancés du profil Remmina</em></p>

<p align="center"><img src="images/figure-37.png" alt="Figure 37" width="700"></p>

<p align="center"><em>Figure 37 : Niveaux de qualité proposés par Remmina</em></p>

Après cette modification, la reconnexion a d'abord échoué. Remmina a signalé une connexion perdue, puis une erreur invitant à vérifier la négociation du protocole de sécurité, réglée sur « TLS ». Le serveur exige le NLA : le réglage a été passé sur « Automatique », pour que le client et le serveur négocient eux-mêmes le protocole de sécurité. La connexion a alors réussi, avec un rendu plus net. Le terminal en arrière-plan affiche les journaux de FreeRDP, où l'on retrouve l'échec de négociation et l'avertissement sur le certificat.

<p align="center"><img src="images/figure-38.png" alt="Figure 38" width="700"></p>

<p align="center"><em>Figure 38 : Connexion perdue après modification du profil</em></p>

<p align="center"><img src="images/figure-39.png" alt="Figure 39" width="700"></p>

<p align="center"><em>Figure 39 : Erreur de négociation du protocole de sécurité</em></p>

<p align="center"><img src="images/figure-40.png" alt="Figure 40" width="700"></p>

<p align="center"><em>Figure 40 : Connexion rétablie en qualité Bonne, avec les journaux de FreeRDP</em></p>

## V. Serveur RDP de VirtualBox

### 1. Installation de l'Extension Pack

VirtualBox peut fournir lui-même un accès RDP à l'écran d'une machine virtuelle, grâce au serveur VRDE (VirtualBox Remote Desktop Extension). Cette fonction fait partie de l'Oracle VirtualBox Extension Pack, qui n'était pas installé. L'Extension Pack doit avoir exactement la même version que VirtualBox, ici la 7.2.4. La page de téléchargement proposant la version 7.2.22, le fichier a été récupéré dans le dossier officiel de la version 7.2.4. L'Extension Pack est distribué sous licence PUEL, gratuite pour un usage personnel ou éducatif.

<p align="center"><img src="images/figure-41.png" alt="Figure 41" width="700"></p>

<p align="center"><em>Figure 41 : Version de VirtualBox installée : 7.2.4</em></p>

<p align="center"><img src="images/figure-42.png" alt="Figure 42" width="700"></p>

<p align="center"><em>Figure 42 : Installation de l'Extension Pack 7.2.4, qui inclut VirtualBox RDP</em></p>

<p align="center"><img src="images/figure-43.png" alt="Figure 43" width="700"></p>

<p align="center"><em>Figure 43 : Extension Pack installé et actif</em></p>

### 2. Configuration de la machine virtuelle

Le serveur RDP a été activé dans la configuration de la VM Sokhna-Ubuntu, onglet Affichage > Bureau à distance. Le sujet utilise le port 3389, mais ce port est déjà occupé par le Bureau à distance de Windows activé en partie II. Le port 5000 a donc été choisi pour éviter le conflit. La méthode de sécurité est sur NEGOTIATE, et la méthode d'authentification sur « Aucune », l'équivalent du réglage « Null » du sujet.

Avec l'authentification « Aucune », toute personne qui peut joindre le port 5000 voit et contrôle la VM sans mot de passe. Ce réglage convient pour un TP, mais en production on choisirait la méthode « Externe », qui vérifie les identifiants de l'hôte.

<p align="center"><img src="images/figure-44.png" alt="Figure 44" width="700"></p>

<p align="center"><em>Figure 44 : Serveur RDP de la VM activé sur le port 5000</em></p>

Après le démarrage de la VM, `netstat` montre que le port 5000 est en écoute sur l'ordinateur hôte. C'est VirtualBox qui ouvre ce port, et non le système de la VM.

```bash
netstat -an | findstr 5000
```

<p align="center"><img src="images/figure-45.png" alt="Figure 45" width="700"></p>

<p align="center"><em>Figure 45 : Le port 5000 est en écoute sur l'hôte</em></p>

### 3. Test de connexion

Le test a été réalisé avec la Connexion Bureau à distance de Windows, sur l'adresse de la machine physique. Le port est joignable, puis la connexion a été ouverte sur `10.179.92.193:5000`. Le numéro de port est obligatoire : sans lui, le client utiliserait le port 3389 et se connecterait au Bureau à distance de Windows.

```bash
Test-NetConnection 10.179.92.193 -Port 5000
```

<p align="center"><img src="images/figure-46.png" alt="Figure 46" width="700"></p>

<p align="center"><em>Figure 46 : Le port 5000 répond sur l'adresse de la machine physique</em></p>

Après acceptation du certificat, l'écran de la VM s'est affiché directement, sans écran de connexion, puisque l'authentification est désactivée. Contrairement aux parties précédentes, la session Windows de l'hôte n'est pas déconnectée : le serveur VRDE est indépendant du Bureau à distance de Windows.

<p align="center"><img src="images/figure-47.png" alt="Figure 47" width="700"></p>

<p align="center"><em>Figure 47 : La fenêtre mstsc et la fenêtre VirtualBox affichent la même VM</em></p>

Les commandes tapées dans la fenêtre `mstsc` apparaissent en même temps dans la fenêtre VirtualBox : les deux affichent la même session. La commande `hostname` affiche sokhna-VirtualBox. La commande `ip a` montre que la VM a sa propre adresse, 10.179.92.183, alors que la connexion a été faite sur 10.179.92.193, l'adresse de l'hôte. Le serveur RDP est donc fourni par VirtualBox, au niveau de l'hôte, et non par Ubuntu, qui n'a aucun serveur RDP installé.

```bash
hostname
ip a
```

<p align="center"><img src="images/figure-48.png" alt="Figure 48" width="700"></p>

<p align="center"><em>Figure 48 : Contrôle de la VM à distance : hostname et ip a</em></p>

## Conclusion

Ce TP a permis de mettre en place et d'utiliser le protocole RDP dans plusieurs situations. Un ordinateur sous Windows 11 Professionnel a été configuré comme serveur, avec le NLA, un compte dédié sans droits d'administration et une vérification du pare-feu. La connexion a fonctionné depuis un client Windows avec mstsc, puis depuis un client Linux avec Remmina. Enfin, le serveur RDP de VirtualBox a donné accès à l'écran d'une machine virtuelle à travers l'adresse de l'hôte.

Le TP a aussi mis en évidence des limites et des points de sécurité concrets : une seule session à la fois sous Windows 11 Professionnel, des certificats auto-signés qui empêchent de vérifier l'identité du serveur, l'importance de la négociation du protocole de sécurité avec le NLA, le conflit de port entre deux serveurs RDP sur la même machine, et le risque d'un accès sans authentification à une VM.
