-- Autofill, groupes : Ret dispersés (le 1er avec le paladin tank), Feral placé après les autres mêlées
local function U(n, c, s, r) return { name = n, class = c, spec = s, role = r } end
local L = { U("cryspp", "WARRIOR", "Protection", "Tank"), U("Zephirion", "PALADIN", "Protection", "Tank"), U("Kargo", "WARRIOR", "Fury", "Melee"),
    U("Danton", "ROGUE", "Combat", "Melee"), U("Sika", "ROGUE", "Combat", "Melee"), U("Hinoka", "DRUID", "Feral", "Melee"),
    U("atlaila", "SHAMAN", "Enhancement", "Melee"), U("Badboi", "PALADIN", "Retribution", "Melee"), U("Osso", "PALADIN", "Retribution", "Melee"),
    U("Macki", "WARRIOR", "Fury", "Melee"), U("Kazza", "SHAMAN", "Elemental", "Ranged"), U("Sadrelia", "MAGE", "Arcane", "Ranged"),
    U("Grizmo", "WARLOCK", "Destruction", "Ranged"), U("Aenia", "DRUID", "Feral", "Melee"), U("Masze", "HUNTER", "Marksmanship", "Ranged"),
    U("Nordok", "SHAMAN", "Restoration", "Healer"), U("Sone", "PRIEST", "Holy", "Healer"), U("Nasty", "PRIEST", "Shadow", "Ranged"),
    U("Artousse", "PALADIN", "Holy", "Healer"), U("Mysao", "DRUID", "Restoration", "Healer") }
local prefs = { [L[6]] = { 2 }, [L[16]] = { 4 }, [L[17]] = { 4, 3 }, [L[18]] = { 4, 3 }, [L[12]] = { 3, 4, 2 }, [L[13]] = { 3, 4, 2 } }
local r = ns.AutofillGroups(L, 20, prefs)
local gOf = {}
for s, u in pairs(r) do gOf[u.name] = math.ceil(s / 5) end
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
check(gOf.Badboi == 1, "1er Ret avec le paladin tank (G" .. tostring(gOf.Badboi) .. ")")
check(gOf.Osso == 2, "2e Ret dans l'autre groupe de mêlée (G" .. tostring(gOf.Osso) .. ")")
check(gOf.Aenia == 3, "Feral en débordement (G" .. tostring(gOf.Aenia) .. ")")
check(gOf.Kargo and gOf.Kargo <= 2 and gOf.Macki <= 2 and gOf.Danton <= 2 and gOf.Sika <= 2, "warriors / rogues en G1-G2")
SIM.print(("retspread : %d OK, %d échec(s)"):format(ok, fail))
