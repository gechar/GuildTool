// Données statiques : copie de GuildTool/Data.lua (garder les deux synchronisées)
const MAX_LEVEL = 60;
const PHASES = [
  { name: "Phase 1", raids: [
    { key: "barrow", name: "Barrow Deeps", short: "Barrow", size: 10, bg: "img/bg_barrow.jpg", blur: "img/bg_barrow_blur.jpg", aspect: 0.5 },
    { key: "hyjal", name: "Mount Hyjal", short: "Hyjal", size: 20, bg: "img/bg_hyjal.jpg", blur: "img/bg_hyjal_blur.jpg", aspect: 1.5 },
    { key: "ony", name: "Onyxia's Lair", short: "Ony", size: 40, bg: "img/bg_ony.jpg", blur: "img/bg_ony_blur.jpg", aspect: 2.5 },
  ] },
];
// span = largeur en colonnes (grille de 4) ; gcols = colonnes de groupes dans la compo
const LAYOUT = { 10: { span: 1, gcols: 1 }, 20: { span: 2, gcols: 2 }, 40: { span: 4, gcols: 4 } };
const GEAR_SLOTS = [1, 2, 3, 15, 5, 4, 19, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18];
// fenêtre de personnage : colonne gauche, colonne droite, armes
const GEAR_LEFT = [1, 2, 3, 15, 5, 4, 19, 9], GEAR_RIGHT = [10, 6, 7, 8, 11, 12, 13, 14], GEAR_BOTTOM = [16, 17, 18];
const GEAR_NAMES = { 1: "Head", 2: "Neck", 3: "Shoulder", 15: "Back", 5: "Chest", 4: "Shirt", 19: "Tabard", 9: "Wrist", 10: "Hands", 6: "Waist", 7: "Legs", 8: "Feet", 11: "Finger", 12: "Finger", 13: "Trinket", 14: "Trinket", 16: "Main Hand", 17: "Off Hand", 18: "Ranged" };
const QUALITY_COLOR = ["#9d9d9d", "#ffffff", "#1eff00", "#0070dd", "#a335ee", "#ff8000", "#e6cc80"];
const CLASS_ORDER = ["WARRIOR", "PALADIN", "DRUID", "PRIEST", "SHAMAN", "ROGUE", "HUNTER", "MAGE", "WARLOCK"];
const CLASS_NAME = { WARRIOR: "Warrior", PALADIN: "Paladin", DRUID: "Druid", PRIEST: "Priest", SHAMAN: "Shaman", ROGUE: "Rogue", HUNTER: "Hunter", MAGE: "Mage", WARLOCK: "Warlock" };
const CLASS_COLOR = { WARRIOR: "#C69B6D", PALADIN: "#F48CBA", HUNTER: "#AAD372", ROGUE: "#FFF468", PRIEST: "#F0F0F0", SHAMAN: "#0070DD", MAGE: "#3FC7EB", WARLOCK: "#8788EE", DRUID: "#FF7C0A" };
const ROLE_ORDER = ["Tank", "Healer", "Melee", "Ranged"];
const ROLE_ICON = { Tank: "icons/role_tank.png", Healer: "icons/role_healer.png", Melee: "icons/role_melee.png", Ranged: "icons/role_ranged.png" };
const SPECS = {
  WARRIOR: [["Protection", "Tank"], ["Arms", "Melee"], ["Fury", "Melee"]],
  PALADIN: [["Holy", "Healer"], ["Protection", "Tank"], ["Retribution", "Melee"]],
  DRUID: [["Restoration", "Healer"], ["Guardian", "Tank"], ["Feral", "Melee"], ["Balance", "Ranged"]],
  PRIEST: [["Holy", "Healer"], ["Discipline", "Healer"], ["Shadow", "Ranged"]],
  SHAMAN: [["Restoration", "Healer"], ["Enhancement", "Melee"], ["Elemental", "Ranged"]],
  ROGUE: [["Combat", "Melee"], ["Assassination", "Melee"], ["Subtlety", "Melee"]],
  HUNTER: [["Marksmanship", "Ranged"], ["Survival", "Ranged"], ["Beastmastery", "Ranged"]],
  MAGE: [["Frost", "Ranged"], ["Fire", "Ranged"], ["Arcane", "Ranged"]],
  WARLOCK: [["Affliction", "Ranged"], ["Destruction", "Ranged"], ["Demonology", "Ranged"]],
};
// arbres de talents dans l'ordre du jeu -> spé (= TALENT_SPECS d'app.py et ns.TALENT_SPECS de Data.lua)
const TALENT_SPECS = { WARRIOR: ["Arms", "Fury", "Protection"], PALADIN: ["Holy", "Protection", "Retribution"],
  DRUID: ["Balance", "Feral", "Restoration"], PRIEST: ["Discipline", "Holy", "Shadow"], SHAMAN: ["Elemental", "Enhancement", "Restoration"],
  ROGUE: ["Assassination", "Combat", "Subtlety"], HUNTER: ["Beastmastery", "Marksmanship", "Survival"], MAGE: ["Arcane", "Fire", "Frost"],
  WARLOCK: ["Affliction", "Demonology", "Destruction"] };
function roleOf(cls, spec) {
  const s = (SPECS[cls] || []).find(x => x[0] === spec);
  return s ? s[1] : null;
}

const isClass = c => m => m.class === c;
const isSpec = (c, s) => m => m.class === c && m.spec === s;
const GROUP_BUFFS = [
  { key: "BS", icon: "ability_warrior_battleshout", name: "Battle Shout", effect: "+Attack power", provider: "Warrior", test: isClass("WARRIOR") },
  { key: "WF", icon: "spell_nature_windfury", name: "Windfury Totem", effect: "Chance of an extra melee attack", provider: "Enhancement shaman with 2+ other melee, or any shaman with 3+ melee (air totem)", air: true },
  { key: "GOA", icon: "spell_nature_invisibilitytotem", name: "Grace of Air Totem", effect: "+Agility", provider: "Shaman (air totem)", air: true },
  { key: "TA", icon: "spell_nature_brilliance", name: "Tranquil Air Totem", effect: "-20% threat", provider: "Shaman (air totem)", air: true },
  { key: "SOE", icon: "spell_nature_earthbindtotem", name: "Strength of Earth Totem", effect: "+Strength", provider: "Shaman", test: isClass("SHAMAN") },
  { key: "MS", icon: "spell_nature_manaregentotem", name: "Mana Spring Totem", effect: "Restores mana every 2 sec", provider: "Shaman", test: isClass("SHAMAN") },
  { key: "TSA", icon: "ability_trueshot", name: "Trueshot Aura", effect: "+Attack power", provider: "Hunter Marksmanship", test: isSpec("HUNTER", "Marksmanship") },
  { key: "LOTP", icon: "spell_nature_unyeildingstamina", name: "Leader of the Pack", effect: "+3% melee and ranged crit", provider: "Druid Feral", test: isSpec("DRUID", "Feral") },
  { key: "MK", icon: "spell_nature_moonglow", name: "Moonkin Aura", effect: "+3% spell crit", provider: "Druid Balance", test: isSpec("DRUID", "Balance") },
  { key: "BP", icon: "spell_shadow_bloodboil", name: "Blood Pact", effect: "+Stamina (Imp)", provider: "Warlock", test: isClass("WARLOCK") },
  { key: "AUR", icon: "spell_holy_devotionaura", name: "Paladin Aura", effect: "Devotion, Concentration or resistance", provider: "Paladin", test: isClass("PALADIN") },
  { key: "SAN", icon: "spell_holy_mindvision", name: "Sanctity Aura", effect: "+10% Holy damage", provider: "Paladin Retribution", test: isSpec("PALADIN", "Retribution") },
  { key: "VE", icon: "spell_shadow_unsummonbuilding", name: "Vampiric Embrace", effect: "Heals the party from Shadow damage", provider: "Priest Shadow", test: isSpec("PRIEST", "Shadow") },
];
const RAID_BUFFS = [
  { key: "AB", icon: "spell_holy_magicalsentry", name: "Arcane Brilliance", effect: "+Intellect", provider: "Mage", test: isClass("MAGE") },
  { key: "GOTW", icon: "spell_nature_giftofthewild", name: "Gift of the Wild", effect: "+All stats and resistances", provider: "Druid", test: isClass("DRUID") },
  { key: "POF", icon: "spell_holy_prayeroffortitude", name: "Prayer of Fortitude", effect: "+Stamina", provider: "Priest", test: isClass("PRIEST") },
  { key: "POS", icon: "spell_holy_prayerofspirit", name: "Prayer of Spirit", effect: "+Spirit", provider: "Priest Discipline", test: isSpec("PRIEST", "Discipline") },
  { key: "PSP", icon: "spell_holy_prayerofshadowprotection", name: "Prayer of Shadow Protection", effect: "+Shadow resistance", provider: "Priest", test: isClass("PRIEST") },
  { key: "GBS", icon: "spell_holy_greaterblessingofsalvation", name: "Greater Blessing of Salvation", effect: "-30% threat", provider: "1st Paladin", paladins: 1 },
  { key: "GBK", icon: "spell_magic_greaterblessingofkings", name: "Greater Blessing of Kings", effect: "+10% all stats", provider: "2nd Paladin (talent)", paladins: 2 },
  { key: "GBM", icon: "spell_holy_greaterblessingofkings", name: "Greater Blessing of Might", effect: "+Attack power", provider: "3rd Paladin", paladins: 3 },
  { key: "GBW", icon: "spell_holy_greaterblessingofwisdom", name: "Greater Blessing of Wisdom", effect: "+Mana every 5 sec", provider: "4th Paladin", paladins: 4 },
  { key: "GBL", icon: "spell_holy_greaterblessingoflight", name: "Greater Blessing of Light", effect: "+Healing received", provider: "5th Paladin", paladins: 5 },
];
// Mêlées qui profitent de Windfury (hors chamans)
const isMeleeUnit = m => (m.role === "Melee" || m.role === "Tank") && m.class !== "SHAMAN" && m.class !== "HUNTER";

// Un totem d'air par chaman. Windfury : chaman Enhancement + 2 mêlées, ou n'importe quel chaman + 3 mêlées.
function groupBuffs(members) {
  const on = {};
  let shamans = 0, enh = 0, melee = 0, physical = 0, casters = 0;
  for (const m of members) {
    if (m.class === "SHAMAN") { shamans++; if (m.spec === "Enhancement") enh++; }
    if (isMeleeUnit(m)) melee++;
    if (isMeleeUnit(m) || m.class === "HUNTER") physical++;
    else if (m.role && m.class !== "SHAMAN") casters++;
  }
  for (const b of GROUP_BUFFS) if (b.test && members.some(b.test)) on[b.key] = true;
  let free = shamans;
  if (shamans && ((enh && melee >= 2) || melee >= 3)) { on.WF = true; free--; }
  const order = physical >= casters ? ["GOA", "TA"] : ["TA", "GOA"];
  for (let i = 0; i < Math.min(free, 2); i++) on[order[i]] = true;
  return { on, shamans };
}

function raidBuffs(members) {
  const on = {};
  const paladins = members.filter(m => m.class === "PALADIN").length;
  for (const b of RAID_BUFFS) on[b.key] = b.paladins ? paladins >= b.paladins : members.some(b.test);
  return on;
}
