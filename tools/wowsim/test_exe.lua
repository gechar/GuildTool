-- Joueur AVEC l'appli : Import.lua (app, myTag, annuaire, spés), pas de fenêtre, réponse à la demande d'annuaire
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end
local function sent(prefix)
    local n = 0
    for _, m in ipairs(SIM.out) do if m:sub(1, #prefix) == prefix then n = n + 1 end end
    return n
end
local function recv(msg, sender) SIM.fire("CHAT_MSG_ADDON", "GuildTool", msg, "GUILD", sender) end

local now = time()
GuildToolImport = { t = now, app = { on = true, kind = "sync", t = now }, myTag = "Badboi.",
    discordDir = { ["badboi."] = { n = "Badboi", o = true, a = true }, ["pexing"] = { n = "Pex" } }, discordDirT = 300,
    specPicks = { ["Buiz Zar"] = { m = "Survival", mn = 1, t = now - 100 } },
    charTags = { ["Badboi One"] = "badboi." }, officers = { ["Badboi One"] = true }, admins = { ["Badboi One"] = true } }
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true }, { "Pexing Test-Realm", "PALADIN", 60, true }, { "Buiz Zar-Realm", "HUNTER", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
local db = ns.db
check(ns:AppOn() and ns:MyTag() == "badboi.", "appli qui tourne, pseudo de l'appli")
check(not (_G.GuildToolDiscordTag and _G.GuildToolDiscordTag.shown), "pas de fenêtre du pseudo")
check(sent("Y\t") == 0, "pas de demande d'annuaire")
check(sent("E\tBadboi One\t1\tbadboi.") >= 1, "appli et pseudo annoncés")
check(db.dirT == 300 and db.dir["pexing"].n == "Pex", "annuaire pris dans Import.lua")
check(ns:MainOf("Buiz Zar") == 1, "spés choisies prises dans Import.lua")
check(ns:CanEditPicks("Buiz Zar"), "officier : peut changer les spés de tous")

-- demande d'annuaire d'un joueur sans l'appli : réponse en morceaux, une par seconde
SIM.out = {}
recv("Y\tPexing Test\t0", "Pexing-Realm")
SIM.run(8)
local n = sent("X\tBadboi One\tD\t")
check(n >= 1, "annuaire envoyé (" .. n .. " morceau(x))")
-- deuxième demande alors qu'un autre joueur répond déjà : ma réponse annulée
SIM.out = {}
recv("Y\tPexing Test\t0", "Pexing-Realm")
recv("X\tAutre\tD\t1/3\tabc", "Autre-Realm")
SIM.run(10)
check(sent("X\tBadboi One\tD\t") == 0, "réponse annulée (un autre joueur répond)")
-- annuaire plus récent chez le demandeur : pas de réponse
SIM.out = {}
recv("Y\tPexing Test\t999", "Pexing-Realm")
SIM.run(10)
check(sent("X\tBadboi One\tD\t") == 0, "pas de réponse à un annuaire plus récent")
-- je ne réponds pas à « R noexe »
SIM.out = {}
recv("R\tnoexe", "Pexing-Realm")
check(sent("P\t") == 0, "R noexe : rien (j'ai l'appli)")
-- Members : moi en vert
local me
for _, u in ipairs(ns:MembersUnits()) do if u.name == "Badboi One" then me = u end end
check(me and me.exe and me.online, "Members : moi avec l'appli")
say(("exe : %d OK, %d échec(s)"):format(ok, fail))
