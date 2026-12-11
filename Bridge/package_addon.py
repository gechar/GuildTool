# Fabrique GuildTool.zip (CurseForge / partage) : l'addon seul, sans l'exe ni les données de la guilde.
#   python package_addon.py   ->   Cloud/public/GuildTool.zip
# Exclus : Bridge/ et Cloud/ (exe, serveur), le résumé, les images propres à la guilde (cartes d'assigns, images de
# raid recadrées, fond de fenêtre perso) que l'exe télécharge et réécrit lui-même. Import.lua est remplacé par un
# fichier vide (le vrai contient les compos, events et liaisons de la guilde ; l'exe le réécrit au 1er Sync).
import os
import re
import shutil
import zipfile

ADDON = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ADDON, "Cloud", "public", "GuildTool.zip")

# images fournies avec l'addon (référencées par le code), tout le reste de media/ vient de l'exe
MEDIA = {
    "assign_icon.tga", "disc.tga", "fade_right.tga", "tri.tga", "history.tga", "eye.tga", "eye_off.tga", "palette.tga", "helmet.tga", "gear.tga", "broom.tga", "bench.tga", "sync.tga", "bg_tlc.tga", "bg_tlc_blur.tga", "checkall.tga", "menu_dice.tga", "menu_noentry.tga", "menu_trophy.tga", "menu_disenchant.tga", "menu_coin.tga", "fullscreen_in.tga", "fullscreen_out.tga", "tab_calendar.tga", "tab_comps.tga", "tab_members.tga", "tab_craft.tga", "minimap.tga",
    "role_tank.tga", "role_healer.tga", "role_melee.tga", "role_ranged.tga", "transfer.tga", "hourglass.tga",
    "Figtree-Regular.ttf", "Figtree-SemiBold.ttf", "Figtree-Bold.ttf",
    "bg_barrow.tga", "bg_barrow_blur.tga", "bg_hyjal.tga", "bg_hyjal_blur.tga", "bg_hyjal_fade.tga",
    "bg_ony.tga", "bg_ony_blur.tga", "bg_ony_fade.tga",
}
# version de l'addon = APP_VERSION de l'exe, écrite dans le .toc du zip : l'exe compare et met l'addon à jour
APP_VERSION = re.search(r'^APP_VERSION = "([^"]+)"', open(os.path.join(ADDON, "Bridge", "app.py"), encoding="utf-8").read(), re.M).group(1)
EMPTY_IMPORT = "-- Written by Guild Tool (.exe) on each Sync. Do not edit.\nGuildToolImport = nil\n"


DATA = "GuildTool_Data"
DATA_SRC = os.path.join(ADDON, "DataAddon")          # ses fichiers propres (le reste vient de l'addon complet)
DATA_SHARED = ("Locale.lua", "Comm.lua", "Identity.lua")
DATA_EMPTY_IMPORT = "-- Written by Guild Tool (.exe) on each Sync. Do not edit.\nGuildToolDataImport = nil\n"


def data_files():
    """{nom: contenu} de l'addon léger : .toc (version de l'exe), DataCore.lua, fichiers partagés de l'addon complet."""
    out = {}
    for name in sorted(os.listdir(DATA_SRC)):
        text = open(os.path.join(DATA_SRC, name), encoding="utf-8").read()
        if name.endswith(".toc"):
            text = re.sub(r"^## Version:.*$", "## Version: " + APP_VERSION, text, flags=re.M)
        out[name] = text
    for name in DATA_SHARED:
        out[name] = open(os.path.join(ADDON, name), encoding="utf-8").read()
    return out


def build_data():
    """AddOns/GuildTool_Data (développement : fichiers à jour, Import.lua gardé) et Cloud/public/GuildTool_Data.zip."""
    files = data_files()
    dev = os.path.join(os.path.dirname(ADDON), DATA)
    os.makedirs(dev, exist_ok=True)
    for name, text in files.items():
        with open(os.path.join(dev, name), "w", encoding="utf-8", newline="") as f:
            f.write(text)
    if not os.path.exists(os.path.join(dev, "Import.lua")):
        with open(os.path.join(dev, "Import.lua"), "w", encoding="utf-8") as f:
            f.write(DATA_EMPTY_IMPORT)
    out = os.path.join(os.path.dirname(OUT), DATA + ".zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name, text in files.items():
            z.writestr(DATA + "/" + name, text)
        z.writestr(DATA + "/Import.lua", DATA_EMPTY_IMPORT)
    print("%s  (%.1f KB)" % (out, os.path.getsize(out) / 1024))


LC = "GuildTool_LC"
LC_SRC = os.path.join(ADDON, "LCAddon")              # /tlc : Loot.lua, SoftRes.lua, LCCore.lua, .toc
LC_SHARED = ("Data.lua", "Locale.lua", "UI.lua")     # copiés de l'addon complet
LC_MEDIA = ("Figtree-Regular.ttf", "Figtree-SemiBold.ttf", "Figtree-Bold.ttf", "tri.tga", "history.tga", "bg_tlc.tga",
            "bg_tlc_blur.tga", "gear.tga", "palette.tga", "menu_coin.tga", "menu_dice.tga", "menu_disenchant.tga",
            "menu_noentry.tga", "menu_trophy.tga", "role_tank.tga", "role_healer.tga", "role_melee.tga", "role_ranged.tga", "hourglass.tga")
LC_EMPTY_IMPORT = "-- Written by Guild Tool (.exe) on each Sync. Do not edit.\nGuildToolLCImport = nil\n"


def lc_files():
    """{nom: contenu} de GuildTool_LC ; images cherchées dans son propre dossier media."""
    out = {}
    for name in sorted(os.listdir(LC_SRC)):
        out[name] = open(os.path.join(LC_SRC, name), encoding="utf-8").read()
    for name in LC_SHARED:
        out[name] = open(os.path.join(ADDON, name), encoding="utf-8").read()
    for name, text in out.items():
        if name.endswith(".toc"):
            text = re.sub(r"^## Version:.*$", "## Version: " + APP_VERSION, text, flags=re.M)
        out[name] = text.replace("Interface\\\\AddOns\\\\GuildTool\\\\media\\\\", "Interface\\\\AddOns\\\\GuildTool_LC\\\\media\\\\")
    return out


def build_lc():
    """AddOns/GuildTool_LC (développement : fichiers à jour, Import.lua gardé) et Cloud/public/GuildTool_LC.zip."""
    files = lc_files()
    dev = os.path.join(os.path.dirname(ADDON), LC)
    os.makedirs(os.path.join(dev, "media"), exist_ok=True)
    for name, text in files.items():
        with open(os.path.join(dev, name), "w", encoding="utf-8", newline="") as f:
            f.write(text)
    media = os.path.join(ADDON, "media")
    for name in LC_MEDIA:
        shutil.copyfile(os.path.join(media, name), os.path.join(dev, "media", name))
    # images de spé (icônes des réactions) : aussi dans /tlc seul
    specs = os.path.join(media, "specs")
    os.makedirs(os.path.join(dev, "media", "specs"), exist_ok=True)
    for name in os.listdir(specs):
        shutil.copyfile(os.path.join(specs, name), os.path.join(dev, "media", "specs", name))
    if not os.path.exists(os.path.join(dev, "Import.lua")):
        with open(os.path.join(dev, "Import.lua"), "w", encoding="utf-8") as f:
            f.write(LC_EMPTY_IMPORT)
    out = os.path.join(os.path.dirname(OUT), LC + ".zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name, text in files.items():
            z.writestr(LC + "/" + name, text)
        z.writestr(LC + "/Import.lua", LC_EMPTY_IMPORT)
        for name in LC_MEDIA:
            z.write(os.path.join(media, name), LC + "/media/" + name)
        for name in sorted(os.listdir(os.path.join(media, "specs"))):
            z.write(os.path.join(media, "specs", name), LC + "/media/specs/" + name)
    print("%s  (%.1f KB)" % (out, os.path.getsize(out) / 1024))


def main():
    # liste des crafts de l'onglet Craft (CraftData.lua) refaite depuis web/crafts.json
    import craft_lua
    craft_lua.build()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name in sorted(os.listdir(ADDON)):
            path = os.path.join(ADDON, name)
            if name == "Import.lua":
                z.writestr("GuildTool/Import.lua", EMPTY_IMPORT)
            elif name.endswith(".toc"):
                toc = open(path, encoding="utf-8").read()
                z.writestr("GuildTool/" + name, re.sub(r"^## Version:.*$", "## Version: " + APP_VERSION, toc, flags=re.M))
            elif os.path.isfile(path) and name.endswith(".lua"):
                z.write(path, "GuildTool/" + name)
        media = os.path.join(ADDON, "media")
        for name in sorted(MEDIA):
            p = os.path.join(media, name)
            if os.path.exists(p):
                z.write(p, "GuildTool/media/" + name)
            else:
                print("missing:", name)
        specs = os.path.join(media, "specs")
        for name in sorted(os.listdir(specs)) if os.path.isdir(specs) else []:
            z.write(os.path.join(specs, name), "GuildTool/media/specs/" + name)
    print("addon %s" % APP_VERSION)
    build_data()
    build_lc()
    print("%s  (%.1f MB)" % (OUT, os.path.getsize(OUT) / 1048576))
    build_all()


def build_all():
    """Cloud/public/GuildTool_ADDON.zip : les 3 addons (GuildTool, GuildTool_Data, GuildTool_LC) dans un seul zip, pour
    l'installation à la main. Les 3 zips séparés restent publiés : l'exe met chaque addon à jour depuis le sien."""
    out = os.path.join(os.path.dirname(OUT), "GuildTool_ADDON.zip")
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name in ("GuildTool.zip", DATA + ".zip", LC + ".zip"):
            with zipfile.ZipFile(os.path.join(os.path.dirname(OUT), name)) as src:
                for info in src.infolist():
                    z.writestr(info, src.read(info.filename))
    print("%s  (%.1f MB)" % (out, os.path.getsize(out) / 1048576))


if __name__ == "__main__":
    main()
