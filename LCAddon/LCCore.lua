-- GuildTool_LC : /tlc (Two Loot Council) en addon à part, utilisable seul.
--   - Guild Tool chargé (## OptionalDeps : il est chargé avant) : /tlc travaille sur SES données (GuildToolDB : historique
--     des loots, wishlists, Bislist, spés, compos, officiers…) et appelle SES fonctions avec son propre état ; tout
--     marche comme avant (« Compare looting » ouvre son onglet Loots).
--   - Seul : sa propre base (GuildToolLCDB, mêmes clés, lue par l'appli Guild Tool), son Import.lua (GuildToolLCImport,
--     écrit par l'appli si elle est installée : officiers, attributions, wishlists, EP, spés…), roster de guilde lu ici.
-- Data.lua, Locale.lua et UI.lua sont des copies de ceux de Guild Tool (Bridge/package_addon.py : chemins des images
-- vers GuildTool_LC\media) ; Loot.lua et SoftRes.lua sont ceux de /tlc.
local ADDON, ns = ...
local G = _G.GuildToolNS
ns.base = G
_G.GuildToolLC = ns
local WEEK = 7 * 24 * 3600

local function first(n) return n and (n:match("^(%S+)") or n) or nil end
-- grade de guilde d'officier / admin : grades choisis dans Settings > Admin de l'addon (db.officerRanks.r = n° de
-- grade, 0 = Guild Master ; partagés avec la guilde par l'exe) ; jamais réglés : les 3 plus hauts. Les 2 premiers
-- grades (GM et le suivant) le sont toujours.
function ns.OfficerRank(rankName, rankIndex)
    if rankIndex == nil then return false end
    if rankIndex <= 1 then return true end
    local o = ns.db and ns.db.officerRanks
    if type(o) == "table" and type(o.r) == "table" and next(o.r) then
        for _, i in pairs(o.r) do if tonumber(i) == rankIndex then return true end end
        return false
    end
    return rankIndex <= 2
end
-- grades reçus de l'exe (Import) : gardés s'ils sont plus récents que ceux de ce PC
function ns.MergeOfficerRanks(db, imp)
    local io = imp and imp.officerRanks
    if type(io) == "table" and type(io.r) == "table" and (tonumber(io.t) or 0) > (tonumber((db.officerRanks or {}).t) or 0) then
        local r = {}
        for _, i in pairs(io.r) do if tonumber(i) then r[#r + 1] = tonumber(i) end end
        table.sort(r)
        db.officerRanks = { r = r, t = tonumber(io.t) }
    end
end

if G then
    -- données et outils de Guild Tool lus à travers son espace de noms
    setmetatable(ns, { __index = G })
    -- ses fonctions appelées avec son propre état (ses caches, son onglet Loots), pas avec celui de /tlc
    for _, k in ipairs({ "MyName", "IsOfficer", "IsAdmin", "IsHidden", "MayEdit", "WeekStart", "UnitFor", "CompUnit",
                         "SpecIcon", "LootRecords", "LootCompare", "WishOf", "Refresh" }) do
        if type(G[k]) == "function" then
            local fn = G[k]
            ns[k] = function(_, ...) return fn(G, ...) end
        end
    end
else
    ---------------------------------------------------------------------------
    -- Seul : base, import, roster, et ce que /tlc demande à Guild Tool
    ---------------------------------------------------------------------------
    function ns:InitDB()
        GuildToolLCDB = GuildToolLCDB or {}
        local db = GuildToolLCDB
        db.v = 1
        for _, k in ipairs({ "ui", "roster", "chars", "items", "specs", "mainSpecs", "weeks", "events", "officers", "admins",
                             "hidden", "lootHistory", "lootEdits", "bossLoot", "lootCounts", "lootDB", "wishlistsImp",
                             "wishlistT", "bisEP", "appearance" }) do
            db[k] = db[k] or {}
        end
        db.appearance.lang = db.appearance.lang or ((GetLocale and GetLocale() == "frFR") and "fr" or "en")
        self.db = db
        self:MergeImport()
        if type(db.phases) == "table" and #db.phases > 0 then ns.PHASES = db.phases end
    end

    -- Import.lua de cet addon (écrit par l'appli) : le plus récent remplace
    function ns:MergeImport()
        local imp, db = GuildToolLCImport, self.db
        if type(imp) ~= "table" or not imp.t then return end
        local function tbl(v) return type(v) == "table" and v or {} end
        db.officers, db.admins, db.hidden = tbl(imp.officers), tbl(imp.admins), tbl(imp.hidden)
        ns.MergeOfficerRanks(db, imp)
        db.lootCounts, db.lootT = tbl(imp.lootCounts), imp.lootT or 0
        db.lootDB = tbl(imp.lootDB)
        db.wishlistsImp, db.wishlistT = tbl(imp.wishlists), tbl(imp.wishlistT)
        db.bisEP, db.mainSpecs, db.specs = tbl(imp.bisEP), tbl(imp.mainSpecs), tbl(imp.specs)
        db.guildLootAp = type(imp.guildLootAp) == "table" and imp.guildLootAp or nil
        db.guildTitle = imp.guildTitle
        db.events = tbl(imp.events)
        if imp.phases ~= nil then db.phases = imp.phases end
        for key, week in pairs(tbl(imp.weeks)) do
            local cur = db.weeks[key]
            if type(week) == "table" and (not cur or (week.t or 0) > (cur.t or 0)) then db.weeks[key] = week end
        end
        local a = imp.appearance
        if type(a) == "table" and (a.t or 0) >= (db.appearance.t or 0) then
            for k, v in pairs(a) do db.appearance[k] = v end
        end
    end

    function ns:MyName()
        local short = UnitName("player")
        if not short or short == UNKNOWNOBJECT then return nil end
        if self.myFull then return self.myFull end
        local _, class = UnitClass("player")
        for i = 1, (IsInGuild() and GetNumGuildMembers() or 0) do
            local name, _, _, _, _, _, _, _, _, _, cls = GetGuildRosterInfo(i)
            name = name and (name:match("^([^%-]+)") or name)
            if name and cls == class and (name == short or first(name) == short) then
                self.myFull = name
                return name
            end
        end
        return short
    end
    -- officier : liste de l'appli, ou grade de guilde d'officier (roster : rk, ns.OfficerRank)
    function ns:IsOfficer(name)
        name = name and (name:match("^([^%-]+)") or name)
        if name == nil then return false end
        local db = self.db or {}
        if (db.officers or {})[name] == true then return true end
        local r = (db.roster or {})[name]
        return r ~= nil and r.rk == true
    end
    function ns:IsAdmin(name)
        name = name and (name:match("^([^%-]+)") or name)
        return name ~= nil and self.db.admins[name] == true
    end
    function ns:IsHidden(name) return self.db.hidden[name] and true or false end
    function ns:MayEdit()
        if next(self.db.officers) then return self:IsOfficer(self:MyName()) end
        return true
    end
    -- semaines de lockout de la guilde : mercredi 5 h (comme Guild Tool)
    function ns:WeekStart(ts)
        local anchor = time({ year = 2026, month = 1, day = 7, hour = 5, min = 0, sec = 0 })
        return anchor + math.floor((ts - anchor) / WEEK) * WEEK
    end
    -- perso d'une compo : classe du roster, spé choisie pour cette compo, sinon celle de l'appli
    function ns:CompUnit(comp, name)
        local r = self.db.roster[name] or {}
        local spec = (comp and comp.sp and comp.sp[name]) or self.db.mainSpecs[name] or self.db.specs[name]
        return { name = name, display = name, class = r.c, spec = spec, role = ns.RoleOf and ns.RoleOf(r.c, spec) }
    end
    -- icônes de spé : images livrées dans GuildTool_LC/media/specs (liste ns.SPEC_FILES de Data.lua)
    function ns:SpecIcon(u, spec)
        spec = spec or (u and u.spec)
        if not (u and u.class and spec) then return nil end
        local n = u.class .. "_" .. tostring(spec):gsub("%d+$", "")
        if ns.SPEC_FILES and ns.SPEC_FILES[n] then return "Interface\\AddOns\\GuildTool\\media\\specs\\" .. n end
    end
    function ns:Refresh() end
    -- attributions : celles de l'appli, puis celles faites ici depuis (Guild Tool : UI_Loots.lua)
    function ns:LootRecords()
        local out, seen, edits = {}, {}, self.db.lootEdits or {}
        local function add(r)
            if not r.k or seen[r.k] then return end
            seen[r.k] = true
            local e = edits[r.k]
            if e and e.deleted then return end
            local c = {}
            for k, v in pairs(r) do c[k] = v end
            if e and e.to then c.to = e.to end
            if e and e.kind then c.kind = e.kind end
            out[#out + 1] = c
        end
        for _, r in ipairs(self.db.lootDB or {}) do add(r) end
        for _, r in ipairs(self.db.lootHistory or {}) do
            if ((r.t or 0) > (self.db.lootT or 0) or r.manual) and r.key then
                add({ k = "g:" .. tostring(r.key), id = r.id, name = r.name, link = r.link, t = r.t, to = r.to, kind = r.kind, same = r.same, zone = r.zone, boss = r.boss, raid = r.raid, spec = r.spec })
            end
        end
        table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
        return out
    end
    function ns:WishOf(name) return (self.db.wishlistsImp or {})[name] or {} end

    -- texte des envois découpés (Guild Tool : Comm.lua) : n<nombre>; s<long>:<texte> t f {…}
    local function ser(v, out)
        local tv = type(v)
        if tv == "number" then out[#out + 1] = "n" .. v .. ";"
        elseif tv == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
        elseif tv == "boolean" then out[#out + 1] = v and "t" or "f"
        elseif tv == "table" then
            out[#out + 1] = "{"
            for k, x in pairs(v) do
                local tk, tx = type(k), type(x)
                if (tk == "string" or tk == "number") and tx ~= "function" and tx ~= "userdata" then ser(k, out) ser(x, out) end
            end
            out[#out + 1] = "}"
        end
        return out
    end
    function ns.Serialize(v) return table.concat(ser(v, {})) end
    function ns.Deserialize(text)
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

    function ns:RequestRoster()
        if not IsInGuild() then return end
        if SetGuildRosterShowOffline and GetGuildRosterShowOffline and not GetGuildRosterShowOffline() then SetGuildRosterShowOffline(true) end
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() elseif GuildRoster then GuildRoster() end
    end
    function ns:ScanRoster()
        local n = GetNumGuildMembers()
        if not n or n == 0 then return end
        local roster = {}
        for i = 1, n do
            local name, rankName, rankIndex, level, _, _, _, _, online, _, class = GetGuildRosterInfo(i)
            if name then roster[name:match("^([^%-]+)") or name] = { c = class, l = level, on = online and true or nil, rk = ns.OfficerRank(rankName, rankIndex) or nil } end
        end
        self.db.roster = roster
    end
end

---------------------------------------------------------------------------
-- Démarrage
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
local scanPending
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON then return end
        if G then
            -- phases de la guilde (éditées dans l'appli) : celles de Guild Tool, pas celles de la copie de Data.lua
            ns.PHASES = G.PHASES
        else
            ns:InitDB()
        end
    elseif event == "PLAYER_LOGIN" then
        local a = ns.db and ns.db.appearance or {}
        -- couleurs de l'appli / de Guild Tool (base, surbrillance) pour la fenêtre /tlc
        if ns.ApplyPalette then pcall(ns.ApplyPalette, a.base or "#1e1f24") end
        if ns.ApplyHighlight then pcall(ns.ApplyHighlight, a.hl or "#6f7cff") end
        if not G then ns:RequestRoster() end
    elseif event == "GUILD_ROSTER_UPDATE" and not G and ns.db and not scanPending then
        scanPending = true
        C_Timer.After(15, function() scanPending = false ns:ScanRoster() end)
    end
end)
