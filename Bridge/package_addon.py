# Fabrique GuildTool.zip (CurseForge / partage) : l'addon seul, sans l'exe ni les données de la guilde.
#   python package_addon.py   ->   Cloud/public/GuildTool.zip
# Exclus : Bridge/ et Cloud/ (exe, serveur), le résumé, les images propres à la guilde (cartes d'assigns, images de
# raid recadrées, fond de fenêtre perso) que l'exe télécharge et réécrit lui-même. Import.lua est remplacé par un
# fichier vide (le vrai contient les compos, events et liaisons de la guilde ; l'exe le réécrit au 1er Sync).
import os
import re
import zipfile

ADDON = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ADDON, "Cloud", "public", "GuildTool.zip")

# images fournies avec l'addon (référencées par le code), tout le reste de media/ vient de l'exe
MEDIA = {
    "assign_icon.tga", "disc.tga", "fade_right.tga", "tri.tga", "history.tga", "eye.tga", "eye_off.tga", "palette.tga", "helmet.tga", "gear.tga", "broom.tga", "bench.tga", "sync.tga", "bg_tlc.tga", "bg_tlc_blur.tga", "checkall.tga", "menu_dice.tga", "menu_noentry.tga", "menu_trophy.tga", "menu_disenchant.tga", "menu_coin.tga", "fullscreen_in.tga", "fullscreen_out.tga", "tab_calendar.tga", "tab_comps.tga", "tab_members.tga", "minimap.tga",
    "role_tank.tga", "role_healer.tga", "role_melee.tga", "role_ranged.tga", "transfer.tga",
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


def main():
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
    print("%s  (%.1f MB)" % (OUT, os.path.getsize(OUT) / 1048576))


if __name__ == "__main__":
    main()
