-- GuildTool : identité Discord des joueurs, appli (exe / GuildTool Sync) qui tourne, spés et Main choisies
--
-- Appli : Import.lua « app = { on, kind, t } » (écrit par l'exe ou GuildTool Sync à leur lancement, « on » faux à
-- leur fermeture), relu à la connexion / au /reload. Un joueur sans l'appli donne une fois son pseudo Discord
-- (fenêtre de l'addon) : gardé pour le compte (GuildToolDB.discordTag) et annoncé à la guilde avec ses persos.
-- Les pseudos des officiers / admins du serveur Discord ne peuvent être pris ainsi que par un perso au grade de guilde
-- d'officier (ns.OfficerRank : 3 plus hauts grades, ou nom avec officier / officer / guild master).
--
-- Messages de l'addon (préfixe « GuildTool », canal GUILD) ajoutés ici :
--   "E\t<perso>\t<appli 1/0>\t<pseudo ou ->\t<autres persos du compte, séparés par des virgules>"
--   "K\t<perso>\t<spé principale>\t<spé secondaire>\t<Main 0/1/2>\t<date>"   spés / Main choisies dans Members
--   "r\t<perso>"        demande à ce perso toutes ses infos ;  "R\tnoexe" : à tous les persos connectés sans l'appli
--   "Y\t<perso>\t<date de mon annuaire>"   demande l'annuaire Discord (joueur sans l'appli) ; réponse d'un joueur
--                       avec l'appli : envoi découpé (clé « D ») {t, d = annuaire, c = pseudos des persos partagés,
--                       o = persos des officiers, a = persos des admins, p = spés choisies}
-- Le jeu ne lit plus la note de guilde : pseudo du perso = celui de l'appli (perso partagé), sinon celui annoncé en jeu.
local _, ns = ...
-- couleurs (ns.C) : définies par UI.lua, chargé après ce fichier -> lues à la création de la fenêtre
local PREFIX = "GuildTool"

local function L(...) return ns.L(...) end
local function short(n) return n and (n:match("^([^%-]+)") or n) or nil end
local function first(n) return n and n:match("^(%S+)") or n end
local function lower(s) return s and strlower(s) or nil end

---------------------------------------------------------------------------
-- Appli qui tourne, pseudo du compte
---------------------------------------------------------------------------
-- Import.lua écrit par l'appli de CE PC : ses persos (imp.mine) contiennent le perso joué ou un autre de mes persos.
-- Copié d'un autre PC (dossier d'addon partagé) : rien de ce qu'il dit de l'appli ni du pseudo n'est pris.
-- CPU : messages reçus en rafale (pseudos, spés, compos de toute la guilde) -> un seul rafraîchissement de la fenêtre
-- par fenêtre de temps (1,5 s par défaut) au lieu d'un par message ; jamais en combat (reporté à la fin du combat)
local regen
function ns:RefreshSoon(delay)
    if not self.Refresh or self.refreshSoon then return end
    self.refreshSoon = true
    C_Timer.After(delay or 1.5, function()
        self.refreshSoon = nil
        if not (self.frame and self.frame:IsShown()) then return end
        if InCombatLockdown() then
            if not regen then
                regen = CreateFrame("Frame")
                regen:SetScript("OnEvent", function(f)
                    f:UnregisterEvent("PLAYER_REGEN_ENABLED")
                    if ns.frame and ns.frame:IsShown() then ns:RefreshSoon(1) end
                end)
            end
            regen:RegisterEvent("PLAYER_REGEN_ENABLED")
            return
        end
        self:Refresh()
    end)
end

function ns:ImportMine()
    local imp = type(GuildToolImport) == "table" and GuildToolImport or nil
    if not imp then return false end
    if type(imp.mine) ~= "table" then return true end          -- appli d'avant la 2.36.3 : pas de liste
    local me = self:MyName()
    if me and imp.mine[me] then return true end
    for n in pairs(self.db and self.db.myChars or {}) do if imp.mine[n] then return true end end
    return false
end

-- l'appli (ou GuildTool Sync) tournait à la connexion / au dernier /reload (2 jours sans nouvelle : plus sûr), sur ce PC
function ns:AppOn()
    local a = type(GuildToolImport) == "table" and GuildToolImport.app
    return type(a) == "table" and a.on and (time() - (tonumber(a.t) or 0)) < 2 * 86400 and self:ImportMine() and true or false
end

-- pseudo Discord du compte : celui de l'appli connectée, sinon celui donné en jeu
function ns:MyTag()
    local imp = type(GuildToolImport) == "table" and GuildToolImport or {}
    if self:AppOn() and type(imp.myTag) == "string" and imp.myTag ~= "" then return lower(imp.myTag) end
    return self.db and self.db.discordTag or nil
end

-- pseudo d'un perso : appli (perso partagé par son joueur) > annoncé en jeu > mes persos
function ns:TagOf(name)
    local db = self.db
    if not (db and name) then return nil end
    local t = (db.charTags or {})[name]
    if type(t) == "string" and t ~= "" then return lower(t) end
    local e = (db.tags or {})[name]
    if type(e) == "table" and e.u then return lower(e.u) end
    if (db.myChars or {})[name] then return self:MyTag() end
    return nil
end

-- pseudo réservé : officier / admin du serveur Discord (annuaire), ou pseudo d'un perso d'officier connu
function ns:ProtectedTag(u)
    u = lower(u)
    if not u then return false end
    local e = (self.db.dir or {})[u]
    if type(e) == "table" and (e.o or e.a or e.own) then return true end
    for name, t in pairs(self.db.charTags or {}) do
        if lower(t) == u and ((self.db.officers or {})[name] or (self.db.admins or {})[name]) then return true end
    end
    return false
end

-- perso au grade de guilde d'officier (roster) ; moi : mon grade lu tout de suite
function ns:RankOfficer(name)
    if name and name == self:MyName() then
        local _, rn, ri = GetGuildInfo("player")
        if ri and ns.OfficerRank and ns.OfficerRank(rn, ri) then return true end
    end
    local r = name and (self.db.roster or {})[name]
    return r ~= nil and r.rk == true
end

-- entrée de l'annuaire Discord d'un pseudo : { n = nom sur le serveur, r / rc = rôle et couleur, own = propriétaire }
function ns:DirEntry(tag)
    local e = tag and (self.db.dir or {})[lower(tag)]
    return type(e) == "table" and e or nil
end

-- spé principale choisie (base de rôle : Shockadin = Retribution), nil = aucune
function ns:PickedSpec(name)
    local m = name and self.db and (self.db.specPicks or {})[name]
    return m and m.m and ns.BaseSpec(m.m) or nil
end

-- le perso utilise l'addon : un de ses messages reçu dans cette session (moi : toujours)
function ns:AddonLive(name)
    if name == self:MyName() then return true end
    return (self.exeLive or {})[name] ~= nil or (self.addonLive or {})[name] == true
end

-- le perso utilise l'appli : annoncé dans cette session (moi : Import.lua)
function ns:ExeLive(name)
    if name == self:MyName() then return self:AppOn() end
    return (self.exeLive or {})[name] == true
end

---------------------------------------------------------------------------
-- Import.lua -> base : annuaire, spés choisies, pseudo du compte
---------------------------------------------------------------------------
function ns:MergeIdentity()
    local db, imp = self.db, type(GuildToolImport) == "table" and GuildToolImport or {}
    db.tags = db.tags or {}
    db.dir = db.dir or {}
    db.specPicks = db.specPicks or {}
    if type(imp.discordDir) == "table" and (tonumber(imp.discordDirT) or 0) >= (db.dirT or 0) and next(imp.discordDir) then
        db.dir, db.dirT = imp.discordDir, tonumber(imp.discordDirT) or 0
    end
    for name, p in pairs(type(imp.specPicks) == "table" and imp.specPicks or {}) do
        local cur = db.specPicks[name]
        if type(p) == "table" and (not cur or (p.t or 0) > (cur.t or 0)) then db.specPicks[name] = CopyTable(p) end
    end
    if self:AppOn() and type(imp.myTag) == "string" and imp.myTag ~= "" then
        db.discordTag, db.discordTagT, db.discordTagApp, db.discordTagOwn = lower(imp.myTag), db.discordTagT or time(), true, nil
    elseif not self:ImportMine() and db.discordTag and not db.discordTagOwn and (db.discordTagApp or db.discordTag == lower(imp.myTag)) then
        -- pseudo repris d'un Import.lua d'un autre PC : effacé (la fenêtre du pseudo le redemandera). Jamais un pseudo
        -- tapé en jeu (discordTagOwn) : sinon redemandé à chaque connexion sans l'appli
        db.discordTag, db.discordTagT, db.discordTagApp = nil, nil, nil
        for name in pairs(db.myChars or {}) do db.tags[name] = nil end
    end
    -- pseudo d'officier / admin pris en jeu par un autre perso que les siens (partagés par l'appli) : retiré
    for name, e in pairs(db.tags) do
        if type(e) == "table" and e.u and self:ProtectedTag(e.u) and (db.charTags or {})[name] ~= e.u
           and not (db.myChars[name] and (self:AppOn() or db.discordTagOwn)) and not self:RankOfficer(name) then
            db.tags[name] = nil
            local r = (db.roster or {})[name]
            if r and r.tag == e.u then r.tag = nil end
        end
    end
end

-- mon pseudo posé sur mes persos (base, roster)
function ns:ApplyMyTag()
    local tag = self:MyTag()
    if not tag then return end
    for name in pairs(self.db.myChars or {}) do
        local e = self.db.tags[name]
        if not (e and e.u == tag) then self.db.tags[name] = { u = tag, t = self.db.discordTagT or time() } end
        local r = self.db.roster[name]
        if r and not (self.db.charTags or {})[name] then r.tag = tag end
    end
    self:Invalidate()
end

---------------------------------------------------------------------------
-- Spés et Main choisies (Members) : { m = principale, o = secondaire, mn = 1 Main / 2 Main², t }
---------------------------------------------------------------------------
local BASE_SPEC = { Shockadin = "Retribution" }
function ns.BaseSpec(s) return s and (BASE_SPEC[s] or s) or nil end
function ns:SpecPick(name) return (self.db.specPicks or {})[name] or {} end
function ns:MainOf(name) return tonumber(self:SpecPick(name).mn) or 0 end
-- tri / autofill : Main, Main², puis les autres
function ns:MainRank(name)
    local v = self:MainOf(name)
    return v == 1 and 0 or v == 2 and 1 or 2
end

-- spés modifiables : officier, ou perso de mon compte / de mon pseudo
function ns:CanEditPicks(name)
    if not name or name:sub(1, 1) == "~" then return false end
    if self:IsOfficer(self:MyName()) then return true end
    if (self.db.myChars or {})[name] then return true end
    local mine, tag = self:MyTag(), self:TagOf(name)
    return mine ~= nil and tag == mine
end

local function sendPick(name, p)
    if not IsInGuild() then return end
    ns:CommSend(("K\t%s\t%s\t%s\t%d\t%d"):format(name, p.m or "-", p.o or "-", tonumber(p.mn) or 0, p.t or time()))
end

-- Main / Main² : un seul de chaque par joueur (même pseudo, ou mes persos) -> retiré des autres persos
local function samePlayer(a, b)
    if a == b then return true end
    local my = ns.db.myChars or {}
    if my[a] and my[b] then return true end
    local ta, tb = ns:TagOf(a), ns:TagOf(b)
    return ta ~= nil and ta == tb
end
local function uniqueMain(name, v, t, send)
    if not v or v == 0 then return end
    for n, p in pairs(ns.db.specPicks) do
        if n ~= name and tonumber(p.mn) == v and samePlayer(n, name) then
            p.mn, p.t = nil, t
            if send then sendPick(n, p) end
        end
    end
end

-- slot « m » / « o » : nom de spé (nil = celle des talents) ; « mn » : 1, 2 ou nil
function ns:SetSpecPick(name, slot, value)
    if not self:CanEditPicks(name) then
        UIErrorsFrame:AddMessage(L("Only the owner of this character or an officer can change it."), 1, 0.42, 0.42)
        return
    end
    local t = time()
    local p = self.db.specPicks[name] or {}
    if slot == "mn" then value = tonumber(value) end
    if value == 0 or value == "" then value = nil end
    p[slot], p.t = value, t
    self.db.specPicks[name] = p
    if slot == "mn" then uniqueMain(name, value, t, true) end
    sendPick(name, p)
    self:Invalidate()
    if self.Refresh then self:Refresh() end
end

---------------------------------------------------------------------------
-- Envoi : identité du perso connecté (avec SendMyInfo), demandes
---------------------------------------------------------------------------
function ns:SendIdentity()
    local me = self:MyName()
    if not (me and IsInGuild()) or self:IsHidden(me) then return end
    local others = {}
    for name in pairs(self.db.myChars or {}) do
        if name ~= me and not self:IsHidden(name) and #others < 8 then others[#others + 1] = name end
    end
    local msg = ("E\t%s\t%d\t%s\t%s"):format(me, self:AppOn() and 1 or 0, self:MyTag() or "-", table.concat(others, ","))
    ns:CommSend(msg:sub(1, 250))
end

-- Members : infos d'un perso connecté sans l'appli (nil = tous ceux-là)
local asked = {}
function ns:RequestCharInfo(name)
    if not IsInGuild() then return end
    asked[name or "*"] = GetTime()
    ns:CommSend(name and ("r\t" .. name) or "R\tnoexe")
end
function ns:RecentlyAsked(name) return asked[name or "*"] and GetTime() - asked[name or "*"] < 15 end

-- annuaire Discord : demandé à la connexion par un joueur sans l'appli (vide ou vieux d'un jour)
function ns:AskDirectory()
    if self:AppOn() or not IsInGuild() then return end
    if next(self.db.dir or {}) and time() - (self.db.dirGot or 0) < 86400 then return end
    ns:CommSend(("Y\t%s\t%d"):format(self:MyName() or "?", self.db.dirT or 0))
end

-- envoi découpé par la file d'envoi de Comm.lua (limite de débit des messages d'addon)
local function sendSlow(me, key, text) ns:CommSendLong(me, key, text, "NORMAL") end

local dirReply   -- réponse prévue (annulée si un autre joueur répond avant)
local function sendDirectory()
    dirReply = nil
    local me, db = ns:MyName(), ns.db
    if not (me and ns:AppOn() and next(db.dir or {})) then return end
    local picks = {}
    for n, p in pairs(db.specPicks or {}) do if (p.t or 0) > time() - 180 * 86400 then picks[n] = p end end
    sendSlow(me, "D", ns.Serialize({ t = db.dirT or 0, d = db.dir, c = db.charTags or {}, o = db.officers or {}, a = db.admins or {}, p = picks }))
end

---------------------------------------------------------------------------
-- Réception
---------------------------------------------------------------------------
-- nom annoncé dans le message = expéditeur réel (prénom comparé : le jeu donne « Prénom-Royaume »)
local function senderFirst(sender) return first((short(sender) or ""):gsub("%-", " ")) end
local function isSender(name, sender) return name ~= nil and senderFirst(sender) == first(name) end
-- perso du roster qui a envoyé le message
local function senderChar(sender)
    local s = senderFirst(sender)
    if not s then return nil end
    if ns.db.roster[s] then return s end
    for n in pairs(ns.db.roster) do if first(n) == s then return n end end
    return nil
end

local function setTag(name, u, t)
    if not (name and u) or (ns.db.charTags or {})[name] then return false end
    local e = ns.db.tags[name]
    if e and e.u == u then return false end
    ns.db.tags[name] = { u = u, t = t or time() }
    local r = ns.db.roster[name]
    if r then r.tag = u end
    return true
end

local function onIdentity(name, rest, sender)
    local flag, tag, others = rest:match("^([01])\t([^\t]*)\t?(.*)$")
    if not flag or not isSender(name, sender) then return end
    ns.exeLive = ns.exeLive or {}
    ns.exeLive[name] = flag == "1"
    local changed = false
    tag = lower(tag)
    -- pseudo réservé (officier / admin) : pris d'un message du jeu seulement si le perso a un grade d'officier
    if tag and tag ~= "-" and tag:match("^[%w_%.]+$") and (not ns:ProtectedTag(tag) or ns:RankOfficer(name)) then
        if setTag(name, tag) then changed = true end
        for other in (others or ""):gmatch("[^,]+") do
            if ns.db.roster[other] and setTag(other, tag) then changed = true end
        end
    end
    if changed then ns:Invalidate() end
    if ns.membersShown and ns.RefreshMembers then ns:RefreshSoon() end
end

-- spés / Main : un officier, ou le joueur du perso (même pseudo)
local function onPick(name, rest, sender)
    local m, o, mn, t = rest:match("^([^\t]*)\t([^\t]*)\t(%d)\t(%d+)$")
    t = tonumber(t)
    if not t or t > time() + 600 then return end
    local from = senderChar(sender)
    local ok = isSender(name, sender) or (from and (ns:IsOfficer(from) or samePlayer(from, name)))
    if not ok then return end
    local cur = ns.db.specPicks[name]
    if cur and (cur.t or 0) >= t then return end
    local p = { m = m ~= "-" and m or nil, o = o ~= "-" and o or nil, mn = tonumber(mn) ~= 0 and tonumber(mn) or nil, t = t }
    ns.db.specPicks[name] = p
    uniqueMain(name, p.mn, t, false)
    ns:Invalidate()
    ns:RefreshSoon()
end

-- un autre joueur envoie déjà l'annuaire : ma réponse prévue est annulée
function ns:OnDirectoryChunk()
    if dirReply then dirReply:Cancel() dirReply = nil end
end

-- annuaire reçu (joueur sans l'appli) : seulement d'un joueur qui a l'appli, plus récent que le mien
function ns:OnDirectory(text, name, sender)
    if self:AppOn() or not (self.exeLive or {})[name] or not isSender(name, sender) then return end
    local v = self.Deserialize(text)
    if type(v) ~= "table" or type(v.d) ~= "table" then return end
    local db = self.db
    if (tonumber(v.t) or 0) >= (db.dirT or 0) then db.dir, db.dirT = v.d, tonumber(v.t) or 0 end
    db.dirGot = time()
    -- sans Import.lua : pseudos des persos partagés, officiers et admins (droits en jeu, pseudos réservés)
    if type(v.c) == "table" and next(v.c) then db.charTags = v.c end
    if type(v.o) == "table" and next(v.o) then db.officers = v.o end
    if type(v.a) == "table" and next(v.a) then db.admins = v.a end
    for n, p in pairs(type(v.p) == "table" and v.p or {}) do
        local cur = db.specPicks[n]
        if type(p) == "table" and (p.t or 0) > ((cur and cur.t) or 0) then db.specPicks[n] = p end
    end
    -- mon pseudo pris entre-temps par un officier : à redemander
    -- (pseudo d'officier / admin tapé en jeu : gardé, même sur un perso sans grade d'officier)
    self:ApplyCharTags()
    self:ApplyMyTag()
    if self.Refresh then self:Refresh() end
end

-- appelé par Comm.lua pour les messages de ce fichier ; true = traité
function ns:OnIdentityMessage(msg, sender)
    local kind, name, rest = msg:match("^(%a)\t([^\t]+)\t?(.*)$")
    if not kind then return false end
    if kind == "R" and name == "noexe" then
        if not self:AppOn() and short(sender) ~= UnitName("player") then self:SendMyInfo(true) end
        return true
    elseif kind == "r" then
        if name == self:MyName() then self:SendMyInfo(true) end
        return true
    elseif kind == "E" then onIdentity(name, rest, sender) return true
    elseif kind == "K" then onPick(name, rest, sender) return true
    elseif kind == "Y" then
        -- un joueur sans l'appli demande l'annuaire : un seul joueur avec l'appli répond (délai au hasard)
        local theirs = tonumber(rest) or 0
        if self:AppOn() and next(self.db.dir or {}) and (self.db.dirT or 0) >= theirs and not isSender(self:MyName(), sender) and not dirReply then
            dirReply = C_Timer.NewTimer(1 + math.random() * 5, sendDirectory)
        end
        return true
    end
    return false
end

---------------------------------------------------------------------------
-- Fenêtre : pseudo Discord (joueur sans l'appli, jamais identifié)
---------------------------------------------------------------------------
local function normTag(s)
    s = strlower(strtrim(s or "")):gsub("^@", "")
    return s
end

local win
local function buildWindow()
    local C = ns.C
    local f = CreateFrame("Frame", "GuildToolDiscordTag", UIParent)
    f:SetSize(420, 196)
    f:SetPoint("CENTER", 0, 120)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    ns.Fill(f, C.bg, 0.97)
    ns.Border(f, C.hl)
    tinsert(UISpecialFrames, "GuildToolDiscordTag")
    f.title = ns.Text(f, 14, 700, C.white)
    f.title:SetPoint("TOPLEFT", 16, -14)
    f.text = ns.Text(f, 11, 400, C.mute)
    f.text:SetPoint("TOPLEFT", 16, -38)
    f.text:SetPoint("RIGHT", -16, 0)
    f.text:SetWordWrap(true)
    local e = CreateFrame("EditBox", nil, f)
    e:SetSize(388, 26)
    e:SetPoint("TOPLEFT", 16, -96)
    e:SetAutoFocus(true)
    e:SetMaxLetters(40)
    e:SetFontObject(ChatFontNormal)
    e:SetTextInsets(8, 8, 0, 0)
    ns.Fill(e, C.input)
    ns.Border(e, C.border)
    f.edit = e
    f.hint = ns.Text(f, 11, 600, C.mute)
    f.hint:SetPoint("TOPLEFT", e, "BOTTOMLEFT", 2, -6)
    f.hint:SetPoint("RIGHT", -16, 0)
    f.ok = ns.Button(f, "OK", 96, 24, true)
    f.ok:SetPoint("BOTTOMRIGHT", -16, 14)
    f.later = ns.Button(f, "Later", 96, 24)
    f.later:SetPoint("RIGHT", f.ok, "LEFT", -8, 0)
    -- aperçu : nom sur le serveur Discord du pseudo tapé, ou ce qui ne va pas
    local function check(force)
        local u = normTag(e:GetText())
        f.value, f.valid = u, false
        local hint, col = "", C.mute
        if u == "" then
            hint = ""
        elseif #u < 2 or #u > 32 or not u:match("^[a-z0-9_%.]+$") then
            hint, col = L("A Discord username has 2 to 32 characters: letters, numbers, _ and ."), C.red
        else
            -- pseudo d'officier / admin : permis ici (c'est mon compte, tapé par moi) ; les messages des AUTRES joueurs
            -- qui l'annoncent restent refusés sans grade d'officier (pas d'usurpation)
            local d = ns:DirEntry(u)
            if d then
                hint, col, f.valid = L("Discord: {0}", d.n or u) .. (d.r and ("  ·  " .. d.r) or ""), C.ok, true
            elseif next(ns.db.dir or {}) then
                hint, col = L("Not found on the guild's Discord server (your unique username, not your display name). OK again: keep it anyway."), { 0.95, 0.75, 0.35 }
                f.valid = force and f.warned == u
                f.warned = u
            else
                f.valid = true
            end
        end
        ns.SetFont(f.hint, 11, 600)
        f.hint:SetText(hint)
        f.hint:SetTextColor(col[1], col[2], col[3])
    end
    local function save()
        check(true)
        if not f.valid then return end
        ns:SetDiscordTag(f.value)
        f:Hide()
    end
    e:SetScript("OnTextChanged", function(_, user) if user then f.warned = nil end check(false) end)
    e:SetScript("OnEnterPressed", save)
    e:SetScript("OnEscapePressed", function() f:Hide() end)
    f.ok:SetScript("OnClick", save)
    f.later:SetScript("OnClick", function() ns.tagLater = true f:Hide() end)
    return f
end

function ns:AskDiscordTag()
    win = win or buildWindow()
    ns.SetFont(win.title, 14, 700)
    win.title:SetText(L("Your Discord account"))
    ns.SetFont(win.text, 11, 400)
    win.text:SetText(L("Guild Tool links your characters to your Discord account (raid sign-ups, comps, loot). Type your unique Discord username once (Discord > your profile, under your name). It is saved for this WoW account and shared with the guild."))
    win.later.label:SetText(L("Later"))
    win.edit:SetText(self.db.discordTag or "")
    win.edit:HighlightText()
    win.hint:SetText("")
    win:Show()
    win.edit:SetFocus()
end

function ns:SetDiscordTag(u)
    -- tapé en jeu : il appartient à ce compte (plus « venu de l'appli », jamais effacé au démarrage)
    self.db.discordTag, self.db.discordTagT, self.db.discordTagApp, self.db.discordTagOwn = lower(u), time(), nil, true
    self:ApplyMyTag()
    self:SendIdentity()
    print("|cff6f7cffGuildTool|r: " .. L("Discord account saved: {0}", u))
    if self.Refresh then self:Refresh() end
end

---------------------------------------------------------------------------
-- Démarrage
---------------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    if not ns.db then return end
    ns:MergeIdentity()
    ns:ApplyMyTag()
    C_Timer.After(12, function()
        ns:AskDirectory()
        -- jamais identifié, sans l'appli : pseudo demandé une fois (Later : à la prochaine connexion)
        if IsInGuild() and not ns:AppOn() and not ns.db.discordTag and not ns.tagLater then ns:AskDiscordTag() end
    end)
end)
