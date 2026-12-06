-- /tlc, couleurs des officiers : officiers de la guilde présents dans le groupe (moi compris), anciens oubliés
local LC = NS.GuildTool_LC or ns
SIM.me, SIM.class = "Badboi One", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.rank = { "Officier", 1 }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("ADDON_LOADED", "GuildTool_LC")
SIM.fire("PLAYER_LOGIN")
SIM.run(5)
SlashCmdList.GUILDTOOLLC("")
local grp = { "Badboi One", "Liain Stormfist", "Mscot Rogue", "Zephirion Lionheart" }
function IsInRaid() return true end
function GetNumGroupMembers() return #grp end
function UnitName(u) local i = tonumber((u or ""):match("raid(%d+)")) return i and grp[i] or SIM.me end
LC.db.roster = { ["Badboi One"] = { rk = true }, ["Liain Stormfist"] = { rk = true }, ["Mscot Rogue"] = {}, ["Zephirion Lionheart"] = {}, ["Sundance Pal"] = {} }
local d = LC.db.loot
d.colors = { ["Sundance Pal"] = 2, ["Zephirion Lionheart"] = 3, ["Liain Stormfist"] = 4 }
LC:LootColorsWindow()
local shown = {}
for _, r in ipairs(LC.lc.colWin.rows) do if r:IsShown() then shown[#shown + 1] = r.officer end end
local got = table.concat(shown, ", ")
SIM.print("lignes : " .. got)
SIM.print(("couleurs gardées : Sundance %s, Zephirion %s, Liain %s"):format(tostring(d.colors["Sundance Pal"]), tostring(d.colors["Zephirion Lionheart"]), tostring(d.colors["Liain Stormfist"])))
SIM.print(got == "Badboi One, Liain Stormfist" and d.colors["Sundance Pal"] == nil and d.colors["Liain Stormfist"] == 4 and "couleurs : OK" or "couleurs : ÉCHEC")
