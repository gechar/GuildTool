-- Members (addon) : un officier choisit le pseudo Discord d'un perso dans la liste du serveur Discord
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.rank = { "Guild Master", 0 }
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true }, { "Kargo Two-Realm", "WARRIOR", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns.db.dir = { ["kargo_"] = { n = "Kargo" }, ["zed"] = { n = "Zed" } }
ns:Toggle()
ns:ShowPage("members")
ns:RefreshMembers()
local row
for _, r in ipairs(ns.memberRows) do if r.unit and r.unit.name == "Kargo Two" then row = r end end
check(row and row.dcBtn:IsShown(), "colonne Discord cliquable (officier)")
ns:TagPickerOpen(row.dcBtn, "Kargo Two")
local p = ns.tagPicker
local names = {}
for _, b in ipairs(p.lines) do if b:IsShown() then names[#names + 1] = b.n:GetText() end end
SIM.print("liste : " .. table.concat(names, ", "))
check(names[1] == "No Discord account" and names[2] == "Kargo" and names[3] == "Zed", "liste du serveur")
p.edit:SetText("zed") ns:TagPickerFill()
p.lines[2]:GetScript("OnClick")(p.lines[2])
check(ns:CharTagEdit("Kargo Two") == "zed" and #ns.db.tagEditQueue == 1, "choix enregistré et mis en file pour l'exe")
local u
for _, x in ipairs(ns:MembersUnits()) do if x.name == "Kargo Two" then u = x end end
check(u and u.tag == "zed", "Members : nouveau pseudo")
SIM.print(("tagpick : %d OK, %d échec(s)"):format(ok, fail))
