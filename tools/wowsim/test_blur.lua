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
-- Header / Frames : chaque onglet avec flou des cadres et de la barre du haut, fenêtre d'apparence de l'onglet
ns.db.appearance.tabs = { calendar = { tabsAlpha = 0.4, listGlass = 0.7, hdrAlpha = 0.2, hdrGlass = 1 },
                          members = { tabsAlpha = 0.3, listGlass = 1 }, assigns = { listGlass = 0.5 }, craft = { tabsAlpha = 0, listGlass = 1 } }
ns.db.appearance.lootAlpha, ns.db.appearance.lootBlur = 0.5, 0.8
for _, pg in ipairs({ "calendar", "comps", "assigns", "members", "loots", "craft" }) do
    local o2, e2 = pcall(function() ns:ShowPage(pg) ns:AppearanceChanged() ns:FillTabLook() end)
    check(o2, "onglet " .. pg .. " (Header / Frames, fenêtre d'apparence) : " .. tostring(e2))
end
ns.db.ui.page = "calendar"
local ha, hg = ns:HeadLook()
check(ha == 0.2 and hg == 1, "Header propre à l'onglet : " .. tostring(ha) .. " " .. tostring(hg))
-- Header et Frames indépendants : changer les cadres de l'onglet ne touche pas la barre du haut
ns.db.ui.page = "members"
local h0a, h0g = ns:HeadLook()
ns:SetAppearanceUndo("t.members.tabsAlpha", 0.9, "Frames opac/blur")
ns:SetAppearanceUndo("t.members.listGlass", 0.1, "Frames opac/blur")
ha, hg = ns:HeadLook()
check(ha == h0a and hg == h0g, "Frames ne change pas Header : " .. tostring(ha) .. " " .. tostring(hg))
ns:SetAppearanceUndo("t.members.hdrAlpha", 0.15, "Header opac/blur")
check((ns:FrameLook()) == 0.9 and (ns:HeadLook()) == 0.15, "Header ne change pas Frames")
check(ns.db.appearance.hdrMig == 1, "migration Header faite une fois")
-- Undo / Redo (réglage d'un onglet), Background blur
ns.db.ui.page = "calendar"
ns:SetAppearanceUndo("t.calendar.bgBlur", 0.5, "Background opac/blur")
check(ns:Look().bgBlur == 0.5, "Background blur de l'onglet")
local o3, e3 = pcall(function() ns:ApplyAppearance() end)
check(o3 and ns.winBgBlur ~= nil, "image de fond floutée : " .. tostring(e3))
ns:UndoSetting()
check(ns:Look().bgBlur == nil, "Undo : réglage retiré")
ns:RedoSetting()
check(ns:Look().bgBlur == 0.5, "Redo : réglage remis")
local o4, e4 = pcall(function() ns:FillTabLook() ns:UndoButtons(ns.tabLook) end)
check(o4 and ns.tabLook.undo and ns.tabLook.redo, "boutons Undo / Redo de la fenêtre de l'onglet : " .. tostring(e4))
SIM.print(("blur : %d OK, %d échec(s)"):format(ok, fail))
