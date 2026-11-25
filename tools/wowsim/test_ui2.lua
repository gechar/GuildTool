local say = SIM.print
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns:Toggle()
for _, tab in ipairs({ "role", "boss", "all", "wish" }) do
    ns.lootTab = tab
    ns:ShowPage("loots")
    ns:Refresh()
    say(("%-5s lockout %s  semaine filtrée %s  recherche %s"):format(tab, tostring(ns.sub.prev:IsShown() and ns.sub.title:IsShown() and ns.sub.next:IsShown()), tostring(ns:LootWeekTab()), tostring(ns.lootsQ:IsShown())))
end
ns:ShowPage("comps")
say("comps : flèches " .. tostring(ns.sub.prev:IsShown()) .. ", titre " .. tostring(ns.sub.title:IsShown()))
ns:ShowPage("members")
say("members : flèches " .. tostring(ns.sub.prev:IsShown()) .. ", titre " .. tostring(ns.sub.title:IsShown()))
