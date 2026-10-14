-- GuildTool : autofill d'un onglet (miroir exact de Bridge/web/autofill.js)
-- 1. nombre de compos remplies : on en retire tant qu'il manque tanks/heals ou plus de 10 % des effectifs
-- 2. sélection : tanks et heals requis d'abord, puis le reste par statut (Signed > Late > Tentative > Bench)
-- 3. répartition équitable, buffs de raid prioritaires : Salvation > Kings (paladins), puis Windfury (chamans)
-- 4. dans chaque compo, groupes : mêlées autour d'un chaman, casters et heals dans les autres groupes
local _, ns = ...

local TANKS = 2
local HEALS = { [10] = 2, [20] = 4, [40] = 8 }
local STATUS = { primary = 0, late = 1, tentative = 2, bench = 3 }

-- comparaison lexicographique de deux listes de nombres
local function less(a, b)
    for i = 1, #a do
        if a[i] ~= b[i] then return a[i] < b[i] end
    end
    return false
end

-- tri stable : l'ordre d'origine départage
local function stableSort(list, key)
    local idx = {}
    for i, u in ipairs(list) do idx[u] = i end
    table.sort(list, function(a, b)
        local ka, kb = key(a), key(b)
        if ka ~= kb then return ka < kb end
        return idx[a] < idx[b]
    end)
end

local function filter(list, f)
    local out = {}
    for _, u in ipairs(list) do if f(u) then out[#out + 1] = u end end
    return out
end

local function roleKey(u)
    if u.role == "Tank" then return "Tank" elseif u.role == "Healer" then return "Healer" end
    return "Dps"
end

-- Ordre de distribution : tanks, paladins, chamans (Enhancement d'abord), heals, fournisseurs de buffs de raid, dps
local function phase(u)
    if u.role == "Tank" then return 0 end
    if u.class == "PALADIN" then return 10 end
    if u.class == "SHAMAN" then return u.spec == "Enhancement" and 20 or 21 end
    if u.role == "Healer" then return 30 end
    if u.class == "DRUID" or u.class == "MAGE" or u.class == "PRIEST" then return 40 end
    if ns.IsMelee(u) then return 50 end
    return 60
end

-- rotation d'une liste de groupes (i commence à 0)
local function rot(list, i)
    local out, n = {}, #list
    for k = 0, n - 1 do out[#out + 1] = list[((i + k) % n) + 1] end
    return out
end

-- Place les membres d'une compo dans ses groupes ; retourne { [slot] = unité }
local function groupsOf(members, size)
    local G = size / 5
    local groups = {}
    for g = 1, G do groups[g] = {} end
    local function put(g, u)
        if #groups[g] < 5 then groups[g][#groups[g] + 1] = u return true end
        return false
    end
    local function putPref(u, prefs)
        for _, g in ipairs(prefs) do if put(g, u) then return end end
        for g = 1, G do if put(g, u) then return end end
    end

    local shamans = filter(members, function(u) return u.class == "SHAMAN" end)
    stableSort(shamans, function(u) return u.spec == "Enhancement" and 0 or 1 end)
    local melee = filter(members, ns.IsMelee)
    stableSort(melee, function(u) return u.class == "WARRIOR" and 0 or u.class == "DRUID" and 1 or 2 end)
    local hunters = filter(members, function(u) return u.class == "HUNTER" end)
    local healers = filter(members, function(u) return u.role == "Healer" and u.class ~= "SHAMAN" end)
    local rest = filter(members, function(u)
        return u.class ~= "SHAMAN" and not ns.IsMelee(u) and u.class ~= "HUNTER" and not (u.role == "Healer")
    end)

    local mg = #melee > 0 and math.min(G, math.ceil(#melee / 4)) or 0
    local meleeGroups, otherGroups, allPref = {}, {}, {}
    for g = 1, G do
        if g <= mg then meleeGroups[#meleeGroups + 1] = g else otherGroups[#otherGroups + 1] = g end
    end
    for _, g in ipairs(meleeGroups) do allPref[#allPref + 1] = g end
    for _, g in ipairs(otherGroups) do allPref[#allPref + 1] = g end

    for _, g in ipairs(meleeGroups) do
        if #shamans > 0 then put(g, table.remove(shamans, 1)) end
    end
    for i, u in ipairs(melee) do putPref(u, rot(meleeGroups, i - 1)) end
    for _, u in ipairs(hunters) do putPref(u, allPref) end
    for _, g in ipairs(otherGroups) do
        if #shamans > 0 then put(g, table.remove(shamans, 1)) end
    end
    for _, u in ipairs(healers) do
        local order = {}
        for g = 1, G do if #groups[g] < 5 then order[#order + 1] = g end end
        local function healCount(g) return #filter(groups[g], function(m) return m.role == "Healer" end) end
        table.sort(order, function(a, b)
            local ha, hb = healCount(a), healCount(b)
            if ha ~= hb then return ha < hb end
            local ma, mb = a <= mg and 1 or 0, b <= mg and 1 or 0
            if ma ~= mb then return ma < mb end
            return a < b
        end)
        putPref(u, order)
    end
    for i, u in ipairs(rest) do putPref(u, rot(otherGroups, i - 1)) end
    for _, u in ipairs(shamans) do putPref(u, otherGroups) end

    local slots = {}
    for g, list in ipairs(groups) do
        for k, u in ipairs(list) do slots[(g - 1) * 5 + k] = u end
    end
    return slots
end

function ns.AutofillPlan(candidates, size, nComps)
    local hReq = HEALS[size]
    local units = {}
    for i, u in ipairs(candidates) do units[i] = u end
    stableSort(units, function(u) return STATUS[u.status or ""] or 0 end)
    local tanks = filter(units, function(u) return u.role == "Tank" end)
    local heals = filter(units, function(u) return u.role == "Healer" end)
    local k = math.max(1, nComps)
    while k > 1 and (#units < math.ceil(k * size * 0.9) or #tanks < TANKS * k or #heals < hReq * k) do k = k - 1 end

    local cap, chosen, used = k * size, {}, {}
    local function take(list, n)
        for _, u in ipairs(list) do
            if n <= 0 or #chosen >= cap then return end
            if not used[u] then used[u] = true chosen[#chosen + 1] = u n = n - 1 end
        end
    end
    take(tanks, TANKS * k)
    take(heals, hReq * k)
    take(filter(units, function(u) return roleKey(u) == "Dps" end), cap) -- les dps avant les tanks/heals en surplus
    take(units, cap)

    local comps = {}
    for i = 1, k do comps[i] = {} end
    local roleCap = { Tank = TANKS, Healer = hReq, Dps = size - TANKS - hReq }
    stableSort(chosen, phase)
    for _, u in ipairs(chosen) do
        local best, bestKey
        for _, c in ipairs(comps) do
            if #c < size then
                local rk = roleKey(u)
                local roleCount = #filter(c, function(m) return roleKey(m) == rk end)
                local classCount = #filter(c, function(m) return m.class == u.class end)
                local key = { roleCount >= roleCap[rk] and 1 or 0, classCount, roleCount, #c }
                if not bestKey or less(key, bestKey) then best, bestKey = c, key end
            end
        end
        if best then best[#best + 1] = u end
    end
    local plan = {}
    for i, c in ipairs(comps) do plan[i] = groupsOf(c, size) end
    return plan
end

-- Autofill de la semaine : compo sélectionnée (et ses sœurs du même event + raid), sinon toutes les compos liées à un event.
-- Les compos sont traitées par groupe (event, raid) dans l'ordre chronologique ; un perso déjà dans un raid
-- cette semaine n'est pas repris pour le même raid (lockout). Un perso par joueur et par groupe.
function ns:Autofill()
    if not self:CanEdit() then return end   -- membre sans droits d'officier
    local week, sel = self:GetWeek(), self:Selected()
    local groups, list = {}, {}
    for _, comp in ipairs(week.comps) do
        if comp.event and (not sel or (comp.event == sel.event and comp.raid == sel.raid)) then
            local k = comp.event .. ":" .. comp.raid
            if not groups[k] then
                groups[k] = { event = comp.event, raid = comp.raid, comps = {} }
                list[#list + 1] = groups[k]
            end
            table.insert(groups[k].comps, comp)
        end
    end
    local function start(g) local ev = self:EventById(g.event) return ev and ev.start or 0 end
    stableSort(list, start)

    -- persos déjà pris, par raid, dans les compos qu'on ne remplit pas
    local filling, used, nComps = {}, {}, 0
    for _, g in ipairs(list) do
        for _, c in ipairs(g.comps) do filling[c] = true nComps = nComps + 1 end
    end
    for _, comp in ipairs(week.comps) do
        used[comp.raid] = used[comp.raid] or {}
        if not filling[comp] then
            for _, n in pairs(comp.c) do used[comp.raid][n] = true end
        end
    end

    local placed, total = 0, 0
    local signed = self:GetUnits().signed
    for _, g in ipairs(list) do
        local raid = self:RaidByKey(g.raid)
        local seen, cands = {}, {}
        for _, u in ipairs(signed) do
            local pk = u.tag or u.uid or u.name
            if u.events[g.event] and not used[g.raid][u.name] and not seen[pk] then
                seen[pk] = true
                cands[#cands + 1] = u
            end
        end
        total = total + #cands
        local plan = ns.AutofillPlan(cands, raid.size, #g.comps)
        for i, comp in ipairs(g.comps) do
            local slots = {}
            for s, u in pairs(plan[i] or {}) do
                slots[s] = u.name
                used[g.raid][u.name] = true
                placed = placed + 1
            end
            comp.c = slots
        end
    end
    self:Touch(week)
    print(("|cff6f7cffGuildTool|r: autofill placed %d players in %d comp(s), %d left on the bench."):format(placed, nComps, total - placed))
end
