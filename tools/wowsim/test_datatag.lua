-- GuildTool_Data seul, sans l'appli : pseudo Discord tapé en jeu gardé d'une connexion à l'autre (plus redemandé),
-- même si un pseudo était venu de l'appli avant
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolDataImport = nil
GuildToolDataDB = { discordTag = "oldapp", discordTagApp = true, discordTagT = 1 }
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool_Data")
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
check(ns.db.discordTag == nil, "pseudo venu de l'appli d'un autre PC : effacé (redemandé une fois)")
ns:SetDiscordTag("pexing")
check(ns.db.discordTag == "pexing" and ns.db.discordTagApp == nil, "pseudo tapé : gardé, plus « venu de l'appli »")
-- reconnexion sans l'appli
GuildToolImport = nil
ns:MergeIdentity()
check(ns.db.discordTag == "pexing", "reconnexion : pseudo gardé")
local asked = false
local orig = ns.AskDiscordTag
ns.AskDiscordTag = function() asked = true end
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
check(not asked, "pas redemandé")
ns.AskDiscordTag = orig
-- pseudo d'officier / admin tapé sur un perso sans grade d'officier : accepté et gardé
ns.db.dir = { ["badboi."] = { n = "Badboi", a = true } }
ns:SetDiscordTag("badboi.")
GuildToolImport = nil
ns:MergeIdentity()
check(ns.db.discordTag == "badboi.", "pseudo d'admin gardé")
check((ns.db.tags[ns:MyName()] or {}).u == "badboi.", "pseudo d'admin sur mon perso")
SIM.print(("datatag : %d OK, %d échec(s)"):format(ok, fail))
