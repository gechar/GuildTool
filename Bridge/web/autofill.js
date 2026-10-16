// Autofill : répartit les inscrits entre les compos d'un event (miroir exact de Autofill.lua)
// 1. compos équilibrées : autant que les candidats (+ déjà placés) permettent d'en remplir à 80 % ; les autres
//    reçoivent le surplus, une à la fois (pas d'équilibrage sous 80 %)
// 2. buffs : tour à tour, chaque compo équilibrée prend le candidat qui ajoute le plus de buffs / debuffs de raid
//    (les buffs de groupe sont ignorés) ; « Autofill Buffs » s'arrête là et garde les joueurs déjà placés
// 3. remplissage : tanks et heals requis, puis les dps (statut : Signed > Late > Tentative > Bench), puis les
//    tanks / heals en surplus, dans la compo la moins remplie ; le reste dans les compos suivantes
// 4. dans chaque compo, groupes : mêlées autour d'un chaman, casters et heals dans les autres groupes
const AF_TANKS = 2;
const AF_HEALS = { 10: 2, 20: 4, 40: 8 };
const AF_STATUS = { primary: 0, late: 1, tentative: 2, bench: 3 };
const AF_MIN_FILL = 0.8;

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

// nombre de buffs + debuffs de raid présents
function afScore(members) {
  const rb = raidBuffs(members), db = raidDebuffs(members);
  return RAID_BUFFS.filter(b => rb[b.key]).length + RAID_DEBUFFS.filter(b => (db[b.key] || {}).on).length;
}

// tri stable par clé numérique
const afSort = (list, key) => list.map((u, i) => [u, i]).sort((a, b) => key(a[0]) - key(b[0]) || a[1] - b[1]).map(x => x[0]);

// comps = membres déjà placés de chaque compo (dans l'ordre chronologique) ; buffsOnly = « Autofill Buffs »
// -> membres de chaque compo (déjà placés d'abord)
function afPlan(candidates, size, comps, buffsOnly) {
  const hReq = AF_HEALS[size], roleCap = { Tank: AF_TANKS, Healer: hReq, Dps: size - AF_TANKS - hReq };
  let pool = afSort(candidates, u => AF_STATUS[u.status] ?? 0);
  const out = comps.map(c => c.slice());
  // compos équilibrées : au moins 80 % de chacune remplissable
  const total = pool.length + out.reduce((t, c) => t + c.length, 0);
  let k = Math.max(1, out.length);
  while (k > 1 && total < Math.ceil(k * size * AF_MIN_FILL)) k--;
  const bal = out.slice(0, k);
  const roleCount = (c, rk) => c.filter(m => afRoleKey(m) === rk).length;
  const takeOut = u => { pool = pool.filter(x => x !== u); };

  // 2. buffs : à tour de rôle, le candidat qui ajoute le plus (gain calculé une fois par classe / spé / rôle)
  let progress = true;
  while (progress && pool.length) {
    progress = false;
    for (const c of bal) {
      if (c.length >= size || !pool.length) continue;
      const base = afScore(c), memo = {};
      let best = null, bestGain = 0;
      for (const u of pool) {
        const rk = afRoleKey(u);
        if (roleCount(c, rk) >= roleCap[rk]) continue;
        const key = u.class + ":" + (u.spec || "") + ":" + rk;
        if (memo[key] === undefined) memo[key] = afScore(c.concat([u])) - base;
        if (memo[key] > bestGain) { best = u; bestGain = memo[key]; }
      }
      if (best) { c.push(best); takeOut(best); progress = true; }
    }
  }
  if (!buffsOnly) {
    // 3a. tanks et heals requis, une compo à la fois en tournant
    for (const [rk, req] of [["Tank", AF_TANKS], ["Healer", hReq]]) {
      let added = true;
      while (added) {
        added = false;
        for (const c of bal) {
          if (c.length >= size || roleCount(c, rk) >= req) continue;
          const u = pool.find(x => afRoleKey(x) === rk);
          if (u) { c.push(u); takeOut(u); added = true; }
        }
      }
    }
    // 3b. dps puis tanks / heals en surplus, dans la compo équilibrée la moins remplie (rôle sous son plafond d'abord)
    const order = pool.filter(u => afRoleKey(u) === "Dps").concat(pool.filter(u => afRoleKey(u) !== "Dps"));
    for (const u of order) {
      let best = null, bestKey = null;
      for (const c of bal) {
        if (c.length >= size) continue;
        const rk = afRoleKey(u), key = [roleCount(c, rk) >= roleCap[rk] ? 1 : 0, c.length];
        if (!bestKey || key[0] < bestKey[0] || (key[0] === bestKey[0] && key[1] < bestKey[1])) { best = c; bestKey = key; }
      }
      if (best) { best.push(u); takeOut(u); }
    }
    // 3c. le reste dans les compos suivantes, une à la fois
    for (const c of out.slice(k)) {
      while (c.length < size && pool.length) c.push(pool.shift());
    }
  }
  return out;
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
