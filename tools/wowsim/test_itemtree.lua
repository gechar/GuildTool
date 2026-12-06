-- Ajout à la main (Wishlist) : arbre raid > boss > objets, filtre par nom / n°, choix
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
local raid = ns.PHASES[1].raids[1]
ns.db.bossLoot = { [raid.key] = { ["Boss A"] = { [19019] = true, [12345] = true } } }
ns:Toggle()
local e = CreateFrame("EditBox", nil, UIParent)
local picked
ns.ItemTreeHook(e, function(id) picked = id end)
ns:ItemTreeOpen(e, function(id) picked = id end)
local t = ns.itemTree
local function shown() local out = {} for _, b in ipairs(t.lines) do if b:IsShown() then out[#out + 1] = b.itemId and tostring(b.itemId) or b.text:GetText() end end return table.concat(out, ",") end
SIM.print("arbre : " .. shown())
check(shown():find("19019") and shown():find("Boss A"), "raid > boss > objets")
e:SetText("1234") ns:ItemTreeFill()
SIM.print("filtre 1234 : " .. shown())
check(not shown():find("19019,") and shown():find("12345"), "filtre par n°")
for _, b in ipairs(t.lines) do if b:IsShown() and b.itemId == 12345 then b:GetScript("OnClick")(b) end end
check(picked == 12345 and not t:IsShown(), "choix")
SIM.print(("itemtree : %d OK, %d échec(s)"):format(ok, fail))
