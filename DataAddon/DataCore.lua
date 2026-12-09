-- GuildTool_Data : addon léger, sans fenêtre, pour les joueurs qui ne veulent pas de l'addon Guild Tool complet.
-- Il relève les infos de ses persos (métiers, équipement, sets, talents des deux spés, recettes) et :
--   - les garde dans ses SavedVariables (GuildToolDataDB), lues par l'appli Guild Tool à la déconnexion / au /reload ;
--   - les envoie à la guilde (messages de l'addon « GuildTool »), pour que ceux qui ont l'appli les enregistrent.
-- Pseudo Discord demandé une fois (sans l'appli), comme l'addon complet. Mêmes messages que l'addon complet : ses
-- fichiers Comm.lua, Identity.lua et Locale.lua sont copiés ici par Bridge/package_addon.py (ne pas les modifier ici).
-- Addon complet chargé : celui-ci ne fait rien (l'addon complet fait déjà tout).
local ADDON, ns = ...
ns.light = true

local function lower(s) return s and strlower(s) or nil end
ns.lower = lower
local IsLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded

---------------------------------------------------------------------------
-- Base (mêmes clés que GuildToolDB, lue de la même façon par l'appli)
---------------------------------------------------------------------------
function ns:InitDB()
    GuildToolDataDB = GuildToolDataDB or {}
    local db = GuildToolDataDB
    db.v = 1
    for _, k in ipairs({ "roster", "chars", "items", "myChars", "tags", "dir", "specPicks", "charTags", "officers", "admins", "hidden" }) do
        db[k] = db[k] or {}
    end
    db.appearance = db.appearance or { lang = (GetLocale and GetLocale() == "frFR") and "fr" or "en" }
    self.db = db
    -- Import.lua de cet addon (écrit par l'appli si elle est installée) : vu par Identity.lua comme celui de l'addon complet
    local imp = type(GuildToolDataImport) == "table" and GuildToolDataImport or nil
    GuildToolImport = imp
    if imp then
        db.hidden = type(imp.hidden) == "table" and imp.hidden or db.hidden
        if type(imp.charTags) == "table" then db.charTags = imp.charTags end
        if type(imp.officers) == "table" then db.officers = imp.officers end
        ns.MergeOfficerRanks(db, imp)
        if type(imp.admins) == "table" then db.admins = imp.admins end
        if imp.lang then db.appearance.lang = imp.lang end
    end
    self:MergeIdentity()
end

---------------------------------------------------------------------------
-- Ce dont Comm.lua et Identity.lua ont besoin (version réduite de Core.lua)
---------------------------------------------------------------------------
-- Nom complet du perso tel que le roster le connaît (« Sundance Pal » : prénom + nom sur Forever)
function ns:MyName()
    local short = UnitName("player")
    if not short or short == UNKNOWNOBJECT then return nil end
    if self.myFull then return self.myFull end
    local _, class = UnitClass("player")
    for i = 1, (IsInGuild() and GetNumGuildMembers() or 0) do
        local name, _, _, _, _, _, _, _, _, _, cls = GetGuildRosterInfo(i)
        name = name and (name:match("^([^%-]+)") or name)
        if name and cls == class and (name == short or name:match("^(%S+)") == short) then
            self.myFull = name
            if name ~= short then
                for _, k in ipairs({ "chars", "myChars" }) do
                    local t = self.db[k]
                    if t[short] ~= nil and t[name] == nil then t[name] = t[short] end
                    t[short] = nil
                end
            end
            return name
        end
    end
    return short
end
function ns:RecordMyChar()
    local name, level = self:MyName(), UnitLevel("player")
    local _, class = UnitClass("player")
    if name then self.db.myChars[name] = { c = class, l = level, t = time() } end
end
function ns:IsHidden(name) return self.db.hidden[name] and true or false end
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
-- officier : liste de l'appli, ou grade de guilde d'officier (roster : rk)
function ns:IsOfficer(name)
    name = name and (name:match("^([^%-]+)") or name)
    if name == nil then return false end
    if self.db.officers[name] == true then return true end
    local r = (self.db.roster or {})[name]
    return r ~= nil and r.rk == true
end
function ns:IsAdmin(name)
    name = name and (name:match("^([^%-]+)") or name)
    return name ~= nil and self.db.admins[name] == true
end
function ns:MayEdit() return false end
function ns:Invalidate() end
function ns:LogReceived() end
function ns:LogPending() end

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
        if name then
            name = name:match("^([^%-]+)") or name
            roster[name] = { c = class, l = level, tag = self:TagOf(name), on = online and true or nil, rk = ns.OfficerRank(rankName, rankIndex) or nil }
        end
    end
    self.db.roster = roster
    self.db.guild = GetGuildInfo("player")
    self.db.rosterT = time()
end
function ns:ApplyCharTags()
    for name, tag in pairs(self.db.charTags or {}) do
        local r = self.db.roster[name]
        if r and type(tag) == "string" then r.tag = lower(tag) end
    end
end

---------------------------------------------------------------------------
-- Fenêtre du pseudo Discord (Identity.lua) : outils graphiques réduits (police du jeu)
---------------------------------------------------------------------------
local C = {
    bg = { 0.118, 0.122, 0.141 }, input = { 0.184, 0.192, 0.220 }, border = { 0.220, 0.227, 0.263 },
    hover = { 0.227, 0.239, 0.278 }, text = { 0.925, 0.929, 0.945 }, mute = { 0.604, 0.620, 0.663 },
    accent = { 0.435, 0.486, 1 }, ok = { 0.247, 0.749, 0.498 }, red = { 1, 0.42, 0.42 }, white = { 1, 1, 1 },
    hl = { 0.435, 0.486, 1 },
}
ns.C = C
function ns.SetFont(fs, size) fs:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size or 12, "") end
function ns.Text(parent, size, _, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    ns.SetFont(fs, size)
    local c = color or C.text
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end
function ns.Tex(parent, color, layer, alpha)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(color[1], color[2], color[3], alpha or 1)
    return t
end
function ns.Fill(frame, color, alpha)
    local t = ns.Tex(frame, color, "BACKGROUND", alpha)
    t:SetAllPoints()
    frame.bg = t
    return t
end
function ns.Border(frame, color, alpha)
    local e = {}
    for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT", 0 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0 }, { "TOPLEFT", "BOTTOMLEFT", 1 }, { "TOPRIGHT", "BOTTOMRIGHT", 1 } }) do
        local t = ns.Tex(frame, color, "BORDER", alpha)
        t:SetPoint(p[1]) t:SetPoint(p[2])
        if p[3] == 1 then t:SetWidth(1) else t:SetHeight(1) end
        e[i] = t
    end
    frame.edges = e
    return e
end
function ns.SetBorderColor(frame, color, alpha)
    for _, t in ipairs(frame.edges) do t:SetColorTexture(color[1], color[2], color[3], alpha or 1) end
end
function ns.Button(parent, text, w, h, primary)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h)
    ns.Fill(b, primary and C.accent or C.input)
    ns.Border(b, primary and C.accent or C.border)
    b.label = ns.Text(b, 11.5, 600, primary and C.white or C.text)
    b.label:SetPoint("CENTER")
    b.label:SetText(text)
    return b
end

---------------------------------------------------------------------------
-- Démarrage : rien si l'addon complet est là
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
local scanPending
f:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON and not IsLoaded("GuildTool") then
            ns:InitDB()
        elseif arg1 == "GuildTool" then
            ns.db = nil                       -- addon complet chargé après celui-ci : il fait tout
        end
    elseif not ns.db then
        return
    elseif event == "PLAYER_LOGIN" then
        ns:RequestRoster()
    elseif event == "GUILD_ROSTER_UPDATE" and not scanPending then
        -- CPU : roster relu au plus une fois par minute (le jeu envoie cet événement toutes les quelques secondes)
        scanPending = true
        local wait = math.max(1, 60 - (GetTime() - (ns.rosterScanT or -1e9)))
        C_Timer.After(wait, function()
            scanPending = false
            ns.rosterScanT = GetTime()
            if ns.db then ns:ScanRoster() ns:ApplyCharTags() ns:ApplyMyTag() end
        end)
    end
end)

SLASH_GUILDTOOLDATA1 = "/gtdata"
SlashCmdList.GUILDTOOLDATA = function(msg)
    msg = strtrim(msg or "")
    if not ns.db then
        -- addon complet chargé : c'est lui qui envoie et reçoit ; sa fenêtre de diagnostic s'ouvre d'ici aussi
        local G = _G.GuildToolNS
        if (msg == "debug" or msg == "data debug") and G and G.DataDebug then G:DataDebug() return end
        print("|cff6f7cffGuild Tool Data|r: the full Guild Tool addon is loaded, it does everything (its window: " .. tostring(SLASH_GUILDTOOL1 or "/gt") .. ", data debug: " .. tostring(SLASH_GUILDTOOL1 or "/gt") .. " data debug).")
        return
    end
    if msg == "discord" then ns:AskDiscordTag() return end
    if msg == "talents" then ns:TalentDiag() return end
    if msg == "debug" or msg == "data debug" then ns:DataDebug() return end
    -- par défaut : relevé et envoi tout de suite, et ce qui a été trouvé
    ns.commErrors = nil
    ns:SendMyInfo(true)
    local c = ns.db.chars[ns:MyName() or ""] or {}
    local n = function(t) local k = 0 for _ in pairs(t or {}) do k = k + 1 end return k end
    print(("|cff6f7cffGuild Tool Data|r: %d professions, %d items worn, %d equipment sets, %d talent specs saved and sent to the guild. Discord: %s."):format(
        n(c.profs), n(c.gear), n(c.sets), n(c.talents), ns:MyTag() or "none (/gtdata discord)"))
    for what, err in pairs(ns.commErrors or {}) do print("|cffff6b6bGuild Tool Data|r " .. what .. ": " .. tostring(err)) end
end
