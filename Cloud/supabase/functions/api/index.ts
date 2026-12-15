// Guild Tool : fonction serveur Supabase (Edge Function « api »). Appelée par l'exe avec le jeton de session
// Supabase de l'utilisateur ; elle seule écrit les membres, les droits d'officier et la clé Raid-Helper.
// Routes (champ « route » du corps JSON) :
//   join      choix du serveur de guilde : vérifie l'appartenance (jeton Discord), lit les rôles, calcule admin / officier
//   roles     (admin) rôles du serveur, pour choisir le rôle « officier »
//   settings  (officier) nom affiché de la guilde ; (admin) rôle officier
//   gsettings réglages de la guilde (doc « settings ») : seule voie d'écriture (la base refuse l'écriture directe) ;
//             chaque clé vérifiée : officier (vues de Loots, aide, grades, archives de wishlist), admin (le reste :
//             salons, rôles Discord automatiques, phase, commande, page Warcraft Logs…)
//   grant     (officier) donne / retire les droits d'officier à un membre
//   rhkey     (officier) clé Raid-Helper de la guilde, gardée côté serveur
//   rhevents  (membre) events et inscriptions Raid-Helper, lus avec cette clé
//   note      (membre) note d'un jour du calendrier, partagée avec la guilde (doc « note_AAAAMMJJ »)
//   rhcreate  event Raid-Helper : « main » (officier : salon, mention, inscriptions copiées) ou « commu » (membre)
//   rhedit    (officier) modifier un event : titre, description, date / heure, salon, mention
//   rhdelete  (officier) supprimer un event
//   rhsign    (membre) s'inscrire soi-même : « sign » (perso / spé choisis, sinon ses classes de l'Event Class),
//             « late », « tentative », « absence » ; note envoyée comme « reason » (l'API n'a pas de champ note)
//   delchar   retirer des persos de la base partagée : les siens (cachés), ou n'importe lequel (officier) ;
//             liste « chardel » {nom: date} lue par tous (le perso disparaît chez chacun)
//   relay     (membre) persos des joueurs sans l'appli, reçus en jeu par l'addon (doc « rc_<perso> »)
//   ccomp     compo d'un event communautaire (doc « ccomp_<id> ») : écrite par le créateur de l'event ou un officier
//   cassign   noms des assigns d'une compo communautaire (doc « assign_<id> »), mêmes droits
//   presence  (membre) appli ouverte / fermée (doc « online_<id Discord> ») : compteur « X Online »
//   absences  (membre) ses jours d'absence (doc « abs_<id Discord> ») : inscrit « Absence » aux events créés ces jours
//   social    Preference Score (table « social », lue / écrite ici seulement) : « get » ses notes, « set » une note,
//             « players » membres du serveur Discord, leurs rôles et le propriétaire (bot), gardés dans le doc
//             « discordmembers » (relu chez Discord au plus toutes les 10 min, force = tout de suite),
//             « pairs » (officier) sommes par paire des deux notes
//   wcl       (membre) reports Warcraft Logs de la guilde (API v2, page réglée par un admin), gardés dans le doc
//             « wcllogs » (relus au plus toutes les 10 min, force = au plus toutes les minutes)
//   dcroles   rôles Discord automatiques (classe, rôle de raid, métiers des persos partagés) : « plan » (officier),
//             « apply » / « create » (admin) ; aussi appliqués à chaque relecture des membres (social « players »)
import { createClient } from "jsr:@supabase/supabase-js@2";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false },
});
const BOT = Deno.env.get("DISCORD_BOT_TOKEN") ?? "";
const DISCORD = "https://discord.com/api/v10";
const RH = "https://raid-helper.dev/api/v4";
// Warcraft Logs : API v2 (GraphQL), identifiants d'un client créé sur https://www.warcraftlogs.com/api/clients/
const WCL_ID = Deno.env.get("WCL_CLIENT_ID") ?? "";
const WCL_SECRET = Deno.env.get("WCL_CLIENT_SECRET") ?? "";
const WCL_DEFAULT = "https://sod.warcraftlogs.com/guild/reports-list/733861";
const ADMIN_BITS = 0x8n | 0x20n; // Administrateur, Gérer le serveur
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, apikey, content-type" };

class Fail extends Error {
  constructor(public status: number, message: string) { super(message); }
}

async function call(url: string, init: RequestInit = {}) {
  const r = await fetch(url, init);
  const text = await r.text();
  if (!r.ok) throw new Fail(r.status === 401 ? 401 : 502, `${url.split("?")[0]}: HTTP ${r.status} ${text.slice(0, 200)}`);
  return text ? JSON.parse(text) : null;
}
const asUser = (path: string, token: string) => call(DISCORD + path, { headers: { Authorization: "Bearer " + token } });
const asBot = (path: string) => {
  if (!BOT) throw new Fail(503, "No bot token on the server.");
  return call(DISCORD + path, { headers: { Authorization: "Bot " + BOT } });
};
const botPost = (path: string, body: unknown) => {
  if (!BOT) throw new Fail(503, "No bot token on the server.");
  return call(DISCORD + path, { method: "POST", headers: { Authorization: "Bot " + BOT, "Content-Type": "application/json" },
                                body: JSON.stringify(body) });
};
const isAdmin = (g: { owner?: boolean; permissions?: string }) =>
  !!g.owner || (BigInt(g.permissions || "0") & ADMIN_BITS) !== 0n;
// id Discord de l'utilisateur : celui de son identité Discord (écrite par Supabase à la connexion OAuth), JAMAIS
// user_metadata, que l'utilisateur peut modifier lui-même (usurpation)
const discordIdOf = (user: any) => {
  const i = (user.identities || []).find((x: any) => x.provider === "discord");
  const id = String(i?.identity_data?.provider_id || i?.identity_data?.sub || i?.id || "");
  return /^\d{5,25}$/.test(id) ? id : "";
};

async function caller(req: Request) {
  const jwt = (req.headers.get("Authorization") || "").replace(/^Bearer /, "");
  const { data, error } = await db.auth.getUser(jwt);
  if (error || !data.user) throw new Fail(401, "Not signed in");
  const discordId = discordIdOf(data.user);
  if (!discordId) throw new Fail(401, "No Discord account on this session: log in with Discord again.");
  return { id: data.user.id, discordId };
}

// 3. membre de la guilde, revérifié chez Discord par le bot au plus toutes les 6 h : parti / exclu du serveur =
// supprimé (avec ses droits donnés) ; rôles, admin et officier recalculés. Bot indisponible : le statut d'officier
// non revérifié depuis 7 jours expire.
const RECHECK_MS = 6 * 3600 * 1000, OFFICER_TTL_MS = 7 * 86400 * 1000;
async function member(userId: string, guildId: string) {
  const { data } = await db.from("members").select("*").eq("guild_id", guildId).eq("user_id", userId).maybeSingle();
  if (!data) throw new Fail(403, "Not a member of this guild in Guild Tool: choose the server again.");
  if (Date.now() - Number(data.t || 0) < RECHECK_MS) return data;
  return await recheck(data);
}
async function dropMember(m: any) {
  await db.from("members").delete().eq("guild_id", m.guild_id).eq("user_id", m.user_id);
  await db.from("grants").delete().eq("guild_id", m.guild_id).eq("discord_id", m.discord_id);
}
async function recheck(m: any) {
  let dm: any, g: any;
  try {
    dm = await asBot(`/guilds/${m.guild_id}/members/${m.discord_id}`);
    g = await asBot(`/guilds/${m.guild_id}`);
  } catch (e) {
    const msg = String((e as Error).message);
    if (/HTTP 404/.test(msg)) {
      await dropMember(m);
      throw new Fail(403, "You are no longer on this Discord server.");
    }
    // bot absent / Discord indisponible : le statut d'officier non revérifié depuis 7 jours expire
    if (m.officer && !m.admin && Date.now() - Number(m.t || 0) > OFFICER_TTL_MS) {
      await db.from("members").update({ officer: false }).eq("guild_id", m.guild_id).eq("user_id", m.user_id);
      return { ...m, officer: false };
    }
    return m;
  }
  const byId = Object.fromEntries(((g?.roles || []) as any[]).map(r => [r.id, r]));
  const roles = ((dm?.roles || []) as string[]).map(id => byId[id] ? { id, name: byId[id].name, color: byId[id].color, position: byId[id].position } : { id })
    .sort((a: any, b: any) => (b.position || 0) - (a.position || 0));
  const perms = [m.guild_id, ...(dm?.roles || [])].reduce((a: bigint, id: string) => a | BigInt(byId[id]?.permissions || "0"), 0n);
  const admin = String(g?.owner_id || "") === String(m.discord_id) || (perms & ADMIN_BITS) !== 0n;
  const officer = await officerFlag(m.guild_id, m.discord_id, admin, roles);
  const upd = { roles, admin, officer, nick: dm?.nick ?? m.nick, t: Date.now() };
  await db.from("members").update(upd).eq("guild_id", m.guild_id).eq("user_id", m.user_id);
  return { ...m, ...upd };
}

// officier « permanent » : admin du serveur ou rôle officier (pas un droit temporaire donné par un officier) :
// seul à pouvoir donner / retirer des droits et changer la clé Raid-Helper
async function permOfficer(guildId: string, mem: any) {
  if (mem.admin) return true;
  const { data: g } = await db.from("guilds").select("officer_role").eq("id", guildId).maybeSingle();
  return !!g?.officer_role && (mem.roles || []).some((r: any) => r.id === g.officer_role);
}

// réglages de la guilde (doc « settings ») : clés qu'un officier peut changer ; toutes les autres : admin
const SETTINGS_OFFICER = new Set(["lootHideCompare", "lootHideHistory", "lootHideOrder", "wishArchHide", "help", "officerRanks"]);
// permissions Discord sensibles : un rôle qui en porte une n'est jamais attribué automatiquement par le bot
const DANGER_BITS = 0x2n | 0x4n | 0x8n | 0x10n | 0x20n | 0x2000n | 0x20000n | 0x8000000n | 0x10000000n | 0x20000000n
  | 0x40000000n | 0x200000000n | 0x400000000n | 0x10000000000n;

// officier = admin du serveur, rôle officier, ou droits donnés par un officier
async function officerFlag(guildId: string, discordId: string, admin: boolean, roles: { id: string }[]) {
  if (admin) return true;
  const { data: g } = await db.from("guilds").select("officer_role").eq("id", guildId).maybeSingle();
  if (g?.officer_role && roles.some(r => r.id === g.officer_role)) return true;
  const { data: gr } = await db.from("grants").select("revoked").eq("guild_id", guildId).eq("discord_id", discordId).maybeSingle();
  return !!gr && !gr.revoked;
}

async function recomputeAll(guildId: string) {
  const { data: rows } = await db.from("members").select("user_id, discord_id, admin, roles").eq("guild_id", guildId);
  for (const m of rows || []) {
    const officer = await officerFlag(guildId, m.discord_id, m.admin, m.roles || []);
    await db.from("members").update({ officer }).eq("guild_id", guildId).eq("user_id", m.user_id);
  }
}

async function guildInfo(guildId: string) {
  const { data } = await db.from("guilds").select("id, name, icon, title, officer_role").eq("id", guildId).maybeSingle();
  const { data: s } = await db.from("guild_secrets").select("guild_id").eq("guild_id", guildId).maybeSingle();
  return { ...data, raidHelper: !!s };
}

// ---------------------------------------------------------------- Raid-Helper : création d'events, inscriptions
// Réglages de la guilde (doc « settings », choisis par un admin dans l'exe), avec les valeurs par défaut de la guilde
const RH_DEFAULTS = { rhTemplate: "wowforever", rhMainChannel: "1481727247223226449", rhCommuChannel: "1558492094581051514",
                      rhCopyFrom: "1481759652965257367", rhClassEvent: "1481777223366086809",
                      rhOfficerChannel: "1481015325855187035",
                      // salons d'archive : events des lockouts passés (déplacés au changement de lockout)
                      rhMainArchive: "1559968092774342706", rhCommuArchive: "1559968122457563166" };
const LABEL_RE = /^\s*\[(Main|Commu)\]\s*/i;
// description avec l'étiquette du type d'event en tête (« [Main] » / « [Commu] »), l'ancienne étiquette remplacée
const labeled = (label: string, desc: string) => `[${label}] ${String(desc || "").replace(LABEL_RE, "")}`.trim().slice(0, 1500);
// salons Main Raid : 20 joueurs (rhMainChannel), 10 et 40 (vides : pas utilisés)
const mainLive = (s: Record<string, string>, chan: string) =>
  !!chan && [s.rhMainChannel, s.rhMain10Channel, s.rhMain40Channel].some(c => c && String(c) === chan);
// type d'un salon : main / commu (salon d'archive compris), sinon null
function chanKind(s: Record<string, string>, chan: string) {
  if (mainLive(s, chan) || chan === String(s.rhMainArchive)) return "Main";
  if (chan === String(s.rhCommuChannel) || chan === String(s.rhCommuArchive)) return "Commu";
  return null;
}
// début du lockout en cours : mercredi 5 h, heure de Paris (reset de la guilde), en secondes
function lockoutStart(nowMs = Date.now()) {
  const parts = (ms: number) => Object.fromEntries(new Intl.DateTimeFormat("en-GB", { timeZone: "Europe/Paris", year: "numeric",
    month: "2-digit", day: "2-digit", hour: "2-digit", minute: "2-digit", weekday: "short", hourCycle: "h23" })
    .formatToParts(new Date(ms)).map(p => [p.type, p.value]));
  const p = parts(nowMs);
  const dow = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"].indexOf(p.weekday) + 1;
  let back = (dow - 3 + 7) % 7;
  if (back === 0 && +p.hour < 5) back = 7;
  // 5 h à Paris ce jour-là : décalage de Paris lu à cette date (heure d'été / d'hiver)
  const localMs = Date.UTC(+p.year, +p.month - 1, +p.day - back, 5, 0);
  const q = parts(localMs);
  const offset = Date.UTC(+q.year, +q.month - 1, +q.day, +q.hour, +q.minute) - localMs;
  return Math.floor((localMs - offset) / 1000);
}
const SPECIAL = new Set(["Absence", "Late", "Tentative", "Bench"]);

async function guildSettings(guildId: string) {
  const { data } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", "settings").maybeSingle();
  return { ...RH_DEFAULTS, ...(data?.data || {}) } as Record<string, string>;
}
async function rhKey(guildId: string) {
  const { data: s } = await db.from("guild_secrets").select("raid_helper_key").eq("guild_id", guildId).maybeSingle();
  if (!s) throw new Fail(404, "No Raid-Helper key for this guild yet: an officer must set it (Settings > Admin).");
  return s.raid_helper_key as string;
}
const rhPost = (key: string, url: string, body: unknown) =>
  call(url, { method: "POST", headers: { Authorization: key, "Content-Type": "application/json; charset=utf-8" }, body: JSON.stringify(body) });
// inscription d'un membre ; les statuts (Late…) sont envoyés sans spé si le template n'en veut pas
// Chaque template range les spés sous ses propres « classes » (Shaman, ou Tank / Healer / Melee / Ranged…) :
// classe refusée -> celle du template de l'event qui contient cette spé
async function templateClass(key: string, eventId: string, className: string, specName: string) {
  const ev = await call(`${RH}/events/${eventId}`, { headers: { Authorization: key } });
  const classes: any[] = ev?.classes || [];
  const has = (c: any) => (c.specs || []).some((s: any) => s.name === specName);
  const same = classes.find(c => c.name === className);
  if (same && has(same)) return className;
  return (classes.find(has) || {}).name || className;
}
async function addSignup(key: string, eventId: string, userId: string, className: string, specName?: string,
                         extra: Record<string, string> = {}) {
  const url = `${RH}/events/${eventId}/signups`;
  const post = (c: string, s?: string) => rhPost(key, url, s ? { userId, className: c, specName: s, ...extra } : { userId, className: c, ...extra });
  try {
    return await post(className, specName);
  } catch (e) {
    if (!specName) throw e;
    if (/className/i.test((e as Error).message)) {
      const c2 = await templateClass(key, eventId, className, specName);
      if (c2 !== className) return await post(c2, specName);
    }
    return await post(className);
  }
}
// Event changé par Guild Tool : relu (un seul appel) et rangé dans la base (doc « rhev_<id> ») ; les exe le
// reçoivent par leur synchro directe et le remplacent sans recharger tout Raid-Helper
async function liveEvent(guildId: string, key: string, eventId: string, opts: { deleted?: boolean; ev?: any } = {}) {
  try {
    let data: any = { id: String(eventId), deleted: true };
    if (!opts.deleted) {
      const ev = opts.ev || await call(`${RH}/events/${eventId}`, { headers: { Authorization: key } });
      data = { id: String(ev.id || eventId), title: ev.title, displayTitle: ev.displayTitle, startTime: ev.startTime,
        channelId: ev.channelId, channelName: ev.channelName, leaderId: ev.leaderId, leaderName: ev.leaderName,
        description: ev.description,
        signUps: (ev.signUps || []).map((s: any) => ({ id: s.id, userId: s.userId, name: s.name, className: s.className,
          specName: s.specName, status: s.status, position: s.position })) };
    }
    await db.from("docs").upsert({ guild_id: guildId, id: "rhev_" + eventId, t: Math.floor(Date.now() / 1000), data });
  } catch (e) { console.error("liveEvent", e); }
}
const rhSend = (key: string, method: string, url: string, body?: unknown) =>
  call(url, { method, headers: { Authorization: key, "Content-Type": "application/json; charset=utf-8" },
              body: body === undefined ? undefined : JSON.stringify(body) });

// Ménage des events Raid-Helper (appelé à la lecture des events, au plus une fois par minute pour la guilde) :
//  - events des lockouts passés des salons Main / Commu : déplacés dans le salon d'archive correspondant ;
//  - events Main / Commu sans leur étiquette en tête de la description (créés directement sur Discord) : ajoutée.
// Les events de référence (Event Class, copie des inscriptions) ne sont jamais touchés. Renvoie les ids modifiés.
// Détail de plusieurs events Raid-Helper sans dépasser le quota « event1 » (20 / 5 s, 100 / min par clé) :
// au plus 15 par 5 s et `max` par appel ; 429 : une attente (si courte) puis un nouvel essai ; le reste -> pending
const RH_FETCH_MAX = 30;
const sleep = (ms: number) => new Promise(r => setTimeout(r, ms));
async function rhEventsPaced(key: string, ids: string[], max: number) {
  const got: any[] = [], stamps: number[] = [];
  const one = (id: string) => call(`${RH}/events/${id}`, { headers: { Authorization: key } });
  let i = 0;
  for (; i < ids.length && got.length < max; i++) {
    while (stamps.length && Date.now() - stamps[0] > 5000) stamps.shift();
    if (stamps.length >= 15) await sleep(5100 - (Date.now() - stamps[0]));
    stamps.push(Date.now());
    try {
      got.push(await one(ids[i]));
    } catch (e) {
      const msg = String((e as Error).message);
      if (/HTTP 404/.test(msg)) continue;                  // supprimé entre la liste et le détail
      const wait = /HTTP 429/.test(msg) ? Number((/Try again in (\d+)/.exec(msg) || [])[1] ?? 99) : -1;
      if (wait < 0) throw e;
      if (wait > 8) break;
      await sleep((wait + 1) * 1000);
      try { got.push(await one(ids[i])); } catch { break; }
    }
  }
  return { got, pending: ids.slice(i) };
}

async function housekeep(guildId: string, key: string, events: any[]) {
  const now = Math.floor(Date.now() / 1000);
  const { data: lock } = await db.from("docs").select("t").eq("guild_id", guildId).eq("id", "hk_lock").maybeSingle();
  if (lock && now - Number(lock.t || 0) < 60) return [];
  await db.from("docs").upsert({ guild_id: guildId, id: "hk_lock", t: now, data: {} });
  const s = await guildSettings(guildId);
  const keep = new Set([String(s.rhClassEvent || ""), String(s.rhCopyFrom || "")]);
  const ws = lockoutStart();
  const changed: string[] = [];
  for (const ev of events) {
    const id = String(ev?.id || ""), chan = String(ev?.channelId || "");
    if (!/^\d+$/.test(id) || keep.has(id)) continue;
    const kind = chanKind(s, chan);
    if (!kind) continue;
    const body: Record<string, unknown> = {};
    const archive = kind === "Main" ? String(s.rhMainArchive || "") : String(s.rhCommuArchive || "");
    const live = kind === "Main" ? mainLive(s, chan) : chan === String(s.rhCommuChannel);
    if (live && Number(ev.startTime || 0) < ws && /^\d+$/.test(archive) && archive !== chan) body.channelId = archive;
    const desc = String(ev.description || "");
    if (!desc.trimStart().startsWith(`[${kind}]`)) body.description = labeled(kind, desc);
    if (!Object.keys(body).length) continue;
    try {
      await rhSend(key, "PATCH", `${RH}/events/${id}`, body);
      await liveEvent(guildId, key, id);
      changed.push(id);
    } catch (e) { console.error("housekeep", id, e); }
  }
  return changed;
}

// Membres (pas les bots) du serveur Discord, lus par le bot (« Server Members Intent » nécessaire)
async function readMembers(guildId: string) {
  const list: { id: string; name: string; username: string; roles: string[] }[] = [];
  let after = "0";
  for (let page = 0; page < 10; page++) {
    const ms = await asBot(`/guilds/${guildId}/members?limit=1000&after=${after}`);
    for (const m of ms || []) {
      if (!m.user || m.user.bot) continue;
      list.push({ id: m.user.id, name: m.nick || m.user.global_name || m.user.username, username: m.user.username, roles: m.roles || [] });
    }
    if (!ms || ms.length < 1000) break;
    after = ms[ms.length - 1].user.id;
  }
  return list;
}

// ---------- Rôles Discord automatiques (réglage d'un admin : settings.dcRoles = { on, min, map: {clé: id du rôle | "-"} })
// Clés : classe (« class:WARRIOR »), rôle de raid tiré de la spé des talents (« role:Tank », Healer, Melee, Ranged ;
// chasseur Survie = Melee) et métier (« prof:alchemy »). Sans choix de l'admin, une clé prend le rôle du serveur
// qui porte l'un de ses noms (anglais / français, pluriel compris) ; « - » = pas de rôle. Persos pris en compte : ceux
// partagés dans Guild Tool (table chars) ; classe et rôle seulement à partir du niveau min (60 par défaut), métiers à
// tout niveau. Seuls les membres qui ont partagé au moins un perso sont touchés, et seulement pour les rôles de la liste.
const DC_KEYS: [string, string[], number?][] = [
  ["class:WARRIOR", ["Warrior", "Guerrier"], 0xC69B6D], ["class:PALADIN", ["Paladin"], 0xF48CBA],
  ["class:HUNTER", ["Hunter", "Chasseur"], 0xAAD372], ["class:ROGUE", ["Rogue", "Voleur"], 0xFFF468],
  ["class:PRIEST", ["Priest", "Prêtre"], 0xF0F0F0], ["class:SHAMAN", ["Shaman", "Chaman"], 0x0070DD],
  ["class:MAGE", ["Mage"], 0x3FC7EB], ["class:WARLOCK", ["Warlock", "Démoniste"], 0x8788EE],
  ["class:DRUID", ["Druid", "Druide"], 0xFF7C0A],
  ["role:Tank", ["Tank"]], ["role:Healer", ["Healer", "Heal", "Heals", "Soigneur", "Soin", "Soins"]],
  ["role:Melee", ["Melee", "Mêlée", "Melee DPS", "DPS Melee", "DPS Mêlée", "CAC", "DPS CAC", "Corps à corps"]],
  ["role:Ranged", ["Ranged", "Range", "Ranged DPS", "DPS Ranged", "Range DPS", "DPS Range", "Distance", "DPS Distance", "Caster"]],
  ["prof:alchemy", ["Alchemy", "Alchemist", "Alchimie", "Alchimiste"]],
  ["prof:blacksmithing", ["Blacksmithing", "Blacksmith", "Forge", "Forgeron"]],
  ["prof:enchanting", ["Enchanting", "Enchanter", "Enchantement", "Enchanteur"]],
  ["prof:engineering", ["Engineering", "Engineer", "Ingénierie", "Ingénieur"]],
  ["prof:herbalism", ["Herbalism", "Herbalist", "Herboristerie", "Herboriste"]],
  ["prof:leatherworking", ["Leatherworking", "Leatherworker", "Travail du cuir", "Travailleur du cuir"]],
  ["prof:mining", ["Mining", "Miner", "Minage", "Mineur"]],
  ["prof:skinning", ["Skinning", "Skinner", "Dépeçage", "Dépeceur"]],
  ["prof:tailoring", ["Tailoring", "Tailor", "Couture", "Couturier"]],
  ["prof:cooking", ["Cooking", "Cook", "Cuisine", "Cuisinier"]],
  ["prof:firstaid", ["First Aid", "Secourisme", "Secouriste"]],
  ["prof:fishing", ["Fishing", "Fisher", "Fisherman", "Pêche", "Pêcheur"]],
];
// nom comparable : sans accents, emojis ni ponctuation, minuscules, sans « s » final (« Guerriers » = « guerrier »)
const dcNorm = (s: string) => String(s || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase()
  .replace(/[^a-z0-9]+/g, " ").trim().split(" ").map(w => w.length > 3 ? w.replace(/s$/, "") : w).join(" ");
const DC_ALIAS: Record<string, string> = {};
for (const [k, names] of DC_KEYS) for (const n of names) DC_ALIAS[dcNorm(n)] = k;
// arbres de talents dans l'ordre du jeu -> spé (= TALENT_SPECS d'app.py) ; spé -> rôle (= SPECS de data.js, sauf le
// chasseur Survie : Melee pour les rôles Discord)
const TALENT_SPECS: Record<string, string[]> = { WARRIOR: ["Arms", "Fury", "Protection"], PALADIN: ["Holy", "Protection", "Retribution"],
  DRUID: ["Balance", "Feral", "Restoration"], PRIEST: ["Discipline", "Holy", "Shadow"], SHAMAN: ["Elemental", "Enhancement", "Restoration"],
  ROGUE: ["Assassination", "Combat", "Subtlety"], HUNTER: ["Beastmastery", "Marksmanship", "Survival"], MAGE: ["Arcane", "Fire", "Frost"],
  WARLOCK: ["Affliction", "Demonology", "Destruction"] };
const SPEC_ROLE: Record<string, string> = { Protection: "Tank", Holy: "Healer", Discipline: "Healer", Restoration: "Healer",
  Arms: "Melee", Fury: "Melee", Retribution: "Melee", Feral: "Melee", Enhancement: "Melee", Assassination: "Melee", Combat: "Melee",
  Subtlety: "Melee", Survival: "Melee", Balance: "Ranged", Shadow: "Ranged", Elemental: "Ranged", Beastmastery: "Ranged",
  Marksmanship: "Ranged", Arcane: "Ranged", Fire: "Ranged", Frost: "Ranged", Affliction: "Ranged", Demonology: "Ranged", Destruction: "Ranged" };
const MANAGE_ROLES = 0x10000000n;

// rôle de raid d'un perso : arbre le plus rempli de sa spé de talents active
function talentRole(cls: string, talents: any) {
  const names = TALENT_SPECS[cls];
  if (!names || !talents || typeof talents !== "object") return null;
  const specs = Object.values(talents).filter((s: any) => s && typeof s === "object") as any[];
  const spec = specs.find(s => s.active) || specs[0];
  const pts = Object.values(spec?.tabs || {}).map((t: any) => Number(t?.p) || 0);
  const m = Math.max(0, ...pts);
  return m ? SPEC_ROLE[names[pts.indexOf(m)]] || null : null;
}

// {id Discord: clés voulues} d'après les persos partagés
async function dcWanted(guildId: string, min: number) {
  const { data: rows, error } = await db.from("chars")
    .select("discord_id, c:data->>c, l:data->>l, profs:data->profs, talents:data->talents").eq("guild_id", guildId);
  if (error) throw new Error("characters: " + error.message);
  const out: Record<string, Set<string>> = {};
  for (const r of (rows || []) as any[]) {
    if (!r.discord_id) continue;
    const keys = out[r.discord_id] ||= new Set();
    const lvl = Number(r.l) || 0;
    if (!lvl || lvl >= min) {
      if (r.c) keys.add("class:" + r.c);
      const role = talentRole(r.c, r.talents);
      if (role) keys.add("role:" + role);
    }
    for (const p of (Array.isArray(r.profs) ? r.profs : Object.values(r.profs || {})) as any[]) {
      const k = DC_ALIAS[dcNorm(p?.n)];
      if (k && k.startsWith("prof:")) keys.add(k);
    }
  }
  return out;
}

// rôles du serveur, rôle choisi pour chaque clé, droits du bot (Gérer les rôles, rôle du bot au-dessus des rôles gérés)
async function dcContext(guildId: string, s: any) {
  const roles = ((await asBot(`/guilds/${guildId}`)).roles || []) as any[];
  const bot = await asBot(`/users/@me`);
  const bm = await asBot(`/guilds/${guildId}/members/${bot.id}`);
  const mine = roles.filter(r => r.id === guildId || (bm.roles || []).includes(r.id));
  const top = Math.max(0, ...mine.map(r => r.position));
  const perms = mine.reduce((a, r) => a | BigInt(r.permissions || "0"), 0n);
  const canManage = (perms & (0x8n | MANAGE_ROLES)) !== 0n;
  const byName: Record<string, any> = {};
  for (const r of [...roles].sort((a, b) => b.position - a.position)) {
    if (r.id !== guildId && !r.managed) byName[dcNorm(r.name)] ||= r;
  }
  const cfg = s.dcRoles || {}, map: Record<string, string> = {};
  const keys = DC_KEYS.map(([key, names]) => {
    const pick = String(cfg.map?.[key] || "");
    const role = pick === "-" ? null : pick ? roles.find(r => r.id === pick) : names.map(n => byName[dcNorm(n)]).find(Boolean);
    const bad = !role ? null : role.managed || role.id === guildId ? "managed" : role.position >= top ? "above"
      : (BigInt(role.permissions || "0") & DANGER_BITS) !== 0n ? "dangerous" : null;
    if (role && !bad) map[key] = role.id;
    return { key, role: role?.id || null, auto: !pick && !!role, off: pick === "-", missing: !!pick && pick !== "-" && !role, bad };
  });
  return { roles, map, keys, canManage, top };
}

// changements à faire : rôles voulus absents, rôles gérés présents mais plus voulus
function dcChanges(ctx: { map: Record<string, string> }, wanted: Record<string, Set<string>>, players: any[]) {
  const managed = new Set(Object.values(ctx.map)), out: { id: string; name: string; add: string[]; del: string[] }[] = [];
  for (const p of players) {
    const keys = wanted[p.id];
    if (!keys) continue;
    const want = new Set([...keys].map(k => ctx.map[k]).filter(Boolean));
    const add = [...want].filter(r => !p.roles.includes(r)), del = p.roles.filter((r: string) => managed.has(r) && !want.has(r));
    if (add.length || del.length) out.push({ id: p.id, name: p.name, add, del });
  }
  return out;
}

async function botRole(method: string, path: string) {
  for (let i = 0; i < 4; i++) {
    const r = await fetch(DISCORD + path, { method, headers: { Authorization: "Bot " + BOT, "X-Audit-Log-Reason": "Guild Tool: characters" } });
    if (r.status === 429) {
      const j = await r.json().catch(() => ({}));
      await sleep(Math.min(10, Number(j.retry_after) || 1) * 1000 + 100);
      continue;
    }
    if (!r.ok) throw new Error(`HTTP ${r.status} ${(await r.text()).slice(0, 150)}`);
    return;
  }
  throw new Error("Discord rate limit");
}

// applique les changements (au plus max, et au plus ~90 s) ; rôles des joueurs (players) mis à jour sur place
async function dcApply(guildId: string, changes: ReturnType<typeof dcChanges>, players: any[], max: number) {
  const byId = Object.fromEntries(players.map(p => [p.id, p])), end = Date.now() + 90 * 1000;
  let done = 0, left = 0;
  const errors: string[] = [];
  for (const c of changes) {
    for (const [method, list] of [["PUT", c.add], ["DELETE", c.del]] as const) {
      for (const r of list) {
        if (done >= max || Date.now() > end || errors.length >= 5) { left++; continue; }
        try {
          await botRole(method, `/guilds/${guildId}/members/${c.id}/roles/${r}`);
          done++;
          const p = byId[c.id];
          p.roles = method === "PUT" ? [...p.roles, r] : p.roles.filter((x: string) => x !== r);
        } catch (e) {
          errors.push(`${c.name}: ${(e as Error).message}`);
        }
      }
    }
  }
  return { done, left, error: errors.length ? "Discord roles: " + errors.join(" · ") : null };
}

async function dcSync(guildId: string, s: any, players: any[], max: number) {
  const ctx = await dcContext(guildId, s);
  if (!ctx.canManage) return { t: Date.now(), done: 0, left: 0, error: "Discord roles: the bot needs the « Manage Roles » permission." };
  const changes = dcChanges(ctx, await dcWanted(guildId, Number(s.dcRoles?.min) || 60), players);
  return { t: Date.now(), ...(await dcApply(guildId, changes, players, max)) };
}

// données relayées (persos) : objets / listes / nombres / booléens / chaînes sans « < > " ` », profondeur 8 au plus
function cleanValue(v: unknown, depth: number): boolean {
  if (depth > 8) return false;
  if (v === null || typeof v === "number" || typeof v === "boolean") return true;
  if (typeof v === "string") return v.length <= 4000 && !/[<>"`]/.test(v);
  if (Array.isArray(v)) return v.length <= 500 && v.every(x => cleanValue(x, depth + 1));
  if (typeof v === "object") return Object.entries(v as object).length <= 500
    && Object.entries(v as object).every(([k, x]) => k.length <= 80 && !/[<>"`]/.test(k) && cleanValue(x, depth + 1));
  return false;
}

const routes: Record<string, (req: Request, body: any) => Promise<unknown>> = {
  async join(req, { guildId, discordToken }) {
    const me = await caller(req);
    const user = await asUser("/users/@me", discordToken);
    if (user.id !== me.discordId) throw new Fail(403, "Discord account mismatch.");
    const g = (await asUser("/users/@me/guilds", discordToken)).find((x: any) => x.id === guildId);
    if (!g) throw new Fail(403, "You are not on this Discord server.");
    const m = await asUser(`/users/@me/guilds/${guildId}/member`, discordToken);
    let roles = (m.roles || []).map((id: string) => ({ id }));
    try {
      const byId = Object.fromEntries((await asBot(`/guilds/${guildId}/roles`)).map((r: any) => [r.id, r]));
      roles = roles.map((r: any) => byId[r.id] ? { id: r.id, name: byId[r.id].name, color: byId[r.id].color, position: byId[r.id].position } : r)
        .sort((a: any, b: any) => (b.position || 0) - (a.position || 0));
    } catch { /* bot absent du serveur : rôles sans nom */ }
    const admin = isAdmin(g);
    await db.from("guilds").upsert({ id: guildId, name: g.name, icon: g.icon, updated_at: new Date().toISOString() });
    const officer = await officerFlag(guildId, user.id, admin, roles);
    await db.from("members").upsert({
      guild_id: guildId, user_id: me.id, discord_id: user.id, username: user.username,
      name: user.global_name || user.username, nick: m.nick, roles, admin, officer, t: Date.now(),
    });
    return { guild: await guildInfo(guildId), member: { nick: m.nick, roles, admin, officer } };
  },

  async roles(req, { guildId }) {
    const me = await caller(req);
    if (!(await member(me.id, guildId)).admin) throw new Fail(403, "Only the server admins can choose the officer role.");
    const roles = (await asBot(`/guilds/${guildId}/roles`)).filter((r: any) => r.name !== "@everyone" && !r.managed);
    return { roles: roles.sort((a: any, b: any) => b.position - a.position).map((r: any) => ({ id: r.id, name: r.name, color: r.color })) };
  },

  async settings(req, { guildId, title, officerRole }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    const patch: Record<string, unknown> = {};
    if (title !== undefined) {
      if (!mem.officer) throw new Fail(403, "Officers only.");
      patch.title = String(title || "").slice(0, 60) || null;
    }
    if (officerRole !== undefined) {
      if (!mem.admin) throw new Fail(403, "Only the server admins can choose the officer role.");
      patch.officer_role = officerRole || null;
    }
    await db.from("guilds").update(patch).eq("id", guildId);
    if (officerRole !== undefined) await recomputeAll(guildId);
    return { guild: await guildInfo(guildId) };
  },

  // réglages de la guilde : data = réglages voulus (tous) ; seules les clés que l'appelant a le droit de changer
  // sont prises (les autres gardent la valeur du serveur) ; t = date (s) des réglages, jamais plus ancienne que le serveur
  async gsettings(req, { guildId, data, t }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    if (!mem.officer) throw new Fail(403, "Officers only.");
    const want = data && typeof data === "object" && !Array.isArray(data) ? data as Record<string, unknown> : {};
    if (JSON.stringify(want).length > 100000) throw new Fail(400, "Settings too big.");
    const { data: doc } = await db.from("docs").select("t, data").eq("guild_id", guildId).eq("id", "settings").maybeSingle();
    const cur = { ...((doc?.data || {}) as Record<string, unknown>) };
    const refused: string[] = [];
    for (const [k, v] of Object.entries(want)) {
      if (k === "t" || JSON.stringify(cur[k]) === JSON.stringify(v)) continue;
      if (!mem.admin && !SETTINGS_OFFICER.has(k)) { refused.push(k); continue; }
      cur[k] = v;
    }
    const nt = Math.max(Number(doc?.t || 0) + 1, Math.floor(Date.now() / 1000));
    await db.from("docs").upsert({ guild_id: guildId, id: "settings", t: nt, data: cur });
    return { ok: true, t: nt, refused };
  },

  // t = date de la demande (ms) : la plus récente gagne ; un retrait est gardé (revoked) pour qu'une demande plus
  // ancienne arrivée en retard (faite en jeu, envoyée au /reload suivant) ne redonne pas les droits
  async grant(req, { guildId, discordId, on, t }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    if (!mem.officer || !(await permOfficer(guildId, mem))) throw new Fail(403, "Only the permanent officers (officer role or admins) can give or remove officer rights.");
    if (!/^\d{5,25}$/.test(String(discordId || ""))) throw new Fail(400, "Bad member.");
    const now = Date.now();
    const at = Math.min(Number(t) > 0 ? Number(t) : now, now);
    const { data: cur } = await db.from("grants").select("t").eq("guild_id", guildId).eq("discord_id", discordId).maybeSingle();
    if (cur && Number(cur.t || 0) > at) return { ok: true, stale: true };
    await db.from("grants").upsert({ guild_id: guildId, discord_id: discordId, granted_by: me.discordId, t: at, revoked: !on });
    const { data: rows } = await db.from("members").select("user_id, admin, roles").eq("guild_id", guildId).eq("discord_id", discordId);
    for (const m of rows || []) {
      const officer = await officerFlag(guildId, discordId, m.admin, m.roles || []);
      await db.from("members").update({ officer }).eq("guild_id", guildId).eq("user_id", m.user_id);
    }
    return { ok: true };
  },

  async rhkey(req, { guildId, apiKey }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    if (!mem.officer || !(await permOfficer(guildId, mem))) throw new Fail(403, "Only the permanent officers (officer role or admins) can change the Raid-Helper key.");
    if (!apiKey) {
      await db.from("guild_secrets").delete().eq("guild_id", guildId);
    } else {
      await call(`${RH}/servers/${guildId}/events?page=1`, { headers: { Authorization: apiKey } }); // clé valide ?
      await db.from("guild_secrets").upsert({ guild_id: guildId, raid_helper_key: apiKey });
    }
    return { guild: await guildInfo(guildId) };
  },

  async rhevents(req, { guildId, known }) {
    const me = await caller(req);
    await member(me.id, guildId);
    const { data: s } = await db.from("guild_secrets").select("raid_helper_key").eq("guild_id", guildId).maybeSingle();
    if (!s) throw new Fail(404, "No Raid-Helper key for this guild yet: an officer must set it (Settings > Admin).");
    const headers = { Authorization: s.raid_helper_key };
    // liste (bucket « events », large) : id, titre, date, salon, description, lastUpdated, sans les inscriptions
    const posted: any[] = [];
    for (let page = 1, pages = 1; page <= pages; page++) {
      const d = await call(`${RH}/servers/${guildId}/events?page=${page}`, { headers });
      posted.push(...(d.postedEvents || []));
      pages = +d.pages || 1;
    }
    // ménage (une fois par minute au plus, quel que soit le membre qui synchronise) : étiquettes et archives,
    // fait sur la liste (elle a le salon, la description et la date)
    let touched: string[] = [];
    try { touched = await housekeep(guildId, s.raid_helper_key, posted); } catch (e) { console.error("housekeep", e); }
    // détail (bucket « event1 », 20 / 5 s et 100 / min pour toute la guilde) : appli récente = seulement les events
    // changés depuis sa dernière synchro (known = {id: lastUpdated}), les plus récents d'abord ; ancienne appli = tous.
    // Archives (commencés il y a plus de 7 jours) déjà reçues par l'appli : plus jamais relues, sauf les events de
    // référence (Event Class, copie des inscriptions)
    const incremental = !!known && typeof known === "object";
    const gs = incremental ? await guildSettings(guildId) : {};
    const refs = new Set([String(gs.rhClassEvent || ""), String(gs.rhCopyFrom || "")]);
    const old = Math.floor(Date.now() / 1000) - 7 * 86400;
    posted.sort((a, b) => Number(b.startTime || 0) - Number(a.startTime || 0));
    const need = posted.filter(p => {
      const id = String(p.id);
      if (!incremental || touched.includes(id) || !(id in known)) return true;
      if (Number(p.startTime || 0) < old && !refs.has(id)) return false;
      return String(known[id] ?? "") !== String(p.lastUpdated ?? "");
    }).map(p => String(p.id));
    const { got, pending } = await rhEventsPaced(s.raid_helper_key, need, incremental ? RH_FETCH_MAX : 90);
    if (!incremental) return { events: got };
    return { events: got, pending,
             list: posted.map(p => ({ id: String(p.id), lu: p.lastUpdated ?? null, start: Number(p.startTime || 0) })) };
  },

  // compo publiée par le bot dans un salon du serveur de la guilde (texte, mentions, image PNG de la compo) :
  // officiers, ou créateur de l'event communautaire de la compo
  async post(req, { guildId, channelId, content, users, image, compId }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    if (!mem.officer) {
      const { data: cc } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", "ccomp_" + String(compId || "")).maybeSingle();
      if (!cc || String(cc.data?.owner || "") !== me.discordId) throw new Fail(403, "Officers only (or the creator of the community event).");
    }
    if (!/^\d+$/.test(String(channelId))) throw new Fail(400, "Bad channel.");
    const chans = await asBot(`/guilds/${guildId}/channels`);
    if (!(chans || []).some((c: any) => String(c.id) === String(channelId))) throw new Fail(400, "This channel is not on the guild server.");
    const payload: Record<string, unknown> = { content: String(content || "").slice(0, 2000),
      allowed_mentions: { parse: [], users: (Array.isArray(users) ? users : []).map(String).filter(u => /^\d+$/.test(u)).slice(0, 100) } };
    let r: any;
    if (image) {
      const b64 = String(image).replace(/^data:image\/png;base64,/, "");
      const bytes = Uint8Array.from(atob(b64), ch => ch.charCodeAt(0));
      const fd = new FormData();
      fd.append("payload_json", JSON.stringify({ ...payload, attachments: [{ id: 0, filename: "comp.png" }] }));
      fd.append("files[0]", new Blob([bytes], { type: "image/png" }), "comp.png");
      r = await call(`${DISCORD}/channels/${channelId}/messages`, { method: "POST", headers: { Authorization: "Bot " + BOT }, body: fd });
    } else r = await botPost(`/channels/${channelId}/messages`, payload);
    return { ok: true, id: r?.id };
  },

  // Bislist d'une spé (doc « bis_CLASSE_Spé ») écrite par un éditeur de cette spé (liste « editors », choisie par les
  // officiers) ; un officier peut aussi passer par ici. Seul un officier change la liste des éditeurs.
  async bis(req, { guildId, key, value }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    if (!/^[A-Z]+:[A-Za-z]+$/.test(String(key || ""))) throw new Fail(400, "Bad spec.");
    const id = "bis_" + String(key).replace(":", "_");
    const { data: cur } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", id).maybeSingle();
    const editors: string[] = Array.isArray(cur?.data?.editors) ? cur.data.editors.map(String) : [];
    if (!mem.officer && !editors.includes(me.discordId)) throw new Fail(403, "Only the officers and the editors of this spec can change its Bislist.");
    const v = value && typeof value === "object" ? value : {};
    // sets par phase (ph : {phase: [sets]}) en plus des anciens sets communs
    const ph = v.ph && typeof v.ph === "object" && !Array.isArray(v.ph) ? Object.fromEntries(Object.entries(v.ph)
      .filter(([k, x]) => /^\d{1,2}$/.test(k) && Array.isArray(x)).map(([k, x]) => [k, (x as any[]).slice(0, 12)])) : {};
    const data = { ep: v.ep || {}, talents: v.talents || {}, sets: Array.isArray(v.sets) ? v.sets.slice(0, 12) : [], ph,
      editors: mem.officer && Array.isArray(v.editors) ? v.editors.map(String).filter((x: string) => /^\d+$/.test(x)).slice(0, 50) : editors };
    if (JSON.stringify(data).length > 200000) throw new Fail(400, "Bislist too big.");
    const t = Math.floor(Date.now() / 1000);
    await db.from("docs").upsert({ guild_id: guildId, id, t, data });
    return { ok: true, t };
  },

  // noms des salons du serveur Discord (réglages Admin : nom affiché à la place de l'id)
  async channels(req, { guildId }) {
    const me = await caller(req);
    await member(me.id, guildId);
    const list = await asBot(`/guilds/${guildId}/channels`);
    return { channels: Object.fromEntries((list || []).filter((c: any) => [0, 5, 15].includes(c.type)).map((c: any) => [String(c.id), c.name])) };
  },

  async note(req, { guildId, day, text }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    if (!/^\d{8}$/.test(String(day))) throw new Fail(400, "Bad day.");
    const t = Math.floor(Date.now() / 1000);
    const data = { text: String(text || "").slice(0, 500), by: mem.nick || mem.name || mem.username || "", t };
    await db.from("docs").upsert({ guild_id: guildId, id: "note_" + day, t, data });
    return { ok: true, t };
  },

  async rhcreate(req, { guildId, kind, start, title, description, channel, mentions, copy }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    const main = kind === "main";
    if (main && !mem.officer) throw new Fail(403, "Officers only.");
    const s = await guildSettings(guildId), key = await rhKey(guildId);
    // salon : choisi par un officier ; sinon le salon des events communautaires
    const chan = mem.officer && channel ? String(channel) : (main ? s.rhMainChannel : s.rhCommuChannel);
    if (!/^\d+$/.test(chan || "")) throw new Fail(400, "Bad channel id.");
    const ts = Math.floor(Number(start));
    if (!ts) throw new Fail(400, "Bad date.");
    const body: Record<string, unknown> = {
      leaderId: me.discordId, templateId: String(s.rhTemplate || "wowforever"), date: String(ts), time: String(ts),
      title: String(title || "").slice(0, 100) || (main ? "Main Raid" : "Community raid"),
    };
    // étiquette du type en tête de la description : « [Main] » (Main Raid) / « [Commu] » (raid communautaire)
    const kindLabel = chanKind(s, chan) || (main ? "Main" : null);
    if (kindLabel) body.description = labeled(kindLabel, String(description || ""));
    else if (description) body.description = String(description).slice(0, 1500);
    // un joueur peut s'inscrire plusieurs fois dans la même classe (plusieurs persos)
    const adv: Record<string, unknown> = { allow_duplicate: true };
    if (mem.officer && mentions) adv.mentions = String(mentions).slice(0, 200);
    // Main Raid : inscriptions copiées de l'event de référence (comme /copy signups)
    if (main && copy && s.rhCopyFrom) adv.opt_out = String(s.rhCopyFrom);
    if (Object.keys(adv).length) body.advancedSettings = adv;
    const r = await rhPost(key, `${RH}/servers/${guildId}/channels/${chan}/event`, body);
    const id = r?.event?.id || r?.id;
    if (!id) throw new Fail(502, "Raid-Helper did not return the new event.");
    // vérification : l'event existe ; copie demandée mais aucune inscription -> copie une à une
    const headers = { Authorization: key };
    let ev = await call(`${RH}/events/${id}`, { headers });
    let copied = (ev?.signUps || []).length;
    if (main && copy && !copied && s.rhCopyFrom) {
      const src = await call(`${RH}/events/${s.rhCopyFrom}`, { headers });
      for (const su of src?.signUps || []) {
        try { await addSignup(key, id, su.userId, su.className, su.specName); copied++; } catch { /* suivante */ }
      }
      ev = await call(`${RH}/events/${id}`, { headers });
    }
    // joueurs qui ont déclaré ce jour en absence (calendrier, docs « abs_<id Discord> ») : inscrits « Absence »
    let absent = 0;
    const day = new Intl.DateTimeFormat("fr-CA", { timeZone: "Europe/Paris", year: "numeric", month: "2-digit", day: "2-digit" })
      .format(new Date(ts * 1000)).replace(/-/g, "");
    const { data: abs } = await db.from("docs").select("id, data").eq("guild_id", guildId).like("id", "abs_%");
    for (const a of abs || []) {
      if (!(a.data?.days || []).includes(day)) continue;
      try {
        await addSignup(key, String(id), a.id.slice(4), "Absence", "Absence", a.data?.name ? { name: String(a.data.name).slice(0, 40) } : {});
        absent++;
      } catch { /* suivant */ }
    }
    if (absent) ev = await call(`${RH}/events/${id}`, { headers });
    await liveEvent(guildId, key, String(id), { ev });
    return { id, copied, absent, event: ev };
  },

  async presence(req, { guildId, out }) {
    // appli ouverte (toutes les minutes) / fermée : doc « online_<id Discord> » lu par les autres exe
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    const t = Math.floor(Date.now() / 1000);
    await db.from("docs").upsert({ guild_id: guildId, id: "online_" + me.discordId, t,
      data: { on: !out, name: String(mem.nick || mem.name || mem.username || "").slice(0, 40) } });
    return { ok: true };
  },

  async absences(req, { guildId, days }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    // jours « AAAAMMJJ » à partir d'hier (le passé ne sert plus)
    const y = new Date(Date.now() - 86400000), min = +(y.getUTCFullYear() * 10000 + (y.getUTCMonth() + 1) * 100 + y.getUTCDate());
    const list = [...new Set((Array.isArray(days) ? days : []).map(String).filter(d => /^\d{8}$/.test(d) && +d >= min))].sort().slice(0, 400);
    const t = Math.floor(Date.now() / 1000);
    await db.from("docs").upsert({ guild_id: guildId, id: "abs_" + me.discordId, t,
      data: { days: list, name: String(mem.nick || mem.name || mem.username || "").slice(0, 40) } });
    return { ok: true, days: list.length };
  },

  async rhedit(req, { guildId, eventId, start, title, description, channel, mentions, dateStr, timeStr }) {
    const me = await caller(req);
    if (!(await member(me.id, guildId)).officer) throw new Fail(403, "Officers only.");
    if (!/^\d+$/.test(String(eventId))) throw new Fail(400, "Bad event.");
    const key = await rhKey(guildId);
    const body: Record<string, unknown> = {};
    if (title !== undefined) body.title = String(title || "").slice(0, 100);
    if (description !== undefined) body.description = String(description || "").slice(0, 1500);
    // la modification n'accepte pas l'unix : date « JJ-MM-AAAA » et heure « HH:MM » (format d'entrée du serveur),
    // envoyées par l'exe ; sinon calculées à l'heure de Paris
    if (start || dateStr) {
      const fmt = (o: Intl.DateTimeFormatOptions) => new Intl.DateTimeFormat("fr-FR", { timeZone: "Europe/Paris", ...o })
        .format(new Date(Math.floor(Number(start)) * 1000));
      body.date = /^\d{2}-\d{2}-\d{4}$/.test(String(dateStr || "")) ? String(dateStr)
        : fmt({ day: "2-digit", month: "2-digit", year: "numeric" }).replace(/\//g, "-");
      body.time = /^\d{2}:\d{2}$/.test(String(timeStr || "")) ? String(timeStr) : fmt({ hour: "2-digit", minute: "2-digit" });
    }
    if (channel) body.channelId = String(channel);
    if (mentions) body.advancedSettings = { mentions: String(mentions).slice(0, 200) };
    await rhSend(key, "PATCH", `${RH}/events/${eventId}`, body);
    await liveEvent(guildId, key, String(eventId));
    return { ok: true };
  },

  async rhdelete(req, { guildId, eventId }) {
    const me = await caller(req);
    if (!(await member(me.id, guildId)).officer) throw new Fail(403, "Officers only.");
    if (!/^\d+$/.test(String(eventId))) throw new Fail(400, "Bad event.");
    const key = await rhKey(guildId);
    await rhSend(key, "DELETE", `${RH}/events/${eventId}`);
    await liveEvent(guildId, key, String(eventId), { deleted: true });
    return { ok: true };
  },

  async rhsign(req, { guildId, eventId, kind, className, specName, name, note, notify, evTitle, evStart }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    // joueur pris dans la compo qui signale un retard / une absence : message du bot aux officiers
    // (pas de message quand il revient : « sign »)
    if (notify && ["late", "tentative", "absence"].includes(kind)) {
      const r = await routes.rhsign(req, { guildId, eventId, kind, className, specName, name, note });
      const s = await guildSettings(guildId);
      const { data: g } = await db.from("guilds").select("officer_role").eq("id", guildId).maybeSingle();
      // rôle des officiers : celui choisi par l'admin, sinon le rôle du serveur nommé « Officier » / « Officer(s) »
      let role = g?.officer_role || "";
      if (!role) {
        try { role = ((await asBot(`/guilds/${guildId}/roles`)) as any[]).find(x => /^offic/i.test(x.name || ""))?.id || ""; } catch { /* bot absent */ }
      }
      const label: Record<string, string> = { late: "Late", tentative: "Tentative", absence: "Absence" };
      const when = Number(evStart) ? ` <t:${Math.floor(Number(evStart))}:f>` : "";
      const content = `${role ? `<@&${role}>` : "@Officier"} <@${me.discordId}> **${label[kind]}**`
        + ` · ${String(evTitle || "").slice(0, 80)}${when}${name ? ` (${String(name).slice(0, 40)})` : ""}${note ? `\n> ${String(note).slice(0, 300)}` : ""}`;
      try {
        await botPost(`/channels/${s.rhOfficerChannel}/messages`, {
          content, allowed_mentions: { roles: role ? [role] : [], users: [me.discordId] } });
      } catch (e) {
        return { ...(r as object), pinged: false, pingError: (e as Error).message };
      }
      return { ...(r as object), pinged: true };
    }
    if (!/^\d+$/.test(String(eventId))) throw new Fail(400, "Bad event.");
    const key = await rhKey(guildId);
    // désinscription complète : toutes ses entrées retirées de l'event
    if (kind === "unsign") {
      const ev = await call(`${RH}/events/${eventId}`, { headers: { Authorization: key } });
      const mine = (ev?.signUps || []).filter((x: any) => String(x.userId) === me.discordId && x.id);
      for (const x of mine) await rhSend(key, "DELETE", `${RH}/events/${eventId}/signups/${x.id}`);
      await liveEvent(guildId, key, String(eventId));
      return { ok: true, removed: mine.length };
    }
    const status: Record<string, string> = { late: "Late", tentative: "Tentative", absence: "Absence" };
    // nom affiché sur l'event : toujours le nom Discord du joueur (jamais celui du perso) ; note envoyée comme
    // « reason » (visible dans la notification / les logs Raid-Helper)
    const extra: Record<string, string> = {};
    const dname = String(mem.nick || mem.name || mem.username || "").slice(0, 40);
    if (dname) extra.name = dname;
    if (note) extra.reason = String(note).slice(0, 200);
    let added = 0;
    if (kind === "sign" && className) {
      await addSignup(key, eventId, me.discordId, String(className), specName ? String(specName) : undefined, extra);
      added = 1;
    } else if (kind === "sign") {
      // ses inscriptions de classe dans l'« Event Class » (pas besoin de choisir sa classe)
      const s = await guildSettings(guildId);
      const src = await call(`${RH}/events/${s.rhClassEvent}`, { headers: { Authorization: key } });
      const mine = (src?.signUps || []).filter((x: any) => String(x.userId) === me.discordId && !SPECIAL.has(x.className));
      if (!mine.length) throw new Fail(404, "You have no class sign-up in the Event Class event: sign up there once with your characters.");
      for (const su of mine) { await addSignup(key, eventId, me.discordId, su.className, su.specName, extra); added++; }
    } else {
      if (!status[kind]) throw new Fail(400, "Bad sign-up kind.");
      await addSignup(key, eventId, me.discordId, status[kind], status[kind], extra);
      added = 1;
    }
    if (kind === "sign") {
      // retour après Late / Tentative / Absence : ses anciennes entrées de statut retirées s'il en reste
      try {
        const ev = await call(`${RH}/events/${eventId}`, { headers: { Authorization: key } });
        const mineAll = (ev?.signUps || []).filter((x: any) => String(x.userId) === me.discordId);
        if (mineAll.some((x: any) => !SPECIAL.has(x.className)))
          for (const x of mineAll.filter((x: any) => SPECIAL.has(x.className) && x.id))
            await rhSend(key, "DELETE", `${RH}/events/${eventId}/signups/${x.id}`);
      } catch { /* l'inscription est faite, le reste est du ménage */ }
    }
    await liveEvent(guildId, key, String(eventId));
    return { ok: true, added };
  },

  async delchar(req, { guildId, names }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    const list = (Array.isArray(names) ? names : [names]).map(n => String(n || "").slice(0, 60)).filter(Boolean).slice(0, 50);
    if (!list.length) throw new Fail(400, "No character.");
    // membre : ses persos (ou des persos jamais partagés) ; officier : tous
    const { data: rows } = await db.from("chars").select("name, owner").eq("guild_id", guildId).in("name", list);
    const allowed = list.filter(n => mem.officer || !(rows || []).some(r => r.name === n && r.owner !== me.id));
    if (!allowed.length) throw new Fail(403, "Officers only (or your own characters).");
    await db.from("chars").delete().eq("guild_id", guildId).in("name", allowed);
    const t = Math.floor(Date.now() / 1000);
    const { data: d } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", "chardel").maybeSingle();
    const tomb: Record<string, number> = { ...(d?.data || {}) };
    for (const n of allowed) tomb[n] = t;
    await db.from("docs").upsert({ guild_id: guildId, id: "chardel", t, data: tomb });
    return { ok: true, deleted: allowed, t };
  },

  // persos des joueurs sans l'appli, reçus en jeu (messages de l'addon) par un membre qui a l'appli : doc
  // « rc_<perso> » = {d: infos du perso, u: tag Discord annoncé en jeu, sp: spés choisies, t: date des infos,
  // by: id Discord du relayeur} ; jamais pour un perso partagé par son joueur (table chars : lui seul l'écrit),
  // jamais plus ancien que ce que le serveur a déjà
  async relay(req, { guildId, chars }) {
    const me = await caller(req);
    await member(me.id, guildId);
    const list = Object.entries(chars && typeof chars === "object" ? chars : {})
      .filter(([n, v]) => n.length > 0 && n.length <= 60 && v && typeof v === "object").slice(0, 60);
    if (!list.length) return { ok: true, saved: [] };
    const { data: owned } = await db.from("chars").select("name").eq("guild_id", guildId).in("name", list.map(([n]) => n));
    const skip = new Set((owned || []).map((r: { name: string }) => r.name));
    const now = Math.floor(Date.now() / 1000), saved: string[] = [];
    for (const [n, v] of list) {
      if (skip.has(n) || JSON.stringify(v).length > 60000 || /[<>"`]/.test(n) || !cleanValue(v, 0)) continue;
      const id = "rc_" + n;
      const { data: cur } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", id).maybeSingle();
      if (cur?.data && Number(cur.data.t || 0) >= Number((v as any).t || 0)) continue;
      await db.from("docs").upsert({ guild_id: guildId, id, t: now, data: { ...(v as object), by: me.discordId } });
      saved.push(n);
    }
    return { ok: true, saved };
  },

  async ccomp(req, { guildId, comp, del }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    const id = String(comp?.id || "");
    if (!/^[0-9a-z]{4,32}$/i.test(id)) throw new Fail(400, "Bad comp.");
    const evId = String(comp?.event || "");
    if (!/^\d+$/.test(evId)) throw new Fail(400, "A community comp must be linked to its event.");
    const docId = "ccomp_" + id;
    const { data: cur } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", docId).maybeSingle();
    let owner = String(cur?.data?.owner || "");
    // nouvelle compo ou autre event : l'event doit être communautaire, et créé par l'appelant (sauf officier)
    if (!owner || cur?.data?.event !== evId) {
      const s = await guildSettings(guildId);
      const ev = await call(`${RH}/events/${evId}`, { headers: { Authorization: await rhKey(guildId) } });
      if (chanKind(s, String(ev?.channelId || "")) === "Main") throw new Fail(400, "Main Raid comps are made by the officers.");
      owner = String(ev?.leaderId || "");
    }
    if (!mem.officer && owner !== me.discordId) throw new Fail(403, "Only the creator of the event (or an officer) can change its comp.");
    const t = Math.floor(Date.now() / 1000);
    const data = del ? { id, event: evId, owner, deleted: true }
      : { id, event: evId, owner, commu: true, raid: String(comp.raid || "").slice(0, 40), valid: !!comp.valid,
          c: comp.c || {}, sp: comp.sp || {}, ph: comp.ph || {} };
    if (JSON.stringify(data).length > 20000) throw new Fail(400, "Comp too big.");
    await db.from("docs").upsert({ guild_id: guildId, id: docId, t, data });
    return { ok: true, t, owner };
  },

  async cassign(req, { guildId, compId, names }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    const id = String(compId || "");
    if (!/^[0-9a-z]{4,32}$/i.test(id)) throw new Fail(400, "Bad comp.");
    const { data: cc } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", "ccomp_" + id).maybeSingle();
    if (!cc) throw new Fail(404, "Community comp not found (wait for it to be saved).");
    if (!mem.officer && String(cc.data?.owner || "") !== me.discordId) throw new Fail(403, "Only the creator of the event (or an officer) can change these assigns.");
    const n: Record<string, string> = {};
    for (const [k, v] of Object.entries(names || {})) if (typeof v === "string" && v) n[String(k).slice(0, 80)] = v.slice(0, 80);
    if (JSON.stringify(n).length > 20000) throw new Fail(400, "Too many names.");
    const t = Math.floor(Date.now() / 1000);
    await db.from("docs").upsert({ guild_id: guildId, id: "assign_" + id, t, data: { t, n } });
    return { ok: true, t };
  },

  // Notes personnelles : jamais renvoyées à quelqu'un d'autre. Officiers : pour chaque paire de joueurs, la somme des
  // poids des deux notes (1 -> -2, 2 -> -1, 3 ou pas de note -> 0, 4 -> +1, 5 -> +2), sans dire qui a noté quoi
  // Reports Warcraft Logs de la guilde (page réglée par un admin : settings.wclUrl), lus avec l'API v2 et gardés dans
  // le doc « wcllogs » (reçu par toutes les applis avec les autres docs) : relus au plus toutes les 10 min (force :
  // tout de suite, au plus une fois par minute) ; d'habitude seulement la 1re page (les plus récents), tout au 1er
  // passage ou quand la page réglée change. Échec : liste gardée, avec l'erreur.
  async wcl(req, { guildId, force }) {
    const me = await caller(req);
    await member(me.id, guildId);
    const s = await guildSettings(guildId);
    const source = String(s.wclUrl || WCL_DEFAULT).trim();
    const { data: doc } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", "wcllogs").maybeSingle();
    const kept = (doc?.data || {}) as Record<string, any>;
    const age = Date.now() - (kept.checked || 0);
    if (kept.source === source && age < (force ? 60 : 600) * 1000) return kept;
    const out: Record<string, any> = { source, reports: kept.source === source ? kept.reports || [] : [], error: null };
    try {
      const m = source.match(/^https?:\/\/((?:[a-z]+\.)?warcraftlogs\.com)\/guild\/(?:[a-z-]+\/)?(\d+)/i);
      if (!m) throw new Error("the Logs page must look like https://sod.warcraftlogs.com/guild/reports-list/<number>");
      if (!WCL_ID || !WCL_SECRET) throw new Error("WCL_CLIENT_ID / WCL_CLIENT_SECRET missing (Supabase > Edge Functions > Secrets)");
      const tok = await (await fetch("https://www.warcraftlogs.com/oauth/token", {
        method: "POST", body: new URLSearchParams({ grant_type: "client_credentials" }),
        headers: { Authorization: "Basic " + btoa(WCL_ID + ":" + WCL_SECRET) },
      })).json();
      if (!tok.access_token) throw new Error("token refused: " + (tok.error_description || tok.error || tok.message || "?"));
      const q = `query($g: Int!, $p: Int!) { reportData { reports(guildID: $g, limit: 100, page: $p) { has_more_pages
        data { code title startTime endTime visibility owner { name } zone { name } } } } }`;
      const byCode: Record<string, any> = {};
      for (const r of out.reports) byCode[r.code] = r;
      const all = !out.reports.length;
      for (let page = 1; page <= (all ? 20 : 1); page++) {
        const r = await (await fetch(`https://${m[1]}/api/v2/client`, {
          method: "POST", headers: { Authorization: "Bearer " + tok.access_token, "Content-Type": "application/json" },
          body: JSON.stringify({ query: q, variables: { g: Number(m[2]), p: page } }),
        })).json();
        if (r.errors?.length) throw new Error(r.errors[0].message);
        const rep = r.data?.reportData?.reports;
        for (const x of rep?.data || []) {
          byCode[x.code] = { code: x.code, title: x.title || "", start: Math.round(x.startTime / 1000), end: Math.round(x.endTime / 1000),
                             vis: x.visibility || "", owner: x.owner?.name || "", zone: x.zone?.name || "" };
        }
        if (!rep?.has_more_pages) break;
      }
      out.reports = Object.values(byCode).sort((a: any, b: any) => b.start - a.start);
      out.site = m[1];
    } catch (e) {
      out.error = "Warcraft Logs: " + (e as Error).message;
      out.site = kept.site;
    }
    out.checked = Date.now();
    const same = JSON.stringify([out.reports, out.error, out.site]) === JSON.stringify([kept.reports, kept.error, kept.site]);
    if (!same || kept.source !== source || age > 3600 * 1000) {
      await db.from("docs").upsert({ guild_id: guildId, id: "wcllogs", t: Math.floor(Date.now() / 1000), data: out });
    } else out.checked = kept.checked;
    return out;
  },

  // Rôles Discord automatiques : « plan » (officier) rôle de chaque clé et changements à faire ; « apply » (admin)
  // les fait tout de suite ; « create » (admin) crée sur le serveur les rôles des clés demandées qui n'en ont pas
  // (names : {clé: nom du rôle}), sous le rôle du bot
  async dcroles(req, { guildId, op, names }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    if (!mem.officer) throw new Fail(403, "Officers only.");
    if (op !== "plan" && !mem.admin) throw new Fail(403, "Admins only.");
    const s = await guildSettings(guildId) as any;
    let created = 0;
    if (op === "create") {
      const color = Object.fromEntries(DC_KEYS.map(([k, , c]) => [k, c || 0]));
      for (const k of (await dcContext(guildId, s)).keys) {
        const name = String(names?.[k.key] || "").trim().slice(0, 100);
        if (!name || k.role || k.off) continue;
        await botPost(`/guilds/${guildId}/roles`, { name, color: color[k.key], mentionable: false, hoist: false, permissions: "0" });
        created++;
      }
    }
    const players = await readMembers(guildId);
    const ctx = await dcContext(guildId, s);
    const wanted = await dcWanted(guildId, Number(s.dcRoles?.min) || 60);
    let changes = ctx.canManage ? dcChanges(ctx, wanted, players) : [], result = null;
    if (op === "apply" && changes.length) {
      result = await dcApply(guildId, changes, players, 150);
      changes = dcChanges(ctx, wanted, players);
    }
    const rname = Object.fromEntries(ctx.roles.map(r => [r.id, r.name]));
    return {
      canManage: ctx.canManage, keys: ctx.keys, created, result, users: Object.keys(wanted).length,
      roles: ctx.roles.filter(r => r.id !== guildId && !r.managed).sort((a, b) => b.position - a.position)
        .map(r => ({ id: r.id, name: r.name, color: r.color, ok: r.position < ctx.top })),
      changes: changes.map(c => ({ id: c.id, name: c.name, add: c.add.map(r => rname[r] || r), del: c.del.map(r => rname[r] || r) })),
    };
  },

  async social(req, { guildId, op, target, score, force }) {
    const me = await caller(req);
    const mem = await member(me.id, guildId);
    // erreur de la base (table absente : migration 20261026000000_social.sql pas exécutée) : signalée, jamais ignorée
    const check = (error: any) => {
      if (error) throw new Fail(500, "Preference Score storage: " + error.message + " (run the SQL migration « social »).");
    };
    const own = async () => {
      const { data, error } = await db.from("social").select("data").eq("guild_id", guildId).eq("user_id", me.id).maybeSingle();
      check(error);
      return (data?.data || {}) as Record<string, number>;
    };
    if (op === "set") {
      const id = String(target || "");
      if (!/^\d{5,25}$/.test(id) || id === me.discordId) throw new Fail(400, "Invalid player.");
      const cur = await own(), n = Math.round(Number(score));
      if (n >= 1 && n <= 5) cur[id] = n; else delete cur[id];
      if (Object.keys(cur).length > 2000) throw new Fail(400, "Too many scores.");
      const { error } = await db.from("social").upsert({ guild_id: guildId, user_id: me.id, discord_id: me.discordId, data: cur, t: Date.now() });
      check(error);
      return { ok: true, scores: cur };
    }
    if (op === "players") {
      // Liste des membres gardée par le serveur (doc « discordmembers », reçu par toutes les applis avec les autres
      // docs) : relue chez Discord au plus toutes les 10 min (ou ↻ : force), sinon la liste gardée est renvoyée.
      // Échec du bot : la liste gardée reste, avec l'erreur. Membres partis du serveur Discord : retirés.
      const { data: doc } = await db.from("docs").select("data").eq("guild_id", guildId).eq("id", "discordmembers").maybeSingle();
      const kept = (doc?.data || {}) as Record<string, any>;
      if (!force && kept.checked && Date.now() - kept.checked < 10 * 60 * 1000) {
        return kept;
      }
      const out: Record<string, any> = { players: null, roles: [], ownerId: null, error: null };
      try {
        const g = await asBot(`/guilds/${guildId}`);
        out.ownerId = String(g.owner_id || "") || null;
        out.roles = (g.roles || []).map((r: any) => ({ id: r.id, name: r.name, color: r.color, position: r.position }));
      } catch (e) {
        out.error = "Discord bot: " + (e as Error).message;
      }
      try {
        out.players = await readMembers(guildId);
      } catch (e) {
        out.error = "Discord member list (the bot needs the « Server Members Intent », Discord Developer Portal > Bot): "
          + (e as Error).message;
      }
      // rôles Discord automatiques (classe, rôle, métiers des persos) : appliqués à chaque relecture de la liste
      const s = await guildSettings(guildId) as any;
      if (s.dcRoles?.on && out.players && !out.error) {
        try {
          out.roleSync = await dcSync(guildId, s, out.players, 40);
        } catch (e) {
          out.roleSync = { t: Date.now(), done: 0, left: 0, error: "Discord roles: " + (e as Error).message };
        }
      }
      if (out.players === null) out.players = kept.players ?? null;
      if (!out.roles.length) out.roles = kept.roles || [];
      out.ownerId = out.ownerId || kept.ownerId || null;
      out.checked = Date.now();
      // écrit seulement si quelque chose a changé (sinon la date de relecture, au plus une fois par heure) : les applis
      // ne relisent le doc que quand il change
      const same = JSON.stringify([out.players, out.roles, out.ownerId, out.error, out.roleSync?.error ?? null, !!out.roleSync?.left])
        === JSON.stringify([kept.players, kept.roles, kept.ownerId, kept.error, kept.roleSync?.error ?? null, !!kept.roleSync?.left]);
      if (!same || !kept.checked || Date.now() - kept.checked > 3600 * 1000) {
        await db.from("docs").upsert({ guild_id: guildId, id: "discordmembers", t: Math.floor(Date.now() / 1000), data: out });
      } else out.checked = kept.checked;
      return out;
    }
    if (op === "pairs") {
      if (!mem.officer) throw new Fail(403, "Officers only.");
      const { data: rows, error } = await db.from("social").select("discord_id, data").eq("guild_id", guildId);
      check(error);
      const W = [0, -2, -1, 0, 1, 2], pairs: Record<string, number> = {};
      for (const r of rows || []) for (const [to, s] of Object.entries(r.data || {})) {
        const w = W[Number(s)] || 0;
        if (!w || to === r.discord_id) continue;
        // paires où figure l'officier qui demande : jamais renvoyées (en retirant sa propre note de la somme, il en
        // déduirait celle qu'un joueur lui a donnée)
        if (r.discord_id === me.discordId || to === me.discordId) continue;
        const k = r.discord_id < to ? `${r.discord_id}|${to}` : `${to}|${r.discord_id}`;
        pairs[k] = (pairs[k] || 0) + w;
      }
      for (const k of Object.keys(pairs)) if (!pairs[k]) delete pairs[k];
      return { pairs };
    }
    return { scores: await own() };
  },
};

Deno.serve(async req => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  try {
    const body = await req.json();
    const fn = routes[body?.route];
    if (req.method !== "POST" || !fn) throw new Fail(404, "Unknown route");
    return Response.json(await fn(req, body), { headers: CORS });
  } catch (e) {
    const status = e instanceof Fail ? e.status : 500;
    console.error(e);
    return Response.json({ error: (e as Error).message }, { status, headers: CORS });
  }
});
