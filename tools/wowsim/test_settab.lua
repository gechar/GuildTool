-- Onglet Settings de l'addon : page, Undo / Redo dans la barre, engrenage retiré, aide « ? »
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns:Toggle()
check(ns.pageTabs.settings ~= nil, "onglet Settings")
check(not ns.settingsBtn:IsShown(), "engrenage du haut retiré")
ns.pageTabs.settings:GetScript("OnClick")(ns.pageTabs.settings)
check(ns.db.ui.page == "settings" and ns.settingsPage:IsVisible(), "page Settings visible")
check(ns.settingsUndoBar:IsShown(), "Undo / Redo dans la barre")
check(ns.helpWin and ns.helpWin:IsShown(), "aide montrée à la première visite")
ns:ShowPage("comps")
SIM.print("après comps : page visible=" .. tostring(ns.settingsPage:IsVisible()) .. " parent=" .. tostring(ns.pages.settings:IsShown()) .. " undo=" .. tostring(ns.settingsUndoBar:IsShown()))
check(not ns.pages.settings:IsShown() and not ns.settingsUndoBar:IsShown(), "quitter la page")
ns:ShowSettings()
check(ns.db.ui.page == "settings", "ShowSettings = aller sur l'onglet")
ns:ShowSettings()
check(ns.db.ui.page == "comps", "ShowSettings = revenir")
SIM.print(("settab : %d OK, %d échec(s)"):format(ok, fail))
