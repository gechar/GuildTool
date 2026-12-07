-- Raid Comps en rangées : 2 compos Main du même raid le même jour = une rangée ; tableau Tank / Heal / Melee / Ranged / Reserve
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true }, { "Pexing Test-Realm", "PALADIN", 60, true }, { "Buiz Zar-Realm", "HUNTER", 60, false } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns.db.officers = { ["Pexing Test"] = true }
local ws = ns:WeekStart(time())
local t0 = ws + 5 * 86400 + 20 * 3600
local raid = ns:GetPhase().raids[2]   -- raid 20
ns.db.events = {
    { id = "e1", chId = "M", title = "Main Raid", start = t0, signups = {
        { n = "Tanky", c = "WARRIOR", s = "Protection", r = "Tank", st = "primary" },
        { n = "Healy", c = "PRIEST", s = "Holy", r = "Healer", st = "primary" },
        { n = "Stabby", c = "ROGUE", s = "Combat", r = "Melee", st = "primary" },
        { n = "Nospec", c = "MAGE", st = "tentative" } } },
    { id = "e2", chId = "M", title = "Main Raid 2", start = t0 - 2 * 86400, signups = { { n = "Pewpew", c = "MAGE", s = "Fire", r = "Ranged", st = "primary" } } },
}
ns.db.ui.week = ws
ns.db.mainChannel = "M"
local week = ns:GetWeek(ws)
week.comps = {}
local c1 = ns:NewComp(raid.key, "e1") c1.valid = true
local c2 = ns:NewComp(raid.key, "e2") c2.valid = true
table.insert(week.comps, c1) table.insert(week.comps, c2)
ns:Invalidate()
ns:Toggle()
ns:ShowPage("comps")
ns:Refresh()
local rows = ns:CompRows(ns:SortedComps(week.comps))
check(#rows == 1 and #rows[1].comps == 2, "une rangée de 2 compos (" .. #rows .. ")")
local lf = ns.rowLists and ns.rowLists[1]
check(lf and lf:IsShown(), "tableau de la rangée")
local function names(col)
    local out = {}
    for _, r in ipairs(lf.cols[col].rows) do if r:IsShown() then out[#out + 1] = r.unit.display end end
    return table.concat(out, ",")
end
SIM.print("Tank=" .. names(1) .. " Heal=" .. names(2) .. " Melee=" .. names(3) .. " Ranged=" .. names(4) .. " Reserve=" .. names(5))
check(names(1) == "Tanky" and names(2) == "Healy" and names(3) == "Stabby" and names(4) == "Pewpew", "colonnes de rôle")
check(names(5):find("Nospec") ~= nil, "inscrit sans spé en réserve")
-- clic sur Tanky : placé dans une compo de la rangée, retiré du tableau
local r = lf.cols[1].rows[1]
r:GetScript("OnClick")(r, "LeftButton")
check(ns:FindInComp(c1, r.unit.name) or ns:FindInComp(c2, r.unit.name), "clic = placé dans la rangée")
ns:Refresh()
check(names(1) == "", "placé : retiré du tableau")
SIM.print(("comprows : %d OK, %d échec(s)"):format(ok, fail))
