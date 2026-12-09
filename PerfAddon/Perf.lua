-- Guild Tool Perf : mesure en jeu du temps CPU et de la mémoire créée par chaque fonction de Guild Tool (et de /tlc).
-- /gtperf : fenêtre ; Start = les fonctions de GuildToolNS / GuildToolLC sont enveloppées (chrono + mémoire allouée
-- par appel), Stop = remises telles quelles. Mémoire de l'addon (et sa croissance en Ko/s = déchets créés) mise à jour
-- toutes les 2 s fenêtre ouverte. Temps « inclusif » : une fonction compte aussi celles qu'elle appelle.
local ADDON = ...

local stats, wrapped, running = {}, {}, false
local sortBy = "t"          -- t = temps total, kb = mémoire créée, n = appels
local startT = 0

local function now() return debugprofilestop() end
local function memKB() return collectgarbage("count") end

local function finish(st, t0, m0, ...)
    local dt, dm = now() - t0, memKB() - m0
    st.n = st.n + 1
    st.t = st.t + dt
    if dt > st.max then st.max = dt end
    if dm > 0 then st.kb = st.kb + dm end
    return ...
end

-- enveloppe toutes les fonctions d'une table d'addon (ns) ; label = préfixe affiché
local function wrapTable(tbl, label)
    if type(tbl) ~= "table" then return 0 end
    local n = 0
    for k, f in pairs(tbl) do
        if type(f) == "function" and type(k) == "string" then
            local key = label .. k
            local st = stats[key] or { name = key, n = 0, t = 0, max = 0, kb = 0 }
            stats[key] = st
            local orig = f
            tbl[k] = function(...)
                local t0, m0 = now(), memKB()
                return finish(st, t0, m0, orig(...))
            end
            wrapped[#wrapped + 1] = { tbl = tbl, k = k, orig = orig, w = tbl[k] }
            n = n + 1
        end
    end
    return n
end

local function start()
    if running then return end
    running = true
    startT = GetTime()
    local n = wrapTable(_G.GuildToolNS, "")
    if _G.GuildToolLC and _G.GuildToolLC ~= _G.GuildToolNS then n = n + wrapTable(_G.GuildToolLC, "tlc:") end
    print(("|cff6f7cffGuild Tool Perf|r: measuring %d functions."):format(n))
end

local function stop()
    if not running then return end
    for i = #wrapped, 1, -1 do
        local w = wrapped[i]
        -- remise seulement si personne ne l'a remplacée entre-temps
        if w.tbl[w.k] == w.w then w.tbl[w.k] = w.orig end
    end
    wipe(wrapped)
    running = false
end

local function reset()
    for _, st in pairs(stats) do st.n, st.t, st.max, st.kb = 0, 0, 0, 0 end
    startT = GetTime()
end

-- mémoire des addons (Mo) et sa croissance (Ko/s, moyenne sur l'échantillon précédent)
local updMem = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or UpdateAddOnMemoryUsage
local getMem = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
local memInfo = { gt = 0, lc = 0, rate = 0, lastT = nil, lastGT = nil }
local function sampleMem()
    if not (updMem and getMem) then return end
    updMem()
    local gt, lc = getMem("GuildTool") or 0, getMem("GuildTool_LC") or 0
    local t = GetTime()
    if memInfo.lastT and t > memInfo.lastT then memInfo.rate = math.max(0, (gt - memInfo.lastGT) / (t - memInfo.lastT)) end
    memInfo.gt, memInfo.lc, memInfo.lastT, memInfo.lastGT = gt, lc, t, gt
end

---------------------------------------------------------------------------
-- Fenêtre
---------------------------------------------------------------------------
local ROWS, ROW_H = 22, 17
local win
local function text(parent, size, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, size, "")
    fs:SetTextColor(r or 0.9, g or 0.9, b or 0.9)
    fs:SetJustifyH("LEFT")
    return fs
end
local function button(parent, label, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 20)
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.18, 0.19, 0.22, 1)
    b.bg = bg
    b.label = text(b, 11)
    b.label:SetPoint("CENTER")
    b.label:SetText(label)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function() bg:SetColorTexture(0.28, 0.30, 0.36, 1) end)
    b:SetScript("OnLeave", function() bg:SetColorTexture(0.18, 0.19, 0.22, 1) end)
    return b
end

local function fmtMB(kb) return ("%.1f MB"):format(kb / 1024) end

local function refresh()
    if not (win and win:IsShown()) then return end
    win.mem:SetText(("Guild Tool %s  (+%.0f KB/s)    /tlc %s    Lua total %s"):format(fmtMB(memInfo.gt), memInfo.rate, fmtMB(memInfo.lc), fmtMB(memKB())))
    local list = {}
    for _, st in pairs(stats) do if st.n > 0 then list[#list + 1] = st end end
    table.sort(list, function(a, b) return a[sortBy] > b[sortBy] end)
    local secs = math.max(1, GetTime() - startT)
    win.state:SetText((running and "|cff5fd37aMeasuring|r" or "|cffaaaaaaStopped|r") .. ("  ·  %d s  ·  sort: %s"):format(secs, sortBy == "t" and "time" or sortBy == "kb" and "memory" or "calls"))
    for i = 1, ROWS do
        local r, st = win.rows[i], list[i]
        if st then
            r.name:SetText(st.name)
            r.n:SetText(st.n)
            r.t:SetText(("%.1f"):format(st.t))
            r.avg:SetText(("%.2f"):format(st.t / st.n))
            r.max:SetText(("%.1f"):format(st.max))
            r.kb:SetText(("%.0f"):format(st.kb))
            r.ps:SetText(("%.1f"):format(st.t / secs))
            r:Show()
        else
            r:Hide()
        end
    end
end

local function createWin()
    win = CreateFrame("Frame", "GuildToolPerfFrame", UIParent)
    win:SetSize(700, 120 + ROWS * ROW_H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win:SetClampedToScreen(true)
    local bg = win:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.09, 0.094, 0.11, 0.96)
    local title = text(win, 13, 1, 1, 1)
    title:SetPoint("TOPLEFT", 10, -8)
    title:SetText("Guild Tool Perf")
    win.state = text(win, 11)
    win.state:SetPoint("LEFT", title, "RIGHT", 14, 0)
    win.mem = text(win, 11.5, 0.75, 0.85, 1)
    win.mem:SetPoint("TOPLEFT", 10, -30)
    local close = button(win, "x", 22, function() win:Hide() end)
    close:SetPoint("TOPRIGHT", -6, -6)
    local x = -34
    for _, spec in ipairs({
        { "Close", 60, function() win:Hide() end },
        { "GC", 50, function() collectgarbage("collect") sampleMem() refresh() end },
        { "Sort", 60, function() sortBy = sortBy == "t" and "kb" or sortBy == "kb" and "n" or "t" refresh() end },
        { "Reset", 60, function() reset() refresh() end },
        { "Start / Stop", 100, function() if running then stop() else start() end refresh() end },
    }) do
        local b = button(win, spec[1], spec[2], spec[3])
        b:SetPoint("TOPRIGHT", x, -6)
        x = x - spec[2] - 6
    end
    -- en-têtes : fonction | appels | ms total | ms moyen | ms max | Ko créés | ms / s
    local COLS = { { "Function", 10, 300 }, { "Calls", 316, 60 }, { "Total ms", 380, 70 }, { "Avg ms", 454, 60 },
                   { "Max ms", 518, 60 }, { "KB made", 582, 60 }, { "ms/s", 646, 50 } }
    for _, c in ipairs(COLS) do
        local h = text(win, 10.5, 0.6, 0.62, 0.68)
        h:SetPoint("TOPLEFT", c[2], -54)
        h:SetText(c[1])
    end
    win.rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, win)
        r:SetSize(680, ROW_H)
        r:SetPoint("TOPLEFT", 0, -70 - (i - 1) * ROW_H)
        if i % 2 == 0 then
            local z = r:CreateTexture(nil, "BACKGROUND")
            z:SetAllPoints()
            z:SetColorTexture(1, 1, 1, 0.03)
        end
        local keys = { "name", "n", "t", "avg", "max", "kb", "ps" }
        for ci, c in ipairs(COLS) do
            local fs = text(r, 11)
            fs:SetPoint("LEFT", c[2], 0)
            fs:SetWidth(c[3])
            r[keys[ci]] = fs
        end
        win.rows[i] = r
    end
    local help = text(win, 10, 0.55, 0.57, 0.62)
    help:SetPoint("BOTTOMLEFT", 10, 10)
    help:SetWidth(680)
    help:SetText("Start, play normally (raid, loot, open the windows), then look at the top lines. Total ms = CPU time (a function counts the ones it calls). KB made = memory created (garbage: grows the addon memory until the game frees it). GC = free the garbage now.")
    -- rafraîchi chaque seconde, mémoire toutes les 2 s (fenêtre ouverte seulement)
    local acc, accM = 0, 0
    win:SetScript("OnUpdate", function(_, el)
        acc, accM = acc + el, accM + el
        if accM >= 2 then accM = 0 sampleMem() end
        if acc >= 1 then acc = 0 refresh() end
    end)
    win:SetScript("OnShow", function() sampleMem() refresh() end)
    tinsert(UISpecialFrames, "GuildToolPerfFrame")
    win:Hide()   -- créée masquée : le 1er /gtperf l'ouvre
end

SLASH_GUILDTOOLPERF1 = "/gtperf"
SlashCmdList.GUILDTOOLPERF = function(msg)
    msg = strtrim(strlower(msg or ""))
    if not win then createWin() end
    if msg == "start" then start() elseif msg == "stop" then stop() elseif msg == "reset" then reset() end
    if msg == "" then win:SetShown(not win:IsShown()) else win:Show() end
    refresh()
end
