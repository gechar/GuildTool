"use strict";
// Guild Tool Sync : fenêtre du compagnon. Tout est fait par sync.py (window.pywebview.api) ; la fenêtre relit l'état
// toutes les secondes. Langue : celle de Windows (français ou anglais).
const FR = {
  "Discord account": "Compte Discord", "Log in with Discord": "Se connecter avec Discord", "Log out": "Se déconnecter",
  "Not logged in": "Pas connecté", "Guild": "Guilde", "Game folder": "Dossier du jeu", "Browse…": "Parcourir…",
  "Your game version folder, the one that contains WTF and Interface (for example _forever_).":
    "Le dossier de ta version du jeu, celui qui contient WTF et Interface (par exemple _forever_).",
  "Game folder not found: choose it.": "Dossier du jeu introuvable : choisis-le.",
  "Synchronize": "Synchroniser",
  "Sends your game data (SavedVariables) and your changes to the guild server.":
    "Envoie tes données du jeu (SavedVariables) et tes changements au serveur de la guilde.",
  "Gets the guild data (events, comps, assigns…) and writes it for the addon: /reload in game.":
    "Récupère les données de la guilde (events, compos, assigns…) et les écrit pour l'addon : /reload en jeu.",
  "Automatic: as soon as the game saves its SavedVariables (/reload, logout), what changed is sent, then the addon data is updated. Guild changes arrive live.":
    "Automatique : dès que le jeu enregistre ses SavedVariables (/reload, déconnexion), ce qui a changé est envoyé, puis les données de l'addon sont mises à jour. Les changements de la guilde arrivent en direct.",
  "Start with Windows": "Lancer avec Windows", "Open Guild Tool (web)": "Ouvrir Guild Tool (web)",
  "Update to {0}": "Mettre à jour en {0}", "Minimize": "Réduire",
  "Close (keeps running next to the clock)": "Fermer (continue près de l'horloge)",
  "last: {0}": "dernier : {0}", "never": "jamais", "{0} file(s) sent": "{0} fichier(s) envoyé(s)",
  "Choose your guild": "Choisis ta guilde",
};
let LANG = "en", ST = null;
const L = (s, ...a) => (LANG === "fr" && FR[s] || s).replace(/\{(\d)\}/g, (_, i) => a[i]);
const $ = s => document.querySelector(s);
const api = () => window.pywebview.api;
const esc = s => String(s == null ? "" : s).replace(/[&<>"]/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);
function when(t) {
  if (!t) return L("never");
  const d = new Date(t * 1000), today = new Date().toDateString() === d.toDateString();
  return d.toLocaleString(LANG === "fr" ? "fr-FR" : "en-GB", today ? { hour: "2-digit", minute: "2-digit" }
    : { day: "numeric", month: "short", hour: "2-digit", minute: "2-digit" });
}
function translate() {
  document.documentElement.lang = LANG;
  document.querySelectorAll("[data-t]").forEach(el => { el.textContent = L(el.dataset.t); });
  document.querySelectorAll("[data-tip]").forEach(el => { el.title = L(el.dataset.tip); });
}

function render() {
  const s = ST;
  const st = $("#status");
  st.className = "st-line" + (s.error ? " err" : s.warn ? " warn" : "");
  st.querySelector(".ls").textContent = s.status;
  st.title = s.status;
  // compte Discord
  const u = s.user;
  $("#avatar").hidden = !(u && u.avatar);
  if (u && u.avatar) $("#avatar").src = `https://cdn.discordapp.com/avatars/${u.id}/${u.avatar}.png?size=64`;
  $("#userName").textContent = u ? (u.globalName || u.username) : L("Not logged in");
  $("#login").hidden = !!u;
  $("#logout").hidden = !u;
  // guilde : liste des serveurs Discord, celui choisi affiché
  $("#guildSec").hidden = !(u && s.guilds.length);
  const sel = $("#guild");
  const sig = JSON.stringify([s.guilds, s.guild]);
  if (sel.dataset.sig !== sig && document.activeElement !== sel) {
    sel.dataset.sig = sig;
    sel.innerHTML = (s.guild ? "" : `<option value="" selected disabled>${esc(L("Choose your guild"))}</option>`)
      + s.guilds.map(g => `<option value="${esc(g.id)}"${g.id === s.guild ? " selected" : ""}>${esc(g.name || g.id)}</option>`).join("");
  }
  // dossier du jeu
  $("#folder").textContent = s.wowOk ? s.wowPath : (s.wowPath || "—");
  $("#folder").title = s.wowPath || "";
  $("#folder").classList.toggle("ko", !s.wowOk);
  $("#folderHelp").textContent = L(s.wowOk ? "Your game version folder, the one that contains WTF and Interface (for example _forever_)." : "Game folder not found: choose it.");
  // synchro
  const busy = !!s.busy;
  $("#push").classList.toggle("busy", s.busy === "push");
  $("#get").classList.toggle("busy", s.busy === "get");
  $("#push").disabled = busy || !u || !s.wowOk;
  $("#get").disabled = busy || !(u && s.guild) && !s.apiKey;
  $("#login").disabled = $("#browse").disabled = busy;
  $("#pushWhen").textContent = L("last: {0}", when(s.lastPush)) + (s.lastPushFiles != null ? " · " + L("{0} file(s) sent", s.lastPushFiles) : "");
  $("#getWhen").textContent = L("last: {0}", when(s.lastGet));
  $("#autostart").checked = s.autostart;
  $("#autostart").parentElement.hidden = !s.frozen;
  $("#version").textContent = "Guild Tool " + s.version;
  $("#update").hidden = !s.update;
  if (s.update) $("#update").textContent = L("Update to {0}", s.update);
}
async function refresh() {
  try {
    ST = await api().state();
    if (ST.lang !== LANG) { LANG = ST.lang; translate(); }
    render();
  } catch (e) { console.error(e); }
}

window.addEventListener("pywebviewready", () => {
  translate();
  refresh();
  setInterval(refresh, 1000);
});
const act = (sel, fn) => $(sel).addEventListener("click", async () => { await fn(); refresh(); });
act("#login", () => api().login());
act("#logout", () => api().logout());
act("#browse", () => api().pick_folder());
act("#push", () => api().push());
act("#get", () => api().get());
act("#openWeb", () => api().open_web());
act("#openApp", () => api().open_app());
act("#update", () => api().update());
act("#wMin", () => api().minimize());
act("#wClose", () => api().hide());
$("#guild").addEventListener("change", async e => { if (e.target.value) await api().set_guild(e.target.value); e.target.blur(); refresh(); });
$("#autostart").addEventListener("change", async e => { await api().set_autostart(e.target.checked); refresh(); });
document.addEventListener("contextmenu", e => e.preventDefault());
