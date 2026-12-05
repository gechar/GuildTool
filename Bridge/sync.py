"""Guild Tool (exe unique depuis la 2.35.0) : l'appli + la synchro de fond, avec une icône près de l'horloge.

Point d'entrée de GuildTool.exe (GuildToolSync.exe = copie, pour les anciennes installations). Fermer la fenêtre de
l'appli la cache seulement (page vide : son JavaScript s'arrête) et la synchro de fond ci-dessous prend le relais ; clic
gauche sur l'icône (ou relancer l'exe) : l'appli revient ; clic droit : Settings (fenêtre ci-dessous), Web, Quitter.
Synchro de fond (ancien GuildTool Sync) :

- fait tourner l'appli de l'exe (app.py) sans son interface : synchro de la guilde en direct, Import.lua et images écrits
  dans l'addon, inscriptions / droits demandés en jeu exécutés, addon mis à jour
- SavedVariables SURVEILLÉES (avis de Windows sur leurs dossiers) : dès que le jeu les enregistre (/reload,
  déconnexion), relues, envoyées au serveur si leur contenu a changé (Push), puis données de l'addon mises à jour (Get)
- données du jeu dans le stockage personnel du joueur sur le serveur (gamesync.py) : la version web les relit à la
  place d'un dossier du jeu (dossier dans C:\\Program Files compris)
- fenêtre (syncui/, même style que l'exe) : compte Discord, guilde, dossier du jeu, Push Sync / Get Sync, lancement
  avec Windows ; la fermer la cache (l'icône reste près de l'horloge)
- même dossier de données que l'appli (APPDATA\\GuildTool : réglages, session Discord) ; en pause tant que la fenêtre
  de l'appli est montrée (elle fait déjà tout ça), reprise quand elle est cachée ; se met à jour seul (GuildTool.exe)
"""
import ctypes
import ctypes.wintypes as wt
import os
import sys
import threading
import time
import traceback
import webbrowser
import winreg

import pystray
import webview
from PIL import Image

import app
import gamesync

WEB_URL = "https://gechar.github.io/GuildTool-releases/app-6b0251dfd276/"
EXE_NAME = "GuildTool.exe"
RUN_KEY = r"Software\Microsoft\Windows\CurrentVersion\Run"
STATE_PATH = os.path.join(app.APP_DIR, "sync.json")
GET_GAP = 60                 # Get Sync automatique (SavedVariables enregistrées) : au plus une fois par minute
# direct (docs de la guilde, persos) seulement jeu lancé : Import.lua n'est relu par l'addon qu'au /reload ou à la
# connexion ; jeu fermé, le Get de chaque heure suffit (quota de données du serveur)
LIVE_GAP, FULL_GAP = 30, 60
k32 = ctypes.WinDLL("kernel32", use_last_error=True)
FR = (k32.GetUserDefaultUILanguage() & 0x3FF) == 0x0C
TEXT = {
    "Open App": "Open App",
    "Open Guild Tool (web)": "Ouvrir Guild Tool (web)",
    "Quit": "Quitter",
    "Paused: the Guild Tool app is open": "En pause : l'appli Guild Tool est ouverte",
    "Not logged in": "Pas connecté",
    "Choose your guild": "Choisis ta guilde",
    "Game folder not found": "Dossier du jeu introuvable",
    "Starting…": "Démarrage…",
    "Sending…": "Envoi…",
    "Getting the guild data…": "Réception des données de la guilde…",
    "Waiting for Discord in your browser…": "En attente de Discord dans ton navigateur…",
    "Up to date": "À jour",
    "Error: {0}": "Erreur : {0}",
    "Guild Tool keeps running next to the clock.": "Guild Tool continue de tourner près de l'horloge.",
    "Addon updated to {0}: /reload in game.": "Addon mis à jour en {0} : /reload en jeu.",
    "Guild Tool {0} is available: open Settings to update.":
        "Guild Tool {0} est disponible : ouvre Settings pour mettre à jour.",
}
TRAY = None
LOG_PATH = os.path.join(app.APP_DIR, "host.log")


def log(*a):
    """Journal de l'exe (ouverture / fermeture de l'appli, erreurs) : APPDATA\\GuildTool\\host.log, 200 Ko au plus."""
    try:
        if os.path.exists(LOG_PATH) and os.path.getsize(LOG_PATH) > 200_000:
            os.replace(LOG_PATH, LOG_PATH + ".old")
        with open(LOG_PATH, "a", encoding="utf-8") as f:
            f.write(time.strftime("%Y-%m-%d %H:%M:%S ") + " ".join(str(x) for x in a) + "\n")
    except OSError:
        pass


def T(s, *a):
    return (TEXT.get(s, s) if FR else s).format(*a)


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
    HOST = "sync"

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
        # addon : GuildTool Sync tourne (Import.lua « app »), sans attendre la première synchro
        self._safe_write()

    def _presence(self, force=False, out=False):
        """Pas de « X Online » : le joueur n'a pas l'appli ouverte."""

    def check_update(self):
        cl = self._cloud
        latest = cl.latest_version()
        if latest and app._version_tuple(latest.get("version")) > app._version_tuple(app.APP_VERSION):
            return {"version": latest["version"], "url": cl.releases_url(EXE_NAME)}
        return None

    def self_update(self):
        if TRAY:
            TRAY.quitting = True           # la fenêtre fermée par la mise à jour ne doit pas seulement se cacher
        return super().self_update()


def app_open():
    """L'exe Guild Tool est ouvert (il garde ce verrou tant qu'il tourne)."""
    h = k32.OpenMutexW(0x00100000, False, "Local\\GuildToolApp")      # SYNCHRONIZE
    if h:
        k32.CloseHandle(h)
        return True
    return False


class _PE(ctypes.Structure):
    _fields_ = [("dwSize", wt.DWORD), ("cntUsage", wt.DWORD), ("th32ProcessID", wt.DWORD),
                ("th32DefaultHeapID", ctypes.c_void_p), ("th32ModuleID", wt.DWORD), ("cntThreads", wt.DWORD),
                ("th32ParentProcessID", wt.DWORD), ("pcPriClassBase", ctypes.c_long), ("dwFlags", wt.DWORD),
                ("szExeFile", ctypes.c_wchar * 260)]


k32.CreateToolhelp32Snapshot.restype = wt.HANDLE


def wow_running():
    """Le jeu est lancé (Wow.exe, WowClassic.exe…)."""
    snap = k32.CreateToolhelp32Snapshot(0x2, 0)                   # TH32CS_SNAPPROCESS
    if not snap or snap == wt.HANDLE(-1).value:
        return False
    try:
        e = _PE()
        e.dwSize = ctypes.sizeof(_PE)
        ok = k32.Process32FirstW(snap, ctypes.byref(e))
        while ok:
            n = e.szExeFile.lower()
            if n.startswith("wow") and n.endswith(".exe"):
                return True
            ok = k32.Process32NextW(snap, ctypes.byref(e))
        return False
    finally:
        k32.CloseHandle(snap)


def autostart(on=None):
    """Lancement avec Windows : état actuel, ou activé / retiré."""
    with winreg.CreateKey(winreg.HKEY_CURRENT_USER, RUN_KEY) as k:
        if on is None:
            try:
                return bool(winreg.QueryValueEx(k, "GuildToolSync")[0])
            except OSError:
                return False
        if on:
            winreg.SetValueEx(k, "GuildToolSync", 0, winreg.REG_SZ, '"%s" --startup' % sys.executable)
        else:
            try:
                winreg.DeleteValue(k, "GuildToolSync")
            except OSError:
                pass
        return on


# ---------------------------------------------------------------- surveillance des SavedVariables
k32.FindFirstChangeNotificationW.restype = wt.HANDLE
k32.FindFirstChangeNotificationW.argtypes = [wt.LPCWSTR, wt.BOOL, wt.DWORD]
k32.FindNextChangeNotification.argtypes = [wt.HANDLE]
k32.FindCloseChangeNotification.argtypes = [wt.HANDLE]
k32.WaitForMultipleObjects.argtypes = [wt.DWORD, ctypes.POINTER(wt.HANDLE), wt.BOOL, wt.DWORD]
INVALID_HANDLE = wt.HANDLE(-1).value


class Watcher(threading.Thread):
    """Avis de Windows sur les dossiers SavedVariables de chaque compte (fichier écrit ou renommé) -> on_change().
    Liste des dossiers relue toutes les 30 s (dossier du jeu changé, nouveau compte)."""

    def __init__(self, dirs, on_change, stop):
        super().__init__(daemon=True)
        self.dirs, self.on_change, self.stop = dirs, on_change, stop

    def run(self):
        while not self.stop.is_set():
            handles = []
            for d in self.dirs():
                h = k32.FindFirstChangeNotificationW(d, False, 0x01 | 0x10)   # FILE_NAME | LAST_WRITE
                if h and h != INVALID_HANDLE:
                    handles.append(h)
            if not handles:
                self.stop.wait(5)
                continue
            arr = (wt.HANDLE * len(handles))(*handles)
            end = time.time() + 30
            try:
                while time.time() < end and not self.stop.is_set():
                    r = k32.WaitForMultipleObjects(len(handles), arr, False, 1000)
                    if 0 <= r < len(handles):
                        k32.FindNextChangeNotification(handles[r])
                        self.on_change()
            finally:
                for h in handles:
                    k32.FindCloseChangeNotification(h)


# ---------------------------------------------------------------- le compagnon
class Sync:
    def __init__(self):
        self.state = app._load(STATE_PATH, {"sent": {}, "autostart": None, "lastPush": 0, "lastPushFiles": None, "lastGet": 0})
        self.bridge = None
        self.window = None
        self.lock = threading.RLock()
        self.stop = threading.Event()
        self.wake = threading.Event()
        self.quitting = False
        self.paused = False
        self.busy = ""
        self.error = ""
        self.update = None
        self.told_update = None
        self.sv_changed = 0          # dernier avis de Windows (attendre que le jeu ait fini d'écrire)
        self.want = set()            # boutons Push / Get demandés depuis la fenêtre
        self.next = {"get": 0, "live": 0, "full": 0, "push": 0, "update": 0, "wow": 0}
        self.wow = False             # jeu lancé (relu toutes les 10 s)
        # fenêtre de l'appli : créée à la 1re ouverture, ensuite cachée / remontrée (même adresse : préférences gardées)
        self.app_window, self.app_bridge, self.app_shown = None, None, False
        self.app_lock = threading.Lock()
        image = Image.open(os.path.join(app.BASE_DIR, "icon.ico"))
        I = pystray.MenuItem
        # clic gauche : l'appli (entrée invisible) ; clic droit : Settings, version web, Quitter
        self.icon = pystray.Icon("GuildToolSync", image, "Guild Tool", pystray.Menu(
            I(T("Open App"), self.bg(self.show_app), default=True, visible=False),
            I("Settings", self.bg(self.show)),
            I("Open App", self.bg(self.show_app)),
            pystray.Menu.SEPARATOR,
            I(T("Quit"), self.quit)))

    @staticmethod
    def bg(fn):
        """Action de l'icône faite dans son propre fil : le fil de l'icône ne doit jamais attendre une fenêtre (il
        restait bloqué après un double clic -> clic droit et double clic sans effet)."""
        return lambda: threading.Thread(target=fn, daemon=True).start()

    # ------------------------------------------------------------ état
    def save(self):
        app._save(STATE_PATH, self.state)

    def status(self):
        """(texte, niveau) : niveau "" = tout va bien, "warn", "err"."""
        # appli montrée : c'est elle qui travaille, son état est montré
        b = self.active_bridge()
        if not b:
            return T("Starting…"), "warn"
        if self.busy:
            return {"push": T("Sending…"), "get": T("Getting the guild data…"),
                    "login": T("Waiting for Discord in your browser…")}.get(self.busy, "…"), ""
        if self.error:
            return T("Error: {0}", self.error), "err"
        cl = b._cloud
        if not cl.logged:
            return T("Not logged in"), "warn"
        if not cl.guild_id:
            return T("Choose your guild"), "warn"
        if not b._is_wow_dir(b._config.get("wowPath") or ""):
            return T("Game folder not found"), "warn"
        g = (cl.session.get("guild") or {}).get("name") or ""
        return (g + " · " if g else "") + T("Up to date"), ""

    def active_bridge(self):
        """Celui qui travaille : la synchro de fond, ou l'appli quand elle est montrée."""
        return self.bridge or (self.app_bridge if self.app_shown else None)

    def ui_state(self):
        b = self.active_bridge()
        cl = b._cloud if b else None
        text, level = self.status()
        wow = (b._config.get("wowPath") or "") if b else ""
        return {
            "lang": "fr" if FR else "en", "version": app.APP_VERSION, "frozen": bool(getattr(sys, "frozen", False)),
            "status": text, "error": level == "err", "warn": level == "warn",
            "user": (cl.session.get("user") if cl and cl.logged else None),
            "guilds": [{"id": g["id"], "name": g.get("name")} for g in ((cl.session.get("guilds") or []) if cl and cl.logged else [])],
            "guild": cl.guild_id if cl and cl.logged else None,
            "apiKey": bool(b and b._config.get("apiKey")),
            "wowPath": wow, "wowOk": bool(b and b._is_wow_dir(wow)),
            "busy": self.busy or ("paused" if not b else ""),
            "lastPush": self.state.get("lastPush"), "lastPushFiles": self.state.get("lastPushFiles"),
            "lastGet": self.state.get("lastGet"),
            "autostart": autostart(), "update": (self.update or {}).get("version"),
        }

    def refresh(self):
        try:
            self.icon.title = ("Guild Tool · " + self.status()[0])[:127]
        except Exception:
            pass

    def notify(self, text):
        try:
            self.icon.notify(text, "Guild Tool")
        except Exception:
            pass

    # ------------------------------------------------------------ fenêtre et icône
    def show(self):
        if self.window:
            self.window.show()
            self.window.restore()

    def tell_tray(self):
        if not self.state.get("toldTray"):
            self.state["toldTray"] = True
            self.save()
            self.notify(T("Guild Tool keeps running next to the clock."))

    def on_closing(self):
        if self.quitting or not self.window:
            return True
        self.window.hide()
        self.tell_tray()
        return False

    # ------------------------------------------------------------ fenêtre de l'appli
    def show_app(self):
        """Appli montrée : synchro de fond en pause (l'appli fait tout), données relues du disque. Erreur : notée dans
        host.log, synchro de fond reprise (jamais bloquée « appli ouverte » sans fenêtre)."""
        # double clic = deux demandes : une ouverture déjà en cours suffit (sauf bloquée depuis plus de 10 s)
        with self.app_lock:
            since = getattr(self, "showing", 0)
            if since and time.time() - since < 10:
                return
            if since:
                log("ouverture précédente bloquée depuis", int(time.time() - since), "s : nouvel essai")
            self.showing = time.time()
        try:
            self._show_app()
        except Exception:
            log("show_app ERREUR", traceback.format_exc())
            self.app_shown = False
            self.wake.set()
        finally:
            self.showing = 0

    def _show_app(self):
        log("show_app", "shown" if self.app_shown else "", "window" if self.app_window else "nouvelle fenêtre")
        if self.app_shown and self.app_window:
            self.app_window.show()
            self.app_window.restore()
            return
        self.app_shown = True
        self.wake.set()
        with self.lock:                               # passage du travail de fond fini
            self.bridge, self.paused = None, True
        self.refresh()
        if not self.app_window:
            b = self.app_bridge = app.Bridge()
            b._host = self
            b._safe_write()
            # servie par le serveur de l'exe (port 42001 : celui de l'ancien exe, ses préférences d'affichage
            # sont liées au port), page web/index.html
            w = webview.create_window("Guild Tool", os.path.join(app.BASE_DIR, "web", "index.html"), js_api=b,
                                      width=1250, height=800, min_size=(1200, 760), background_color="#1e1f24",
                                      frameless=True, easy_drag=False)
            b._window = self.app_window = w
            w.events.closing += self.on_app_closing
        else:
            self.app_bridge.reload_from_disk()
            self.app_bridge._safe_write()
            self.app_window.show()
            self.app_window.load_url(self.app_window.real_url)

    def hide_app(self):
        """Fenêtre de l'appli fermée : cachée, page vide (son JavaScript s'arrête), la synchro de fond reprend dès
        que l'appli a fini ce qu'elle faisait."""
        w = self.app_window
        log("hide_app", "shown" if self.app_shown else "déjà cachée")
        if not w or not self.app_shown:
            return
        try:
            w.hide()
        except Exception:
            log("hide ERREUR", traceback.format_exc())
        self.app_shown = False
        self.tell_tray()
        self.wake.set()

        # page vide un peu plus tard : l'appel JavaScript qui a demandé la fermeture (× de l'appli) se termine d'abord
        def blank():
            if self.app_shown:
                return
            try:
                w.load_html("<html><body style='background:#1e1f24'></body></html>")
            except Exception:
                log("load_html ERREUR", traceback.format_exc())
        threading.Timer(0.5, blank).start()

    def on_app_closing(self):
        if self.quitting:
            return True
        if self.app_bridge:
            self.app_bridge._presence(out=True)
        self.hide_app()
        return False

    def quit(self):
        self.quitting = True
        # addon : plus d'appli qui tourne (Import.lua « app.on » faux) ; appli montrée : départ signalé (« X Online »)
        if self.app_shown and self.app_bridge:
            try:
                self.app_bridge._presence(out=True)
            except Exception:
                traceback.print_exc()
        b = self.bridge or self.app_bridge
        if b:
            try:
                b.app_closed()
            except Exception:
                traceback.print_exc()
        self.stop.set()
        self.wake.set()
        try:
            self.icon.stop()
        except Exception:
            pass
        self.window = None
        for w in list(webview.windows):
            try:
                w.destroy()
            except Exception:
                pass

    def in_thread(self, label, fn):
        """Action de la fenêtre (connexion, guilde, dossier) : faite entre deux passages du travail de fond."""
        def go():
            with self.lock:
                b = self.active_bridge()
                if not b:
                    return
                self.busy = label
                self.refresh()
                try:
                    fn(b)
                    self.error = ""
                except Exception as e:
                    traceback.print_exc()
                    self.error = str(e)
                finally:
                    self.busy = ""
                    self.refresh()
            self.wake.set()
        threading.Thread(target=go, daemon=True).start()

    # ------------------------------------------------------------ Push / Get
    def push(self, b, force=False, live=True):
        """Push : SavedVariables relues, envoyées si leur contenu a changé ; mes changements envoyés à la guilde
        (live : aussi les docs de la guilde reçus)."""
        cl = b._cloud
        if not cl.logged:
            return
        b.poll()
        if b._is_wow_dir(b._config.get("wowPath") or ""):
            sent, n = gamesync.push(cl, b._config["wowPath"], self.state["sent"], force)
            if sent:
                self.state["sent"] = sent
            self.state["lastPush"], self.state["lastPushFiles"] = int(time.time()), n
            self.save()
        if cl.guild_id and live:
            b.live(True)

    def get(self, b):
        """Get : events et données de la guilde reçus, écrits pour l'addon (Import.lua, images)."""
        r = b.sync()
        if not r.get("ok"):
            raise RuntimeError(r.get("error") or "Sync failed")
        self.state["lastGet"] = int(time.time())
        self.save()

    def run_busy(self, label, fn, *a):
        self.busy = label
        self.refresh()
        try:
            fn(*a)
            self.error = ""
        except Exception as e:
            traceback.print_exc()
            self.error = str(e)
        finally:
            self.busy = ""
            self.refresh()

    # ------------------------------------------------------------ travail de fond
    def addon_update(self, b):
        r = b.update_addon()
        if r.get("updated"):
            self.notify(T("Addon updated to {0}: /reload in game.", r["updated"]))

    def sv_dirs(self):
        b = self.bridge
        if not b:
            return []
        root = os.path.join(b._config.get("wowPath") or "", "WTF", "Account")
        return [p for p in (os.path.join(root, a, "SavedVariables") for a in gamesync._listdir(root)) if os.path.isdir(p)]

    def on_sv_change(self):
        self.sv_changed = time.time()
        self.wake.set()

    def step(self):
        if self.app_shown:
            if self.bridge or not self.paused:
                self.bridge, self.paused = None, True
                self.refresh()
            return
        # appli cachée mais encore en train de finir une synchro : on attend (2 min au plus)
        ab = self.app_bridge
        if ab and not self.bridge:
            if not ab._lock.acquire(blocking=False):
                self.app_wait = getattr(self, "app_wait", 0) or time.time()
                if time.time() - self.app_wait < 120:
                    return
                log("synchro de l'appli encore en cours après 2 min : synchro de fond reprise quand même")
            else:
                ab._lock.release()
            self.app_wait = 0
        if not self.bridge:
            self.bridge, self.paused, self.error = SyncBridge(), False, ""
            self.bridge._window = self.window
            self.next = {k: 0 for k in self.next}
            self.next["get"] = time.time() if time.time() - (self.state.get("lastGet") or 0) > 600 else time.time() + 3600
            try:
                self.addon_update(self.bridge)
            except Exception:
                traceback.print_exc()
            self.refresh()
        b, now, nx = self.bridge, time.time(), self.next
        cl = b._cloud
        in_guild = cl.logged and cl.guild_id
        if now >= nx["wow"]:
            nx["wow"] = now + 10
            wow = wow_running()
            if wow and not self.wow:
                nx["live"] = nx["full"] = now            # jeu lancé : données à jour avant la connexion
            self.wow = wow
        can_get = in_guild or b._config.get("apiKey")
        # SavedVariables enregistrées par le jeu (1,5 s sans nouvel avis : écriture finie) ou bouton Push
        saved = self.sv_changed and now - self.sv_changed >= 1.5
        if saved or "push" in self.want or now >= nx["push"]:
            manual = "push" in self.want
            self.want.discard("push")
            if saved:
                self.sv_changed = 0
            before = self.state["sent"].get("t")
            self.run_busy("push" if manual or saved else "", self.push, b, False, bool(manual or saved or self.wow))
            nx["push"] = now + 60                        # filet si un avis de Windows manque
            if saved and can_get:
                nx["get"] = min(nx["get"], max(now, (self.state.get("lastGet") or 0) + GET_GAP))
            elif before != self.state["sent"].get("t") and can_get:
                nx["get"] = min(nx["get"], max(now, (self.state.get("lastGet") or 0) + GET_GAP))
        if can_get and ("get" in self.want or now >= nx["get"]):
            self.want.discard("get")
            self.run_busy("get", self.get, b)
            nx["get"] = time.time() + max(15, int(b._config.get("autoSyncMinutes") or 0) or 60) * 60
            nx["live"] = nx["full"] = time.time() + 15
        elif in_guild and self.wow and now >= nx["live"]:
            full = now >= nx["full"]
            b.live(full)
            nx["live"] = now + LIVE_GAP
            if full:
                nx["full"] = now + FULL_GAP
        if now >= nx["update"]:
            nx["update"] = now + 6 * 3600
            self.update = b.check_update() if getattr(sys, "frozen", False) else None
            if self.update and self.told_update != self.update["version"]:
                self.told_update = self.update["version"]
                self.notify(T("Guild Tool {0} is available: open Settings to update.", self.update["version"]))
        self.refresh()

    def loop(self):
        if self.state.get("autostart") is None and getattr(sys, "frozen", False):
            self.state["autostart"] = autostart(True)
            self.save()
        elif self.state.get("autostart") and getattr(sys, "frozen", False):
            autostart(True)                  # lancement avec Windows : cet exe (ancien GuildToolSync.exe remplacé)
        Watcher(self.sv_dirs, self.on_sv_change, self.stop).start()
        while not self.stop.is_set():
            with self.lock:
                try:
                    self.step()
                except Exception as e:
                    traceback.print_exc()
                    self.error = str(e)
                    self.refresh()
            self.wake.wait(3 if not self.sv_changed else 0.5)
            self.wake.clear()


class Api:
    """Appelé par la fenêtre (window.pywebview.api.*)."""

    def __init__(self, s):
        self._s = s

    def state(self):
        return self._s.ui_state()

    def login(self):
        def go(b):
            r = b.cloud_login()
            if not r.get("ok"):
                raise RuntimeError(r.get("error"))
            self._s.next["get"] = 0
        self._s.in_thread("login", go)

    def logout(self):
        def go(b):
            b.cloud_logout()
            self._s.state["sent"] = {}
            self._s.save()
        self._s.in_thread("logout", go)

    def set_guild(self, gid):
        def go(b):
            r = b.cloud_guild(str(gid))
            if not r.get("ok"):
                raise RuntimeError(r.get("error"))
            self._s.state["lastGet"] = int(time.time())
            self._s.save()
        self._s.in_thread("get", go)

    def pick_folder(self):
        def go(b):
            r = b.pick_wow_folder()
            if not r.get("ok"):
                raise RuntimeError(r.get("error"))
            if r.get("path"):
                self._s.addon_update(b)
                self._s.want.update(("push", "get"))
        self._s.in_thread("folder", go)

    def push(self):
        self._s.want.add("push")
        self._s.wake.set()

    def get(self):
        self._s.want.add("get")
        self._s.wake.set()

    def set_autostart(self, on):
        self._s.state["autostart"] = autostart(bool(on))
        self._s.save()

    def open_web(self):
        webbrowser.open(WEB_URL)

    def open_app(self):
        threading.Thread(target=self._s.show_app, daemon=True).start()

    def update(self):
        def go(b):
            b.check_update = lambda: self._s.update
            r = b.self_update()
            if r.get("error"):
                raise RuntimeError(r["error"])
        self._s.in_thread("update", go)

    def minimize(self):
        if self._s.window:
            self._s.window.minimize()

    def hide(self):
        self._s.on_closing()


k32.CreateEventW.restype = wt.HANDLE
k32.CreateEventW.argtypes = [ctypes.c_void_p, wt.BOOL, wt.BOOL, wt.LPCWSTR]
k32.OpenEventW.restype = wt.HANDLE
k32.OpenEventW.argtypes = [wt.DWORD, wt.BOOL, wt.LPCWSTR]
k32.SetEvent.argtypes = [wt.HANDLE]
k32.WaitForSingleObject.argtypes = [wt.HANDLE, wt.DWORD]


def no_web_cache():
    """Fichiers de la page servis avec « Cache-Control: no-cache » (revalidés par leur ETag : 304 si inchangés) ; exe
    différent du dernier lancement (taille + date) : cache disque de WebView2 vidé (anciennes pages gardées)."""
    try:
        import bottle
        if not getattr(bottle.static_file, "_gt", False):
            orig = bottle.static_file

            def static_file(*a, **k):
                r = orig(*a, **k)
                try:
                    r.set_header("Cache-Control", "no-cache")
                except Exception:
                    pass
                return r
            static_file._gt = True
            bottle.static_file = static_file
    except Exception as e:
        log("no-cache :", e)
    try:
        import shutil
        exe = sys.executable
        stamp = "%d:%d" % (os.path.getsize(exe), int(os.path.getmtime(exe)))
        mark = os.path.join(app.APP_DIR, "webbuild.txt")
        old = open(mark, encoding="utf-8").read().strip() if os.path.exists(mark) else ""
        if old != stamp:
            base = os.path.join(app.APP_DIR, "webview", "EBWebView", "Default")
            for sub in ("Cache", "Code Cache"):
                shutil.rmtree(os.path.join(base, sub), ignore_errors=True)
            open(mark, "w", encoding="utf-8").write(stamp)
            log("nouvel exe : cache de WebView2 vidé")
    except Exception as e:
        log("cache :", e)


def main():
    global TRAY
    # une seule fois par session Windows : relancé alors qu'il tourne déjà -> l'appli s'ouvre dans celui qui tourne
    # (lancement avec Windows : rien)
    k32.CreateMutexW(None, False, "Local\\GuildToolHost")
    if ctypes.get_last_error() == 183:       # ERROR_ALREADY_EXISTS
        if "--startup" not in sys.argv:
            h = k32.OpenEventW(0x0002, False, "Local\\GuildToolOpenApp")        # EVENT_MODIFY_STATE
            if h:
                k32.SetEvent(h)
                k32.CloseHandle(h)
        return
    # anciennes versions : l'appli (GuildTool.exe) ouverte mettait GuildTool Sync en pause, et GuildTool Sync lancé
    # avec Windows s'arrête s'il tourne déjà -> les deux verrous gardés tant que cet exe tourne
    k32.CreateMutexW(None, False, "Local\\GuildToolApp")
    k32.CreateMutexW(None, False, "Local\\GuildToolSync")
    open_ev = k32.CreateEventW(None, False, False, "Local\\GuildToolOpenApp")
    TRAY = s = Sync()
    log("démarrage", app.APP_VERSION, " ".join(sys.argv[1:]))
    webview.settings["DRAG_REGION_DIRECT_TARGET_ONLY"] = True
    s.window = webview.create_window("Guild Tool", os.path.join(app.BASE_DIR, "sync.html"), js_api=Api(s),
                                     width=460, height=640, resizable=False, frameless=True, easy_drag=False,
                                     background_color="#1e1f24", hidden=True)
    s.window.events.closing += s.on_closing

    def wait_open():
        while not s.stop.is_set():
            if k32.WaitForSingleObject(open_ev, 1000) == 0:
                log("exe relancé : ouverture de l'appli")
                s.show_app()
    threading.Thread(target=s.icon.run, kwargs={"setup": lambda icon: setattr(icon, "visible", True)}, daemon=True).start()
    threading.Thread(target=s.loop, daemon=True).start()
    threading.Thread(target=wait_open, daemon=True).start()

    def started():
        # lancé à la main : l'appli ; avec Windows : seulement l'icône (synchro de fond)
        if "--startup" not in sys.argv:
            s.show_app()
    # pages toujours revalidées (sinon WebView2 gardait l'ancien app.js d'une version à l'autre : le serveur de
    # pywebview n'envoie pas d'en-tête de cache) ; cache disque du navigateur vidé quand l'exe a changé
    no_web_cache()
    # un seul serveur (Settings et appli) sur le port de l'ancien exe (42001) et son stockage : préférences
    # d'affichage de l'appli gardées
    webview.start(started, debug="--debug" in sys.argv, private_mode=False, http_port=app.free_port(42001),
                  storage_path=os.path.join(app.APP_DIR, "webview"))
    s.quit()


if __name__ == "__main__":
    main()
