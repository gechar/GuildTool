-- GuildTool : Raid Comps, tableau des inscrits de chaque rangée (lignes) et barre du bas (tri glissable, Autofill)
local _, ns = ...
local C = ns.C

local ROW_H, HEAD_H = 22, 24
local STATUS = {
    tentative = { "Tentative", { 0.91, 0.76, 0.38 } },
    late = { "Late", { 0.58, 0.72, 1 } },
    bench = { "Bench", { 0.72, 0.72, 0.72 } },
}

---------------------------------------------------------------------------
-- Tri (partagé avec Members)
---------------------------------------------------------------------------
local function indexOf(t, v)
    for i, x in ipairs(t) do if x == v then return i end end
    return 99
end

local CMP = {
    spec = function(a, b) return indexOf(ns.ROLE_ORDER, a.role), indexOf(ns.ROLE_ORDER, b.role) end,
    class = function(a, b) return indexOf(ns.CLASS_ORDER, a.class), indexOf(ns.CLASS_ORDER, b.class) end,
    player = function(a, b) return a.tag or "~", b.tag or "~" end,
    alpha = function(a, b) return strlower(a.display), strlower(b.display) end,
    -- niveau : du plus haut au plus bas
    level = function(a, b) return -(a.level or 0), -(b.level or 0) end,
    -- Loots (vue Role) : raids faits, loots reçus, du plus au moins
    raids = function(a, b) return -(a.raids or 0), -(b.raids or 0) end,
    loots = function(a, b) return -(a.loots or 0), -(b.loots or 0) end,
    -- nom Discord (A-Z), sans nom à la fin
    discord = function(a, b) return a.discord and strlower(a.discord) or "~~", b.discord and strlower(b.discord) or "~~" end,
}

ns.SORT_HEAD = {
    spec = function(u) return ns.L(u.role or "Unknown spec") end,
    class = function(u) return ns.L(ns.CLASS_NAME[u.class or ""] or "Unknown") end,
    player = function(u) return u.tag and ("@" .. u.tag) or ns.L("No Discord tag") end,
    alpha = function(u) return strupper(u.display:sub(1, 1)) end,
    level = function(u) return ns.L("Level") .. " " .. (u.level or "?") end,
    discord = function(u) return u.discord or ns.L("No Discord name") end,
}

-- over : comparateurs propres à une liste (Members : Spec = classe puis spé, Attendance)
function ns.SortUnits(list, order, over)
    table.sort(list, function(a, b)
        for _, k in ipairs(order) do
            local cmp = (over and over[k]) or CMP[k]
            if cmp then
                local x, y = cmp(a, b)
                if x ~= y then return x < y end
            end
        end
        return a.name < b.name
    end)
end

---------------------------------------------------------------------------
-- Menus clic droit
---------------------------------------------------------------------------
-- Inscrit : lier l'inscription Raid-Helper au tag Discord d'un perso de la guilde
function ns:LinkMenu(anchor, u)
    if not u.uid then return end
    local list = {}
    for name, r in pairs(self.db.roster) do
        if r.tag then list[#list + 1] = { name = name, r = r, same = r.c == u.class } end
    end
    table.sort(list, function(a, b)
        if a.same ~= b.same then return a.same end
        return a.name < b.name
    end)
    local items = {}
    for i = 1, math.min(#list, 20) do
        local e = list[i]
        items[#items + 1] = {
            text = ("%s  @%s  (%d)"):format(e.name, e.r.tag, e.r.l or 0), color = ns.ClassColor(e.r.c), checked = u.tag == e.r.tag,
            func = function() ns:Link(u.uid, e.r.tag) end,
        }
    end
    if #items == 0 then
        UIErrorsFrame:AddMessage(ns.L("Nobody in the guild has a known Discord account yet."), 1, 0.42, 0.42)
        return
    end
    items[#items + 1] = { text = "Remove manual link", color = C.mute, func = function() ns:Link(u.uid, nil) end }
    self:OpenMenu(anchor, items, 240)
end

-- Clic droit : lien pour un inscrit, spé pour un perso non inscrit
function ns:SpecMenu(anchor, u)
    if u.signed then return self:LinkMenu(anchor, u) end
    if not ns.SPECS[u.class or ""] then return end
    local items = {}
    for _, s in ipairs(ns.SPECS[u.class]) do
        items[#items + 1] = { text = s[1] .. "  (" .. s[2] .. ")", checked = u.spec == s[1], func = function() ns:SetSpec(u.name, s[1]) end }
    end
    items[#items + 1] = { text = "Clear spec", color = C.mute, func = function() ns:SetSpec(u.name, nil) end }
    self:OpenMenu(anchor, items, 170)
end

---------------------------------------------------------------------------
-- Lignes et en-têtes
---------------------------------------------------------------------------
local function rowClick(self, button)
    if ns:JustDragged() then return end
    local u = self.unit
    if button == "RightButton" then ns:SpecMenu(self, u) return end
    -- clic sur « locked » : aller à la compo où ce perso fait déjà ce raid
    if u.lock and self.right:IsMouseOver() then ns:GoToLock(u.lock) return end
    -- tableau d'une rangée : dans une compo de la rangée
    if self.rowComps then
        if not ns:AutoPlaceIn(u, self.rowComps) then
            UIErrorsFrame:AddMessage(ns.L("No free slot in the comps of this row."), 1, 0.42, 0.42)
            return
        end
        ns:Refresh()
        return
    end
    if not ns:AutoPlace(u) then
        local sel = ns:Selected()
        local msg = sel and "This comp is full or already has one of this player's characters."
            or (u.signed and "No comp with a free slot for an event this player signed up for." or "No free slot: add a comp with +.")
        UIErrorsFrame:AddMessage(msg, 1, 0.42, 0.42)
        return
    end
    ns:Refresh()
end

local function newRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    ns.Selection(r, 0)
    r.ci = ns.Tex(r, C.white, "ARTWORK")
    r.ci:SetSize(9, 9)
    r.ci:SetPoint("LEFT", 9, 0)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(15, 15)
    r.icon:SetPoint("LEFT", 6, 0)
    r.name = ns.Text(r, 12, 600)
    r.name:SetPoint("LEFT", 27, 0)
    r.right = ns.Text(r, 10, 600)
    r.right:SetPoint("RIGHT", -6, 0)
    r.right:SetJustifyH("RIGHT")
    r.tag = ns.Text(r, 10.5, 400, C.mute)
    r.tag:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
    r.tag:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
    -- colonne de rôle : trait de la couleur du rôle à gauche
    r.rbar = ns.Tex(r, C.white, "ARTWORK")
    r.rbar:SetPoint("TOPLEFT", 0, -1) r.rbar:SetPoint("BOTTOMLEFT", 0, 1) r.rbar:SetWidth(2)
    r.rbar:Hide()
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:RegisterForDrag("LeftButton")
    r:SetScript("OnClick", rowClick)
    r:SetScript("OnEnter", function(self)
        ns.ShowSelection(self, true)
        if self.unit.lock and self.right:IsMouseOver() then ns:LockTooltip(self, self.unit.lock) else ns:UnitTooltip(self, self.unit) end
    end)
    r:SetScript("OnLeave", function(self) ns.ShowSelection(self, false) GameTooltip:Hide() end)
    r:SetScript("OnDragStart", function(self) ns:BeginDrag(self.unit.name) end)
    r:SetScript("OnDragStop", function() ns:EndDrag() end)
    return r
end

local function newHeader(parent)
    local h = CreateFrame("Frame", nil, parent)
    h:SetHeight(HEAD_H)
    h.icon = h:CreateTexture(nil, "ARTWORK")
    h.icon:SetSize(18, 18)
    h.icon:SetPoint("BOTTOMLEFT", 4, 2)
    h.text = ns.Text(h, 10, 700, C.mute)
    h.count = ns.Text(h, 10, 400, C.mute)
    h.count:SetPoint("BOTTOMRIGHT", -6, 5)
    return h
end
ns.NewListHeader = newHeader

-- nameW : largeur du nom ; noTag : sans le tag Discord (colonnes de rôle, étroites)
local function fillRow(r, u, nameW, noTag)
    r.unit = u
    local c = ns.ClassColor(u.class)
    r.ci:SetColorTexture(c[1], c[2], c[3])
    local icon = ns:SpecIcon(u)
    r.icon:SetShown(icon ~= nil)
    r.ci:SetShown(icon == nil)
    if icon then r.icon:SetTexture(icon) end
    r.name:SetTextColor(c[1], c[2], c[3])
    -- le tag Discord suit le nom de famille s'il est affiché
    local last = ns.SetName(r.name, u.display, nameW or 150, true)
    r.tag:ClearAllPoints()
    r.tag:SetPoint("LEFT", last, "RIGHT", 6, 0)
    r.tag:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
    r.tag:SetText((u.tag and not noTag) and ("@" .. u.tag) or "")
    if u.lock then
        r.right:SetText(ns.L("locked"))
        r.right:SetTextColor(C.red[1], C.red[2], C.red[3])
    elseif u.already then
        r.right:SetText(u.alreadyShort)
        r.right:SetTextColor(C.red[1], C.red[2], C.red[3])
    elseif u.unlinked then
        r.right:SetText(ns.L("Unlinked"))
        r.right:SetTextColor(1, 0.6, 0.3)
    elseif STATUS[u.status or ""] then
        local s = STATUS[u.status]
        r.right:SetText(ns.L(s[1]))
        r.right:SetTextColor(s[2][1], s[2][2], s[2][3])
    elseif not u.signed and not u.spec then
        r.right:SetText(ns.L("no spec"))
        r.right:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
    else
        r.right:SetText("")
    end
    u.hint = u.signed and "Click: place in the selected comp, or the first comp of an event this player signed up for. Drag: place manually. Right-click: link to a guild member."
        or "Click: place in the selected comp, or the first comp with room. Drag: place manually. Right-click: set spec."
end

ns.ListNewRow, ns.ListFillRow = newRow, fillRow

---------------------------------------------------------------------------
-- Barre du bas de Raid Comps (= appli) : priorité de tri (critères glissables) à gauche, Autofill Buffs / Autofill /
-- Scan / Clear à droite. self.side = cette barre (fond réglé par Frames opac/blur)
---------------------------------------------------------------------------
ns.COMPS_BAR_H = 44
function ns:CreateSide(page)
    local side = CreateFrame("Frame", nil, page)
    side:SetPoint("BOTTOMLEFT")
    side:SetPoint("BOTTOMRIGHT")
    side:SetHeight(ns.COMPS_BAR_H)
    ns.Fill(side, C.side)
    local l = ns.Tex(side, C.border, "ARTWORK")
    l:SetPoint("TOPLEFT") l:SetPoint("TOPRIGHT") l:SetHeight(1)
    self.side = side

    local sl = ns.Text(side, 9.5, 600, C.mute)
    sl:SetPoint("LEFT", 11, 0)
    sl:SetText(strupper(ns.L("Sort priority · drag to reorder")))
    self.chipBar = ns.ChipBar(side, function() return ns.db.ui.order end, function() ns:Refresh() end)
    self.chipBar:SetPoint("LEFT", sl, "RIGHT", 10, 0)

    local L = ns.L
    local GAP_B, W_ALL = 6, 460
    local weights = { 13, 8, 10, 4 }
    local wsum = 0
    for _, v in ipairs(weights) do wsum = wsum + v end
    local function bw(i) return math.floor((W_ALL - 3 * GAP_B) * weights[i] / wsum) end
    local function tip(b, title, text)
        b:SetScript("OnEnter", function(self)
            ns.TipOwner(self)
            GameTooltip:SetText(title, 1, 1, 1)
            if text then GameTooltip:AddLine(text, 0.8, 0.8, 0.8, true) end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
    -- Clear : balai ; 1er clic = balai rouge (confirmer), 2e clic = vide
    local clear = ns.Button(side, "", bw(4), 26)
    clear:SetPoint("RIGHT", -10, 0)
    clear.icon = clear:CreateTexture(nil, "OVERLAY")
    clear.icon:SetSize(16, 16)
    clear.icon:SetPoint("CENTER")
    clear.icon:SetTexture("Interface\\AddOns\\GuildTool\\media\\broom")
    tip(clear, L("Clear"), L("Empty the selected comp, or every comp of the week"))
    clear:SetScript("OnClick", function(b)
        if b.armed then
            b.armed = nil
            b.icon:SetVertexColor(1, 1, 1)
            ns:ClearComps()
            ns:Refresh()
        else
            b.armed = true
            b.icon:SetVertexColor(C.red[1], C.red[2], C.red[3])
            C_Timer.After(3, function() b.armed = nil b.icon:SetVertexColor(1, 1, 1) end)
        end
    end)
    local scan = ns.Button(side, L("Scan guild"), bw(3), 26)
    scan:SetPoint("RIGHT", clear, "LEFT", -GAP_B, 0)
    scan:SetScript("OnClick", function() ns:RequestRoster() end)
    local fill = ns.Button(side, L("Autofill"), bw(2), 26, true)
    fill:SetPoint("RIGHT", scan, "LEFT", -GAP_B, 0)
    tip(fill, L("Autofill"), L("Complete the selected comp (or every comp of the week linked to an event) with its sign-ups: raid buffs first, then classes and uncertain presences balanced (players already placed stay)"))
    fill:SetScript("OnClick", function() ns:Autofill(false) ns:Refresh() end)
    local buffs = ns.Button(side, L("Autofill Buffs"), bw(1), 26)
    buffs:SetPoint("RIGHT", fill, "LEFT", -GAP_B, 0)
    tip(buffs, L("Autofill Buffs"), L("Add only the sign-ups that bring missing raid buffs / debuffs to each comp that can be filled at 80% (players already placed stay)"))
    buffs:SetScript("OnClick", function() ns:Autofill(true) ns:Refresh() end)
end

-- (le tableau des inscrits est rempli avec les compos : RefreshComps) ; ici la barre de tri
function ns:RefreshList()
    if self.chipBar then self.chipBar:Layout() end
end

---------------------------------------------------------------------------
-- Tableau des inscrits d'une rangée (= appli) : Tank | Heal | Melee | Ranged (inscrits aux events de la rangée) |
-- Reserve (inscrits sans spé, puis le reste de la guilde, en-têtes du critère de tri) ; chaque colonne défile seule.
-- Perso placé dans une compo de la rangée : retiré ; placé dans une autre rangée du même raid : « locked »
---------------------------------------------------------------------------
local LIST_COLS = { { "Tank", "Tank" }, { "Healer", "Heal" }, { "Melee", "Melee" }, { "Ranged", "Ranged" } }
local ROLE_COLOR = { Tank = { 0.31, 0.56, 0.97 }, Healer = { 0.27, 0.83, 0.51 }, Melee = { 1, 0.35, 0.35 }, Ranged = { 0.70, 0.49, 0.95 } }
ns.ROLE_COLOR = ROLE_COLOR
function ns:NewRowList(parent)
    local f = CreateFrame("Frame", nil, parent)
    ns.Fill(f, C.side)
    ns.Border(f, C.border)
    f.cols = {}
    for i = 1, 5 do
        local c = CreateFrame("Frame", nil, f)
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(18, 18)
        c.icon:SetPoint("TOPLEFT", 8, -6)
        c.head = ns.Text(c, 12.5, 700)
        c.count = ns.Text(c, 10.5, 500, C.mute)
        c.count:SetPoint("TOPRIGHT", -8, -9)
        if i < 5 then
            local sep = ns.Tex(c, C.border, "ARTWORK")
            sep:SetPoint("TOPRIGHT") sep:SetPoint("BOTTOMRIGHT") sep:SetWidth(1)
        end
        local hl = ns.Tex(c, C.border, "ARTWORK")
        hl:SetPoint("TOPLEFT", 0, -29) hl:SetPoint("TOPRIGHT", 0, -29) hl:SetHeight(1)
        local sf = ns.ScrollArea(c)
        sf:SetPoint("TOPLEFT", 4, -32)
        sf:SetPoint("BOTTOMRIGHT", -3, 4)
        -- colonne qui ne défile pas : la molette fait défiler les compos
        sf:SetScript("OnMouseWheel", function(self, d)
            if IsControlKeyDown() and ns.WheelScaleFrom(self, d) then return end
            if self:GetVerticalScrollRange() <= 0 then
                local a = ns.compArea
                if a then a:ScrollTo(a:GetVerticalScroll() - d * 60) end
                return
            end
            self:ScrollTo(self:GetVerticalScroll() - d * 60)
        end)
        c.sf, c.rows, c.heads = sf, {}, {}
        f.cols[i] = c
    end
    return f
end
-- remplit le tableau de la rangée row (w x h) ; units = GetUnits()
function ns:FillRowList(f, row, w, h, units)
    f:SetSize(w, h)
    local unitW, x = w / 5.25, 0
    local order = self.db.ui.order
    local flat = {}
    for _, k in ipairs(order) do if k ~= "spec" then flat[#flat + 1] = k end end
    local evs, inRow = {}, {}
    for _, c in ipairs(row.comps) do if c.event then evs[c.event] = true end end
    local function placed(n)
        for _, c in ipairs(row.comps) do if self:FindInComp(c, n) then return true end end
    end
    local function mark(u)
        local v = {}
        for k2, x2 in pairs(u) do v[k2] = x2 end
        v.lock = self:LockOutside(u.name, row.raid, row.comps)
        local a
        if u.tag then
            for _, c in ipairs(row.comps) do
                local n = self:RerollIn(c, u.tag, u.name)
                if n then a = { comp = c, name = n } break end
            end
        end
        if a then
            local label = self:CompLabel(a.comp)
            v.already = ns.L("Already in {0} with {1}", label, self:UnitFor(a.name).display)
            v.alreadyShort = ns.L("already in {0}", label)
        else
            v.already, v.alreadyShort = nil, nil
        end
        return v
    end
    local signed, reserve = {}, {}
    for _, u in ipairs(units.signed) do
        local hit = false
        for e in pairs(u.events or {}) do if evs[e] then hit = true break end end
        if hit and not placed(u.name) then
            local v = mark(u)
            signed[#signed + 1] = v
            local isRole = false
            for _, rc in ipairs(LIST_COLS) do if rc[1] == v.role then isRole = true end end
            if not isRole then reserve[#reserve + 1] = v end
        end
    end
    for _, u in ipairs(units.rest) do if not placed(u.name) then reserve[#reserve + 1] = mark(u) end end
    for i, c in ipairs(f.cols) do
        local cw = (i == 5) and (w - x) or math.floor(unitW)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", x, 0)
        c:SetSize(cw, h)
        x = x + cw
        local child = c.sf.child
        child:SetWidth(cw - 10)
        local list, role
        if i < 5 then
            role = LIST_COLS[i][1]
            list = {}
            for _, v in ipairs(signed) do if v.role == role then list[#list + 1] = v end end
            ns.SortUnits(list, flat)
            c.icon:SetTexture(ns.ROLE_ICON[role])
            c.icon:Show()
            c.head:ClearAllPoints()
            c.head:SetPoint("LEFT", c.icon, "RIGHT", 6, 0)
            c.head:SetText(strupper(ns.L(LIST_COLS[i][2])))
            local rc = ROLE_COLOR[role]
            c.head:SetTextColor(rc[1], rc[2], rc[3])
        else
            list = reserve
            ns.SortUnits(list, order)
            c.icon:Hide()
            c.head:ClearAllPoints()
            c.head:SetPoint("TOPLEFT", 8, -9)
            c.head:SetText(strupper(ns.L("Reserve")))
            c.head:SetTextColor(C.white[1], C.white[2], C.white[3])
        end
        c.count:SetText(#list)
        -- lignes (réserve : en-têtes du critère de tri principal)
        local y, ri, hi, last = 0, 0, 0, nil
        local primary = order[1]
        local nameW = (i < 5) and math.max(40, cw - 10 - 27 - 50) or 130
        for _, u in ipairs(list) do
            if i == 5 then
                local hd = ns.SORT_HEAD[primary](u)
                if hd ~= last then
                    hi = hi + 1
                    local hh = c.heads[hi] or ns.NewListHeader(child)
                    c.heads[hi] = hh
                    hh:ClearAllPoints()
                    hh:SetPoint("TOPLEFT", 0, -y) hh:SetPoint("TOPRIGHT", 0, -y)
                    local icon = primary == "spec" and ns.ROLE_ICON[u.role or ""]
                    hh.icon:SetShown(icon and true or false)
                    if icon then hh.icon:SetTexture(icon) end
                    hh.text:ClearAllPoints()
                    hh.text:SetPoint("BOTTOMLEFT", icon and 26 or 6, 5)
                    hh.text:SetText(primary == "player" and hd or strupper(hd))
                    local n = 0
                    for _, x2 in ipairs(list) do if ns.SORT_HEAD[primary](x2) == hd then n = n + 1 end end
                    hh.count:SetText(n)
                    hh:Show()
                    y = y + 24
                    last = hd
                end
            end
            ri = ri + 1
            local r = c.rows[ri] or ns.ListNewRow(child)
            c.rows[ri] = r
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -y) r:SetPoint("TOPRIGHT", 0, -y)
            r.rowComps = row.comps
            ns.ListFillRow(r, u, nameW, i < 5)
            if i < 5 then
                local rc = ROLE_COLOR[role]
                r.rbar:SetColorTexture(rc[1], rc[2], rc[3])
                r.rbar:Show()
            else
                r.rbar:Hide()
            end
            r:Show()
            y = y + 23
        end
        for k = ri + 1, #c.rows do c.rows[k]:Hide() end
        for k = hi + 1, #c.heads do c.heads[k]:Hide() end
        child:SetHeight(math.max(y + 6, 1))
        c.sf:UpdateThumb()
    end
    self:DressFrame(f, f.bg, C.side, 1)
    f:Show()
end
