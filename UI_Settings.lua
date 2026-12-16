-- GuildTool : fenêtre Settings flottante (Undo, curseurs compacts, infobulles), apparence, image de fond
-- L'image de fond est choisie et recadrée dans l'exe, qui écrit media/bg_window.tga (nette) et bg_window_blur.tga (floutée).
-- WoW ne sait pas flouter en direct : sous les zones « interactives » (cases du calendrier, liste Members) on affiche
-- le morceau correspondant de la version floutée.
local _, ns = ...
local C = ns.C

local BG = "Interface\\AddOns\\GuildTool\\media\\bg_window"
local BG_BLUR = "Interface\\AddOns\\GuildTool\\media\\bg_window_blur"

---------------------------------------------------------------------------
-- Image de fond
---------------------------------------------------------------------------
function ns:CreateWindowBackground(f)
    local t = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    t:SetPoint("TOPLEFT", 1, -1)
    t:SetPoint("BOTTOMRIGHT", -1, 1)
    t:Hide()
    self.winBg = t
    self.blurTextures = {}
end

-- Morceau flouté de l'image de fond sous une zone (texture créée au besoin sur la zone). Comme le flou de l'appli
-- (qui REMPLACE l'image nette sous la zone) : un fond plein à la couleur de la fenêtre masque l'image nette déjà
-- dessinée, puis l'image floutée par-dessus. Sans ce fond, l'image était dessinée deux fois (nette + floutée) : zone
-- plus claire que le reste (« voile blanc »). Intensité du flou f (alpha posé = image × f) : le fond ne masque l'image
-- nette que dans la même proportion (f = 0 : image nette seule ; f = 1 : image floutée seule).
function ns:BlurBehind(region, sublevel)
    local t = region.blurTex
    if not t then
        local s = sublevel or -8
        local base = region:CreateTexture(nil, "BACKGROUND", nil, s)
        base:SetAllPoints()
        base:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], 1)
        t = region:CreateTexture(nil, "BACKGROUND", nil, math.min(7, s + 1))
        t:SetAllPoints()
        t.base = base
        -- alpha de l'image floutée -> part de l'image nette masquée (alpha / opacité de l'image de fond)
        local setAlpha = t.SetAlpha
        function t:SetAlpha(v)
            setAlpha(self, v)
            local bga = ns:Look().bgAlpha or 0.6
            self.base:SetAlpha(bga > 0 and math.max(0, math.min(1, (v or 0) / bga)) or 0)
        end
        local show, hide = t.Show, t.Hide
        function t:Show() show(self) self.base:Show() end
        function t:Hide() hide(self) self.base:Hide() end
        function t:SetShown(on) if on then self:Show() else self:Hide() end end
        region.blurTex = t
        self.blurTextures[#self.blurTextures + 1] = t
    end
    local a, f = self:Look(), self.frame
    -- fond thématique d'Assigns : l'image du raid passe sous les bandeaux, pas le fond général flouté
    if not a.bg or not region:GetLeft() or (a.assignNoBg and self.db.ui.page == "assigns") then t:Hide() return end
    local fl, ft, fw, fh = f:GetLeft() + 1, f:GetTop() - 1, f:GetWidth() - 2, f:GetHeight() - 2
    local l = (region:GetLeft() - fl) / fw
    local r = (region:GetRight() - fl) / fw
    local top = (ft - region:GetTop()) / fh
    local bottom = (ft - region:GetBottom()) / fh
    t:SetTexture(BG_BLUR)
    t:SetTexCoord(math.max(0, l), math.min(1, r), math.max(0, top), math.min(1, bottom))
    t:SetAlpha(a.bgAlpha or 0.6)
    t:Show()
end

function ns:ApplyAppearance()
    local a = self:Look()
    -- Assigns : fond thématique (image du raid sur toute la fenêtre) à la place de l'image de fond générale
    if self.asg and (self.db.ui.page ~= "assigns" or not a.assignNoBg) then self.asg.img.clip:Hide() self.asg.bar.glass.clip:Hide() end
    if a.bg and not (a.assignNoBg and self.db.ui.page == "assigns") then
        self.winBg:SetTexture(BG)
        -- Background blur : l'image floutée (écrite par l'exe) remplace peu à peu l'image nette
        local bb = math.max(0, math.min(1, a.bgBlur or 0))
        self.winBg:SetAlpha((a.bgAlpha or 0.6) * (1 - bb))
        self.winBg:Show()
        if not self.winBgBlur then
            self.winBgBlur = self.winBg:GetParent():CreateTexture(nil, "BACKGROUND", nil, 1)
            self.winBgBlur:SetAllPoints(self.winBg)
            self.winBgBlur:SetTexture(BG_BLUR)
        end
        self.winBgBlur:SetAlpha((a.bgAlpha or 0.6) * bb)
        self.winBgBlur:SetShown(bb > 0)
    else
        self.winBg:Hide()
        if self.winBgBlur then self.winBgBlur:Hide() end
    end
    local thematic = a.assignNoBg and self.db.ui.page == "assigns"
    for _, t in ipairs(self.blurTextures) do
        if not a.bg or thematic or t.off then t:Hide() else t:SetAlpha((a.bgAlpha or 0.6) * (t.glass or 1)) t:Show() end
    end
    for _, w in ipairs(self.compWidgets or {}) do w.img:SetAlpha(a.compAlpha or 0.3) end
    -- barre du haut (onglets de page) : « Header opac/blur » de l'onglet affiché
    if self.topBar and self.topBar.bg then
        local ha, hg = self:HeadLook()
        self.topBar.bg:SetColorTexture(C.head[1], C.head[2], C.head[3], ha)
        if hg > 0 then
            self:BlurBehind(self.topBar)
            self.topBar.blurTex.glass, self.topBar.blurTex.off = hg, nil
            if self.topBar.blurTex:IsShown() then self.topBar.blurTex:SetAlpha((a.bgAlpha or 0.6) * hg) end
        elseif self.topBar.blurTex then self.topBar.blurTex.off = true self.topBar.blurTex:Hide() end
    end
    if self.side then
        -- List/Tab opacity = fond ; List/Tab Blurred = part de l'image de fond floutée derrière la liste
        local g = a.listGlass or 0
        self.side.bg:SetColorTexture(C.side[1], C.side[2], C.side[3], a.tabsAlpha or 1)
        if g > 0 then
            self:BlurBehind(self.side)
            if self.side.blurTex:IsShown() then self.side.blurTex:SetAlpha((a.bgAlpha or 0.6) * g) end
        elseif self.side.blurTex then self.side.blurTex:Hide() end
    end
    -- fenêtre d'apparence de l'onglet ouverte et onglet changé : ses réglages à lui
    if self.tabLook and self.tabLook:IsShown() and self.tabLook.page ~= self.db.ui.page then self:FillTabLook() end
end

-- Réglages de l'onglet affiché. Header opac/blur : barre du haut (et sous-onglets d'Assigns), indépendant des cadres ;
-- Frames opac/blur : cadres de l'onglet.
function ns:HeadLook()
    local a = self:Look()
    return a.hdrAlpha or 1, a.hdrGlass or 0
end
function ns:FrameLook()
    local a = self:Look()
    return a.tabsAlpha or 1, a.listGlass or 0
end
-- Habille un cadre de l'onglet : fond (couleur, opacité de base × Frames opac) et image de fond floutée dessous
-- (Frames blur : sa part, sur le fond plein de BlurBehind). Rappelée quand le cadre bouge (défilement).
function ns:DressFrame(f, tex, color, base)
    local fa, fg = self:FrameLook()
    if tex then tex:SetColorTexture(color[1], color[2], color[3], math.min(1, (base or 1) * fa)) end
    local a = self:Look()
    if fg > 0 and a.bg and f:GetLeft() then
        self:BlurBehind(f)
        local t = f.blurTex
        t.glass, t.off = fg, nil
        if t:IsShown() then t:SetAlpha((a.bgAlpha or 0.6) * fg) end
    elseif f.blurTex then
        f.blurTex.off = true
        f.blurTex:Hide()
    end
end

-- Après un curseur d'apparence : fond, images ; la page Assigns (image du raid, barre d'onglets) est redessinée
function ns:AppearanceChanged()
    self:ApplyAppearance()
    if self.db.ui.page == "calendar" and self.FillCalendarRows then self:FillCalendarRows() end
    if self.db.ui.page == "craft" and self.CraftDraw then self:CraftDraw() end
    if self.db.ui.page == "loots" and self.LootListLook then self:LootListLook() end
    if self.db.ui.page == "assigns" and self.RefreshAssigns then self:RefreshAssigns() end
    -- Members : fond de la liste, détail (talents, cadres, image du joueur)
    if self.db.ui.page == "members" and self.RefreshMembers then self:RefreshMembers() end
    -- Raid Comps : taille / cadre / intensité des icônes de buffs
    if self.db.ui.page == "comps" and self.RefreshComps then self:RefreshComps() end
end

---------------------------------------------------------------------------
-- Annulation (Undo) : chaque réglage empile sa valeur précédente ; les changements rapprochés
-- d'un même réglage (glissement d'un curseur) ne comptent qu'une fois
---------------------------------------------------------------------------
local UNDO, REDO = {}, {}

function ns:SetAppearanceUndo(key, value, label, keepRedo)
    local prev = self:RawAppearance(key)
    if prev == value then return end
    if not keepRedo then wipe(REDO) end
    local last = UNDO[#UNDO]
    if not (last and last.key == key and GetTime() - last.t < 1.5) then
        UNDO[#UNDO + 1] = { key = key, prev = prev, label = label }
        last = UNDO[#UNDO]
    end
    last.t = GetTime()
    self:SetAppearance(key, value)
    self:UpdateSettings()
end

-- Réglages par défaut : apparence publiée par la guilde (exe), sinon celle d'origine ; annulable (Undo)
local APP_DEF = { buffBorder = 1, buffInt = 1, buffIconInt = 1, buffSizeR = 16, buffSizeG = 13, membersAlpha = 0.55, membersBlur = 0.6, charImgOff = false, compAlpha = 0.3, bgAlpha = 0.6, listGlass = 0, tabsAlpha = 1, assignAlpha = 0.5, assignNoBg = false, talentBg = 0.35, charImgA = 0.5, detAlpha = 0.22, detBlur = 0,
                  hl = "#6f7cff", hl2 = "#3fc7eb", hlGrad = false, base = "#1e1f24", lockA = "#0e0f12", lockB = "#34363e" }
function ns:DefaultAppearance()
    local g = type(self.db.guildAppearance) == "table" and self.db.guildAppearance or {}
    local multi = {}
    for k, v in pairs(APP_DEF) do
        local nv = g[k]
        if nv == nil then nv = v end
        multi[k] = self.db.appearance[k]
        self:SetAppearance(k, nv)
    end
    UNDO[#UNDO + 1] = { multi = multi, label = "Default settings", t = 0 }
    ns.ApplyHighlight(self.db.appearance.hl) ns.RepaintHighlight()
    self:UpdateSettings()
    self:Refresh()
end

function ns:UndoSetting()
    local u = table.remove(UNDO)
    if not u then return end
    -- valeurs d'avant l'annulation gardées pour Redo
    if u.multi then
        local cur = {}
        for k in pairs(u.multi) do cur[k] = self:RawAppearance(k) end
        REDO[#REDO + 1] = { multi = cur, label = u.label }
    else
        REDO[#REDO + 1] = { key = u.key, val = self:RawAppearance(u.key), label = u.label }
    end
    -- (réglage d'onglet sans valeur propre avant : prev = nil, remis à nil -> le réglage général reprend)
    if u.multi then for k, v in pairs(u.multi) do self:SetAppearance(k, v) end
    else self:SetAppearance(u.key, u.prev) end
    self:UpdateSettings()
    self:Refresh()
end
-- refait le dernier réglage annulé (il redevient annulable)
function ns:RedoSetting()
    local r = table.remove(REDO)
    if not r then return end
    if r.multi then
        local prev = {}
        for k, v in pairs(r.multi) do prev[k] = self:RawAppearance(k) self:SetAppearance(k, v) end
        UNDO[#UNDO + 1] = { multi = prev, label = r.label, t = 0 }
    else
        UNDO[#UNDO + 1] = { key = r.key, prev = self:RawAppearance(r.key), label = r.label, t = 0 }
        self:SetAppearance(r.key, r.val)
    end
    if r.label == "Highlight" or r.key == "hl" or r.key == "hl2" then ns.ApplyHighlight(self.db.appearance.hl) ns.RepaintHighlight() end
    self:UpdateSettings()
    self:Refresh()
end
-- état des boutons Undo / Redo d'une fenêtre (Settings, apparence d'un onglet)
function ns:UndoButtons(w)
    if not (w and w.undo) then return end
    local last, next_ = UNDO[#UNDO], REDO[#REDO]
    w.undo:SetAlpha(last and 1 or 0.4) w.undo:SetEnabled(last and true or false)
    w.redo:SetAlpha(next_ and 1 or 0.4) w.redo:SetEnabled(next_ and true or false)
    if w.undoInfo then w.undoInfo:SetText(last and ns.L("Undo: {0}", ns.L(last.label)) or "") end
end

---------------------------------------------------------------------------
-- Infobulle d'aide au survol (remplace les commentaires sous les titres)
---------------------------------------------------------------------------
local function help(frame, text)
    frame:HookScript("OnEnter", function(self)
        ns.TipOwner(self)
        GameTooltip:SetText(ns.L(text), 1, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", GameTooltip_Hide)
end

---------------------------------------------------------------------------
-- Curseur compact : « 30% » devant un petit curseur ; clic sur le nombre = saisie (Entrée valide, Échap annule)
---------------------------------------------------------------------------
local function miniSlider(row, key, def, label, x, w)
    w = w or 80
    local s = CreateFrame("Slider", nil, row)
    s:SetOrientation("HORIZONTAL")
    s:SetSize(w, 14)
    s:SetPoint("RIGHT", x or -4, 0)
    s:SetMinMaxValues(0, 100)
    s:SetValueStep(1)
    s:SetObeyStepOnDrag(true)
    local track = ns.Tex(s, C.input, "BACKGROUND")
    track:SetPoint("LEFT") track:SetPoint("RIGHT") track:SetHeight(4)
    s.fill = ns.Tex(s, C.accent, "ARTWORK")
    s.fill:SetPoint("LEFT") s.fill:SetHeight(4)
    s:SetThumbTexture("Interface\\Buttons\\WHITE8X8")
    s:GetThumbTexture():SetSize(8, 14)
    local pct = CreateFrame("Button", nil, row)
    pct:SetSize(42, 20)
    pct:SetPoint("RIGHT", s, "LEFT", -6, 0)
    pct.hl = ns.Fill(pct, C.input)
    pct.hl:Hide()
    pct.text = ns.Text(pct, 12, 600)
    pct.text:SetPoint("RIGHT", -3, 0)
    pct:SetScript("OnEnter", function(self) self.hl:Show() end)
    pct:SetScript("OnLeave", function(self) self.hl:Hide() end)
    local eb = CreateFrame("EditBox", nil, row)
    eb:SetSize(38, 20)
    eb:SetPoint("RIGHT", s, "LEFT", -8, 0)
    eb:SetFont(ns.FONT[600], 12, "")
    eb:SetJustifyH("RIGHT")
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(3)
    ns.Fill(eb, C.input)
    ns.Border(eb, C.accent)
    eb:Hide()
    local function show(v)
        pct.text:SetText(math.floor(v + 0.5) .. "%")
        s.fill:SetWidth(math.max(1, w * v / 100))
    end
    s:SetScript("OnValueChanged", function(_, v, user)
        show(v)
        if user then ns:SetAppearanceUndo(key, v / 100, label) ns:AppearanceChanged() end
    end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, d)
        self:SetValue(self:GetValue() + d * 5)
        ns:SetAppearanceUndo(key, self:GetValue() / 100, label)
        ns:AppearanceChanged()
    end)
    pct:SetScript("OnClick", function()
        pct:Hide()
        eb:SetText(math.floor(s:GetValue() + 0.5))
        eb:Show()
        eb:SetFocus()
        eb:HighlightText()
    end)
    local function close() eb:ClearFocus() eb:Hide() pct:Show() end
    eb:SetScript("OnEnterPressed", function(self)
        local v = tonumber(self:GetText())
        close()
        if v then
            v = math.max(0, math.min(100, v))
            s:SetValue(v)
            ns:SetAppearanceUndo(key, v / 100, label)
            ns:AppearanceChanged()
        end
    end)
    eb:SetScript("OnEscapePressed", close)
    eb:SetScript("OnEditFocusLost", close)
    -- plusieurs curseurs sur une ligne : chacun se met à jour
    local prev = row.Update
    function row:Update() if prev then prev(self) end local v = ns:AGet(key, def) * 100 s:SetValue(v) show(v) end
    help(s, row.helpText)
    help(pct, row.helpText)
    return s
end

---------------------------------------------------------------------------
-- Fenêtre Settings flottante : barre du haut pour la déplacer (dans la fenêtre), coin pour la redimensionner,
-- croix et Échap pour la fermer, Undo à la place de Save
---------------------------------------------------------------------------
local ROW_H = 28
-- deux curseurs sur une ligne (opac/blur) : plus étroits, le nom du réglage a plus de place
local TWO_W, TWO_X = 50, -110

local function swatch(parent, key)
    local sw = CreateFrame("Button", nil, parent)
    sw:SetSize(32, 20)
    sw.tex = ns.Tex(sw, C.white, "ARTWORK")
    sw.tex:SetPoint("TOPLEFT", 2, -2) sw.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    ns.Border(sw, C.border)
    sw:SetScript("OnEnter", function(self) ns.SetBorderColor(self, C.accent) end)
    sw:SetScript("OnLeave", function(self) ns.SetBorderColor(self, C.border) end)
    sw:SetScript("OnClick", function() ns:PickColor(key) end)
    sw.key = key
    return sw
end

-- Suit la souris (déplacement ou taille) tant que le bouton est enfoncé
local function track(frame, onMove)
    local x0, y0 = GetCursorPosition()
    local s = frame:GetEffectiveScale()
    frame:SetScript("OnUpdate", function(self)
        if not IsMouseButtonDown("LeftButton") then self:SetScript("OnUpdate", nil) ns:SaveSettingsRect() return end
        local x, y = GetCursorPosition()
        onMove((x - x0) / s, (y0 - y) / s)
    end)
end

-- Nombre de modifications des deux boutons du haut des Settings (textes réécrits : polices pas toujours prêtes)
function ns:RefreshLogButtons()
    local w = self.settingsPage
    if not (w and w.logButtons) then return end
    for _, b in ipairs(w.logButtons) do
        ns.SetFont(b.num, 24, 700)
        b.num:SetText(#b.list)
        ns.SetFont(b.l1, 10.5, 600) b.l1:SetText(b.texts[1])
        ns.SetFont(b.l2, 10.5, 600) b.l2:SetText(b.texts[2])
    end
    if self.logWin and self.logWin:IsShown() then self:FillLogWindow() end
end

-- Fenêtre (comme les Settings) : liste des modifications, la plus récente en haut
function ns:ShowLogWindow(titleText, list)
    local w = self.logWin
    if not w then
        w = CreateFrame("Frame", nil, self.frame)
        w:SetFrameLevel(self.frame:GetFrameLevel() + 90)
        w:SetSize(460, 380)
        w:SetPoint("CENTER")
        w:EnableMouse(true)
        ns.Fill(w, C.bg, 0.97)
        ns.Border(w, C.hl)
        local bar = CreateFrame("Frame", nil, w)
        bar:SetPoint("TOPLEFT", 1, -1)
        bar:SetPoint("TOPRIGHT", -1, -1)
        bar:SetHeight(28)
        ns.Fill(bar, C.head)
        w.title = ns.Text(bar, 12.5, 700, C.white)
        w.title:SetPoint("LEFT", 10, 0)
        local close = ns.IconButton(bar, "×", 22, ns.L("Close (Esc)"))
        close:SetPoint("RIGHT", -3, 0)
        close:SetScript("OnClick", function() w:Hide() end)
        local sf = ns.ScrollArea(w)
        sf:SetPoint("TOPLEFT", 1, -30)
        sf:SetPoint("BOTTOMRIGHT", -1, 1)
        w.scroll = sf
        sf.child:SetWidth(440)
        w.text = ns.Text(sf.child, 11.5, 500)
        w.text:SetPoint("TOPLEFT", 10, -8)
        w.text:SetWidth(420)
        w.text:SetWordWrap(true)
        w.text:SetJustifyV("TOP")
        self.logWin = w
    end
    w.list, w.titleText = list, titleText
    w:Show()
    self:FillLogWindow()
end
function ns:FillLogWindow()
    local w = self.logWin
    ns.SetFont(w.title, 12.5, 700)
    w.title:SetText(w.titleText .. "  ·  " .. #w.list)
    local lines = {}
    for i = #w.list, 1, -1 do
        local e = w.list[i]
        lines[#lines + 1] = ("|cff9a9ea9%s|r  %s%s%s"):format(date("%H:%M:%S", e.t), e.text,
            e.from and ("  |cff9a9ea9(" .. e.from .. ")|r") or "", (e.n or 1) > 1 and ("  |cff6f7cff×" .. e.n .. "|r") or "")
    end
    ns.SetFont(w.text, 11.5, 500)
    w.text:SetText(#lines > 0 and table.concat(lines, "\n") or ("|cff9a9ea9" .. ns.L("Nothing yet.") .. "|r"))
    w.scroll.child:SetHeight(w.text:GetStringHeight() + 16)
end

function ns:CreateSettings(f)
    local L = ns.L
    local w = CreateFrame("Frame", nil, f)
    w:SetFrameLevel(f:GetFrameLevel() + 80)
    w:EnableMouse(true)
    ns.Fill(w, C.bg, 0.97)
    ns.Border(w, C.hl)
    ns.HighlightBorder(w)   -- suit la couleur Highlight (et son dégradé)
    w:Hide()
    self.settingsPage = w

    -- barre du haut : titre, croix ; glisser = déplacer
    local bar = CreateFrame("Frame", nil, w)
    w.bar = bar
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(28)
    ns.Fill(bar, C.head)
    bar:EnableMouse(true)
    local title = ns.Text(bar, 12.5, 700, C.white)
    title:SetPoint("LEFT", 10, 0)
    title:SetText(L("Settings"))
    local close = ns.IconButton(bar, "×", 22, L("Close (Esc)"))
    close.label:SetFont(ns.FONT[600], 19, "")   -- croix 25 % plus grande
    close:SetPoint("RIGHT", -3, 0)
    close:SetScript("OnClick", function() w:Hide() end)
    bar:SetScript("OnMouseDown", function()
        local r = ns.db.ui.setWin
        local x1, y1 = r.x, r.y
        track(w, function(dx, dy) r.x, r.y = x1 + dx, y1 + dy ns:PlaceSettings() end)
    end)

    -- pied : Undo
    local undo = ns.Button(w, L("Undo"), 70, 22)
    undo:SetPoint("BOTTOMLEFT", 8, 7)
    undo:SetScript("OnClick", function() ns:UndoSetting() end)
    w.undo = undo
    local redo = ns.Button(w, L("Redo"), 70, 22)
    redo:SetPoint("LEFT", undo, "RIGHT", 6, 0)
    redo:SetScript("OnClick", function() ns:RedoSetting() end)
    w.redo = redo
    w.undoInfo = ns.Text(w, 10.5, 400, C.mute)
    w.undoInfo:SetPoint("LEFT", redo, "RIGHT", 8, 0)
    w.undoInfo:SetPoint("RIGHT", -18, 0)
    local fl = ns.Tex(w, C.border, "ARTWORK")
    fl:SetPoint("BOTTOMLEFT", 1, 36) fl:SetPoint("BOTTOMRIGHT", -1, 36) fl:SetHeight(1)
    w.footLine = fl

    -- coin de redimensionnement
    local grip = CreateFrame("Button", nil, w)
    w.grip = grip
    grip:SetSize(14, 14)
    grip:SetPoint("BOTTOMRIGHT", -1, 1)
    for i = 0, 1 do
        local l = grip:CreateLine(nil, "OVERLAY")
        l:SetColorTexture(0.35, 0.37, 0.41, 1)
        l:SetThickness(1.2)
        l:SetStartPoint("BOTTOMRIGHT", grip, -3 - i * 4, 2)
        l:SetEndPoint("BOTTOMRIGHT", grip, -2, 3 + i * 4)
    end
    grip:SetScript("OnMouseDown", function()
        local r = ns.db.ui.setWin
        local w1, h1 = r.w, r.h
        track(w, function(dx, dy) r.w, r.h = w1 + dx, h1 + dy ns:PlaceSettings() end)
    end)

    -- contenu (défile si la fenêtre est petite)
    local sf = ns.ScrollArea(w)
    sf:SetPoint("TOPLEFT", 1, -30)
    sf:SetPoint("BOTTOMRIGHT", -1, 38)
    w.scroll = sf
    local child = sf.child
    local y = 0
    -- en haut à gauche : modifications en attente d'écriture dans les SavedVariables (/reload, déconnexion)
    -- et modifications reçues des autres joueurs par le chat addon ; clic = liste
    local function logButton(x, l1, l2, list, titleText)
        local b = CreateFrame("Button", nil, child)
        b:SetSize(150, 42)
        b:SetPoint("TOPLEFT", x, -8)
        ns.Fill(b, C.input)
        ns.Border(b, C.border)
        b.num = ns.Text(b, 24, 700, C.white)
        b.num:SetPoint("LEFT", 10, 0)
        b.l1 = ns.Text(b, 10.5, 600, C.mute)
        b.l1:SetPoint("BOTTOMLEFT", b.num, "RIGHT", 8, 1)
        b.l2 = ns.Text(b, 10.5, 600, C.mute)
        b.l2:SetPoint("TOPLEFT", b.num, "RIGHT", 8, -1)
        b.texts = { l1, l2 }
        b.list = list
        b:SetScript("OnEnter", function(self) ns.SetBorderColor(self, C.hl) end)
        b:SetScript("OnLeave", function(self) ns.SetBorderColor(self, C.border) end)
        b:SetScript("OnClick", function() ns:ShowLogWindow(titleText, list) end)
        return b
    end
    w.logButtons = {
        logButton(10, L("Pending"), L("Updates"), ns.pendingLog, L("Pending Updates")),
        logButton(168, L("Addon"), L("Updates"), ns.addonLog, L("Addon Updates")),
    }
    w:HookScript("OnShow", function() ns:RefreshLogButtons() end)
    y = 58
    local function row(label, helpText)
        local r = CreateFrame("Frame", nil, child)
        r:SetPoint("TOPLEFT", 10, -y)
        r:SetPoint("TOPRIGHT", -10, -y)
        r:SetHeight(ROW_H)
        r:EnableMouse(true)
        r.helpText = helpText
        r.label = ns.Text(r, 12, 600)
        r.label:SetPoint("LEFT", 0, 0)
        r.label:SetText(L(label))
        help(r, helpText)
        y = y + ROW_H
        return r
    end
    local function section(text)
        y = y + 8
        local t = ns.Text(child, 9.5, 700, C.mute)
        t:SetPoint("TOPLEFT", 10, -y)
        t:SetText(strupper(L(text)))
        local l = ns.Tex(child, C.border, "ARTWORK")
        l:SetPoint("TOPLEFT", 10, -y - 14) l:SetPoint("TOPRIGHT", -10, -y - 14) l:SetHeight(1)
        y = y + 20
    end
    w.rows, w.swatches = {}, {}

    -- onglet Appearance : les réglages d'apparence dans leur cadre (en haut de la page) ; Admin : le reste
    local child0 = child
    local app = CreateFrame("Frame", nil, child0)
    app:SetPoint("TOPLEFT") app:SetPoint("TOPRIGHT")
    w.appTab = app
    child, y = app, 0
    section("Appearance")
    -- Français : interrupteur on/off (l'interface se recharge pour changer de langue)
    local lr = row("Français", "Translate the interface (exe and addon) into French.")
    local sw = CreateFrame("Button", nil, lr)
    sw:SetSize(30, 16)
    sw:SetPoint("RIGHT", -4, 0)
    sw.track = ns.Tex(sw, C.border, "ARTWORK")
    sw.track:SetAllPoints()
    sw.knob = ns.Tex(sw, C.mute, "OVERLAY")
    sw.knob:SetSize(12, 12)
    help(sw, "The interface reloads to change the language.")
    sw:SetScript("OnClick", function()
        ns:SetAppearanceUndo("lang", ns.Lang() == "fr" and "en" or "fr", "Language")
        ReloadUI()
    end)
    function lr:Update()
        local on = ns.Lang() == "fr"
        sw.knob:ClearAllPoints()
        sw.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
        local c = on and C.accent or C.border
        sw.track:SetColorTexture(c[1], c[2], c[3])
        local k = on and C.white or C.mute
        sw.knob:SetColorTexture(k[1], k[2], k[3])
    end
    w.rows[#w.rows + 1] = lr

    local cr = row("Comp images", "Opacity of the raid image behind each comp.")
    miniSlider(cr, "compAlpha", 0.3, "Comp images")
    w.rows[#w.rows + 1] = cr
    -- liste des persos (Compos) et barre des onglets d'Assigns : opacité / flou sur une ligne
    local gr = row("Frames opac/blur", "Default opacity and blur of the frames of every tab (and of the top bar of the tabs without their own Header setting). Each tab can have its own: gear on the right of its bar. Lower the opacity with some blur for a glass look.")
    miniSlider(gr, "listGlass", 0, "Frames opac/blur", nil, TWO_W)
    miniSlider(gr, "tabsAlpha", 1, "Frames opac/blur", TWO_X, TWO_W)
    w.rows[#w.rows + 1] = gr
    -- opacité du fond général, et de l'image du raid quand le fond thématique d'Assigns la remplace
    local bgr = row("Background opac/blur", "Opacity and blur of the window background image (and of the raid image when the Assigns thematic background is on). The images are chosen in Guild Tool (Settings).")
    miniSlider(bgr, "bgBlur", 0, "Background opac/blur", nil, TWO_W)
    miniSlider(bgr, "bgAlpha", 0.6, "Background opac/blur", TWO_X, TWO_W)
    w.rows[#w.rows + 1] = bgr
    -- Members : fond des arbres de talents (images de la fenêtre de talents), image de fond des persos
    local tbr = row("Talent background", "Opacity of the talent tree backgrounds (Members, character details).")
    miniSlider(tbr, "talentBg", 0.35, "Talent background")
    w.rows[#w.rows + 1] = tbr
    -- Members : fond de la liste (opacité / flou), images de fond choisies par les joueurs (interrupteur)
    local mbr = row("Members Background opac/blur", "Members: opacity and blur of the background of the character list.")
    miniSlider(mbr, "membersBlur", 0.6, "Members Background opac/blur", nil, TWO_W)
    miniSlider(mbr, "membersAlpha", 0.55, "Members Background opac/blur", TWO_X, TWO_W)
    w.rows[#w.rows + 1] = mbr
    local cir = row("Members custom background", "Show the background pictures chosen by the players for their characters (Members, character details).")
    local csw = CreateFrame("Button", nil, cir)
    csw:SetSize(30, 16)
    csw:SetPoint("RIGHT", -4, 0)
    csw.track = ns.Tex(csw, C.border, "ARTWORK")
    csw.track:SetAllPoints()
    csw.knob = ns.Tex(csw, C.mute, "OVERLAY")
    csw.knob:SetSize(12, 12)
    csw:SetScript("OnClick", function()
        ns:SetAppearanceUndo("charImgOff", not ns.db.appearance.charImgOff, "Members custom background")
        ns:AppearanceChanged()
    end)
    function cir:Update()
        local on = not ns.db.appearance.charImgOff
        csw.knob:ClearAllPoints()
        csw.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
        local c = on and C.accent or C.border
        csw.track:SetColorTexture(c[1], c[2], c[3])
        local k = on and C.white or C.mute
        csw.knob:SetColorTexture(k[1], k[2], k[3])
    end
    w.rows[#w.rows + 1] = cir
    -- détail des persos : opacité et flou des cadres des talents et de la présence (deux curseurs côte à côte)
    local dr = row("Char details opac/blur", "Members, character details: opacity and blur of the frames of the talents and of the attendance.")
    miniSlider(dr, "detBlur", 0, "Char details opac/blur", nil, TWO_W)
    miniSlider(dr, "detAlpha", 0.22, "Char details opac/blur", TWO_X, TWO_W)
    w.rows[#w.rows + 1] = dr
    -- fond thématique d'Assigns : interrupteur on/off (fond général ↔ image du raid)
    local nr = row("Assign's Thematic Background", "In the Assigns tab, the window background becomes the image of the raid instead of the general background.")
    local ns2 = CreateFrame("Button", nil, nr)
    ns2:SetSize(30, 16)
    ns2:SetPoint("RIGHT", -4, 0)
    ns2.track = ns.Tex(ns2, C.border, "ARTWORK")
    ns2.track:SetAllPoints()
    ns2.knob = ns.Tex(ns2, C.mute, "OVERLAY")
    ns2.knob:SetSize(12, 12)
    ns2:SetScript("OnClick", function()
        ns:SetAppearanceUndo("assignNoBg", not ns.db.appearance.assignNoBg, "Assign's Thematic Background")
        ns:AppearanceChanged()
    end)
    function nr:Update()
        local on = ns.db.appearance.assignNoBg and true or false
        ns2.knob:ClearAllPoints()
        ns2.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
        local c = on and C.accent or C.border
        ns2.track:SetColorTexture(c[1], c[2], c[3])
        local k = on and C.white or C.mute
        ns2.knob:SetColorTexture(k[1], k[2], k[3])
    end
    w.rows[#w.rows + 1] = nr
    -- surbrillance (sélections, survols, onglets) ; dégradé = alterne doucement entre deux couleurs
    local hr = row("Highlight", "Color of the selections, hovers and selected tabs.")
    local hreset = ns.IconButton(hr, "R", 20, L("Default color"))
    hreset:SetPoint("RIGHT", -4, 0)
    hreset:SetScript("OnClick", function()
        ns:SetAppearanceUndo("hl", "#6f7cff", "Highlight")
        ns:SetAppearanceUndo("hl2", "#3fc7eb", "Highlight")
        ns.ApplyHighlight(ns.db.appearance.hl) ns.RepaintHighlight() ns:Refresh()
    end)
    local hsw2 = swatch(hr, "hl2")
    hsw2:SetPoint("RIGHT", hreset, "LEFT", -6, 0)
    local hsw = swatch(hr, "hl")
    hsw:SetPoint("RIGHT", hsw2, "LEFT", -4, 0)
    w.swatches[#w.swatches + 1] = hsw
    w.swatches[#w.swatches + 1] = hsw2
    local gr2 = row("Gradient", "Alternate progressively between two highlight colors.")
    local gsw = CreateFrame("Button", nil, gr2)
    gsw:SetSize(30, 16)
    gsw:SetPoint("RIGHT", -4, 0)
    gsw.track = ns.Tex(gsw, C.border, "ARTWORK")
    gsw.track:SetAllPoints()
    gsw.knob = ns.Tex(gsw, C.mute, "OVERLAY")
    gsw.knob:SetSize(12, 12)
    gsw:SetScript("OnClick", function()
        ns:SetAppearanceUndo("hlGrad", not ns.db.appearance.hlGrad, "Gradient")
        ns.ApplyHighlight(ns.db.appearance.hl) ns.RepaintHighlight()
    end)
    function gr2:Update()
        local on = ns.db.appearance.hlGrad and true or false
        hsw2:SetShown(on)
        gsw.knob:ClearAllPoints()
        gsw.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
        local c = on and C.accent or C.border
        gsw.track:SetColorTexture(c[1], c[2], c[3])
        local k = on and C.white or C.mute
        gsw.knob:SetColorTexture(k[1], k[2], k[3])
    end
    w.rows[#w.rows + 1] = gr2

    local br = row("Base color", "Color of the bars (tab bar, indicator bar of each tab) and of the buttons. The window background keeps its color. Applies after /reload.")
    local breset = ns.IconButton(br, "R", 20, L("Default color"))
    breset:SetPoint("RIGHT", -4, 0)
    breset:SetScript("OnClick", function() ns:SetAppearanceUndo("base", "#1e1f24", "Base color") end)
    local bsw = swatch(br, "base")
    bsw:SetPoint("RIGHT", breset, "LEFT", -6, 0)
    w.swatches[#w.swatches + 1] = bsw

    local kr = row("Lockouts", "Alternate lockout weeks in the calendar (Wednesday to Tuesday).")
    local kreset = ns.IconButton(kr, "R", 20, L("Default colors"))
    kreset:SetPoint("RIGHT", -4, 0)
    kreset:SetScript("OnClick", function()
        local a = ns.db.appearance
        UNDO[#UNDO + 1] = { multi = { lockA = a.lockA, lockB = a.lockB }, label = "Lockout colors", t = 0 }
        ns:SetAppearance("lockA", "#0e0f12")
        ns:SetAppearance("lockB", "#34363e")
        ns:UpdateSettings()
        ns:Refresh()
    end)
    local kb = swatch(kr, "lockB")
    kb:SetPoint("RIGHT", kreset, "LEFT", -6, 0)
    local ka = swatch(kr, "lockA")
    ka:SetPoint("RIGHT", kb, "LEFT", -4, 0)
    w.swatches[#w.swatches + 1] = ka
    w.swatches[#w.swatches + 1] = kb


    y = y + 10
    local note = ns.Text(child, 10.5, 400, C.mute)
    note:SetPoint("TOPLEFT", 10, -y)
    note:SetPoint("TOPRIGHT", -10, -y)
    note:SetWordWrap(true)
    note:SetText(L("Phases, raids, assign tabs and the background image are edited in Guild Tool."))
    -- réglages par défaut (ceux publiés par la guilde, sinon ceux d'origine) ; publication (officiers) : écrite au
    -- /reload, l'exe l'envoie à la guilde à sa synchro et elle devient l'apparence par défaut de tous
    y = y + 36
    local def = ns.Button(child, L("Default settings"), 150, 24)
    def:SetPoint("TOPLEFT", 10, -y)
    def:SetScript("OnClick", function() ns:DefaultAppearance() end)
    local pub = ns.Button(child, L("Publish guild settings"), 180, 24)
    pub:SetPoint("TOPRIGHT", -10, -y)
    pub:SetScript("OnClick", function(b)
        if not b.armed then
            b.armed = true
            b.label:SetText(L("Confirm"))
            C_Timer.After(2, function() b.armed = nil b.label:SetText(L("Publish guild settings")) end)
            return
        end
        if not ns:IsOfficerOrGM() then return end
        GuildToolDB.publishReq = GuildToolDB.publishReq or {}
        GuildToolDB.publishReq.two = time()
        ReloadUI()
    end)
    -- officiers / GM seulement (visible et cliquable)
    w:HookScript("OnShow", function() pub:SetShown(ns:IsOfficerOrGM()) end)
    y = y + 30
    app:SetHeight(y)
    child = child0
    -- onglet Admin : mises à jour (en haut), grades d'officier, droits temporaires (sous les grades)
    self:CreateOfficerRanks(w, child)
    y = 58 + 70
    child:SetHeight(y + 40)
    -- droits d'officier temporaires (officiers) : sous les boutons, hauteur variable
    w.grantY = y
    self:CreateGrants(w, child)
    w:HookScript("OnShow", function() ns:RefreshGrants() end)

    -- Échap ferme la fenêtre (et seulement elle)
    w:EnableKeyboard(true)
    w:SetScript("OnKeyDown", function(self, key)
        if InCombatLockdown() then return end
        if key == "ESCAPE" then
            self:SetPropagateKeyboardInput(false)
            self:Hide()
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)

    -- boutons de la barre du haut, comme Sync / Settings de l'appli : /reload (à gauche) et Settings (engrenage)
    local b = ns.IconBox(self.topBar, "Interface\\AddOns\\GuildTool\\media\\gear", "Settings")
    b:SetScript("OnClick", function() ns:ShowSettings() end)
    self.settingsBtn = b
    local rl = ns.IconBox(self.topBar, "Interface\\AddOns\\GuildTool\\media\\sync", "Reload the interface (/reload)")
    rl:SetPoint("RIGHT", b, "LEFT", -6, 0)
    rl:SetScript("OnClick", function() ReloadUI() end)
    self.reloadBtn = rl
end

-- Position et taille (dans la fenêtre principale) : 1/4 de la largeur, 1/2 de la hauteur par défaut
-- Onglet Settings (= appli) : la fenêtre devient la page (plus de cadre, de barre de titre ni de coin), contenu centré
-- (720 px au plus) ; Undo / Redo dans la barre indicateur, à gauche du « ? »
function ns:SettingsAsPage(page)
    local w = self.settingsPage
    if not (w and page) then return end
    self.settingsAsPage = page
    w:SetParent(page)
    w:SetFrameLevel(page:GetFrameLevel() + 1)
    w:ClearAllPoints()
    w:SetAllPoints(page)
    w.bg:Hide()
    for _, e in ipairs(w.edges or {}) do e:Hide() end
    if w.hlEdges then for _, e in ipairs(w.hlEdges) do e:Hide() end end
    w.bar:Hide() w.grip:Hide() w.footLine:Hide()
    w:EnableKeyboard(false)
    w:SetScript("OnKeyDown", nil)
    local ub = CreateFrame("Frame", nil, self.sub)
    ub:SetSize(420, 24)
    ub:SetPoint("RIGHT", self.helpBtn or self.tabLookBtn, "LEFT", -8, 0)
    for _, x in ipairs({ w.undo, w.redo, w.undoInfo }) do x:SetParent(ub) x:ClearAllPoints() end
    w.redo:SetPoint("RIGHT", 0, 0)
    w.undo:SetPoint("RIGHT", w.redo, "LEFT", -6, 0)
    w.undoInfo:SetPoint("RIGHT", w.undo, "LEFT", -8, 0)
    w.undoInfo:SetJustifyH("RIGHT")
    ub:Hide()
    self.settingsUndoBar = ub
    -- sous-onglets Appearance / Admin, à gauche de la barre indicateur (comme l'appli)
    local tabs = CreateFrame("Frame", nil, self.sub)
    tabs:SetSize(260, 26)
    tabs:SetPoint("LEFT", 12, 0)
    tabs.btns = {}
    local prev
    for _, key in ipairs({ "appearance", "admin" }) do
        local b = CreateFrame("Button", nil, tabs)
        b:SetHeight(26)
        ns.Fill(b, C.hl, 0)
        ns.Border(b, C.hl, 0)
        b.label = ns.Text(b, 12.5, 600)
        b.label:SetPoint("CENTER")
        b.key = key
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("LEFT", 0, 0) end
        b:SetScript("OnClick", function(s) ns:SettingsTab(s.key) end)
        b:SetScript("OnEnter", function(s) if not s.on then s.label:SetTextColor(1, 1, 1) end end)
        b:SetScript("OnLeave", function() ns:SettingsTab() end)
        tabs.btns[key] = b
        prev = b
    end
    tabs:Hide()
    self.settingsTabs = tabs
    w:Show()
    self:SettingsTab(self.db.ui.setTab or "appearance")
end
-- onglet des Settings : Appearance (réglages d'apparence) ou Admin (mises à jour, grades d'officier, droits
-- temporaires) ; sans argument : redessine les boutons
function ns:SettingsTab(key)
    local w, tabs = self.settingsPage, self.settingsTabs
    if not (w and tabs) then return end
    if key then self.db.ui.setTab = key end
    key = self.db.ui.setTab or "appearance"
    w.tab = key
    for k, b in pairs(tabs.btns) do
        local on = k == key
        b.on = on
        ns.SetFont(b.label, 12.5, 600)
        b.label:SetText(ns.L(k == "admin" and "Admin" or "Appearance"))
        b:SetWidth(b.label:GetStringWidth() + 34)
        local c = on and C.hl or C.mute
        b.label:SetTextColor(on and c[1] or C.mute[1], on and c[2] or C.mute[2], on and c[3] or C.mute[3])
        ns.SetBorderColor(b, C.hl, on and 1 or 0)
        b.bg:SetColorTexture(C.hl[1], C.hl[2], C.hl[3], on and 0.08 or 0)
    end
    local admin = key == "admin"
    w.appTab:SetShown(not admin)
    for _, b in ipairs(w.logButtons or {}) do b:SetShown(admin) end
    if w.ranks then w.ranks:SetShown(admin) end
    if w.grants then w.grants:SetShown(admin) end
    if admin then
        self:FillOfficerRanks()
        self:RefreshGrants()
    else
        w.scroll.child:SetHeight(w.appTab:GetHeight() + 20)
    end
    w.scroll:ScrollTo(0)
end

-- Settings > Admin : grades de guilde d'officier / admin (un bouton par grade, en ligne ; allumé = officier) ;
-- partagés avec la guilde par l'exe (/reload), le plus récent gagne. Les 2 premiers grades le sont toujours
-- (allumés, un peu grisés, pas cliquables).
function ns:CreateOfficerRanks(w, child)
    local f = CreateFrame("Frame", nil, child)
    f:SetPoint("TOPLEFT", 0, -58)
    f:SetPoint("TOPRIGHT", 0, -58)
    f:SetHeight(70)
    f.title = ns.Text(f, 9.5, 700, C.mute)
    f.title:SetPoint("TOPLEFT", 10, -8)
    local l = ns.Tex(f, C.border, "ARTWORK")
    l:SetPoint("TOPLEFT", 10, -22) l:SetPoint("TOPRIGHT", -10, -22) l:SetHeight(1)
    f.help = ns.Text(f, 10.5, 400, C.mute)
    f.help:SetPoint("TOPLEFT", 10, -30)
    f.help:SetPoint("TOPRIGHT", -10, -30)
    f.help:SetWordWrap(true)
    f.help:SetJustifyH("LEFT")
    f.btns = {}
    w.ranks = f
end
function ns:FillOfficerRanks()
    local w = self.settingsPage
    local f = w and w.ranks
    if not f then return end
    local L = ns.L
    ns.SetFont(f.title, 9.5, 700)
    f.title:SetText(strupper(L("Officer ranks")))
    ns.SetFont(f.help, 10.5, 400)
    f.help:SetText(L("Guild ranks treated as officers / admins (Guild Tool and /tlc rights), for the whole guild (sent by Guild Tool after /reload). Click a rank to switch it. The first two ranks always are."))
    local n = GuildControlGetNumRanks and GuildControlGetNumRanks() or 0
    local maxW = math.max(200, (f:GetWidth() or 0) > 0 and f:GetWidth() - 20 or 680)
    local x, yy = 10, 30 + math.ceil(f.help:GetStringHeight() or 14) + 10
    local may = self:IsOfficerOrGM()
    for i = 1, n do
        local idx = i - 1
        local b = f.btns[i]
        if not b then
            b = CreateFrame("Button", nil, f)
            b:SetHeight(26)
            ns.Fill(b, C.input)
            ns.Border(b, C.border)
            b.label = ns.Text(b, 11.5, 600)
            b.label:SetPoint("CENTER")
            b:SetScript("OnClick", function(s) ns:ToggleOfficerRank(s.idx) end)
            b:SetScript("OnEnter", function(s)
                if not s.on then ns.SetBorderColor(s, C.hl, 0.6) end
                ns.TipOwner(s)
                GameTooltip:SetText(s.label:GetText() or "", 1, 1, 1)
                GameTooltip:AddLine(ns.L(s.idx <= 1 and "The first two ranks are always officers." or (s.on and "Officer / admin rank: click to remove it." or "Click: make this rank officer / admin.")), 0.8, 0.8, 0.8, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function(s) ns.SetBorderColor(s, s.on and C.hl or C.border) GameTooltip:Hide() end)
            f.btns[i] = b
        end
        b.idx = idx
        ns.SetFont(b.label, 11.5, 600)
        b.label:SetText(GuildControlGetRankName(i) or ("#" .. i))
        local bw = math.ceil(b.label:GetStringWidth()) + 26
        b:SetWidth(bw)
        if x > 10 and x + bw > maxW + 10 then x, yy = 10, yy + 32 end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", x, -yy)
        x = x + bw + 6
        local on = ns.OfficerRank(b.label:GetText(), idx)
        b.on = on
        ns.SetBorderColor(b, on and C.hl or C.border)
        b.bg:SetColorTexture(on and C.hl[1] * 0.35 or C.input[1], on and C.hl[2] * 0.35 or C.input[2], on and C.hl[3] * 0.35 or C.input[3])
        local tc = on and C.white or C.mute
        b.label:SetTextColor(tc[1], tc[2], tc[3])
        b:SetAlpha((may and idx > 1) and 1 or 0.55)
        b:SetEnabled(idx > 1)
        b:Show()
    end
    for i = n + 1, #f.btns do f.btns[i]:Hide() end
    if n == 0 then
        f.empty = f.empty or ns.Text(f, 11, 400, C.mute)
        f.empty:SetPoint("TOPLEFT", 10, -yy)
        f.empty:SetText(L("Guild ranks not read yet: open the guild window once, then come back here."))
        f.empty:Show()
    elseif f.empty then
        f.empty:Hide()
    end
    local h = yy + 26 + 10
    f:SetHeight(h)
    w.grantY = 58 + h
    if w.grants then
        w.grants:ClearAllPoints()
        w.grants:SetPoint("TOPLEFT", 0, -w.grantY)
        w.grants:SetPoint("TOPRIGHT", 0, -w.grantY)
    end
end
-- (officier / GM) grade allumé / éteint ; la liste repart des grades en vigueur (3 plus hauts si jamais réglée)
function ns:ToggleOfficerRank(idx)
    if idx <= 1 then return end   -- 2 premiers grades : toujours officiers
    if not self:IsOfficerOrGM() then
        UIErrorsFrame:AddMessage(ns.L("Only the officers can change it."), 1, 0.42, 0.42)
        return
    end
    local n = GuildControlGetNumRanks and GuildControlGetNumRanks() or 0
    if n == 0 then return end
    local set = {}
    for i = 0, math.max(n - 1, 0) do if ns.OfficerRank(GuildControlGetRankName(i + 1), i) then set[i] = true end end
    set[idx] = not set[idx] or nil
    set[0], set[1] = true, true
    local r = {}
    for i in pairs(set) do r[#r + 1] = i end
    table.sort(r)
    self.db.officerRanks = { r = r, t = time() }
    if self.ScanRoster then self:ScanRoster() end
    self:FillOfficerRanks()
    self:RefreshGrants()
end
function ns:PlaceSettings()
    local w, f = self.settingsPage, self.frame
    local page = self.settingsAsPage
    if page then
        local cw = math.min(720, (page:GetWidth() or ns.W) - 20)
        w.scroll:ClearAllPoints()
        w.scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 14, -10)
        w.scroll:SetPoint("BOTTOMLEFT", page, "BOTTOMLEFT", 14, 10)
        w.scroll:SetWidth(cw)
        w.scroll.child:SetWidth(cw - 8)
        w.scroll:UpdateThumb()
        return
    end
    local r = self.db.ui.setWin
    if not r then
        r = { w = ns.W / 4, h = ns.H / 2, x = ns.W * 0.73, y = 50 }
        self.db.ui.setWin = r
    end
    local W, H = f:GetWidth(), f:GetHeight()
    r.w = math.max(280, math.min(r.w, W - 4))
    r.h = math.max(240, math.min(r.h, H - 4))
    r.x = math.max(2, math.min(r.x, W - r.w - 2))
    r.y = math.max(2, math.min(r.y, H - r.h - 2))
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT", f, "TOPLEFT", r.x, -r.y)
    w:SetSize(r.w, r.h)
    w.scroll.child:SetWidth(r.w - 8)
    w.scroll:UpdateThumb()
end

function ns:SaveSettingsRect() end -- la position est déjà dans db.ui.setWin

-- couleur affichée d'un réglage (Members : lignes = couleurs des lockouts, en-tête = couleur des barres, par défaut)
local COLOR_DEF = { memRowA = "lockA", memRowB = "lockB" }
function ns:AppearanceColor(key)
    local a = self.db.appearance
    local v = a[key]
    if not v and COLOR_DEF[key] then v = a[COLOR_DEF[key]] end
    if not v and key == "memHead" then v = ("#%02x%02x%02x"):format(math.floor(C.head[1] * 255 + 0.5), math.floor(C.head[2] * 255 + 0.5), math.floor(C.head[3] * 255 + 0.5)) end
    return v or (key == "memRowB" and "#34363e" or "#0e0f12")
end
function ns:UpdateSwatches(win)
    for _, sw in ipairs((win or self.settingsPage).swatches) do
        local c = ns.Hex((self:AppearanceColor(sw.key)):gsub("#", ""))
        sw.tex:SetColorTexture(c[1], c[2], c[3])
    end
end

-- Apparence d'un onglet : engrenage à droite de la barre indicateur -> fenêtre des réglages qui touchent cet onglet ;
-- ceux qui touchent tous les onglets (fond, barre d'onglets) y sont propres à l'onglet (appearance.tabs)
local TL_NAME = { calendar = "Calendar", comps = "Raid Comps", assigns = "Assigns", members = "Members", loots = "Loots" }
-- Champ numérique (px) à droite de la ligne : Entrée valide (borné lo..hi), Échap annule
local function numBox(row, key, def, lo, hi, label)
    local eb = CreateFrame("EditBox", nil, row)
    eb:SetSize(42, 20)
    eb:SetPoint("RIGHT", -4, 0)
    eb:SetFont(ns.FONT[600], 12, "")
    eb:SetJustifyH("CENTER")
    eb:SetAutoFocus(false)
    eb:SetNumeric(true)
    eb:SetMaxLetters(2)
    ns.Fill(eb, C.input)
    ns.Border(eb, C.border)
    local px = ns.Text(row, 11, 600, C.mute)
    px:SetPoint("RIGHT", eb, "LEFT", -4, 0)
    px:SetText("px")
    local function show() eb:SetText(tostring(math.floor(ns:AGet(key, def) + 0.5))) end
    eb:SetScript("OnEnterPressed", function(self)
        local v = tonumber(self:GetText())
        self:ClearFocus()
        if v then
            v = math.max(lo, math.min(hi, math.floor(v)))
            ns:SetAppearanceUndo(key, v, label)
            ns:AppearanceChanged()
        end
        show()
    end)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() show() end)
    eb:SetScript("OnEditFocusGained", function(self) ns.SetBorderColor(self, C.accent) self:HighlightText() end)
    eb:SetScript("OnEditFocusLost", function(self) ns.SetBorderColor(self, C.border) show() end)
    local prev = row.Update
    function row:Update() if prev then prev(self) end show() end
    help(eb, row.helpText)
    return eb
end
local function tlSwitch(row, isOn, onClick)
    local sw = CreateFrame("Button", nil, row)
    sw:SetSize(30, 16)
    sw:SetPoint("RIGHT", -4, 0)
    sw.track = ns.Tex(sw, C.border, "ARTWORK")
    sw.track:SetAllPoints()
    sw.knob = ns.Tex(sw, C.mute, "OVERLAY")
    sw.knob:SetSize(12, 12)
    sw:SetScript("OnClick", onClick)
    local prev = row.Update
    function row:Update()
        if prev then prev(self) end
        local on = isOn()
        sw.knob:ClearAllPoints()
        sw.knob:SetPoint(on and "RIGHT" or "LEFT", on and -2 or 2, 0)
        local c, k = on and C.accent or C.border, on and C.white or C.mute
        sw.track:SetColorTexture(c[1], c[2], c[3])
        sw.knob:SetColorTexture(k[1], k[2], k[3])
    end
end
local function tlBuild(w, page)
    local box = CreateFrame("Frame", nil, w)
    box:SetPoint("TOPLEFT", 1, -30)
    box:SetPoint("TOPRIGHT", -1, -30)
    box.rows = {}
    local y = 6
    local function row(label, helpText, cond)
        local r = CreateFrame("Frame", nil, box)
        r:SetHeight(ROW_H)
        r:EnableMouse(true)
        r.helpText = helpText
        r.cond = cond
        r.label = ns.Text(r, 12, 600)
        r.label:SetPoint("LEFT", 0, 0)
        r.label:SetText(ns.L(label))
        help(r, helpText)
        box.rows[#box.rows + 1] = r
        return r
    end
    local own = function(k) return "t." .. page .. "." .. k end
    local bgr = row("Background opac/blur", "Opacity and blur of the window background image in this tab only.")
    miniSlider(bgr, own("bgBlur"), 0, "Background opac/blur", nil, TWO_W)
    miniSlider(bgr, own("bgAlpha"), 0.6, "Background opac/blur", TWO_X, TWO_W)
    local hr = row("Header opac/blur", "Opacity and blur of the top bar (tab names) in this tab only" .. (page == "assigns" and ", and of the bar of the sub-tabs (Recap, bosses)." or "."))
    miniSlider(hr, own("hdrGlass"), 0, "Header opac/blur", nil, TWO_W)
    miniSlider(hr, own("hdrAlpha"), 1, "Header opac/blur", TWO_X, TWO_W)
    local FRAMES_HELP = {
        calendar = "Opacity and blur of the day frames.", comps = "Opacity and blur of the character list.",
        assigns = "Opacity and blur of the raid group frames (Recap).", members = "Opacity and blur of the character lines and of the header bar.",
        craft = "Opacity and blur of the profession bars and category buttons.",
        loots = "Opacity and blur of the frames: lines (History), players (Compare), Bislist, your characters and the loot intent (Wishlist), bosses (Tables).",
    }
    local fr = row("Frames opac/blur", FRAMES_HELP[page] or "Opacity and blur of the frames of this tab.")
    if page == "loots" then
        miniSlider(fr, "lootBlur", 0, "Frames opac/blur", nil, TWO_W)
        miniSlider(fr, "lootAlpha", 0.85, "Frames opac/blur", TWO_X, TWO_W)
    else
        miniSlider(fr, own("listGlass"), 0, "Frames opac/blur", nil, TWO_W)
        miniSlider(fr, own("tabsAlpha"), 1, "Frames opac/blur", TWO_X, TWO_W)
    end
    if page == "calendar" then
        local kr = row("Lockouts", "Alternate lockout weeks in the calendar (Wednesday to Tuesday).")
        local kb = swatch(kr, "lockB") kb:SetPoint("RIGHT", -4, 0)
        local ka = swatch(kr, "lockA") ka:SetPoint("RIGHT", kb, "LEFT", -4, 0)
        w.swatches[#w.swatches + 1] = ka
        w.swatches[#w.swatches + 1] = kb
    elseif page == "comps" then
        miniSlider(row("Comp images", "Opacity of the raid image behind each comp."), "compAlpha", 0.3, "Comp images")
        numBox(row("Raid buff icons size", "Size of the raid buff and debuff icons (pixels)."), "buffSizeR", 16, 10, 32, "Raid buff icons size")
        numBox(row("Group buff icons size", "Size of the buff icons of each group (pixels)."), "buffSizeG", 13, 8, 28, "Group buff icons size")
        numBox(row("Buff frame thickness", "Thickness of the green / red frame around the buff icons (pixels)."), "buffBorder", 1, 1, 4, "Buff frame thickness")
        miniSlider(row("Buff frame color", "Intensity of the green / red frame color: 100% = normal, 0% = black."), "buffInt", 1, "Buff frame color")
        miniSlider(row("Buff icons color", "Intensity of the buff icon colors: 100% = normal, 0% = black."), "buffIconInt", 1, "Buff icons color")
    elseif page == "assigns" then
        tlSwitch(row("Assign's Thematic Background", "In the Assigns tab, the window background becomes the image of the raid instead of the general background. The placement of the image is edited in Guild Tool."),
            function() return ns.db.appearance.assignNoBg and true or false end,
            function() ns:SetAppearanceUndo("assignNoBg", not ns.db.appearance.assignNoBg, "Assign's Thematic Background") ns:AppearanceChanged() end)
    elseif page == "members" then
        local lr = row("Line colors", "Alternate colors of the character lines (by default the lockout colors of the calendar). Their opacity: Frames opac.")
        local lb = swatch(lr, "memRowB") lb:SetPoint("RIGHT", -4, 0)
        local la = swatch(lr, "memRowA") la:SetPoint("RIGHT", lb, "LEFT", -4, 0)
        local hr2 = row("Header bar color", "Color of the header bar of the list (Character, Main, Discord…). Its opacity: Frames opac.")
        local hb = swatch(hr2, "memHead") hb:SetPoint("RIGHT", -4, 0)
        w.swatches[#w.swatches + 1] = la
        w.swatches[#w.swatches + 1] = lb
        w.swatches[#w.swatches + 1] = hb
        local mb = row("Members Background opac/blur", "Opacity and blur of the background of the details of a character (its opened line).")
        miniSlider(mb, "membersBlur", 0.6, "Members Background opac/blur", nil, TWO_W)
        miniSlider(mb, "membersAlpha", 0.55, "Members Background opac/blur", TWO_X, TWO_W)
        local dr = row("Char details opac/blur", "Members, character details: opacity and blur of the frames of the talents and of the attendance.")
        miniSlider(dr, "detBlur", 0, "Char details opac/blur", nil, TWO_W)
        miniSlider(dr, "detAlpha", 0.22, "Char details opac/blur", TWO_X, TWO_W)
        miniSlider(row("Talent background", "Opacity of the talent tree backgrounds (Members, character details)."), "talentBg", 0.35, "Talent background")
        tlSwitch(row("Members custom background", "Show the background pictures chosen by the players for their characters (Members, character details)."),
            function() return not ns.db.appearance.charImgOff end,
            function() ns:SetAppearanceUndo("charImgOff", not ns.db.appearance.charImgOff, "Members custom background") ns:AppearanceChanged() end)
        -- seulement si l'interrupteur est actif
        local cb = row("Custom Background opac/blur", "Opacity and blur of the background picture of a character (Members, character details).",
            function() return not ns.db.appearance.charImgOff end)
        miniSlider(cb, "charImgBlur", 0, "Custom Background opac/blur", nil, TWO_W)
        miniSlider(cb, "charImgA", 0.5, "Custom Background opac/blur", TWO_X, TWO_W)
    end
    function box:Layout()
        local yy = 6
        for _, r in ipairs(self.rows) do
            local show = not r.cond or r.cond()
            r:SetShown(show)
            if show then
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", 10, -yy) r:SetPoint("TOPRIGHT", -10, -yy)
                yy = yy + ROW_H
            end
        end
        self:SetHeight(yy + 6)
        return yy + 6
    end
    return box
end
function ns:CreateTabLook()
    local w = CreateFrame("Frame", nil, self.frame)
    w:SetFrameLevel(self.frame:GetFrameLevel() + 80)
    w:SetSize(380, 200)
    w:SetPoint("TOPRIGHT", self.frame, "TOPRIGHT", -10, -ns.BODY_TOP - 6)
    w:EnableMouse(true)
    ns.Fill(w, C.bg, 0.97)
    ns.Border(w, C.hl)
    ns.HighlightBorder(w)
    w:Hide()
    local bar = CreateFrame("Frame", nil, w)
    bar:SetPoint("TOPLEFT", 1, -1) bar:SetPoint("TOPRIGHT", -1, -1)
    bar:SetHeight(28)
    ns.Fill(bar, C.head)
    w.title = ns.Text(bar, 12.5, 700, C.white)
    w.title:SetPoint("LEFT", 10, 0)
    local close = ns.IconButton(bar, "×", 22, ns.L("Close (Esc)"))
    close:SetPoint("RIGHT", -3, 0)
    close:SetScript("OnClick", function() w:Hide() end)
    w.undo = ns.Button(w, ns.L("Undo"), 60, 22)
    w.undo:SetPoint("BOTTOMLEFT", 8, 7)
    w.undo:SetScript("OnClick", function() ns:UndoSetting() end)
    w.redo = ns.Button(w, ns.L("Redo"), 60, 22)
    w.redo:SetPoint("LEFT", w.undo, "RIGHT", 6, 0)
    w.redo:SetScript("OnClick", function() ns:RedoSetting() end)
    w.note = ns.Text(w, 10, 400, C.mute)
    w.note:SetPoint("BOTTOMRIGHT", -10, 12)
    w.swatches, w.boxes = {}, {}
    w:EnableKeyboard(true)
    w:SetScript("OnKeyDown", function(f, key)
        if InCombatLockdown() then return end
        if key == "ESCAPE" then f:SetPropagateKeyboardInput(false) f:Hide() else f:SetPropagateKeyboardInput(true) end
    end)
    self.tabLook = w
    -- palette à droite de la barre indicateur, aide « ? » à sa gauche ; le texte d'info de la barre passe à leur gauche
    local b = ns.IconBox(self.sub, "Interface\\AddOns\\GuildTool\\media\\tablook", "Appearance of this tab", 28, 24)
    b:SetPoint("RIGHT", -6, 0)
    b.icon:SetSize(17, 17)
    b:SetScript("OnClick", function() if w:IsShown() and w.page == ns.db.ui.page then w:Hide() else ns:FillTabLook() end end)
    local hb = ns.IconBox(self.sub, "Interface\\AddOns\\GuildTool\\media\\help", "What is this page for?", 28, 24)
    hb:SetPoint("RIGHT", b, "LEFT", -4, 0)
    hb.icon:SetSize(18, 18)
    hb.icon:SetVertexColor(1, 1, 1)
    hb:SetScript("OnClick", function() ns:ShowHelp(not (ns.helpWin and ns.helpWin:IsShown() and ns.helpWin.key == ns:HelpKey())) end)
    self.helpBtn = hb
    self.sub.info:ClearAllPoints()
    self.sub.info:SetPoint("RIGHT", hb, "LEFT", -10, 0)
    self.tabLookBtn = b
end
-- contenu de la fenêtre pour l'onglet affiché (construit une fois par onglet)
function ns:FillTabLook()
    local w = self.tabLook
    if not w then return end
    local page = self.db.ui.page
    w.page = page
    for p, box in pairs(w.boxes) do box:SetShown(p == page) end
    w.boxes[page] = w.boxes[page] or tlBuild(w, page)
    local box = w.boxes[page]
    box:Show()
    ns.SetFont(w.title, 12.5, 700)
    w.title:SetText(ns.L("Appearance") .. "  ·  " .. ns.L(TL_NAME[page] or page))
    ns.SetFont(w.note, 10, 400)
    w.note:SetText(ns.L("Only this tab · general settings: Settings"))
    local h = box:Layout()
    w:SetHeight(30 + h + 36)
    self:UndoButtons(w)
    w:Show()
    self:UpdateSwatches(w)
    for _, r in ipairs(box.rows) do if r.Update then r:Update() end end
end

function ns:UpdateSettings()
    -- fenêtre d'apparence de l'onglet ouverte : ses curseurs suivent (Undo, changements)
    local tl = self.tabLook
    if tl and tl:IsShown() then
        if tl.page ~= self.db.ui.page then tl:Hide() else self:FillTabLook() end
        self:UndoButtons(tl)
    end
    local w = self.settingsPage
    if not (w and w:IsShown()) then return end
    self:UpdateSwatches()
    for _, r in ipairs(w.rows) do r:Update() end
    self:UndoButtons(w)
end

-- Sélecteur de couleur du jeu (API moderne SetupColorPickerAndShow, sinon l'ancienne)
function ns:PickColor(key)
    local c = ns.Hex((self:AppearanceColor(key)):gsub("#", ""))
    local label = key == "base" and "Base color" or (key == "hl" or key == "hl2") and "Highlight"
        or (key == "memRowA" or key == "memRowB") and "Line colors" or key == "memHead" and "Header bar color" or "Lockout colors"
    local function apply(r, g, b)
        self:SetAppearanceUndo(key, ("#%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5)), label)
        -- surbrillance : appliquée tout de suite
        if key == "hl" then ns.ApplyHighlight(self.db.appearance.hl) ns.RepaintHighlight() end
        self:Refresh()
    end
    local info = {
        r = c[1], g = c[2], b = c[3], hasOpacity = false,
        swatchFunc = function() apply(ColorPickerFrame:GetColorRGB()) end,
        cancelFunc = function() apply(c[1], c[2], c[3]) end,
    }
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow(info)
    else
        ColorPickerFrame.func, ColorPickerFrame.cancelFunc, ColorPickerFrame.hasOpacity = info.swatchFunc, info.cancelFunc, false
        ColorPickerFrame:SetColorRGB(c[1], c[2], c[3])
        ColorPickerFrame:Show()
    end
end

---------------------------------------------------------------------------
-- Droits d'officier temporaires (officiers) : donnés / retirés ici, écrits dans GuildToolDB.grantQueue au /reload,
-- envoyés une seule fois par l'exe avec leur date ; le serveur garde le changement le plus récent (une demande plus
-- ancienne arrivée en retard est ignorée). Rien ne passe par le chat addon : pas d'écho entre joueurs.
---------------------------------------------------------------------------
-- État voulu d'un membre : dernière demande en attente ici, sinon liste de l'exe ; pending = pas encore envoyée
function ns:GrantState(id)
    local on, pending
    for _, q in ipairs(self.db.grantQueue or {}) do
        if q.id == id then on, pending = q.on and true or false, true end
    end
    if pending then return on, true end
    for _, m in ipairs(self.db.guildMembers or {}) do
        if m.id == id then return m.g and true or false, false end
    end
    return false, false
end

-- Une seule demande par membre dans la file (la nouvelle remplace la précédente non envoyée) ; toujours ajoutée,
-- même si elle revient à l'état connu : celui-ci peut dater d'avant une demande déjà envoyée par l'exe
function ns:QueueGrant(id, on)
    if not self:MayEdit() then return end
    local q = self.db.grantQueue or {}
    self.db.grantQueue = q
    for i = #q, 1, -1 do if q[i].id == id then table.remove(q, i) end end
    q[#q + 1] = { id = id, on = on and true or false, t = time() }
    self:RefreshGrants()
end

local GRANT_ROW = 24
function ns:CreateGrants(w, child)
    local L = ns.L
    local g = CreateFrame("Frame", nil, child)
    g:SetPoint("TOPLEFT", 0, -w.grantY)
    g:SetPoint("TOPRIGHT", 0, -w.grantY)
    g:SetHeight(1)
    w.grants = g
    g.title = ns.Text(g, 9.5, 700, C.mute)
    g.title:SetPoint("TOPLEFT", 10, -8)
    g.title:SetText(strupper(L("Temporary officers")))
    local l = ns.Tex(g, C.border, "ARTWORK")
    l:SetPoint("TOPLEFT", 10, -22) l:SetPoint("TOPRIGHT", -10, -22) l:SetHeight(1)
    g:EnableMouse(true)
    help(g, "Officer rights given by an officer (on top of the Discord officer role). Sent by Guild Tool after /reload; the most recent change wins.")
    -- recherche d'un membre à promouvoir (nom Discord ou perso)
    local eb = CreateFrame("EditBox", nil, g)
    eb:SetHeight(22)
    eb:SetFont(ns.FONT[500], 11.5, "")
    eb:SetTextInsets(6, 6, 0, 0)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(30)
    ns.Fill(eb, C.input)
    ns.Border(eb, C.border)
    eb.ph = ns.Text(eb, 11.5, 400, C.mute)
    eb.ph:SetPoint("LEFT", 6, 0)
    eb.ph:SetText(L("Add a member..."))
    eb:SetScript("OnTextChanged", function(self) self.ph:SetShown(self:GetText() == "") ns:RefreshGrants() end)
    eb:SetScript("OnEscapePressed", function(self) self:SetText("") self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self)
        local c = g.cands and g.cands[1]
        if c then ns:QueueGrant(c.id, true) self:SetText("") end
        self:ClearFocus()
    end)
    g.search = eb
    g.note = ns.Text(g, 10.5, 400, C.mute)
    g.note:SetWordWrap(true)
    g.note:SetJustifyH("LEFT")
    g.reload = ns.Button(g, L("Reload to send"), 130, 22)
    g.reload:SetScript("OnClick", function() ReloadUI() end)
    g.rows = {}
end

local function grantRow(g, i)
    local r = g.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, g)
    r:SetHeight(GRANT_ROW)
    r.name = ns.Text(r, 12, 600)
    r.name:SetPoint("LEFT", 10, 0)
    r.chars = ns.Text(r, 10.5, 400, C.mute)
    r.chars:SetPoint("LEFT", r.name, "RIGHT", 8, 0)
    r.chars:SetWordWrap(false)
    r.btn = ns.IconButton(r, "×", 20)
    r.btn:SetPoint("RIGHT", -8, 0)
    r.state = ns.Text(r, 10.5, 600, C.mute)
    r.state:SetPoint("RIGHT", r.btn, "LEFT", -6, 0)
    r.chars:SetPoint("RIGHT", r.state, "LEFT", -8, 0)
    r.btn:SetScript("OnClick", function(self) ns:QueueGrant(r.id, r.add) end)
    r.btn:HookScript("OnEnter", function(self)
        ns.TipOwner(self)
        GameTooltip:SetText(ns.L(r.add and "Give the officer rights" or "Remove the officer rights"), 1, 1, 1)
        GameTooltip:Show()
    end)
    g.rows[i] = r
    return r
end

function ns:RefreshGrants()
    local w = self.settingsPage
    local g = w and w.grants
    if not g then return end
    local L = ns.L
    local members = self.db.guildMembers or {}
    -- officiers seulement (l'exe n'envoie la liste qu'à un compte officier)
    if not (self:MayEdit() and #members > 0) then
        g:Hide()
        w.scroll.child:SetHeight(w.grantY + 40)
        return
    end
    g:Show()
    local y, n = 28, 0
    local function place(m, add, stateText)
        n = n + 1
        local r = grantRow(g, n)
        r.id, r.add = m.id, add
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -y) r:SetPoint("TOPRIGHT", 0, -y)
        ns.SetFont(r.name, 12, 600)
        r.name:SetText(m.n or "?")
        ns.SetFont(r.chars, 10.5, 400)
        r.chars:SetText(table.concat(m.chars or {}, ", "))
        ns.SetFont(r.state, 10.5, 600)
        r.state:SetText(stateText or "")
        r.btn.label:SetText(add and "+" or "×")
        local c = add and C.mute or C.text
        r.name:SetTextColor(c[1], c[2], c[3])
        r:Show()
        y = y + GRANT_ROW
    end
    -- droits donnés (ou demandés ici) ; retrait en attente : grisé, « + » pour revenir dessus
    local pendingAny = false
    for _, m in ipairs(members) do
        local on, pending = self:GrantState(m.id)
        if pending then pendingAny = true end
        if on or (pending and m.g) then
            place(m, not on, pending and L(on and "Pending" or "Removal pending") or nil)
        end
    end
    -- recherche : membres sans droits d'officier (ni admin, ni rôle officier), 6 au plus
    y = y + 6
    g.search:ClearAllPoints()
    g.search:SetPoint("TOPLEFT", 10, -y) g.search:SetPoint("TOPRIGHT", -10, -y)
    y = y + 28
    local q = strlower(g.search:GetText() or "")
    g.cands = {}
    if q ~= "" then
        for _, m in ipairs(members) do
            local hit = strlower(m.n or ""):find(q, 1, true)
            for _, c in ipairs(m.chars or {}) do hit = hit or strlower(c):find(q, 1, true) end
            if hit and not (m.a or m.o) and not self:GrantState(m.id) and #g.cands < 6 then g.cands[#g.cands + 1] = m end
        end
    end
    for _, m in ipairs(g.cands) do place(m, true) end
    for i = n + 1, #g.rows do g.rows[i]:Hide() end
    -- envoi : au /reload (SavedVariables), par l'exe
    y = y + 4
    g.note:ClearAllPoints()
    g.note:SetPoint("TOPLEFT", 10, -y) g.note:SetPoint("TOPRIGHT", -10, -y)
    ns.SetFont(g.note, 10.5, 400)
    g.note:SetText(L(pendingAny and "Pending changes are sent by Guild Tool after /reload." or "Changes are sent by Guild Tool after /reload; the most recent change wins."))
    y = y + g.note:GetStringHeight() + 6
    g.reload:SetShown(pendingAny)
    g.reload:ClearAllPoints()
    g.reload:SetPoint("TOPLEFT", 10, -y)
    if pendingAny then y = y + 28 end
    g:SetHeight(y)
    if w.tab == "admin" then w.scroll.child:SetHeight(w.grantY + y + 20) end
    if w.scroll.UpdateThumb then w.scroll:UpdateThumb() end
end

function ns:ShowSettings()
    local w = self.settingsPage
    -- onglet Settings : y aller (ou revenir à l'onglet d'avant)
    if self.settingsAsPage then
        if self.db.ui.page == "settings" then self:ShowPage(self.db.ui.setFrom or "calendar")
        else self.db.ui.setFrom = self.db.ui.page self:ShowPage("settings") end
        return
    end
    if w:IsShown() then w:Hide() return end
    w:Show()
    self:PlaceSettings()
    self:UpdateSettings()
end

-- ------------------------------------------------------------------ aide (« ? ») : à quoi sert la page (= appli)
-- une aide par onglet et par vue de Loots ; texte des officiers (écrit dans l'appli, db.helpTexts) sinon celui-ci ;
-- montrée d'office la première fois qu'on arrive sur la page (db.ui.helpSeen)
ns.HELP_DEFAULT = {
    ["calendar"] = "The raid calendar of the guild, filled from Raid-Helper. Click an event to see its sign-ups and its comp; past events show their logs. Use Absence to mark the days you will be away (the officers see it when they build the comps).",
    ["comps"] = "The raid comps of the lockout week. Drag the sign-ups from the table on the right of each row (same raid, Main Raid events) into the groups, or let Autofill do it (raid buffs first). The icons above each comp are the missing raid buffs and debuffs. The eye shows the comp to everyone, the arrow posts it on Discord.",
    ["assigns"] = "The assignments of a comp, boss by boss: who tanks, heals, interrupts or goes where on the map. Recap sums up the jobs of each player. Click the title to choose another comp.",
    ["logs"] = "The reports of the guild on Warcraft Logs, phase by phase. Click a report to open it in your browser.",
    ["members"] = "Every character of the guild: main, Discord name, specs, attendance, professions and role. Click a line to see the character's gear, talents and attendance. Drag the sort chips at the top to change the order.",
    ["loots:boss"] = "The loot tables of each raid, boss by boss, with who received each item. The star adds an item to the wishlist of one of your characters.",
    ["loots:wish"] = "The wishlist of your characters: the items you want, and for which spec (BiS, Up, Off Spec…). The officers use it to distribute the loot. Obtained items move to the archives at the next phase.",
    ["loots:bis"] = "The best in slot list of each spec: stat weights, the best item of each slot and the talents. Click a slot to choose another item.",
    ["loots:role"] = "Compare the loot received by the players of a role, lockout by lockout, to keep the distribution fair.",
    ["loots:all"] = "Every item attributed during the raids (/tlc in game), with the player and the roll. The officers can fix an attribution or add one by hand with +.",
    ["craft"] = "All the recipes of the game and who can craft them in the guild. The four searches add up: item, profession, reagent, player. Hover a craft to see its tooltip.",
}
local HELP_TAB = { calendar = "Calendar", comps = "Compos", assigns = "Assigns", logs = "Logs", members = "Members", loots = "Loots", craft = "Craft" }
local HELP_SUB = { boss = "Tables", wish = "Wishlist", bis = "Bislist", role = "Compare", all = "History" }
local HELP_OR = { 1, 0.64, 0.12 }
function ns:HelpKey()
    local p = self.db.ui.page
    if p == "loots" then return "loots:" .. (ns.lootTab or "all") end
    return p
end
function ns:ShowHelp(show)
    local w = self.helpWin
    if not show then if w then w:Hide() end return end
    if not w then
        w = CreateFrame("Frame", nil, self.frame)
        w:SetFrameStrata("DIALOG")
        w:SetWidth(380)
        w:SetPoint("TOPRIGHT", self.sub, "BOTTOMRIGHT", -6, -6)
        w:EnableMouse(true)
        ns.Fill(w, C.bg, 0.97)
        ns.Border(w, HELP_OR)
        -- grand « ? » en fond, en bas à droite
        w.mark = w:CreateTexture(nil, "BORDER")
        w.mark:SetTexture("Interface\\AddOns\\GuildTool\\media\\help")
        -- (taille suivant la hauteur de la bulle, toujours dedans : SetHelpMark)
        w.mark:SetPoint("BOTTOMRIGHT", -6, 6)
        w:SetClipsChildren(true)
        w.mark:SetAlpha(0.18)
        w.title = ns.Text(w, 13, 700, { 1, 0.76, 0.29 })
        w.title:SetPoint("TOPLEFT", 12, -10)
        local close = ns.IconButton(w, "×", 22)
        close:SetPoint("TOPRIGHT", -4, -4)
        close:SetScript("OnClick", function() w:Hide() end)
        w.line = ns.Tex(w, HELP_OR, "ARTWORK", 0.35)
        w.line:SetHeight(1)
        w.line:SetPoint("TOPLEFT", 1, -32) w.line:SetPoint("TOPRIGHT", -1, -32)
        w.body = ns.Text(w, 12, 400, { 0.84, 0.85, 0.87 })
        w.body:SetPoint("TOPLEFT", 12, -42)
        w.body:SetWidth(356)
        -- texte sur plusieurs lignes (la bulle grandit vers le bas)
        w.body:SetWordWrap(true)
        if w.body.SetNonSpaceWrap then w.body:SetNonSpaceWrap(true) end
        if w.body.SetMaxLines then w.body:SetMaxLines(0) end
        w.body:SetJustifyH("LEFT")
        w.body:SetJustifyV("TOP")
        if w.body.SetSpacing then w.body:SetSpacing(3) end
        w:EnableKeyboard(true)
        w:SetScript("OnKeyDown", function(f, key)
            if InCombatLockdown() then return end
            if key == "ESCAPE" then f:SetPropagateKeyboardInput(false) f:Hide() else f:SetPropagateKeyboardInput(true) end
        end)
        self.helpWin = w
    end
    local k = self:HelpKey()
    local p, sub = k:match("^(%a+):?(%a*)$")
    w.key = k
    ns.SetFont(w.title, 13, 700)
    w.title:SetText(ns.L(HELP_TAB[p] or p or "") .. ((sub and sub ~= "") and (" · " .. ns.L(HELP_SUB[sub] or sub)) or ""))
    ns.SetFont(w.body, 12, 400)
    local own = (self.db.helpTexts or {})[k]
    w.body:SetText(own or ns.L(ns.HELP_DEFAULT[k] or "No help for this page yet."))
    -- hauteur d'après le texte (remesurée une image plus tard : police pas toujours prête)
    local function fit()
        local h = math.max(90, 56 + math.ceil(w.body:GetStringHeight()))
        w:SetHeight(h)
        local m = math.min(110, h - 44)
        w.mark:SetSize(m, m)
    end
    fit()
    C_Timer.After(0, fit)
    w:Show()
    self.db.ui.helpSeen = self.db.ui.helpSeen or {}
    self.db.ui.helpSeen[k] = true
end
-- page changée : aide de la nouvelle page si la bulle est ouverte, ou première visite
function ns:SyncHelp()
    if not (self.frame and self.frame:IsShown() and self.sub) then return end
    local k, w = self:HelpKey(), self.helpWin
    if w and w:IsShown() then
        if w.key ~= k then self:ShowHelp(true) end
    elseif not (self.db.ui.helpSeen or {})[k] then
        self:ShowHelp(true)
    end
end
