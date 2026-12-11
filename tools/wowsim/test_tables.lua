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
-- objet ajouté par son ID, pas encore connu du jeu : demandé au serveur, page redessinée à l'arrivée de ses infos
do
    local asked, known = {}, false
    local gi, req = C_Item.GetItemInfo, C_Item.RequestLoadItemDataByID
    C_Item.RequestLoadItemDataByID = function(id) asked[#asked + 1] = id end
    C_Item.GetItemInfo = function(x) if known and (x == 23577 or x == "23577") then return "The Hungering Cold", nil, 4, nil, nil, nil, nil, nil, nil, 135273 end return gi(x) end
    GetItemInfo = C_Item.GetItemInfo
    ns:BossAddItem(23577)
    local function label()
        for _, l in ipairs(ns.lootsItems or {}) do if l:IsShown() and l.itemId == 23577 then return l end end
    end
    local found = false
    for _, id in ipairs(asked) do if id == 23577 then found = true end end
    check(found, "objet inconnu demandé au serveur")
    local refreshed = 0
    local rf = ns.RefreshLootsPage
    ns.RefreshLootsPage = function(...) refreshed = refreshed + 1 return rf(...) end
    known = true
    SIM.fire("GET_ITEM_INFO_RECEIVED", 23577, true)
    SIM.run(1)
    check(refreshed >= 1, "page redessinée à l'arrivée des infos (" .. refreshed .. ")")
    ns.RefreshLootsPage, C_Item.GetItemInfo, C_Item.RequestLoadItemDataByID = rf, gi, req
end
-- plusieurs objets d'un coup : « id, id, id » (liens aussi)
do
    local ids = ns.BossParseIds("19019, 18832,  23577 19019 |cffa335ee|Hitem:17182::::::::60:::::|h[Sulfuras 2]|h|r")
    check(#ids == 4 and ids[1] == 17182 and ids[2] == 19019 and ids[3] == 18832 and ids[4] == 23577, "liste d'ID : " .. table.concat(ids, ","))
    ns.db.bossLootEdits = {}
    ns.bossAddRowF.edit:SetText("30001, 30002 30003")
    ns.bossAddRowF.edit:GetScript("OnEnterPressed")(ns.bossAddRowF.edit)
    local n = 0
    for k in pairs(ns.db.bossLootEdits) do if k:find("|3000%d$") then n = n + 1 end end
    check(n == 3, "3 objets ajoutés d'un coup (" .. n .. ")")
end
ns.bossAdd = nil
ns.frame:Hide()
p, d = show(false)
check(p == 0 and d == 0, "membre : ni « + » ni « × » (" .. p .. ", " .. d .. ")")
say(("tables : %d OK, %d échec(s)"):format(ok, fail))
