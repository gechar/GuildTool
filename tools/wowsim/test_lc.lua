-- GuildTool_LC (/tlc) : seul (MODE=alone : fichiers de ../GuildTool_LC seulement) ou avec Guild Tool (MODE=base :
-- fichiers de Guild Tool, puis « @GuildTool_LC » et ceux de /tlc) : fenêtre, réglages, échange, données partagées
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end
local LC = NS.GuildTool_LC or ns
local withBase = NS.GuildTool ~= nil and NS.GuildTool ~= LC

GuildToolImport = nil
GuildToolLCImport = { t = 1, officers = { ["Badboi One"] = true }, lootDB = { { k = "x1", id = 19019, name = "Thunderfury", to = "Badboi One", t = 100, kind = "bis" } },
                      wishlists = { ["Badboi One"] = { { id = 19019, k = "bis" } } }, appearance = { lang = "fr", t = 5 } }
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
if withBase then SIM.fire("ADDON_LOADED", "GuildTool") end
SIM.fire("ADDON_LOADED", "GuildTool_LC")
SIM.fire("PLAYER_LOGIN")
SIM.fire("GUILD_ROSTER_UPDATE")
SIM.run(20)
check(_G.GuildToolLC == LC, "GuildToolLC exporté")
if withBase then
    check(LC.db == NS.GuildTool.db and LC.db == GuildToolDB, "avec Guild Tool : sa base (GuildToolDB)")
    check(LC.PHASES == NS.GuildTool.PHASES, "phases de Guild Tool")
    check(type(LC.LootCompare) == "function", "« Compare looting » disponible")
else
    check(LC.db == GuildToolLCDB, "seul : GuildToolLCDB")
    check(LC:IsOfficer("Badboi One") and LC:MyName() == "Badboi One", "officiers et nom depuis l'import")
    check(#LC:LootRecords() == 1 and #LC:WishOf("Badboi One") == 1, "attributions et wishlists de l'import")
    check(LC.LootCompare == nil, "pas de « Compare looting »")
    check(LC.L("Cancel") == "Annuler", "langue de l'import (français)")
end
local steps = {
    { "/tlc", function() SlashCmdList.GUILDTOOLLC("") end },
    { "rafraîchissement", function() LC:LootRefresh() end },
    { "réglages", function() LC:LootSettings() end },
    { "/tlc trade", function() SlashCmdList.GUILDTOOLLC("trade") end },
    { "plein écran", function() LC:LootFullscreen() end },
    { "molette en plein écran", function()
        LC.lc.win.wheelScale(-1)
        assert(LC.lc.full, "reste plein écran")
    end },
    { "glisser en plein écran : quitte le plein écran", function()
        local top = LC.lc.win.title:GetParent()
        top:GetScript("OnDragStart")(top)
        top:GetScript("OnDragStop")(top)
        assert(not LC.lc.full, "plein écran quitté")
        assert(LC.db.ui.lootPoint[1] == "TOPLEFT", "place enregistrée")
    end },
    { "fermée en plein écran", function()
        LC:LootFullscreen()
        LC.lc.win:Hide()
        assert(not LC.lc.full, "plein écran quitté à la fermeture")
        LC.lc.win:Show()
    end },
    { "menu d'un joueur", function() LC:LootPlayersMenu(UIParent, "k", { "Badboi One" }, "Badboi One") end },
    { "relevé des sacs", function() LC:LootScan(true) end },
}
for _, s in ipairs(steps) do
    local okk, err = pcall(s[2])
    check(okk, s[1] .. (okk and "" or (" : " .. tostring(err))))
end
if withBase then
    -- bouton de la mini-carte de Guild Tool : ouvre /tlc
    local okk, err = pcall(function() NS.GuildTool:CreateMinimapButton() end)
    check(okk, "mini-carte : " .. tostring(err))
end
say(("lc (%s) : %d OK, %d échec(s)"):format(withBase and "avec Guild Tool" or "seul", ok, fail))
