-- mémoire Lua de l'addon à chaque étape (Ko), avec l'Import.lua et les SavedVariables réels
local function kb() return math.floor(collectgarbage("count")) end
local function raw() return math.floor(collectgarbage("count")) end
SIM.print("départ (fichiers chargés) : " .. kb() .. " Ko")
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.print("ADDON_LOADED : " .. kb())
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
SIM.print("login : " .. kb())
ns:Toggle()
SIM.print("fenêtre : " .. kb())
for _, p in ipairs({ "calendar", "comps", "members", "loots", "craft", "settings" }) do
    local before = raw()
    ns:ShowPage(p)
    ns:Refresh()
    SIM.print(("page %-9s : brut %d (+%d alloués), après GC %d"):format(p, raw(), raw() - before, kb()))
end
local before = raw()
for i = 1, 10 do ns:Refresh() end
SIM.print("10 x Refresh (craft) : +" .. (raw() - before) .. " Ko alloués, après GC " .. kb())
ns:ShowPage("members")
before = raw()
for i = 1, 10 do ns:ScanRoster() ns:Refresh() end
SIM.print("10 x ScanRoster+Refresh (members) : +" .. (raw() - before) .. " Ko alloués, après GC " .. kb())
