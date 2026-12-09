-- fuite d'interface : objets (cadres, textures, textes) créés à chaque rafraîchissement d'une page
local made = 0
local oCF = CreateFrame
CreateFrame = function(...) made = made + 1 return oCF(...) end
local mt = getmetatable(oCF("Frame"))
for _, m in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture", "CreateLine" }) do
    local o = mt[m]
    if o then mt[m] = function(...) made = made + 1 return o(...) end end
end
GuildToolImport = GuildToolImport
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true }, { "Kargo Two-Realm", "WARRIOR", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns:Toggle()
local tabs = { "calendar", "comps", "assigns", "members", "loots:boss", "loots:wish", "loots:bis", "loots:role", "loots:all", "craft", "settings" }
SIM.print("objets créés au total : " .. made)
for _, p in ipairs(tabs) do
    local page, sub = p:match("^(%a+):?(%a*)$")
    if sub ~= "" then ns.lootTab = sub end
    ns:ShowPage(page) ns:Refresh() ns:Refresh()
    local m0 = made
    for _ = 1, 5 do ns:Refresh() end
    SIM.print(("%-12s : %d objets créés par rafraîchissement"):format(p, (made - m0) / 5))
end
