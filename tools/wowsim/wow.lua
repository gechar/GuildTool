-- API WoW simulée (juste ce qu'il faut pour charger l'addon et tester sa logique hors du jeu)
local function stub(name)
    local o = {}
    return setmetatable(o, {
        __index = function(t, k)
            local f = function(self, ...) return stub(k) end
            rawset(t, k, f)
            return f
        end,
        __call = function() return stub(name) end,
    })
end
SIM = { frames = {}, out = {}, timers = {}, now = 1795600000, clock = 0 }

local Frame = {}
local NOOP = function() return nil end
-- méthode du jeu (nom en majuscule) inconnue : ne fait rien ; champ (minuscule) inconnu : nil
Frame.__index = function(t, k)
    local v = rawget(Frame, k)
    if v then return v end
    if type(k) == "string" and (k:match("^Get.*Texture$") or k:match("^Get.*FontString$")) then
        return function(self) self["_" .. k] = self["_" .. k] or setmetatable({ events = {}, scripts = {}, shown = true, kind = k }, Frame) return self["_" .. k] end
    end
    if type(k) == "string" and k:match("^Create") then return function() return setmetatable({ events = {}, scripts = {}, shown = true, kind = k }, Frame) end end
    if type(k) == "string" and k:match("^%u") then return NOOP end
    return nil
end
local function obj(kind) return setmetatable({ events = {}, scripts = {}, shown = true, kind = kind }, Frame) end
function Frame:CreateTexture() local o = obj("Texture") o._parent = self return o end
function Frame:CreateMaskTexture() return obj("MaskTexture") end
function Frame:CreateAnimationGroup() return obj("AnimationGroup") end
function Frame:CreateAnimation() return obj("Animation") end
function Frame:SetText(t) self._t = t end
function Frame:GetText() return self._t end
function Frame:GetStringWidth() return 50 end
function Frame:GetStringHeight() return 12 end
function Frame:GetFont() return "font", 12 end
function Frame:GetDrawLayer() return "ARTWORK", 0 end
function Frame:GetTextColor() return 1, 1, 1, 1 end
function Frame:GetTop() return 100 end
function Frame:GetBottom() return 0 end
function Frame:GetCenter() return 50, 50 end
function Frame:GetAlpha() return 1 end
function Frame:GetNumPoints() return 0 end
function Frame:GetVerticalScrollRange() return 0 end
function Frame:GetHorizontalScrollRange() return 0 end
function Frame:GetVerticalScroll() return 0 end
function Frame:GetHorizontalScroll() return 0 end
function Frame:IsVisible() return self.shown end
function Frame:HasFocus() return false end
function Frame:GetObjectType() return self.kind end
function Frame:RegisterEvent(e) self.events[e] = true end
function Frame:UnregisterEvent(e) self.events[e] = nil end
function Frame:SetScript(n, fn) self.scripts[n] = fn end
function Frame:GetScript(n) return self.scripts[n] end
function Frame:HookScript(n, fn) self.scripts[n] = fn end
function Frame:IsShown() return self.shown end
function Frame:Show() self.shown = true end
function Frame:Hide() self.shown = false if self.scripts.OnHide then self.scripts.OnHide(self) end end
function Frame:SetShown(v) self.shown = v and true or false end
function Frame:IsMouseOver() return false end
function Frame:CreateFontString() local o = obj("FontString") o._parent = self return o end
function Frame:GetLeft() return 0 end
function Frame:GetRight() return 100 end
function Frame:GetWidth() return 100 end
function Frame:GetHeight() return 20 end
function Frame:GetChildren() return end
function Frame:GetEffectiveScale() return 1 end
function Frame:GetScale() return 1 end
function Frame:GetFrameLevel() return 1 end
function Frame:GetParent() return self._parent or UIParent end

function CreateFrame(kind, name, parent)
    local f = setmetatable({ events = {}, scripts = {}, shown = true, kind = kind, _parent = parent }, Frame)
    SIM.frames[#SIM.frames + 1] = f
    if name then _G[name] = f end
    return f
end
function SIM.fire(event, ...)
    for _, f in ipairs(SIM.frames) do
        if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end
-- minuteries : exécutées par SIM.run(secondes)
local function addTimer(d, fn, rep)
    local t = { at = SIM.clock + d, fn = fn, rep = rep, d = d }
    t.Cancel = function(self) self.dead = true end
    SIM.timers[#SIM.timers + 1] = t
    return t
end
C_Timer = {
    After = function(d, fn) addTimer(d, fn) end,
    NewTimer = function(d, fn) return addTimer(d, fn) end,
    NewTicker = function(d, fn) return addTimer(d, fn, true) end,
}
function SIM.run(sec)
    local stop = SIM.clock + sec
    while true do
        table.sort(SIM.timers, function(a, b) return a.at < b.at end)
        local t = SIM.timers[1]
        if not t or t.at > stop then break end
        table.remove(SIM.timers, 1)
        SIM.clock = t.at
        if not t.dead then
            t.fn(t)
            if t.rep then t.at = SIM.clock + t.d SIM.timers[#SIM.timers + 1] = t end
        end
    end
    SIM.now = SIM.now + (stop - SIM.clock)
    SIM.clock = stop
end
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() return true end,
    SendAddonMessage = function(prefix, msg, chan) SIM.out[#SIM.out + 1] = msg return true end,
}
function time(t) if t then return os.time(t) end return math.floor(SIM.now + SIM.clock) end
function date(f, t) return os.date(f, t or time()) end
function GetTime() return SIM.clock end
function GetCursorPosition() return 640, 400 end
function IsMouseButtonDown() return false end
strlower, strupper, strsub, strfind, format = string.lower, string.upper, string.sub, string.find, string.format
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
tinsert, tremove = table.insert, table.remove
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function debugprofilestop() return os.clock() * 1000 end
function CopyTable(t) local o = {} for k, v in pairs(t) do o[k] = type(v) == "table" and CopyTable(v) or v end return o end
unpack = table.unpack or unpack
function hooksecurefunc() end
function IsInGuild() return true end
function IsGuildLeader() return false end
function InCombatLockdown() return false end
SIM.me = "Badboi"
SIM.class = "PALADIN"
function UnitName() return SIM.me end
function UnitClass() return "Paladin", SIM.class end
RANDOM_ROLL_RESULT = "%s rolls %d (%d-%d)"
function UnitLevel() return 60 end
-- grade : SIM.rank = { nom, index } (par défaut « Member », 4)
function GetGuildInfo() local r = SIM.rank or {} return "TWO", r[1] or "Member", r[2] or 4 end
-- grades de la guilde (Settings > Admin : grades d'officier) : SIM.ranks = { noms }, 1 = Guild Master
local RANKS = { "Guild Master", "Officier", "Veteran", "Raider", "Member", "Recrue" }
function GuildControlGetNumRanks() return #(SIM.ranks or RANKS) end
function GuildControlGetRankName(i) return (SIM.ranks or RANKS)[i] end
SIM.roster = {}
function GetNumGuildMembers() return #SIM.roster end
function GetGuildRosterInfo(i)
    local r = SIM.roster[i]
    -- r[6] = { nom du grade, index } (par défaut « Member », 4)
    local rk = r[6] or {}
    return r[1], rk[1] or "Member", rk[2] or 4, r[3] or 60, "", "", r[5] or "", "", r[4] or false, 0, r[2]
end
function SetGuildRosterShowOffline() end
function GetGuildRosterShowOffline() return true end
C_GuildInfo = { GuildRoster = function() end }
SlashCmdList = {}
UIParent = CreateFrame("Frame")
UIErrorsFrame = { AddMessage = function(_, m) SIM.errors = (SIM.errors or 0) + 1 SIM.lastError = m end }
UISpecialFrames = {}
GameTooltip = stub("tip")
ChatFontNormal = stub("font")
Minimap = CreateFrame("Frame")
SIM.print = print
function print(...) end
debugstack = function() return "" end
GetProfessions = function() return nil end
GetInventoryItemID = function() return nil end
C_Item = { GetItemInfo = function() return nil end }
C_EquipmentSet = { GetEquipmentSetIDs = function() return {} end }
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a, GetRGB = function(s) return s.r, s.g, s.b end, GetRGBA = function(s) return s.r, s.g, s.b, s.a end } end
SIM.loaded = {}
C_AddOns = { IsAddOnLoaded = function(n) return SIM.loaded[n] and true or false end }
function GetLocale() return "enUS" end
STANDARD_TEXT_FONT = "Fonts/FRIZQT__.TTF"
function IsInRaid() return false end
function IsInGroup() return false end
function GetNumGroupMembers() return 0 end
NUM_BAG_SLOTS = 4
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemLink = function() return nil end,
                GetContainerItemInfo = function() return nil end }
function GetInstanceInfo() return "Orgrimmar", "none" end
function GetNumLootItems() return 0 end
