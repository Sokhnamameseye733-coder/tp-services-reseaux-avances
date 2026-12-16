#!/bin/bash
# Deploiement des services de srv a partir des fichiers versionnes dans config/srv.
# Relancable : chaque etape verifie la configuration avant de redemarrer le service.
# Usage : sudo ./scripts/srv/deploy.sh          (tout sauf le verrouillage SSH)
#         sudo ./scripts/srv/deploy.sh --ssh    (active en plus la connexion par cle uniquement)
set -euo pipefail
DEPOT="$(cd "$(dirname "$0")/../.." && pwd)"
C="$DEPOT/config/srv"
ADMIN="${SUDO_USER:-sokhna}"
OPTION="${1:-}"
t(){ echo; echo "==== $* ===="; }
[ "$(id -u)" -eq 0 ] || { echo "A lancer avec sudo"; exit 1; }

t "Paquets"
apt-get install -y kea-dhcp4-server bind9 bind9utils dnsutils samba smbclient acl \
    python3-yaml xrdp openssh-server tcpdump >/dev/null
echo "OK"

t "Reseau : enp0s8 en 192.168.56.10/24"
install -m 600 "$C/netplan/60-glsi-lan.yaml" /etc/netplan/60-glsi-lan.yaml
netplan apply
ip -br a show enp0s8

t "DHCP Kea (uniquement sur enp0s8)"
systemctl disable --now isc-dhcp-server 2>/dev/null || true
install -m 644 "$C/kea/kea-dhcp4.conf" /etc/kea/kea-dhcp4.conf
kea-dhcp4 -t /etc/kea/kea-dhcp4.conf
systemctl restart kea-dhcp4-server
systemctl is-active kea-dhcp4-server

t "DNS BIND9 (glsi.lan)"
install -d -o root -g bind /etc/bind/zones
install -m 644 "$C/bind/named.conf.options" /etc/bind/named.conf.options
install -m 644 "$C/bind/named.conf.local" /etc/bind/named.conf.local
install -m 644 -g bind "$C/bind/zones/db.glsi.lan" /etc/bind/zones/db.glsi.lan
install -m 644 -g bind "$C/bind/zones/db.192.168.56" /etc/bind/zones/db.192.168.56
named-checkconf
named-checkzone glsi.lan /etc/bind/zones/db.glsi.lan
named-checkzone 56.168.192.in-addr.arpa /etc/bind/zones/db.192.168.56
systemctl restart named
systemctl is-active named

t "Samba"
install -m 644 "$C/samba/smb.conf" /etc/samba/smb.conf
[ -f /etc/samba/partages.conf ] || echo "# genere par provision.py" > /etc/samba/partages.conf
testparm -s >/dev/null
systemctl disable --now nmbd 2>/dev/null || true
systemctl enable smbd >/dev/null 2>&1
systemctl restart smbd
systemctl is-active smbd
# Les tests de cli-linux lancent smbstatus et tcpdump sur srv par SSH : seules ces commandes sont permises sans mot de passe
echo "$ADMIN ALL=(root) NOPASSWD: /usr/bin/smbstatus, /usr/bin/tcpdump" > /etc/sudoers.d/smarttech-smbstatus
chmod 440 /etc/sudoers.d/smarttech-smbstatus
visudo -cf /etc/sudoers.d/smarttech-smbstatus

t "Bureau a distance : xrdp et noVNC (nom bureau.glsi.lan)"
adduser xrdp ssl-cert >/dev/null 2>&1 || true
HOME_ADMIN="$(getent passwd "$ADMIN" | cut -d: -f6)"
[ -f "$HOME_ADMIN/.xsession" ] || { echo "xfce4-session" > "$HOME_ADMIN/.xsession"; chown "$ADMIN:" "$HOME_ADMIN/.xsession"; }
systemctl enable --now xrdp >/dev/null 2>&1
systemctl is-active xrdp
if [ -x /opt/noVNC/utils/novnc_proxy ]; then
    install -m 644 "$C/systemd/novnc.service" /etc/systemd/system/novnc.service
    systemctl daemon-reload
    systemctl enable novnc >/dev/null 2>&1
    systemctl restart novnc
    systemctl is-active novnc
else
    echo "ATTENTION : /opt/noVNC absent, service novnc non installe"
fi

t "Pare-feu (si ufw est actif)"
if ufw status 2>/dev/null | grep -q "Status: active"; then
    for regle in "22 tcp" "53 tcp" "53 udp" "67 udp" "445 tcp" "3389 tcp" "6080 tcp"; do
        set -- $regle
        ufw allow from 192.168.56.0/24 to any port "$1" proto "$2" >/dev/null
    done
    ufw status | head -n 20
else
    echo "ufw inactif"
fi

if [ "$OPTION" = "--ssh" ]; then
    t "SSH : connexion par cle uniquement"
    AK="$HOME_ADMIN/.ssh/authorized_keys"
    if [ ! -s "$AK" ]; then
        echo "REFUS : $AK est vide. Copiez d'abord les cles de PC-WIN et de cli-linux,"
        echo "sinon plus personne ne pourra se connecter."
        exit 1
    fi
    echo "Cles autorisees :"; awk '{print "  " $1, $NF}' "$AK"
    install -m 644 "$C/ssh/sshd_config.d/10-smarttech.conf" /etc/ssh/sshd_config.d/10-smarttech.conf
    sshd -t
    systemctl restart ssh
    sshd -T | grep -Ei '^(passwordauthentication|pubkeyauthentication|authenticationmethods|permitrootlogin) '
fi

t "Ports en ecoute"
ss -tulnp | grep -E ':(22|53|67|445|3389|6080) ' | awk '{print $1, $5, $7}'
echo; echo "Deploiement termine."
