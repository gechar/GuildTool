-- GuildTool : onglet Loots > Bislist (LECTURE SEULE, modification dans l'appli) : même page que l'appli (web/bis.js) :
-- spés en haut (par classe, + Shockadin), poids des stats (EP) à gauche, au milieu le set choisi (sets de la phase du
-- sélecteur de Loots ; « All » = phase de la guilde) avec l'EP de chaque objet et le récap des stats, talents à droite.
-- Données : Import.lua « bisList » = { specs = { ["CLASSE:Spé"] = {ep, talents, sets, ph} }, stats = {objet: {stat:
-- valeur}}, items = {objet: {n, q, ic}} } (exe _bis_game).
local _, ns = ...
local C = ns.C
local L = function(...) return ns.L(...) end
local PAD, SLOT = 10, 38

local SPEC_ICON = {
    ["WARRIOR:Protection"] = "ability_warrior_defensivestance", ["WARRIOR:Arms"] = "ability_warrior_savageblow", ["WARRIOR:Fury"] = "ability_warrior_innerrage",
    ["PALADIN:Holy"] = "spell_holy_holybolt", ["PALADIN:Protection"] = "spell_holy_devotionaura", ["PALADIN:Retribution"] = "spell_holy_auraoflight",
    ["PALADIN:Shockadin"] = "spell_holy_searinglight",
    ["DRUID:Restoration"] = "spell_nature_healingtouch", ["DRUID:Guardian"] = "ability_racial_bearform", ["DRUID:Feral"] = "ability_druid_catform", ["DRUID:Balance"] = "spell_nature_starfall",
    ["PRIEST:Holy"] = "spell_holy_guardianspirit", ["PRIEST:Discipline"] = "spell_holy_wordfortitude", ["PRIEST:Shadow"] = "spell_shadow_shadowwordpain",
    ["SHAMAN:Restoration"] = "spell_nature_magicimmunity", ["SHAMAN:Enhancement"] = "spell_nature_lightningshield", ["SHAMAN:Elemental"] = "spell_nature_lightning",
    ["ROGUE:Combat"] = "ability_backstab", ["ROGUE:Assassination"] = "ability_rogue_eviscerate", ["ROGUE:Subtlety"] = "ability_stealth",
    ["HUNTER:Marksmanship"] = "ability_marksmanship", ["HUNTER:Survival"] = "ability_hunter_swiftstrike", ["HUNTER:Beastmastery"] = "ability_hunter_beasttaming",
    ["MAGE:Frost"] = "spell_frost_frostbolt02", ["MAGE:Fire"] = "spell_fire_firebolt02", ["MAGE:Arcane"] = "spell_holy_magicalsentry",
    ["WARLOCK:Affliction"] = "spell_shadow_deathcoil", ["WARLOCK:Destruction"] = "spell_shadow_rainoffire", ["WARLOCK:Demonology"] = "spell_shadow_metamorphosis",
}
-- poids des stats (noms de Pawn) = BIS_EP_STATS (bis.js)
local EP_STATS = {
    { "Strength", "Strength" }, { "Agility", "Agility" }, { "Stamina", "Stamina" }, { "Intellect", "Intellect" }, { "Spirit", "Spirit" },
    { "Ap", "Attack power" }, { "Rap", "Ranged attack power" }, { "HitRating", "Hit" }, { "CritRating", "Crit" }, { "HasteRating", "Haste" },
    { "ExpertiseRating", "Expertise" }, { "SpellDamage", "Spell power" }, { "Healing", "Heal power" }, { "SpellHitRating", "Spell hit" },
    { "SpellCritRating", "Spell crit" }, { "Mp5", "Mp5" }, { "MeleeDps", "Melee DPS" }, { "RangedDps", "Ranged DPS" }, { "Armor", "Armor" },
    { "FireResistance", "Fire resistance" }, { "NatureResistance", "Nature resistance" }, { "FrostResistance", "Frost resistance" },
    { "ShadowResistance", "Shadow resistance" }, { "ArcaneResistance", "Arcane resistance" },
}
local SLOT_NAME = { [1] = "Head", [2] = "Neck", [3] = "Shoulder", [15] = "Back", [5] = "Chest", [9] = "Wrist", [10] = "Hands", [6] = "Waist",
    [7] = "Legs", [8] = "Feet", [11] = "Finger", [12] = "Finger", [13] = "Trinket", [14] = "Trinket", [16] = "Main Hand", [17] = "Off Hand", [18] = "Ranged" }

-- ---------------------------------------------------------------- calculs (= bis.js)
local function specList()
    local out = {}
    for _, cls in ipairs(ns.CLASS_ORDER) do
        for _, s in ipairs(ns.SPECS[cls] or {}) do out[#out + 1] = { cls = cls, spec = s[1], role = s[2], key = cls .. ":" .. s[1] } end
        if cls == "PALADIN" then out[#out + 1] = { cls = cls, spec = "Shockadin", role = "Healer", key = "PALADIN:Shockadin" } end
    end
    return out
end
local function physical(x) return x.cls == "HUNTER" or x.role == "Tank" or x.role == "Melee" end
local function fmt(v)
    v = math.floor(v * 10 + 0.5) / 10
    return v == math.floor(v) and tostring(math.floor(v)) or ("%.1f"):format(v)
end
local function bl() return ns.db.bisList or {} end
local function itemStats(id) return (bl().stats or {})[tostring(id)] end
local function itemEP(id, ep)
    local s = itemStats(id)
    if not s or not ep or not next(ep) then return nil end
    local t = 0
    for k, v in pairs(s) do t = t + (tonumber(ep[k]) or 0) * v end
    return t
end

-- phase : celle du sélecteur de Loots, « All » = phase de la guilde (0…) ; sets de la phase, sinon de la précédente
-- qui en a, sinon les anciens sets communs
local function curPhase()
    if ns.lootPhase then return ns.lootPhase - 1 end
    return math.max(0, math.min((ns.db.ui.phase or 1) - 1, #ns.PHASES - 1))
end
local function phaseSets(d, p)
    local ph = d.ph or {}
    for i = p, 0, -1 do
        local l = ph[tostring(i)] or ph[i]
        if type(l) == "table" and #l > 0 then return l end
    end
    if type(d.sets) == "table" and #d.sets > 0 then return d.sets end
    return { { n = "Bis", g = {} } }
end
local function setName(sets, i)
    if sets[i].c then return sets[i].n ~= "" and sets[i].n or "Bis" end
    local k = 0
    for j = 1, i - 1 do if not sets[j].c then k = k + 1 end end
    return k > 0 and ("Bis " .. (k + 1)) or "Bis"
end

-- buffs de raid (rangs max) selon le rôle
local function buffs(x)
    local phys, mana = physical(x), x.cls ~= "WARRIOR" and x.cls ~= "ROGUE"
    local b = { flat = { Strength = 16, Agility = 16, Stamina = 16 + 70, Intellect = 16, Spirit = 16 }, kings = 0.1, ap = 0, crit = 0, scrit = 0,
        names = { "Mark of the Wild", "Fortitude", "Blessing of Kings" } }
    local function add(...) for _, n in ipairs({ ... }) do b.names[#b.names + 1] = n end end
    if mana then b.flat.Intellect = b.flat.Intellect + 31 add("Arcane Intellect") end
    if phys then
        b.flat.Strength, b.flat.Agility = b.flat.Strength + 77, b.flat.Agility + 77
        b.ap, b.crit = b.ap + 222 + 290 + 100, b.crit + 3
        add("Blessing of Might", "Battle Shout", "Strength of Earth", "Grace of Air", "Trueshot Aura", "Leader of the Pack")
    else
        b.flat.Spirit = b.flat.Spirit + 40
        add("Divine Spirit", "Blessing of Wisdom")
        if x.role == "Ranged" then b.scrit = b.scrit + 3 add("Moonkin Aura") end
    end
    return b
end
-- talents passifs qui changent les stats (= BIS_TALENT_FX) ; p* = % de l'attribut
local TALENT_FX = {
    ["Cruelty"] = { crit = 1 }, ["Malice"] = { crit = 1 }, ["Conviction"] = { crit = 2, scrit = 2 }, ["Thundering Strikes"] = { crit = 1, scrit = 1 },
    ["Lethal Attacks"] = { crit = 1 }, ["Nature's Majesty"] = { crit = 2, scrit = 2 }, ["Sharpened Claws"] = { crit = 3 },
    ["Precision"] = { hit = 1 }, ["MAGE:Precision"] = { shit = 2 }, ["Surefooted"] = { hit = 1 }, ["Tidal Focus"] = { hit = 1, shit = 1 }, ["Nature's Reach"] = { shit = 2 },
    ["Divine Strength"] = { pStrength = 2 }, ["Divine Intellect"] = { pIntellect = 2 }, ["Heart of the Wild"] = { pIntellect = 2 }, ["HUNTER:Lightning Reflexes"] = { pAgility = 3 },
    ["Arcane Mind"] = { pIntellect = 2 }, ["Mental Strength"] = { pIntellect = 2 }, ["Ancestral Knowledge"] = { pIntellect = 2 }, ["Living Spirit"] = { pSpirit = 5 },
    ["Demonic Embrace"] = { pStamina = 3 }, ["SHAMAN:Toughness"] = { pStamina = 2 }, ["Arcane Instability"] = { scrit = 1 }, ["Tidal Mastery"] = { scrit = 1 },
    ["Suppression"] = { shit = 1 }, ["Shadow Focus"] = { shit = 1 }, ["Spiritual Guidance"] = { sg = 5 },
}
local function spellName(s)
    if C_Spell and C_Spell.GetSpellInfo then local i = C_Spell.GetSpellInfo(tonumber(s)) return i and i.name end
    return GetSpellInfo and GetSpellInfo(tonumber(s))
end
local function talentFx(cls, tals)
    local fx = {}
    for s, r in pairs(tals or {}) do
        local n = spellName(s)
        local e = n and (TALENT_FX[cls .. ":" .. n] or TALENT_FX[n])
        r = tonumber(r) or 0
        if e and r > 0 then for k, v in pairs(e) do fx[k] = (fx[k] or 0) + v * r end end
    end
    return fx
end
local AGI_CRIT = { WARRIOR = 20, PALADIN = 20, SHAMAN = 20, DRUID = 20, ROGUE = 29, HUNTER = 53 }
local INT_SCRIT = { MAGE = 59.5, PRIEST = 59.5, WARLOCK = 60.6, DRUID = 60, SHAMAN = 59.5, PALADIN = 29.5 }
local AP_STR = { WARRIOR = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2 }
-- récap : objets + buffs de raid + talents passifs (+ conversions de la classe), sans les stats de base ni les bonus de set
local function recap(x, set, tals)
    local g = {}
    for _, id in pairs(set.g or {}) do
        for k, v in pairs(itemStats(id) or {}) do g[k] = (g[k] or 0) + v end
    end
    local b, fx = buffs(x), talentFx(x.cls, tals)
    local function attr(k) return ((g[k] or 0) + (b.flat[k] or 0)) * (1 + (fx["p" .. k] or 0) / 100) * (1 + b.kings) end
    local str, agi, int, spi = attr("Strength"), attr("Agility"), attr("Intellect"), attr("Spirit")
    local hunter = x.cls == "HUNTER"
    local apAgi = (x.cls == "ROGUE" or x.cls == "DRUID") and 1 or (hunter and 2 or 0)
    local ap = (g.Ap or 0) + (hunter and (g.Rap or 0) or 0) + b.ap + (hunter and 0 or str * (AP_STR[x.cls] or 1)) + agi * apAgi
    local crit = (g.CritRating or 0) + (AGI_CRIT[x.cls] and agi / AGI_CRIT[x.cls] or 0) + (fx.crit or 0) + b.crit
    local scrit = (g.SpellCritRating or 0) + (INT_SCRIT[x.cls] and int / INT_SCRIT[x.cls] or 0) + (fx.scrit or 0) + b.scrit
    local hit, shit = (g.HitRating or 0) + (fx.hit or 0), (g.SpellHitRating or 0) + (fx.shit or 0)
    local sg = spi * (fx.sg or 0) / 100
    local phys = physical(x)
    return b.names, {
        { "Stamina", attr("Stamina") }, { "Strength", str }, { "Agility", agi }, { "Intellect", int }, { "Spirit", spi },
        { "Crit", phys and crit or scrit, "%", phys and scrit or crit }, { "Hit", phys and hit or shit, "%", phys and shit or hit },
        { "Haste", g.HasteRating or 0, "%" }, { "Expertise", g.ExpertiseRating or 0, "%" },
        { "Attack power", ap }, { "Spell power", (g.SpellDamage or 0) + sg }, { "Heal power", (g.Healing or 0) + sg },
    }
end

-- objet : nom / qualité / icône de l'exe, sinon du jeu
local GetItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
local GetItemIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
local function itemLook(id)
    local it = (bl().items or {})[tostring(id)]
    local name, _, q, _, _, _, _, _, _, icon = GetItemInfo(id)
    local ic = it and it.ic and it.ic ~= "" and ("Interface\\Icons\\" .. it.ic) or icon or GetItemIcon(id)
    return (it and it.n) or name, (it and it.q) or q, ic
end

-- ---------------------------------------------------------------- page
local function panel(parent)
    local f = CreateFrame("Frame", nil, parent)
    ns.LootLookFill(f, C.panel, 0.9)     -- Frames opac/blur de l'onglet Loots
    ns.Border(f, C.border)
    return f
end

function ns:CreateLootsBis(page)
    local v = CreateFrame("Frame", nil, page)
    v:SetPoint("TOPLEFT", PAD, -PAD)
    v:SetPoint("BOTTOMRIGHT", -PAD, PAD)
    v:Hide()
    self.lootsBis = v
    -- spés (par classe) ; le choix est gardé dans ui.bisSpec (comme l'appli)
    v.specs = {}
    for _, x in ipairs(specList()) do
        local b = CreateFrame("Button", nil, v)
        b:SetSize(28, 28)
        b.qbg = b:CreateTexture(nil, "BACKGROUND")
        b.qbg:SetAllPoints()
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetPoint("TOPLEFT", 2, -2)
        b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
        b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        b.x = x
        b:SetScript("OnClick", function() ns.db.ui.bisSpec, ns.db.ui.bisSet = x.key, 1 ns:RefreshLootsBis() end)
        b:SetScript("OnEnter", function(f)
            ns.TipOwner(f) GameTooltip:SetText(L(x.spec) .. " " .. L(ns.CLASS_NAME[x.cls] or x.cls), 1, 1, 1) GameTooltip:Show()
            f.tex:SetAlpha(1)
        end)
        b:SetScript("OnLeave", function(f) GameTooltip:Hide() ns:RefreshLootsBis() end)
        v.specs[#v.specs + 1] = b
    end
    -- poids des stats (gauche)
    v.eps = panel(v)
    v.eps:SetPoint("TOPLEFT", 0, -40)
    v.eps:SetSize(200, 10)
    v.eps.title = ns.Text(v.eps, 10, 700, C.mute)
    v.eps.title:SetPoint("TOPLEFT", 10, -10)
    v.eps.rows = {}
    -- centre : set + équipement + récap
    v.mid = panel(v)
    v.mid:SetPoint("TOPLEFT", v.eps, "TOPRIGHT", 10, 0)
    v.mid:SetSize(2 * SLOT + 230 + 40, 10)
    v.setBtn = ns.Dropdown(v.mid, L("Set"), 200, function() return ns:LootsBisSetMenu() end)
    v.setBtn:SetPoint("TOPLEFT", 10, -10)
    v.phase = ns.Text(v.mid, 10, 600, C.mute)
    v.phase:SetPoint("LEFT", v.setBtn, "RIGHT", 10, 0)
    v.slots = {}
    for _, slot in ipairs(ns.GEAR_SLOTS) do
        if slot ~= 4 and slot ~= 19 then
            local b = CreateFrame("Button", nil, v.mid)
            b:SetSize(SLOT, SLOT)
            b.qbg = b:CreateTexture(nil, "BACKGROUND")
            b.qbg:SetAllPoints()
            b.tex = b:CreateTexture(nil, "ARTWORK")
            b.tex:SetPoint("TOPLEFT", 1, -1)
            b.tex:SetPoint("BOTTOMRIGHT", -1, 1)
            b.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
            b.ep = ns.Text(b, 9.5, 700, C.white, "OVERLAY")
            b.ep:SetPoint("BOTTOMRIGHT", -1, 1)
            b.ep:SetShadowColor(0, 0, 0, 1)
            b.ep:SetShadowOffset(1, -1)
            b.slot = slot
            b:SetScript("OnEnter", function(f)
                ns.TipOwner(f)
                if f.itemID then GameTooltip:SetItemByID(f.itemID) else GameTooltip:SetText(L(SLOT_NAME[slot] or "?"), 1, 1, 1) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", GameTooltip_Hide)
            v.slots[slot] = b
        end
    end
    v.recap = CreateFrame("Frame", nil, v.mid)
    v.recap:EnableMouse(true)
    v.recap:SetScript("OnEnter", function(f)
        ns.TipOwner(f)
        GameTooltip:SetText(L("Stats of the set"), 1, 1, 1)
        GameTooltip:AddLine(L("Gear, raid buffs and passive talents; no base stats of the character, no set bonuses."), 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(table.concat(f.buffs or {}, ", "), 0.6, 0.6, 0.65, true)
        GameTooltip:Show()
    end)
    v.recap:SetScript("OnLeave", GameTooltip_Hide)
    v.recap.rows = {}
    v.note = ns.Text(v.mid, 10, 500, C.mute)
    v.note:SetJustifyH("CENTER")
    -- talents (droite)
    v.tal = panel(v)
    v.tal:SetPoint("TOPLEFT", v.mid, "TOPRIGHT", 10, 0)
    v.tal:SetSize(300, 10)
    local t = CreateFrame("Frame", nil, v.tal)
    t:SetPoint("TOPLEFT", 10, -10)
    t:SetPoint("BOTTOMRIGHT", -10, 10)
    t.cells, t.heads, t.trees = {}, {}, {}
    v.tal.t = t
    v.tal.head = ns.Text(v.tal, 10, 700, C.mute)
    v.tal.head:SetPoint("TOPLEFT", 10, -10)
    v.tal.sub = ns.Text(v.tal, 10, 500, C.mute)
    v.tal.sub:SetPoint("LEFT", v.tal.head, "RIGHT", 12, 0)
    v.empty = ns.Text(v, 11, 500, C.mute)
    v.empty:SetPoint("TOPLEFT", v.eps, "BOTTOMLEFT", 2, -12)
    v.empty:SetJustifyH("LEFT")
end

-- spé et set affichés
function ns:LootsBisCur()
    local specs = specList()
    local x = specs[1]
    for _, s in ipairs(specs) do if s.key == self.db.ui.bisSpec then x = s end end
    local d = (bl().specs or {})[x.key] or {}
    local sets = phaseSets(d, curPhase())
    local si = math.max(1, math.min(#sets, self.db.ui.bisSet or 1))
    return x, d, sets, si
end

function ns:LootsBisSetMenu()
    local _, _, sets, si = self:LootsBisCur()
    local items = {}
    for i = 1, #sets do
        items[i] = { text = setName(sets, i), checked = i == si, func = function() ns.db.ui.bisSet = i ns:RefreshLootsBis() end }
    end
    return items
end

local function epRow(p, i)
    local r = p.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, p)
    r:SetSize(180, 18)
    r.name = ns.Text(r, 11.5, 500)
    r.name:SetPoint("LEFT", 0, 0)
    r.val = ns.Text(r, 11.5, 700)
    r.val:SetPoint("RIGHT", 0, 0)
    p.rows[i] = r
    return r
end

function ns:RefreshLootsBis()
    local v = self.lootsBis
    if not v then return end
    local x, d, sets, si = self:LootsBisCur()
    local set, ep = sets[si], d.ep or {}
    -- spés : rangées par classe (écart entre deux classes), choisie = cadre de la couleur de la classe
    local px, last = 0, nil
    for _, b in ipairs(v.specs) do
        if last and last ~= b.x.cls then px = px + 10 end
        last = b.x.cls
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", px, 0)
        px = px + 31
        local on = b.x.key == x.key
        local ic = b.x.spec ~= "Shockadin" and ns:SpecIcon({ class = b.x.cls }, b.x.spec)
        b.tex:SetTexture(ic or ("Interface\\Icons\\" .. (SPEC_ICON[b.x.key] or "inv_misc_questionmark")))
        local cc = ns.ClassColor(b.x.cls)
        b.qbg:SetColorTexture(cc[1], cc[2], cc[3], on and 1 or 0.25)
        b.tex:SetAlpha((on or b:IsMouseOver()) and 1 or 0.55)
        b.tex:SetDesaturated(not on and not b:IsMouseOver())
    end
    -- poids (seulement ceux qui ont une valeur)
    ns.SetFont(v.eps.title, 10, 700)
    v.eps.title:SetText(strupper(L("Stat weights (EP)")))
    local n = 0
    local known = {}
    local function addRow(k, label)
        local val = tonumber(ep[k])
        if not val or val == 0 then return end
        n = n + 1
        local r = epRow(v.eps, n)
        r:SetPoint("TOPLEFT", 10, -30 - (n - 1) * 19)
        ns.SetFont(r.name, 11.5, 500) ns.SetFont(r.val, 11.5, 700)
        r.name:SetText(L(label))
        r.name:SetTextColor(C.text[1], C.text[2], C.text[3])
        r.val:SetText(tostring(val))
        r:Show()
    end
    for _, s in ipairs(EP_STATS) do known[s[1]] = true addRow(s[1], s[2]) end
    for k in pairs(ep) do if not known[k] then addRow(k, k) end end
    for i = n + 1, #v.eps.rows do v.eps.rows[i]:Hide() end
    if n == 0 then
        local r = epRow(v.eps, 1)
        r:SetPoint("TOPLEFT", 10, -30)
        r.name:SetText(L("No weights yet."))
        r.name:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
        r.val:SetText("")
        r:Show()
        n = 1
    end
    v.eps:SetHeight(30 + n * 19 + 10)
    -- set choisi, phase
    ns.SetFont(v.setBtn.value, 12, 500)
    v.setBtn.value:SetText(setName(sets, si))
    local p = curPhase() + 1
    local ph = ns.PHASES[p]
    ns.SetFont(v.phase, 10, 600)
    v.phase:SetText(ph and (ph.name or (L("Phase") .. " " .. p)) or "")
    -- équipement : colonne gauche, récap au milieu, colonne droite, armes en bas
    local top, step = -46, SLOT + 4
    local leftX, recapW = 10, 230
    local rightX = leftX + SLOT + 10 + recapW + 10
    local left = {}
    for _, s in ipairs(ns.GEAR_LEFT) do if s ~= 4 and s ~= 19 then left[#left + 1] = s end end
    local pos = {}
    for i, s in ipairs(left) do pos[s] = { leftX, top - (i - 1) * step } end
    for i, s in ipairs(ns.GEAR_RIGHT) do pos[s] = { rightX, top - (i - 1) * step } end
    local rows = math.max(#left, #ns.GEAR_RIGHT)
    local bx = (rightX + SLOT + leftX) / 2 - (3 * step - 4) / 2
    for i, s in ipairs(ns.GEAR_BOTTOM) do pos[s] = { bx + (i - 1) * step, top - rows * step - 6 } end
    local total, filled = 0, 0
    for slot, b in pairs(v.slots) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", pos[slot][1], pos[slot][2])
        local id = set.g and (set.g[tostring(slot)] or set.g[slot])
        id = tonumber(id)
        b.itemID = id
        if id then
            filled = filled + 1
            local _, q, icon = itemLook(id)
            b.tex:SetTexture(icon or 134400)
            b.tex:SetAlpha(1)
            local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[tonumber(q)]
            b.qbg:SetColorTexture(c and c.r or 0.22, c and c.g or 0.23, c and c.b or 0.26, 1)
            local e = itemEP(id, ep)
            if e then total = total + e end
            ns.SetFont(b.ep, 9.5, 700)
            b.ep:SetText(e and e ~= 0 and fmt(e) or "")
        else
            b.tex:SetTexture(134400)
            b.tex:SetAlpha(0.15)
            b.qbg:SetColorTexture(0.22, 0.23, 0.26, 1)
            b.ep:SetText("")
        end
    end
    -- récap des stats (+ EP total)
    local tals = (set.own and set.talents) or d.talents or {}
    local names, rc = recap(x, set, tals)
    v.recap.buffs = {}
    for i, nm in ipairs(names) do v.recap.buffs[i] = L(nm) end
    v.recap:ClearAllPoints()
    v.recap:SetPoint("TOPLEFT", leftX + SLOT + 10, top)
    v.recap:SetSize(recapW, rows * step - 4)
    rc[#rc + 1] = { "EP", total, nil, nil, true }
    for i, row in ipairs(rc) do
        local r = v.recap.rows[i]
        if not r then
            r = CreateFrame("Frame", nil, v.recap)
            r:SetSize(recapW - 16, 18)
            r.name = ns.Text(r, 11, 500, C.mute)
            r.name:SetPoint("LEFT", 0, 0)
            r.val = ns.Text(r, 11.5, 700)
            r.val:SetPoint("RIGHT", 0, 0)
            v.recap.rows[i] = r
        end
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 8, -4 - (i - 1) * 19 - (row[5] and 8 or 0))
        ns.SetFont(r.name, 11, row[5] and 700 or 500) ns.SetFont(r.val, row[5] and 13 or 11.5, 700)
        r.name:SetText(L(row[1]))
        local txt = fmt(row[2]) .. (row[3] or "")
        if row[4] and row[4] ~= 0 then txt = txt .. "  |cff9a9ea9(" .. fmt(row[4]) .. (row[3] or "") .. ")|r" end
        r.val:SetText(txt)
        local c = row[5] and C.hl or C.text
        r.val:SetTextColor(c[1], c[2], c[3])
        r:Show()
    end
    for i = #rc + 1, #v.recap.rows do v.recap.rows[i]:Hide() end
    local midH = -top + rows * step + 6 + SLOT + 12
    ns.SetFont(v.note, 10, 500)
    v.note:ClearAllPoints()
    v.note:SetPoint("TOP", v.mid, "TOPLEFT", (rightX + SLOT + 10) / 2, -midH)
    v.note:SetText(L("Read only: edit the Bislist in the Guild Tool app."))
    v.mid:SetSize(rightX + SLOT + 10, midH + 24)
    -- talents du set (les siens s'il en a, sinon ceux de la spé)
    local t = v.tal.t
    local tabs = ns.TalentTabsFrom(x.cls, tals)
    local tw, th, cells = 0, 0, 0
    if tabs and ns.DrawTalentTrees then tw, th, cells = ns.DrawTalentTrees(t, x.cls, tabs, -22) end
    local pts = 0
    for _, r in pairs(tals) do pts = pts + (tonumber(r) or 0) end
    ns.SetFont(v.tal.head, 10, 700)
    v.tal.head:SetText(strupper(L("Talents")) .. "  |cffffd27a" .. pts .. " / 51|r")
    ns.SetFont(v.tal.sub, 10, 500)
    v.tal.sub:SetText(set.own and L("Own talents for this set") or L("Default talents of the spec"))
    v.tal:SetSize(math.max(300, tw + 20), (th > 0 and (22 + th) or 30) + 20)
    -- rien dans la Bislist de la guilde (exe pas encore passé)
    ns.SetFont(v.empty, 11, 500)
    v.empty:SetText(next(bl().specs or {}) and "" or L("No Bislist yet: open Guild Tool (app) and Sync."))
end
