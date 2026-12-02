-- Addon léger GuildTool_Data, chargé seul (ADDON_NAME=GuildTool_Data, fichiers de ../GuildTool_Data) :
-- relevé gardé dans GuildToolDataDB, envoyé à la guilde, pseudo Discord demandé, réponses aux demandes ; rien si
-- l'addon complet est chargé
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end
local function sent(prefix)
    SIM.run(30)      -- messages envoyés par la file d'envoi (Comm.lua)
    local n = 0
    for _, m in ipairs(SIM.out) do if m:sub(1, #prefix) == prefix then n = n + 1 end end
    return n
end
local function recv(msg, sender) SIM.fire("CHAT_MSG_ADDON", "GuildTool", msg, "GUILD", sender) end

GuildToolDataImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true }, { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool_Data")
check(ns.db ~= nil and GuildToolDataDB ~= nil and ns.db == GuildToolDataDB, "base GuildToolDataDB")
SIM.fire("PLAYER_LOGIN")
SIM.fire("GUILD_ROSTER_UPDATE")
SIM.run(25)
check(ns:MyName() == "Pexing Test", "nom complet du perso")
check(ns.db.myChars["Pexing Test"] ~= nil and ns.db.chars["Pexing Test"] ~= nil, "perso relevé et gardé")
check(sent("P\tPexing Test") >= 1 and sent("G\tPexing Test") >= 1, "infos envoyées à la guilde")
check(sent("E\tPexing Test\t0\t-") >= 1, "identité envoyée (sans appli, sans pseudo)")
check(_G.GuildToolDiscordTag and _G.GuildToolDiscordTag.shown, "fenêtre du pseudo Discord")
ns:SetDiscordTag("pexing")
check(ns.db.discordTag == "pexing" and ns.db.tags["Pexing Test"].u == "pexing", "pseudo gardé")
SIM.run(30)
SIM.out = {}
recv("r\tPexing Test", "Badboi-Realm")
check(sent("P\tPexing Test") == 1 and sent("E\tPexing Test\t0\tpexing") == 1, "demande ciblée : infos renvoyées")
SIM.out = {}
recv("R\tnoexe", "Badboi-Realm")
check(sent("P\tPexing Test") == 1, "demande « sans appli » : infos renvoyées")
-- infos d'un autre joueur reçues (gardées aussi : l'appli les lit)
recv("G\tBadboi One\t1:19019", "Badboi-Realm")
check(ns.db.chars["Badboi One"] and ns.db.chars["Badboi One"].gear[1] == 19019, "infos des autres gardées")
-- commande
SIM.out = {}
SlashCmdList.GUILDTOOLDATA("")
check(sent("P\tPexing Test") == 1, "/gtdata : relevé et envoi")
-- addon complet chargé après : celui-ci s'arrête
SIM.run(40)
SIM.loaded.GuildTool = true
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.out = {}
recv("r\tPexing Test", "Badboi-Realm")
SIM.run(5)
SIM.run(30)
for _, m in ipairs(SIM.out) do say("  envoyé : " .. m:sub(1, 60)) end
check(ns.db == nil and #SIM.out == 0, "addon complet chargé : plus rien")
say(("data : %d OK, %d échec(s)"):format(ok, fail))
