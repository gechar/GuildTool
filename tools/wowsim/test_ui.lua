-- Écrans : fenêtre, Members (lignes, pastilles, Main, spés, rôle), Loots (sous-barre) dans chaque vue
local say = SIM.print
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true }, { "Pexing Test-Realm", "PALADIN", 60, true }, { "Buiz Zar-Realm", "HUNTER", 60, false } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns.db.dir = { ["pexing"] = { n = "Pex", r = "Titulaire", rc = "e67e22", own = true } }
ns:SetDiscordTag("pexing")
ns:SetSpecPick("Pexing Test", "m", "Shockadin")
ns:SetSpecPick("Pexing Test", "mn", 2)
local steps = {
    { "fenêtre", function() ns:Toggle() end },
    { "Members", function() ns:ShowPage("members") end },
    { "Members refresh", function() ns:RefreshMembers() end },
    { "sélecteur de spé", function() local r = ns.memberRows[1] ns:SpecPicker(r.specs[1], r.unit, "m") end },
    { "menu Main", function() local r = ns.memberRows[1] r.main:GetScript("OnClick")(r.main) end },
    { "survol de ligne", function() local r = ns.memberRows[1] r:GetScript("OnEnter")(r) r.dot:GetScript("OnEnter")(r.dot) r.sync:GetScript("OnClick")(r.sync) end },
    { "synchro de tous", function() ns.membersSyncAll:GetScript("OnClick")(ns.membersSyncAll) end },
}
for _, tab in ipairs({ "role", "boss", "all", "wish" }) do
    steps[#steps + 1] = { "Loots " .. tab, function() ns.lootTab = tab ns:ShowPage("loots") ns:Refresh() end }
end
steps[#steps + 1] = { "retour Raid Comps", function() ns:ShowPage("comps") end }
steps[#steps + 1] = { "Calendar", function() ns:ShowPage("calendar") end }
steps[#steps + 1] = { "fenêtre du pseudo", function() ns:AskDiscordTag() end }
for _, s in ipairs(steps) do
    local okk, err = pcall(s[2])
    say((okk and "ok      " or "ERREUR  ") .. s[1] .. (okk and "" or (" : " .. tostring(err))))
end
local r = ns.memberRows and ns.memberRows[1]
if r then say("1re ligne : " .. tostring(r.unit.name) .. " main=" .. tostring(r.main.label:GetText()) .. " role=" .. tostring(r.drole:GetText())) end
say("sous-barre Loots (vue wish) : titre " .. tostring(ns.sub.title:IsShown()) .. ", flèches " .. tostring(ns.sub.prev:IsShown()))
