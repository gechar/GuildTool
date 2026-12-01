-- Loots > Tables (jeu) : « + » sous le dernier objet du boss (officiers / admins), « × » sur les objets jamais lootés
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end
GuildToolImport = nil
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
local raid = ns.PHASES[1].raids[2]
ns.db.bossLootDB = { [raid.key] = { Trash = { ["19019"] = 1, ["18832"] = 1 } } }
ns.db.lootDB = { { k = "a", id = 19019, to = "Badboi One", t = 100, raid = raid.key, boss = "Trash" } }
local function show(officer)
    ns.db.officers = officer and { ["Badboi One"] = true } or { ["Quelquun"] = true }
    ns:Toggle()
    ns.lootTab = "boss"
    ns.lootOpen = { [raid.key] = true, [raid.key .. "|Trash"] = true }
    ns:ShowPage("loots")
    ns:Refresh()
    local plus = 0
    for _, b in ipairs(ns.bossPlusBtns or {}) do if b:IsShown() then plus = plus + 1 end end
    local dels = 0
    for _, l in ipairs(ns.lootsItems or {}) do if l:IsShown() and l.del:IsShown() then dels = dels + 1 end end
    return plus, dels
end
local p, d = show(true)
check(p >= 1, "officier : « + » sous les objets (" .. p .. ")")
check(d == 1, "officier : « × » sur l'objet jamais looté seulement (" .. d .. ")")
ns:BossAddOpen({ raid.key, "Trash" })
check(ns.bossAddRowF and ns.bossAddRowF:IsShown(), "case d'ajout à la place du « + »")
ns.bossAdd = nil
ns.frame:Hide()
p, d = show(false)
check(p == 0 and d == 0, "membre : ni « + » ni « × » (" .. p .. ", " .. d .. ")")
say(("tables : %d OK, %d échec(s)"):format(ok, fail))
