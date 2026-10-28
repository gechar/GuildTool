# Fabrique la version web de Guild Tool (dossier Cloud/web, à publier tel quel sur un hébergement de site statique).
#   python package_addon.py && python build_web.py
# Même interface (web/) et même appli Python (app.py, cloud.py, remote.py, luaio.py) que l'exe : le Python tourne dans
# le navigateur (Pyodide, webapp/worker.js), webapp/shim.js remplace pywebview. L'addon (Cloud/public/GuildTool.zip,
# même version) est joint : installé par la version web quand le dossier du jeu est lié, sinon téléchargeable.
import json
import os
import re
import shutil
import time
import zipfile

BRIDGE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.dirname(BRIDGE)
OUT = os.path.join(ADDON, "Cloud", "web")
ZIP = os.path.join(ADDON, "Cloud", "public", "GuildTool.zip")
PY = ("app.py", "cloud.py", "remote.py", "luaio.py", "gamesync.py", "cloud.json")
APP_VERSION = re.search(r'^APP_VERSION = "([^"]+)"', open(os.path.join(BRIDGE, "app.py"), encoding="utf-8").read(), re.M).group(1)


def main():
    if os.path.isdir(OUT):
        shutil.rmtree(OUT)
    shutil.copytree(os.path.join(BRIDGE, "web"), OUT)
    build = time.strftime("%Y%m%d%H%M%S")
    files = []
    os.makedirs(os.path.join(OUT, "py"))
    for name in PY + ("webrt.py",):
        src = os.path.join(BRIDGE, "webapp" if name == "webrt.py" else "", name)
        shutil.copyfile(src, os.path.join(OUT, "py", name))
        files.append({"url": "py/" + name, "path": name})
    # images lues par l'appli dans son propre dossier (BASE_DIR/web/img)
    for name in sorted(os.listdir(os.path.join(OUT, "img"))):
        files.append({"url": "img/" + name, "path": "web/img/" + name})
    os.makedirs(os.path.join(OUT, "webapp"))
    for name in ("worker.js", "shim.js", "shim.css"):
        shutil.copyfile(os.path.join(BRIDGE, "webapp", name), os.path.join(OUT, "webapp", name))
    with open(os.path.join(OUT, "webapp", "build.json"), "w", encoding="utf-8") as f:
        json.dump({"version": APP_VERSION, "build": build, "files": files}, f, indent=1)
    shutil.copyfile(os.path.join(BRIDGE, "icon.ico"), os.path.join(OUT, "favicon.ico"))
    # page : feuilles et scripts versionnés (pas de vieux fichiers en cache après une mise à jour du site)
    p = os.path.join(OUT, "index.html")
    html = open(p, encoding="utf-8").read()
    html = re.sub(r'(<(?:script src|link rel="stylesheet" href)="[^"?]+)(")', r"\1?v=%s\2" % build, html)
    html = html.replace("</head>", '<meta name="robots" content="noindex, nofollow">\n<link rel="icon" href="favicon.ico">\n<link rel="stylesheet" href="webapp/shim.css?v=%s">\n</head>' % build)
    html = html.replace("</body>", '<script src="webapp/shim.js?v=%s"></script>\n</body>' % build)
    open(p, "w", encoding="utf-8").write(html)
    # addon de la même version
    os.makedirs(os.path.join(OUT, "addon"))
    with zipfile.ZipFile(ZIP) as z:
        toc = z.read("GuildTool/GuildTool.toc").decode("utf-8", "replace")
    zv = (re.search(r"^## Version:\s*(\S+)", toc, re.M) or [None, "?"])[1]
    if zv != APP_VERSION:
        raise SystemExit("GuildTool.zip is version %s, app is %s: run package_addon.py first" % (zv, APP_VERSION))
    shutil.copyfile(ZIP, os.path.join(OUT, "addon", "GuildTool.zip"))
    open(os.path.join(OUT, ".nojekyll"), "w").close()
    size = sum(os.path.getsize(os.path.join(d, f)) for d, _, fs in os.walk(OUT) for f in fs)
    print("web %s (build %s) -> %s (%.1f MB)" % (APP_VERSION, build, OUT, size / 1048576))


if __name__ == "__main__":
    main()
