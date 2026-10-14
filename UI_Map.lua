-- GuildTool : mini-carte des assigns (« <commande> map ») : fenêtre indépendante, pas fermée par Échap.
-- Barre du haut : compo (date - raid), onglet (boss), phase (chacun ouvre la liste de ses choix au clic),
-- « Push » (officiers : toute la raid passe sur cette vue), « - » réduit, « x » ferme.
-- Par défaut : la prochaine compo à partir d'aujourd'hui, son 1er onglet, sa 1re phase.
local _, ns = ...
local C = ns.C

local MAP_W, MAP_H = 1000, 625
local BAR_H, WIN_W, PAD = 28, 560, 4

local function mapState(self)
    local ui = self.db.ui
    local list = self:AssignComps()
    local cur
    for _, x in ipairs(list) do if x.comp.id == ui.mComp then cur = x break end end
    if not cur then
        cur = ns.NextAssignComp(list)
        ui.mComp, ui.mTab, ui.mPhase = cur and cur.comp.id, 1, 1
    end
    local tabs = cur and ((self.db.presets[cur.comp.raid] or {}).tabs or {}) or {}
    if (ui.mTab or 1) > #tabs or (ui.mTab or 1) < 1 then ui.mTab = 1 end
    local tab = tabs[ui.mTab]
    local phases = tab and tab.phases or {}
    if (ui.mPhase or 1) > #phases or (ui.mPhase or 1) < 1 then ui.mPhase = 1 end
    return cur, list, tabs, tab, phases
end

-- Bouton de la barre : texte + petit triangle, largeur selon le texte
local function chip(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(BAR_H - 6)
    b.hl = ns.Fill(b, C.hover)
    b.hl:SetAlpha(0)
    b.label = ns.Text(b, 11.5, 600)
    b.label:SetPoint("LEFT", 7, 0)
    b.tri = ns.Triangle(b, "down", 11)
    b.tri:SetPoint("LEFT", b.label, "RIGHT", 3, 0)
    b:SetScript("OnEnter", function(self) self.hl:SetAlpha(1) end)
    b:SetScript("OnLeave", function(self) self.hl:SetAlpha(0) end)
    function b:SetLabel(text)
        self.label:SetWidth(0)
        self.label:SetText(text)
        if self.label:GetStringWidth() > 190 then self.label:SetWidth(190) end
        self:SetWidth(math.min(190, self.label:GetStringWidth()) + 26)
    end
    return b
end

function ns:CreateMapWindow()
    -- palette, polices et menus partagés : la fenêtre principale doit exister (créée cachée au besoin)
    if not self.frame then
        self:CreateFrame()
        self.frame:Hide()
    end
    local f = CreateFrame("Frame", "GuildToolMapFrame", UIParent)
    f:SetSize(WIN_W, BAR_H + PAD * 2 + WIN_W * MAP_H / MAP_W)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetScale(self.db.ui.scale or 1)
    local p = self.db.ui.mapPoint
    if p then f:SetPoint(p[1], UIParent, p[1], p[2], p[3]) else f:SetPoint("CENTER", 0, 120) end
    ns.Fill(f, C.bg, 0.94)
    ns.Border(f, C.border)
    self.mapWin = f

    -- barre : déplacement, choix compo / onglet / phase, boutons
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(BAR_H)
    ns.Fill(bar, C.head, 0.9)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function() f:StartMoving() end)
    bar:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        self:PinMapTop()
    end)
    f.bar = bar

    f.compBtn, f.tabBtn, f.phBtn = chip(bar), chip(bar), chip(bar)
    f.compBtn:SetPoint("LEFT", 4, 0)
    f.tabBtn:SetPoint("LEFT", f.compBtn, "RIGHT", 2, 0)
    f.phBtn:SetPoint("LEFT", f.tabBtn, "RIGHT", 2, 0)
    f.compBtn:SetScript("OnClick", function(b) self:MapMenu(b, "comp") end)
    f.tabBtn:SetScript("OnClick", function(b) self:MapMenu(b, "tab") end)
    f.phBtn:SetScript("OnClick", function(b) self:MapMenu(b, "phase") end)

    local close = ns.IconButton(bar, "×", 22)
    close.label:SetFont(ns.FONT[600], 14, "")
    close:SetPoint("RIGHT", -3, 0)
    close:SetScript("OnClick", function() f:Hide() end)
    local mini = ns.IconButton(bar, "-", 22)
    mini:SetPoint("RIGHT", close, "LEFT", -1, 0)
    mini:SetScript("OnClick", function()
        self.db.ui.mapMin = not self.db.ui.mapMin
        self:RefreshMap()
    end)
    f.push = ns.Button(bar, ns.L("Push"), 58, BAR_H - 8, true)
    f.push:SetPoint("RIGHT", mini, "LEFT", -6, 0)
    -- 1er clic : « Confirm » pendant 2 s ; 2e clic : envoyé à toute la raid
    f.push:SetScript("OnClick", function(b)
        if not b.armed then
            b.armed = true
            b.label:SetText(ns.L("Confirm"))
            C_Timer.After(2, function() b.armed = nil b.label:SetText(ns.L("Push")) end)
            return
        end
        b.armed = nil
        b.label:SetText(ns.L("Push"))
        self:MapPush()
    end)
    f.push:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText(ns.L("Show this map to the whole raid"), 1, 1, 1)
        GameTooltip:Show()
    end)
    f.push:SetScript("OnLeave", GameTooltip_Hide)

    -- carte
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", PAD - 1, -PAD)
    body:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    f.body = body
    f.a = ns.NewMapCanvas(body, {}, function() ns:RefreshMap() end)
    f.empty = ns.Text(body, 12, 400, C.mute)
    f.empty:SetPoint("CENTER")
    f.empty:SetWidth(WIN_W - 40)
    f.empty:SetWordWrap(true)
    f.empty:SetJustifyH("CENTER")
    f:SetScript("OnShow", function() ns:RefreshMap() end)
    -- une fenêtre créée est « visible » : cachée tout de suite, sinon la 1re commande la refermait
    f:Hide()
end

-- Listes des choix (même menu que le reste de l'addon, à la largeur du texte)
function ns:MapMenu(anchor, what)
    local cur, list, tabs, _, phases = mapState(self)
    local ui, items = self.db.ui, {}
    if what == "comp" then
        local idx = 1
        for i, x in ipairs(list) do if x == cur then idx = i end end
        local from = math.max(1, math.min(idx - 10, #list - 21))
        for i = from, math.min(#list, from + 21) do
            local x = list[i]
            items[#items + 1] = {
                text = x.label .. (x.ev and ("  ·  " .. (x.ev.title or "")) or ""), checked = x == cur,
                func = function() ui.mComp, ui.mTab, ui.mPhase = x.comp.id, 1, 1 end,
            }
        end
    elseif what == "tab" then
        for i, t in ipairs(tabs) do
            items[#items + 1] = { text = t.name or ("Tab " .. i), checked = i == ui.mTab, func = function() ui.mTab, ui.mPhase = i, 1 end }
        end
    else
        for i, p in ipairs(phases) do
            items[#items + 1] = { text = p.name or ("P" .. i), checked = i == ui.mPhase, func = function() ui.mPhase = i end }
        end
    end
    if #items == 0 then return end
    -- après un choix, le menu rafraîchit la fenêtre principale ; la mini-carte suit
    for _, it in ipairs(items) do
        local fn = it.func
        it.func = function() fn() ns:RefreshMap() end
    end
    self:OpenMenu(anchor, items, "fit")
    self.menu:SetScale(self.mapWin:GetScale())
end

-- Fenêtre ancrée par son coin haut-gauche (position gardée) : réduite ou agrandie, la barre ne bouge pas
function ns:PinMapTop()
    local f = self.mapWin
    local left, top = f:GetLeft(), f:GetTop()
    if not (left and top) then return end
    local x, y = left, top - UIParent:GetTop() * UIParent:GetEffectiveScale() / f:GetEffectiveScale()
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
    self.db.ui.mapPoint = { "TOPLEFT", x, y }
end

function ns:RefreshMap()
    local f = self.mapWin
    if not (f and f:IsShown()) then return end
    local cur, _, tabs, tab = mapState(self)
    local ui = self.db.ui
    local raid = cur and self:RaidByKey(cur.comp.raid)
    f.compBtn:SetLabel(cur and cur.label or ns.L("No comp"))
    f.tabBtn:SetShown(tab ~= nil)
    f.phBtn:SetShown(tab ~= nil and #(tab.phases or {}) > 0)
    if tab then
        f.tabBtn:SetLabel(tab.name or ("Tab " .. ui.mTab))
        local ph = (tab.phases or {})[ui.mPhase]
        f.phBtn:SetLabel(ph and ph.name or ("P" .. ui.mPhase))
    end
    -- officiers : toujours visible (hors groupe, le clic explique qu'il faut un raid ou un groupe)
    f.push:SetShown(self:MayEdit() and tab ~= nil)
    -- réduite : la barre seule, au même endroit
    local min = ui.mapMin
    self:PinMapTop()
    f.body:SetShown(not min)
    f:SetHeight(min and BAR_H + 2 or (BAR_H + PAD * 2 + WIN_W * MAP_H / MAP_W))
    if min then return end
    local a = f.a
    if not (cur and tab) then
        a.mapClip:Hide()
        f.empty:SetText(ns.L(cur and (raid and #tabs == 0 and "No assigns tab for this raid yet (created in the exe)." or "No assigns tab.")
            or "No comp yet: create one in Raid Comps."))
        f.empty:Show()
        return
    end
    f.empty:Hide()
    a.mapClip:Show()
    ns.DrawAssignMap(self, a, cur.comp, tab, ui.mPhase, f.body, f.body:GetWidth(), f.body:GetHeight(), 0)
end

function ns:ToggleMap()
    if not self.db then return end
    if not self.mapWin then self:CreateMapWindow() end
    if self.mapWin:IsShown() then self.mapWin:Hide() else self.mapWin:Show() end
end

---------------------------------------------------------------------------
-- Push (officiers) : toute la raid passe sur la compo / l'onglet / la phase affichés
---------------------------------------------------------------------------
function ns:MapPush()
    if not self:CanEdit() then return end
    local cur = mapState(self)
    if not cur then return end
    local channel = IsInRaid() and "RAID" or IsInGroup() and "PARTY" or nil
    if not channel then
        UIErrorsFrame:AddMessage(ns.L("Join a raid or a party to push the map."), 1, 0.42, 0.42)
        return
    end
    local ui = self.db.ui
    C_ChatInfo.SendAddonMessage(ns.COMM_PREFIX, ("M\t%s\t%s\t%d\t%d"):format(self:MyName() or UnitName("player"), cur.comp.id, ui.mTab or 1, ui.mPhase or 1), channel)
end

-- Reçu d'un officier (vérifié par Comm.lua) : affiche la mini-carte sur la vue envoyée
function ns:MapApplyPush(compId, tabIdx, phIdx)
    local ui = self.db.ui
    ui.mComp, ui.mTab, ui.mPhase, ui.mapMin = compId, tonumber(tabIdx) or 1, tonumber(phIdx) or 1, false
    if not self.mapWin then self:CreateMapWindow() end
    if self.mapWin:IsShown() then self:RefreshMap() else self.mapWin:Show() end
end
