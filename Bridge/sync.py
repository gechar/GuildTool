"""GuildTool Sync : petit exe sans fenêtre (icône près de l'horloge) pour jouer avec la version web sans dossier du jeu.

- fait tourner l'appli de l'exe (app.py) sans son interface : SavedVariables relues quand le jeu les réécrit, synchro de
  la guilde en direct, Sync régulier (events Raid-Helper), Import.lua et images écrits dans l'addon, addon mis à jour
- envoie les données du jeu dans le stockage personnel du joueur sur le serveur (gamesync.py) : la version web les relit
  à la place d'un dossier du jeu (dossier dans C:\\Program Files compris)
- même dossier de données que l'exe (APPDATA\\GuildTool : réglages, session Discord) ; en pause tant que l'exe est ouvert
  (il fait déjà tout ça), repris à sa fermeture
- se lance avec Windows (désactivable dans le menu), se met à jour seul (GuildToolSync.exe des releases)
"""
import ctypes
import ctypes.wintypes as wt
import os
import sys
import threading
import time
import traceback
import types
import webbrowser
import winreg

WEB_URL = "https://gechar.github.io/GuildTool-releases/app-6b0251dfd276/"
EXE_NAME = "GuildToolSync.exe"
RUN_KEY = r"Software\Microsoft\Windows\CurrentVersion\Run"
k32, shell32, ole32 = ctypes.windll.kernel32, ctypes.windll.shell32, ctypes.windll.ole32
FR = (k32.GetUserDefaultUILanguage() & 0x3FF) == 0x0C
TEXT = {
    "Open Guild Tool": "Ouvrir Guild Tool",
    "Sync now": "Synchroniser maintenant",
    "Log in with Discord": "Se connecter avec Discord",
    "Log out": "Se déconnecter",
    "Guild": "Guilde",
    "Game folder: {0}": "Dossier du jeu : {0}",
    "Game folder not found: choose it": "Dossier du jeu introuvable : le choisir",
    "Start with Windows": "Lancer avec Windows",
    "Update to {0}": "Mettre à jour en {0}",
    "Quit": "Quitter",
    "Paused: the Guild Tool app is open": "En pause : l'appli Guild Tool est ouverte",
    "Not logged in": "Pas connecté",
    "Logged in, no guild chosen": "Connecté, aucune guilde choisie",
    "Starting…": "Démarrage…",
    "Syncing…": "Synchronisation…",
    "synced {0}": "synchro {0}",
    "game data sent {0}": "données du jeu envoyées {0}",
    "Error: {0}": "Erreur : {0}",
    "Choose your World of Warcraft version folder (for example _forever_)":
        "Choisis le dossier de ta version de World of Warcraft (par exemple _forever_)",
    "Guild Tool Sync is running next to the clock: right-click its icon to log in with Discord.":
        "Guild Tool Sync tourne près de l'horloge : clic droit sur son icône pour te connecter avec Discord.",
    "Guild Tool Sync is running next to the clock.": "Guild Tool Sync tourne près de l'horloge.",
    "Logged in with Discord.": "Connecté avec Discord.",
    "Addon updated to {0}: /reload in game.": "Addon mis à jour en {0} : /reload en jeu.",
    "Guild Tool Sync {0} is available: right-click the icon to update.":
        "Guild Tool Sync {0} est disponible : clic droit sur l'icône pour mettre à jour.",
}


def T(s, *a):
    return (TEXT.get(s, s) if FR else s).format(*a)


# ---------------------------------------------------------------- choix d'un dossier (dialogue de Windows)
class _BrowseInfo(ctypes.Structure):
    _fields_ = [("hwndOwner", wt.HWND), ("pidlRoot", ctypes.c_void_p), ("pszDisplayName", wt.LPWSTR),
                ("lpszTitle", wt.LPCWSTR), ("ulFlags", wt.UINT), ("lpfn", ctypes.c_void_p), ("lParam", wt.LPARAM),
                ("iImage", ctypes.c_int)]


shell32.SHBrowseForFolderW.restype = ctypes.c_void_p
shell32.SHBrowseForFolderW.argtypes = [ctypes.POINTER(_BrowseInfo)]
shell32.SHGetPathFromIDListW.argtypes = [ctypes.c_void_p, wt.LPWSTR]
ole32.CoTaskMemFree.argtypes = [ctypes.c_void_p]


def pick_folder():
    ole32.CoInitializeEx(None, 2)            # COINIT_APARTMENTTHREADED : le dialogue en a besoin
    name = ctypes.create_unicode_buffer(260)
    bi = _BrowseInfo(None, None, name, T("Choose your World of Warcraft version folder (for example _forever_)"),
                     0x0001 | 0x0040, None, 0, 0)          # BIF_RETURNONLYFSDIRS | BIF_NEWDIALOGSTYLE
    pidl = shell32.SHBrowseForFolderW(ctypes.byref(bi))
    if not pidl:
        return None
    path = ctypes.create_unicode_buffer(1024)
    ok = shell32.SHGetPathFromIDListW(pidl, path)
    ole32.CoTaskMemFree(pidl)
    return path.value if ok else None


# ---------------------------------------------------------------- module « webview » factice (pas de fenêtre)
class _Dialog:
    OPEN, FOLDER, SAVE = 10, 20, 30


class _Window:
    def create_file_dialog(self, kind, *a, **k):
        p = pick_folder() if kind == _Dialog.FOLDER else None
        return [p] if p else None

    def destroy(self):                       # fin de self_update : on quitte, le script remplace l'exe
        if TRAY:
            TRAY.quit()

    def __getattr__(self, name):
        return lambda *a, **k: None


_webview = types.ModuleType("webview")
_webview.FileDialog = _Dialog
_webview.OPEN_DIALOG, _webview.FOLDER_DIALOG, _webview.SAVE_DIALOG = _Dialog.OPEN, _Dialog.FOLDER, _Dialog.SAVE
_webview.windows = [_Window()]
_webview.settings = {}
sys.modules["webview"] = _webview

import pystray            # noqa: E402
from PIL import Image     # noqa: E402

import app                # noqa: E402
import gamesync           # noqa: E402

STATE_PATH = os.path.join(app.APP_DIR, "sync.json")
TRAY = None


def find_wow():
    """Dossier de la version du jeu qui contient Guild Tool (_forever_ d'abord), dans les dossiers d'installation
    habituels et celui connu de Battle.net ; addon pas encore installé : _forever_ (il y sera installé) ; sinon None."""
    roots = []
    try:
        with winreg.OpenKey(winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft") as k:
            roots.append(os.path.dirname(str(winreg.QueryValueEx(k, "InstallPath")[0]).rstrip("\\/")))
    except OSError:
        pass
    for env in ("ProgramFiles(x86)", "ProgramFiles"):
        if os.environ.get(env):
            roots.append(os.path.join(os.environ[env], "World of Warcraft"))
    roots += [d + ":\\World of Warcraft" for d in "CDEF"] + [d + ":\\Games\\World of Warcraft" for d in "CDEF"]
    bare = None
    for root in roots:
        try:
            versions = sorted((v for v in os.listdir(root) if v.startswith("_")), key=lambda v: v != "_forever_")
        except OSError:
            continue
        for v in versions:
            if os.path.isdir(os.path.join(root, v, "Interface", "AddOns", "GuildTool")):
                return os.path.join(root, v)
            if v == "_forever_" and not bare and app.Bridge._is_wow_dir(os.path.join(root, v)):
                bare = os.path.join(root, v)
    return bare


class SyncBridge(app.Bridge):
    UPDATE_KEY = "lastSyncUpdate"

    def __init__(self):
        super().__init__()
        if not self._is_wow_dir(self._config.get("wowPath") or ""):
            p = find_wow()
            if p:
                with self._lock:
                    self._config["wowPath"] = p
                    if not self._config.get("account"):
                        self._config["account"] = self._guess_account()
                    app._save(app.CONFIG_PATH, self._config)
                    self._sv_mtime = 0
                    self._read_sv()

    def _presence(self, force=False, out=False):
        """Pas de « X Online » : le joueur n'a pas l'appli ouverte."""

    def check_update(self):
        cl = self._cloud
        latest = cl.latest_version()
        if latest and app._version_tuple(latest.get("version")) > app._version_tuple(app.APP_VERSION):
            return {"version": latest["version"], "url": cl.releases_url(EXE_NAME)}
        return None


def app_open():
    """L'exe Guild Tool est ouvert (il garde ce verrou tant qu'il tourne)."""
    h = k32.OpenMutexW(0x00100000, False, "Local\\GuildToolApp")      # SYNCHRONIZE
    if h:
        k32.CloseHandle(h)
        return True
    return False


def autostart(on=None):
    """Lancement avec Windows : état actuel, ou activé / retiré."""
    cmd = '"%s" --startup' % sys.executable
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, RUN_KEY) as k:
        if on is None:
            try:
                return bool(winreg.QueryValueEx(k, "GuildToolSync")[0])
            except OSError:
                return False
        if on:
            winreg.SetValueEx(k, "GuildToolSync", 0, winreg.REG_SZ, cmd)
        else:
            try:
                winreg.DeleteValue(k, "GuildToolSync")
            except OSError:
                pass
        return on


def hhmm(t):
    return time.strftime("%H:%M", time.localtime(t)) if t else ""


class Tray:
    def __init__(self):
        self.state = app._load(STATE_PATH, {"sent": {}, "autostart": None})
        self.bridge = None
        self.lock = threading.RLock()
        self.stop = threading.Event()
        self.wake = threading.Event()
        self.paused = False
        self.busy = ""
        self.error = ""
        self.last_sync = 0
        self.update = None
        self.told_update = None
        self.next = {"sync": 0, "live": 0, "full": 0, "push": 0, "update": 0}
        image = Image.open(os.path.join(app.BASE_DIR, "icon.ico"))
        self.icon = pystray.Icon("GuildToolSync", image, "Guild Tool Sync", self.menu())

    # ------------------------------------------------------------ menu
    def menu(self):
        I, M = pystray.MenuItem, pystray.Menu
        b = lambda: self.bridge
        cl = lambda: self.bridge._cloud if self.bridge else None
        logged = lambda i: bool(cl() and cl().logged)
        guilds = lambda: (cl().session.get("guilds") or []) if cl() else []
        return M(
            I(lambda i: "Guild Tool Sync %s" % app.APP_VERSION, None, enabled=False),
            I(lambda i: self.status(), None, enabled=False),
            M.SEPARATOR,
            I(T("Open Guild Tool"), lambda: webbrowser.open(WEB_URL), default=True),
            I(T("Sync now"), self.sync_now, enabled=lambda i: logged(i) and not self.busy),
            M.SEPARATOR,
            I(T("Log in with Discord"), self.login, visible=lambda i: bool(b()) and not logged(i),
              enabled=lambda i: not self.busy),
            I(T("Guild"), M(lambda: [I(g.get("name") or g["id"], self.guild_choice(g["id"]),
                                         checked=lambda i, gid=g["id"]: cl() and cl().guild_id == gid, radio=True)
                                       for g in guilds()]),
              visible=lambda i: logged(i) and bool(guilds())),
            I(lambda i: self.folder_text(), self.choose_folder, enabled=lambda i: bool(b())),
            I(T("Start with Windows"), self.toggle_autostart, checked=lambda i: autostart(),
              visible=lambda i: getattr(sys, "frozen", False)),
            I(lambda i: T("Update to {0}", (self.update or {}).get("version", "")), self.do_update,
              visible=lambda i: bool(self.update and b())),
            M.SEPARATOR,
            I(T("Log out"), self.logout, visible=logged),
            I(T("Quit"), self.quit),
        )

    def status(self):
        if self.paused:
            return T("Paused: the Guild Tool app is open")
        if not self.bridge:
            return T("Starting…")
        if self.busy:
            return self.busy
        if self.error:
            return T("Error: {0}", self.error)[:120]
        cl = self.bridge._cloud
        if not cl.logged:
            return T("Not logged in")
        if not cl.guild_id:
            return T("Logged in, no guild chosen")
        g = (cl.session.get("guild") or {}).get("name") or ""
        parts = [g] if g else []
        if self.last_sync:
            parts.append(T("synced {0}", hhmm(self.last_sync)))
        if self.state["sent"].get("t") and self.state["sent"].get("uid") == cl.user_id:
            parts.append(T("game data sent {0}", hhmm(self.state["sent"]["t"])))
        return " · ".join(parts)

    def folder_text(self):
        b = self.bridge
        p = (b._config.get("wowPath") or "") if b else ""
        if b and b._is_wow_dir(p):
            return T("Game folder: {0}", os.path.basename(p.rstrip("\\/")) or p)
        return T("Game folder not found: choose it")

    def refresh(self):
        try:
            self.icon.title = ("Guild Tool Sync · " + self.status())[:127]
            self.icon.update_menu()
        except Exception:
            pass

    def notify(self, text):
        try:
            self.icon.notify(text, "Guild Tool Sync")
        except Exception:
            pass

    # ------------------------------------------------------------ actions du menu
    def in_thread(self, label, fn):
        def go():
            with self.lock:
                if not self.bridge:
                    return
                self.busy = label
                self.refresh()
                try:
                    fn(self.bridge)
                except Exception as e:
                    traceback.print_exc()
                    self.error = str(e)
                finally:
                    self.busy = ""
                    self.refresh()
            self.wake.set()
        threading.Thread(target=go, daemon=True).start()

    def sync_now(self):
        self.next["sync"] = 0
        self.wake.set()

    def login(self):
        def go(b):
            r = b.cloud_login()
            if not r.get("ok"):
                raise RuntimeError(r.get("error"))
            self.error = ""
            self.next["sync"] = 0
            self.notify(T("Logged in with Discord."))
        self.in_thread(T("Log in with Discord") + "…", go)

    def guild_choice(self, gid):
        def choose():
            def go(b):
                r = b.cloud_guild(gid)
                if not r.get("ok"):
                    raise RuntimeError(r.get("error"))
                self.next["sync"] = 0
            self.in_thread(T("Syncing…"), go)
        return choose

    def logout(self):
        def go(b):
            b.cloud_logout()
            self.state["sent"] = {}
            app._save(STATE_PATH, self.state)
        self.in_thread("…", go)

    def choose_folder(self):
        def go(b):
            r = b.pick_wow_folder()
            if not r.get("ok"):
                raise RuntimeError(r.get("error"))
            if r.get("path"):
                self.error = ""
                self.addon_update(b)
                self.next["sync"] = self.next["push"] = 0
        self.in_thread("…", go)

    def toggle_autostart(self):
        self.state["autostart"] = autostart(not autostart())
        app._save(STATE_PATH, self.state)
        self.refresh()

    def do_update(self):
        def go(b):
            b.check_update = lambda: self.update
            r = b.self_update()
            if r.get("error"):
                raise RuntimeError(r["error"])
        self.in_thread("…", go)

    def quit(self):
        self.stop.set()
        self.wake.set()
        self.icon.stop()

    # ------------------------------------------------------------ travail de fond
    def addon_update(self, b):
        r = b.update_addon()
        if r.get("updated"):
            self.notify(T("Addon updated to {0}: /reload in game.", r["updated"]))

    def start_bridge(self):
        b = SyncBridge()
        self.bridge, self.paused, self.error = b, False, ""
        self.next = {k: 0 for k in self.next}
        try:
            self.addon_update(b)
        except Exception:
            traceback.print_exc()

    def step(self):
        if app_open():
            if self.bridge or not self.paused:
                self.bridge, self.paused = None, True
                self.refresh()
            return
        if not self.bridge:
            self.start_bridge()
            self.refresh()
        b, now = self.bridge, time.time()
        cl, nx = b._cloud, self.next
        in_guild = cl.logged and cl.guild_id
        b.poll()
        if now >= nx["sync"] and (in_guild or b._config.get("apiKey")):
            self.busy = T("Syncing…")
            self.refresh()
            try:
                r = b.sync()
            finally:
                self.busy = ""
            self.error = "" if r.get("ok") else str(r.get("error") or "")
            self.last_sync = time.time()
            nx["sync"] = now + max(15, int(b._config.get("autoSyncMinutes") or 0) or 60) * 60
            nx["live"] = nx["full"] = now + 15
        elif in_guild and now >= nx["live"]:
            full = now >= nx["full"]
            b.live(full)
            nx["live"] = now + 10
            if full:
                nx["full"] = now + 30
        if cl.logged and now >= nx["push"] and b._is_wow_dir(b._config.get("wowPath") or ""):
            try:
                sent = gamesync.push(cl, b._config["wowPath"], self.state["sent"])
                if sent:
                    self.state["sent"] = sent
                    app._save(STATE_PATH, self.state)
                nx["push"] = now + 3
            except Exception as e:
                self.error = str(e)
                nx["push"] = now + 60
        if now >= nx["update"]:
            nx["update"] = now + 6 * 3600
            self.update = b.check_update() if getattr(sys, "frozen", False) else None
            if self.update and self.told_update != self.update["version"]:
                self.told_update = self.update["version"]
                self.notify(T("Guild Tool Sync {0} is available: right-click the icon to update.", self.update["version"]))
        self.refresh()

    def run(self, icon):
        icon.visible = True
        if self.state.get("autostart") is None and getattr(sys, "frozen", False):
            self.state["autostart"] = autostart(True)
            app._save(STATE_PATH, self.state)
        first = True
        while not self.stop.is_set():
            with self.lock:
                try:
                    self.step()
                except Exception as e:
                    traceback.print_exc()
                    self.error = str(e)
                    self.refresh()
            if first:
                first = False
                if "--startup" not in sys.argv:
                    logged = self.bridge and self.bridge._cloud.logged
                    self.notify(T("Guild Tool Sync is running next to the clock.") if logged else
                                T("Guild Tool Sync is running next to the clock: right-click its icon to log in with Discord."))
            self.wake.wait(3)
            self.wake.clear()


def main():
    global TRAY
    # une seule fois par session Windows
    k32w = ctypes.WinDLL("kernel32", use_last_error=True)
    k32w.CreateMutexW(None, False, "Local\\GuildToolSync")
    if ctypes.get_last_error() == 183:       # ERROR_ALREADY_EXISTS
        return
    TRAY = Tray()
    TRAY.icon.run(setup=TRAY.run)


if __name__ == "__main__":
    main()
