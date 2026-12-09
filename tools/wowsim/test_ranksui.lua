-- Settings de l'addon : onglets Appearance / Admin, grades d'officier (boutons, clic = allumé / éteint)
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.rank = { "Guild Master", 0 }
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns:Toggle()
ns:ShowPage("settings")
ns:SettingsTab("admin")
local w = ns.settingsPage
check(not w.appTab:IsShown() and w.ranks:IsShown(), "onglet Admin")
local shown = 0
for _, b in ipairs(w.ranks.btns) do if b:IsShown() then shown = shown + 1 end end
check(shown == 6, "un bouton par grade (" .. shown .. ")")
check(w.ranks.btns[3].on and not w.ranks.btns[4].on, "défaut : 3 plus hauts")
w.ranks.btns[4]:GetScript("OnClick")(w.ranks.btns[4])
check(ns.OfficerRank("Raider", 3) and w.ranks.btns[4].on, "clic : grade Raider officier")
w.ranks.btns[2]:GetScript("OnClick")(w.ranks.btns[2])
check(ns.OfficerRank("Officier", 1) and w.ranks.btns[2].on, "2e grade : toujours officier (pas cliquable)")
w.ranks.btns[1]:GetScript("OnClick")(w.ranks.btns[1])
check(ns.OfficerRank("Guild Master", 0), "GM toujours officier")
SIM.print("officerRanks = " .. table.concat(ns.db.officerRanks.r, ","))
ns:SettingsTab("appearance")
check(w.appTab:IsShown() and not w.ranks:IsShown(), "onglet Appearance")
-- import plus récent (exe) : remplace
ns.MergeOfficerRanks(ns.db, { officerRanks = { r = { 0, 2 }, t = time() + 100 } })
check(table.concat(ns.db.officerRanks.r, ",") == "0,2" and ns.OfficerRank("x", 1), "import plus récent (2e grade toujours)")
SIM.print(("ranksui : %d OK, %d échec(s)"):format(ok, fail))
