-- Commandes : /gt toujours là (même avec une commande choisie par l'admin, « /two »), /gtdata debug avec l'addon
-- complet chargé = fenêtre de diagnostic de l'addon complet
-- node run.js test_slash.lua <fichiers de GuildTool.toc> @GuildTool_Data DataAddon/DataCore.lua Locale.lua Comm.lua Identity.lua
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
-- (la commande est choisie au chargement de Core.lua : ici, sans Import, « /gt » est la commande principale)
check(SLASH_GUILDTOOL1 == "/gt" and SLASH_GUILDTOOL2 == "/guildtool", "/gt par défaut")
SIM.loaded = SIM.loaded or {}
SIM.loaded.GuildTool = true
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("ADDON_LOADED", "GuildTool_Data")
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
local G = NS.GuildTool
local o, e = pcall(function() SlashCmdList.GUILDTOOLDATA("debug") end)
check(o and G.dataDebugWin and G.dataDebugWin:IsShown(), "/gtdata debug ouvre la fenêtre de l'addon complet : " .. tostring(e))
o, e = pcall(function() SlashCmdList.GUILDTOOL("data debug") end)
check(o and G.dataDebugWin and not G.dataDebugWin:IsShown(), "/gt data debug la referme : " .. tostring(e))
o, e = pcall(function() SlashCmdList.GUILDTOOLDATA("") end)
check(o, "/gtdata sans argument (addon complet chargé) : " .. tostring(e))
-- commande choisie par l'admin : Core.lua relu avec un Import qui la donne
GuildToolImport = { slash = "/two" }
local f = assert(load(FILES["Core.lua"], "@Core.lua"))
f("GuildTool", setmetatable({}, { __index = NS.GuildTool }))
check(SLASH_GUILDTOOL1 == "/two" and SLASH_GUILDTOOL3 == "/gt", "/two + /gt : " .. tostring(SLASH_GUILDTOOL1) .. " " .. tostring(SLASH_GUILDTOOL3))
SIM.print(("slash : %d OK, %d échec(s)"):format(ok, fail))
