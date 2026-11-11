# Référence des arbres de talents de WoW Forever, tirée du calculateur de Wowhead :
#   python talents_ref.py   ->   web/talentref.js (appli) et ../TalentRef.lua (addon)
# Pour chaque classe : les 3 arbres dans l'ordre de la fenêtre de talents (nom, icône de spé) et, par n° de sort
# de talent, sa place (arbre, rangée, colonne), son nombre de rangs et le talent prérequis (flèche). Sert à placer les talents relevés en
# jeu (le jeu garde des nœuds fantômes hors de la grille) et à dessiner les flèches. Appli seulement (TALENT_TIPS) :
# nom, icône et description de chaque rang de chaque talent, pour les infobulles.
# Relancer après une mise à jour des talents de Forever chez Wowhead, puis recompiler / repackager.
import json
import os
import re
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
PAGE = "https://www.wowhead.com/forever/talent-calc/priest"
UA = {"User-Agent": "Mozilla/5.0"}

# arbre Wowhead -> (classe, rang dans la fenêtre de talents, nom affiché, icône de spé)
TREES = {
    "WarriorArms": ("WARRIOR", 1, "Arms", "ability_warrior_savageblow"),
    "WarriorFury": ("WARRIOR", 2, "Fury", "ability_warrior_innerrage"),
    "WarriorProtection": ("WARRIOR", 3, "Protection", "ability_warrior_defensivestance"),
    "PaladinHoly": ("PALADIN", 1, "Holy", "spell_holy_holybolt"),
    "PaladinProtection": ("PALADIN", 2, "Protection", "spell_holy_devotionaura"),
    "PaladinCombat": ("PALADIN", 3, "Retribution", "spell_holy_auraoflight"),
    "HunterBeastMastery": ("HUNTER", 1, "Beast Mastery", "ability_hunter_bestialdiscipline"),
    "HunterMarksmanship": ("HUNTER", 2, "Marksmanship", "ability_hunter_focusedaim"),
    "HunterSurvival": ("HUNTER", 3, "Survival", "ability_hunter_swiftstrike"),
    "RogueAssassination": ("ROGUE", 1, "Assassination", "ability_rogue_eviscerate"),
    "RogueCombat": ("ROGUE", 2, "Combat", "ability_backstab"),
    "RogueSubtlety": ("ROGUE", 3, "Subtlety", "ability_stealth"),
    "PriestDiscipline": ("PRIEST", 1, "Discipline", "spell_holy_wordfortitude"),
    "PriestHoly": ("PRIEST", 2, "Holy", "spell_holy_guardianspirit"),
    "PriestShadow": ("PRIEST", 3, "Shadow", "spell_shadow_shadowwordpain"),
    "ShamanElementalCombat": ("SHAMAN", 1, "Elemental", "spell_nature_lightning"),
    "ShamanEnhancement": ("SHAMAN", 2, "Enhancement", "spell_nature_lightningshield"),
    "ShamanRestoration": ("SHAMAN", 3, "Restoration", "spell_nature_magicimmunity"),
    "MageArcane": ("MAGE", 1, "Arcane", "spell_holy_magicalsentry"),
    "MageFire": ("MAGE", 2, "Fire", "spell_fire_firebolt02"),
    "MageFrost": ("MAGE", 3, "Frost", "spell_frost_frostbolt02"),
    "WarlockCurses": ("WARLOCK", 1, "Affliction", "spell_shadow_deathcoil"),
    "WarlockSummoning": ("WARLOCK", 2, "Demonology", "spell_shadow_metamorphosis"),
    "WarlockDestruction": ("WARLOCK", 3, "Destruction", "spell_shadow_rainoffire"),
    "DruidBalance": ("DRUID", 1, "Balance", "spell_nature_starfall"),
    "DruidFeralCombat": ("DRUID", 2, "Feral", "ability_racial_bearform"),
    "DruidRestoration": ("DRUID", 3, "Restoration", "spell_nature_healingtouch"),
}


def fetch(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return r.read().decode("utf-8")


def load():
    page = fetch(PAGE)
    url = re.search(r"https://nether\.wowhead\.com/forever/data/talents-classic\?[^\"'\s]+", page).group(0)
    js = fetch(url)
    m = re.search(r'WH\.setPageData\("wow\.talentCalcClassic\.classicplus\.data",', js)
    data, _ = json.JSONDecoder().raw_decode(js, m.end())
    return data


def build(data):
    names = {k: v["description"] for k, v in data["trees"].items()}
    out, tips = {}, {}
    for tid, talents in data["talents"].items():
        cls, idx, tname, icon = TREES[names[tid]]
        c = out.setdefault(cls, {"trees": [None, None, None], "s": {}})
        c["trees"][idx - 1] = [tname, icon]
        byId = {str(t["id"]): t for t in talents.values()}
        for t in talents.values():
            req = None
            for r in t.get("requires") or []:
                rt = byId.get(str(r.get("id")))
                if rt:
                    req = [rt["row"] + 1, rt["col"] + 1]
            # nom, icône et description de chaque rang (texte seul : sans commentaires ni balises HTML)
            descs = [" ".join(re.sub(r"<!--.*?-->|<[^>]+>", "", t["descriptions"][k]).split())
                     for k in sorted(t.get("descriptions") or {}, key=int)]
            for s in sorted(set(t["ranks"])):
                c["s"][str(s)] = [idx, t["row"] + 1, t["col"] + 1, len(t["ranks"])] + (req or [])
                tips[str(s)] = [t["name"], t["icon"], descs]
    return out, tips


def write_js(ref, tips):
    path = os.path.join(HERE, "web", "talentref.js")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write('"use strict";\n// Généré par Bridge/talents_ref.py (calculateur Wowhead Forever) : ne pas modifier à la main.\n')
        f.write("// TALENT_REF[classe] = { trees: [[nom, icône]] x3, s: { n° de sort: [arbre, rangée, colonne, rangs, rangée et colonne du prérequis] } }\n")
        f.write("const TALENT_REF = " + json.dumps(ref, separators=(",", ":"), sort_keys=True) + ";\n")
        f.write("// TALENT_TIPS[n° de sort] = [nom, icône, [description de chaque rang]] : infobulles des talents, à jour avec les arbres\n")
        f.write("const TALENT_TIPS = " + json.dumps(tips, separators=(",", ":"), sort_keys=True, ensure_ascii=False) + ";\n")
    return path


def write_lua(ref):
    path = os.path.join(os.path.dirname(HERE), "TalentRef.lua")
    lines = ["-- Généré par Bridge/talents_ref.py (calculateur Wowhead Forever) : ne pas modifier à la main.",
             "-- ns.TALENT_REF[classe] = { trees = { {nom, icône} x3 }, s = { [n° de sort] = { arbre, rangée, colonne, rangs, rangée et colonne du prérequis } } }",
             "local _, ns = ...", "ns.TALENT_REF = {"]
    for cls in sorted(ref):
        c = ref[cls]
        trees = ", ".join('{ "%s", "%s" }' % (n, i) for n, i in c["trees"])
        lines.append("    %s = { trees = { %s }, s = {" % (cls, trees))
        for s in sorted(c["s"], key=int):
            lines.append("        [%s] = { %s }," % (s, ", ".join(str(v) for v in c["s"][s])))
        lines.append("    } },")
    lines.append("}")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    return path


if __name__ == "__main__":
    ref, tips = build(load())
    print(write_js(ref, tips))
    print(write_lua(ref))
    print({c: len(v["s"]) for c, v in ref.items()})
