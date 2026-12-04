-- GuildTool : onglet Craft (comme celui de l'appli, web/craft.js) : toutes les recettes (export de ProfDB, CraftData.lua),
-- rangées par métier puis catégorie, avec les 5 barres de recherche de l'appli :
--   Player : recettes connues des persos d'un joueur (pseudo Discord) · Search craft : texte dans le nom ·
--   Profession / Craft type : listes de propositions · Tooltip contains : tous les mots dans l'infobulle du jeu.
-- Qui connaît une recette : liste écrite par l'exe (Import : craftKnow, n° de sort -> persos) + mes relevés en jeu.
-- Cooking : catégories du jeu (relevées par l'addon à l'ouverture du métier, partagées par l'exe : recipeCats).
-- Liste « virtuelle » : seules les lignes visibles ont un cadre (plus de 2000 recettes).
local _, ns = ...
local C = ns.C
local L = function(...) return ns.L(...) end

local GetItemInfo = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo)
local GetItemIcon = _G.GetItemIcon or (C_Item and C_Item.GetItemIconByID)
local function spellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    return GetSpellTexture and GetSpellTexture(id)
end

local CR = { name = "", prof = "", cat = "", tip = "", player = "" }   -- barres de recherche
local K = {}          -- état : replis, recettes ouvertes, lignes, infobulles lues
ns.craftK = K       -- (tests : tools/wowsim/test_craft.lua)
local ROW_H, PROF_H, DET_H, BOX_W = 24, 36, 20, 112
local GOLD = { 0.96, 0.80, 0.52 }
local PROF_EN = { Alchimie = "Alchemy", Forge = "Blacksmithing", Enchantement = "Enchanting", ["Ingénierie"] = "Engineering",
    ["Travail du cuir"] = "Leatherworking", Couture = "Tailoring", Cuisine = "Cooking", Secourisme = "First Aid", Minage = "Mining",
    Herboristerie = "Herbalism", ["Dépeçage"] = "Skinning", ["Pêche"] = "Fishing" }

local function has(text, q) return q == "" or (tostring(text or "")):lower():find(q:lower(), 1, true) ~= nil end
local function asList(v) if type(v) == "table" then return v elseif v ~= nil then return { v } end return {} end
local function searching() return CR.name ~= "" or CR.prof ~= "" or CR.cat ~= "" or CR.tip ~= "" or CR.player ~= "" end

---------------------------------------------------------------------------
-- Données
---------------------------------------------------------------------------
-- Cooking : catégories du jeu à la place de celles de ProfDB (ordre de la fenêtre du métier) ; recettes que le jeu n'a
-- pas classées : leur catégorie ProfDB, à la suite
local catsMemo = {}
local function profCats(p)
    local rc = (ns.db.recipeCats or {})[p.n]
    if p.n ~= "Cooking" or type(rc) ~= "table" or type(rc.r) ~= "table" or not next(rc.r) then return p.cats end
    local m = catsMemo[p.n]
    if m and m.rc == rc then return m.cats end
    -- un seul niveau de tête commun à toutes les recettes (le métier lui-même) : niveau suivant
    local heads, nh = {}, 0
    for _, v in pairs(rc.r) do
        local h = asList(v)[1]
        if h and not heads[h] then heads[h] = true nh = nh + 1 end
    end
    local lvl = nh == 1 and 2 or 1
    local by, order, rest = {}, {}, {}
    for _, c in ipairs(p.cats) do
        for _, r in ipairs(c.r) do
            local path = asList(rc.r[r[4]] or rc.r[tostring(r[4])])
            local name = #path > 0 and (path[lvl] or path[#path]) or nil
            if name then
                if not by[name] then by[name] = {} order[#order + 1] = name end
                table.insert(by[name], r)
            else
                rest[#rest + 1] = { c.n, r }
            end
        end
    end
    local o = rc.o or {}
    table.sort(order, function(a, b)
        local x, y = o[a] or 9999, o[b] or 9999
        if x ~= y then return x < y end
        return a < b
    end)
    local cats = {}
    for _, n in ipairs(order) do
        local rows = by[n]
        table.sort(rows, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
        cats[#cats + 1] = { n = n, r = rows }
    end
    for _, x in ipairs(rest) do
        local c
        for _, y in ipairs(cats) do if y.n == x[1] and y.pdb then c = y break end end
        if not c then c = { n = x[1], r = {}, pdb = true } cats[#cats + 1] = c end
        table.insert(c.r, x[2])
    end
    catsMemo[p.n] = { rc = rc, cats = cats }
    return cats
end

-- qui connaît une recette : liste de l'exe (n° de sort) + relevés des persos dans ma base (n° de sort, objet, nom)
local function buildKnow()
    local idx = {}
    local function add(k, n) idx[k] = idx[k] or {} idx[k][n] = true end
    for name, c in pairs(ns.db.chars or {}) do
        for _, list in pairs(type(c) == "table" and c.recipes or {}) do
            for _, x in pairs(type(list) == "table" and list or {}) do
                if type(x) == "table" then
                    if x.s then add("s" .. x.s, name) end
                    if x.id then add("i" .. x.id, name) end
                    if x.n then add("n" .. tostring(x.n):lower(), name) end
                end
            end
        end
    end
    K.know = idx
end
local function knowersOf(r)
    local set = {}
    for _, n in ipairs((ns.db.craftKnow or {})[tostring(r[4])] or {}) do set[n] = true end
    for _, k in ipairs({ "s" .. r[4], r[5] > 0 and ("i" .. r[5]) or "", "n" .. r[2]:lower() }) do
        for n in pairs(K.know[k] or {}) do set[n] = true end
    end
    local out = {}
    for n in pairs(set) do out[#out + 1] = n end
    table.sort(out)
    return out
end

-- pseudo Discord d'un perso (nom sur le serveur s'il est connu)
local function discordOf(name)
    local tag = ns:TagOf(name)
    local e = tag and ns:DirEntry(tag)
    return (e and e.n) or tag or ""
end

-- Player : persos dont le pseudo Discord (ou son nom sur le serveur) correspond (exact d'abord, sinon contient)
local function playerScope()
    if CR.player == "" then return nil end
    local q = CR.player:lower()
    local all = {}
    for n in pairs(ns.db.roster or {}) do all[n] = true end
    for n in pairs(ns.db.chars or {}) do all[n] = true end
    local exact, part = {}, {}
    for n in pairs(all) do
        local tag = ns:TagOf(n)
        if tag then
            local d = discordOf(n):lower()
            if tag == q or d == q then exact[#exact + 1] = n
            elseif tag:find(q, 1, true) or d:find(q, 1, true) then part[#part + 1] = n end
        end
    end
    -- aussi par nom de perso (joueur sans pseudo Discord connu) : ce perso, et tous ceux de son joueur s'il en a un
    if #exact == 0 then
        local tags = {}
        for n in pairs(all) do
            if n:lower():find(q, 1, true) then
                part[#part + 1] = n
                local t = ns:TagOf(n)
                if t then tags[t] = true end
            end
        end
        for n in pairs(all) do
            local t = ns:TagOf(n)
            if t and tags[t] then part[#part + 1] = n end
        end
    end
    local s = { names = {}, profs = {}, withRecipes = {} }
    for _, n in ipairs(#exact > 0 and exact or part) do
        s.names[n] = true
        local c = (ns.db.chars or {})[n] or {}
        for _, p in pairs(type(c.profs) == "table" and c.profs or {}) do
            if type(p) == "table" and p.n then s.profs[(PROF_EN[p.n] or p.n):lower()] = true end
        end
        for p in pairs(type(c.recipes) == "table" and c.recipes or {}) do
            local en = (PROF_EN[p] or p):lower()
            s.profs[en], s.withRecipes[en] = true, true
        end
    end
    return s
end

---------------------------------------------------------------------------
-- Infobulles (barre « Tooltip contains ») : lues dans une infobulle cachée, quelques-unes par image
---------------------------------------------------------------------------
local scanTip
local function tipKey(r) return r[5] > 0 and ("i" .. r[5]) or ("s" .. r[4]) end
local function readTip(r)
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "GuildToolCraftTip", UIParent, "GameTooltipTemplate")
    end
    scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    scanTip:ClearLines()
    local ok = pcall(scanTip.SetHyperlink, scanTip, r[5] > 0 and ("item:" .. r[5]) or ("spell:" .. r[4]))
    if not ok then return r[2]:lower() end
    local parts = {}
    for i = 1, scanTip:NumLines() or 0 do
        local fs = _G["GuildToolCraftTipTextLeft" .. i]
        local t = fs and fs:GetText()
        if t then parts[#parts + 1] = t end
    end
    scanTip:Hide()
    -- objet pas encore chargé par le jeu : relu plus tard
    if #parts <= 1 then return nil end
    return (table.concat(parts, " ") .. " " .. r[2]):lower()
end

---------------------------------------------------------------------------
-- Lignes de la liste (calculées à chaque changement, puis seules les visibles sont dessinées)
---------------------------------------------------------------------------
local function rowMatches(p, c, r, scope)
    if CR.name ~= "" and not has(r[2], CR.name) then return false end
    if CR.prof ~= "" and not has(p.n, CR.prof) then return false end
    if CR.cat ~= "" and not has(c.n, CR.cat) and not has(c.g, CR.cat) then return false end
    if scope then
        if not scope.profs[p.n:lower()] then return false end
        local any = false
        for _, n in ipairs(knowersOf(r)) do if scope.names[n] then any = true break end end
        if not any then return false end
    end
    return true
end

function ns:CraftBuild()
    if not ns.CRAFTS then return end
    buildKnow()
    local scope = playerScope()
    -- Player : métiers dont au moins une recette est connue d'un de ses persos (relevée en jeu)
    if scope then
        for _, p in ipairs(ns.CRAFTS.profs) do
            for _, c in ipairs(p.cats) do
                for _, r in ipairs(c.r) do
                    for _, n in ipairs((ns.db.craftKnow or {})[tostring(r[4])] or {}) do
                        if scope.names[n] then
                            scope.profs[p.n:lower()], scope.withRecipes[p.n:lower()] = true, true
                        end
                    end
                end
            end
        end
    end
    local words = {}
    for w in CR.tip:lower():gmatch("%S+") do words[#words + 1] = w end
    K.tipQueue = {}
    local lines, count, collapsed, open = {}, 0, K.collapsed, K.open
    local function add(l) lines[#lines + 1] = l end
    for _, p in ipairs(ns.CRAFTS.profs) do
        local cats = {}
        for _, c in ipairs(profCats(p)) do
            local shown = {}
            for _, r in ipairs(c.r) do
                if rowMatches(p, c, r, scope) then
                    if #words > 0 then
                        local key = tipKey(r)
                        local t = K.tips[key]
                        if t == nil then
                            K.tipQueue[#K.tipQueue + 1] = r
                        elseif t then
                            local all = true
                            for _, w in ipairs(words) do if not t:find(w, 1, true) then all = false break end end
                            if all then shown[#shown + 1] = r end
                        end
                    else
                        shown[#shown + 1] = r
                    end
                end
            end
            if #shown > 0 then cats[#cats + 1] = { c = c, shown = shown } end
        end
        local pc = 0
        for _, x in ipairs(cats) do pc = pc + #x.shown end
        if pc > 0 then
            count = count + pc
            local pk = "p:" .. p.n
            add({ kind = "prof", p = p, n = pc, key = pk, h = PROF_H })
            if not collapsed[pk] then
                -- une catégorie : bouton dans la marge (1re ligne), trait le long de ses lignes ; repliée = une ligne
                local function block(key, name, list, depth, grpKey)
                    local x0 = 34 + depth * (BOX_W + 8)
                    if collapsed[key] then
                        add({ kind = "shut", key = key, name = name, n = #list, depth = depth, x0 = x0, grp = grpKey, h = ROW_H })
                        return
                    end
                    for i, r in ipairs(list) do
                        local rk = p.n .. "|" .. r[4] .. "|" .. r[2]
                        add({ kind = "row", p = p, r = r, rk = rk, depth = depth, x0 = x0, h = ROW_H,
                              box = i == 1 and { key = key, name = name, n = #list, grp = grpKey } or nil, cont = i > 1 })
                        if open[rk] then
                            local kn, mats = knowersOf(r), r[6] or {}
                            local nl = math.max(#mats / 2, #kn, 1)
                            for j = 1, nl do
                                add({ kind = "det", r = r, mat = mats[j * 2 - 1] and { mats[j * 2 - 1], mats[j * 2] } or nil,
                                      who = kn[j], none = #mats == 0 and #kn == 0, depth = depth, x0 = x0, h = DET_H, cont = true })
                            end
                        end
                    end
                end
                local i = 1
                while i <= #cats do
                    local x = cats[i]
                    if not x.c.g then
                        block("c:" .. p.n .. ":" .. x.c.n, x.c.n, x.shown, 0)
                        i = i + 1
                    else
                        -- catégories d'un même groupe (à la suite) réunies sous un bloc parent
                        local g, subs, n = x.c.g, {}, 0
                        while i <= #cats and cats[i].c.g == g do subs[#subs + 1] = cats[i] n = n + #cats[i].shown i = i + 1 end
                        local gk = "c:" .. p.n .. ":" .. g
                        if collapsed[gk] then
                            add({ kind = "shut", key = gk, name = g, n = n, depth = 0, x0 = 34, grp = p.n .. "|" .. g, h = ROW_H })
                        else
                            local first = #lines + 1
                            for _, s in ipairs(subs) do block("c:" .. p.n .. ":" .. g .. ":" .. s.c.n, s.c.n, s.shown, 1) end
                            -- bouton du groupe sur la 1re ligne, trait sur les suivantes
                            lines[first].gbox = { key = gk, name = g, n = n, grp = p.n .. "|" .. g }
                            for j = first + 1, #lines do lines[j].gcont = true end
                        end
                    end
                end
            end
        end
    end
    K.lines, K.count, K.scope = lines, count, scope
    -- positions
    local y = 0
    for _, l in ipairs(lines) do l.y = y y = y + l.h end
    K.total = y
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local function catBox(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(BOX_W, 18)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.bg = ns.Fill(b, { 0.25, 0.2, 0.12 }, 0.55)
    ns.Border(b, GOLD, 0.35)
    b.label = ns.Text(b, 10.5, 700, GOLD)
    b.label:SetPoint("LEFT", 6, 0)
    b.label:SetPoint("RIGHT", -6, 0)
    b.label:SetWordWrap(false)
    b:SetScript("OnClick", function(self, btn) ns:CraftToggleBox(self.info, btn) end)
    b:SetScript("OnEnter", function(self)
        ns.SetBorderColor(self, C.hl)
        ns.TipOwner(self)
        GameTooltip:SetText(self.info.name .. " · " .. self.info.n, 1, 1, 1)
        if self.info.grp then GameTooltip:AddLine(L("Right-click: expand / collapse all its sub-categories"), 0.8, 0.8, 0.8, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) ns.SetBorderColor(self, self.shut and C.border or GOLD, self.shut and 1 or 0.35) GameTooltip:Hide() end)
    function b:SetShut(shut)
        self.shut = shut
        local c = shut and C.mute or GOLD
        self.label:SetTextColor(c[1], c[2], c[3])
        ns.SetBorderColor(self, shut and C.border or GOLD, shut and 1 or 0.35)
        self.bg:SetColorTexture(shut and C.input[1] or 0.25, shut and C.input[2] or 0.2, shut and C.input[3] or 0.12, shut and 0.6 or 0.55)
    end
    -- trait vertical le long des lignes d'une catégorie ouverte
    return b
end

local function newRow(parent)
    local r = CreateFrame("Button", nil, parent)
    r:SetHeight(ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.hl = ns.Tex(r, C.white, "BACKGROUND", 1)
    r.hl:SetAllPoints()
    r.hl:SetAlpha(0)
    -- barre du métier : textures de la ligne (sous son icône et son nom), fond + bordure 1 px
    r.bar = { bg = r:CreateTexture(nil, "BACKGROUND", nil, 1) }
    r.bar.bg:SetPoint("TOPLEFT", 0, -5)
    r.bar.bg:SetPoint("BOTTOMRIGHT", 0, 1)
    for i, pt in ipairs({ { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, 1 }, { "TOPLEFT", "BOTTOMLEFT", 1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 } }) do
        local t = ns.Tex(r, C.border, "BORDER")
        t:SetPoint(pt[1], r.bar.bg, pt[1]) t:SetPoint(pt[2], r.bar.bg, pt[2])
        if pt[3] > 0 then t:SetWidth(1) else t:SetHeight(1) end
        r.bar[i] = t
    end
    r.bar.edges = { r.bar[1], r.bar[2], r.bar[3], r.bar[4] }   -- ns.SetBorderColor (survol)
    function r.bar:SetShown(on) for _, t in pairs(self) do if type(t) == "table" and t.SetShown then t:SetShown(on) end end end
    function r.bar:Hide() self:SetShown(false) end
    function r.bar:Show() self:SetShown(true) end
    r.bar:Hide()
    r.barHov = r:CreateTexture(nil, "BACKGROUND", nil, 2)
    r.barHov:SetPoint("TOPLEFT", r.bar.bg, "TOPLEFT")
    r.barHov:SetPoint("BOTTOMRIGHT", r.bar.bg, "BOTTOMRIGHT")
    r.barHov:Hide()
    r.box, r.gbox = catBox(r), catBox(r)
    r.line, r.gline = ns.Tex(r, GOLD, "ARTWORK", 0.3), ns.Tex(r, GOLD, "ARTWORK", 0.3)
    r.line:SetWidth(1) r.gline:SetWidth(1)
    r.tri = ns.Triangle(r, "down", 10)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(18, 18)
    r.name = ns.Text(r, 12, 600)
    r.name:SetWordWrap(false)
    r.cnt = ns.Text(r, 11, 700, C.white)
    r.lvl = ns.Text(r, 11, 500, C.mute)
    r.mIcon = r:CreateTexture(nil, "ARTWORK")
    r.mIcon:SetSize(14, 14)
    r.mText = ns.Text(r, 11, 500)
    r.mText:SetWordWrap(false)
    r.who = ns.Text(r, 11, 600)
    r.dc = ns.Text(r, 10.5, 500, C.mute)
    r:SetScript("OnClick", function(self, btn) ns:CraftClick(self, btn) end)
    r:SetScript("OnEnter", function(self)
        local l = self.l
        if not l then return end
        if l.kind == "row" or l.kind == "shut" then self.hl:SetAlpha(0.05) end
        if l.kind == "prof" then
            self.barHov:SetColorTexture(C.hl[1], C.hl[2], C.hl[3], 0.16)
            self.barHov:Show()
            ns.SetBorderColor(self.bar, C.hl)
        end
        local id = l.kind == "row" and l.r or (l.kind == "det" and l.mat and l.mat[1])
        if not id then return end
        ns.TipOwner(self)
        if l.kind == "det" then GameTooltip:SetHyperlink("item:" .. l.mat[1])
        elseif l.r[5] > 0 then GameTooltip:SetHyperlink("item:" .. l.r[5])
        else pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. l.r[4]) end
        GameTooltip:AddLine(L("Click: reagents and who knows it · Shift + click: link in chat"), 0.6, 0.62, 0.66, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self)
        self.hl:SetAlpha(0)
        self.barHov:Hide()
        ns.SetBorderColor(self.bar, C.border)
        GameTooltip:Hide()
    end)
    return r
end

local function search(parent, ph, key)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetHeight(26)
    e:SetAutoFocus(false)
    e:SetFontObject(ChatFontNormal)
    e:SetTextInsets(8, 24, 0, 0)
    ns.Fill(e, C.input)
    ns.Border(e, C.border)
    e.ph = ns.Text(e, 11.5, 400, C.mute)
    e.ph:SetPoint("LEFT", 9, 0)
    e.ph:SetText(L(ph))
    e.key = key
    e.x = ns.IconButton(e, "×", 18, L("Clear"))
    e.x:SetPoint("RIGHT", -4, 0)
    e.x:SetScript("OnClick", function() e:SetText("") ns:CraftSearch(e) e:SetFocus() end)
    e:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(s) s:ClearFocus() end)
    e:SetScript("OnEditFocusGained", function(s) ns.SetBorderColor(s, C.hl) ns:CraftSuggest(s) end)
    e:SetScript("OnEditFocusLost", function(s) ns.SetBorderColor(s, C.border) end)
    e:SetScript("OnTextChanged", function(s, user)
        s.ph:SetShown(s:GetText() == "")
        s.x:SetShown(s:GetText() ~= "")
        if user then ns:CraftSearch(s) ns:CraftSuggest(s) end
    end)
    e.x:Hide()
    return e
end

function ns:CreateCraftPage(page)
    K.collapsed, K.open, K.tips, K.rows = {}, {}, {}, {}
    if ns.CRAFTS then for _, p in ipairs(ns.CRAFTS.profs) do K.collapsed["p:" .. p.n] = true end end
    -- (pas de voile sur la page : comme l'appli, l'image de fond reste telle quelle sous la liste)
    K.bars = {
        search(page, "Player", "player"), search(page, "Search craft", "name"), search(page, "Profession", "prof"),
        search(page, "Craft type", "cat"), search(page, "Tooltip contains", "tip"),
    }
    K.widths = { 14, 18, 15, 15, 38 }
    -- infos : tout replier / déplier, nombre de crafts, métiers pas encore relus
    local all = CreateFrame("Button", nil, page)
    all:SetSize(20, 20)
    all:SetPoint("TOPLEFT", 12, -44)
    all.t = ns.Triangle(all, "down", 10)
    all.t:SetPoint("CENTER")
    all:SetScript("OnClick", function() ns:CraftToggleAll() end)
    all:SetScript("OnEnter", function(self) ns.TipOwner(self) GameTooltip:SetText(L("Collapse / expand all professions"), 1, 1, 1) GameTooltip:Show() end)
    all:SetScript("OnLeave", function() GameTooltip:Hide() end)
    K.info = ns.Text(page, 11, 500, C.mute)
    K.info:SetPoint("LEFT", all, "RIGHT", 6, 0)
    K.info:SetPoint("RIGHT", page, "RIGHT", -14, 0)
    K.info:SetJustifyH("LEFT")
    K.info:SetWordWrap(false)
    local sf = ns.ScrollArea(page)
    sf:SetPoint("TOPLEFT", 0, -70)
    sf:SetPoint("BOTTOMRIGHT", -2, 2)
    sf:HookScript("OnVerticalScroll", function() ns:CraftDraw() end)
    sf:HookScript("OnSizeChanged", function() ns:CraftDraw() end)
    K.sf = sf
    K.empty = ns.Text(page, 12, 500, C.mute)
    K.empty:SetPoint("TOP", sf, "TOP", 0, -30)
    -- infobulles à lire (barre Tooltip contains) : 20 par image, liste refaite toutes les 0,5 s pendant la lecture
    page:SetScript("OnUpdate", function(_, el)
        if not K.tipQueue or #K.tipQueue == 0 then return end
        for _ = 1, 20 do
            local r = table.remove(K.tipQueue)
            if not r then break end
            local key = tipKey(r)
            if K.tips[key] == nil then
                K.tipTry = K.tipTry or {}
                local t = readTip(r)
                K.tipTry[key] = (K.tipTry[key] or 0) + 1
                -- objet jamais chargé après 3 essais : son nom seulement
                if t or K.tipTry[key] >= 3 then K.tips[key] = t or r[2]:lower() end
            end
        end
        K.tipEl = (K.tipEl or 0) + el
        if K.tipEl > 0.5 or #K.tipQueue == 0 then
            K.tipEl = 0
            ns:CraftRefresh()
        end
    end)
    local ev = CreateFrame("Frame", nil, page)
    ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    ev:SetScript("OnEvent", function()
        if K.pending then return end
        K.pending = true
        C_Timer.After(0.3, function() K.pending = nil if page:IsVisible() then ns:CraftDraw() end end)
    end)
    self.craftPage = page
end

function ns:CraftSearch(e)
    CR[e.key] = strtrim(e:GetText() or "")
    -- toute recherche déplie tout (on peut replier ensuite, jusqu'à la prochaine frappe)
    if searching() then K.collapsed = {} end
    if e.key == "tip" then K.tipEl, K.tipGoal = 0, nil end
    self:CraftRefresh()
    K.sf:ScrollTo(0)
end

-- propositions des barres Player / Profession / Craft type (menu sous la barre)
function ns:CraftSuggest(e)
    if not ns.CRAFTS then return end
    local opts, seen = {}, {}
    local function add(o) if o and o ~= "" and not seen[o] then seen[o] = true opts[#opts + 1] = o end end
    if e.key == "player" then
        for n in pairs(self.db.roster or {}) do if self:TagOf(n) then add(discordOf(n)) end end
        table.sort(opts, function(a, b) return a:lower() < b:lower() end)
    elseif e.key == "prof" then
        for _, p in ipairs(ns.CRAFTS.profs) do add(p.n) end
    elseif e.key == "cat" then
        for _, p in ipairs(ns.CRAFTS.profs) do
            if has(p.n, CR.prof) then for _, c in ipairs(profCats(p)) do add(c.g) add(c.n) end end
        end
    else
        return
    end
    local q, items = strtrim(e:GetText() or ""):lower(), {}
    local function pick(o) return { text = o, func = function() e:SetText(o) e.ph:Hide() e.x:Show() ns:CraftSearch(e) end } end
    -- Player : toujours tous les pseudos ; ceux qui correspondent au texte tapé d'abord (en couleur), un trait, puis les autres
    if e.key == "player" then
        local others = {}
        for _, o in ipairs(opts) do
            if q ~= "" and o:lower():find(q, 1, true) then
                local it = pick(o)
                it.color = C.accent
                items[#items + 1] = it
            else
                others[#others + 1] = pick(o)
            end
        end
        if #items > 0 and #others > 0 then items[#items + 1] = { text = "|cff5a5d66- - - - - - - - - - - -|r", keep = true } end
        for _, it in ipairs(others) do if #items < 30 then items[#items + 1] = it end end
        if #items > 0 then self:OpenMenu(e, items, e:GetWidth()) elseif self.menu then self.menu:Hide() end
        return
    end
    for _, o in ipairs(opts) do
        if (q == "" or o:lower():find(q, 1, true)) and o:lower() ~= q and #items < 24 then
            items[#items + 1] = { text = o, func = function() e:SetText(o) e.ph:Hide() e.x:Show() ns:CraftSearch(e) end }
        end
    end
    if #items > 0 then self:OpenMenu(e, items, e:GetWidth()) elseif self.menu then self.menu:Hide() end
end

function ns:CraftToggleAll()
    if not ns.CRAFTS then return end
    local any = false
    for _, p in ipairs(ns.CRAFTS.profs) do if not K.collapsed["p:" .. p.n] then any = true break end end
    for _, p in ipairs(ns.CRAFTS.profs) do K.collapsed["p:" .. p.n] = any or nil end
    self:CraftRefresh()
end

-- clic droit : toutes les catégories (d'un métier) ou sous-catégories (d'un groupe) fermées si l'une est ouverte, sinon
-- toutes ouvertes ; le métier / groupe lui-même s'ouvre
local function toggleChildren(pn, g)
    local p
    for _, x in ipairs(ns.CRAFTS.profs) do if x.n == pn then p = x break end end
    if not p then return end
    local keys = {}
    for _, c in ipairs(profCats(p)) do
        if not g then
            keys[#keys + 1] = "c:" .. p.n .. ":" .. (c.g and (c.g .. ":") or "") .. c.n
            if c.g then keys[#keys + 1] = "c:" .. p.n .. ":" .. c.g end
        elseif c.g == g then
            keys[#keys + 1] = "c:" .. p.n .. ":" .. g .. ":" .. c.n
        end
    end
    local any = false
    for _, k in ipairs(keys) do if not K.collapsed[k] then any = true break end end
    for _, k in ipairs(keys) do K.collapsed[k] = any or nil end
    K.collapsed[g and ("c:" .. pn .. ":" .. g) or ("p:" .. pn)] = nil
end

function ns:CraftToggleBox(info, btn)
    if btn == "RightButton" and info.grp then
        local pn, g = info.grp:match("^(.-)|(.*)$")
        toggleChildren(pn, g)
    else
        K.collapsed[info.key] = not K.collapsed[info.key] or nil
    end
    self:CraftRefresh()
end

function ns:CraftClick(row, btn)
    local l = row.l
    if not l then return end
    if l.kind == "prof" then
        if btn == "RightButton" then toggleChildren(l.p.n) else K.collapsed[l.key] = not K.collapsed[l.key] or nil end
    elseif l.kind == "shut" then
        K.collapsed[l.key] = nil
    elseif l.kind == "row" then
        if IsShiftKeyDown() then
            local link = l.r[5] > 0 and select(2, GetItemInfo(l.r[5])) or (GetSpellLink and GetSpellLink(l.r[4]))
            if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
            return
        end
        K.open[l.rk] = not K.open[l.rk] or nil
    elseif l.kind == "det" and l.mat and IsShiftKeyDown() then
        local link = select(2, GetItemInfo(l.mat[1]))
        if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
        return
    else
        return
    end
    self:CraftRefresh()
end

-- lignes refaites, ligne d'infos (nombre, métiers pas relus, lecture des infobulles)
function ns:CraftRefresh()
    if not (self.craftPage and ns.CRAFTS) then return end
    self:CraftBuild()
    local q = #K.tipQueue
    if q == 0 then K.tipGoal = nil elseif not K.tipGoal or q > K.tipGoal then K.tipGoal = q end
    K.sf.child:SetSize(math.max(1, K.sf:GetWidth()), math.max(1, K.total or 0))
    self:CraftDraw()
    local s = K.scope
    local unread = {}
    if s then
        for _, p in ipairs(ns.CRAFTS.profs) do
            local pn = p.n:lower()
            if s.profs[pn] and not s.withRecipes[pn] then unread[#unread + 1] = p.n end
        end
    end
    local txt = L("{0} crafts", K.count or 0) .. (ns.CRAFTS.date ~= "" and (" · ProfDB " .. ns.CRAFTS.date) or "")
    if #unread > 0 then
        txt = txt .. " · " .. L("Recipes not read yet: {0} (the player must open these professions once in game)", table.concat(unread, ", "))
    end
    if q > 0 then txt = txt .. " · " .. L("Reading the tooltips… {0} / {1}", K.tipGoal - q, K.tipGoal) end
    K.info:SetText(txt)
    K.empty:SetText((K.count or 0) == 0 and L(q > 0 and "Reading the tooltips…" or "No craft matches these searches.") or "")
end

-- seules les lignes visibles ont un cadre
function ns:CraftDraw()
    local sf, lines = K.sf, K.lines
    if not (sf and lines) then return end
    local top, h, w = sf:GetVerticalScroll(), sf:GetHeight(), sf:GetWidth()
    local axis = w - 160
    local first = 1
    while first < #lines and lines[first].y + lines[first].h < top do first = first + 1 end
    local n = 0
    for i = first, #lines do
        local l = lines[i]
        if l.y > top + h then break end
        n = n + 1
        local r = K.rows[n]
        if not r then r = newRow(sf.child) K.rows[n] = r end
        r.l = l
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", sf.child, "TOPLEFT", 12, -l.y)
        r:SetSize(w - 26, l.h)
        r:Show()
        self:CraftDrawRow(r, l, axis)
    end
    for i = n + 1, #K.rows do K.rows[i]:Hide() K.rows[i].l = nil end
end

function ns:CraftDrawRow(r, l, axis)
    for _, x in ipairs({ r.bar, r.barHov, r.box, r.gbox, r.line, r.gline, r.tri, r.icon, r.name, r.cnt, r.lvl, r.mIcon, r.mText, r.who, r.dc }) do x:Hide() end
    -- image floutée : seulement sous une barre de métier (ligne réutilisée pour autre chose : retirée)
    if l.kind ~= "prof" and r.blurTex then r.blurTex.off = true r.blurTex:Hide() end
    r.name:ClearAllPoints()
    -- bouton / trait de groupe (colonne 1) et de catégorie (colonne de sa profondeur)
    local function gutter(box, line, info, cont, x)
        if info then
            box:SetShut(false)
            box.info = info
            box.label:SetText(info.name)
            box:ClearAllPoints()
            box:SetPoint("TOPLEFT", x, -3)
            box:Show()
        elseif cont then
            line:ClearAllPoints()
            line:SetPoint("TOP", r, "TOPLEFT", x + 20, 0)
            line:SetPoint("BOTTOM", r, "BOTTOMLEFT", x + 20, 0)
            line:Show()
        end
    end
    if l.kind ~= "prof" then
        gutter(r.gbox, r.gline, l.gbox, l.gcont, 34)
        local x = 34 + (l.depth or 0) * (BOX_W + 8)
        if l.kind == "shut" then
            r.box:SetShut(true)
            r.box.info = { key = l.key, name = l.name, n = l.n, grp = l.grp }
            r.box.label:SetText(l.name)
            r.box:ClearAllPoints()
            r.box:SetPoint("TOPLEFT", x, -3)
            r.box:Show()
        else
            gutter(r.box, r.line, l.box, l.cont, x)
        end
    end
    local x0 = (l.x0 or 34) + BOX_W + 10
    if l.kind == "prof" then
        local open = not K.collapsed[l.key]
        r.bar:Show()
        -- fond (Frames opac) et image de fond floutée dessous (Frames blur), comme le verre de l'appli
        self:DressFrame(r, r.bar.bg, C.head, 1)
        if r.blurTex then
            for _, t in ipairs({ r.blurTex, r.blurTex.base }) do
                t:ClearAllPoints()
                t:SetPoint("TOPLEFT", r.bar.bg, "TOPLEFT")
                t:SetPoint("BOTTOMRIGHT", r.bar.bg, "BOTTOMRIGHT")
            end
        end
        if r:IsMouseOver() then r:GetScript("OnEnter")(r) end
        r.tri:ClearAllPoints()
        r.tri:SetPoint("LEFT", r.bar.bg, "LEFT", 12, 0)
        r.tri:SetRotation(open and 0 or (math.pi / 2))
        r.tri:Show()
        local ic = ns.PROF_ICON[l.p.n]
        r.icon:SetTexture(ic and ("Interface\\Icons\\" .. ic) or nil)
        r.icon:ClearAllPoints()
        r.icon:SetPoint("LEFT", r.bar.bg, "LEFT", 30, 0)
        r.icon:SetShown(ic ~= nil)
        ns.SetFont(r.name, 13, 700)
        r.name:SetTextColor(1, 1, 1)
        r.name:SetText(l.p.n)
        r.name:SetPoint("LEFT", r.bar.bg, "LEFT", 56, 0)
        r.name:Show()
        -- nombre de crafts à droite de la barre (comme l'appli)
        ns.SetFont(r.cnt, 11, 600)
        r.cnt:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
        r.cnt:SetText(l.n)
        r.cnt:ClearAllPoints()
        r.cnt:SetPoint("RIGHT", r.bar.bg, "RIGHT", -12, 0)
        r.cnt:Show()
    elseif l.kind == "shut" then
        ns.SetFont(r.name, 11, 500)
        r.name:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
        r.name:SetText(L("{0} crafts", l.n))
        r.name:SetPoint("LEFT", x0, 0)
        r.name:Show()
    elseif l.kind == "row" then
        local rec = l.r
        local icon = rec[5] > 0 and GetItemIcon and GetItemIcon(rec[5]) or spellIcon(rec[4])
        r.icon:SetTexture(icon or 134400)
        r.icon:ClearAllPoints()
        r.icon:SetPoint("LEFT", x0, 0)
        r.icon:Show()
        ns.SetFont(r.name, 12, 600)
        local qc = rec[3] >= 0 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[rec[3]]
        if qc then r.name:SetTextColor(qc.r, qc.g, qc.b) else r.name:SetTextColor(1, 0.82, 0) end
        r.name:SetText(rec[2])
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.name:SetPoint("RIGHT", r, "LEFT", axis - 20, 0)
        r.name:SetJustifyH("LEFT")
        r.name:Show()
        local kn = #knowersOf(rec)
        ns.SetFont(r.cnt, 11, 700)
        r.cnt:SetTextColor(1, 1, 1)
        r.cnt:SetText(kn > 0 and kn or "")
        r.cnt:ClearAllPoints()
        r.cnt:SetPoint("RIGHT", r, "LEFT", axis, 0)
        r.cnt:Show()
        r.lvl:SetText(rec[1] > 0 and rec[1] or "")
        r.lvl:ClearAllPoints()
        r.lvl:SetPoint("RIGHT", -16, 0)
        r.lvl:Show()
    elseif l.kind == "det" then
        local x = x0 + 26
        if l.none then
            ns.SetFont(r.mText, 11, 500)
            r.mText:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
            r.mText:SetText(L("No reagents known."))
            r.mText:ClearAllPoints()
            r.mText:SetPoint("LEFT", x, 0)
            r.mText:Show()
            return
        end
        if l.mat then
            local id, cnt = l.mat[1], l.mat[2]
            local name, _, q = GetItemInfo(id)
            if not name and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
            r.mIcon:SetTexture((GetItemIcon and GetItemIcon(id)) or 134400)
            r.mIcon:ClearAllPoints()
            r.mIcon:SetPoint("LEFT", x, 0)
            r.mIcon:Show()
            local qc = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
            local hex = qc and qc.hex or "|cffffffff"
            r.mText:SetText("|cffffffff" .. cnt .. "|r " .. hex .. (name or ("item:" .. id)) .. "|r")
            r.mText:ClearAllPoints()
            r.mText:SetPoint("LEFT", r.mIcon, "RIGHT", 6, 0)
            r.mText:SetWidth(280)
            r.mText:SetJustifyH("LEFT")
            r.mText:Show()
        end
        if l.who then
            local cls = ((self.db.roster or {})[l.who] or {}).c or ((self.db.chars or {})[l.who] or {}).c
            local cc = ns.ClassColor(cls)
            r.who:SetTextColor(cc[1], cc[2], cc[3])
            r.who:SetText(l.who)
            r.who:ClearAllPoints()
            r.who:SetPoint("LEFT", x + 330, 0)
            r.who:Show()
            r.dc:SetText(discordOf(l.who))
            r.dc:ClearAllPoints()
            r.dc:SetPoint("RIGHT", r, "LEFT", axis, 0)
            r.dc:Show()
        end
    end
end

function ns:RefreshCraftPage()
    if not self.craftPage then return end
    -- barres : largeurs proportionnelles (comme l'appli)
    local page = self.craftPage
    local W, total = page:GetWidth() - 24 - 4 * 8, 0
    for _, v in ipairs(K.widths) do total = total + v end
    local x = 12
    for i, e in ipairs(K.bars) do
        local w = math.floor(W * K.widths[i] / total)
        e:ClearAllPoints()
        e:SetPoint("TOPLEFT", page, "TOPLEFT", x, -10)
        e:SetWidth(w)
        e.ph:SetText(L(({ "Player", "Search craft", "Profession", "Craft type", "Tooltip contains" })[i]))
        e.ph:SetShown(e:GetText() == "")
        x = x + w + 8
    end
    if not ns.CRAFTS then K.info:SetText("") return end
    self:CraftRefresh()
end
