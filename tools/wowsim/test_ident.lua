-- Identité : Import.lua copié d'un autre PC (dossier d'addon partagé) -> ni « appli qui tourne » ni pseudo pris ;
-- pseudo d'officier / admin jamais pris d'un message du jeu. MODE = "copy" (Macki joue avec l'Import de Badboi) ou
-- "own" (Badboi joue avec son propre Import).
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
local mode = os.getenv and os.getenv("MODE") or "copy"
local copy = mode ~= "own"
GuildToolImport = { t = 1, app = { on = true, kind = "app", t = time() }, myTag = "badboi.", mine = { ["Badboi One"] = true },
                    discordDir = { ["badboi."] = { n = "Badboi", a = true }, ["macki"] = { n = "Macki" } }, discordDirT = 5,
                    charTags = { ["Badboi One"] = "badboi." } }
if copy then
    SIM.me, SIM.class = "Macki", "MAGE"
    SIM.roster = { { "Macki Ashenborn-Realm", "MAGE", 60, true }, { "Badboi One-Realm", "PALADIN", 60, true } }
    -- SavedVariables de Macki déjà abîmées par l'ancienne version : mon pseudo gardé pour son compte
    GuildToolDB = { discordTag = "badboi.", tags = { ["Macki Ashenborn"] = { u = "badboi.", t = 1 } },
                    myChars = { ["Macki Ashenborn"] = { c = "MAGE", l = 60 } } }
else
    SIM.me, SIM.class = "Badboi", "PALADIN"
    SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true }, { "Macki Ashenborn-Realm", "MAGE", 60, true } }
end
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.fire("GUILD_ROSTER_UPDATE")
SIM.run(20)
local me = ns:MyName()
if copy then
    check(me == "Macki Ashenborn", "perso joué : " .. tostring(me))
    check(not ns:ImportMine(), "Import d'un autre PC reconnu")
    check(not ns:AppOn(), "pas d'appli pour Macki")
    check(ns:MyTag() == nil, "pseudo de Badboi effacé : " .. tostring(ns:MyTag()))
    check(ns.db.tags["Macki Ashenborn"] == nil, "pseudo retiré de son perso")
    SIM.out = {}
    ns:SendIdentity()
    SIM.run(10)
    local e
    for _, m in ipairs(SIM.out) do if m:sub(1, 2) == "E\t" then e = m end end
    check(e and e:find("^E\tMacki Ashenborn\t0\t%-") ~= nil, "annonce : sans appli, sans pseudo : " .. tostring(e))
else
    check(ns:ImportMine() and ns:AppOn(), "mon Import : appli reconnue")
    check(ns:MyTag() == "badboi.", "mon pseudo : " .. tostring(ns:MyTag()))
    -- Macki annonce mon pseudo (« j'ai l'appli ») : refusé (pseudo d'admin)
    SIM.fire("CHAT_MSG_ADDON", "GuildTool", "E\tMacki Ashenborn\t1\tbadboi.\t", "GUILD", "Macki Ashenborn-Realm")
    check(ns.db.tags["Macki Ashenborn"] == nil and ns:TagOf("Macki Ashenborn") == nil, "pseudo d'admin refusé pour Macki : " .. tostring(ns:TagOf("Macki Ashenborn")))
    -- son vrai pseudo : pris
    SIM.fire("CHAT_MSG_ADDON", "GuildTool", "E\tMacki Ashenborn\t0\tmacki\t", "GUILD", "Macki Ashenborn-Realm")
    check(ns:TagOf("Macki Ashenborn") == "macki", "pseudo de Macki pris : " .. tostring(ns:TagOf("Macki Ashenborn")))
end
SIM.print(("ident (%s) : %d OK, %d échec(s)"):format(mode, ok, fail))
