# Liste des crafts de l'onglet Craft (exe) : ProfDB/CRAFTS.md (export de l'onglet Search de ProfDB) -> web/crafts.json
#   python crafts_json.py      (à relancer après un nouvel export de ProfDB, puis recompiler l'exe)
# Format : {"date": "...", "profs": [{"n": métier, "cats": [{"n": catégorie, "r": [[niveau, nom, rareté, idRecette, idObjet,
#           [[idComposant, quantité], …]], …]}]}]}   (composants : ProfDB/Data/Recipes.lua)
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "..", "ProfDB", "CRAFTS.md")
REAGENTS = os.path.join(HERE, "..", "..", "ProfDB", "Data", "Recipes.lua")
OUT = os.path.join(HERE, "web", "crafts.json")
RARITY = {"Poor": 0, "Common": 1, "Uncommon": 2, "Rare": 3, "Epic": 4, "Legendary": 5}


def read_reagents():
    """Composants par recette, tirés de ProfDB/Data/Recipes.lua : [recette]="métier,…,objet,quantité|objet:qté;objet:qté"."""
    out = {}
    if not os.path.exists(REAGENTS):
        return out
    with open(REAGENTS, encoding="utf-8") as f:
        for m in re.finditer(r'^\[(\d+)\]="[^|"]*\|([^"]*)"', f.read(), re.M):
            mats = []
            for part in filter(None, m.group(2).split(";")):
                item, _, qty = part.partition(":")
                q = float(qty or 1)
                mats.append([int(item), int(q) if q == int(q) else q])
            out[int(m.group(1))] = mats
    return out


def main():
    profs, prof, cat, date = [], None, None, ""
    reagents = read_reagents()
    with open(SRC, encoding="utf-8") as f:
        for line in f:
            line = line.rstrip("\n")
            m = re.match(r"^Export du (.+?) \(", line)
            if m:
                date = m.group(1)
            if line.startswith("## ") and line[3:] != "Sommaire":
                prof = {"n": line[3:].strip(), "cats": []}
                profs.append(prof)
                cat = None
            elif line.startswith("### ") and prof:
                cat = {"n": re.sub(r"\s*\(\d+\)\s*$", "", line[4:]).strip(), "r": []}
                prof["cats"].append(cat)
            elif line.startswith("|") and cat is not None:
                cells = [c.strip() for c in line.strip("|").split("|")]
                if len(cells) < 5 or cells[1] in ("Recette", "---") or not (cells[0].isdigit() or cells[0] == ""):
                    continue      # en-tête / séparateur ; niveau vide = recette sans niveau connu
                lvl, name, rar, rid, iid = cells[:5]
                rid = int(rid) if rid.isdigit() else 0
                cat["r"].append([int(lvl) if lvl.isdigit() else 0, name, RARITY.get(rar, 1 if iid else -1), rid,
                                 int(iid) if iid.isdigit() else 0, reagents.get(rid, [])])
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"date": date, "profs": profs}, f, ensure_ascii=False, separators=(",", ":"))
    n = sum(len(c["r"]) for p in profs for c in p["cats"])
    print("%s : %d métiers, %d recettes (%d Ko)" % (OUT, len(profs), n, os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    main()
