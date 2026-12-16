#!/bin/bash
# Tests automatises de l'infrastructure SMARTTECH, a lancer sur cli-linux :
#     ./tests/run_tests.sh
# La matrice des droits et les mots de passe de TP sont lus sur srv par SSH (cle),
# les tests de droits sont donc generes a partir du YAML en vigueur sur srv.
# Code de sortie : 0 si tous les tests passent, 1 sinon.

SRV="${SRV:-srv.glsi.lan}"
DNS_IP="${DNS_IP:-192.168.56.10}"
SSH_USER="${SSH_USER:-$USER}"
CLI_IP="192.168.56.50"
DEPOT="$(cd "$(dirname "$0")/.." && pwd)"
RAPPORT="$DEPOT/docs/preuves/rapport-tests.txt"
TMP="$(mktemp -d)"; chmod 700 "$TMP"
trap 'rm -rf "$TMP"' EXIT
PASS=0; FAIL=0

mkdir -p "$(dirname "$RAPPORT")"
exec > >(tee "$RAPPORT") 2>&1

titre(){ echo; echo "== $* =="; }
# verifie "description" attendu(0=reussite|1=echec) commande...
verifie(){
    local desc="$1" attendu="$2"; shift 2
    "$@" >"$TMP/out" 2>&1; local rc=$?
    [ "$rc" -ne 0 ] && rc=1
    if [ "$rc" -eq "$attendu" ]; then PASS=$((PASS+1)); printf "  [OK]    %s\n" "$desc"
    else FAIL=$((FAIL+1)); printf "  [ECHEC] %s\n" "$desc"; sed 's/^/          | /' "$TMP/out" | head -n 4; fi
}
egal(){ [ "$1" = "$2" ] || { echo "obtenu : '$1', attendu : '$2'"; return 1; }; }
smb(){  # smb utilisateur partage commandes [options...]
    local u="$1" p="$2" c="$3" essai out rc; shift 3
    # une seule nouvelle tentative, uniquement si la connexion reseau a ete coupee
    for essai in 1 2; do
        out="$(smbclient -A "$TMP/auth-$u" "//$SRV/$p" -c "$c" "$@" 2>&1 </dev/null)"; rc=$?
        grep -q "NT_STATUS_CONNECTION_DISCONNECTED\|NT_STATUS_IO_TIMEOUT" <<<"$out" || break
        sleep 2
    done
    echo "$out"
    [ $rc -eq 0 ] && ! grep -q "NT_STATUS_" <<<"$out"
}

echo "Tests SMARTTECH - $(date '+%d/%m/%Y %H:%M') - $(hostname)"
IFACE="$(ip -o -4 addr show | awk '/ 192\.168\.56\./{print $2; exit}')"

titre "1. DHCP (Kea)"
verifie "adresse reservee $CLI_IP recue sur ${IFACE:-?}" 0 bash -c "ip -4 addr show '$IFACE' | grep -q 'inet $CLI_IP/24'"
verifie "serveur DNS $DNS_IP recu par DHCP" 0 bash -c "resolvectl dns '$IFACE' | grep -qw '$DNS_IP'"
verifie "domaine de recherche glsi.lan recu par DHCP" 0 bash -c "resolvectl domain '$IFACE' | grep -qw 'glsi.lan'"

titre "2. Resolutions DNS"
q(){ dig +short "$@" "@$DNS_IP" | tail -n 1; }
verifie "srv.glsi.lan -> 192.168.56.10"        0 egal "$(q srv.glsi.lan)" 192.168.56.10
verifie "pc-win.glsi.lan -> 192.168.56.1"      0 egal "$(q pc-win.glsi.lan)" 192.168.56.1
verifie "cli-linux.glsi.lan -> 192.168.56.50"  0 egal "$(q cli-linux.glsi.lan)" 192.168.56.50
verifie "fichiers.glsi.lan est un alias de srv" 0 egal "$(q fichiers.glsi.lan CNAME)" srv.glsi.lan.
verifie "bureau.glsi.lan est un alias de srv"   0 egal "$(q bureau.glsi.lan CNAME)" srv.glsi.lan.
verifie "inverse 192.168.56.10 -> srv"          0 egal "$(q -x 192.168.56.10)" srv.glsi.lan.
verifie "inverse 192.168.56.1 -> pc-win"        0 egal "$(q -x 192.168.56.1)" pc-win.glsi.lan.
verifie "inverse 192.168.56.50 -> cli-linux"    0 egal "$(q -x 192.168.56.50)" cli-linux.glsi.lan.
verifie "nom court 'bureau' resolu par le systeme" 0 getent hosts bureau

titre "3. SSH par cle uniquement"
SSHO=(-o BatchMode=yes -o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new)
verifie "connexion par cle a $SSH_USER@$SRV" 0 ssh "${SSHO[@]}" "$SSH_USER@$SRV" true
verifie "connexion par mot de passe refusee" 0 bash -c "ssh -o BatchMode=yes -o ConnectTimeout=5 -o PubkeyAuthentication=no '$SSH_USER@$SRV' true 2>&1 | grep -q 'Permission denied (publickey)'"

titre "4. Ports"
for p in 22 53 445 3389 6080; do verifie "srv : port $p ouvert" 0 nc -z -w 3 "$SRV" "$p"; done
verifie "srv : port 139 (NetBIOS) ferme" 1 nc -z -w 3 "$SRV" 139
verifie "pc-win : port 445 ouvert" 0 nc -z -w 3 pc-win.glsi.lan 445

titre "5. Configuration de securite (lue sur srv)"
param(){ ssh -n "${SSHO[@]}" "$SSH_USER@$SRV" "testparm -s --parameter-name='$1' 2>/dev/null"; }
verifie "Samba : SMB3 minimum"            0 egal "$(param 'server min protocol')" SMB3
verifie "Samba : signature obligatoire"   0 egal "$(param 'server signing')" required
verifie "Samba : aucun invite"            0 egal "$(param 'map to guest')" Never
verifie "Samba : reseau hote uniquement"  0 egal "$(param 'hosts allow')" "127.0.0.1 192.168.56.0/24"
verifie "Kea : ecoute uniquement enp0s8 (pas la carte en pont)" 0 bash -c "grep -q '\"interfaces\": \[ \"enp0s8\" \]' '$DEPOT/config/srv/kea/kea-dhcp4.conf'"

titre "6. Matrice des droits (generee depuis spec/matrice-droits.yaml de srv)"
ssh "${SSHO[@]}" "$SSH_USER@$SRV" 'cat ~/.smarttech/spec.json' > "$TMP/spec.json" 2>/dev/null
ssh "${SSHO[@]}" "$SSH_USER@$SRV" 'cat ~/.smarttech/secrets' > "$TMP/secrets" 2>/dev/null
if [ ! -s "$TMP/spec.json" ]; then
    verifie "lecture de la matrice sur srv" 0 false
else
    while IFS=: read -r u pw; do
        printf 'username = %s\npassword = %s\ndomain = SMARTTECH\n' "$u" "$pw" > "$TMP/auth-$u"
        chmod 600 "$TMP/auth-$u"
    done < "$TMP/secrets"
    echo "probe-$$" > "$TMP/fichier.txt"
    python3 - "$TMP/spec.json" > "$TMP/cas" <<'PY'
import json, sys
spec = json.load(open(sys.argv[1]))
users = spec["utilisateurs"]
noms = [u["nom"] for u in users]
for u in users:
    gs = set(u.get("groupes", []))
    for p in spec["partages"]:
        if p["nom"] == "homes":
            print(u["nom"], u["nom"], "ecriture")
            autre = noms[(noms.index(u["nom"]) + 1) % len(noms)]
            if autre != u["nom"]:
                print(u["nom"], autre, "aucun")
            continue
        droit = 0
        for a in p.get("acces", []):
            if a.get("groupe") in gs or a.get("utilisateur") == u["nom"]:
                droit = max(droit, {"lecture": 1, "ecriture": 2}[a["droit"]])
        print(u["nom"], p["nom"], ["aucun", "lecture", "ecriture"][droit])
PY
    while read -r u p d; do
        f="test-$u-$$.txt"
        case "$d" in
            ecriture)
                verifie "$u -> $p : lecture autorisee"  0 smb "$u" "$p" "ls"
                verifie "$u -> $p : ecriture autorisee" 0 smb "$u" "$p" "put $TMP/fichier.txt $f; del $f" ;;
            lecture)
                verifie "$u -> $p : lecture autorisee"  0 smb "$u" "$p" "ls"
                verifie "$u -> $p : ecriture refusee"   1 smb "$u" "$p" "put $TMP/fichier.txt $f" ;;
            aucun)
                verifie "$u -> $p : acces refuse"       1 smb "$u" "$p" "ls" ;;
        esac
    done < "$TMP/cas"
fi

titre "7. Acces invite refuse"
anon(){ out="$(smbclient "$@" -c ls 2>&1)"; local rc=$?; echo "$out"; [ $rc -eq 0 ] && ! grep -q NT_STATUS_ <<<"$out"; }
verifie "liste des partages sans compte refusee" 1 bash -c "smbclient -N -L '//$SRV' 2>&1 | grep -q 'Sharename'"
verifie "projets sans compte (anonyme) refuse"   1 anon -N "//$SRV/projets"
verifie "compte guest refuse"                    1 anon -U 'guest%' "//$SRV/projets"

titre "8. Chiffrement et protocole"
DIR_USER="$(python3 -c "import json;s=json.load(open('$TMP/spec.json'));print([u['nom'] for u in s['utilisateurs'] if 'direction' in u.get('groupes',[])][0])" 2>/dev/null)"
# Preuve par capture : un fichier contenant un mot repere est envoye sur le partage
# pendant que srv capture le trafic SMB (tcpdump). Si le mot apparait dans la capture,
# le contenu circule en clair ; s'il n'apparait pas, il est chiffre.
capture(){  # capture utilisateur partage -> nombre de paquets et de mots reperes captures
    local repere="REPERE-$$-$2" f="$TMP/doc-$2.txt" c="$TMP/cap-$2"
    for i in $(seq 1 30); do echo "$repere ligne $i"; done > "$f"
    timeout 60 ssh -n "${SSHO[@]}" "$SSH_USER@$SRV" \
        "timeout 30 sudo -n /usr/bin/tcpdump -l -n -i enp0s8 -A -s 0 'tcp port 445 and host $CLI_IP' 2>&1" > "$c" &
    local pid=$!
    # attendre que tcpdump ait vraiment demarre sur srv (au plus 20 s)
    for i in $(seq 1 40); do grep -q 'listening on' "$c" && break; sleep 0.5; done
    smb "$1" "$2" "put $f preuve-$$.txt; del preuve-$$.txt" >/dev/null
    sleep 2
    kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
    echo "paquets=$(grep -c ' IP ' "$c") repere=$(grep -c "$repere" "$c")"
}
CAP_PROJ="$(capture "$DIR_USER" projets)"
CAP_DIR="$(capture "$DIR_USER" direction)"
echo "  (capture projets : $CAP_PROJ ; capture direction : $CAP_DIR)"
verifie "projets : contenu lisible dans la capture (temoin, signature seule)" 0 bash -c "[[ '$CAP_PROJ' =~ paquets=[1-9].*repere=[1-9] ]]"
verifie "direction : contenu chiffre, illisible dans la capture"            0 bash -c "[[ '$CAP_DIR' =~ paquets=[1-9].*repere=0$ ]]"
verifie "client limite a SMB2 : connexion refusee (SMB3 minimum)" 1 smb "$DIR_USER" projets "ls" --option="client max protocol=SMB2_10"

titre "9. Partage Windows Direction monte sur cli-linux"
verifie "/mnt/direction-win est monte"              0 bash -c "ls /mnt/direction-win >/dev/null && mountpoint -q /mnt/direction-win"
verifie "montage par le nom pc-win.glsi.lan en SMB 3.1.1 chiffre" 0 bash -c "findmnt -n -o SOURCE,OPTIONS /mnt/direction-win | grep -q '//pc-win.glsi.lan/Direction' && findmnt -n -o OPTIONS /mnt/direction-win | grep -q 'vers=3.1.1' && findmnt -n -o OPTIONS /mnt/direction-win | grep -q seal"
verifie "ecriture dans le partage Windows"          0 bash -c "touch /mnt/direction-win/test-cli-$$ && rm /mnt/direction-win/test-cli-$$"
verifie "fstab utilise un fichier d'identifiants, sans mot de passe" 0 bash -c "grep -q 'credentials=/root/.smbcredentials-pcwin' /etc/fstab && ! grep -qi 'password=' /etc/fstab"
verifie "identifiants illisibles pour un utilisateur normal" 1 cat /root/.smbcredentials-pcwin

echo
echo "RESULTAT : $PASS reussi(s), $FAIL echec(s) sur $((PASS+FAIL)) tests"
[ "$FAIL" -eq 0 ]
