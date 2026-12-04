# TP 1 : Mise en place du protocole SSH

**Installation, authentification par clés et tunnels SSH**

Université Cheikh Anta Diop de Dakar (UCAD), École Supérieure Polytechnique (ESP), Département Génie Informatique  
Licence 3 GLSI-C, année universitaire 2026-2027  
Module : Services Réseaux Avancés, Dr. Kéba GUEYE  
Réalisé par : Sokhna Mame Seye Mbacké MBOUP

Version Word du rapport : [Rapport_TP_SSH_Sokhna_MBOUP.docx](Rapport_TP_SSH_Sokhna_MBOUP.docx)

## Table des matières

- [Résumé](#résumé)
- [Introduction](#introduction)
- [I. Environnement de travail](#i-environnement-de-travail)
  - [1. Machines utilisées](#1-machines-utilisées)
  - [2. Configuration du réseau de la machine virtuelle](#2-configuration-du-réseau-de-la-machine-virtuelle)
  - [3. Dossier de travail](#3-dossier-de-travail)
- [II. Installation du serveur SSH](#ii-installation-du-serveur-ssh)
  - [1. Installation et activation du service](#1-installation-et-activation-du-service)
  - [2. Vérification de l'ouverture du port 22](#2-vérification-de-louverture-du-port-22)
  - [3. Adresse IP du serveur](#3-adresse-ip-du-serveur)
- [III. Connexion SSH depuis un client Windows](#iii-connexion-ssh-depuis-un-client-windows)
  - [1. Vérification de la connectivité](#1-vérification-de-la-connectivité)
  - [2. Connexion par mot de passe](#2-connexion-par-mot-de-passe)
- [IV. Authentification par clés SSH](#iv-authentification-par-clés-ssh)
  - [1. Préparation du client Linux par clonage](#1-préparation-du-client-linux-par-clonage)
  - [2. Génération de la paire de clés sur le serveur](#2-génération-de-la-paire-de-clés-sur-le-serveur)
  - [3. Copie de la clé publique vers le client](#3-copie-de-la-clé-publique-vers-le-client)
  - [4. Test de connexion sans mot de passe](#4-test-de-connexion-sans-mot-de-passe)
- [V. Tunnel SSH en ligne de commande](#v-tunnel-ssh-en-ligne-de-commande)
  - [1. Principe](#1-principe)
  - [2. Préparation du serveur](#2-préparation-du-serveur)
  - [3. Tunnel vers le serveur web](#3-tunnel-vers-le-serveur-web)
  - [4. Tunnel vers la base de données](#4-tunnel-vers-la-base-de-données)
- [Conclusion](#conclusion)

## Résumé

Ce rapport présente la mise en place du protocole SSH entre une machine virtuelle Ubuntu et des clients Windows et Linux. Le serveur OpenSSH a d'abord été vérifié, puis utilisé depuis Windows avec une authentification par mot de passe. Une authentification par clés ED25519 a ensuite été mise en place vers un second Ubuntu obtenu par clonage, ce qui a demandé de régénérer son adresse MAC, son identifiant et ses clés d'hôte, et de supprimer une adresse IP en double. Enfin, deux tunnels SSH ont donné accès à un serveur web Apache et à une base MariaDB sans exposer leurs ports au réseau. Un conflit avec nginx, installé sur le port 80 lors d'un TP précédent, a conduit à viser le port 8080 pour le serveur web.

## Introduction

SSH (Secure Shell) est un protocole qui permet d'administrer une machine à distance à travers un canal chiffré. Il remplace des protocoles plus anciens comme Telnet ou rlogin, qui faisaient circuler les identifiants et les commandes en clair sur le réseau. SSH fonctionne selon un modèle client-serveur : le serveur (le démon `sshd`) écoute par défaut sur le port TCP 22, et le client s'y connecte pour ouvrir une session.

SSH assure trois fonctions de sécurité. La confidentialité, car toutes les données échangées sont chiffrées. L'authentification du serveur, grâce à sa clé d'hôte que le client mémorise lors de la première connexion. L'authentification de l'utilisateur, soit par mot de passe, soit par une paire de clés asymétriques. Au-delà du shell distant, SSH permet aussi de créer des tunnels, c'est-à-dire de faire passer d'autres protocoles (HTTP, MySQL, FTP…) à l'intérieur de la connexion chiffrée.

L'objectif de ce TP est de mettre en œuvre ces différentes fonctions : installer et vérifier un serveur SSH, s'y connecter par mot de passe, mettre en place une authentification par clés sans mot de passe, puis construire des tunnels SSH pour accéder de manière sécurisée à un serveur web et à une base de données qui ne sont pas exposés sur le réseau.

## I. Environnement de travail

### 1. Machines utilisées

Le TP a été réalisé sur un ordinateur portable sous Windows qui héberge des machines virtuelles VirtualBox. Trois machines interviennent :

- le serveur SSH : machine virtuelle Ubuntu 24.04.5 LTS nommée `sokhna-VirtualBox`, d'adresse 192.168.1.16 ;
- le client Windows : la machine hôte, d'adresse 192.168.1.7, utilisée pour la connexion par mot de passe et pour les tunnels ;
- le client Linux : machine virtuelle Ubuntu nommée `ubuntu-client`, d'adresse 192.168.1.15, obtenue par clonage du serveur et utilisée pour l'authentification par clés.
Les adresses diffèrent de celles du sujet (192.168.1.169 pour le serveur et 192.168.1.168 pour le client Linux), car elles sont attribuées par le routeur du réseau local. De même, l'utilisateur principal est `sokhna` au lieu de `bousso`. Le compte `mame` demandé par le sujet a été créé sur le serveur pour la partie tunnel.

### 2. Configuration du réseau de la machine virtuelle

Par défaut, VirtualBox place la machine virtuelle en mode NAT. Dans ce mode, la VM accède à Internet, mais la machine hôte ne peut pas la joindre directement par son adresse IP. Pour que les machines communiquent entre elles comme sur un vrai réseau local, la carte réseau de la VM a été configurée en mode « Accès par pont » sur la carte Wi-Fi de l'ordinateur. La VM obtient alors une adresse du même réseau que la machine hôte, distribuée par le serveur DHCP du routeur.

<p align="center"><img src="images/figure-01.png" alt="Figure 1" width="700"></p>

<p align="center"><em>Figure 1 : Carte réseau de la VM configurée en accès par pont sur la carte Wi-Fi</em></p>

### 3. Dossier de travail

Un dossier dédié au cours a été créé dans le répertoire personnel, à côté du dossier des autres cours, pour y ranger les fichiers et captures de ce TP.

```bash
mkdir -p SRA/TP_SSH
cd SRA/TP_SSH
```

## II. Installation du serveur SSH

### 1. Installation et activation du service

Le sujet demande d'installer le paquet `openssh-server`, puis d'activer et de démarrer le service :

```bash
sudo apt update
sudo apt install openssh-server
sudo systemctl enable ssh
sudo systemctl start ssh
```

Sur cette machine, le paquet était déjà installé depuis un travail antérieur. La commande `dpkg -l` le confirme : l'état `ii` signifie que le paquet est installé correctement, ici en version 9.6p1. La commande `systemctl status ssh` montre que le service est `enabled`, ce qui signifie qu'il démarre automatiquement avec le système, et `active (running)`, ce qui signifie qu'il est en cours d'exécution. Les dernières lignes du journal indiquent que le serveur écoute sur le port 22, en IPv4 (0.0.0.0) et en IPv6 (::).

```bash
dpkg -l | grep openssh-server
sudo systemctl status ssh
```

<p align="center"><img src="images/figure-02.png" alt="Figure 2" width="700"></p>

<p align="center"><em>Figure 2 : Paquet openssh-server installé et service ssh actif</em></p>

### 2. Vérification de l'ouverture du port 22

La commande `ss` affiche les sockets en écoute. Les options utilisées sont `-t` pour TCP, `-l` pour les ports en écoute, `-n` pour un affichage numérique et `-p` pour le processus associé. On constate que le processus `sshd` est en état LISTEN sur le port 22, pour toutes les adresses IPv4 (0.0.0.0) et IPv6 ([::]). Le serveur est donc prêt à recevoir des connexions.

```bash
sudo ss -tlnp | grep :22
```

<p align="center"><img src="images/figure-03.png" alt="Figure 3" width="700"></p>

<p align="center"><em>Figure 3 : Le démon sshd est en écoute sur le port 22</em></p>

### 3. Adresse IP du serveur

La commande `ip a` affiche la configuration de l'interface `enp0s3`. Deux adresses IPv4 y apparaissent. L'adresse 192.168.1.16, marquée `dynamic`, a été attribuée par le DHCP du routeur grâce au mode pont : c'est l'adresse retenue pour le serveur. L'adresse 192.168.50.254 est une adresse fixe héritée d'un ancien TP ; elle n'est pas utilisée ici.

<p align="center"><img src="images/figure-04.png" alt="Figure 4" width="700"></p>

<p align="center"><em>Figure 4 : Adresses IP de l'interface enp0s3 du serveur</em></p>

## III. Connexion SSH depuis un client Windows

### 1. Vérification de la connectivité

Avant de se connecter, on vérifie que le client Windows et le serveur sont sur le même réseau. La commande `ipconfig` montre que la carte Wi-Fi de Windows a l'adresse 192.168.1.7, avec le masque 255.255.255.0. Le client et le serveur appartiennent donc tous deux au réseau 192.168.1.0/24.

<p align="center"><img src="images/figure-05.png" alt="Figure 5" width="700"></p>

<p align="center"><em>Figure 5 : Configuration IP du client Windows</em></p>

Le test `ping` vers le serveur reçoit quatre réponses sur quatre, sans perte, avec un temps de réponse d'environ 1 ms. La liaison réseau entre les deux machines fonctionne.

<p align="center"><img src="images/figure-06.png" alt="Figure 6" width="700"></p>

<p align="center"><em>Figure 6 : Test de connectivité du client Windows vers le serveur</em></p>

### 2. Connexion par mot de passe

Windows 10 et 11 intègrent un client OpenSSH. La connexion se fait avec la commande `ssh utilisateur@adresse_ip` :

```bash
ssh sokhna@192.168.1.16
```

Lors de la première connexion, le client ne connaît pas encore le serveur. Il affiche l'empreinte de sa clé d'hôte (ici ED25519, `SHA256:WM8R0…`) et demande de la confirmer. Après la réponse `yes`, cette clé est enregistrée dans le fichier `known_hosts` du client. Aux connexions suivantes, le client compare la clé présentée par le serveur avec celle enregistrée : si elles diffèrent, il refuse la connexion. Ce mécanisme protège contre les attaques de type « homme du milieu ».

Le message indique aussi que cette même clé était déjà connue sous l'adresse 192.168.1.21. Il s'agit de la même machine virtuelle, à laquelle le client s'était connecté lors d'un travail précédent, quand elle avait une autre adresse. Après saisie du mot de passe de `sokhna`, la session s'ouvre et l'invite devient `sokhna@sokhna-VirtualBox:~$` : on travaille désormais sur le serveur depuis Windows.

<p align="center"><img src="images/figure-07.png" alt="Figure 7" width="700"></p>

<p align="center"><em>Figure 7 : Première connexion SSH du client Windows au serveur</em></p>

## IV. Authentification par clés SSH

L'authentification par mot de passe a deux inconvénients : le mot de passe peut être deviné par des attaques par force brute, et il doit être saisi à chaque connexion. L'authentification par clés repose sur la cryptographie asymétrique. L'utilisateur possède une paire de clés : une clé privée, qui reste secrète sur sa machine, et une clé publique, déposée sur la machine à laquelle il veut se connecter, dans le fichier `~/.ssh/authorized_keys`. Lors de la connexion, la machine distante envoie un défi que seul le détenteur de la clé privée peut signer. Aucun mot de passe ne circule sur le réseau.

Conformément au sujet, la paire de clés est générée sur le serveur (192.168.1.16), puis sa clé publique est copiée sur un client Linux. Le serveur peut alors se connecter à ce client sans mot de passe.

### 1. Préparation du client Linux par clonage

Pour disposer d'une deuxième machine Linux, la VM serveur a été clonée dans VirtualBox (clic droit, puis « Cloner »). Les options choisies sont un clone intégral, c'est-à-dire une copie complète et indépendante du disque, et surtout la génération de nouvelles adresses MAC pour toutes les cartes réseau. Si le clone gardait la même adresse MAC, le routeur lui attribuerait la même adresse IP que le serveur, et les deux machines entreraient en conflit.

<p align="center"><img src="images/figure-08.png" alt="Figure 8" width="700"></p>

<p align="center"><em>Figure 8 : Options de clonage de la machine virtuelle</em></p>

Un clone est une copie exacte : il porte le même nom de machine, le même identifiant système et surtout les mêmes clés d'hôte SSH que le serveur. Deux machines avec la même clé d'hôte ne pourraient pas être distinguées par SSH. Le clone a donc été personnalisé avec les commandes suivantes :

```bash
sudo hostnamectl set-hostname ubuntu-client
sudo sed -i 's/sokhna-VirtualBox/ubuntu-client/g' /etc/hosts
sudo rm /etc/machine-id
sudo systemd-machine-id-setup
sudo rm /etc/ssh/ssh_host_*
sudo dpkg-reconfigure openssh-server
sudo reboot
```

Les deux premières commandes changent le nom de la machine. Les deux suivantes régénèrent l'identifiant unique du système. Les deux dernières suppriment les clés d'hôte SSH copiées et en génèrent de nouvelles. Après redémarrage, `hostnamectl` confirme le nouveau nom `ubuntu-client` et un nouvel identifiant de machine. Les fichiers `/etc/ssh/ssh_host_*` portent la date du 23 novembre à 17:10, ce qui prouve qu'ils ont bien été régénérés.

<p align="center"><img src="images/figure-09.png" alt="Figure 9" width="700"></p>

<p align="center"><em>Figure 9 : Nouveau nom et nouvel identifiant du client Linux</em></p>

<p align="center"><img src="images/figure-10.png" alt="Figure 10" width="700"></p>

<p align="center"><em>Figure 10 : Clés d'hôte SSH régénérées sur le client</em></p>

La commande `ip a` montre que le clone a bien une nouvelle adresse MAC (08:00:27:55:cc:d6, contre 08:00:27:57:81:b0 pour le serveur) et une nouvelle adresse IP, 192.168.1.15. Elle révèle aussi que l'adresse fixe 192.168.50.254 a été copiée avec le clone, ce qui créait un doublon d'adresse sur le réseau.

<p align="center"><img src="images/figure-11.png" alt="Figure 11" width="700"></p>

<p align="center"><em>Figure 11 : Configuration réseau du clone, avec l'adresse fixe en double</em></p>

La connexion réseau est gérée par Netplan (`netplan-enp0s3`). La lecture des fichiers de `/etc/netplan` montre que l'adresse fixe est définie dans `00-installer-config.yaml`, tandis que `50-cloud-init.yaml` active déjà le DHCP. Le premier fichier a donc été déplacé hors du dossier, en le gardant comme sauvegarde, puis la configuration a été rechargée :

<p align="center"><img src="images/figure-12.png" alt="Figure 12" width="700"></p>

<p align="center"><em>Figure 12 : Fichiers de configuration Netplan du clone</em></p>

```bash
sudo mv /etc/netplan/00-installer-config.yaml ~/00-installer-config.yaml.bak
sudo netplan apply
```

Le client n'a plus qu'une seule adresse IPv4, 192.168.1.15, et le conflit est résolu.

<p align="center"><img src="images/figure-13.png" alt="Figure 13" width="700"></p>

<p align="center"><em>Figure 13 : Le client ne garde que son adresse DHCP</em></p>

### 2. Génération de la paire de clés sur le serveur

Avant de générer les clés, on vérifie le contenu du dossier `~/.ssh` du serveur. Il ne contient aucune clé privée : le test de connexion sans mot de passe prouvera donc que c'est bien la nouvelle clé qui fonctionne.

<p align="center"><img src="images/figure-14.png" alt="Figure 14" width="700"></p>

<p align="center"><em>Figure 14 : Contenu du dossier ~/.ssh avant la génération des clés</em></p>

La paire de clés est générée avec l'algorithme ED25519, proposé par le sujet comme alternative à RSA. ED25519 utilise des clés plus courtes que RSA, tout en offrant un niveau de sécurité élevé et des opérations plus rapides. L'emplacement par défaut a été accepté et la phrase de passe laissée vide, pour que la connexion se fasse sans aucune saisie.

```bash
ssh-keygen -t ed25519
```

<p align="center"><img src="images/figure-15.png" alt="Figure 15" width="700"></p>

<p align="center"><em>Figure 15 : Génération de la paire de clés ED25519</em></p>

Deux fichiers ont été créés dans `~/.ssh`. La clé privée `id_ed25519` a les droits `-rw-------` : seule la propriétaire peut la lire, et elle ne doit jamais être partagée. La clé publique `id_ed25519.pub` a les droits `-rw-r--r--`. Son contenu, affiché avec `cat`, commence par le type de clé `ssh-ed25519`, suivi de la clé encodée et d'un commentaire `sokhna@sokhna-VirtualBox` qui identifie son origine.

```bash
ls -l ~/.ssh/
cat ~/.ssh/id_ed25519.pub
```

<p align="center"><img src="images/figure-16.png" alt="Figure 16" width="700"></p>

<p align="center"><em>Figure 16 : Présence des clés et contenu de la clé publique</em></p>

### 3. Copie de la clé publique vers le client

La clé publique est envoyée depuis le serveur vers le répertoire personnel de l'utilisateur sur le client avec `ssh-copy-id`. Cette commande se connecte au client avec le mot de passe, une dernière fois, et ajoute la clé à la fin du fichier `~/.ssh/authorized_keys`, en créant le dossier et en fixant les bons droits si nécessaire.

```bash
ssh-copy-id sokhna@192.168.1.15
```

Comme c'est la première connexion vers le client, son empreinte est affichée (`SHA256:4Ro1p6…`). Elle est différente de celle du serveur (`SHA256:WM8R0…`), ce qui confirme que la régénération des clés d'hôte du clone a fonctionné. Le message final indique qu'une clé a été ajoutée.

<p align="center"><img src="images/figure-17.png" alt="Figure 17" width="700"></p>

<p align="center"><em>Figure 17 : Copie de la clé publique du serveur vers le client</em></p>

Sur le client, le fichier `~/.ssh/authorized_keys` contient maintenant, en dernière ligne, la clé `ssh-ed25519` terminée par `sokhna@sokhna-VirtualBox`. La clé `ssh-rsa` présente au-dessus est une ancienne clé, copiée avec le clone.

```bash
cat ~/.ssh/authorized_keys
```

<p align="center"><img src="images/figure-18.png" alt="Figure 18" width="700"></p>

<p align="center"><em>Figure 18 : Présence de la clé publique du serveur sur le client</em></p>

### 4. Test de connexion sans mot de passe

Depuis le serveur, la connexion vers le client s'ouvre directement, sans demander de mot de passe. La commande `hostname` affiche `ubuntu-client`, ce qui prouve qu'on est bien sur la machine cliente. L'authentification par clés fonctionne.

```bash
ssh sokhna@192.168.1.15
hostname
exit
```

<p align="center"><img src="images/figure-19.png" alt="Figure 19" width="700"></p>

<p align="center"><em>Figure 19 : Connexion du serveur vers le client sans mot de passe</em></p>

## V. Tunnel SSH en ligne de commande

### 1. Principe

Un tunnel SSH, ou redirection de port locale, consiste à faire passer un autre protocole à l'intérieur d'une connexion SSH. La syntaxe est la suivante :

```bash
ssh -L port_local:hôte_destination:port_destination utilisateur@serveur_ssh
```

Le client SSH ouvre un port sur la machine locale. Tout ce qui est envoyé sur ce port est chiffré, transporté par la connexion SSH jusqu'au serveur, puis remis par le serveur à l'hôte et au port de destination. Avec `127.0.0.1` comme destination, le service visé est celui qui tourne sur le serveur lui-même. Seul le port 22 est utilisé sur le réseau : le service peut donc rester fermé à toute connexion extérieure, tout en restant accessible aux utilisateurs qui disposent d'un compte SSH.

### 2. Préparation du serveur

Le sujet utilise un compte `mame` sur le serveur. Ce compte a été créé avec `adduser`. Ubuntu a signalé que le mot de passe choisi contenait le nom d'utilisateur ; ce n'est qu'un avertissement, et le mot de passe a été accepté une fois retapé.

```bash
sudo adduser mame
```

<p align="center"><img src="images/figure-20.png" alt="Figure 20" width="700"></p>

<p align="center"><em>Figure 20 : Création du compte mame sur le serveur</em></p>

Pour le test web, le serveur Apache était déjà installé et actif depuis un travail précédent.

```bash
sudo apt install apache2 -y
sudo systemctl status apache2
```

<p align="center"><img src="images/figure-21.png" alt="Figure 21" width="700"></p>

<p align="center"><em>Figure 21 : Serveur Apache installé et actif</em></p>

Une page de test personnalisée a été écrite dans `/var/www/html/index.html`, pour reconnaître clairement la page servie par Apache. Pourtant, la commande `curl http://127.0.0.1` affichait encore une autre page, « Mon Site Securise ». L'analyse des ports en écoute a donné l'explication : lors d'un TP précédent sur HTTPS, le serveur nginx a été installé sur les ports 80 et 443, et Apache a été déplacé sur le port 8080, comme le montre la ligne `<VirtualHost *:8080>` de sa configuration.

```bash
echo "<h1>TP SSH - Serveur web de Sokhna (192.168.1.16)</h1>" | sudo tee /var/www/html/index.html
sudo ss -tlnp | grep -E ':80|:443'
```

<p align="center"><img src="images/figure-22.png" alt="Figure 22" width="700"></p>

<p align="center"><em>Figure 22 : Configuration du site Apache par défaut, sur le port 8080</em></p>

<p align="center"><img src="images/figure-23.png" alt="Figure 23" width="700"></p>

<p align="center"><em>Figure 23 : nginx occupe les ports 80 et 443, Apache le port 8080</em></p>

Plutôt que de modifier cette configuration, le tunnel a été dirigé vers le port 8080. Le principe est exactement le même que dans le sujet, seul le port de destination change. La commande `curl` sur ce port affiche bien la page de test.

```bash
curl http://127.0.0.1:8080
```

<p align="center"><img src="images/figure-24.png" alt="Figure 24" width="700"></p>

<p align="center"><em>Figure 24 : Apache sert la page de test sur le port 8080</em></p>

### 3. Tunnel vers le serveur web

Depuis le client Windows, le tunnel est ouvert avec le compte `mame` :

```bash
ssh -L 1024:127.0.0.1:8080 mame@192.168.1.16
```

Cette commande ouvre le port 1024 sur Windows et le relie, à travers SSH, au port 8080 du serveur. Une fois le mot de passe de `mame` saisi, la session est ouverte et doit rester active pendant toute la durée du test, car le tunnel n'existe que tant que la connexion SSH est ouverte.

<p align="center"><img src="images/figure-25.png" alt="Figure 25" width="700"></p>

<p align="center"><em>Figure 25 : Ouverture du tunnel SSH vers le serveur web</em></p>

Dans le navigateur de Windows, l'adresse `http://localhost:1024` affiche la page de test du serveur. Le navigateur s'adresse à sa propre machine, mais c'est bien Apache, sur le serveur, qui répond à travers le tunnel chiffré.

<p align="center"><img src="images/figure-26.png" alt="Figure 26" width="700"></p>

<p align="center"><em>Figure 26 : Accès à la page web du serveur à travers le tunnel</em></p>

### 4. Tunnel vers la base de données

Pour le test avec une base de données, MariaDB a été installé sur le serveur. Le service est actif, et la commande `ss` montre qu'il écoute uniquement sur l'adresse locale 127.0.0.1, port 3306. C'est la configuration par défaut : la base n'est pas joignable depuis le réseau, ce qui en fait un bon cas d'usage pour un tunnel.

```bash
sudo apt install mariadb-server -y
sudo systemctl status mariadb
sudo ss -tlnp | grep 3306
```

<p align="center"><img src="images/figure-27.png" alt="Figure 27" width="700"></p>

<p align="center"><em>Figure 27 : Service MariaDB actif sur le serveur</em></p>

<p align="center"><img src="images/figure-28.png" alt="Figure 28" width="700"></p>

<p align="center"><em>Figure 28 : MariaDB n'écoute que sur l'adresse locale 127.0.0.1</em></p>

Une base `tp_ssh`, un utilisateur `tpuser` et une table `etudiant` contenant un enregistrement ont été créés pour le test :

```bash
CREATE DATABASE tp_ssh;
CREATE USER 'tpuser'@'localhost' IDENTIFIED BY 'Passer123';
GRANT ALL PRIVILEGES ON tp_ssh.* TO 'tpuser'@'localhost';
USE tp_ssh;
CREATE TABLE etudiant (id INT PRIMARY KEY, nom VARCHAR(50));
INSERT INTO etudiant VALUES (1, 'Sokhna MBOUP');
FLUSH PRIVILEGES;
```

<p align="center"><img src="images/figure-29.png" alt="Figure 29" width="700"></p>

<p align="center"><em>Figure 29 : Création de la base et de l'utilisateur de test</em></p>

<p align="center"><img src="images/figure-30.png" alt="Figure 30" width="700"></p>

<p align="center"><em>Figure 30 : Attribution des droits et création de la table de test</em></p>

La première tentative de `GRANT` a échoué à cause d'une faute de frappe sur le mot-clé PRIVILEGES. La commande corrigée a ensuite été acceptée.

On vérifie d'abord, depuis Windows, qu'une connexion directe à la base est impossible. L'erreur 2002, avec le code système 10061, signifie que la connexion est refusée : le port 3306 du serveur n'est pas accessible depuis le réseau.

```bash
mysql -h 192.168.1.16 -P 3306 -u tpuser -p
```

<p align="center"><img src="images/figure-31.png" alt="Figure 31" width="700"></p>

<p align="center"><em>Figure 31 : La connexion directe à la base depuis Windows est refusée</em></p>

Le tunnel est ensuite ouvert dans un premier terminal. Le port local 3307 a été choisi au lieu de 3306, car un serveur MariaDB/MySQL est déjà installé sur Windows et peut occuper ce port.

```bash
ssh -L 3307:127.0.0.1:3306 mame@192.168.1.16
```

<p align="center"><img src="images/figure-32.png" alt="Figure 32" width="700"></p>

<p align="center"><em>Figure 32 : Ouverture du tunnel SSH vers MariaDB</em></p>

Dans un second terminal, le client se connecte à `127.0.0.1` sur le port 3307. La connexion aboutit et la version affichée, 10.11.14-MariaDB-0ubuntu0.24.04.1, est celle du serveur Ubuntu. La requête sur la table `etudiant` renvoie l'enregistrement créé sur le serveur. La base de données est donc accessible à travers le tunnel, alors qu'elle reste fermée à toute connexion directe.

```bash
mysql -h 127.0.0.1 -P 3307 -u tpuser -p
USE tp_ssh;
SELECT * FROM etudiant;
```

<p align="center"><img src="images/figure-33.png" alt="Figure 33" width="700"></p>

<p align="center"><em>Figure 33 : Requête sur la base du serveur à travers le tunnel</em></p>

## Conclusion

Ce TP a permis de mettre en place et d'utiliser les principales fonctions du protocole SSH. Le serveur OpenSSH a été vérifié sur une machine Ubuntu, puis utilisé depuis un client Windows avec une authentification par mot de passe, en observant le rôle de la clé d'hôte et du fichier `known_hosts`. Une authentification par clés ED25519 a ensuite été mise en place entre deux machines Linux, ce qui a permis des connexions sans mot de passe, plus sûres et plus pratiques.

Enfin, les tunnels SSH ont montré qu'on peut accéder à un serveur web et à une base de données qui ne sont pas exposés sur le réseau, en ne passant que par le port 22. Le travail a aussi soulevé des problèmes concrets : le clonage d'une machine virtuelle impose de régénérer son adresse MAC, son identifiant et ses clés d'hôte, et une configuration héritée, comme nginx sur le port 80 ou une adresse IP fixe en double, doit être identifiée avant de poursuivre. Ces vérifications font partie du travail normal d'un administrateur réseau.
