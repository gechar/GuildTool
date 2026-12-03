-- Calendar, mode absence : clic sur l'en-tête d'une colonne = jour de la semaine absent par défaut (tous ses jours à
-- venir) ; un jour retiré seul garde la colonne ; colonne décochée puis recochée = tous ses jours remis
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
SIM.fire("PLAYER_LOGIN")
SIM.run(10)
local o, e = pcall(function() ns:Toggle() ns:ShowPage("calendar") end)
check(o, "calendrier : " .. tostring(e))
-- prochain vendredi (lundi = 0 -> vendredi = 4)
local t = time()
while (tonumber(date("%w", t)) + 6) % 7 ~= 4 do t = t + 86400 end
local fri, fri2 = date("%Y%m%d", t), date("%Y%m%d", t + 7 * 86400)
local function count(sel) local n = 0 for k in pairs(sel) do if (tonumber(date("%w", time({ year = tonumber(k:sub(1, 4)), month = tonumber(k:sub(5, 6)), day = tonumber(k:sub(7, 8)), hour = 12 }))) + 6) % 7 == 4 then n = n + 1 end end return n end
o, e = pcall(function()
    ns:ToggleAbsenceMode()
    ns:ToggleAbsenceWeekday(4)
end)
check(o, "colonne vendredi : " .. tostring(e))
check(ns.absSel[fri] and ns.absSel[fri2] and count(ns.absSel) > 40, "tous les vendredis à venir absents (" .. count(ns.absSel) .. ")")
ns:ToggleAbsenceDay(fri)
check(not ns.absSel[fri] and ns.absWdSel[4], "un vendredi retiré seul, colonne gardée")
ns:ToggleAbsenceWeekday(4)
check(not ns.absSel[fri2] and not ns.absWdSel[4], "colonne décochée : vendredis retirés")
ns:ToggleAbsenceWeekday(4)
check(ns.absSel[fri] and ns.absSel[fri2], "colonne recochée : tous les vendredis remis")
ns:ToggleAbsenceMode()
check(ns.db.absWeekdays[4] and ns.db.absences[fri] and (ns.db.absWdUntil or 0) > tonumber(fri), "enregistré (colonne, jours, dernier jour)")
o, e = pcall(function() ns:Refresh() end)
check(o, "en-tête en rouge (hors mode absence) : " .. tostring(e))
SIM.print(("absdow : %d OK, %d échec(s)"):format(ok, fail))
