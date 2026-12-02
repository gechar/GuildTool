-- Onglet Craft de l'addon : liste des crafts, barres de recherche, replis, détail d'une recette, qui la connaît
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end

GuildToolImport = { t = 1, craftKnow = { ["7213"] = { "Badboi One" } }, charTags = { ["Badboi One"] = "badboi" },
                    recipeCats = { Cooking = { t = 5, r = { [2538] = { "Cooking", "Meat" } }, o = { Meat = 1 } } } }
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.fire("GUILD_ROSTER_UPDATE")
SIM.run(20)
check(ns.CRAFTS and #ns.CRAFTS.profs > 5, "liste des crafts chargée")
check(ns.db.craftKnow["7213"] ~= nil, "craftKnow de l'import")
local okk, err = pcall(function() ns:Toggle() ns:ShowPage("craft") end)
check(okk, "page Craft : " .. tostring(err))
local function shown()
    local n = 0
    for _, r in ipairs(ns.craftPage and ({ ns.craftPage:GetChildren() }) or {}) do end
    return n
end
local K
-- état interne : lignes calculées
local function lines() ns:CraftBuild() local n, rows = 0, 0 return ns end
okk, err = pcall(function()
    ns:CraftBuild()
end)
check(okk, "construction : " .. tostring(err))
-- barres de recherche
local bars = {}
local K = ns.craftK
for _, c in ipairs(K.bars or {}) do bars[c.key] = c end
check(bars.name and bars.prof and bars.cat and bars.tip and bars.player, "5 barres")
local steps = {
    { "recherche par nom", function() bars.name:SetText("Copper") ns:CraftSearch(bars.name) end },
    { "métier", function() bars.prof:SetText("Blacksmithing") ns:CraftSearch(bars.prof) ns:CraftSuggest(bars.prof) end },
    { "type", function() bars.cat:SetText("x") ns:CraftSearch(bars.cat) bars.cat:SetText("") ns:CraftSearch(bars.cat) end },
    { "vidées", function() for _, b in pairs(bars) do b:SetText("") ns:CraftSearch(b) end end },
    { "tout déplier", function() ns:CraftToggleAll() end },
    { "joueur", function() bars.player:SetText("badboi") ns:CraftSearch(bars.player) ns:CraftSuggest(bars.player) end },
    { "infobulles", function() bars.player:SetText("") ns:CraftSearch(bars.player) bars.tip:SetText("stamina") ns:CraftSearch(bars.tip)
        for _ = 1, 200 do ns.craftPage:GetScript("OnUpdate")(ns.craftPage, 0.1) end end },
    { "tip vidée", function() bars.tip:SetText("") ns:CraftSearch(bars.tip) end },
    { "clic sur chaque ligne visible", function()
        local n = 0
        for _, r in ipairs(K.rows) do
            if r:IsShown() and r.l then
                n = n + 1
                ns:CraftClick(r, "LeftButton")
                r:GetScript("OnEnter")(r)
                r:GetScript("OnLeave")(r)
            end
        end
        assert(n > 0, "aucune ligne visible")
    end },
    { "clic droit sur un métier", function()
        for _, r in ipairs(K.rows) do
            if r:IsShown() and r.l and r.l.kind == "prof" then ns:CraftClick(r, "RightButton") break end
        end
    end },
    { "molette", function() K.sf:ScrollTo(2000) ns:CraftDraw() end },
    { "autre page puis retour", function() ns:ShowPage("members") ns:ShowPage("craft") end },
}
for _, s in ipairs(steps) do
    local o, e = pcall(s[2])
    check(o, s[1] .. (o and "" or (" : " .. tostring(e))))
end
-- recette connue (7213 = Giant Growth ? n° de sort de la liste) : compte affiché
local o, e = pcall(function()
    bars.player:SetText("badboi") ns:CraftSearch(bars.player)
end)
check(o, "joueur connu : " .. tostring(e))
check(K.count == 1, "joueur badboi : 1 recette connue (" .. tostring(K.count) .. ")")
-- par nom de perso (sans pseudo Discord) : « Badboi » trouve « Badboi One »
bars.player:SetText("badboi on") ns:CraftSearch(bars.player)
check(K.count == 1, "joueur par nom de perso : " .. tostring(K.count))
bars.player:SetText("") ns:CraftSearch(bars.player)
check(K.count > 2000, "toutes les recettes : " .. tostring(K.count))
-- Cooking : catégorie du jeu « Meat » en tête
local cook
for _, p in ipairs(ns.CRAFTS.profs) do if p.n == "Cooking" then cook = p end end
ns.craftK.collapsed = {}
ns:CraftRefresh()
local firstCat
for _, l in ipairs(K.lines) do
    if l.kind == "prof" and l.p == cook then firstCat = true
    elseif firstCat and l.box then firstCat = l.box.name break end
end
check(firstCat == "Meat", "Cooking : catégorie du jeu en tête (" .. tostring(firstCat) .. ")")
say(("craft : %d OK, %d échec(s)"):format(ok, fail))
