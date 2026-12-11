# TP 5 : Mise en place d'un serveur DNS avec BIND9

**Zones directe et inverse du domaine glsi.local**

Université Cheikh Anta Diop de Dakar (UCAD), École Supérieure Polytechnique (ESP), Département Génie Informatique  
Licence 3 GLSI-C, année universitaire 2026-2027  
Module : Services Réseaux Avancés, Dr. Kéba GUEYE  
Réalisé par : Sokhna Mame Seye Mbacké MBOUP

Version PDF du rapport : [Rapport_TP_DNS_BIND9_Sokhna_MBOUP.pdf](Rapport_TP_DNS_BIND9_Sokhna_MBOUP.pdf)

## Table des matières

- [Résumé](#résumé)
- [Introduction](#introduction)
- [I. Architecture du TP](#i-architecture-du-tp)
- [II. Préparation](#ii-préparation)

  - [1. Copie du script sur le serveur](#1-copie-du-script-sur-le-serveur)
  - [2. Résolution locale avec /etc/hosts](#2-résolution-locale-avec-etchosts)
- [III. Installation de BIND9](#iii-installation-de-bind9)
- [IV. Configuration du serveur](#iv-configuration-du-serveur)

  - [1. Options globales : named.conf.options](#1-options-globales-namedconfoptions)
  - [2. Déclaration des zones : named.conf.local](#2-déclaration-des-zones-namedconflocal)
  - [3. Zone directe : db.glsi](#3-zone-directe-dbglsi)
  - [4. Zone inverse : db.inv](#4-zone-inverse-dbinv)
- [V. Vérification et démarrage](#v-vérification-et-démarrage)
- [VI. Tests de résolution](#vi-tests-de-résolution)
- [VII. Remarques sur le TP fait en classe](#vii-remarques-sur-le-tp-fait-en-classe)
- [Conclusion](#conclusion)

## Résumé

Ce rapport présente la mise en place d'un serveur DNS avec BIND9 sur une machine virtuelle Ubuntu 24.04. Le serveur, nommé ns1.glsi.local, fait autorité sur la zone directe glsi.local et sur la zone inverse du réseau interne 192.168.10.0/24. Il transmet les autres requêtes à des serveurs publics grâce aux forwarders. La configuration a été écrite dans un script, vérifiée avec named-checkconf et named-checkzone, puis testée avec dig et nslookup. Tous les enregistrements (A, CNAME, MX, NS et PTR) répondent correctement, et la résolution des noms extérieurs fonctionne.

## Introduction

Le DNS (Domain Name System) traduit les noms de machines en adresses IP, et inversement. Sans lui, il faudrait retenir l'adresse IP de chaque serveur. Le service fonctionne en UDP et en TCP sur le port 53. L'espace de noms est découpé en zones, et chaque zone est gérée par un ou plusieurs serveurs dits faisant autorité.

BIND9 (Berkeley Internet Name Domain) est le serveur DNS le plus utilisé sous Linux. Son service s'appelle named. Sa configuration se trouve dans /etc/bind : named.conf.options pour les options globales, named.conf.local pour la déclaration des zones, et un fichier par zone pour les enregistrements.

L'objectif du TP est de configurer un serveur DNS pour un domaine local, avec une zone directe (nom vers adresse) et une zone inverse (adresse vers nom), puis de vérifier son fonctionnement. Ce TP a été réalisé en classe sous la direction du professeur ; il est repris ici entièrement et adapté au réseau interne de mon laboratoire.

## I. Architecture du TP

Le serveur DNS est installé sur la machine virtuelle Sokhna-Ubuntu, déjà utilisée comme serveur DHCP Kea dans le TP précédent. Elle possède deux cartes réseau :

- enp0s3 : carte en accès par pont sur le Wi-Fi, avec l'adresse 192.168.1.22, utilisée pour l'administration en SSH depuis Windows ;
- enp0s8 : carte sur le réseau interne VirtualBox « intnet », avec l'adresse fixe 192.168.10.1, sur laquelle le serveur DNS répond aux clients.

Le plan de nommage choisi pour le domaine glsi.local est le suivant :

- ns1.glsi.local : serveur de noms de la zone, 192.168.10.1 ;
- mail.glsi.local : serveur de messagerie, sur la même machine, 192.168.10.1 ;
- www.glsi.local : serveur web, 192.168.10.35, avec l'alias web.glsi.local ;
- client1.glsi.local : poste client, 192.168.10.50, qui est aussi l'adresse réservée au client Ubuntu-client dans le TP DHCP.

<p align="center"><img src="images/figure-01.png" alt="Figure 1" width="700"></p>

<p align="center"><em>Figure 1 : Interfaces réseau du serveur Sokhna-Ubuntu</em></p>

Cette capture montre aussi un problème rencontré au début : la carte enp0s3 portait encore une ancienne adresse, 192.168.50.254, obtenue sur un autre réseau Wi-Fi. La connexion SSH depuis Windows (192.168.1.4) échouait par dépassement du délai. La configuration réseau a été rechargée avec les commandes suivantes, après quoi la connexion a fonctionné :

```bash
sudo ip addr flush dev enp0s3
sudo netplan apply
```

## II. Préparation

### 1. Copie du script sur le serveur

Toutes les étapes ont été regroupées dans un script, tp_dns.sh, et les tests dans un second script, verif_dns.sh. Les deux fichiers ont été copiés depuis Windows avec scp, puis le script principal a été exécuté en SSH. La commande tee enregistre toute la sortie dans un journal, tp_dns.log.

```bash
scp C:\Users\hppro\Downloads\TP_DNS\*.sh sokhna@192.168.1.22:~/
ssh sokhna@192.168.1.22
sudo bash tp_dns.sh 2>&1 | tee tp_dns.log
```

<p align="center"><img src="images/figure-02.png" alt="Figure 2" width="700"></p>

<p align="center"><em>Figure 2 : Copie des scripts sur le serveur avec scp</em></p>

### 2. Résolution locale avec /etc/hosts

Avant le DNS, la résolution de noms se faisait avec le fichier /etc/hosts, que chaque machine consulte en premier. Comme en classe, le nom www.dgi.local a été ajouté dans ce fichier puis testé avec ping. Cette méthode marche, mais elle oblige à modifier le fichier sur chaque machine : c'est la limite que le DNS vient résoudre, en centralisant les noms sur un serveur.

```bash
echo "192.168.10.1   www.dgi.local" | sudo tee -a /etc/hosts
ping -c 2 www.dgi.local
```

<p align="center"><img src="images/figure-03.png" alt="Figure 3" width="700"></p>

<p align="center"><em>Figure 3 : Résolution d'un nom grâce au fichier /etc/hosts</em></p>

## III. Installation de BIND9

Les paquets suivants ont été installés : bind9 (le serveur), bind9utils (les outils de vérification named-checkconf et named-checkzone), bind9-doc (la documentation) et dnsutils (les clients dig et nslookup).

```bash
sudo apt update
sudo apt install -y bind9 bind9utils bind9-doc dnsutils
```

<p align="center"><img src="images/figure-04.png" alt="Figure 4" width="700"></p>

<p align="center"><em>Figure 4 : Installation des paquets BIND9</em></p>

Lors de l'installation, le paquet crée l'utilisateur système bind, génère la clé /etc/bind/rndc.key utilisée pour piloter le serveur, puis active et démarre le service named. La version installée est BIND 9.18.39.

## IV. Configuration du serveur

### 1. Options globales : named.conf.options

Une copie de sauvegarde du fichier d'origine a d'abord été faite (named.conf.options.old). Les options retenues sont les suivantes :

- listen-on : le serveur écoute sur la boucle locale et sur l'adresse du réseau interne 192.168.10.1 ; l'IPv6 est désactivé avec listen-on-v6 { none; } ;
- allow-query : seuls la machine elle-même et le réseau 192.168.10.0/24 peuvent interroger le serveur ;
- recursion et allow-recursion : le serveur accepte de chercher pour ses clients les noms qu'il ne connaît pas, mais seulement pour le réseau local, ce qui évite qu'il serve de relais à n'importe qui ;
- forwarders : les requêtes pour les noms extérieurs sont transmises aux serveurs publics 8.8.8.8 (Google) et 1.1.1.1 (Cloudflare) ;
- dnssec-validation auto : le serveur vérifie les signatures DNSSEC des réponses qu'il reçoit.

### 2. Déclaration des zones : named.conf.local

Deux zones sont déclarées, toutes deux de type master, ce qui signifie que ce serveur détient la version de référence de leurs enregistrements. Le nom de la zone inverse s'écrit avec les trois premiers octets du réseau à l'envers, suivis du suffixe in-addr.arpa : 192.168.10 devient 10.168.192.in-addr.arpa.

<p align="center"><img src="images/figure-05.png" alt="Figure 5" width="700"></p>

<p align="center"><em>Figure 5 : Fichiers named.conf.options et named.conf.local</em></p>

### 3. Zone directe : db.glsi

Les fichiers de zone ont été placés dans un dossier /etc/bind/zones. Le fichier db.glsi commence par la durée de vie par défaut des réponses ($TTL, une semaine) et par l'enregistrement SOA (Start of Authority), qui indique le serveur principal, l'adresse du responsable (sokhna.glsi.local, où le premier point remplace le @) et cinq valeurs :

- Serial : numéro de version de la zone, écrit sous la forme AAAAMMJJnn (2026121101) ; il doit être augmenté à chaque modification ;
- Refresh, retry et expire : délais utilisés par d'éventuels serveurs secondaires pour se synchroniser ;
- Negative cache TTL : durée pendant laquelle une réponse « ce nom n'existe pas » est gardée en cache.

Viennent ensuite l'enregistrement NS (serveur de noms de la zone), les enregistrements A (nom vers adresse IPv4), l'enregistrement CNAME qui fait de web un alias de www, et l'enregistrement MX qui désigne mail.glsi.local comme serveur de messagerie du domaine, avec la priorité 10. Les noms complets se terminent par un point ; sans ce point, BIND ajouterait automatiquement .glsi.local à la fin.

<p align="center"><img src="images/figure-06.png" alt="Figure 6" width="700"></p>

<p align="center"><em>Figure 6 : Fichier de la zone directe db.glsi</em></p>

### 4. Zone inverse : db.inv

La zone inverse reprend le même SOA et le même NS. Chaque enregistrement PTR associe le dernier octet d'une adresse au nom complet de la machine : 1 pour ns1, 35 pour www et 50 pour client1. Le propriétaire des fichiers a été donné au groupe bind, pour que le service named puisse les lire.

```bash
sudo chown -R root:bind /etc/bind/zones
```

## V. Vérification et démarrage

Avant de redémarrer le service, la syntaxe a été vérifiée. named-checkconf contrôle les fichiers de configuration et n'affiche rien s'ils sont corrects. named-checkzone prend en paramètres le nom de la zone puis le fichier, et affiche le serial chargé suivi de OK.

```bash
sudo named-checkconf
sudo named-checkzone glsi.local /etc/bind/zones/db.glsi
sudo named-checkzone 10.168.192.in-addr.arpa /etc/bind/zones/db.inv
sudo systemctl restart named
```

<p align="center"><img src="images/figure-07.png" alt="Figure 7" width="700"></p>

<p align="center"><em>Figure 7 : Zone inverse, vérification de la syntaxe et redémarrage de named</em></p>

Les deux zones sont chargées avec le serial 2026121101 et le service named est actif. La commande ss confirme que named écoute bien le port 53, en UDP et en TCP, sur l'adresse 192.168.10.1.

```bash
sudo ss -tulnp | grep ':53 '
```

<p align="center"><img src="images/figure-08.png" alt="Figure 8" width="700"></p>

<p align="center"><em>Figure 8 : Le service named écoute sur le port 53 de 192.168.10.1</em></p>

## VI. Tests de résolution

Les tests ont été faits avec dig, en interrogeant directement le serveur grâce à l'option @192.168.10.1. Les options +noall +answer n'affichent que la section réponse. Un test avec nslookup termine la série.

```bash
dig @192.168.10.1 www.glsi.local +noall +answer
dig @192.168.10.1 web.glsi.local +noall +answer
dig @192.168.10.1 MX glsi.local +noall +answer
dig @192.168.10.1 NS glsi.local +noall +answer
dig @192.168.10.1 -x 192.168.10.35 +noall +answer
dig @192.168.10.1 google.com +noall +answer
nslookup client1.glsi.local 192.168.10.1
```

<p align="center"><img src="images/figure-09.png" alt="Figure 9" width="700"></p>

<p align="center"><em>Figure 9 : Résultats des tests dig et nslookup</em></p>

Tous les résultats sont conformes à la configuration :

- Résolution directe : www.glsi.local renvoie 192.168.10.35 ;
- Alias : web.glsi.local renvoie d'abord le CNAME www.glsi.local, puis l'adresse de www ;
- Messagerie et serveur de noms : le MX renvoie 10 mail.glsi.local et le NS renvoie ns1.glsi.local ;
- Résolution inverse : 192.168.10.35 donne www.glsi.local et 192.168.10.50 donne client1.glsi.local ;
- Noms extérieurs : google.com est résolu grâce aux forwarders ; son TTL de 185 secondes, plus court que celui de nos enregistrements, montre que la réponse vient d'un serveur extérieur ;
- nslookup : client1.glsi.local renvoie bien 192.168.10.50.

## VII. Remarques sur le TP fait en classe

L'historique des commandes du TP fait en classe a servi de base. En le reprenant, quelques points ont été corrigés :

- named-checkzone : la commande avait été lancée avec le nom du fichier en premier argument ; le premier argument doit être le nom de la zone, par exemple glsi.local ;
- Serial : le fichier de zone avait été modifié sans augmenter le serial ; sur un seul serveur cela passe, mais des serveurs secondaires ne verraient pas la modification ;
- Zone inverse : deux enregistrements PTR pointaient vers la même adresse ; chaque adresse n'a plus qu'un seul nom ;
- Tests : un dig interrogeait l'adresse du serveur web au lieu de celle du serveur DNS, et une commande nslookup dig contenait une faute de frappe ; ici, toutes les requêtes visent 192.168.10.1 ;
- /etc/resolv.conf : sous Ubuntu, ce fichier est géré par systemd-resolved et réécrit automatiquement ; c'est pourquoi les tests précisent le serveur à interroger plutôt que de modifier ce fichier.

## Conclusion

Ce TP a permis de mettre en place un serveur DNS BIND9 complet pour le domaine glsi.local. Le serveur fait autorité sur une zone directe et une zone inverse, et il sert de résolveur récursif au réseau interne grâce aux forwarders. La vérification systématique avec named-checkconf et named-checkzone avant chaque redémarrage évite de démarrer le service avec une erreur de syntaxe. Une suite logique serait de faire distribuer l'adresse 192.168.10.1 comme serveur DNS par le serveur DHCP Kea du TP précédent, afin que les clients du réseau interne l'utilisent automatiquement.
