-- Members : persos cachés (les miens, ceux retirés de la base partagée) absents de la liste
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true }, { "Boom Alt-Realm", "MAGE", 10, true }, { "Gone Char-Realm", "ROGUE", 60, false } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns.db.hidden = { ["Boom Alt"] = true }
ns.db.charGone = { ["Gone Char"] = true }
local names = {}
for _, u in ipairs(ns:MembersUnits()) do names[u.name] = true end
check(names["Pexing Test"], "perso normal montré")
check(not names["Boom Alt"], "mon perso caché absent")
check(not names["Gone Char"], "perso retiré absent")
SIM.print(("memhidden : %d OK, %d échec(s)"):format(ok, fail))
