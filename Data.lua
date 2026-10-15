-- GuildTool : données statiques (phases, raids, spés, buffs)
-- Les mêmes tables existent côté exe dans Bridge/web/data.js : garder les deux synchronisées.
local _, ns = ...

ns.MAX_LEVEL = 60

-- Phases et raids, par taille croissante. bg = image de fond des compos (media/bg_*.tga, aspect = largeur/hauteur d'origine)
ns.PHASES = {
    { name = "Phase 1", raids = {
        { key = "barrow", name = "Barrow Deeps",  short = "Barrow", size = 10, bg = "bg_barrow", aspect = 0.5 },
        { key = "hyjal",  name = "Mount Hyjal",   short = "Hyjal",  size = 20, bg = "bg_hyjal",  aspect = 1.5 },
        { key = "ony",    name = "Onyxia's Lair", short = "Ony",    size = 40, bg = "bg_ony",    aspect = 2.5 },
    } },
}

-- Disposition selon la taille : largeur en colonnes (grille de 4), colonnes de groupes par compo
ns.LAYOUT = {
    [10] = { span = 1, gcols = 1 },
    [20] = { span = 2, gcols = 2 },
    [40] = { span = 4, gcols = 4 },
}

ns.CLASS_ORDER = { "WARRIOR", "PALADIN", "DRUID", "PRIEST", "SHAMAN", "ROGUE", "HUNTER", "MAGE", "WARLOCK" }
ns.CLASS_NAME = {
    WARRIOR = "Warrior", PALADIN = "Paladin", DRUID = "Druid", PRIEST = "Priest", SHAMAN = "Shaman",
    ROGUE = "Rogue", HUNTER = "Hunter", MAGE = "Mage", WARLOCK = "Warlock",
}
ns.CLASS_COLOR = {
    WARRIOR = "C69B6D", PALADIN = "F48CBA", HUNTER = "AAD372", ROGUE = "FFF468", PRIEST = "F0F0F0",
    SHAMAN = "0070DD", MAGE = "3FC7EB", WARLOCK = "8788EE", DRUID = "FF7C0A",
}
ns.ROLE_ORDER = { "Tank", "Healer", "Melee", "Ranged" }
ns.ROLE_ICON = {
    Tank   = "Interface\\AddOns\\GuildTool\\media\\role_tank",
    Healer = "Interface\\AddOns\\GuildTool\\media\\role_healer",
    Melee  = "Interface\\AddOns\\GuildTool\\media\\role_melee",
    Ranged = "Interface\\AddOns\\GuildTool\\media\\role_ranged",
}

-- Spés jouables par classe (pour choisir la spé d'un perso non inscrit)
ns.SPECS = {
    WARRIOR = { { "Protection", "Tank" }, { "Arms", "Melee" }, { "Fury", "Melee" } },
    PALADIN = { { "Holy", "Healer" }, { "Protection", "Tank" }, { "Retribution", "Melee" } },
    DRUID   = { { "Restoration", "Healer" }, { "Guardian", "Tank" }, { "Feral", "Melee" }, { "Balance", "Ranged" } },
    PRIEST  = { { "Holy", "Healer" }, { "Discipline", "Healer" }, { "Shadow", "Ranged" } },
    SHAMAN  = { { "Restoration", "Healer" }, { "Enhancement", "Melee" }, { "Elemental", "Ranged" } },
    ROGUE   = { { "Combat", "Melee" }, { "Assassination", "Melee" }, { "Subtlety", "Melee" } },
    HUNTER  = { { "Marksmanship", "Ranged" }, { "Survival", "Ranged" }, { "Beastmastery", "Ranged" } },
    MAGE    = { { "Frost", "Ranged" }, { "Fire", "Ranged" }, { "Arcane", "Ranged" } },
    WARLOCK = { { "Affliction", "Ranged" }, { "Destruction", "Ranged" }, { "Demonology", "Ranged" } },
}

-- arbres de talents dans l'ordre du jeu -> spé (= TALENT_SPECS d'app.py et de web/data.js)
ns.TALENT_SPECS = {
    WARRIOR = { "Arms", "Fury", "Protection" }, PALADIN = { "Holy", "Protection", "Retribution" },
    DRUID = { "Balance", "Feral", "Restoration" }, PRIEST = { "Discipline", "Holy", "Shadow" },
    SHAMAN = { "Elemental", "Enhancement", "Restoration" }, ROGUE = { "Assassination", "Combat", "Subtlety" },
    HUNTER = { "Beastmastery", "Marksmanship", "Survival" }, MAGE = { "Arcane", "Fire", "Frost" },
    WARLOCK = { "Affliction", "Demonology", "Destruction" },
}

function ns.RoleOf(class, spec)
    local list = ns.SPECS[class]
    if not (list and spec) then return nil end
    for _, s in ipairs(list) do
        if s[1] == spec then return s[2] end
    end
end

-- Buffs. test(m) reçoit un membre { class, spec, role }.
-- air = totem d'air : un chaman ne pose qu'un seul totem d'air (Windfury, Grace of Air, Tranquil Air).
local function isClass(c) return function(m) return m.class == c end end
local function isSpec(c, s) return function(m) return m.class == c and m.spec == s end end

ns.GROUP_BUFFS = {
    { key = "BS",   spell = 25289, icon = "ability_warrior_battleshout",    name = "Battle Shout",            effect = "+Attack power",                       provider = "Warrior",              test = isClass("WARRIOR") },
    { key = "WF",   spell = 10614, icon = "spell_nature_windfury",          name = "Windfury Totem",          effect = "Chance of an extra melee attack",     provider = "Enhancement shaman with 2+ other melee, or any shaman with 3+ melee (air totem)", air = true },
    { key = "GOA",  spell = 25359, icon = "spell_nature_invisibilitytotem", name = "Grace of Air Totem",      effect = "+Agility",                            provider = "Shaman (air totem)",   air = true },
    { key = "TA",   spell = 25908, icon = "spell_nature_brilliance",        name = "Tranquil Air Totem",      effect = "-20% threat",                         provider = "Shaman (air totem)",   air = true },
    { key = "SOE",  spell = 25361, icon = "spell_nature_earthbindtotem",    name = "Strength of Earth Totem", effect = "+Strength",                           provider = "Shaman",               test = isClass("SHAMAN") },
    { key = "MS",   spell = 10497, icon = "spell_nature_manaregentotem",    name = "Mana Spring Totem",       effect = "Restores mana every 2 sec",           provider = "Shaman",               test = isClass("SHAMAN") },
    { key = "TSA",  spell = 20906, icon = "ability_trueshot",               name = "Trueshot Aura",           effect = "+Attack power",                       provider = "Hunter Marksmanship",  test = isSpec("HUNTER", "Marksmanship") },
    { key = "LOTP", spell = 17007, icon = "spell_nature_unyeildingstamina", name = "Leader of the Pack",      effect = "+3% melee and ranged crit",           provider = "Druid Feral",          test = isSpec("DRUID", "Feral") },
    { key = "MK",   spell = 24907, icon = "spell_nature_moonglow",          name = "Moonkin Aura",            effect = "+3% spell crit",                      provider = "Druid Balance",        test = isSpec("DRUID", "Balance") },
    { key = "BP",   spell = 11767, icon = "spell_shadow_bloodboil",         name = "Blood Pact",              effect = "+Stamina (Imp)",                      provider = "Warlock",              test = isClass("WARLOCK") },
    { key = "AUR",  spell = 10293, icon = "spell_holy_devotionaura",        name = "Paladin Aura",            effect = "Devotion, Concentration or resistance", provider = "Paladin",            test = isClass("PALADIN") },
    { key = "SAN",  spell = 20218, icon = "spell_holy_mindvision",          name = "Sanctity Aura",           effect = "+10% Holy damage",                    provider = "Paladin Retribution",  test = isSpec("PALADIN", "Retribution") },
    { key = "VE",   spell = 15286, icon = "spell_shadow_unsummonbuilding",  name = "Vampiric Embrace",        effect = "Heals the party from Shadow damage",  provider = "Priest Shadow",        test = isSpec("PRIEST", "Shadow") },
}

-- paladins = rang du paladin requis (une Greater Blessing par paladin, dans cet ordre)
ns.RAID_BUFFS = {
    { key = "AB",   spell = 23028, icon = "spell_holy_magicalsentry",              name = "Arcane Brilliance",            effect = "+Intellect",                 provider = "Mage",                     test = isClass("MAGE") },
    { key = "GOTW", spell = 21850, icon = "spell_nature_giftofthewild",            name = "Gift of the Wild",             effect = "+All stats and resistances", provider = "Druid",                    test = isClass("DRUID") },
    { key = "POF",  spell = 21564, icon = "spell_holy_prayeroffortitude",          name = "Prayer of Fortitude",          effect = "+Stamina",                   provider = "Priest",                   test = isClass("PRIEST") },
    { key = "POS",  spell = 27681, icon = "spell_holy_prayerofspirit",             name = "Prayer of Spirit",             effect = "+Spirit",                    provider = "Priest Discipline",        test = isSpec("PRIEST", "Discipline") },
    { key = "PSP",  spell = 27683, icon = "spell_holy_prayerofshadowprotection",   name = "Prayer of Shadow Protection",  effect = "+Shadow resistance",         provider = "Priest",                   test = isClass("PRIEST") },
    { key = "GBS",  spell = 25895, icon = "spell_holy_greaterblessingofsalvation", name = "Greater Blessing of Salvation", effect = "-30% threat",               provider = "1st Paladin",              paladins = 1 },
    { key = "GBK",  spell = 25898, icon = "spell_magic_greaterblessingofkings",    name = "Greater Blessing of Kings",    effect = "+10% all stats",             provider = "2nd Paladin (talent)",     paladins = 2 },
    { key = "GBM",  spell = 25916, icon = "spell_holy_greaterblessingofkings",     name = "Greater Blessing of Might",    effect = "+Attack power",              provider = "3rd Paladin",              paladins = 3 },
    { key = "GBW",  spell = 25918, icon = "spell_holy_greaterblessingofwisdom",    name = "Greater Blessing of Wisdom",   effect = "+Mana every 5 sec",          provider = "4th Paladin",              paladins = 4 },
    { key = "GBL",  spell = 25890, icon = "spell_holy_greaterblessingoflight",     name = "Greater Blessing of Light",    effect = "+Healing received",          provider = "5th Paladin",              paladins = 5 },
}

-- Mêlées qui profitent de Windfury (hors chamans et chasseurs)
function ns.IsMelee(m)
    return (m.role == "Melee" or m.role == "Tank") and m.class ~= "SHAMAN" and m.class ~= "HUNTER"
end

local AIR_PHYSICAL = { "GOA", "TA" }
local AIR_CASTER = { "TA", "GOA" }

-- members = liste de { class, spec, role } ; retourne set clé -> true
-- Un totem d'air par chaman. Windfury : chaman Enhancement + 2 mêlées, ou n'importe quel chaman + 3 mêlées.
function ns.GroupBuffs(members)
    local on, shamans, enh, melee, physical, casters = {}, 0, 0, 0, 0, 0
    for _, m in ipairs(members) do
        if m.class == "SHAMAN" then
            shamans = shamans + 1
            if m.spec == "Enhancement" then enh = enh + 1 end
        end
        if ns.IsMelee(m) then melee = melee + 1 end
        if ns.IsMelee(m) or m.class == "HUNTER" then physical = physical + 1
        elseif m.role and m.class ~= "SHAMAN" then casters = casters + 1 end
    end
    for _, b in ipairs(ns.GROUP_BUFFS) do
        if b.test then
            for _, m in ipairs(members) do
                if b.test(m) then on[b.key] = true break end
            end
        end
    end
    local free = shamans
    if shamans > 0 and ((enh > 0 and melee >= 2) or melee >= 3) then
        on.WF = true
        free = free - 1
    end
    local order = physical >= casters and AIR_PHYSICAL or AIR_CASTER
    for i = 1, math.min(free, 2) do on[order[i]] = true end
    return on, shamans
end

function ns.RaidBuffs(members)
    local on, paladins = {}, 0
    for _, m in ipairs(members) do
        if m.class == "PALADIN" then paladins = paladins + 1 end
    end
    for _, b in ipairs(ns.RAID_BUFFS) do
        if b.paladins then
            on[b.key] = paladins >= b.paladins
        else
            for _, m in ipairs(members) do
                if b.test(m) then on[b.key] = true break end
            end
        end
    end
    return on
end
