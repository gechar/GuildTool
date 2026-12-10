# Signe les fichiers d'une version (Ed25519) et écrit Cloud/public/version.json avec leurs signatures.
#   python sign_release.py            (après la compilation de l'exe et package_addon.py, avant la release GitHub)
# Clé privée : %USERPROFILE%\.guildtool\release_signing.key (jamais dans le dépôt ni dans le dossier du jeu ; à
# sauvegarder hors ligne : sans elle, plus aucune mise à jour ne serait acceptée par les exe déjà installés).
import base64
import datetime
import json
import os
import re

import ed25519

BRIDGE = os.path.dirname(os.path.abspath(__file__))
PUBLIC = os.path.join(os.path.dirname(BRIDGE), "Cloud", "public")
KEY = os.path.join(os.path.expanduser("~"), ".guildtool", "release_signing.key")
FILES = ("GuildTool.exe", "GuildToolSync.exe", "GuildTool_ADDON.zip")


def main():
    src = open(os.path.join(BRIDGE, "app.py"), encoding="utf-8").read()
    version = re.search(r'^APP_VERSION = "([^"]+)"', src, re.M).group(1)
    pub = re.search(r'^RELEASE_PUBKEY = "([0-9a-f]{64})"', src, re.M).group(1)
    sk = bytes.fromhex(open(KEY).read().strip())
    if ed25519.public_key(sk).hex() != pub:
        raise SystemExit("The signing key does not match RELEASE_PUBKEY of app.py")
    sigs = {}
    for name in FILES:
        path = os.path.join(PUBLIC, name)
        data = open(path, "rb").read()
        sig = ed25519.sign(sk, ed25519.release_message(name, version, data))
        assert ed25519.verify(bytes.fromhex(pub), ed25519.release_message(name, version, data), sig)
        sigs[name] = base64.b64encode(sig).decode()
        print("signed %s (%.1f MB)" % (name, len(data) / 1048576))
    out = {"version": version, "date": datetime.date.today().isoformat(), "file": "GuildTool.exe", "sig": sigs}
    with open(os.path.join(PUBLIC, "version.json"), "w", encoding="utf-8") as f:
        json.dump(out, f, indent=1)
    print("version.json", version)


if __name__ == "__main__":
    main()
