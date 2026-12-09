-- Rappel « Raid in X » (officiers) : seulement si l'event a une compo ; « Don't remind again » coupe les rappels
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.rank = { "Guild Master", 0 }
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
ns.db.mainChannel = "M"
local t0 = time() + 40 * 60
ns.db.events = { { id = "e1", chId = "M", title = "Main Raid", start = t0, signups = {} } }
local ws = ns:WeekStart(t0)
ns.db.weeks[tostring(ws)] = { comps = {}, t = 1 }
local shown = 0
local orig = ns.ShowGroupPopup
ns.ShowGroupPopup = function(self, evs) shown = shown + 1 return orig(self, evs) end
SIM.run(60)
check(shown == 0, "sans compo : pas de rappel")
local c = ns:NewComp(ns:GetPhase().raids[1].key, "e1")
table.insert(ns.db.weeks[tostring(ws)].comps, c)
SIM.run(40)
check(shown == 1 and ns.groupPopup and ns.groupPopup:IsShown(), "avec compo : rappel")
ns.groupPopup.mute:GetScript("OnClick")(ns.groupPopup.mute)
check(not ns.groupPopup:IsShown() and ns.db.groupingMute.e1, "Don't remind again")
SIM.print(("remind : %d OK, %d échec(s)"):format(ok, fail))
