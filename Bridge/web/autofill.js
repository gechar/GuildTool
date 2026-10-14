// Autofill : répartit les inscrits entre les compos d'un onglet (miroir exact de Autofill.lua)
// 1. nombre de compos remplies : on en retire tant qu'il manque tanks/heals ou plus de 10 % des effectifs
// 2. sélection : tanks et heals requis d'abord, puis le reste par statut (Signed > Late > Tentative > Bench)
// 3. répartition équitable, buffs de raid prioritaires : Salvation > Kings (paladins), puis Windfury (chamans)
// 4. dans chaque compo, groupes : mêlées autour d'un chaman, casters et heals dans les autres groupes
const AF_TANKS = 2;
const AF_HEALS = { 10: 2, 20: 4, 40: 8 };
const AF_STATUS = { primary: 0, late: 1, tentative: 2, bench: 3 };

// comparaison lexicographique de deux listes de nombres
function afLess(a, b) {
  for (let i = 0; i < a.length; i++) if (a[i] !== b[i]) return a[i] < b[i];
  return false;
}

function afRoleKey(u) { return u.role === "Tank" ? "Tank" : u.role === "Healer" ? "Healer" : "Dps"; }

// Ordre de distribution : tanks, paladins, chamans (Enhancement d'abord), heals, fournisseurs de buffs de raid, dps
function afPhase(u) {
  if (u.role === "Tank") return 0;
  if (u.class === "PALADIN") return 10;
  if (u.class === "SHAMAN") return u.spec === "Enhancement" ? 20 : 21;
  if (u.role === "Healer") return 30;
  if (u.class === "DRUID" || u.class === "MAGE" || u.class === "PRIEST") return 40;
  if (isMeleeUnit(u)) return 50;
  return 60;
}

function afPlan(candidates, size, nComps) {
  const hReq = AF_HEALS[size];
  const units = [...candidates].sort((a, b) => (AF_STATUS[a.status] ?? 0) - (AF_STATUS[b.status] ?? 0));
  const tanks = units.filter(u => u.role === "Tank"), heals = units.filter(u => u.role === "Healer");
  let k = Math.max(1, nComps);
  while (k > 1 && (units.length < Math.ceil(k * size * 0.9) || tanks.length < AF_TANKS * k || heals.length < hReq * k)) k--;

  const cap = k * size, chosen = [], used = new Set();
  const take = (list, n) => {
    for (const u of list) {
      if (n <= 0 || chosen.length >= cap) return;
      if (!used.has(u)) { used.add(u); chosen.push(u); n--; }
    }
  };
  take(tanks, AF_TANKS * k);
  take(heals, hReq * k);
  take(units.filter(u => afRoleKey(u) === "Dps"), cap);  // les dps avant les tanks/heals en surplus
  take(units, cap);

  const comps = Array.from({ length: k }, () => []);
  const roleCap = { Tank: AF_TANKS, Healer: hReq, Dps: size - AF_TANKS - hReq };
  const ordered = chosen.map((u, i) => [u, i]).sort((a, b) => afPhase(a[0]) - afPhase(b[0]) || a[1] - b[1]).map(x => x[0]);
  for (const u of ordered) {
    let best = null, bestKey = null;
    comps.forEach(c => {
      if (c.length >= size) return;
      const rk = afRoleKey(u);
      const roleCount = c.filter(m => afRoleKey(m) === rk).length;
      const key = [roleCount >= roleCap[rk] ? 1 : 0, c.filter(m => m.class === u.class).length, roleCount, c.length];
      if (!bestKey || afLess(key, bestKey)) { best = c; bestKey = key; }
    });
    if (best) best.push(u);
  }
  return comps.map(c => afGroups(c, size));
}

// Place les membres d'une compo dans ses groupes ; retourne { slot: unité }
function afGroups(members, size) {
  const G = size / 5, groups = Array.from({ length: G }, () => []);
  const put = (g, u) => { if (groups[g].length < 5) { groups[g].push(u); return true; } return false; };
  const putPref = (u, prefs) => { for (const g of prefs) if (put(g, u)) return; for (let g = 0; g < G; g++) if (put(g, u)) return; };
  const rot = (list, i) => list.length ? list.slice(i % list.length).concat(list.slice(0, i % list.length)) : [];
  const meleeRank = u => u.class === "WARRIOR" ? 0 : u.class === "DRUID" ? 1 : 2;

  const shamans = members.filter(u => u.class === "SHAMAN").sort((a, b) => (b.spec === "Enhancement") - (a.spec === "Enhancement"));
  const melee = members.filter(isMeleeUnit).map((u, i) => [u, i]).sort((a, b) => meleeRank(a[0]) - meleeRank(b[0]) || a[1] - b[1]).map(x => x[0]);
  const hunters = members.filter(u => u.class === "HUNTER");
  const healers = members.filter(u => u.role === "Healer" && u.class !== "SHAMAN");
  const rest = members.filter(u => !shamans.includes(u) && !melee.includes(u) && !hunters.includes(u) && !healers.includes(u));

  const mg = melee.length ? Math.min(G, Math.ceil(melee.length / 4)) : 0;
  const meleeGroups = [...Array(mg).keys()], otherGroups = [...Array(G).keys()].filter(g => g >= mg);
  for (const g of meleeGroups) if (shamans.length) put(g, shamans.shift());
  melee.forEach((u, i) => putPref(u, rot(meleeGroups, i)));
  hunters.forEach(u => putPref(u, meleeGroups.concat(otherGroups)));
  for (const g of otherGroups) if (shamans.length) put(g, shamans.shift());
  healers.forEach(u => {
    const order = [...Array(G).keys()].filter(g => groups[g].length < 5).sort((a, b) =>
      groups[a].filter(m => m.role === "Healer").length - groups[b].filter(m => m.role === "Healer").length ||
      (a < mg) - (b < mg) || a - b);
    putPref(u, order);
  });
  rest.forEach((u, i) => putPref(u, rot(otherGroups, i)));
  shamans.forEach(u => putPref(u, otherGroups));

  const slots = {};
  groups.forEach((g, gi) => g.forEach((u, k) => { slots[gi * 5 + k + 1] = u; }));
  return slots;
}
