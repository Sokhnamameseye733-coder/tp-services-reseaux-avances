#!/bin/bash
# Preparation de cli-linux : paquets, nom d'hote et montage permanent du partage
# Windows Direction par le nom pc-win.glsi.lan.
# Usage : sudo ./scripts/cli/setup-client.sh
set -euo pipefail
[ "$(id -u)" -eq 0 ] || { echo "A lancer avec sudo"; exit 1; }
DEPOT="$(cd "$(dirname "$0")/../.." && pwd)"
CRED=/root/.smbcredentials-pcwin
POINT=/mnt/direction-win

echo "== Paquets (necessite un acces Internet temporaire) =="
if ! command -v smbclient >/dev/null || ! command -v mount.cifs >/dev/null; then
    apt-get update
    apt-get install -y smbclient cifs-utils dnsutils netcat-openbsd tcpdump python3
fi

echo "== Nom d'hote =="
hostnamectl set-hostname cli-linux
hostname

echo "== Identifiants du partage Windows (hors du depot, droits 600) =="
if [ ! -f "$CRED" ]; then
    read -rp "Utilisateur Windows du partage Direction : " WU
    read -rsp "Mot de passe : " WP; echo
    umask 077
    printf 'username=%s\npassword=%s\n' "$WU" "$WP" > "$CRED"
fi
chown root:root "$CRED"; chmod 600 "$CRED"
ls -l "$CRED"

echo "== Montage permanent =="
mkdir -p "$POINT"
LIGNE="$(grep -v '^#' "$DEPOT/config/cli/fstab-direction.txt" | grep .)"
grep -q "$POINT" /etc/fstab || echo "$LIGNE" >> /etc/fstab
systemctl daemon-reload
mount -a
ls -la "$POINT"
findmnt "$POINT"
