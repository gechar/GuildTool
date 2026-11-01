# Ordre des talents de WoWSims Forever (https://www.wowsims.com/forever/) -> web/wsimsref.js
# « talentsString » de leur JSON : un chiffre par talent, dans l'ordre de leurs arbres (ui/sim/talents/trees/<classe>.json),
# arbres séparés par « - ». Relancer ce script quand WoWSims change ses arbres : python wsims_talents.py
import json
import os
import urllib.request

URL = "https://raw.githubusercontent.com/wowsims/forever/master/ui/sim/talents/trees/%s.json"
CLASSES = ["warrior", "paladin", "druid", "priest", "shaman", "rogue", "hunter", "mage", "warlock"]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "web", "wsimsref.js")


def main():
    table = {}
    for c in CLASSES:
        with urllib.request.urlopen(URL % c, timeout=30) as r:
            trees = json.load(r)
        table[c.upper()] = [[t["spellId"] for t in tree["talents"]] for tree in trees]
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write('"use strict";\n// Généré par Bridge/wsims_talents.py (arbres de WoWSims Forever) : ne pas modifier à la main.\n'
                "// WS_TALENTS[classe] = 3 arbres, n° de sort du rang 1 de chaque talent dans l'ordre de « talentsString ».\n")
        f.write("const WS_TALENTS = %s;\n" % json.dumps(table, separators=(",", ":")))
    print(OUT, sum(len(t) for v in table.values() for t in v), "talents")


if __name__ == "__main__":
    main()
