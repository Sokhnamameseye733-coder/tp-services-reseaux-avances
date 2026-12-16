#!/bin/bash
# Preuve du chiffrement par capture reseau (tcpdump), a lancer sur cli-linux :
#     sudo ./tests/preuve_chiffrement.sh
# Un fichier contenant un mot repere est envoye sur "projets" (signe, non chiffre),
# puis sur "direction" (chiffrement exige). On cherche ensuite ce mot dans chaque capture.
set -u
SRV="${SRV:-srv.glsi.lan}"
ADMIN="${SUDO_USER:?lancer avec sudo depuis le compte habituel}"
DEPOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$DEPOT/docs/preuves"; mkdir -p "$OUT"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
IFACE="$(ip -o -4 addr show | awk '/ 192\.168\.56\./{print $2; exit}')"
REPERE="SMARTTECH-CONFIDENTIEL-$(date +%H%M%S)"

# Compte de la direction et son mot de passe de TP, lus sur srv par SSH (cle de l'admin)
sudo -u "$ADMIN" ssh -o BatchMode=yes "$ADMIN@$SRV" 'cat ~/.smarttech/spec.json' > "$TMP/spec.json"
sudo -u "$ADMIN" ssh -o BatchMode=yes "$ADMIN@$SRV" 'cat ~/.smarttech/secrets' > "$TMP/secrets"
U="$(python3 -c "import json;s=json.load(open('$TMP/spec.json'));print([u['nom'] for u in s['utilisateurs'] if 'direction' in u.get('groupes',[])][0])")"
printf 'username = %s\npassword = %s\ndomain = SMARTTECH\n' "$U" "$(grep "^$U:" "$TMP/secrets" | cut -d: -f2-)" > "$TMP/auth"
chmod 600 "$TMP/auth"
for i in $(seq 1 50); do echo "$REPERE ligne $i"; done > "$TMP/document.txt"

capture(){  # capture partage
    tcpdump -i "$IFACE" -s 0 -U -w "$TMP/$1.pcap" host "$SRV" and port 445 2>/dev/null &
    local pid=$!; sleep 2
    smbclient -A "$TMP/auth" "//$SRV/$1" -c "put $TMP/document.txt preuve.txt; del preuve.txt" >/dev/null 2>&1
    sleep 2; kill "$pid"; wait "$pid" 2>/dev/null
    cp "$TMP/$1.pcap" "$OUT/capture-$1.pcap"
    tcpdump -A -r "$TMP/$1.pcap" 2>/dev/null | grep -c "$REPERE"
}

{
echo "Preuve du chiffrement - $(date '+%d/%m/%Y %H:%M') - interface $IFACE - compte $U"
echo "Mot repere envoye dans le fichier : $REPERE"
echo
N1=$(capture projets)
echo "AVANT - partage projets (signature seule) : mot repere trouve $N1 fois dans la capture"
N2=$(capture direction)
echo "APRES - partage direction (chiffrement exige) : mot repere trouve $N2 fois dans la capture"
echo
if [ "$N1" -gt 0 ] && [ "$N2" -eq 0 ]; then
    echo "CONCLUSION : le contenu circule en clair sur projets et chiffre sur direction."
else
    echo "CONCLUSION : resultat inattendu, verifier la configuration."
fi
echo
echo "Extrait de la capture projets (contenu lisible) :"
tcpdump -A -r "$OUT/capture-projets.pcap" 2>/dev/null | grep -m 3 "$REPERE"
echo
echo "Extrait de la capture direction (contenu chiffre, illisible) :"
tcpdump -A -r "$OUT/capture-direction.pcap" 2>/dev/null | grep -A3 -m 1 "length [0-9][0-9][0-9]" | tail -n 3
} | tee "$OUT/preuve-chiffrement.txt"
chown -R "$ADMIN:" "$OUT"
