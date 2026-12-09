-- grade de guilde d'officier : officier en jeu (IsOfficer), pseudo Discord d'officier accepté dans la fenêtre et des messages
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true }, { "Nasty One-Realm", "PRIEST", 60, true, "", { "Officier", 3 } },
               { "Kargo Two-Realm", "WARRIOR", 60, true, "", { "Raider", 4 } }, { "Gm Boss-Realm", "MAGE", 60, true, "", { "Chef", 0 } } }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.run(15)
-- jamais réglés : 3 plus hauts grades (le nom ne compte plus)
check(ns.OfficerRank("x", 0) and ns.OfficerRank("Raider", 2) and not ns.OfficerRank("Officer", 3) and not ns.OfficerRank("Officer", 5), "règle par défaut")
-- grades choisis (Settings > Admin) : 0, 1, 3
ns.db.officerRanks = { r = { 0, 3 }, t = 1 }
check(ns.OfficerRank("x", 3) and not ns.OfficerRank("x", 2) and ns.OfficerRank("x", 0) and ns.OfficerRank("x", 1), "grades choisis (2 premiers toujours)")
ns:ScanRoster()
ns.db.officers = { ["Zeph Lion"] = true }
check(ns:IsOfficer("Nasty One"), "Nasty (grade Officier) officier")
check(ns:IsOfficer("Gm Boss"), "GM officier")
check(not ns:IsOfficer("Kargo Two"), "Kargo (Raider) pas officier")
check(ns:IsOfficer("Zeph Lion"), "liste de l'appli toujours prise")
-- pseudo d'officier Discord annoncé en jeu
ns.db.dir = { nty953 = { n = "Nasty", o = true, a = true }, offx = { n = "X", o = true } }
ns:OnIdentityMessage("E\tNasty One\t0\tnty953\t", "Nasty-Realm")
check(ns:TagOf("Nasty One") == "nty953", "pseudo d'officier pris d'un perso au grade d'officier")
ns:OnIdentityMessage("E\tKargo Two\t0\toffx\t", "Kargo-Realm")
check(ns:TagOf("Kargo Two") ~= "offx", "pseudo d'officier refusé d'un Raider")
SIM.print(("rankoff : %d OK, %d échec(s)"):format(ok, fail))
