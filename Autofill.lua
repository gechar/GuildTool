-- GuildTool : autofill des compos (miroir exact de Bridge/web/autofill.js)
-- 1. compos équilibrées : autant que les candidats (+ déjà placés) permettent d'en remplir à 80 % ; les autres
--    reçoivent le surplus, une à la fois (pas d'équilibrage sous 80 %)
-- 2. buffs : à chaque étape, le couple (compo équilibrée, candidat) qui ajoute le plus de buffs / debuffs de raid,
--    à égalité la compo la moins buffée (un 3e paladin ne va pas dans une compo si un paladin apporte plus ailleurs) ;
--    les buffs de groupe sont ignorés ; « Autofill Buffs » s'arrête là et garde les joueurs déjà placés
-- 3. remplissage : tanks et heals requis, puis les dps (statut : Signed > Late > Tentative > Bench), puis les
--    tanks / heals en surplus, dans la compo la moins remplie ; le reste dans les compos suivantes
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

local MIN_FILL = 0.8

-- nombre de buffs + debuffs de raid présents
local function score(members)
    local rb, db, n = ns.RaidBuffs(members), ns.RaidDebuffs(members), 0
    for _, b in ipairs(ns.RAID_BUFFS) do if rb[b.key] then n = n + 1 end end
    for _, b in ipairs(ns.RAID_DEBUFFS) do if (db[b.key] or {}).on then n = n + 1 end end
    return n
end

local function roleCount(c, rk)
    local n = 0
    for _, m in ipairs(c) do if roleKey(m) == rk then n = n + 1 end end
    return n
end

local function copy(list)
    local out = {}
    for i, u in ipairs(list) do out[i] = u end
    return out
end

local function removeFrom(list, u)
    for i, x in ipairs(list) do if x == u then table.remove(list, i) return end end
end

-- comps = membres déjà placés de chaque compo (ordre chronologique) ; buffsOnly = « Autofill Buffs »
-- -> membres de chaque compo (déjà placés d'abord)
function ns.AutofillPlan(candidates, size, comps, buffsOnly)
    local hReq = HEALS[size]
    local roleCap = { Tank = TANKS, Healer = hReq, Dps = size - TANKS - hReq }
    local pool = copy(candidates)
    stableSort(pool, function(u) return STATUS[u.status or ""] or 0 end)
    local out, total = {}, #pool
    for i, c in ipairs(comps) do out[i] = copy(c) total = total + #c end
    -- compos équilibrées : au moins 80 % de chacune remplissable
    local k = math.max(1, #out)
    while k > 1 and total < math.ceil(k * size * MIN_FILL) do k = k - 1 end

    -- 2. buffs : meilleur gain sur toutes les compos (gain calculé une fois par compo et par classe / spé / rôle) ;
    --    à égalité : compo la moins buffée, puis la première, puis le candidat le mieux placé (statut)
    while #pool > 0 do
        local bc, bu, bg, bbase
        for i = 1, math.min(k, #out) do
            local c = out[i]
            if #c < size then
                local base, memo = score(c), {}
                for _, u in ipairs(pool) do
                    local rk = roleKey(u)
                    if roleCount(c, rk) < roleCap[rk] then
                        local key = (u.class or "") .. ":" .. (u.spec or "") .. ":" .. rk
                        if memo[key] == nil then
                            c[#c + 1] = u
                            memo[key] = score(c) - base
                            c[#c] = nil
                        end
                        local g = memo[key]
                        if g > 0 and (not bc or g > bg or (g == bg and base < bbase)) then bc, bu, bg, bbase = c, u, g, base end
                    end
                end
            end
        end
        if not bc then break end
        bc[#bc + 1] = bu
        removeFrom(pool, bu)
    end
    if not buffsOnly then
        -- 3a. tanks et heals requis, une compo à la fois en tournant
        for _, req in ipairs({ { "Tank", TANKS }, { "Healer", hReq } }) do
            local added = true
            while added do
                added = false
                for i = 1, math.min(k, #out) do
                    local c = out[i]
                    if #c < size and roleCount(c, req[1]) < req[2] then
                        for _, u in ipairs(pool) do
                            if roleKey(u) == req[1] then c[#c + 1] = u removeFrom(pool, u) added = true break end
                        end
                    end
                end
            end
        end
        -- 3b. dps puis tanks / heals en surplus, dans la compo équilibrée la moins remplie (rôle sous son plafond d'abord)
        local order = filter(pool, function(u) return roleKey(u) == "Dps" end)
        for _, u in ipairs(filter(pool, function(u) return roleKey(u) ~= "Dps" end)) do order[#order + 1] = u end
        for _, u in ipairs(order) do
            local best, bestKey
            for i = 1, math.min(k, #out) do
                local c = out[i]
                if #c < size then
                    local rk = roleKey(u)
                    local key = { roleCount(c, rk) >= roleCap[rk] and 1 or 0, #c }
                    if not bestKey or less(key, bestKey) then best, bestKey = c, key end
                end
            end
            if best then best[#best + 1] = u removeFrom(pool, u) end
        end
        -- 3c. le reste dans les compos suivantes, une à la fois
        for i = k + 1, #out do
            local c = out[i]
            while #c < size and #pool > 0 do c[#c + 1] = table.remove(pool, 1) end
        end
    end
    return out
end
ns.AutofillGroups = groupsOf

-- Autofill de la semaine : compo sélectionnée (et ses sœurs du même event + raid), sinon toutes les compos liées à un
-- event, par groupe (event, raid) dans l'ordre chronologique. Un perso n'est jamais dans deux compos du même raid ; un
-- joueur peut avoir plusieurs persos dans des compos du même raid, jamais deux sur le même event (même horaire).
-- buffsOnly (« Autofill Buffs ») : garde les joueurs placés, ajoute seulement ceux qui apportent des buffs / debuffs.
function ns:Autofill(buffsOnly)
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

    local filling, used, busy, nComps = {}, {}, {}, 0
    for _, g in ipairs(list) do
        for _, c in ipairs(g.comps) do filling[c] = true nComps = nComps + 1 end
    end
    local function pkOf(u) return u.tag or u.uid or u.name end
    local function mark(comp, name)
        used[comp.raid] = used[comp.raid] or {}
        used[comp.raid][name] = true
        if comp.event then
            busy[comp.event] = busy[comp.event] or {}
            busy[comp.event][pkOf(self:UnitFor(name))] = true
        end
    end
    -- déjà pris : compos qu'on ne remplit pas, et (Autofill Buffs) les joueurs déjà placés dans celles qu'on complète
    for _, comp in ipairs(week.comps) do
        if not filling[comp] or buffsOnly then
            for _, n in pairs(comp.c) do if type(n) == "string" then mark(comp, n) end end
        end
    end

    local placed, total = 0, 0
    local signed = self:GetUnits().signed
    for _, g in ipairs(list) do
        local raid = self:RaidByKey(g.raid)
        local seen, cands = {}, {}
        local u_, b_ = used[g.raid] or {}, busy[g.event] or {}
        for _, u in ipairs(signed) do
            local pk = pkOf(u)
            if u.events[g.event] and not u_[u.name] and not b_[pk] and not seen[pk] then
                seen[pk] = true
                cands[#cands + 1] = u
            end
        end
        total = total + #cands
        local current = {}
        for i, comp in ipairs(g.comps) do
            current[i] = {}
            if buffsOnly then
                for s = 1, raid.size do
                    local n = comp.c[s]
                    if type(n) == "string" then current[i][#current[i] + 1] = self:CompUnit(comp, n) end
                end
            end
        end
        local plan = ns.AutofillPlan(cands, raid.size, current, buffsOnly)
        for i, comp in ipairs(g.comps) do
            local members = plan[i] or {}
            if buffsOnly then
                -- nouveaux venus dans les cases libres, les autres ne bougent pas
                for j = #current[i] + 1, #members do
                    local s = 1
                    while comp.c[s] and s <= raid.size do s = s + 1 end
                    if s > raid.size then break end
                    comp.c[s] = members[j].name
                    mark(comp, members[j].name)
                    placed = placed + 1
                end
            else
                local slots = {}
                for s, u in pairs(groupsOf(members, raid.size)) do
                    slots[s] = u.name
                    mark(comp, u.name)
                    placed = placed + 1
                end
                comp.c = slots
            end
        end
    end
    self:Touch(week)
    print(("|cff6f7cffGuildTool|r: %s placed %d players in %d comp(s), %d left on the bench."):format(buffsOnly and "autofill buffs" or "autofill", placed, nComps, total - placed))
end
