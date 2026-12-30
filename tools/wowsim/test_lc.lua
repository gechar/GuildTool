-- GuildTool_LC (/tlc) : seul (MODE=alone : fichiers de ../GuildTool_LC seulement) ou avec Guild Tool (MODE=base :
-- fichiers de Guild Tool, puis « @GuildTool_LC » et ceux de /tlc) : fenêtre, réglages, échange, données partagées
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end
local LC = NS.GuildTool_LC or ns
local withBase = NS.GuildTool ~= nil and NS.GuildTool ~= LC

GuildToolImport = nil
GuildToolLCImport = { t = 1, officers = { ["Badboi One"] = true }, lootDB = { { k = "x1", id = 19019, name = "Thunderfury", to = "Badboi One", t = 100, kind = "bis" } },
                      wishlists = { ["Badboi One"] = { { id = 19019, k = "bis" } } }, appearance = { lang = "fr", t = 5 } }
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
if withBase then SIM.fire("ADDON_LOADED", "GuildTool") end
SIM.fire("ADDON_LOADED", "GuildTool_LC")
SIM.fire("PLAYER_LOGIN")
SIM.fire("GUILD_ROSTER_UPDATE")
SIM.run(20)
IsShiftKeyDown = IsShiftKeyDown or function() return false end
IsControlKeyDown = IsControlKeyDown or function() return false end
-- détail déplié (replié par défaut à la 1re ouverture de la session) : les tests lisent les listes de noms
LC.lc.detailOpen = true
check(_G.GuildToolLC == LC, "GuildToolLC exporté")
if withBase then
    check(LC.db == NS.GuildTool.db and LC.db == GuildToolDB, "avec Guild Tool : sa base (GuildToolDB)")
    check(LC.PHASES == NS.GuildTool.PHASES, "phases de Guild Tool")
    check(type(LC.LootCompare) == "function", "« Compare looting » disponible")
else
    check(LC.db == GuildToolLCDB, "seul : GuildToolLCDB")
    check(LC:IsOfficer("Badboi One") and LC:MyName() == "Badboi One", "officiers et nom depuis l'import")
    check(#LC:LootRecords() == 1 and #LC:WishOf("Badboi One") == 1, "attributions et wishlists de l'import")
    check(LC.LootCompare == nil, "pas de « Compare looting »")
    check(LC.L("Cancel") == "Annuler", "langue de l'import (français)")
end
local steps = {
    { "/tlc", function() SlashCmdList.GUILDTOOLLC("") end },
    { "rafraîchissement", function() LC:LootRefresh() end },
    { "réglages", function() LC:LootSettings() end },
    { "/tlc trade", function() SlashCmdList.GUILDTOOLLC("trade") end },
    { "plein écran", function() LC:LootFullscreen() end },
    { "molette en plein écran", function()
        LC.lc.win.wheelScale(-1)
        assert(LC.lc.full, "reste plein écran")
    end },
    { "glisser en plein écran : quitte le plein écran", function()
        local top = LC.lc.win.title:GetParent()
        top:GetScript("OnDragStart")(top)
        top:GetScript("OnDragStop")(top)
        assert(not LC.lc.full, "plein écran quitté")
        assert(LC.db.ui.lootPoint[1] == "TOPLEFT", "place enregistrée")
    end },
    { "fermée en plein écran", function()
        LC:LootFullscreen()
        LC.lc.win:Hide()
        assert(not LC.lc.full, "plein écran quitté à la fermeture")
        LC.lc.win:Show()
    end },
    { "menu d'un joueur", function() LC:LootPlayersMenu(UIParent, "k", { "Badboi One" }, "Badboi One") end },
    { "relevé des sacs", function() LC:LootScan(true) end },
}
for _, s in ipairs(steps) do
    local okk, err = pcall(s[2])
    check(okk, s[1] .. (okk and "" or (" : " .. tostring(err))))
end
-- ajout à la main d'un objet des sacs : dans d.items et affiché dans la liste, avec ou sans Loot Dealer (autre joueur)
local LINK = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r"
C_Container = { GetContainerNumSlots = function(b) return b == 0 and 1 or 0 end,
                GetContainerItemLink = function(b, s) return b == 0 and s == 1 and LINK or nil end,
                GetContainerItemInfo = function(b, s) if b == 0 and s == 1 then return { hyperlink = LINK, iconFileID = 1 } end end }
local tip = _G.GuildToolLootTip
if tip then tip.NumLines = function() return 0 end tip.SetBagItem = function() end end
-- ajout à la main : seulement le Loot Dealer (moi) ; un autre joueur ne peut rien ajouter
for _, dealer in ipairs({ true, false }) do
    local okk, err = pcall(function()
        local d = LC.db.loot
        d.items, d.removed, d.dealer = {}, {}, dealer and LC:MyName() or "Other Guy"
        LC:LootRefresh()
        local w = LC.lc.win
        for _, b in ipairs({ w.add, w.scan, w.push, w.sw, w.sr, w.srBox }) do
            assert(b:IsShown() and (b.locked == nil) == dealer, "boutons du Loot Dealer : grisés pour les autres")
        end
        local key = "|cffa335ee|Hitem:19019::::::::60:::::|h[Thunderfury]|h|r@0:1"
        LC.lc.pick = { [key] = { key = key, link = LINK, name = "Thunderfury", q = 4, icon = 1, bag = 0, slot = 1 } }
        LC:LootAddPicked()
        assert((d.items[key] ~= nil) == dealer, "objet ajouté seulement par le Loot Dealer")
        local shown = 0
        for _, r in ipairs(LC.lc.win.rows or {}) do if r:IsShown() then shown = shown + 1 end end
        assert(shown == (dealer and 1 or 0), "lignes affichées : " .. shown)
        -- scan des sacs : rien pour un joueur qui n'est pas le Loot Dealer
        d.items = {}
        LC:LootScan(true)
        assert((next(d.items) == nil) == not dealer or dealer, "scan : rien hors Loot Dealer")
    end)
    check(okk, "ajout des sacs" .. (dealer and " (je suis le Loot Dealer)" or " (Loot Dealer = autre joueur)") .. (okk and "" or (" : " .. tostring(err))))
end
-- partage : seule la liste du Loot Dealer est reçue et affichée
do
    local okk, err = pcall(function()
        IsInRaid, IsInGroup = function() return true end, function() return true end
        GetNumGroupMembers = function() return 3 end
        local names = { "Badboi", "Other Guy", "Third" }
        local classes = { "PALADIN", "MAGE", "ROGUE" }
        UnitName = function(u) if u == "player" then return "Badboi" end local i = tonumber((u or ""):match("%d+")) return names[i] end
        local origClass = UnitClass
        UnitClass = function(u) local i = tonumber((u or ""):match("%d+")) if i then return classes[i], classes[i] end return origClass(u) end
        local d = LC.db.loot
        d.items, d.removed, d.dealer, d.dealerT = {}, {}, "Other Guy", 1
        local text = LC.Serialize({ k = "L", n = "Third", d = { items = { ["k-third"] = { link = LINK, id = 19019, t = time() } } } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "7\t1/1\t" .. text, "RAID", "Third-Realm")
        assert(not d.items["k-third"], "liste d'un joueur (pas Loot Dealer) ignorée")
        text = LC.Serialize({ k = "L", n = "Other Guy", d = { items = { ["k-other"] = { link = LINK, id = 19019, t = time() } } } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "8\t1/1\t" .. text, "RAID", "Other Guy-Realm")
        assert(d.items["k-other"] and d.items["k-other"].owner == "Other Guy", "liste du Loot Dealer reçue")
        d.items["k-old"] = { key = "k-old", owner = "Third", link = LINK, t = time() }   -- ancienne version : objet d'un joueur
        LC:LootRefresh()
        local shown = 0
        for _, r in ipairs(LC.lc.win.rows or {}) do if r:IsShown() then shown = shown + 1 end end
        assert(shown == 1, "seul l'objet du Loot Dealer affiché : " .. shown .. " " .. tostring(LC.lc.win.info:GetText()) .. " " .. tostring(LC.lc.win.rows[1] and LC.lc.win.rows[1].key))
        LC:LootStatus()
    end)
    check(okk, "partage avec le groupe" .. (okk and "" or (" : " .. tostring(err))))
end
-- PUSH sous la limite d'envoi du jeu (10 messages d'un coup, puis 1 par seconde ; 3 = refusé) : gros état (20 objets,
-- 25 réactions chacun avec l'équipement) ; le PUSH (liste des objets) passe en premier et en entier, puis tout l'état
do
    local okk, err = pcall(function()
        local orig = C_ChatInfo.SendAddonMessage
        local tokens, last, got = 10, GetTime(), {}
        C_ChatInfo.SendAddonMessage = function(prefix, msg)
            tokens = math.min(10, tokens + (GetTime() - last)) last = GetTime()
            if tokens < 1 then return 3 end
            tokens = tokens - 1
            got[#got + 1] = { msg = msg, t = GetTime() }
            return 0
        end
        local d = LC.db.loot
        d.items, d.reactions, d.dealer, d.dealerT = {}, {}, LC:MyName(), time()
        local t0 = time()
        for i = 1, 20 do
            local key = "Item-4000-0-40000000ABCD" .. i
            d.items[key] = { key = key, owner = LC:MyName(), link = LINK, id = 19019, t = t0, tradeEnd = t0 + 3000 }
            d.reactions[key] = {}
            for p = 1, 25 do
                d.reactions[key]["Player" .. p] = { k = "ms", t = t0, c = "WARRIOR", eq = { "item:19019::::::::60:::::::::", "item:17182::::::::60:::::::::" } }
            end
        end
        -- vieil objet échangé : plus envoyé
        d.items.old = { key = "old", owner = LC:MyName(), link = LINK, id = 19019, t = t0 - 9000, traded = true }
        -- objet d'un autre joueur que le Loot Dealer : pas dans le PUSH
        d.items.notdl = { key = "notdl", owner = "Third", link = LINK, id = 19019, t = t0, tradeEnd = t0 + 3000, attrib = "X" }
        local start = GetTime()
        local scan = LC.LootScan
        LC.LootScan = function() end   -- sacs vides du simulateur : les objets du test restent
        LC:LootPush()
        LC.LootScan = scan
        SIM.run(20)
        assert(not LC.lc.pushSending, "PUSH parti en moins de 20 s")
        SIM.run(900)
        -- réassemblage de chaque message (tous les morceaux arrivés)
        local msgs, kinds = {}, {}
        for _, g in ipairs(got) do
            local id, n, total, part = g.msg:match("^(%d+)\t(%d+)/(%d+)\t(.*)$")
            assert(#g.msg <= 255, "morceau trop long : " .. #g.msg)
            local m = msgs[id] or { parts = {}, total = tonumber(total) }
            msgs[id] = m
            m.parts[tonumber(n)] = part
            m.lastT = g.t
        end
        for _, m in pairs(msgs) do
            for i = 1, m.total do assert(m.parts[i], "morceau perdu") end
            local v = LC.Deserialize(table.concat(m.parts))
            assert(v, "message illisible")
            kinds[v.k] = { v = v, t = m.lastT - start }
        end
        assert(kinds.PUSH, "PUSH reçu")
        local n = 0
        for _ in pairs(kinds.PUSH.v.d.items) do n = n + 1 end
        assert(n == 20, "PUSH : 20 objets (" .. n .. ")")
        assert(kinds.ST and kinds.ST.v.d.reactions["Item-4000-0-40000000ABCD1"], "état complet (réactions) arrivé ensuite")
        assert(not kinds.ST.v.d.items.old, "objet échangé pas renvoyé")
        assert(not kinds.PUSH.v.d.items.notdl and not kinds.ST.v.d.items.notdl, "seulement les objets du Loot Dealer")
        say(("  PUSH arrivé en %.1f s, état complet en %.0f s (%d morceaux)"):format(kinds.PUSH.t, kinds.ST.t, #got))
        C_ChatInfo.SendAddonMessage = orig
        -- réception d'un PUSH d'un autre joueur : objets ajoutés, popup
        d.items, d.reactions, d.dealer = {}, {}, "Other Guy"
        local text = LC.Serialize({ k = "PUSH", n = "Other Guy", d = { n = 1, items = { ["k-p"] = { key = "k-p", owner = "Other Guy", link = LINK, id = 19019, t = t0, left = 600 } },
                                    open = true, openT = t0 + 5 } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "9\t1/1\t" .. text, "RAID", "Other Guy-Realm")
        assert(d.items["k-p"] and d.items["k-p"].owner == "Other Guy" and d.items["k-p"].tradeEnd, "objets du PUSH ajoutés")
        assert(d.open == true, "état d'ouverture du PUSH")
        assert(not (LC.lc.pushPop and LC.lc.pushPop:IsShown()), "PUSH discret : pas de popup")
        -- PUSH d'un Loot Dealer : seuls ses objets ; ses objets disparus de ses sacs retirés
        d.items["k-gone"] = { key = "k-gone", owner = "Other Guy", link = LINK, t = t0 }
        text = LC.Serialize({ k = "PUSH", n = "Other Guy", d = { n = 1, src = "Other Guy", items = { ["k-p"] = { key = "k-p", owner = "Other Guy", link = LINK, t = t0, left = 600 }, ["k-x"] = { key = "k-x", owner = "Third", link = LINK, t = t0 } } } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "10\t1/1\t" .. text, "RAID", "Other Guy-Realm")
        assert(d.items["k-p"] and not d.items["k-x"] and not d.items["k-gone"], "seulement les objets des sacs du Loot Dealer")
    end)
    check(okk, "PUSH sous la limite d'envoi" .. (okk and "" or (" : " .. tostring(err))))
end
-- réaction : sablier tant que le Loot Dealer n'a pas confirmé ; renvoyée ; confirmée (RK) -> sablier retiré.
-- « + » : joueur ajouté à la main (liste du raid, tri). Jets : deux demandes en même temps, chaque jet au bon objet
do
    local okk, err = pcall(function()
        local d = LC.db.loot
        local sent = {}
        local orig = C_ChatInfo.SendAddonMessage
        C_ChatInfo.SendAddonMessage = function(_, msg) local v = LC.Deserialize(msg:match("^%d+\t%d+/%d+\t(.*)$") or "") if v then sent[#sent + 1] = v end return 0 end
        d.items, d.reactions, d.dealer, d.dealerT, d.open = {}, {}, "Other Guy", time(), true
        d.items.k1 = { key = "k1", owner = "Other Guy", link = LINK, id = 19019, t = time(), tradeEnd = time() + 3000 }
        d.items.k2 = { key = "k2", owner = "Other Guy", link = "|cffa335ee|Hitem:17182::::::::60:::::|h[Sulfuras]|h|r", id = 17182, t = time(), tradeEnd = time() + 3000 }
        LC:LootReact("k1", "bis")
        assert(LC.lc.pend and LC.lc.pend.k1, "réaction en attente d'accusé")
        LC:LootRefresh()
        local function myBtn()
            for _, r in ipairs(LC.lc.win.rows) do
                if r:IsShown() and r.key == "k1" then for _, b in ipairs(r.cols.bis) do if b:IsShown() and b.player == LC:MyName() then return b end end end
            end
        end
        assert(myBtn() and myBtn().pend:IsShown(), "sablier affiché")
        local n0 = #sent
        SIM.run(7)
        local again = false
        for i = n0 + 1, #sent do if sent[i].k == "R" then again = true end end
        assert(again, "réaction renvoyée sans accusé")
        local t = LC.lc.pend.k1.r.t
        local text = LC.Serialize({ k = "RK", n = "Other Guy", d = { key = "k1", t = t } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "20\t1/1\t" .. text, "WHISPER", "Other Guy-Realm")
        assert(not LC.lc.pend.k1, "accusé reçu")
        assert(not myBtn().pend:IsShown(), "sablier retiré")
        -- Loot Dealer : confirme les réactions reçues
        d.dealer = LC:MyName()
        d.items.k1.owner, d.items.k2.owner = LC:MyName(), LC:MyName()
        sent = {}
        text = LC.Serialize({ k = "R", n = "Third", d = { key = "k1", r = { k = "up", t = time(), c = "ROGUE" } } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "21\t1/1\t" .. text, "RAID", "Third-Realm")
        SIM.run(1)
        local acked = false
        for _, v in ipairs(sent) do if v.k == "RK" and v.d.key == "k1" then acked = true end end
        assert(acked, "Loot Dealer : accusé envoyé")
        -- « + » : choix d'un joueur du raid (tri : début du nom)
        LC:LootRefresh()
        local row
        for _, r in ipairs(LC.lc.win.rows) do if r:IsShown() and r.key == "k2" then row = r end end
        assert(row and row.plus[1].ok, "« + » permis au Loot Dealer " .. tostring(row) .. " " .. tostring(row and row.attributed) .. " " .. tostring(LC.lc.collapsed and LC.lc.collapsed.k2))
        LC:LootPlayerPicker(row.plus[1], "k2", "bis")
        local w = LC.lc.picker
        assert(w:IsShown() and #w.list == 3, "liste du raid : " .. #w.list)
        w.edit:SetText("th")
        w.edit:GetScript("OnTextChanged")(w.edit)
        assert(w.list[1].n == "Third", "tri : " .. tostring(w.list[1] and w.list[1].n))
        w.edit:GetScript("OnEnterPressed")(w.edit)
        assert(d.reactions.k2 and d.reactions.k2.Third and d.reactions.k2.Third.k == "bis", "joueur ajouté à la main")
        -- jets : deux objets demandés au même joueur ; son annonce (RY) range le jet au bon objet
        d.rolls = {}
        LC:LootRoll("k1", { "Third" })
        LC:LootRoll("k2", { "Third", "Other Guy" })
        local onSys = function(m) SIM.fire("CHAT_MSG_SYSTEM", m) end
        local pat = RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
        onSys(pat:format("Third", 42, 1, 100))
        text = LC.Serialize({ k = "RY", n = "Third", d = { key = "k1", roll = 42 } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "22\t1/1\t" .. text, "RAID", "Third-Realm")
        assert(d.rolls.k1 and d.rolls.k1.Third == 42, "jet rangé à l'objet annoncé")
        assert(d.rolls.k2.Third == -1, "pas à l'autre objet")
        onSys(pat:format("Other Guy", 77, 1, 100))
        assert(d.rolls.k2["Other Guy"] == 77, "un seul objet attendu : rangé tout de suite")
        onSys(pat:format("Third", 15, 1, 100))
        SIM.run(5)
        assert(d.rolls.k2.Third == 15, "sans annonce : au dernier objet demandé")
        C_ChatInfo.SendAddonMessage = orig
    end)
    check(okk, "accusés, « + », jets" .. (okk and "" or (" : " .. tostring(err))))
end
-- Loot Dealer : choisi seulement par le chef du raid / le maître du butin, accusé de réception (LDK) ; combat : rien
do
    local okk, err = pcall(function()
        local d = LC.db.loot
        local sent = {}
        local orig = C_ChatInfo.SendAddonMessage
        C_ChatInfo.SendAddonMessage = function(_, msg, _, target) local v = LC.Deserialize(msg:match("^%d+\t%d+/%d+\t(.*)$") or "") if v then v.to = target sent[#sent + 1] = v end return 0 end
        local leader = "Third"
        UnitIsGroupLeader = function(u) local n = UnitName(u) return n == leader end
        d.dealer, d.dealerT = "Other Guy", 1
        -- pas chef : menu refusé, rien envoyé
        LC:LootSetDealer("Badboi")
        assert(d.dealer == "Other Guy", "pas chef du raid : Loot Dealer inchangé")
        -- LD d'un joueur qui n'est pas chef : ignoré
        local text = LC.Serialize({ k = "LD", n = "Other Guy", d = { name = "Other Guy", t = 50 } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "30\t1/1\t" .. text, "RAID", "Other Guy-Realm")
        assert(d.dealerT == 1, "LD d'un joueur non chef ignoré")
        -- LD du chef : appliqué, accusé (LDK) chuchoté
        sent = {}
        text = LC.Serialize({ k = "LD", n = "Third", d = { name = "Third", t = 60 } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "31\t1/1\t" .. text, "RAID", "Third-Realm")
        SIM.run(1)
        assert(d.dealer == "Third" and d.dealerT == 60, "LD du chef appliqué")
        local ack = false
        for _, v in ipairs(sent) do if v.k == "LDK" and v.d.t == 60 and v.to == "Third-Realm" then ack = true end end
        assert(ack, "accusé LDK envoyé au chef")
        -- PUSH d'un joueur quelconque : ne change pas le Loot Dealer
        text = LC.Serialize({ k = "PUSH", n = "Other Guy", d = { n = 0, items = {}, dealer = "Badboi", dealerT = 99 } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "32\t1/1\t" .. text, "RAID", "Other Guy-Realm")
        assert(d.dealer == "Third", "PUSH d'un autre joueur : Loot Dealer inchangé")
        -- je deviens chef : je choisis, renvoyé tant que les joueurs ayant l'addon n'ont pas confirmé
        leader = "Badboi"
        LC.lc.heard = { ["Other"] = { t = time() }, ["Third"] = { t = time() } }
        sent = {}
        LC:LootSetDealer("Other Guy")
        assert(d.dealer == "Other Guy" and LC.lc.ldPend, "Loot Dealer choisi par le chef")
        LC:LootRefresh()
        assert(LC.lc.win.dealerPend:IsShown(), "sablier du Loot Dealer")
        local t = d.dealerT
        text = LC.Serialize({ k = "LDK", n = "Third", d = { t = t } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "33\t1/1\t" .. text, "WHISPER", "Third-Realm")
        sent = {}
        SIM.run(7)
        local again = false
        for _, v in ipairs(sent) do if v.k == "LD" then again = true end end
        assert(again, "LD renvoyé (Other Guy n'a pas confirmé)")
        text = LC.Serialize({ k = "LDK", n = "Other Guy", d = { t = t } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "34\t1/1\t" .. text, "WHISPER", "Other Guy-Realm")
        SIM.run(2)
        assert(not LC.lc.ldTicker, "tous ont confirmé : plus de renvoi")
        LC:LootRefresh()
        assert(not LC.lc.win.dealerPend:IsShown(), "sablier retiré")
        -- combat : aucune réaction, aucun PUSH ; « Combat » en rouge ; boutons grisés
        d.dealer, d.open = LC:MyName(), true
        d.items.c1 = { key = "c1", owner = LC:MyName(), link = LINK, id = 19019, t = time(), tradeEnd = time() + 3000 }
        d.reactions.c1 = nil
        local inCombat = InCombatLockdown
        InCombatLockdown = function() return true end
        SIM.fire("PLAYER_REGEN_DISABLED")
        sent = {}
        LC:LootReact("c1", "bis")
        LC:LootPush()
        LC:LootSetOpen(false)
        SIM.run(1)
        assert(#sent == 0 and not (d.reactions.c1 and d.reactions.c1[LC:MyName()]) and d.open, "rien envoyé en combat")
        assert(LC.lc.win.combat:IsShown() and LC.lc.win.combat:GetText() == "Combat", "avertissement Combat")
        assert(LC.lc.win.push.locked == "combat", "boutons grisés en combat")
        InCombatLockdown = inCombat
        SIM.fire("PLAYER_REGEN_ENABLED")
        assert(not LC.lc.win.combat:IsShown() and LC.lc.win.push.locked == nil, "hors combat : rendu")
        LC:LootReact("c1", "bis")
        assert(d.reactions.c1 and d.reactions.c1[LC:MyName()], "réaction hors combat")
        -- bouton « Detail » en haut de la liste
        assert(LC.lc.win.allTri.label:GetText() == "Detail" or LC.lc.win.allTri.label:GetText() == "Détail", "bouton Detail")
        C_ChatInfo.SendAddonMessage = orig
    end)
    check(okk, "Loot Dealer (chef), combat, Detail" .. (okk and "" or (" : " .. tostring(err))))
end
-- chuchotements : joueur parti (déconnecté / sorti du groupe) -> morceaux restants abandonnés ; UP : une réponse par
-- 2 min, du Loot Dealer seulement
do
    local okk, err = pcall(function()
        local d = LC.db.loot
        local to = {}
        local orig = C_ChatInfo.SendAddonMessage
        C_ChatInfo.SendAddonMessage = function(_, msg, ch, target) if target then to[#to + 1] = target end return 0 end
        d.dealer, d.dealerT, d.items, d.reactions = LC:MyName(), time(), {}, {}
        for i = 1, 30 do
            local key = "big" .. i
            d.items[key] = { key = key, owner = LC:MyName(), link = LINK, id = 19019, t = time(), tradeEnd = time() + 3000 }
            d.reactions[key] = {}
            for p = 1, 20 do d.reactions[key]["Player" .. p] = { k = "ms", t = time(), c = "WARRIOR", eq = { "item:19019::::::::60:::::::::" } } end
        end
        local text = LC.Serialize({ k = "UP", n = "Third", d = {} })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "40\t1/1\t" .. text, "RAID", "Third-Realm")
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "41\t1/1\t" .. text, "RAID", "Third-Realm")
        SIM.run(3)
        local n1 = #to
        assert(n1 > 0, "état chuchoté au joueur arrivé")
        -- Third se déconnecte : plus rien ne lui part
        local un = UnitName
        UnitName = function(u) if u == "raid3" then return nil end return un(u) end
        SIM.run(400)
        assert(#to == n1, "morceaux abandonnés après son départ (" .. n1 .. " -> " .. #to .. ")")
        UnitName = un
        local total = 0
        for _ in pairs(to) do total = total + 1 end
        assert(n1 < 40, "une seule réponse à deux UP (" .. n1 .. " morceaux envoyés)")
        C_ChatInfo.SendAddonMessage = orig
    end)
    check(okk, "chuchotements vers un joueur parti" .. (okk and "" or (" : " .. tostring(err))))
end
-- texte « secret » du chat (instance, combat) : ignoré sans erreur (jets, « No player named », messages d'addon)
do
    local okk, err = pcall(function()
        local SECRET = "Secret obtient un 42 (1-100)."
        canaccessvalue = function(v) return v ~= SECRET end
        local meta = getmetatable("")
        local idx = meta.__index
        meta.__index = function(str, k) if str == SECRET then error("attempt to index a secret string value") end return idx[k] end
        SIM.fire("CHAT_MSG_SYSTEM", SECRET)
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", SECRET, "RAID", "Third-Realm")
        SIM.fire("CHAT_MSG_ADDON", "GuildTool", SECRET, "GUILD", "Third-Realm")
        meta.__index = idx
        canaccessvalue = nil
    end)
    check(okk, "texte secret ignoré" .. (okk and "" or (" : " .. tostring(err))))
end
-- Pass, « X no react » (liste des joueurs sans réaction -> liste des réactions), colonnes de 8 noms avec molette,
-- « Change » dans le menu clic droit
do
    local okk, err = pcall(function()
        local d = LC.db.loot
        local orig = C_ChatInfo.SendAddonMessage
        local sent = {}
        C_ChatInfo.SendAddonMessage = function(_, msg) sent[#sent + 1] = msg return 0 end
        InCombatLockdown = function() return false end
        IsControlKeyDown = IsControlKeyDown or function() return false end
        d.dealer, d.dealerT, d.open, d.items, d.reactions = LC:MyName(), time(), true, {}, {}
        d.items.p1 = { key = "p1", owner = LC:MyName(), link = LINK, id = 19019, t = time(), tradeEnd = time() + 3000 }
        LC:LootRefresh()
        local r = LC.lc.win.rows[1]
        assert(r.kinds.pass and r.kinds.pass:IsShown(), "bouton Pass")
        local pc = r.kinds.pass.label
        assert(pc:GetText() == "Pass", "libellé Pass")
        assert(r.noReact:IsShown() and r.noReact.label:GetText():match("^3 "), "3 no react : " .. tostring(r.noReact.label:GetText()))
        -- je passe : plus que 2 sans réaction
        LC:LootReact("p1", "pass")
        assert(d.reactions.p1[LC:MyName()].k == "pass", "réaction Pass")
        assert(LC.lc.win.rows[1].noReact.label:GetText():match("^2 "), "2 no react")
        -- passé : réactions repliées ; clic sur la barre ne déplie pas, le triangle oui
        local pcol = LC.lc.win.rows[1].cols.pass
        assert(not (pcol[1] and pcol[1]:IsShown()), "passé : liste repliée")
        r = LC.lc.win.rows[1]
        r:GetScript("OnClick")(r, "LeftButton")
        assert(not (pcol[1] and pcol[1]:IsShown()), "passé : clic sur la barre ne déplie pas")
        r.tri:GetScript("OnClick")(r.tri)
        assert(pcol and pcol[1] and pcol[1]:IsShown() and pcol[1].player == LC:MyName(), "colonne Pass")
        local hd = LC.lc.win.heads
        local last
        for _, t in ipairs(hd) do if t:IsShown() then last = t:GetText() end end
        assert(last == "PASS" or last == "PASSER", "colonne Pass tout à droite (" .. tostring(last) .. ")")
        -- liste : clic sur le 1er joueur -> liste des réactions à droite, clic sur Up -> réaction posée pour lui
        r.noReact:GetScript("OnClick")(r.noReact)
        local nw = LC.lc.nrWin
        assert(nw and nw:IsShown() and #nw.list == 2 and nw.list[1].n == "Other Guy", "liste des joueurs sans réaction")
        nw.rows[1]:GetScript("OnClick")(nw.rows[1])
        local rw = LC.lc.rxWin
        assert(rw and rw:IsShown() and rw.player == "Other Guy", "liste des réactions ouverte")
        local up
        for _, b in ipairs(rw.rows) do if b.kind == "up" then up = b end end
        up:GetScript("OnClick")(up)
        assert(d.reactions.p1["Other Guy"] and d.reactions.p1["Other Guy"].k == "up", "Up posé pour Other Guy")
        assert(nw:IsShown() and #nw.list == 1 and nw.list[1].n == "Third", "liste tenue à jour")
        -- clic ailleurs : les deux listes refermées, sans capteur de clics (le reste de la fenêtre reste utilisable)
        nw.rows[1]:GetScript("OnClick")(nw.rows[1])
        assert(rw:IsShown() and not LC.lc.win.catcher:IsShown(), "pas de capteur de clics")
        SIM.fire("GLOBAL_MOUSE_DOWN", "RightButton")
        assert(not nw:IsShown() and not rw:IsShown(), "clic ailleurs : listes refermées")
        -- liste des joueurs refermée (bouton) : liste des réactions aussi
        r = LC.lc.win.rows[1]
        r.noReact:GetScript("OnClick")(r.noReact)
        nw.rows[1]:GetScript("OnClick")(nw.rows[1])
        r.noReact:GetScript("OnClick")(r.noReact)
        assert(not nw:IsShown() and not rw:IsShown(), "liste des joueurs fermée : réactions aussi")
        -- colonne Bis de 12 noms : 8 lignes, molette -> décalée
        d.showAll = true
        for i = 1, 12 do d.reactions.p1[("Raider%02d"):format(i)] = { k = "bis", t = time(), c = "WARRIOR" } end
        LC:LootRefresh()
        r = LC.lc.win.rows[1]
        local vis = 0
        for _, b in ipairs(r.cols.bis) do if b:IsShown() then vis = vis + 1 end end
        assert(vis == 8, "8 noms visibles (" .. vis .. ")")
        local ar
        for _, a in ipairs(r.area) do if a.kind == "bis" then ar = a end end
        assert(ar.bar:IsShown(), "barre de défilement")
        ar:GetScript("OnMouseWheel")(ar, -1)
        assert(LC.lc.win.rows[1].cols.bis[1].player == "Raider02", "molette : 1 ligne plus bas")
        for _ = 1, 10 do ar:GetScript("OnMouseWheel")(ar, -1) end
        assert(LC.lc.win.rows[1].cols.bis[8].player == "Raider12", "molette : bas de la liste")
        -- clic droit : « Change » -> liste des réactions pour ce joueur
        local b = LC.lc.win.rows[1].cols.bis[1]
        local who = b.player
        LC:LootPlayersMenu(b, "p1", { who }, who)
        local change, last
        for _, mb in ipairs(NS.GuildTool and NS.GuildTool.menu and NS.GuildTool.menu.buttons or LC.menu.buttons) do
            if mb:IsShown() and mb.item then last = mb.item end
            if mb:IsShown() and mb.item and mb.item.text and mb.item.text:match("^Change") then change = mb.item end
        end
        assert(change and change == last and change.icon:match("menu_swap$"), "ligne Change (dernière, icône)")
        change.func()
        assert(LC.lc.rxWin:IsShown() and LC.lc.rxWin.player == who, "Change : liste des réactions")
        local mog
        for _, x in ipairs(LC.lc.rxWin.rows) do if x.kind == "mog" then mog = x end end
        mog:GetScript("OnClick")(mog)
        assert(d.reactions.p1[who].k == "mog", "réaction changée")
        C_ChatInfo.SendAddonMessage = orig
    end)
    check(okk, "Pass, no react, colonnes 8 lignes, Change" .. (okk and "" or (" : " .. tostring(err))))
end
-- Warning (popup « ouvrir /tlc »), versions (VQ / V, liste), accusé du PUSH aussi à l'état (ST) reçu du Loot Dealer
do
    local okk, err = pcall(function()
        local d = LC.db.loot
        local orig = C_ChatInfo.SendAddonMessage
        local sent = {}
        C_ChatInfo.SendAddonMessage = function(_, msg, _, target) local v = LC.Deserialize(msg:match("^%d+\t%d+/%d+\t(.*)$") or "") if v then v.to = target sent[#sent + 1] = v end return 0 end
        local meta = C_AddOns and C_AddOns.GetAddOnMetadata
        C_AddOns = C_AddOns or {}
        C_AddOns.GetAddOnMetadata = function(_, f) if f == "Version" then return "2.37.13" end end
        d.dealer, d.dealerT = "Third", time() + 1000
        LC.lc.win:Hide()
        local function recv(id, kind, from, data)
            local text = LC.Serialize({ k = kind, n = from, d = data })
            SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", id .. "\t1/1\t" .. text, "RAID", from .. "-Realm")
            SIM.run(1)
        end
        recv(60, "WN", "Third", { v = "2.37.13" })
        local p = LC.lc.pushPop
        assert(p and p:IsShown() and p.title:GetText():match("Loot Council"), "popup Warning")
        p:GetScript("OnMouseUp")(p, "LeftButton")
        assert(not p:IsShown() and LC.lc.win:IsShown(), "clic sur le popup : /tlc ouvert")
        -- /tlc ouvert : plus de popup
        recv(61, "WN", "Third", {})
        assert(not p:IsShown(), "fenêtre ouverte : pas de popup")
        -- un joueur quelconque : ignoré
        LC.lc.win:Hide()
        recv(62, "WN", "Other Guy", {})
        assert(not p:IsShown(), "Warning d'un autre joueur ignoré")
        -- demande de version : réponse chuchotée
        sent = {}
        recv(63, "VQ", "Other Guy", { v = "2.37.9" })
        local rep
        for _, v in ipairs(sent) do if v.k == "V" and v.to == "Other Guy-Realm" then rep = v end end
        assert(rep and rep.d.v == "2.37.13", "version renvoyée")
        LC:ToggleLoot()
        LC.lc.win.ver:GetScript("OnClick")(LC.lc.win.ver)
        local w = LC.lc.verWin
        assert(w and w:IsShown(), "liste des versions")
        local got = {}
        for _, x in ipairs(w.list) do got[x.n] = x.v or "-" end
        assert(got["Other Guy"] == "2.37.9" and got["Third"] == "2.37.13" and got["Badboi"] == "2.37.13", "versions : " .. tostring(got["Other Guy"]) .. " " .. tostring(got["Third"]))
        assert(LC.lc.win.ver.label:GetText():match("2%.37%.13"), "bouton Version")
        SIM.fire("GLOBAL_MOUSE_DOWN", "LeftButton")
        assert(not w:IsShown(), "liste des versions refermée au clic ailleurs")
        -- état du Loot Dealer reçu : accusé PA
        sent = {}
        recv(64, "ST", "Third", { items = {} })
        local pa
        for _, v in ipairs(sent) do if v.k == "PA" and v.to == "Third-Realm" then pa = v end end
        assert(pa, "accusé à l'état du Loot Dealer")
        C_AddOns.GetAddOnMetadata = meta
        C_ChatInfo.SendAddonMessage = orig
    end)
    check(okk, "Warning, versions, accusé du PUSH" .. (okk and "" or (" : " .. tostring(err))))
end
-- doublons : une ligne par exemplaire « (x2) » ; Cancel -> Confirm (grisé 1 s) -> attribution annulée (UA) ;
-- menu de plus de 16 lignes : molette
do
    local okk, err = pcall(function()
        local d = LC.db.loot
        local orig = C_ChatInfo.SendAddonMessage
        local sent = {}
        C_ChatInfo.SendAddonMessage = function(_, msg, _, target) local v = LC.Deserialize(msg:match("^%d+\t%d+/%d+\t(.*)$") or "") if v then v.to = target sent[#sent + 1] = v end return 0 end
        InCombatLockdown = function() return false end
        SendChatMessage = SendChatMessage or function() end
        local scan = LC.LootScan
        LC.LootScan = function() end   -- sacs vides dans le simulateur : les objets seraient retirés
        CheckInteractDistance = CheckInteractDistance or function() return false end
        d.dealer, d.dealerT, d.open, d.items, d.reactions = LC:MyName(), time() + 2000, true, {}, {}
        LC.db.lootHistory = {}
        for i = 1, 2 do
            local k = "dup" .. i
            d.items[k] = { key = k, owner = LC:MyName(), link = LINK, id = 19019, t = time() + i, tradeEnd = time() + 3000 }
        end
        LC.lc.win:Show()
        LC:LootRefresh()
        local rows = LC.lc.win.rows
        assert(rows[1]:IsShown() and rows[2]:IsShown() and rows[1].key ~= rows[2].key, "une ligne par exemplaire")
        assert(rows[1].count:GetText() == "(x2)" and rows[2].count:GetText() == "(x2)", "(x2) : " .. tostring(rows[1].count:GetText()))
        -- attribution puis Cancel
        LC:LootAttrib("dup1", "Other Guy")
        assert(d.items.dup1.attrib == "Other Guy" and #LC.db.lootHistory == 1, "attribué")
        LC:LootRefresh()
        local r
        for _, x in ipairs(LC.lc.win.rows) do if x:IsShown() and x.key == "dup1" then r = x end end
        assert(r and r.cancel:IsShown() and r.cancel.label:GetText():match("^Cancel") or r.cancel.label:GetText() == "Annuler", "bouton Cancel")
        r.cancel:GetScript("OnClick")(r.cancel)
        assert(r.cancel.label:GetText() == "Confirm" or r.cancel.label:GetText() == "Valider", "Confirm")
        r.cancel:GetScript("OnClick")(r.cancel)
        assert(d.items.dup1.attrib == "Other Guy", "clic trop tôt : rien")
        SIM.run(1.2)
        sent = {}
        r.cancel:GetScript("OnClick")(r.cancel)
        assert(d.items.dup1.attrib == nil, "attribution annulée")
        assert(#LC.db.lootHistory == 0 and LC.db.lootEdits["g:dup1"].deleted == true, "base : retirée / supprimée")
        local ua
        for _, v in ipairs(sent) do if v.k == "UA" and v.d.key == "dup1" then ua = true end end
        assert(ua, "UA envoyé")
        -- réattribuée : plus supprimée pour l'exe
        LC:LootAttrib("dup1", "Third")
        assert(LC.db.lootEdits["g:dup1"].deleted == false and LC.db.lootEdits["g:dup1"].to == "Third", "réattribuée")
        -- UA reçu d'un autre porteur
        d.items.o1 = { key = "o1", owner = "Third", link = LINK, id = 19019, t = time(), tradeEnd = time() + 3000, attrib = "Badboi", attribT = time() - 5 }
        local text = LC.Serialize({ k = "UA", n = "Third", d = { key = "o1", t = time() } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "70\t1/1\t" .. text, "RAID", "Third-Realm")
        assert(d.items.o1.attrib == nil, "UA reçu : attribution effacée")
        -- menu de 30 lignes : 16 visibles, molette
        local items = {}
        for i = 1, 30 do items[i] = { text = "Name" .. i } end
        local ns = NS.GuildTool
        ns:OpenMenu(LC.lc.win.ver, items, 200)
        local vis = 0
        for _, b in ipairs(ns.menu.buttons) do if b:IsShown() then vis = vis + 1 end end
        assert(vis == 16 and ns.menu.bar:IsShown(), "menu : 16 lignes visibles (" .. vis .. ")")
        ns.menu:GetScript("OnMouseWheel")(ns.menu, -1)
        assert(ns.menu.buttons[1].item.text == "Name2", "menu : molette")
        for _ = 1, 40 do ns.menu:GetScript("OnMouseWheel")(ns.menu, -1) end
        assert(ns.menu.buttons[16].item.text == "Name30", "menu : bas de la liste")
        ns.menu:Hide()
        LC.LootScan = scan
        C_ChatInfo.SendAddonMessage = orig
    end)
    check(okk, "doublons, Cancel / Confirm, menu défilant" .. (okk and "" or (" : " .. tostring(err))))
end
-- chuchotement à un joueur au nom complet (« Other Guy-Realm ») alors que le jeu ne donne que le prénom (UnitName
-- « Other ») : envoyé (avant : jeté, plus aucun accusé RK / PA / V ne partait)
do
    local okk, err = pcall(function()
        local orig, un = C_ChatInfo.SendAddonMessage, UnitName
        local to = {}
        C_ChatInfo.SendAddonMessage = function(_, msg, ch, target) if target then to[#to + 1] = target end return 0 end
        UnitName = function(u) local n = un(u) return n and (n:match("^(%S+)") or n) end
        local text = LC.Serialize({ k = "VQ", n = "Other Guy", d = { v = "2.37.9" } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "80\t1/1\t" .. text, "RAID", "Other Guy-Realm")
        SIM.run(2)
        assert(#to == 1 and to[1] == "Other Guy-Realm", "réponse chuchotée au nom complet (" .. #to .. ")")
        UnitName = un
        C_ChatInfo.SendAddonMessage = orig
    end)
    check(okk, "chuchotement : prénom seul dans le groupe" .. (okk and "" or (" : " .. tostring(err))))
end
-- file d'envoi : une demande de jet (RQ, urgent) passe avant un PUSH déjà en file (morceaux restants)
do
    local okk, err = pcall(function()
        local d = LC.db.loot
        local orig, inRaid, num = C_ChatInfo.SendAddonMessage, IsInRaid, GetNumGroupMembers
        IsInRaid, GetNumGroupMembers = function() return true end, function() return 3 end
        local order = {}
        C_ChatInfo.SendAddonMessage = function(_, msg)
            local id, i, n = msg:match("^(%d+)\t(%d+)/(%d+)\t")
            order[#order + 1] = { id = id, i = tonumber(i), n = tonumber(n), v = n == "1" and LC.Deserialize(msg:match("^%d+\t%d+/%d+\t(.*)$") or "") }
            return 0
        end
        local me, t0 = LC:MyName(), time()
        d.dealer, d.dealerT, d.items = me, t0, {}
        for i = 1, 30 do
            d.items["q" .. i] = { key = "q" .. i, owner = me, link = "|cffa335ee|Hitem:19019::::::::60:::::::|h[Thunderfury, Blessed Blade of the Windseeker " .. i .. "]|h|r", id = 19019, t = t0, tradeEnd = t0 + 3000 }
        end
        local scan = LC.LootScan LC.LootScan = function() end
        SIM.run(15)
        LC:LootPush()
        SIM.run(2)
        LC:LootRoll("q1", { "Third" })
        SIM.run(120)
        local rqAt, pushLast, pushId
        for k, m in ipairs(order) do
            if m.v and m.v.k == "RQ" then rqAt = k end
            if m.i == 1 and m.n > 5 and not pushId then pushId = m.id end
            if m.id == pushId then pushLast = k end
        end
        assert(rqAt and pushLast and rqAt < pushLast, ("RQ avant la fin du PUSH (RQ %s, fin PUSH %s)"):format(tostring(rqAt), tostring(pushLast)))
        C_ChatInfo.SendAddonMessage, IsInRaid, GetNumGroupMembers = orig, inRaid, num LC.LootScan = scan
        d.items, d.dealer = {}, nil
    end)
    check(okk, "file d'envoi : jets urgents avant les PUSH" .. (okk and "" or (" : " .. tostring(err))))
end
-- deux joueurs au même prénom (« Badboi Axe » annoncé par son addon avec son GUID, « Badboi Bow » trouvé dans la
-- guilde par prénom + classe) : distincts dans le menu du Loot Dealer
do
    local okk, err = pcall(function()
        local o = { UnitName = UnitName, UnitClass = UnitClass, UnitGUID = UnitGUID, IsInRaid = IsInRaid, GetNumGroupMembers = GetNumGroupMembers }
        local roster = SIM.roster
        local grp = { raid1 = { "Badboi", "MAGE", "G-1" }, raid2 = { "Badboi", "WARRIOR", "G-2" } }
        UnitName = function(u) if grp[u] then return grp[u][1] end return o.UnitName(u) end
        UnitClass = function(u) if grp[u] then return grp[u][2], grp[u][2] end return o.UnitClass(u) end
        UnitGUID = function(u) return grp[u] and grp[u][3] or "G-me" end
        IsInRaid = function() return true end
        GetNumGroupMembers = function() return 2 end
        SIM.roster = { { "Badboi Bow", "WARRIOR", 60, true }, { "Badboi Old", "WARRIOR", 60, false } }
        SIM.run(31)
        local text = LC.Serialize({ k = "VQ", n = "Badboi Axe", d = { v = "2.37.26" }, g = "G-1" })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "81\t1/1\t" .. text, "RAID", "Badboi Axe-Realm")
        local dd = LC.db.loot
        dd.dealer, dd.dealerT = "Badboi Bow", time()
        local items = LC:LootDealerItems()
        local txt, on = {}, {}
        for i = 2, #items do txt[#txt + 1] = items[i].text if items[i].checked then on[#on + 1] = items[i].text end end
        table.sort(txt)
        assert(txt[1] == "Badboi A." and txt[2] == "Badboi B.", "menu : " .. table.concat(txt, ", "))
        assert(#on == 1 and on[1] == "Badboi B.", "un seul coché : " .. table.concat(on, ", "))
        dd.dealer = nil
        SIM.roster = roster
        for k, v in pairs(o) do _G[k] = v end
        SIM.run(31)
    end)
    check(okk, "même prénom : noms complets distincts" .. (okk and "" or (" : " .. tostring(err))))
end
-- 2.37.21 : Detail replié par défaut, gagnant (coupe + fond doré), Maj + clic = lien, clic droit = fenêtre + enchanteurs,
-- attribués gardés (échangés compris) jusqu'à Save & Clean
do
    local okk, err = pcall(function()
        local d = LC.db.loot
        local sent = {}
        local orig, scan = C_ChatInfo.SendAddonMessage, LC.LootScan
        C_ChatInfo.SendAddonMessage = function(_, msg) local v = LC.Deserialize(msg:match("^%d+\t%d+/%d+\t(.*)$") or "") if v then sent[#sent + 1] = v end return 0 end
        LC.LootScan = function() end
        local me = LC:MyName()
        d.items, d.reactions, d.dealer, d.dealerT, d.open = {}, {}, me, time(), true
        local t0 = time()
        -- 2 exemplaires : un attribué à Third (pas échangé), un libre ; un objet attribué échangé ; un libre seul
        d.items.a1 = { key = "a1", owner = me, link = LINK, id = 19019, t = t0, tradeEnd = t0 + 3000, attrib = "Third", attribT = t0 }
        d.items.a2 = { key = "a2", owner = me, link = LINK, id = 19019, t = t0, tradeEnd = t0 + 3000 }
        d.items.tr = { key = "tr", owner = me, link = LINK, id = 19019, t = t0 - 100, attrib = "Fourth", traded = true, tradedT = t0 }
        d.items.fr = { key = "fr", owner = me, link = LINK, id = 19019, t = t0, tradeEnd = t0 + 3000 }
        d.reactions.a1 = { Third = { k = "bis", t = t0, c = "ROGUE" }, Fifth = { k = "bis", t = t0, c = "MAGE" } }
        d.reactions.fr = { Fifth = { k = "bis", t = t0, c = "MAGE" } }
        -- Detail : replié à la 1re ouverture de la session
        LC.lc.detailOpen, LC.lc.collapsed = nil, {}
        LC:LootRefresh()
        local function row(key) for _, r in ipairs(LC.lc.win.rows) do if r:IsShown() and r.key == key then return r end end end
        assert(row("tr"), "attribué échangé : gardé dans la liste")
        local rf = row("fr")
        local function namesShown(r) for _, b in ipairs(r.cols.bis) do if b:IsShown() then return true end end return false end
        assert(not namesShown(rf), "replié par défaut")
        LC.lc.win.allTri:GetScript("OnClick")(LC.lc.win.allTri)
        assert(LC.lc.detailOpen == true, "Detail : déplié, état gardé")
        rf = row("fr")
        assert(namesShown(rf), "déplié par Detail")
        -- Detail agit aussi sur les attribués (lc.reopen)
        assert(LC.lc.reopen and LC.lc.reopen.a1 and namesShown(row("a1")), "Detail : attribué déplié aussi")
        LC.lc.win.allTri:GetScript("OnClick")(LC.lc.win.allTri)
        assert(not LC.lc.detailOpen and not next(LC.lc.reopen) and not namesShown(row("a1")) and not namesShown(row("fr")), "Detail : tout replié")
        LC.lc.win.allTri:GetScript("OnClick")(LC.lc.win.allTri)
        -- gagnant (objet attribué rouvert par son triangle) : coupe + fond doré
        LC.lc.reopen = { a1 = true }
        LC:LootRefresh()
        local r2 = row("a1")
        local cupThird, cupFifth
        for _, b in ipairs(r2.cols.bis) do
            if b:IsShown() and b.player == "Third" then cupThird = b.cup:IsShown() end
            if b:IsShown() and b.player == "Fifth" then cupFifth = b.cup:IsShown() end
        end
        assert(cupThird == true and cupFifth == false, "coupe devant le gagnant seulement")
        -- Maj + clic sur l'icône : lien dans le chat
        local linked
        local ins, shift = ChatEdit_InsertLink, IsShiftKeyDown
        ChatEdit_InsertLink = function(l) linked = l return true end
        IsShiftKeyDown = function() return true end
        r2.iconBtn:GetScript("OnMouseUp")(r2.iconBtn, "LeftButton")
        IsShiftKeyDown, ChatEdit_InsertLink = shift, ins
        assert(linked == LINK, "Maj + clic : lien de l'objet")
        -- clic droit : fenêtre (Disenchant ›, Vendor) ; Disenchant : enchanteurs à droite, au niveau de la ligne
        LC:LootItemMenu(rf.name, "fr")
        local iw = LC.lc.imWin
        assert(iw and iw:IsShown() and iw.rows[1]:IsShown() and iw.rows[2]:IsShown(), "fenêtre du clic droit")
        iw.rows[1]:GetScript("OnClick")(iw.rows[1])
        assert(LC.lc.deWin and LC.lc.deWin:IsShown(), "liste des enchanteurs ouverte")
        iw:Hide()
        assert(not LC.lc.deWin:IsShown(), "fermée avec la fenêtre")
        -- Save & Clean : échangé supprimé, attribué pas échangé caché (gardé pour l'échange), libres gardés
        sent = {}
        LC.db.lootHistory = {}
        LC:LootSaveClean()
        assert(not d.items.tr, "échangé : supprimé")
        assert(d.items.a1 and d.items.a1.hidden, "attribué pas échangé : caché, gardé pour l'échange")
        assert(d.items.a2 and not d.items.a2.hidden and d.items.fr, "non attribués gardés")
        assert(#LC.db.lootHistory == 2, "attributions sauvegardées (" .. #LC.db.lootHistory .. ")")
        local cl
        for _, v in ipairs(sent) do if v.k == "CL" then cl = v end end
        assert(cl and #cl.d.keys == 2, "CL envoyé au raid")
        LC:LootRefresh()
        assert(not row("a1") and not row("tr") and row("a2") and row("fr"), "liste nettoyée")
        -- chez un autre joueur : CL et liste L du Loot Dealer retirent les attribués (plus de suppression toute seule)
        d.dealer = "Other Guy"
        d.items = { o1 = { key = "o1", owner = "Other Guy", link = LINK, t = t0, attrib = "Third", traded = true },
                    o2 = { key = "o2", owner = "Other Guy", link = LINK, t = t0, attrib = "Fifth" } }
        local text = LC.Serialize({ k = "CL", n = "Other Guy", d = { keys = { "o1" } } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "90\t1/1\t" .. text, "RAID", "Other Guy-Realm")
        assert(not d.items.o1 and d.items.o2, "CL : objet retiré")
        text = LC.Serialize({ k = "L", n = "Other Guy", d = { items = {} } })
        SIM.fire("CHAT_MSG_ADDON", "GuildToolLC", "91\t1/1\t" .. text, "RAID", "Other Guy-Realm")
        assert(not d.items.o2, "L : attribué absent de la liste du Loot Dealer retiré")
        LC.LootScan = scan
        C_ChatInfo.SendAddonMessage = orig
    end)
    check(okk, "Detail, gagnant, lien, clic droit, Save & Clean" .. (okk and "" or (" : " .. tostring(err))))
end
if withBase then
    -- bouton de la mini-carte de Guild Tool : ouvre /tlc
    local okk, err = pcall(function() NS.GuildTool:CreateMinimapButton() end)
    check(okk, "mini-carte : " .. tostring(err))
end
say(("lc (%s) : %d OK, %d échec(s)"):format(withBase and "avec Guild Tool" or "seul", ok, fail))
