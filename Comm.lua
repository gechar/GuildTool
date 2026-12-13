-- GuildTool : communication entre addons (métiers, équipement) et historique de loot RCLootCouncil
-- Chaque joueur qui a l'addon envoie à la guilde les infos de son perso connecté :
--   "P\t<nom>\t<métier>:<rang>:<max>\t<métier>:<rang>:<max>"   métiers principaux
--   "G\t<nom>\t<slot>:<itemID>,<slot>:<itemID>,..."              équipement porté
--   "R"                                                          demande : « envoyez-moi vos infos »
--   (identité Discord, appli, spés choisies, demandes ciblées : voir Identity.lua)
--   "X\t<nom>\t<clé>\t<n°>/<total>\t<morceau>"                    données longues découpées (messages limités à 255 octets) :
--       clé "S"  = sets du gestionnaire d'équipement : <nom>|<icône>|<slot>:<itemID>,... (sets séparés par "\a")
--       clé "T1" / "T2" = talents de la spé 1 / 2 : <actif 0/1>\b<onglet>~<icône>~<points>~<rang.max.ligne.col.icône.nom>;...\b...
local _, ns = ...

local PREFIX = "GuildTool"
ns.COMM_PREFIX = PREFIX
-- Journal des messages de l'addon (fenêtre /gt data debug) : envois, réceptions, données reconstituées
local DBG = { log = {}, from = {}, sent = 0, recv = 0 }
ns.dataDebug = DBG
local function dbgLog(dir, who, text)
    local l = DBG.log
    l[#l + 1] = { t = time(), d = dir, w = who or "", x = text or "" }
    if #l > 400 then table.remove(l, 1) end
    if ns.DataDebugRefresh then ns:DataDebugRefresh() end
end
-- ce qu'un joueur m'a envoyé (une fois reconstitué) : [nom][donnée] = heure
local function dbgFrom(name, what)
    DBG.from[name] = DBG.from[name] or {}
    DBG.from[name][what] = time()
end
-- vue « données » : une ligne par donnée complète reçue (<) ou envoyée (>), en clair
DBG.data = {}
local function dbgData(dir, who, text)
    local l = DBG.data
    l[#l + 1] = { t = time(), d = dir, w = who or "", x = text or "" }
    if #l > 400 then table.remove(l, 1) end
    if ns.DataDebugRefresh then ns:DataDebugRefresh() end
end
local function profsText(profs)
    local out = {}
    for _, p in ipairs(profs or {}) do out[#out + 1] = ("%s %d/%d"):format(p.n or "?", p.r or 0, p.m or 0) end
    return #out > 0 and table.concat(out, ", ") or "none"
end
local function specText(spec)
    local out = {}
    for _, t in ipairs(spec and spec.tabs or {}) do out[#out + 1] = tostring(t.p or 0) end
    return (#out > 0 and table.concat(out, "/") or "?") .. (spec and spec.active and " (active)" or "")
end
local SLOTS = { 1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
ns.GEAR_SLOTS = SLOTS
-- disposition de la fenêtre de personnage : colonne gauche, colonne droite, armes
-- Icônes des métiers par nom (anglais / français), pour les persos dont l'icône n'a pas été relevée
ns.PROF_ICON = {
    Alchemy = "trade_alchemy", Blacksmithing = "trade_blacksmithing", Enchanting = "trade_engraving",
    Engineering = "trade_engineering", Herbalism = "trade_herbalism", Leatherworking = "trade_leatherworking",
    Mining = "trade_mining", Skinning = "inv_misc_pelt_wolf_01", Tailoring = "trade_tailoring",
    Cooking = "inv_misc_food_15", ["First Aid"] = "spell_holy_sealofsacrifice", Fishing = "trade_fishing",
    Alchimie = "trade_alchemy", Forge = "trade_blacksmithing", Enchantement = "trade_engraving",
    ["Ingénierie"] = "trade_engineering", Herboristerie = "trade_herbalism", ["Travail du cuir"] = "trade_leatherworking",
    Minage = "trade_mining", ["Dépeçage"] = "inv_misc_pelt_wolf_01", Couture = "trade_tailoring",
    Cuisine = "inv_misc_food_15", Secourisme = "spell_holy_sealofsacrifice", ["Pêche"] = "trade_fishing",
}
ns.GEAR_LEFT, ns.GEAR_RIGHT, ns.GEAR_BOTTOM = { 1, 2, 3, 15, 5, 4, 19, 9 }, { 10, 6, 7, 8, 11, 12, 13, 14 }, { 16, 17, 18 }

-- Moteur récent : les fonctions d'objets globales ont migré dans C_Item
local GetItemInfo = _G.GetItemInfo or (C_Item and C_Item.GetItemInfo)
local GetItemIcon = _G.GetItemIcon or (C_Item and C_Item.GetItemIconByID)

-- Nom complet du perso tel que le roster de guilde le connaît (« Sundance Pal » : prénom + nom sur Forever)
local function playerName() return ns:MyName() end

-- Métiers principaux du perso connecté : { { n = nom, r = rang, m = max } }
local function myProfessions()
    local out = {}
    if GetProfessions and GetProfessionInfo then
        local p1, p2 = GetProfessions()
        for _, idx in ipairs({ p1, p2 }) do
            if idx then
                local name, icon, rank, max, _, _, line = GetProfessionInfo(idx)
                if name then out[#out + 1] = { n = name, r = rank, m = max, i = icon, id = line } end
            end
        end
    end
    if #out == 0 and GetNumSkillLines then
        -- Classic : les métiers principaux sont les compétences « abandonnables »
        for i = 1, GetNumSkillLines() do
            local name, isHeader, _, rank, _, _, max, abandonable = GetSkillLineInfo(i)
            if not isHeader and abandonable and #out < 2 then out[#out + 1] = { n = name, r = rank, m = max } end
        end
    end
    return out
end

local function myGear()
    local gear = {}
    for _, slot in ipairs(SLOTS) do
        local id = GetInventoryItemID("player", slot)
        if id then gear[slot] = id end
    end
    return gear
end

-- Infobulle réelle de chaque objet porté (suffixe aléatoire « of the Bear », stats exactes, enchantements) :
-- { [slot] = { { l = texte gauche, c = couleur, r = texte droite, rc = couleur }, ... } } pour l'exe
local function hex(r, g, b)
    local function c(v) return math.floor(math.max(0, math.min(1, v or 1)) * 255 + 0.5) end
    return ("%02x%02x%02x"):format(c(r), c(g), c(b))
end
local function plain(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|n", " ")
    return s ~= "" and s or nil
end

local scanTip
local function tipLines(slot)
    local out = {}
    local TI = C_TooltipInfo
    if TI and TI.GetInventoryItem then
        local data = TI.GetInventoryItem("player", slot)
        for _, line in ipairs(data and data.lines or {}) do
            local l, r = plain(line.leftText), plain(line.rightText)
            if l or r then
                local lc, rc = line.leftColor, line.rightColor
                out[#out + 1] = { l = l, c = lc and hex(lc.r, lc.g, lc.b), r = r, rc = rc and hex(rc.r, rc.g, rc.b) }
            end
        end
        return out
    end
    -- sinon : infobulle cachée lue ligne par ligne
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "GuildToolScanTip", nil, "GameTooltipTemplate")
        scanTip:SetOwner(UIParent, "ANCHOR_NONE")
    end
    scanTip:ClearLines()
    scanTip:SetInventoryItem("player", slot)
    for i = 1, scanTip:NumLines() do
        local L, R = _G["GuildToolScanTipTextLeft" .. i], _G["GuildToolScanTipTextRight" .. i]
        local l, r = plain(L and L:GetText()), plain(R and R:IsShown() and R:GetText())
        if l or r then
            out[#out + 1] = { l = l, c = L and hex(L:GetTextColor()), r = r, rc = r and hex(R:GetTextColor()) }
        end
    end
    return out
end

local function myGearTips()
    local out = {}
    for _, slot in ipairs(SLOTS) do
        if GetInventoryItemID("player", slot) then
            local lines = tipLines(slot)
            if #lines > 0 then out[slot] = lines end
        end
    end
    return out
end

-- Sets du gestionnaire d'équipement Blizzard : { { n = nom, i = icône, g = { [slot] = itemID } } }
local function mySets()
    local out = {}
    local api = C_EquipmentSet
    if not (api and api.GetEquipmentSetIDs) then return out end
    for _, id in ipairs(api.GetEquipmentSetIDs() or {}) do
        local name, icon = api.GetEquipmentSetInfo(id)
        local items, gear = api.GetItemIDs(id) or {}, {}
        for slot, item in pairs(items) do
            if type(item) == "number" and item > 0 then gear[slot] = item end
        end
        if name then out[#out + 1] = { n = name, i = icon, g = gear } end
    end
    return out
end

-- Infos d'un onglet de talents : le format de GetTalentTabInfo change selon la version du jeu
local function tabInfo(tab, group)
    local v = { GetTalentTabInfo(tab, false, false, group) }
    if type(v[1]) == "number" and type(v[2]) == "string" then return v[2], v[4], v[5] end -- id, nom, description, icône, points
    return v[1], v[2], v[3]                                                                -- nom, icône, points
end

-- Ordre des arbres classiques (de gauche à droite dans l'arbre de traits de Forever)
local TREE_NAMES = {
    WARRIOR = { "Arms", "Fury", "Protection" },        PALADIN = { "Holy", "Protection", "Retribution" },
    HUNTER  = { "Beast Mastery", "Marksmanship", "Survival" }, ROGUE = { "Assassination", "Combat", "Subtlety" },
    PRIEST  = { "Discipline", "Holy", "Shadow" },      SHAMAN  = { "Elemental", "Enhancement", "Restoration" },
    MAGE    = { "Arcane", "Fire", "Frost" },           WARLOCK = { "Affliction", "Demonology", "Destruction" },
    DRUID   = { "Balance", "Feral", "Restoration" },
}

-- Spé active (double spé) : 1 ou 2
local function activeGroup()
    local S = C_SpecializationInfo
    if S and S.GetActiveSpecGroup then local ok, g = pcall(S.GetActiveSpecGroup) if ok and g then return g end end
    if GetActiveSpecGroup then return GetActiveSpecGroup() or 1 end
    if GetActiveTalentGroup then return GetActiveTalentGroup() or 1 end
    return 1
end

local function spellNameIcon(spellID)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spellID)
        if info then return info.name, info.iconID end
    end
    if GetSpellInfo then local n, _, ic = GetSpellInfo(spellID) return n, ic end
end

-- Forever : les 3 arbres classiques sont côte à côte dans UN arbre de traits ; colonnes à ~600 d'écart,
-- arbres à plus de 2200 : un écart > 1200 commence un nouvel arbre (méthode de GuildOS). Les 3 plus gros
-- groupes sont les arbres, un nœud isolé rejoint le plus proche. Rang / colonne = position / pas de la grille.
-- forConfig : config de talents d'une autre spé (inactive) au lieu de celle de la spé active
local function traitTabs(forConfig)
    local CT, T = C_ClassTalents, C_Traits
    if not (CT and CT.GetActiveConfigID and T and T.GetConfigInfo and T.GetTreeNodes and T.GetNodeInfo) then return nil end
    local configID = forConfig or CT.GetActiveConfigID()
    local config = configID and T.GetConfigInfo(configID)
    local treeID = config and config.treeIDs and config.treeIDs[1]
    if not treeID and forConfig then
        -- config inactive sans arbre annoncé : même arbre que la config active (une seule classe)
        local act = CT.GetActiveConfigID()
        local ac = act and T.GetConfigInfo(act)
        treeID = ac and ac.treeIDs and ac.treeIDs[1]
    end
    if not treeID then return nil end
    local nodes = {}
    for _, nodeID in ipairs(T.GetTreeNodes(treeID) or {}) do
        local info = T.GetNodeInfo(configID, nodeID)
        if info and info.posX and (info.maxRanks or 0) > 0 then
            local entryID = (info.activeEntry and info.activeEntry.entryID) or (info.entryIDs and info.entryIDs[1])
            local entry = entryID and T.GetEntryInfo and T.GetEntryInfo(configID, entryID)
            local def = entry and entry.definitionID and T.GetDefinitionInfo and T.GetDefinitionInfo(entry.definitionID)
            local spellID = def and (def.spellID or def.overriddenSpellID)
            local name, icon
            if spellID then name, icon = spellNameIcon(spellID) end
            nodes[#nodes + 1] = { x = info.posX, y = info.posY or 0, r = tonumber(info.ranksPurchased or info.currentRank) or 0,
                                  m = info.maxRanks, s = spellID, n = name or ("Talent " .. nodeID), i = icon }
        end
    end
    if #nodes == 0 then return nil end
    -- nœuds fantômes (anciens talents remplacés, cachés hors de la grille par le jeu : « Holy Specialization » en
    -- double du prêtre, « Improved Serpent Sting » du chasseur) : très loin sous / au-dessus du bloc des autres.
    -- Hauteurs distinctes triées : un écart de plus de 4 fois l'écart habituel coupe un groupe ; seul le plus
    -- gros groupe est gardé (sinon ils décalaient les rangées et les colonnes de l'arbre qu'ils rejoignaient)
    do
        local ys, seen = {}, {}
        for _, n in ipairs(nodes) do if not seen[n.y] then seen[n.y] = true ys[#ys + 1] = n.y end end
        table.sort(ys)
        if #ys >= 3 then
            local gaps = {}
            for k = 2, #ys do gaps[#gaps + 1] = ys[k] - ys[k - 1] end
            local sorted = {}
            for k, g in ipairs(gaps) do sorted[k] = g end
            table.sort(sorted)
            local med = math.max(100, sorted[math.ceil(#sorted / 2)])
            local cluster, clusters = { lo = ys[1], hi = ys[1] }, {}
            for k = 2, #ys do
                if gaps[k - 1] > 4 * med then clusters[#clusters + 1] = cluster cluster = { lo = ys[k], hi = ys[k] }
                else cluster.hi = ys[k] end
            end
            clusters[#clusters + 1] = cluster
            if #clusters > 1 then
                local best, bestN
                for _, c in ipairs(clusters) do
                    local cnt = 0
                    for _, n in ipairs(nodes) do if n.y >= c.lo and n.y <= c.hi then cnt = cnt + 1 end end
                    if not bestN or cnt > bestN then best, bestN = c, cnt end
                end
                local kept = {}
                for _, n in ipairs(nodes) do if n.y >= best.lo and n.y <= best.hi then kept[#kept + 1] = n end end
                nodes = kept
            end
        end
    end
    table.sort(nodes, function(a, b) return a.x < b.x end)
    local groups = {}
    for _, n in ipairs(nodes) do
        local g = groups[#groups]
        if not g or n.x - g.hi > 1200 then g = { lo = n.x, hi = n.x, list = {} } groups[#groups + 1] = g end
        g.hi = n.x
        g.list[#g.list + 1] = n
    end
    local bySize = {}
    for i, g in ipairs(groups) do bySize[i] = g end
    table.sort(bySize, function(a, b) return #a.list > #b.list end)
    for i = 1, math.min(3, #bySize) do bySize[i].tree = true end
    local trees = {}
    for _, g in ipairs(groups) do if g.tree then trees[#trees + 1] = g end end
    for _, g in ipairs(groups) do
        if not g.tree then
            local nearest, best
            for _, t in ipairs(trees) do
                local d = math.max(t.lo - g.hi, g.lo - t.hi)
                if not best or d < best then nearest, best = t, d end
            end
            for _, n in ipairs(g.list) do nearest.list[#nearest.list + 1] = n end
        end
    end
    -- pas de la grille : plus petit écart entre deux positions distinctes (au moins 100)
    local function step(list, key)
        local vals, s = {}, nil
        for _, n in ipairs(list) do vals[#vals + 1] = n[key] end
        table.sort(vals)
        for k = 2, #vals do
            local d = vals[k] - vals[k - 1]
            if d >= 100 and (not s or d < s) then s = d end
        end
        return s or 600, vals[1] or 0
    end
    local _, class = UnitClass("player")
    local names = TREE_NAMES[class] or {}
    local tabs = {}
    for k, g in ipairs(trees) do
        local sx, x0 = step(g.list, "x")
        local sy, y0 = step(g.list, "y")
        local tt = { n = names[k] or ("Tree " .. k), p = 0, t = {} }
        for _, n in ipairs(g.list) do
            tt.t[#tt.t + 1] = { n = n.n, i = n.i, s = n.s, r = n.r, m = n.m,
                                row = math.floor((n.y - y0) / sy + 0.5) + 1, col = math.min(4, math.floor((n.x - x0) / sx + 0.5) + 1) }
            tt.p = tt.p + n.r
        end
        tabs[k] = tt
    end
    return tabs, configID
end

-- empreinte des rangs (comparer deux relevés)
local function ranksSig(tabs)
    local t = {}
    for _, tt in ipairs(tabs or {}) do for _, x in ipairs(tt.t or {}) do t[#t + 1] = tostring(x.s or x.n) .. ":" .. tostring(x.r or 0) end end
    table.sort(t)
    return table.concat(t, ",")
end
-- talents d'une spé inactive lus par l'identifiant de sa config ; nil si le jeu ne les donne pas (rien, aucun point,
-- ou ceux de la spé active à la place)
local function inactiveTabs(cfg, activeTabs, oldTabs)
    local ok, tabs = pcall(traitTabs, cfg)
    if not ok or type(tabs) ~= "table" or #tabs == 0 then return nil end
    local sum = 0
    for _, tt in ipairs(tabs) do sum = sum + (tt.p or 0) end
    if sum == 0 then return nil end
    local s = ranksSig(tabs)
    if s == ranksSig(activeTabs) and s ~= ranksSig(oldTabs) then return nil end
    return tabs
end

-- Talents de chaque spé (double spé) : { [groupe] = { active = bool, tabs = { { n, i, p, t = { { n, i, s, r, m, row, col } } } } } }
-- Forever : la spé active se lit directement ; l'autre par l'identifiant de sa config (gardé à son dernier passage, ou
-- trouvé dans la fenêtre des talents du jeu), sinon telle qu'elle était à sa dernière activation.
local function myTalents()
    local out = {}
    if not (GetNumTalentTabs and GetTalentInfo) then
        local tabs, cfg = traitTabs()
        if not tabs then return nil end -- talents pas encore chargés : on garde l'ancien relevé
        local me = playerName()
        local old = me and ns.db.chars[me] and ns.db.chars[me].talents or {}
        local g = activeGroup()
        -- changement de spé pas fini (le n° de spé a changé, pas encore les talents : même identifiant de talents
        -- que l'autre spé) : relevé gardé tel quel, refait plus tard
        for k, spec in pairs(old) do
            if k ~= g and type(spec) == "table" and cfg and spec.cfg == cfg then
                C_Timer.After(5, function() ns:SendMyInfo() end)
                return nil
            end
        end
        for k, spec in pairs(old) do if type(spec) == "table" then out[k] = spec spec.active = false end end
        out[g] = { active = true, tabs = tabs, cfg = cfg }
        -- spé inactive : relue par l'identifiant de sa config
        for k, spec in pairs(out) do
            if k ~= g and spec.cfg and spec.cfg ~= cfg then
                local t2 = inactiveTabs(spec.cfg, tabs, spec.tabs)
                if t2 then spec.tabs = t2 end
            end
        end
        -- autre spé jamais relevée : identifiant de sa config trouvé dans la fenêtre des talents du jeu
        local nGroups = GetNumSpecGroups and GetNumSpecGroups() or 1
        local other = g == 1 and 2 or 1
        if nGroups >= 2 and ns.talentUICfg and ns.talentUICfg ~= cfg and not (out[other] and out[other].cfg) then
            local t2 = inactiveTabs(ns.talentUICfg, tabs, nil)
            if t2 then out[other] = { active = false, tabs = t2, cfg = ns.talentUICfg } end
        end
        return out
    end
    local groups = GetNumTalentGroups and GetNumTalentGroups() or 1
    local active = GetActiveTalentGroup and GetActiveTalentGroup() or 1
    for g = 1, math.max(1, groups or 1) do
        local spec = { active = g == active, tabs = {} }
        for tab = 1, GetNumTalentTabs() do
            local tname, ticon, points = tabInfo(tab, g)
            local tt = { n = tname or ("Tree " .. tab), i = ticon, p = 0, t = {} }
            for i = 1, GetNumTalents(tab) do
                local name, icon, row, col, rank, max = GetTalentInfo(tab, i, false, false, g)
                if name then
                    tt.t[#tt.t + 1] = { n = name, i = icon, r = rank or 0, m = max or 0, row = row, col = col }
                    tt.p = tt.p + (rank or 0)
                end
            end
            spec.tabs[tab] = tt
        end
        out[g] = spec
    end
    return out
end

-- Fenêtre des talents du jeu : identifiants de config qu'elle connaît (autre spé affichée -> la sienne), relus toutes
-- les 2 s tant qu'elle est ouverte ; un identifiant autre que celui de la spé active = config de l'autre spé
local UI_ROOTS = { "PlayerSpellsFrame", "ClassTalentFrame", "PlayerTalentFrame", "TalentFrame" }
local function findConfigs(t, depth, seen, out, path)
    if depth > 3 or seen[t] then return end
    seen[t] = true
    for k, v in pairs(t) do
        if type(k) == "string" then
            if type(v) == "number" and strlower(k):find("configid") then out[#out + 1] = { path .. "." .. k, v }
            elseif type(v) == "table" and not k:find("^_") then findConfigs(v, depth + 1, seen, out, path .. "." .. k) end
        end
    end
end
function ns:TalentUIConfigs()
    local out = {}
    for _, name in ipairs(UI_ROOTS) do
        local f = _G[name]
        if type(f) == "table" then
            pcall(findConfigs, f, 0, {}, out, name)
            for _, sub in ipairs({ f, f.TalentsFrame, f.TalentsTab }) do
                if type(sub) == "table" and type(sub.GetConfigID) == "function" then
                    local ok, v = pcall(sub.GetConfigID, sub)
                    if ok and type(v) == "number" then out[#out + 1] = { name .. ":GetConfigID()", v } end
                end
            end
        end
    end
    return out
end
local function scanTalentUI()
    local act = C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID()
    for _, x in ipairs(ns:TalentUIConfigs()) do
        if x[2] > 0 and x[2] ~= act and x[2] ~= ns.talentUICfg then
            ns.talentUICfg = x[2]
            ns:SendMyInfo()
            return
        end
    end
end
local hooked = {}
local function hookTalentUI()
    for _, name in ipairs(UI_ROOTS) do
        local f = _G[name]
        if type(f) == "table" and f.HookScript and not hooked[name] then
            hooked[name] = true
            f:HookScript("OnShow", function(frame)
                local tick
                tick = C_Timer.NewTicker(2, function()
                    if not frame:IsShown() then tick:Cancel() return end
                    pcall(scanTalentUI)
                end, 90)
                pcall(scanTalentUI)
            end)
        end
    end
end

-- /gt talents : ce que l'addon sait et peut lire des deux spés (diagnostic)
function ns:TalentDiag()
    local function p(text) print("|cff6f7cffGuildTool|r " .. text) end
    local CT = C_ClassTalents
    local act = CT and CT.GetActiveConfigID and CT.GetActiveConfigID()
    p(("spec group %s of %s, active config %s"):format(tostring(activeGroup()), tostring(GetNumSpecGroups and GetNumSpecGroups()), tostring(act)))
    local function pts(tabs) local t = {} for _, tt in ipairs(tabs or {}) do t[#t + 1] = tt.p or 0 end return table.concat(t, "/") end
    local me = playerName()
    for k, s in pairs(me and ns.db.chars[me] and ns.db.chars[me].talents or {}) do
        if type(s) == "table" then
            local line = ("saved spec %s: %s%s, config %s"):format(tostring(k), pts(s.tabs), s.active and " (active)" or "", tostring(s.cfg))
            if s.cfg and s.cfg ~= act then
                local ok, t2 = pcall(traitTabs, s.cfg)
                line = line .. " -> read now: " .. ((ok and type(t2) == "table") and pts(t2) or ("nothing (" .. tostring(t2) .. ")"))
            end
            p(line)
        end
    end
    local found = self:TalentUIConfigs()
    p(("talent window: %d config id(s) found%s"):format(#found, self.talentUICfg and (", other spec = " .. self.talentUICfg) or ""))
    for i = 1, math.min(#found, 8) do p("  " .. found[i][1] .. " = " .. tostring(found[i][2])) end
    for _, n in ipairs(UI_ROOTS) do if _G[n] then p("  frame " .. n .. (_G[n].IsShown and _G[n]:IsShown() and " (shown)" or "")) end end
end

-- Texte compact (pas de séparateurs dans les noms)
local function clean(s) return (tostring(s or ""):gsub("[\t|~;\a\b,:]", " ")) end

local function encodeSets(sets)
    local parts = {}
    for _, s in ipairs(sets) do
        local items = {}
        for slot, id in pairs(s.g) do items[#items + 1] = slot .. ":" .. id end
        parts[#parts + 1] = clean(s.n) .. "|" .. tostring(s.i or "") .. "|" .. table.concat(items, ",")
    end
    return table.concat(parts, "\a")
end

local function decodeSets(text)
    local out = {}
    for part in (text .. "\a"):gmatch("([^\a]*)\a") do
        local n, i, items = part:match("^(.-)|(.-)|(.*)$")
        if n then
            local g = {}
            for slot, id in items:gmatch("(%d+):(%d+)") do g[tonumber(slot)] = tonumber(id) end
            out[#out + 1] = { n = n, i = tonumber(i) or i, g = g }
        end
    end
    return out
end

local function encodeSpec(spec)
    local tabs = {}
    for _, tt in ipairs(spec.tabs) do
        local list = {}
        for _, t in ipairs(tt.t) do
            -- champ icône = « <icône>_<sort> » (le sort sert à l'exe pour l'infobulle Wowhead)
            list[#list + 1] = ("%d.%d.%d.%d.%s_%s.%s"):format(t.r, t.m, t.row or 0, t.col or 0, tostring(t.i or ""), tostring(t.s or ""), clean(t.n))
        end
        tabs[#tabs + 1] = clean(tt.n) .. "~" .. tostring(tt.i or "") .. "~" .. tt.p .. "~" .. table.concat(list, ";")
    end
    return (spec.active and "1" or "0") .. "\b" .. table.concat(tabs, "\b")
end

local function decodeSpec(text)
    local parts = {}
    for p in (text .. "\b"):gmatch("([^\b]*)\b") do parts[#parts + 1] = p end
    local spec = { active = parts[1] == "1", tabs = {} }
    for k = 2, #parts do
        local n, i, p, list = parts[k]:match("^(.-)~(.-)~(%d+)~(.*)$")
        if n then
            local tt = { n = n, i = tonumber(i) or i, p = tonumber(p), t = {} }
            for r, m, row, col, icon, name in list:gmatch("(%d+)%.(%d+)%.(%d+)%.(%d+)%.([^%.]*)%.([^;]*)") do
                local ic, sp = icon:match("^(.-)_(.*)$")
                ic = ic or icon
                tt.t[#tt.t + 1] = { n = name, i = tonumber(ic) or (ic ~= "" and ic or nil), s = tonumber(sp), r = tonumber(r), m = tonumber(m), row = tonumber(row), col = tonumber(col) }
            end
            spec.tabs[#spec.tabs + 1] = tt
        end
    end
    return spec
end

-- Envoi découpé : morceaux de 200 caractères dans une file, un toutes les 0,3 s (limite de débit des messages d'addon,
-- même quand plusieurs envois se suivent : sets, talents, recettes…)
-- File d'envoi de TOUS les messages du préfixe (à la manière de ChatThrottleLib) : le jeu laisse passer quelques
-- messages d'un coup puis environ un par seconde, et jette le reste sans rien dire (morceaux perdus = donnée jamais
-- reconstituée chez les autres). Seau de messages (BUCKET_MAX d'avance, BUCKET_REGEN par seconde) ; 3 priorités :
-- ALERT (petits messages : identité, demandes), NORMAL (infos du perso), BULK (recettes) ; résultat de chaque envoi
-- vérifié (refusé : renvoyé 2 s plus tard, 6 essais) ; une donnée renvoyée remplace ses morceaux encore en attente.
local PRIO = { ALERT = 1, NORMAL = 2, BULK = 3 }
local BUCKET_MAX, BUCKET_REGEN = 8, 0.95
local bucket, bucketT = BUCKET_MAX, 0
local queues, outBusy = { {}, {}, {} }, false
local function queued() return #queues[1] + #queues[2] + #queues[3] end
local pump
pump = function()
    local now = GetTime()
    bucket = math.min(BUCKET_MAX, bucket + math.max(0, now - bucketT) * BUCKET_REGEN)
    bucketT = now
    local q
    for p = 1, 3 do if queues[p][1] then q = queues[p] break end end
    if not q then outBusy = false return end
    if bucket < 1 then C_Timer.After((1 - bucket) / BUCKET_REGEN + 0.05, pump) return end
    local m = q[1]
    local r = C_ChatInfo.SendAddonMessage(PREFIX, m.msg, "GUILD")
    -- ancien client : true / false ; client récent : Enum.SendAddonMessageResult (0 = envoyé)
    if r == nil or r == true or r == 0 then
        bucket = bucket - 1
        table.remove(q, 1)
        if m.done then m.done() end
        C_Timer.After(0.05, pump)
    else
        DBG.refused = (DBG.refused or 0) + 1
        bucket = 0
        m.tries = (m.tries or 0) + 1
        if m.tries >= 6 then table.remove(q, 1) if m.done then m.done() end end
        C_Timer.After(2, pump)
    end
end
local function enqueue(prio, msg, key, done)
    local q = queues[PRIO[prio or "NORMAL"] or 2]
    q[#q + 1] = { msg = msg, key = key, done = done }
    if not outBusy then outBusy = true C_Timer.After(0.05, pump) end
end
-- un message court par la file (Identity.lua, Members, carte…) ; prio : "ALERT" (défaut), "NORMAL", "BULK"
function ns:CommSend(msg, prio) enqueue(prio or "ALERT", msg) end
-- done : appelée quand le dernier morceau est parti
local function sendLong(me, key, text, prio, done)
    -- morceaux pas encore partis d'un envoi plus ancien de la même donnée : remplacés par celui-ci
    for p = 1, 3 do
        local q = queues[p]
        for i = #q, 1, -1 do
            if q[i].key == key and not (i == 1 and q[i].tries) then table.remove(q, i) end
        end
    end
    local total = math.max(1, math.ceil(#text / 200))
    for n = 1, total do
        enqueue(prio, ("X\t%s\t%s\t%d/%d\t%s"):format(me, key, n, total, text:sub((n - 1) * 200 + 1, n * 200)), key, n == total and done or nil)
    end
end
function ns:CommSendLong(me, key, text, prio, done) sendLong(me, key, text, prio, done) end

-- Recettes d'un métier en texte : « s<n° de recette> » ou « n<nom> » (ancienne fenêtre Craft), séparées par « ; »
local function encodeRecipes(list)
    local out = {}
    for _, x in ipairs(list or {}) do
        if type(x) == "table" then
            if x.s then out[#out + 1] = "s" .. x.s .. (x.id and (":" .. x.id) or "")
            elseif x.n then out[#out + 1] = "n" .. tostring(x.n):gsub(";", ",") end
        end
    end
    return table.concat(out, ";")
end
local function decodeRecipes(text)
    local list = {}
    for part in (text or ""):gmatch("[^;]+") do
        local s, id = part:match("^s(%d+):?(%d*)$")
        if s then list[#list + 1] = { s = tonumber(s), id = tonumber(id) }
        elseif part:sub(1, 1) == "n" then list[#list + 1] = { n = part:sub(2) } end
    end
    return list
end
-- Recettes d'un métier envoyées à la guilde SEULEMENT quand elles changent (recette apprise) : dernier envoi gardé
-- par perso dans les SavedVariables (recipeSent), donc rien à la connexion ni à l'ouverture d'un métier inchangé.
-- force (« Sync full professions ») : toutes. done : appelée quand le dernier morceau est parti (n = métiers envoyés).
local function sendRecipes(me, force, done)
    if not me or not IsInGuild() or ns:IsHidden(me) then if done then done(0) end return end
    local c = ns.db.chars[me]
    ns.db.recipeSent = ns.db.recipeSent or {}
    local sent = ns.db.recipeSent[me] or {}
    ns.db.recipeSent[me] = sent
    local todo = {}
    for prof, list in pairs(c and c.recipes or {}) do
        local text = encodeRecipes(list)
        if text ~= "" and (force or sent[prof] ~= text) then todo[#todo + 1] = { prof, text, #list } end
    end
    table.sort(todo, function(a, b) return a[1] < b[1] end)
    if #todo == 0 then if done then done(0) end return end
    for i, x in ipairs(todo) do
        sent[x[1]] = x[2]
        sendLong(me, "C:" .. x[1], x[2], "BULK", i == #todo and done and function() done(#todo) end or nil)
        dbgData(">", me, ("recipes %s: %d%s"):format(x[1], x[3], force and " (full professions sync)" or " (changed)"))
    end
end

-- Nom, qualité, icône d'un objet ; mémorisé pour l'exe (GuildToolDB.items)
function ns:ItemInfo(id)
    local name, _, quality, ilvl, _, _, _, _, _, icon
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo   -- ce client : C_Item seulement
    if info then name, _, quality, ilvl, _, _, _, _, _, icon = info(id) end
    if name then
        self.db.items[id] = { n = name, q = quality, l = ilvl }
        return name, quality, icon
    end
    local cached = self.db.items[id]
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    local icon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    return cached and cached.n, cached and cached.q, icon and icon(id)
end

local function store(name, key, value)
    local c = ns.db.chars[name] or {}
    c[key] = value
    c[key .. "T"] = time()
    ns.db.chars[name] = c
end

---------------------------------------------------------------------------
-- Envoi / réception
---------------------------------------------------------------------------
-- Infos du perso connecté : toujours enregistrées pour soi (l'exe les lit), même hors guilde ;
-- chaque partie est protégée : une API absente sur ce client n'empêche pas les autres
-- erreurs gardées aussi dans GuildToolDB.debugErrors (lisibles après /reload)
local function collect(label, fn)
    local ok, res = xpcall(fn, function(e) return tostring(e) .. " | " .. (debugstack and debugstack(2, 3, 0) or ""):gsub("\n", " ") end)
    if not ok then
        ns.commErrors = ns.commErrors or {}
        ns.commErrors[label] = res
        ns.db.debugErrors = ns.db.debugErrors or {}
        ns.db.debugErrors[label] = date("%d/%m %H:%M:%S") .. " " .. res
        return nil
    end
    return res
end

local function gearWithInfo()
    local gear = myGear()
    for _, id in pairs(gear) do ns:ItemInfo(id) end
    return gear
end

local function setsWithInfo()
    local sets = mySets()
    for _, s in ipairs(sets) do for _, id in pairs(s.g) do ns:ItemInfo(id) end end
    return sets
end

function ns:UpdateMyInfo()
    local me = playerName()
    if not me then return end
    ns:RecordMyChar()
    local info = {}
    info.profs = collect("professions", myProfessions) or {}
    store(me, "profs", info.profs)
    info.gear = collect("gear", gearWithInfo) or {}
    store(me, "gear", info.gear)
    -- texte des infobulles : seulement pour soi (trop long pour les messages de guilde, partagé par le serveur de l'exe)
    local tips = collect("gear tooltips", myGearTips)
    if tips then store(me, "gearTip", tips) end
    info.sets = collect("sets", setsWithInfo) or {}
    store(me, "sets", info.sets)
    info.talents = collect("talents", myTalents)
    if info.talents then store(me, "talents", info.talents) else info.talents = {} end
    if ns.membersShown and ns.RefreshSoon then ns:RefreshSoon(5) end
    return me, info
end

local lastSend, trailing = 0, nil
function ns:SendMyInfo(force)
    if not force and GetTime() - lastSend < 30 then
        -- trop tôt pour renvoyer : relevé local tout de suite, envoi reporté à la fin des 30 s
        ns:UpdateMyInfo()
        if not trailing then
            trailing = C_Timer.NewTimer(30 - (GetTime() - lastSend) + 0.5, function() trailing = nil ns:SendMyInfo() end)
        end
        return
    end
    if trailing then trailing:Cancel() trailing = nil end
    lastSend = GetTime()
    local me, info = ns:UpdateMyInfo()
    -- envoi à la guilde (les autres joueurs avec l'addon) ; perso caché dans l'exe : rien n'est envoyé
    if not me or not IsInGuild() or ns:IsHidden(me) then return end
    local parts = { "P", me }
    for _, p in ipairs(info.profs) do parts[#parts + 1] = ("%s:%d:%d"):format(p.n, p.r or 0, p.m or 0) end
    enqueue("NORMAL", table.concat(parts, "\t"))
    local items = {}
    for slot, id in pairs(info.gear) do items[#items + 1] = slot .. ":" .. id end
    enqueue("NORMAL", "G\t" .. me .. "\t" .. table.concat(items, ","), "G")
    sendLong(me, "S", encodeSets(info.sets))
    for g, spec in pairs(info.talents) do sendLong(me, "T" .. g, encodeSpec(spec)) end
    local nGear, nSets = 0, 0
    for _ in pairs(info.gear) do nGear = nGear + 1 end
    for _ in pairs(info.sets or {}) do nSets = nSets + 1 end
    dbgData(">", me, "professions: " .. profsText(info.profs))
    dbgData(">", me, ("gear: %d item(s) · equipment sets: %d"):format(nGear, nSets))
    for g, spec in pairs(info.talents) do dbgData(">", me, ("talents spec %d: %s"):format(g, specText(spec))) end
    -- recettes : pas ici (envoyées quand elles changent, ou par « Sync full professions » de /gt data debug)
    -- appli qui tourne, pseudo Discord du compte et ses autres persos (Identity.lua)
    if ns.SendIdentity then ns:SendIdentity() end
end

---------------------------------------------------------------------------
-- Recettes : lues à l'ouverture de la fenêtre du métier (artisanat classique et Enchantement)
---------------------------------------------------------------------------
local function scanRecipes()
    local me = playerName()
    local prof, list = nil, {}
    if GetTradeSkillLine and GetNumTradeSkills and (GetNumTradeSkills() or 0) > 0 then
        prof = GetTradeSkillLine()
        for i = 1, GetNumTradeSkills() do
            local name, kind = GetTradeSkillInfo(i)
            if name and kind ~= "header" and kind ~= "subheader" then
                local link = GetTradeSkillItemLink and GetTradeSkillItemLink(i)
                list[#list + 1] = { n = name, id = link and tonumber(link:match("item:(%d+)")) }
            end
        end
    end
    return prof, list
end

-- Forever (moteur récent) : C_TradeSkillUI, seulement pour son propre métier, une fois les données prêtes
-- (méthode de ProfDB) : { n = nom, id = objet créé, s = recette }
-- dernier essai noté dans GuildToolDB.debugRecipes (diagnostic)
local function recipeNote(why) ns.db.debugRecipes = date("%d/%m %H:%M:%S") .. " " .. why end

local function scanMainline()
    local T = C_TradeSkillUI
    if not (T and T.GetAllRecipeIDs and T.GetRecipeInfo) then recipeNote("no C_TradeSkillUI") return nil, {} end
    if T.IsTradeSkillReady and not T.IsTradeSkillReady() then recipeNote("not ready") return nil, {} end
    if (T.IsTradeSkillGuild and T.IsTradeSkillGuild()) or (T.IsNPCCrafting and T.IsNPCCrafting()) then recipeNote("guild / npc view") return nil, {} end
    if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then recipeNote("linked view (another player)") return nil, {} end
    local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    local prof = base and base.professionName
    if (not prof or prof == "") and T.GetTradeSkillLine then
        local a, b = T.GetTradeSkillLine()
        prof = type(b) == "string" and b ~= "" and b or (type(a) == "string" and a or nil)
    end
    if (not prof or prof == "") and T.GetChildProfessionInfo then
        local ci = T.GetChildProfessionInfo()
        prof = ci and ci.parentProfessionName or (ci and ci.professionName)
    end
    if not prof or prof == "" then recipeNote("no profession name") return nil, {} end
    local list = {}
    for _, rid in ipairs(T.GetAllRecipeIDs() or {}) do
        local ri = T.GetRecipeInfo(rid)
        if ri and ri.learned then
            local item
            if T.GetRecipeSchematic then
                local ok, s = pcall(T.GetRecipeSchematic, rid, false)
                item = ok and s and s.outputItemID or nil
            end
            list[#list + 1] = { n = ri.name, id = item, s = rid }
        end
    end
    recipeNote(("%s: %d recipes learned of %d"):format(prof, #list, #(T.GetAllRecipeIDs() or {})))
    -- catégories du jeu de TOUTES les recettes du métier (apprises ou non) : onglet Craft de l'appli (Cooking :
    -- « Stamina Food », « Agility Food »…) ; GuildToolDB.recipeCats[métier] = { t, r = { [recette] = { catégorie,
    -- sous-catégorie… } }, o = { [catégorie] = ordre dans la fenêtre } }
    if T.GetCategoryInfo then
        pcall(function()
            local r, o, n = {}, {}, 0
            for _, rid in ipairs(T.GetAllRecipeIDs() or {}) do
                local ri = T.GetRecipeInfo(rid)
                local id, path, guard = ri and ri.categoryID, {}, 0
                while id and id ~= 0 and guard < 6 do
                    local ci = T.GetCategoryInfo(id)
                    if not (ci and ci.name) then break end
                    table.insert(path, 1, ci.name)
                    o[ci.name] = o[ci.name] or ci.uiOrder or ci.categoryID or id
                    id, guard = ci.parentCategoryID, guard + 1
                end
                if #path > 0 then r[rid] = path n = n + 1 end
            end
            if n > 0 then
                ns.db.recipeCats = ns.db.recipeCats or {}
                ns.db.recipeCats[prof] = { t = time(), r = r, o = o }
            end
        end)
    end
    return prof, list
end

local function scanCraft()
    local prof, list = nil, {}
    if GetCraftDisplaySkillLine and GetNumCrafts and (GetNumCrafts() or 0) > 0 then
        prof = GetCraftDisplaySkillLine()
        for i = 1, GetNumCrafts() do
            local name, _, kind = GetCraftInfo(i)
            if name and kind ~= "header" then list[#list + 1] = { n = name } end
        end
    end
    return prof, list
end

function ns:StoreRecipes(prof, list)
    if not prof or #list == 0 then return end
    local me = playerName()
    local c = ns.db.chars[me] or {}
    c.recipes = c.recipes or {}
    c.recipes[prof] = list
    c.recipesT = time()
    ns.db.chars[me] = c
    -- partagées avec la guilde (une fois la fenêtre du métier lue, si elles ont changé)
    if ns.recipeTimer then ns.recipeTimer:Cancel() end
    ns.recipeTimer = C_Timer.NewTimer(2, function() ns.recipeTimer = nil sendRecipes(me) end)
end

---------------------------------------------------------------------------
-- Modifications faites en jeu par un officier, envoyées tout de suite à la guilde (sans attendre l'exe) :
--   clé "W:<semaine>" = semaine de compos, "A:<compo>" = noms d'assigns changés à la main
-- Données mises en texte par un format simple (lu sans exécuter de code) : n<nombre>; s<long>:<texte> t f {…}
---------------------------------------------------------------------------
local function ser(v, out)
    local tv = type(v)
    if tv == "number" then out[#out + 1] = "n" .. v .. ";"
    elseif tv == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
    elseif tv == "boolean" then out[#out + 1] = v and "t" or "f"
    elseif tv == "table" then
        out[#out + 1] = "{"
        for k, x in pairs(v) do
            local tk, tx = type(k), type(x)
            if (tk == "string" or tk == "number") and (tx ~= "function" and tx ~= "userdata") then
                ser(k, out)
                ser(x, out)
            end
        end
        out[#out + 1] = "}"
    end
    return out
end
local function serialize(v) return table.concat(ser(v, {})) end

-- Lecture : nil si le texte est invalide (profondeur limitée)
local function deserialize(text)
    local pos = 1
    local function read(depth)
        if depth > 20 then error("too deep") end
        local c = text:sub(pos, pos)
        if c == "n" then
            local num, e = text:match("^([^;]*);()", pos + 1)
            pos = e
            return tonumber(num) or error("bad number")
        elseif c == "s" then
            local len, e = text:match("^(%d+):()", pos + 1)
            len = tonumber(len) or error("bad string")
            local s = text:sub(e, e + len - 1)
            pos = e + len
            return s
        elseif c == "t" then pos = pos + 1 return true
        elseif c == "f" then pos = pos + 1 return false
        elseif c == "{" then
            pos = pos + 1
            local t = {}
            while text:sub(pos, pos) ~= "}" do
                if pos > #text then error("unterminated") end
                local k = read(depth + 1)
                t[k] = read(depth + 1)
            end
            pos = pos + 1
            return t
        end
        error("bad token")
    end
    local ok, v = pcall(read, 0)
    return ok and v or nil
end
ns.Serialize, ns.Deserialize = serialize, deserialize

-- Envois regroupés (une seconde après la dernière modification), seulement par un officier en guilde
local shareQueue, shareTimer = {}, nil
function ns:QueueShare(kind, key)
    if not (IsInGuild() and self:MayEdit()) then return end
    shareQueue[kind .. ":" .. key] = true
    if shareTimer then shareTimer:Cancel() end
    shareTimer = C_Timer.NewTimer(1, function()
        shareTimer = nil
        local me = playerName()
        for k in pairs(shareQueue) do
            local kind2, key2 = k:match("^(%a):(.+)$")
            local data = kind2 == "W" and ns.db.weeks[key2] or kind2 == "A" and ns.db.assigns[key2] or nil
            if data and me then sendLong(me, k, serialize(data), "NORMAL") end
        end
        wipe(shareQueue)
    end)
end

-- Expéditeur réel = officier annoncé ? (nom du message comparé à l'expéditeur donné par le jeu)
local function fromOfficer(name, sender)
    if not ns:IsOfficer(name) then return false end
    local s = (sender or ""):gsub("%-", " ")
    return s:match("^(%S+)") == name:match("^(%S+)")
end

local function applyShare(key, text, name, sender)
    if not fromOfficer(name, sender) or name == playerName() then return end
    local kind, id = key:match("^(%a):(.+)$")
    local data = deserialize(text)
    if type(data) ~= "table" or type(data.t) ~= "number" then return end
    local target = kind == "W" and ns.db.weeks or kind == "A" and ns.db.assigns or nil
    if not target then return end
    local cur = target[id]
    if cur and (cur.t or 0) >= data.t then return end
    target[id] = data
    if kind == "W" then
        local ws = tonumber(id)
        ns:LogReceived(name, ns.L("Raid comps") .. " · " .. (ws and ns:WeekLabel(ws) or id))
    else
        local ev
        for _, w in pairs(ns.db.weeks) do for _, c in ipairs(w.comps or {}) do if c.id == id then ev = c.event and ns:EventById(c.event) end end end
        ns:LogReceived(name, ns.L("Assigns") .. " · " .. (ev and ev.title or id))
    end
    ns:Invalidate()
    if ns.RefreshSoon then ns:RefreshSoon() end
    if ns.RefreshMap then ns:RefreshMap() end
end

-- Réception des envois découpés : morceaux rassemblés par expéditeur et clé
local pending = {}
local function onChunk(name, rest, sender)
    local key, n, total, chunk = rest:match("^([^\t]+)\t(%d+)/(%d+)\t(.*)$")
    if not key then return end
    n, total = tonumber(n), tonumber(total)
    local id = name .. ":" .. key
    -- annuaire Discord déjà envoyé par un autre joueur : ma réponse prévue est annulée (Identity.lua)
    if key == "D" and n == 1 and ns.OnDirectoryChunk then ns:OnDirectoryChunk() end
    local p = pending[id]
    if not p or p.total ~= total or n == 1 then p = { total = total, parts = {} } pending[id] = p end
    p.parts[n] = chunk
    for k = 1, total do if not p.parts[k] then return end end
    pending[id] = nil
    local text = table.concat(p.parts)
    dbgLog("<", name, ("complete %s: %d characters in %d part(s)"):format(key, #text, total))
    dbgFrom(name, key)
    if key:match("^[WA]:") then
        applyShare(key, text, name, sender)
    elseif key == "S" then
        local sets = decodeSets(text)
        for _, s in ipairs(sets) do for _, id2 in pairs(s.g) do ns:ItemInfo(id2) end end
        store(name, "sets", sets)
        dbgData("<", name, ("equipment sets: %d"):format(#sets))
    elseif key:match("^T%d$") then
        local talents = ns.db.chars[name] and ns.db.chars[name].talents or {}
        talents[tonumber(key:sub(2))] = decodeSpec(text)
        store(name, "talents", talents)
        dbgData("<", name, ("talents spec %s: %s"):format(key:sub(2), specText(talents[tonumber(key:sub(2))])))
    elseif key == "D" and ns.OnDirectory then
        ns:OnDirectory(text, name, sender)
    elseif key:match("^C:") then
        -- recettes d'un métier (joueurs sans l'appli : l'exe d'un autre les relaie au serveur avec le reste du perso)
        local c = ns.db.chars[name] or {}
        c.recipes = type(c.recipes) == "table" and c.recipes or {}
        c.recipes[key:sub(3)] = decodeRecipes(text)
        c.recipesT = time()
        ns.db.chars[name] = c
        dbgLog("<", name, ("stored %d recipe(s) of %s"):format(#c.recipes[key:sub(3)], key:sub(3)))
        dbgData("<", name, ("recipes %s: %d"):format(key:sub(3), #c.recipes[key:sub(3)]))
    end
end

local function onMessage(msg, sender)
    -- identité Discord, appli, spés choisies, demandes d'infos (Identity.lua)
    if ns.OnIdentityMessage and ns:OnIdentityMessage(msg, sender) then
        local k, who = msg:match("^(%a)\t([^\t]+)")
        local label = ({ E = "Discord account and characters", K = "main / off spec choice", R = "sync request (players without the app)",
                         r = "sync request for one character", Y = "Discord directory request" })[k or ""]
        if label then dbgData("<", ((sender or ""):gsub("%-.*$", "")), label .. (k == "r" and (": " .. tostring(who)) or "")) end
        return
    end
    local kind, name, rest = msg:match("^(%a)\t([^\t]+)\t?(.*)$")
    -- « Sync full professions » : demande à un perso toutes ses recettes (seul un joueur avec l'addon Data et sans
    -- l'appli répond) ; « J » : il a fini (nombre de métiers envoyés, 0 = rien / pas concerné)
    local jk, jname, jrest = msg:match("^([jJ])\t([^\t]+)\t?(.*)$")
    if jk == "j" then
        local from = (sender or ""):gsub("%-.*$", "")
        dbgData("<", from, "full professions request for " .. jname)
        if jname == playerName() then
            if ns.light and not (ns.AppOn and ns:AppOn()) then
                sendRecipes(jname, true, function(n) enqueue("ALERT", ("J\t%s\t%d"):format(jname, n)) end)
            else
                enqueue("ALERT", ("J\t%s\t0"):format(jname))
            end
        end
        return
    elseif jk == "J" then
        dbgData("<", jname, ("full professions sync done: %s profession(s) sent"):format(jrest ~= "" and jrest or "0"))
        if ns.OnFullProfsDone then ns:OnFullProfsDone(jname) end
        return
    end
    if msg == "R" then
        dbgData("<", ((sender or ""):gsub("%-.*$", "")), "sync request (everyone resends their info)")
        if (sender or ""):match("^([^%-]+)") ~= UnitName("player") then ns:SendMyInfo(true) end
        return
    end
    if not kind then return end
    if kind == "Q" then
        -- phase de la guilde changée en jeu par un admin
        local ph = tonumber(rest)
        local nm = (sender or ""):gsub("%-", " ")
        if ph and ns:IsAdmin(name) and nm:match("^(%S+)") == name:match("^(%S+)") and name ~= playerName() then
            ns:SetPhase(ph, true)
            ns:LogReceived(name, ns.L("Phase") .. " " .. ph)
        end
        return
    end
    if kind == "U" then
        -- grouping d'un raid Main commencé par un officier : « event \t compo »
        local evId, compId = rest:match("^([^\t]*)\t([^\t]+)$")
        if compId and fromOfficer(name, sender) and name ~= playerName() and ns.GroupingReceived then ns:GroupingReceived(name, evId, compId) end
        return
    end
    if kind == "V" then
        -- grouping arrêté par un officier : « event »
        local evId = rest:match("^([^\t]*)$")
        if evId and fromOfficer(name, sender) and name ~= playerName() and ns.GroupingStopped then ns:GroupingStopped(evId) end
        return
    end
    if kind == "M" or kind == "F" then
        -- mini-carte poussée par un officier (raid / groupe) : compo, onglet, phase ; F (Force) = l'ouvre chez tous
        local cid, tabIdx, phIdx = rest:match("^([^\t]+)\t(%d+)\t(%d+)$")
        if cid and fromOfficer(name, sender) and ns.MapApplyPush then
            ns:MapApplyPush(cid, tabIdx, phIdx, kind == "F")
            ns:LogReceived(name, ns.L("Minimap"))
        end
        return
    end
    -- expéditeur : utilise l'addon (pastille orange / verte de Members)
    if kind == "P" or kind == "G" or kind == "X" then
        ns.addonLive = ns.addonLive or {}
        ns.addonLive[name] = true
    end
    if kind == "P" then
        local profs = {}
        for part in rest:gmatch("[^\t]+") do
            local n, r, m = part:match("^(.-):(%d+):(%d+)$")
            if n then profs[#profs + 1] = { n = n, r = tonumber(r), m = tonumber(m) } end
        end
        store(name, "profs", profs)
        dbgFrom(name, "P")
        dbgData("<", name, "professions: " .. profsText(profs))
    elseif kind == "G" then
        local gear = {}
        for slot, id in rest:gmatch("(%d+):(%d+)") do
            gear[tonumber(slot)] = tonumber(id)
            ns:ItemInfo(tonumber(id))
        end
        store(name, "gear", gear)
        dbgFrom(name, "G")
        local ng = 0
        for _ in pairs(gear) do ng = ng + 1 end
        dbgData("<", name, ("gear: %d item(s)"):format(ng))
    elseif kind == "X" then
        onChunk(name, rest, sender)
    end
    -- CPU / mémoire : un message reçu (équipement, talents… par morceaux, de toute la guilde) ne redessine plus
    -- Members à chaque fois (300 redessins en 2 min = 185 Mo de déchets) : un seul toutes les 5 s au plus
    if ns.membersShown and ns.RefreshSoon then ns:RefreshSoon(5) end
end

---------------------------------------------------------------------------
-- RCLootCouncil : RCLootCouncilLootDB.factionrealm[<faction - royaume>][<Nom-Royaume>] = { entrées }
---------------------------------------------------------------------------
-- Entrées triées du plus récent au plus ancien : { t, date, item, itemID, response, boss, instance }
function ns:LootHistory(name)
    local db = _G.RCLootCouncilLootDB
    local out = {}
    if type(db) ~= "table" or type(db.factionrealm) ~= "table" then return out, false end
    for _, players in pairs(db.factionrealm) do
        for key, entries in pairs(players) do
            if type(entries) == "table" and (key == name or key:match("^([^%-]+)") == name) then
                for _, e in ipairs(entries) do
                    local link = e.lootWon
                    local id = link and tonumber(link:match("item:(%d+)"))
                    out[#out + 1] = {
                        t = tonumber(tostring(e.id or ""):match("^(%d+)")) or 0, date = e.date, item = link, itemID = id,
                        response = e.response, boss = e.boss, instance = e.instance,
                    }
                end
            end
        end
    end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out, true
end

---------------------------------------------------------------------------
-- Diagnostic (/rp debug) : tout ce que le jeu répond, gardé dans GuildToolDB.debugLog (lisible après /reload)
---------------------------------------------------------------------------
local function vals(...)
    local t = {}
    for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
    return table.concat(t, ", ")
end

local function try(fn, ...)
    if type(fn) ~= "function" then return "MISSING" end
    local r = { pcall(fn, ...) }
    if not r[1] then return "ERROR " .. tostring(r[2]) end
    return vals(unpack(r, 2))
end

function ns:DebugDump()
    local log = {}
    local function add(...) log[#log + 1] = vals(...) end
    add("date", date("%d/%m/%Y %H:%M:%S"), "build", try(GetBuildInfo))
    add("UnitName", try(UnitName, "player"), "GetUnitName", try(GetUnitName, "player", true), "UnitFullName", try(UnitFullName, "player"))
    add("MyName", ns:MyName(), "IsInGuild", IsInGuild(), "guild members", try(GetNumGuildMembers), "class", try(UnitClass, "player"), "level", UnitLevel("player"))
    -- fonctions présentes sur ce client
    local apis = { "GetProfessions", "GetProfessionInfo", "GetNumSkillLines", "GetSkillLineInfo", "GetInventoryItemID", "GetItemInfo",
                   "GetNumTalentTabs", "GetTalentTabInfo", "GetNumTalents", "GetTalentInfo", "GetNumTalentGroups", "GetActiveTalentGroup",
                   "GetTradeSkillLine", "GetNumTradeSkills", "GetTradeSkillInfo", "GetCraftDisplaySkillLine", "GetNumCrafts", "GetCraftInfo" }
    local miss, have = {}, {}
    for _, k in ipairs(apis) do if type(_G[k]) == "function" then have[#have + 1] = k else miss[#miss + 1] = k end end
    add("API present", table.concat(have, " "))
    add("API missing", table.concat(miss, " "))
    local tables = {}
    for _, k in ipairs({ "C_Item", "C_EquipmentSet", "C_TradeSkillUI", "C_ClassTalents", "C_Traits", "C_SpecializationInfo", "C_SkillLine" }) do
        tables[#tables + 1] = k .. "=" .. type(_G[k])
    end
    add("tables", table.concat(tables, " "))
    -- métiers
    add("GetProfessions", try(GetProfessions))
    if GetNumSkillLines then
        local n = GetNumSkillLines()
        add("skill lines", n)
        for i = 1, math.min(n or 0, 40) do add("  skill " .. i, try(GetSkillLineInfo, i)) end
    end
    -- équipement
    for _, slot in ipairs(SLOTS) do
        local id = GetInventoryItemID and GetInventoryItemID("player", slot)
        if id then add("  slot " .. slot, id, "info", try(GetItemInfo, id)) end
    end
    -- sets
    local api = C_EquipmentSet
    if api and api.GetEquipmentSetIDs then
        local ids = api.GetEquipmentSetIDs() or {}
        add("equipment sets", #ids)
        for _, id in ipairs(ids) do add("  set " .. id, try(api.GetEquipmentSetInfo, id)) end
    else
        add("equipment sets", "C_EquipmentSet missing", "GetNumEquipmentSets", try(GetNumEquipmentSets))
    end
    -- talents
    add("talent groups", try(GetNumTalentGroups), "active", try(GetActiveTalentGroup), "tabs", try(GetNumTalentTabs))
    local S = C_SpecializationInfo or {}
    add("spec group", try(activeGroup), "num spec groups", try(S.GetNumSpecGroups), try(GetNumSpecGroups), "active config", try(C_ClassTalents and C_ClassTalents.GetActiveConfigID))
    local okT, tabs = pcall(traitTabs)
    if not okT then add("traits ERROR", tabs)
    elseif not tabs then add("traits", "none (talents not loaded yet?)")
    else for k, t in ipairs(tabs) do add("  trait tree " .. k, t.n, "talents", #t.t, "points", t.p) end end
    if GetNumTalentTabs then
        for tab = 1, GetNumTalentTabs() or 0 do
            add("  tab " .. tab, try(GetTalentTabInfo, tab), "talents", try(GetNumTalents, tab), "first", try(GetTalentInfo, tab, 1))
        end
    end
    -- recettes : dernier relevé à l'ouverture d'un métier
    add("recipes last scan", ns.db.debugRecipes or "never (no profession window event received)", "error", ns.db.debugErrors and ns.db.debugErrors.recipes)
    -- relevé normal, ses erreurs et ce qui a été stocké
    ns.commErrors = nil
    ns:UpdateMyInfo()
    for what, err in pairs(ns.commErrors or {}) do add("ERROR " .. what, err) end
    local c = ns.db.chars[ns:MyName()] or {}
    local function n(t) local k = 0 for _ in pairs(t or {}) do k = k + 1 end return k end
    add("stored under", ns:MyName(), "profs", n(c.profs), "gear", n(c.gear), "sets", n(c.sets), "talents", n(c.talents), "recipes", n(c.recipes))
    ns.db.debugLog = log
    return log
end

---------------------------------------------------------------------------
-- Événements
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
f:RegisterEvent("SKILL_LINES_CHANGED")
for _, ev in ipairs({ "EQUIPMENT_SETS_CHANGED", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_TALENT_UPDATE",
                     "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "CRAFT_SHOW", "CRAFT_UPDATE", "PLAYER_LEVEL_UP",
                     "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED", "TRAIT_CONFIG_UPDATED",
                     "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED" }) do
    pcall(f.RegisterEvent, f, ev) -- certains événements n'existent pas sur toutes les versions du jeu
end
f:SetScript("OnEvent", function(_, event, prefix, msg, _, sender)
    if event == "ADDON_LOADED" then
        -- fenêtre des talents du jeu chargée (à sa 1re ouverture) : surveillée
        if type(prefix) == "string" and (prefix:find("Talent") or prefix:find("PlayerSpells")) then hookTalentUI() end
        return
    elseif event == "PLAYER_LOGIN" then
        hookTalentUI()
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        -- infos du perso dès que le jeu les a chargées, puis envoi à la guilde
        C_Timer.After(5, function() if ns.db then ns:UpdateMyInfo() end end)
        C_Timer.After(15, function()
            if not ns.db then return end
            ns:SendMyInfo(true)
            if IsInGuild() then enqueue("ALERT", "R") end
        end)
    elseif event == "CHAT_MSG_ADDON" then
        -- message / expéditeur « secrets » (illisibles par l'addon) : ignorés
        if canaccessvalue and not (canaccessvalue(prefix) and canaccessvalue(msg) and canaccessvalue(sender)) then return end
        if prefix == PREFIX and ns.db then
            DBG.recv = DBG.recv + 1
            dbgLog("<", ((sender or ""):gsub("%-.*$", "")), msg)
            onMessage(msg, sender)
        end
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_UPDATE" or event == "TRADE_SKILL_LIST_UPDATE"
        or event == "TRADE_SKILL_DATA_SOURCE_CHANGED" then
        if not ns.db then return end
        if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs then
            -- les données arrivent par vagues : un relevé 0,5 s après le premier événement (sans repousser :
            -- des événements continus empêcheraient sinon tout relevé), puis un autre à la vague suivante
            if ns.recipePending then return end
            ns.recipePending = true
            C_Timer.After(0.5, function()
                ns.recipePending = nil
                local ok, prof, list = pcall(scanMainline)
                if ok then ns:StoreRecipes(prof, list) else ns.db.debugErrors = ns.db.debugErrors or {} ns.db.debugErrors.recipes = tostring(prof) end
            end)
        else
            ns:StoreRecipes(scanRecipes())
        end
    elseif event == "CRAFT_SHOW" or event == "CRAFT_UPDATE" then
        if ns.db then ns:StoreRecipes(scanCraft()) end
    elseif ns.db then
        -- équipement, métiers, talents ou spé modifiés : relevé 3 s après le DERNIER événement de la rafale (un
        -- changement de spé en envoie plusieurs pendant qu'il se fait), renvoi au plus toutes les 30 s
        if ns.infoTimer then ns.infoTimer:Cancel() end
        ns.infoTimer = C_Timer.NewTimer(3, function() ns.infoTimer = nil ns:SendMyInfo() end)
    end
end)


---------------------------------------------------------------------------
-- Fenêtre de diagnostic des données envoyées / reçues (/gt data debug, /gtdata debug)
---------------------------------------------------------------------------
-- tous les envois du préfixe (Comm.lua, Identity.lua…) : hook sécurisé (ne change rien à l'envoi)
if C_ChatInfo and C_ChatInfo.SendAddonMessage and hooksecurefunc then
    hooksecurefunc(C_ChatInfo, "SendAddonMessage", function(prefix, msg, chan, target)
        if prefix ~= PREFIX or not ns.db then return end
        DBG.sent = DBG.sent + 1
        dbgLog(">", (chan or "") .. (target and (" " .. target) or ""), msg)
    end)
end

-- une ligne lisible d'un message (texte brut raccourci, « | » doublé : pas de liens interprétés)
local function msgLine(x)
    local kind, name, rest = x:match("^(%a)\t([^\t]+)\t?(.*)$")
    local out
    if x == "R" or x:match("^R\t") then out = "R  sync request (everyone resends their info)"
    elseif kind == "X" then
        local key, n, total, chunk = rest:match("^([^\t]+)\t(%d+)/(%d+)\t(.*)$")
        out = ("X  %s  %s  part %s/%s (%d chars)"):format(name, key or "?", n or "?", total or "?", #(chunk or ""))
    elseif kind == "P" then out = ("P  %s  professions: %s"):format(name, (rest:gsub("\t", ", ")))
    elseif kind == "G" then
        local k = 0
        for _ in rest:gmatch("(%d+):(%d+)") do k = k + 1 end
        out = ("G  %s  gear: %d item(s)"):format(name, k)
    else out = x:sub(1, 160) end
    return (out:gsub("|", "||"))
end

function ns:DataDebugText()
    local L, me = {}, self:MyName() or "?"
    local function add(t) L[#L + 1] = t end
    local c = (self.db.chars or {})[me] or {}
    local function n(t) local k = 0 for _ in pairs(t or {}) do k = k + 1 end return k end
    local rec = 0
    for _, list in pairs(c.recipes or {}) do rec = rec + n(list) end
    add(("Me: %s · guild: %s · %s · hidden in the app: %s"):format(me, IsInGuild() and (GetGuildInfo("player") or "?") or "none",
        self.light and "Guild Tool Data addon" or "full Guild Tool addon", self:IsHidden(me) and "YES (nothing is sent)" or "no"))
    add(("My data: %d profession(s), %d item(s) worn, %d set(s), %d talent spec(s), %d recipe(s) in %d profession(s) · Discord: %s"):format(
        n(c.profs), n(c.gear), n(c.sets), n(c.talents), rec, n(c.recipes), tostring(self.MyTag and self:MyTag() or "?")))
    add(("Messages: %d sent, %d received this session · waiting to be sent: %d part(s) (about 1 per second) · refused by the game (sent again): %d"):format(
        DBG.sent, DBG.recv, queued(), DBG.refused or 0))
    add("")
    add("Received this session (complete data):")
    local names = {}
    for nm in pairs(DBG.from) do names[#names + 1] = nm end
    table.sort(names)
    for _, nm in ipairs(names) do
        local parts = {}
        for what, t in pairs(DBG.from[nm]) do parts[#parts + 1] = ("%s %s"):format(what, date("%H:%M:%S", t)) end
        table.sort(parts)
        add("  " .. nm .. ": " .. table.concat(parts, " · "))
    end
    if #names == 0 then add("  nothing yet") end
    add("")
    if DBG.view == "raw" then
        add("All messages (newest first; > sent, < received):")
        for i = #DBG.log, 1, -1 do
            local e = DBG.log[i]
            add(("%s %s %s  %s"):format(date("%H:%M:%S", e.t), e.d, e.w, msgLine(e.x)))
        end
    else
        add("Data, one line each (newest first; > sent by me, < received):")
        for i = #DBG.data, 1, -1 do
            local e = DBG.data[i]
            add(("%s %s %s  %s"):format(date("%H:%M:%S", e.t), e.d, e.w, (e.x:gsub("|", "||"))))
        end
        if #DBG.data == 0 then add("  nothing yet: « Ask everyone (sync) » asks every player to resend their info") end
    end
    return table.concat(L, "\n")
end

function ns:DataDebugRefresh()
    local w = self.dataDebugWin
    if not (w and w:IsShown()) or w.pending then return end
    w.pending = true
    C_Timer.After(0.4, function()
        w.pending = nil
        if w:IsShown() then w.edit:SetText(ns:DataDebugText()) end
    end)
end

function ns:DataDebug()
    if not self.db then return end
    local w = self.dataDebugWin
    if not w then
        local C = self.C or {}
        w = CreateFrame("Frame", "GuildToolDataDebug", UIParent)
        w:SetSize(820, 520)
        w:SetPoint("CENTER")
        w:SetFrameStrata("DIALOG")
        w:SetClampedToScreen(true)
        w:EnableMouse(true)
        w:SetMovable(true)
        w:RegisterForDrag("LeftButton")
        w:SetScript("OnDragStart", w.StartMoving)
        w:SetScript("OnDragStop", w.StopMovingOrSizing)
        tinsert(UISpecialFrames, "GuildToolDataDebug")
        ns.Fill(w, C.bg or { 0.12, 0.12, 0.14 }, 0.97)
        ns.Border(w, C.border or { 0.22, 0.23, 0.26 })
        local title = ns.Text(w, 13, 700, C.white or { 1, 1, 1 })
        title:SetPoint("TOPLEFT", 12, -10)
        title:SetText("Guild Tool · data sent / received")
        local close = ns.Button(w, "x", 26, 22)
        close:SetPoint("TOPRIGHT", -8, -6)
        close:SetScript("OnClick", function() w:Hide() end)
        local function btn(text, x, fn)
            local b = ns.Button(w, text, 130, 22)
            b:SetPoint("TOPLEFT", x, -32)
            b:SetScript("OnClick", fn)
            return b
        end
        btn("Send my info", 12, function() ns:SendMyInfo(true) end)
        btn("Ask everyone (sync)", 148, function() if IsInGuild() then enqueue("ALERT", "R") end end)
        btn("Sync full professions", 692, function() ns:SyncFullProfessions() end)
        btn("Clear the log", 284, function() wipe(DBG.log) wipe(DBG.from) wipe(DBG.data) ns:DataDebugRefresh() end)
        btn("Select all (Ctrl+C)", 420, function() w.edit:SetFocus() w.edit:HighlightText() end)
        -- vue : données ligne par ligne (par défaut) / tous les messages bruts
        local v = btn("View: data", 556, function(b)
            DBG.view = DBG.view == "raw" and "data" or "raw"
            b.label:SetText(DBG.view == "raw" and "View: all messages" or "View: data")
            w.edit:SetText(ns:DataDebugText())
        end)
        v:SetWidth(150)
        local sf = CreateFrame("ScrollFrame", nil, w, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 12, -62)
        sf:SetPoint("BOTTOMRIGHT", -30, 12)
        local e = CreateFrame("EditBox", nil, sf)
        e:SetMultiLine(true)
        e:SetAutoFocus(false)
        e:SetFontObject(ChatFontNormal)
        e:SetWidth(770)
        e:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
        sf:SetScrollChild(e)
        w.edit = e
        w:SetScript("OnShow", function() ns:DataDebugRefresh() end)
        w:Hide()      -- un cadre est visible dès sa création : caché, sinon le 1er appel le refermait aussitôt
        self.dataDebugWin = w
    end
    if w:IsShown() then w:Hide() return end
    w:Show()
    w.edit:SetText(self:DataDebugText())
end


---------------------------------------------------------------------------
-- « Sync full professions » (fenêtre /gt data debug) : un joueur à la fois parmi ceux qui utilisent l'addon sans
-- l'appli (connectés) ; suivant quand il répond « fini » (J) ou au bout de FULL_WAIT secondes
---------------------------------------------------------------------------
local FULL_WAIT = 120
local full = { list = {}, cur = nil, timer = nil }
local function fullNext()
    if full.timer then full.timer:Cancel() full.timer = nil end
    full.cur = table.remove(full.list, 1)
    if not full.cur then
        dbgData(">", playerName() or "", "full professions sync: finished")
        return
    end
    dbgData(">", playerName() or "", ("full professions sync: asking %s (%d more after)"):format(full.cur, #full.list))
    enqueue("ALERT", "j\t" .. full.cur)
    full.timer = C_Timer.NewTimer(FULL_WAIT, function()
        dbgData("<", full.cur or "", "full professions sync: no answer, next")
        full.timer = nil
        fullNext()
    end)
end
function ns:OnFullProfsDone(name)
    if full.cur and name == full.cur then fullNext() end
end
function ns:SyncFullProfessions()
    if not IsInGuild() then return end
    local me, list = playerName(), {}
    for name, r in pairs(self.db.roster or {}) do
        local live = (self.addonLive or {})[name]
        if name ~= me and r.on and live and not (self.exeLive or {})[name] then list[#list + 1] = name end
    end
    table.sort(list)
    full.list = list
    if #list == 0 then
        dbgData(">", me or "", "full professions sync: nobody online uses the addon without the app (« Ask everyone (sync) » first)")
        return
    end
    if full.cur then return end   -- déjà en cours : la nouvelle liste sera suivie
    fullNext()
end
