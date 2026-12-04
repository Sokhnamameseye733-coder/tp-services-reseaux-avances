# TP 4 : Déploiement d'un serveur DHCP avec Kea

**Réservation par adresse MAC, base MariaDB et API REST**

Université Cheikh Anta Diop de Dakar (UCAD), École Supérieure Polytechnique (ESP), Département Génie Informatique  
Licence 3 GLSI-C, année universitaire 2026-2027  
Module : Services Réseaux Avancés, Dr. Kéba GUEYE  
Réalisé par : Sokhna Mame Seye Mbacké MBOUP

Version PDF du rapport : [Rapport_TP_DHCP_Kea_Sokhna_MBOUP.pdf](Rapport_TP_DHCP_Kea_Sokhna_MBOUP.pdf)

## Table des matières

- [Résumé](#résumé)
- [Introduction](#introduction)
- [I. Architecture du TP](#i-architecture-du-tp)
- [II. Installation de Kea](#ii-installation-de-kea)
  - [1. Adresse fixe du serveur](#1-adresse-fixe-du-serveur)
  - [2. Installation des paquets](#2-installation-des-paquets)
- [III. Base de données des baux](#iii-base-de-données-des-baux)
- [IV. Configuration du serveur DHCP](#iv-configuration-du-serveur-dhcp)
  - [1. Fichier kea-dhcp4.conf](#1-fichier-kea-dhcp4conf)
  - [2. Validation de la syntaxe](#2-validation-de-la-syntaxe)
  - [3. Agent de contrôle (API REST)](#3-agent-de-contrôle-api-rest)
- [V. Problèmes rencontrés et résolution](#v-problèmes-rencontrés-et-résolution)
  - [1. Port 67 occupé par isc-dhcp-server](#1-port-67-occupé-par-isc-dhcp-server)
  - [2. Accès refusé à MariaDB](#2-accès-refusé-à-mariadb)
- [VI. Attribution des adresses et vérification](#vi-attribution-des-adresses-et-vérification)
  - [1. Échange DHCP](#1-échange-dhcp)
  - [2. Baux dans la base de données et par l'API REST](#2-baux-dans-la-base-de-données-et-par-lapi-rest)
- [Conclusion](#conclusion)

## Résumé

Ce rapport présente le déploiement d'un serveur DHCP avec Kea, successeur officiel d'isc-dhcp-server. Le serveur Kea a été installé sur une machine virtuelle Ubuntu 24.04, connectée à un réseau interne VirtualBox avec une adresse fixe. Il distribue un pool d'adresses, réserve une adresse fixe à un client identifié par son adresse MAC, enregistre ses baux dans une base MariaDB et expose une API REST de contrôle. Deux problèmes réels ont été résolus : un ancien serveur isc-dhcp-server occupait encore le port 67, et Kea ne pouvait pas joindre MariaDB par son fichier socket. Le client réservé a bien reçu l'adresse 192.168.10.50, retrouvée à la fois dans la base de données et par l'API REST.

## Introduction

DHCP (Dynamic Host Configuration Protocol) permet à un serveur de fournir automatiquement aux machines d'un réseau leur configuration TCP/IP : adresse IP, masque, passerelle, serveurs DNS et nom de domaine. L'échange suit le cycle DORA (Discover, Offer, Request, Ack), en UDP sur le port 67 côté serveur et 68 côté client.

isc-dhcp-server, longtemps la référence sous Linux, n'est plus développé. Son éditeur, l'ISC, recommande Kea, qui apporte une configuration au format JSON, une architecture en processus séparés (kea-dhcp4, kea-ctrl-agent, kea-admin…), un stockage optionnel des baux dans une base de données et une API REST.

L'objectif du TP est de configurer un serveur Kea qui fournit les paramètres TCP/IP aux autres machines, avec une réservation par adresse MAC, de stocker les baux (adresse IP, adresse MAC et durée du bail) dans une base de données, et de les interroger par l'API REST.

## I. Architecture du TP

Trois machines virtuelles VirtualBox ont été utilisées :

- serveur DHCP : VM Ubuntu 24.04 `sokhna-VirtualBox`, avec une première carte en accès par pont (192.168.1.22, pour Internet et l'administration en SSH) et une seconde carte `enp0s8` sur le réseau interne `intnet`, en adresse fixe 192.168.10.1 ;

- client 1 : VM `Ubuntu-client`, uniquement sur `intnet`, d'adresse MAC 08:00:27:55:cc:d6, à laquelle l'adresse 192.168.10.50 est réservée ;

- client 2 : VM `Ubuntu-client2`, clone lié du client 1 avec une nouvelle adresse MAC, uniquement sur `intnet`, destinée à recevoir une adresse du pool.

Le réseau interne de VirtualBox a été choisi plutôt que le réseau privé hôte, car VirtualBox n'y fournit aucun serveur DHCP : il n'y a donc pas de conflit avec Kea, qui est le seul serveur DHCP de ce réseau. Les clients n'ont pas d'autre carte réseau, ce qui garantit que l'adresse qu'ils reçoivent vient bien de Kea.

Pour gagner du temps et éviter les erreurs de saisie, toutes les étapes de configuration du serveur ont été regroupées dans un script, `serveur_dhcp.sh`, copié sur le serveur avec `scp` puis exécuté en SSH depuis Windows.

```
scp C:\Users\hppro\Downloads\TP_DHCP\*.sh sokhna@192.168.1.22:~/
ssh sokhna@192.168.1.22
sudo bash serveur_dhcp.sh
```

<p align="center"><img src="images/figure-01.png" alt="Figure 1" width="700"></p>

<p align="center"><em>Figure 1 : Copie des scripts sur le serveur et connexion SSH</em></p>

## II. Installation de Kea

### 1. Adresse fixe du serveur

Un serveur DHCP doit avoir une adresse fixe sur le réseau qu'il dessert. L'interface `enp0s8` a été configurée avec Netplan en 192.168.10.1/24, sans DHCP.

```
network:
  version: 2
  ethernets:
    enp0s8:
      dhcp4: no
      addresses: [192.168.10.1/24]
```

### 2. Installation des paquets

Les paquets `kea-dhcp4-server`, `kea-admin` et `kea-ctrl-agent` ont été installés depuis les dépôts Ubuntu, en version 2.4.1. MariaDB était déjà présent sur le serveur.

```
sudo apt update
sudo apt install kea-dhcp4-server kea-admin kea-ctrl-agent mariadb-server -y
kea-dhcp4 -V
```

<p align="center"><img src="images/figure-02.png" alt="Figure 2" width="700"></p>

<p align="center"><em>Figure 2 : Mise à jour de la liste des paquets</em></p>

<p align="center"><img src="images/figure-03.png" alt="Figure 3" width="700"></p>

<p align="center"><em>Figure 3 : Installation de Kea 2.4.1</em></p>

## III. Base de données des baux

Par défaut, Kea enregistre ses baux dans un fichier CSV (backend memfile). Le TP demande de les stocker dans une base de données. Une base `kea` et un utilisateur `kea` ont été créés dans MariaDB. L'option `log_bin_trust_function_creators` est activée, car le schéma de Kea crée des fonctions et des déclencheurs. La commande `kea-admin db-init` crée ensuite toutes les tables de Kea.

```
CREATE DATABASE kea;
CREATE USER 'kea'@'localhost' IDENTIFIED BY 'Passer123';
GRANT ALL PRIVILEGES ON kea.* TO 'kea'@'localhost';
FLUSH PRIVILEGES;
SET GLOBAL log_bin_trust_function_creators = 1;
kea-admin db-init mysql -u kea -p Passer123 -n kea
```

L'initialisation se termine avec le code 0, et le schéma est en version 19.0. La table `lease4` contient en particulier l'adresse IP (`address`), l'adresse MAC (`hwaddr`), le nom d'hôte, la durée du bail (`valid_lifetime`) et sa date d'expiration (`expire`) : ce sont exactement les informations demandées.

<p align="center"><img src="images/figure-04.png" alt="Figure 4" width="700"></p>

<p align="center"><em>Figure 4 : Initialisation de la base kea et structure de la table lease4</em></p>

## IV. Configuration du serveur DHCP

### 1. Fichier kea-dhcp4.conf

Le fichier d'origine a été sauvegardé sous le nom `kea-dhcp4.conf.old`, puis remplacé. La configuration est écrite en JSON : elle doit donc commencer par une accolade ouvrante et être parfaitement équilibrée, sinon le service refuse de démarrer.

```
{
  "Dhcp4": {
    "interfaces-config": { "interfaces": [ "enp0s8" ] },
    "control-socket": { "socket-type": "unix", "socket-name": "/run/kea/kea4-ctrl-socket" },
    "lease-database": { "type": "mysql", "name": "kea", "user": "kea",
                        "password": "Passer123", "host": "127.0.0.1", "port": 3306 },
    "hooks-libraries": [ { "library": "/usr/lib/x86_64-linux-gnu/kea/hooks/libdhcp_lease_cmds.so" } ],
    "valid-lifetime": 3600, "renew-timer": 900, "rebind-timer": 1800,
    "authoritative": true,
    "subnet4": [ {
      "id": 1,
      "subnet": "192.168.10.0/24",
      "pools": [ { "pool": "192.168.10.100 - 192.168.10.200" } ],
      "option-data": [
        { "name": "routers", "data": "192.168.10.1" },
        { "name": "domain-name-servers", "data": "1.1.1.1, 8.8.8.8" },
        { "name": "domain-name", "data": "glsi.local" } ],
      "reservations": [
        { "hw-address": "08:00:27:55:cc:d6", "ip-address": "192.168.10.50", "hostname": "ubuntu-client" } ]
    } ]
  }
}
```

Les éléments importants sont les suivants. Kea n'écoute que sur `enp0s8`, l'interface du réseau du TP. Le pool distribue les adresses 192.168.10.100 à 192.168.10.200. Les options fournissent la passerelle 192.168.10.1, les serveurs DNS et le domaine `glsi.local`, à la place du `lab.local` du cours. La réservation attribue toujours 192.168.10.50 à l'adresse MAC d'Ubuntu-client. Le bail dure une heure, avec un renouvellement à 15 minutes et une reliaison à 30 minutes. Enfin, le bloc `lease-database` pointe vers MariaDB, et le greffon `lease_cmds` permet d'interroger les baux par l'API.

### 2. Validation de la syntaxe

La commande `kea-dhcp4 -t` vérifie la configuration sans démarrer le service. Elle confirme l'ajout du sous-réseau 192.168.10.0/24 avec les bons temporisateurs, l'écoute sur `enp0s8`, et se termine par `SYNTAXE OK`.

```
sudo kea-dhcp4 -t /etc/kea/kea-dhcp4.conf
```

### 3. Agent de contrôle (API REST)

L'agent `kea-ctrl-agent` expose l'API REST sur le port 8000. Il a été limité à l'adresse locale 127.0.0.1 et protégé par une authentification HTTP de base, avec l'utilisateur `kea-api`. Il transmet les commandes au serveur DHCP par le socket de contrôle `/run/kea/kea4-ctrl-socket`. Sa configuration a elle aussi été validée.

<p align="center"><img src="images/figure-05.png" alt="Figure 5" width="700"></p>

<p align="center"><em>Figure 5 : Validation des configurations de kea-dhcp4 et de l'agent de contrôle</em></p>

## V. Problèmes rencontrés et résolution

### 1. Port 67 occupé par isc-dhcp-server

Après le démarrage, l'agent de contrôle était actif, mais `kea-dhcp4-server` avait échoué. La commande `ss` a montré la cause : le port 67 était déjà occupé par `dhcpd`, l'ancien serveur isc-dhcp-server installé lors d'un TP précédent. Deux serveurs DHCP ne peuvent pas écouter sur le même port. Cette situation illustre concrètement la migration décrite dans le cours.

<p align="center"><img src="images/figure-06.png" alt="Figure 6" width="700"></p>

<p align="center"><em>Figure 6 : Agent actif, mais port 67 occupé par l'ancien dhcpd</em></p>

L'ancien serveur a été arrêté et désactivé au démarrage. Le port 67 est alors libre, mais Kea échoue toujours.

```
sudo systemctl disable --now isc-dhcp-server
sudo systemctl restart kea-dhcp4-server
```

<p align="center"><img src="images/figure-07.png" alt="Figure 7" width="700"></p>

<p align="center"><em>Figure 7 : Arrêt d'isc-dhcp-server, Kea toujours en échec</em></p>

### 2. Accès refusé à MariaDB

Le journal du service donne l'erreur exacte : Kea ne peut pas se connecter à MariaDB par le socket `/var/run/mysqld/mysqld.sock`, avec le code 13, qui signifie « permission refusée ». Avec `"host": "localhost"`, le client MySQL passe par ce fichier socket, auquel le profil de sécurité AppArmor de Kea n'a pas accès. La commande `ip -br a` confirme que l'interface `enp0s8` a bien l'adresse 192.168.10.1 : le problème ne vient pas du réseau.

```
sudo journalctl -u kea-dhcp4-server --no-pager | grep -E "ERROR|FATAL" | tail -n 5
ip -br a
```

<p align="center"><img src="images/figure-08.png" alt="Figure 8" width="700"></p>

<p align="center"><em>Figure 8 : Erreur de connexion à MariaDB et adresses du serveur</em></p>

La solution consiste à faire passer la connexion par TCP, en remplaçant `localhost` par `127.0.0.1`, et à autoriser l'utilisateur `kea` depuis cette adresse. Kea démarre alors (`active (running)`) et écoute sur 192.168.10.1, port 67, uniquement sur le réseau du TP.

```
sudo sed -i 's/"host": "localhost"/"host": "127.0.0.1"/' /etc/kea/kea-dhcp4.conf
sudo mariadb -e "CREATE USER 'kea'@'127.0.0.1' IDENTIFIED BY 'Passer123'; GRANT ALL PRIVILEGES ON kea.* TO 'kea'@'127.0.0.1'; FLUSH PRIVILEGES;"
sudo systemctl restart kea-dhcp4-server
```

<p align="center"><img src="images/figure-09.png" alt="Figure 9" width="700"></p>

<p align="center"><em>Figure 9 : Kea actif et à l'écoute sur le port 67</em></p>

## VI. Attribution des adresses et vérification

### 1. Échange DHCP

Le journal de Kea montre l'ouverture de la base MySQL (host=127.0.0.1, name=kea), puis le démarrage du serveur. Dès que le client Ubuntu-client, d'adresse MAC 08:00:27:55:cc:d6, a envoyé sa demande, Kea lui a proposé l'adresse 192.168.10.50 (`DHCP4_LEASE_ADVERT`, correspondant à l'Offer), puis la lui a attribuée pour 3600 secondes (`DHCP4_LEASE_ALLOC`, correspondant à l'Ack). Ces deux messages correspondent aux étapes du cycle DORA. La dernière ligne montre la réception de la commande `lease4-get-all` envoyée par l'API.

```
sudo journalctl -u kea-dhcp4-server -f
```

<p align="center"><img src="images/figure-10.png" alt="Figure 10" width="700"></p>

<p align="center"><em>Figure 10 : Journal de Kea : offre puis attribution de l'adresse réservée</em></p>

### 2. Baux dans la base de données et par l'API REST

Le script `verif_baux.sh` interroge d'abord directement la table `lease4` de MariaDB : on y trouve l'adresse IP 192.168.10.50, l'adresse MAC 08002755CCD6, le nom d'hôte ubuntu-client, la durée du bail de 3600 secondes et sa date d'expiration. Il envoie ensuite la commande `lease4-get-all` à l'API REST : la réponse au format JSON contient le même bail, avec le message « 1 IPv4 lease(s) found ».

```
mariadb -u kea -pPasser123 kea -e "SELECT INET_NTOA(address) AS ip, HEX(hwaddr) AS mac, hostname, valid_lifetime, expire FROM lease4;"
curl -s -u kea-api:Passer123 -X POST -H "Content-Type: application/json" \
  -d '{ "command": "lease4-get-all", "service": ["dhcp4"] }' http://127.0.0.1:8000
```

<p align="center"><img src="images/figure-11.png" alt="Figure 11" width="700"></p>

<p align="center"><em>Figure 11 : Bail stocké dans MariaDB et renvoyé par l'API REST</em></p>

Ce résultat valide le point de vérification du sujet : le client réservé a reçu l'adresse fixée par sa MAC, et le bail est bien lu depuis la base MySQL, ce qui prouve que le backend a basculé. Comme la réservation est indexée sur l'adresse MAC, ce client recevra la même adresse à chaque renouvellement. Le second client, Ubuntu-client2, qui a une autre adresse MAC, reçoit une adresse du pool 192.168.10.100 à 192.168.10.200.

## Conclusion

Ce TP a permis de déployer un serveur DHCP Kea complet : configuration JSON validée avant démarrage, pool d'adresses, options réseau, réservation par adresse MAC, stockage des baux dans MariaDB et pilotage par l'API REST. Le client réservé a reçu son adresse, et le bail a été retrouvé à la fois dans la base de données et par l'API.

Les difficultés rencontrées sont typiques d'une migration réelle : l'ancien serveur isc-dhcp-server occupait encore le port 67, et la connexion locale à MariaDB par socket était bloquée par AppArmor. Leur diagnostic, grâce à `ss` et au journal du service, a montré l'intérêt de la journalisation détaillée de Kea et de la vérification systématique de chaque composant.
