-- Guild Tool Perf : fonctions de Guild Tool enveloppées (chrono, appels), fenêtre, Stop = remises telles quelles
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
collectgarbage = function() return 0 end     -- (fengari : pas de mesure mémoire)
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
local origRefresh = ns.Refresh
SlashCmdList.GUILDTOOLPERF("start")
check(ns.Refresh ~= origRefresh, "fonctions enveloppées")
ns:Toggle()
for _, p in ipairs({ "comps", "members", "loots" }) do ns:ShowPage(p) ns:Refresh() end
SlashCmdList.GUILDTOOLPERF("reset") for _ = 1, 2 do ns:Refresh() end SlashCmdList.GUILDTOOLPERF("show")
local f = GuildToolPerfFrame
check(f and f:IsShown(), "fenêtre")
local top = f.rows[1]:IsShown() and f.rows[1].name:GetText()
SIM.print("1re ligne : " .. tostring(top) .. " · appels " .. tostring(f.rows[1].n:GetText()))
check(top ~= nil, "mesures affichées")
SlashCmdList.GUILDTOOLPERF("stop")
check(ns.Refresh == origRefresh, "Stop : fonctions remises")
ns:Refresh()
SIM.print(("perf : %d OK, %d échec(s)"):format(ok, fail))
