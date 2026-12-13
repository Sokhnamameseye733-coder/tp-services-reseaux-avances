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
- [VII. Compléments demandés par le cours](#vii-compléments-demandés-par-le-cours)

  - [1. Hiérarchie de l'espace de noms](#1-hiérarchie-de-lespace-de-noms)
  - [2. Journal du service](#2-journal-du-service)
  - [3. Erreur volontaire : le point final](#3-erreur-volontaire-le-point-final)
  - [4. Lecture de la sortie complète de dig](#4-lecture-de-la-sortie-complète-de-dig)
  - [5. Configuration d'un client](#5-configuration-dun-client)
- [VIII. Remarques sur le TP fait en classe](#viii-remarques-sur-le-tp-fait-en-classe)
- [Conclusion](#conclusion)

## Résumé

Ce rapport présente la mise en place d'un serveur DNS avec BIND9 sur une machine virtuelle Ubuntu 24.04. Le serveur, nommé ns1.glsi.local, fait autorité sur la zone directe glsi.local et sur la zone inverse du réseau interne 192.168.10.0/24. Il transmet les autres requêtes à des serveurs publics grâce aux forwarders. La configuration a été écrite dans un script, vérifiée avec named-checkconf et named-checkzone, puis testée avec dig et nslookup. Tous les enregistrements (A, CNAME, MX, NS et PTR) répondent correctement, et la résolution des noms extérieurs fonctionne.

## Introduction

Le DNS (Domain Name System) traduit les noms de machines en adresses IP, et inversement. Sans lui, il faudrait retenir l'adresse IP de chaque serveur. Le service fonctionne en UDP et en TCP sur le port 53. L'espace de noms est découpé en zones, et chaque zone est gérée par un ou plusieurs serveurs dits faisant autorité.

BIND9 (Berkeley Internet Name Domain) est le serveur DNS le plus utilisé sous Linux. Son service s'appelle named. Sa configuration se trouve dans /etc/bind : named.conf.options pour les options globales, named.conf.local pour la déclaration des zones, et un fichier par zone pour les enregistrements.

L'objectif du TP est de configurer un serveur DNS pour un domaine local, avec une zone directe (nom vers adresse) et une zone inverse (adresse vers nom), puis de vérifier son fonctionnement. Ce TP a été réalisé en classe sous la direction du professeur ; il est repris ici entièrement et adapté au réseau interne de mon laboratoire. Le cours prend comme exemple le domaine polytech.local ; le professeur a demandé d'utiliser glsi.local à la place.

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

## VII. Compléments demandés par le cours

Le chapitre DNS du cours demande plusieurs observations en plus de la configuration : parcourir la hiérarchie DNS réelle, lire le journal du service, provoquer une erreur, analyser la sortie complète de dig et configurer un client. Elles ont été regroupées dans un script, verif_cours.sh, qui fait une pause après chaque partie.

```bash
sudo bash verif_cours.sh 2>&1 | tee verif_cours.log
```

### 1. Hiérarchie de l'espace de noms

La racine de l'arborescence est servie par treize serveurs, nommés de a à m. Leur liste a été obtenue en interrogeant notre serveur, qui la transmet à ses forwarders.

```bash
dig @192.168.10.1 . NS +noall +answer
```

<p align="center"><img src="images/figure-10.png" alt="Figure 10" width="700"></p>

<p align="center"><em>Figure 10 : Les treize serveurs racine</em></p>

En descendant d'un niveau, six serveurs font autorité pour le domaine national .sn, hébergés au Sénégal (ns.ucad.sn, ns1.sonatel.sn, ns-pch.nic.sn) et à l'étranger (AFNIC, IRD, RIPE NCC). Leur TTL est de 3600 secondes. Le domaine esp.sn appartient à l'ESP, mais sa zone est servie par les deux serveurs de l'UCAD, dns.ucad.sn et ns.ucad.sn, avec un TTL de 21600 secondes.

```bash
dig @192.168.10.1 NS sn +noall +answer
dig @192.168.10.1 NS esp.sn +noall +answer
nslookup www.esp.sn ns.ucad.sn
```

<p align="center"><img src="images/figure-11.png" alt="Figure 11" width="700"></p>

<p align="center"><em>Figure 11 : Serveurs faisant autorité pour .sn et pour esp.sn</em></p>

L'exercice du cours consiste à obtenir une réponse faisant autorité pour www.esp.sn en interrogeant directement un serveur de la zone. Le serveur ns.ucad.sn a répondu SERVFAIL. La même requête envoyée au second serveur de la zone, dns.ucad.sn, a renvoyé l'adresse 179.237.115.52. C'est précisément l'intérêt de déclarer plusieurs serveurs de noms pour une zone : si l'un ne répond pas correctement, l'autre prend le relais.

```bash
nslookup www.esp.sn dns.ucad.sn
```

<p align="center"><img src="images/figure-12.png" alt="Figure 12" width="700"></p>

<p align="center"><em>Figure 12 : Réponse faisant autorité de dns.ucad.sn pour www.esp.sn</em></p>

### 2. Journal du service

Après un redémarrage, le journal de named confirme le chargement de chaque zone avec son numéro de série (2026121101 pour glsi.local et pour 10.168.192.in-addr.arpa), puis affiche « all zones loaded » et « running ». Les clés de la zone racine utilisées par DNSSEC sont aussi marquées comme validées.

```bash
sudo systemctl restart named
sudo journalctl -u named -n 20 --no-pager
```

<p align="center"><img src="images/figure-13.png" alt="Figure 13" width="700"></p>

<p align="center"><em>Figure 13 : Journal de named après le redémarrage</em></p>

### 3. Erreur volontaire : le point final

Pour vérifier le piège signalé dans le cours, le point final a été retiré de l'enregistrement NS, sur une copie du fichier de zone afin de ne pas toucher à la zone en service. Sans ce point, BIND considère le nom comme relatif et lui ajoute l'origine : ns1.glsi.local devient ns1.glsi.local.glsi.local. Ce nom n'ayant aucun enregistrement A, named-checkzone refuse de charger la zone.

```bash
cp /etc/bind/zones/db.glsi /tmp/db.glsi.erreur
named-checkzone glsi.local /tmp/db.glsi.erreur
```

<p align="center"><img src="images/figure-14.png" alt="Figure 14" width="700"></p>

<p align="center"><em>Figure 14 : Message d'erreur de named-checkzone sans le point final</em></p>

### 4. Lecture de la sortie complète de dig

Les tests de la partie VI n'affichaient que la section réponse. La sortie complète permet de repérer les trois éléments demandés par le cours. Pour www.glsi.local, le statut est NOERROR et les drapeaux contiennent aa (authoritative answer) : la réponse vient du serveur qui fait autorité sur la zone. L'avertissement sur .local rappelle que ce suffixe est normalement réservé au DNS multicast (mDNS) ; il est utilisé ici pour un réseau de travaux pratiques.

```bash
dig @192.168.10.1 www.glsi.local
```

<p align="center"><img src="images/figure-15.png" alt="Figure 15" width="700"></p>

<p align="center"><em>Figure 15 : Réponse faisant autorité pour www.glsi.local (drapeau aa)</em></p>

Pour un nom extérieur comme yahoo.com, le drapeau aa est absent : notre serveur ne fait pas autorité sur ce domaine, il a obtenu la réponse par ses forwarders. La première requête a pris 230 ms.

```bash
dig @192.168.10.1 yahoo.com
```

<p align="center"><img src="images/figure-16.png" alt="Figure 16" width="700"></p>

<p align="center"><em>Figure 16 : Première requête vers yahoo.com, sans drapeau aa</em></p>

La même requête répétée a pris 38 ms : la réponse vient cette fois du cache de notre serveur. Le TTL est passé de 894 à 866 secondes, ce qui montre le décompte du temps restant avant que l'entrée ne soit retirée du cache.

<p align="center"><img src="images/figure-17.png" alt="Figure 17" width="700"></p>

<p align="center"><em>Figure 17 : Deuxième requête vers yahoo.com : effet du cache</em></p>

### 5. Configuration d'un client

Le client Ubuntu-client, sur le réseau interne, a reçu par le serveur DHCP Kea son adresse réservée 192.168.10.50. Sous Ubuntu, le fichier /etc/resolv.conf est géré par systemd-resolved : le serveur DNS et le domaine de recherche ont donc été déclarés avec resolvectl, ce qui correspond aux lignes nameserver et search du cours.

```bash
ip -br a
sudo resolvectl dns enp0s3 192.168.10.1
sudo resolvectl domain enp0s3 glsi.local
resolvectl status enp0s3 | head -n 8
```

<p align="center"><img src="images/figure-18.png" alt="Figure 18" width="700"></p>

<p align="center"><em>Figure 18 : Adresse du client attribuée par Kea</em></p>

<p align="center"><img src="images/figure-19.png" alt="Figure 19" width="700"></p>

<p align="center"><em>Figure 19 : Déclaration du serveur DNS et du domaine glsi.local sur le client</em></p>

Le client résout alors www.glsi.local en 192.168.10.35 sans préciser de serveur. La requête passe par le résolveur local 127.0.0.53 de systemd-resolved, qui la transmet à 192.168.10.1 ; c'est pourquoi le drapeau aa n'apparaît pas ici, la réponse étant relayée.

```bash
dig www.glsi.local
```

<p align="center"><img src="images/figure-20.png" alt="Figure 20" width="700"></p>

<p align="center"><em>Figure 20 : Résolution de www.glsi.local depuis le client</em></p>

Grâce au domaine de recherche, le nom court web est complété en web.glsi.local, puis l'alias est suivi jusqu'à www.glsi.local (192.168.10.35). Le ping échoue avec « Destination Host Unreachable » car aucune machine ne porte réellement l'adresse 192.168.10.35 dans le laboratoire ; la résolution de nom, elle, a bien fonctionné. On note aussi que le client est affiché sous le nom client1.glsi.local, grâce à la zone inverse.

```bash
ping -c 2 web
```

<p align="center"><img src="images/figure-21.png" alt="Figure 21" width="700"></p>

<p align="center"><em>Figure 21 : Résolution du nom court web depuis le client</em></p>

## VIII. Remarques sur le TP fait en classe

L'historique des commandes du TP fait en classe a servi de base. En le reprenant, quelques points ont été corrigés :

- named-checkzone : la commande avait été lancée avec le nom du fichier en premier argument ; le premier argument doit être le nom de la zone, par exemple glsi.local ;
- Serial : le fichier de zone avait été modifié sans augmenter le serial ; sur un seul serveur cela passe, mais des serveurs secondaires ne verraient pas la modification ;
- Zone inverse : deux enregistrements PTR pointaient vers la même adresse ; chaque adresse n'a plus qu'un seul nom ;
- Tests : un dig interrogeait l'adresse du serveur web au lieu de celle du serveur DNS, et une commande nslookup dig contenait une faute de frappe ; ici, toutes les requêtes visent 192.168.10.1 ;
- /etc/resolv.conf : sous Ubuntu, ce fichier est géré par systemd-resolved et réécrit automatiquement ; le client a donc été configuré avec resolvectl (partie VII.5) plutôt qu'en modifiant ce fichier à la main.

## Conclusion

Ce TP a permis de mettre en place un serveur DNS BIND9 complet pour le domaine glsi.local. Le serveur fait autorité sur une zone directe et une zone inverse, et il sert de résolveur récursif au réseau interne grâce aux forwarders. La vérification systématique avec named-checkconf et named-checkzone avant chaque redémarrage évite de démarrer le service avec une erreur de syntaxe. Une suite logique serait de faire distribuer l'adresse 192.168.10.1 comme serveur DNS par le serveur DHCP Kea du TP précédent, afin que les clients du réseau interne l'utilisent automatiquement.
