-- Image de fond floutée sous une zone (BlurBehind) : fond plein (couleur de la fenêtre) qui masque l'image nette dans
-- la proportion de l'intensité du flou, puis l'image floutée : plus d'image dessinée deux fois (« voile blanc »)
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.run(10)
ns.db.appearance.bg, ns.db.appearance.bgAlpha = true, 0.3
local o, e = pcall(function() ns:Toggle() ns:ShowPage("calendar") ns:ShowPage("comps") ns:ShowPage("craft") ns:ShowPage("members") end)
check(o, "pages avec l'image de fond : " .. tostring(e))
local region = CreateFrame("Frame", nil, ns.frame)
region:SetPoint("TOPLEFT", ns.frame, "TOPLEFT", 100, -100)
region:SetSize(200, 100)
ns:BlurBehind(region)
local t = region.blurTex
-- (le simulateur ne garde pas l'opacité : valeur posée relevée)
t.base.SetAlpha = function(self, v) self.a = v end
t:SetAlpha(0.3)
check(t and t.base and t:IsShown() and t.base:IsShown(), "image floutée + fond plein affichés")
check(math.abs((t.base.a or 0) - 1) < 0.01, "flou à 100 % : image nette masquée (fond " .. tostring(t.base.a) .. ")")
t:SetAlpha(0.15)
check(math.abs((t.base.a or 0) - 0.5) < 0.01, "flou à 50 % : moitié masquée (" .. tostring(t.base.a) .. ")")
t:Hide()
check(not t.base:IsShown(), "caché ensemble")
SIM.print(("blur : %d OK, %d échec(s)"):format(ok, fail))
