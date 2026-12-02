-- Recettes des métiers partagées par le chat de guilde (joueurs sans l'appli) : relevé -> envoi « C:<métier> » en
-- morceaux (file de 0,3 s) -> réception rangée dans la fiche du perso (relayée ensuite au serveur par un exe)
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end

GuildToolImport = nil
GuildToolDataImport = nil
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true }, { "Other Guy-Realm", "MAGE", 60, true } }
IsInGuild = function() return true end
local name = NS.GuildTool_Data and "GuildTool_Data" or "GuildTool"
local A = NS[name] or ns
SIM.fire("ADDON_LOADED", name)
SIM.fire("PLAYER_LOGIN")
SIM.fire("GUILD_ROSTER_UPDATE")
SIM.run(20)
local me = A:MyName()
check(me ~= nil, "nom du perso : " .. tostring(me))
-- relevé d'un métier (ouverture de sa fenêtre) : envoyé en morceaux
local list = {}
for i = 1, 120 do list[i] = { s = 2000 + i, id = 5000 + i, n = "Recipe " .. i } end
list[#list + 1] = { n = "Enchant Bracer; Minor" }
SIM.out = {}
A:StoreRecipes("Leatherworking", list)
SIM.run(80)
local chunks = {}
for _, m in ipairs(SIM.out) do if m:find("\tC:Leatherworking\t", 1, true) then chunks[#chunks + 1] = m end end
check(#chunks >= 5, "recettes envoyées en morceaux : " .. #chunks)
-- un 2e relevé identique : rien n'est renvoyé
SIM.out = {}
A:StoreRecipes("Leatherworking", list)
SIM.run(40)
local again = 0
for _, m in ipairs(SIM.out) do if m:find("\tC:", 1, true) then again = again + 1 end end
check(again == 0, "relevé inchangé : pas de nouvel envoi (" .. again .. ")")
check(A.db.recipeSent and A.db.recipeSent[me] and A.db.recipeSent[me].Leatherworking ~= nil, "dernier envoi gardé (SavedVariables)")
-- réception (comme venant d'un autre joueur) : fiche du perso
for _, m in ipairs(chunks) do
    local other = m:gsub("^X\t[^\t]+\t", "X\tOther Guy\t")
    SIM.fire("CHAT_MSG_ADDON", "GuildTool", other, "GUILD", "Other Guy-Realm")
end
local c = A.db.chars["Other Guy"]
local got = c and c.recipes and c.recipes.Leatherworking
check(got and #got == 121, "recettes reçues : " .. tostring(got and #got))
check(got and got[1].s == 2001 and got[1].id == 5001, "n° de recette et objet")
check(got and got[121].n == "Enchant Bracer, Minor", "recette par nom (ancienne fenêtre)")
-- demande de synchro (icône Members) : les recettes ne sont PAS renvoyées
SIM.out = {}
SIM.fire("CHAT_MSG_ADDON", "GuildTool", "R", "GUILD", "Other Guy-Realm")
SIM.run(80)
local forced = 0
for _, m in ipairs(SIM.out) do if m:find("\tC:", 1, true) then forced = forced + 1 end end
check(forced == 0, "synchro (Members) : pas de recettes (" .. forced .. ")")
-- « Sync full professions » : demande « j » pour mon perso -> addon Data sans appli : toutes les recettes puis « J »
SIM.out = {}
SIM.fire("CHAT_MSG_ADDON", "GuildTool", "j\t" .. me, "GUILD", "Other Guy-Realm")
SIM.run(80)
local full, done = 0, nil
for _, m in ipairs(SIM.out) do
    if m:find("\tC:", 1, true) then full = full + 1 end
    if m:sub(1, 2) == "J\t" then done = m end
end
if A.light then
    check(full >= 5 and done == "J\t" .. me .. "\t1", "full professions (addon Data) : recettes puis fin : " .. full .. " " .. tostring(done))
else
    check(full == 0 and done == "J\t" .. me .. "\t0", "full professions (addon complet) : pas concerné : " .. tostring(done))
end
-- côté demandeur : un seul joueur à la fois, suivant à sa réponse
A.addonLive = { ["Other Guy"] = true, ["Third One"] = true }
A.exeLive = {}
A.db.roster["Other Guy"] = { c = "MAGE", l = 60, on = true }
A.db.roster["Third One"] = { c = "MAGE", l = 60, on = true }
SIM.out = {}
A:SyncFullProfessions()
SIM.run(5)
local asks = {}
for _, m in ipairs(SIM.out) do if m:sub(1, 2) == "j\t" then asks[#asks + 1] = m end end
check(#asks == 1 and asks[1] == "j\tOther Guy", "1re demande seulement : " .. table.concat(asks, ","))
SIM.fire("CHAT_MSG_ADDON", "GuildTool", "J\tOther Guy\t2", "GUILD", "Other Guy-Realm")
SIM.run(5)
asks = {}
for _, m in ipairs(SIM.out) do if m:sub(1, 2) == "j\t" then asks[#asks + 1] = m end end
check(#asks == 2 and asks[2] == "j\tThird One", "2e demande après la réponse : " .. table.concat(asks, ","))
-- limite de débit : le jeu refuse un message sur trois -> morceaux renvoyés, donnée reçue entière
do
    local send0, k = C_ChatInfo.SendAddonMessage, 0
    C_ChatInfo.SendAddonMessage = function(prefix, msg, chan)
        k = k + 1
        if k % 3 == 0 then return 3 end
        return send0(prefix, msg, chan)
    end
    local big = {}
    for i = 1, 200 do big[i] = { s = 30000 + i, id = 40000 + i } end
    SIM.out = {}
    A:StoreRecipes("Alchemy", big)
    SIM.run(200)
    C_ChatInfo.SendAddonMessage = send0
    A.db.chars["Other Guy"].recipes.Alchemy = nil
    for _, m in ipairs(SIM.out) do
        if m:find("	C:Alchemy	", 1, true) then
            SIM.fire("CHAT_MSG_ADDON", "GuildTool", (m:gsub("^X	[^	]+	", "X	Other Guy	")), "GUILD", "Other Guy-Realm")
        end
    end
    local al = A.db.chars["Other Guy"].recipes.Alchemy
    check(al and #al == 200, "refusés puis renvoyés : 200 recettes reçues (" .. tostring(al and #al) .. ")")
    check((A.dataDebug.refused or 0) > 0, "refus comptés : " .. tostring(A.dataDebug.refused))
end
-- fenêtre /gt data debug : envois et réceptions listés
local okd, errd = pcall(function() A:DataDebug() end)
check(okd, "fenêtre debug : " .. tostring(errd))
local txt = A:DataDebugText()
A.dataDebug.view = "raw"
local raw = A:DataDebugText()
A.dataDebug.view = nil
check(raw:find("C:Leatherworking", 1, true) and raw:find("stored 121 recipe", 1, true) and raw:find("Other Guy", 1, true), "journal : envois / réceptions")
check(txt:find("Received this session", 1, true) ~= nil, "résumé des réceptions")
check(txt:find("< Other Guy  recipes Leatherworking: 121", 1, true) ~= nil, "vue données : recettes reçues ligne par ligne")
check(txt:find("> " .. me .. "  recipes Leatherworking: 121", 1, true) ~= nil, "vue données : recettes envoyées")
check(txt:find("sync request", 1, true) ~= nil, "vue données : demande de synchro")
A.dataDebug.view = "raw"
check(A:DataDebugText():find("All messages", 1, true) ~= nil, "vue tous les messages")
say(("recettes (%s) : %d OK, %d échec(s)"):format(name, ok, fail))
