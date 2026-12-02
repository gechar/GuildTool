-- Joueur SANS l'appli (Import.lua vide) : fenêtre du pseudo, annuaire reçu, pseudos réservés, spés / Main, demandes
local ok, fail = 0, 0
local function check(cond, label)
    if cond then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. label) end
end
local _print = SIM.print
print = function(...) end
local function say(...) _print(...) end
local function sent(prefix)
    SIM.run(30)      -- messages envoyés par la file d'envoi (Comm.lua)
    local n = 0
    for _, m in ipairs(SIM.out) do if m:sub(1, #prefix) == prefix then n = n + 1 end end
    return n
end
local function recv(msg, sender) SIM.fire("CHAT_MSG_ADDON", "GuildTool", msg, "GUILD", sender) end

GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = {
    { "Badboi One-Realm", "PALADIN", 60, true },
    { "Pexing Test-Realm", "PALADIN", 60, true, "oldtag notes" },
    { "Pexing-Realm", "PRIEST", 60, false },
    { "Zéphirion Lionheart-Realm", "WARRIOR", 60, true },
    { "Buiz Zar-Realm", "HUNTER", 60, false },
}
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
local db = ns.db
check(ns:MyName() == "Pexing Test", "MyName = Pexing Test (" .. tostring(ns:MyName()) .. ")")
check(not ns:AppOn(), "pas d'appli")
check(db.roster["Pexing Test"].tag == nil, "la note de guilde n'est plus lue")
check(db.roster["Badboi One"].on == true and db.roster["Pexing"].on == nil, "connectés lus dans le roster")
check(_G.GuildToolDiscordTag and _G.GuildToolDiscordTag.shown, "fenêtre du pseudo Discord ouverte")
check(sent("Y\tPexing Test\t0") == 1, "annuaire demandé (Y)")
check(sent("E\tPexing Test\t0\t-") >= 1, "identité envoyée sans pseudo")

-- un joueur avec l'appli s'annonce, puis envoie l'annuaire
recv("E\tBadboi One\t1\tbadboi.\tSundance Pal,Inconnu", "Badboi-Realm")
check(ns:ExeLive("Badboi One"), "Badboi One : appli annoncée")
check(db.tags["Badboi One"] and db.tags["Badboi One"].u == "badboi.", "pseudo de Badboi One reçu")
check(db.roster["Badboi One"].tag == "badboi.", "pseudo posé sur le roster")
local bundle = ns.Serialize({ t = 100,
    d = { ["badboi."] = { n = "Badboi", o = true, a = true, r = "Officier", rc = "992d22" },
          ["zephirion_"] = { n = "Zéphirion", o = true, r = "Officier", rc = "992d22" },
          ["pexing"] = { n = "Pex", r = "Titulaire", rc = "e67e22" },
          ["buizmasze"] = { n = "Buiz", r = "La Relève", rc = "2ecc71" } },
    c = { ["Badboi One"] = "badboi.", ["Buiz Zar"] = "buizmasze" }, o = { ["Badboi One"] = true }, a = { ["Badboi One"] = true },
    p = { ["Badboi One"] = { m = "Holy", mn = 1, t = 50 } } })
-- envoyé en 2 morceaux
local half = math.floor(#bundle / 2)
recv("X\tBadboi One\tD\t1/2\t" .. bundle:sub(1, half), "Badboi-Realm")
recv("X\tBadboi One\tD\t2/2\t" .. bundle:sub(half + 1), "Badboi-Realm")
check(db.dirT == 100 and db.dir["pexing"] and db.dir["pexing"].n == "Pex", "annuaire reçu")
check(ns:IsOfficer("Badboi One"), "officiers reçus avec l'annuaire")
check(db.charTags["Buiz Zar"] == "buizmasze" and db.roster["Buiz Zar"].tag == "buizmasze", "pseudos des persos partagés reçus")
check(db.specPicks["Badboi One"] and db.specPicks["Badboi One"].m == "Holy", "spés choisies reçues")
check(ns:ProtectedTag("badboi.") and ns:ProtectedTag("zephirion_") and not ns:ProtectedTag("pexing"), "pseudos réservés")
-- annuaire d'un joueur sans appli annoncée : ignoré
recv("X\tZéphirion Lionheart\tD\t1/1\t" .. ns.Serialize({ t = 999, d = { x = { n = "X" } } }), "Zéphirion-Realm")
check(db.dirT == 100, "annuaire d'un joueur sans appli ignoré")

-- un joueur sans appli ne peut pas prendre le pseudo d'un officier
recv("E\tZéphirion Lionheart\t0\tzephirion_\t", "Zéphirion-Realm")
check(db.tags["Zéphirion Lionheart"] == nil, "pseudo d'officier refusé à un joueur sans l'appli")
check(ns.exeLive["Zéphirion Lionheart"] == false, "Zéphirion : sans l'appli")
-- message au nom d'un autre perso : ignoré
recv("E\tBuiz Zar\t0\tpexing\t", "Zéphirion-Realm")
check(db.charTags["Buiz Zar"] == "buizmasze" and (db.tags["Buiz Zar"] == nil), "usurpation ignorée")

-- je donne mon pseudo
SIM.out = {}
ns:SetDiscordTag("Pexing")
check(db.discordTag == "pexing" and ns:MyTag() == "pexing", "mon pseudo enregistré (minuscules)")
check(db.roster["Pexing Test"].tag == "pexing", "mon pseudo posé sur mon perso")
check(sent("E\tPexing Test\t0\tpexing") == 1, "mon pseudo annoncé")

-- spés / Main
SIM.out = {}
check(ns:CanEditPicks("Pexing Test") and not ns:CanEditPicks("Buiz Zar"), "droits : mes persos seulement (pas officier)")
ns:SetSpecPick("Pexing Test", "m", "Shockadin")
ns:SetSpecPick("Pexing Test", "mn", 1)
check(ns:PickedSpec("Pexing Test") == "Retribution" and ns:MainOf("Pexing Test") == 1, "Shockadin (rôle Retribution), Main")
check(sent("K\tPexing Test\tShockadin\t-\t1\t") == 1, "Main envoyé (K)")
ns:SetSpecPick("Buiz Zar", "m", "Survival")
check(db.specPicks["Buiz Zar"] == nil and SIM.lastError ~= nil, "perso d'un autre : refusé")
-- 2e perso du même joueur (même pseudo) en Main : retiré du premier
db.tags["Pexing"] = { u = "pexing", t = time() }
SIM.run(2)
SIM.out = {}
ns:SetSpecPick("Pexing", "mn", 1)
check(ns:MainOf("Pexing") == 1 and ns:MainOf("Pexing Test") == 0, "un seul Main par joueur")
check(sent("K\tPexing Test\tShockadin\t-\t0\t") == 1, "ancien Main retiré et envoyé")
-- reçu d'un officier pour un autre perso : pris ; d'un autre joueur : refusé ; plus ancien : ignoré
SIM.run(2)
recv(("K\tBuiz Zar\tSurvival\t-\t2\t%d"):format(time()), "Badboi-Realm")
check(db.specPicks["Buiz Zar"] and db.specPicks["Buiz Zar"].m == "Survival" and ns:MainOf("Buiz Zar") == 2, "spé reçue d'un officier")
recv(("K\tBadboi One\tRetribution\t-\t0\t%d"):format(time()), "Buiz-Realm")
check(db.specPicks["Badboi One"].m == "Holy", "spé d'un autre joueur refusée")
recv("K\tBuiz Zar\tMarksmanship\t-\t0\t10", "Badboi-Realm")
check(db.specPicks["Buiz Zar"].m == "Survival", "spé plus ancienne ignorée")

-- demandes d'infos : ciblée, et « tous les persos sans l'appli »
SIM.out = {}
recv("r\tPexing Test", "Badboi-Realm")
check(sent("P\tPexing Test") == 1 and sent("E\tPexing Test") == 1, "infos envoyées sur demande ciblée")
SIM.out = {}
recv("r\tBuiz Zar", "Badboi-Realm")
check(#SIM.out == 0, "demande pour un autre perso : rien")
recv("R\tnoexe", "Badboi-Realm")
check(sent("P\tPexing Test") == 1, "R noexe : infos envoyées (sans l'appli)")
ns:RequestCharInfo("Zéphirion Lionheart")
local recent = ns:RecentlyAsked("Zéphirion Lionheart")
check(sent("r\tZéphirion Lionheart") == 1 and recent, "demande ciblée envoyée")
ns:RequestCharInfo(nil)
check(sent("R\tnoexe") == 1, "demande à tous envoyée")

-- Members
local units = {}
for _, u in ipairs(ns:MembersUnits()) do units[u.name] = u end
local b, z, p = units["Badboi One"], units["Zéphirion Lionheart"], units["Pexing Test"]
check(b.online and b.exe and b.discord == "Badboi" and b.dir.r == "Officier" and b.drank == 0, "Members : Badboi One (appli, Officier)")
check(z.online and not z.exe, "Members : Zéphirion connecté sans l'appli")
check(z.addon and not b.exe == false and b.addon, "Members : Zéphirion avec l'addon (orange), Badboi One avec l'addon")
SIM.roster[#SIM.roster + 1] = { "Muet Sansaddon-Realm", "ROGUE", 60, true }
ns:ScanRoster()
local mu
for _, u in ipairs(ns:MembersUnits()) do if u.name == "Muet Sansaddon" then mu = u end end
check(mu and mu.online and not mu.addon and not mu.exe, "Members : connecté sans addon (rouge)")
recv("P	Muet Sansaddon	Cooking:300:300", "Muet-Realm")
for _, u in ipairs(ns:MembersUnits()) do if u.name == "Muet Sansaddon" then mu = u end end
check(mu.addon and not mu.exe, "Members : addon vu par un message (orange)")
check(p.ms == "Shockadin" and p.spec == "Retribution" and p.discord == "Pex" and p.drank == 1, "Members : mon perso (Shockadin, Pex, Titulaire)")
check(units["Buiz Zar"].drank == 2 and not units["Buiz Zar"].online, "Members : rôle La Relève (accents), hors ligne")
-- tri : connectés, Main
local list = ns:MembersUnits()
ns.SortUnits(list, { "logged", "alpha" })
say("tri logged+alpha (sans comparateurs Members) : " .. list[1].name)

say(("noexe : %d OK, %d échec(s)"):format(ok, fail))
