# Liste des crafts de l'onglet Craft (exe) : ProfDB/CRAFTS.md (export de l'onglet Search de ProfDB) -> web/crafts.json
#   python crafts_json.py      (à relancer après un nouvel export de ProfDB, puis recompiler l'exe)
# Format : {"date": "...", "profs": [{"n": métier, "cats": [{"n": catégorie, "g": groupe (option), "r": [[niveau, nom, rareté,
#           idRecette, idObjet, [[idComposant, quantité], …]], …]}]}]}   (composants : ProfDB/Data/Recipes.lua)
# Groupes (métiers d'armure) : armes 1H / 2H réunies (« 2H Weapons » > Axe 2H, Mace 2H…), emplacements d'armure découpés
# par type (Blacksmithing : Helm > Plate / Mail ; Leatherworking : Helm > Mail / Leather). Type d'armure lu sur Wowhead
# (infobulle), gardé dans armor_types.json (seuls les nouveaux objets sont demandés).
import json
import os
import re
from concurrent.futures import ThreadPoolExecutor

import remote

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "..", "ProfDB", "CRAFTS.md")
REAGENTS = os.path.join(HERE, "..", "..", "ProfDB", "Data", "Recipes.lua")
OUT = os.path.join(HERE, "web", "crafts.json")
RARITY = {"Poor": 0, "Common": 1, "Uncommon": 2, "Rare": 3, "Epic": 4, "Legendary": 5}
ARMOR_CACHE = os.path.join(HERE, "armor_types.json")
GROUPED = ("Blacksmithing", "Leatherworking", "Tailoring")
WEAPON_GROUP = {"Axe 1H": "1H Weapons", "Mace 1H": "1H Weapons", "Sword 1H": "1H Weapons", "Dagger": "1H Weapons",
                "Fist Weapon": "1H Weapons", "Axe 2H": "2H Weapons", "Mace 2H": "2H Weapons", "Sword 2H": "2H Weapons",
                "Polearm": "2H Weapons", "Staff": "2H Weapons"}
ARMOR_SLOTS = ("Helm", "Shoulders", "Chest", "Bracers", "Gloves", "Belt", "Legs", "Boots")
ARMOR_SPLIT = {"Blacksmithing": ("Plate", "Mail"), "Leatherworking": ("Mail", "Leather")}


def armor_types(ids):
    """{idObjet: « Plate » / « Mail » / « Leather » / « Cloth » / ""} : cache, puis Wowhead pour les nouveaux."""
    try:
        with open(ARMOR_CACHE, encoding="utf-8") as f:
            cache = json.load(f)
    except (OSError, ValueError):
        cache = {}
    todo = [i for i in ids if str(i) not in cache]

    def fetch(i):
        try:
            tt = remote._wowhead("item", i).get("tooltip") or ""
        except Exception:
            return i, None
        m = re.search(r">(Plate|Mail|Leather|Cloth)<", tt)
        return i, m.group(1) if m else ""
    with ThreadPoolExecutor(8) as ex:
        for i, t in ex.map(fetch, todo):
            if t is not None:
                cache[str(i)] = t
    if todo:
        with open(ARMOR_CACHE, "w", encoding="utf-8") as f:
            json.dump(cache, f, ensure_ascii=False, indent=0, sort_keys=True)
        print("types d'armure : %d demandés à Wowhead" % len(todo))
    return cache


def group_cats(prof, types):
    """Catégories du métier avec leur groupe : armes 1H / 2H, emplacements d'armure découpés par type (sous-catégories
    à la suite les unes des autres, à la place de la 1re catégorie du groupe)."""
    split = ARMOR_SPLIT.get(prof["n"])
    out, groups = [], {}
    for c in prof["cats"]:
        if prof["n"] not in GROUPED:
            out.append(c)
        elif c["n"] in WEAPON_GROUP:
            g = WEAPON_GROUP[c["n"]]
            if g not in groups:
                groups[g] = []
                out.append(groups[g])
            groups[g].append(dict(c, g=g))
        elif split and c["n"] in ARMOR_SLOTS:
            by = {}
            for r in c["r"]:
                t = types.get(str(r[4])) or "Other"
                by.setdefault(t, []).append(r)
            order = list(split) + sorted(t for t in by if t not in split)
            out.append([{"n": t, "g": c["n"], "r": by[t]} for t in order if t in by])
        else:
            out.append(c)
    flat = []
    for x in out:
        flat.extend(x if isinstance(x, list) else [x])
    prof["cats"] = flat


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
    ids = sorted({r[4] for p in profs if p["n"] in ARMOR_SPLIT for c in p["cats"] if c["n"] in ARMOR_SLOTS
                  for r in c["r"] if r[4]})
    types = armor_types(ids)
    for p in profs:
        group_cats(p, types)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"date": date, "profs": profs}, f, ensure_ascii=False, separators=(",", ":"))
    n = sum(len(c["r"]) for p in profs for c in p["cats"])
    print("%s : %d métiers, %d recettes (%d Ko)" % (OUT, len(profs), n, os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    main()
