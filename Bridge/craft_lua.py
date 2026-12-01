# Liste des crafts de l'onglet Craft de l'addon : web/crafts.json (export de ProfDB) -> CraftData.lua (ns.CRAFTS)
#   python craft_lua.py      (lancé aussi par package_addon.py ; après un nouveau crafts.json : relancer)
# Recette : { niveau, nom, qualité (-1 = sort), n° de sort, n° de l'objet fabriqué (0 = aucun), { objet, nombre, … } }
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "web", "crafts.json")
OUT = os.path.join(os.path.dirname(HERE), "CraftData.lua")


def q(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def num(v):
    try:
        return str(int(v))
    except (TypeError, ValueError):
        return "0"


def build():
    d = json.load(open(SRC, encoding="utf-8"))
    out = ["-- Écrit par Bridge/craft_lua.py depuis web/crafts.json (ProfDB). Ne pas modifier à la main.",
           "local _, ns = ...",
           "ns.CRAFTS = { date = %s, profs = {" % q(d.get("date") or "")]
    for p in d.get("profs") or []:
        out.append("{ n = %s, cats = {" % q(p["n"]))
        for c in p.get("cats") or []:
            rows = []
            for r in c.get("r") or []:
                mats = ",".join("%s,%s" % (num(m[0]), num(m[1])) for m in (r[5] if len(r) > 5 and r[5] else []))
                rows.append("{%s,%s,%s,%s,%s,{%s}}" % (num(r[0]), q(r[1]), num(r[2]), num(r[3]), num(r[4]), mats))
            g = (", g = %s" % q(c["g"])) if c.get("g") else ""
            out.append("{ n = %s%s, r = {\n%s\n} }," % (q(c["n"]), g, ",\n".join(rows)))
        out.append("} },")
    out.append("} }")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    return OUT


if __name__ == "__main__":
    print(build(), "%.1f KB" % (os.path.getsize(build()) / 1024))
