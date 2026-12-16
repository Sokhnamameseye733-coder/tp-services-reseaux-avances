#!/usr/bin/env python3
"""Provisionnement de SMARTTECH a partir de spec/matrice-droits.yaml.

Cree ou met a jour : groupes, utilisateurs Linux, comptes Samba, dossiers
partages (droits Unix + ACL) et le fichier /etc/samba/partages.conf.
Relancable sans erreur ni doublon : chaque action verifie d'abord l'etat existant.

Usage (sur srv) : sudo ./scripts/srv/provision.py [--spec chemin.yaml]
Aucun mot de passe n'est stocke dans le depot : ils sont lus (ou generes)
dans /etc/smarttech/secrets (droits 600, hors du depot).
"""
import argparse, grp, json, os, pwd, secrets, shutil, subprocess, sys
import yaml

DEPOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SECRETS = "/etc/smarttech/secrets"
GERES = "/etc/smarttech/utilisateurs-geres"
PARTAGES_CONF = "/etc/samba/partages.conf"
DROITS = {"ecriture": 2, "lecture": 1}


def run(cmd, entree=None, verifier=True):
    r = subprocess.run(cmd, input=entree, text=True, capture_output=True)
    if verifier and r.returncode != 0:
        sys.exit(f"ERREUR : {' '.join(cmd)}\n{r.stderr.strip()}")
    return r


def info(etat, objet):
    print(f"  [{etat:<11}] {objet}")


def charger_spec(chemin):
    with open(chemin, encoding="utf-8") as f:
        spec = yaml.safe_load(f)
    groupes = [g["nom"] for g in spec.get("groupes", [])]
    for u in spec.get("utilisateurs", []):
        for g in u.get("groupes", []):
            if g not in groupes:
                sys.exit(f"ERREUR : {u['nom']} est dans le groupe inconnu {g}")
    for p in spec.get("partages", []):
        for a in p.get("acces", []):
            if a.get("droit") not in DROITS:
                sys.exit(f"ERREUR : droit inconnu dans le partage {p['nom']} : {a.get('droit')}")
    return spec


def lire_secrets():
    mdp = {}
    if os.path.exists(SECRETS):
        for ligne in open(SECRETS, encoding="utf-8"):
            if ":" in ligne:
                u, p = ligne.rstrip("\n").split(":", 1)
                mdp[u] = p
    return mdp


def ecrire_secrets(mdp):
    os.makedirs(os.path.dirname(SECRETS), mode=0o700, exist_ok=True)
    with open(SECRETS, "w", encoding="utf-8") as f:
        for u, p in sorted(mdp.items()):
            f.write(f"{u}:{p}\n")
    os.chmod(SECRETS, 0o600)


def groupes(spec):
    print("Groupes")
    for g in spec["groupes"]:
        try:
            grp.getgrnam(g["nom"])
            info("deja present", g["nom"])
        except KeyError:
            run(["groupadd", g["nom"]])
            info("cree", g["nom"])


def utilisateurs(spec, mdp):
    print("Utilisateurs")
    geres = [g["nom"] for g in spec["groupes"]]
    for u in spec["utilisateurs"]:
        nom = u["nom"]
        try:
            pwd.getpwnam(nom)
            info("deja present", nom)
        except KeyError:
            run(["useradd", "-m", "-s", "/usr/sbin/nologin", "-c", "SMARTTECH", nom])
            info("cree", nom)
        os.chmod(pwd.getpwnam(nom).pw_dir, 0o700)
        voulus = set(u.get("groupes", []))
        for g in geres:
            membres = grp.getgrnam(g).gr_mem
            if g in voulus and nom not in membres:
                run(["gpasswd", "-a", nom, g])
                info("ajoute", f"{nom} -> {g}")
            elif g not in voulus and nom in membres:
                run(["gpasswd", "-d", nom, g])
                info("retire", f"{nom} -> {g}")
        # Compte Samba
        nouveau = nom not in mdp
        if nouveau:
            mdp[nom] = secrets.token_urlsafe(12)
            ecrire_secrets(mdp)
            info("mdp genere", f"{nom} (dans {SECRETS})")
        existe = run(["pdbedit", "-L", "-u", nom], verifier=False).returncode == 0
        if not existe:
            run(["smbpasswd", "-a", "-s", nom], entree=f"{mdp[nom]}\n{mdp[nom]}\n")
            info("samba cree", nom)
        elif nouveau:
            run(["smbpasswd", "-s", nom], entree=f"{mdp[nom]}\n{mdp[nom]}\n")
            info("samba mdp", f"{nom} (resynchronise)")
        else:
            info("samba ok", nom)
        run(["smbpasswd", "-e", nom])
    # Comptes retires de la matrice : desactives (jamais supprimes)
    anciens = set(open(GERES).read().split()) if os.path.exists(GERES) else set()
    actuels = {u["nom"] for u in spec["utilisateurs"]}
    for nom in sorted(anciens - actuels):
        if run(["pdbedit", "-L", "-u", nom], verifier=False).returncode == 0:
            run(["smbpasswd", "-d", nom])
            info("desactive", nom)
    with open(GERES, "w") as f:
        f.write("\n".join(sorted(actuels)) + "\n")


def acl_partage(p):
    chemin = p["chemin"]
    if not os.path.isdir(chemin):
        os.makedirs(chemin)
        info("cree", chemin)
    else:
        info("deja present", chemin)
    ecrivains = [a["groupe"] for a in p["acces"] if "groupe" in a and a["droit"] == "ecriture"]
    proprio_grp = ecrivains[0] if ecrivains else "root"
    shutil.chown(chemin, "root", proprio_grp)
    os.chmod(chemin, 0o2770)
    run(["setfacl", "-b", chemin])
    for a in p["acces"]:
        perm = "rwx" if a["droit"] == "ecriture" else "rx"
        cible = f"g:{a['groupe']}" if "groupe" in a else f"u:{a['utilisateur']}"
        run(["setfacl", "-R", "-m", f"{cible}:{perm}", chemin])
        run(["setfacl", "-R", "-d", "-m", f"{cible}:{perm}", chemin])


def section_samba(p):
    def ref(a):
        return f"@{a['groupe']}" if "groupe" in a else a["utilisateur"]
    tous = [ref(a) for a in p["acces"]]
    ecriture = [ref(a) for a in p["acces"] if a["droit"] == "ecriture"]
    lignes = [f"[{p['nom']}]",
              f"   comment = {p.get('description', p['nom'])}",
              f"   path = {p['chemin']}",
              f"   valid users = {' '.join(tous)}",
              f"   write list = {' '.join(ecriture)}" if ecriture else "   write list =",
              "   read only = yes",
              "   guest ok = no",
              "   browseable = yes",
              "   create mask = 0660",
              "   directory mask = 2770"]
    if p.get("chiffrement") == "obligatoire":
        lignes.append("   smb encrypt = required")
    return "\n".join(lignes)


def partages(spec):
    print("Partages")
    sections = ["# Fichier genere par scripts/srv/provision.py - ne pas modifier a la main"]
    for p in spec["partages"]:
        if p["nom"] == "homes":
            info("ok", "homes (defini dans smb.conf)")
            continue
        acl_partage(p)
        sections.append(section_samba(p))
    contenu = "\n\n".join(sections) + "\n"
    ancien = open(PARTAGES_CONF).read() if os.path.exists(PARTAGES_CONF) else ""
    with open(PARTAGES_CONF, "w") as f:
        f.write(contenu)
    copie = os.path.join(DEPOT, "config", "srv", "samba", "partages.conf")
    with open(copie, "w") as f:
        f.write(contenu)
    r = run(["testparm", "-s"], verifier=False)
    if r.returncode != 0:
        sys.exit("ERREUR : testparm refuse la configuration\n" + r.stderr)
    if contenu != ancien:
        run(["smbcontrol", "smbd", "reload-config"], verifier=False)
        info("recharge", "configuration Samba")
    else:
        info("inchange", PARTAGES_CONF)


def publier_pour_tests(spec, mdp):
    """Copie la matrice (JSON) et les mots de passe de TP dans le compte
    d'administration, pour que cli-linux les lise par SSH (cle uniquement)."""
    admin = os.environ.get("SUDO_USER") or "sokhna"
    dossier = os.path.join(pwd.getpwnam(admin).pw_dir, ".smarttech")
    os.makedirs(dossier, mode=0o700, exist_ok=True)
    with open(os.path.join(dossier, "spec.json"), "w") as f:
        json.dump(spec, f, indent=1)
    s = os.path.join(dossier, "secrets")
    with open(s, "w") as f:
        for u, p in sorted(mdp.items()):
            f.write(f"{u}:{p}\n")
    os.chmod(s, 0o600)
    for fic in (dossier, s, os.path.join(dossier, "spec.json")):
        shutil.chown(fic, admin, admin)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--spec", default=os.path.join(DEPOT, "spec", "matrice-droits.yaml"))
    args = ap.parse_args()
    if os.geteuid() != 0:
        sys.exit("A lancer avec sudo")
    spec = charger_spec(args.spec)
    os.makedirs(os.path.dirname(SECRETS), mode=0o700, exist_ok=True)
    mdp = lire_secrets()
    groupes(spec)
    utilisateurs(spec, mdp)
    ecrire_secrets(mdp)
    partages(spec)
    publier_pour_tests(spec, mdp)
    print("Provisionnement termine.")


if __name__ == "__main__":
    main()
