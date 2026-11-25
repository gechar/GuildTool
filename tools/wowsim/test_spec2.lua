-- Double spé (Forever) : la 2e spé est relevée après un changement de spé, même quand le n° de spé change avant les
-- talents et que le jeu envoie une rafale d'événements
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end

-- arbre de traits simulé : 3 arbres (x 0 / 3600 / 7200), 4 nœuds par arbre ; points par arbre selon la config
local POINTS = { [1086130] = { 31, 5, 15 }, [8250823] = { 0, 41, 10 } }
local state = { group = 1, cfg = 1086130 }
C_SpecializationInfo = { GetActiveSpecGroup = function() return state.group end }
function GetNumSpecGroups() return 2 end
C_ClassTalents = { GetActiveConfigID = function() return state.cfg end }
local nodes = {}
for tree = 1, 3 do for i = 1, 4 do nodes[#nodes + 1] = { id = tree * 100 + i, x = (tree - 1) * 3600 + ((i - 1) % 4) * 600, y = 0, tree = tree, i = i } end end
C_Traits = {
    GetConfigInfo = function() return { treeIDs = { 1 } } end,
    GetTreeNodes = function() local ids = {} for _, n in ipairs(nodes) do ids[#ids + 1] = n.id end return ids end,
    GetNodeInfo = function(cfg, id)
        for _, n in ipairs(nodes) do
            if n.id == id then
                local pts = POINTS[cfg][n.tree]
                local r = math.min(5, math.max(0, pts - (n.i - 1) * 5))
                if n.i == 4 then r = math.max(0, pts - 15) end
                return { posX = n.x, posY = n.y, maxRanks = n.i == 4 and 99 or 5, ranksPurchased = r, entryIDs = { id } }
            end
        end
    end,
    GetEntryInfo = function(_, e) return { definitionID = e } end,
    GetDefinitionInfo = function(d) return { spellID = d } end,
}
C_Spell = { GetSpellInfo = function(id) return { name = "Talent " .. id, iconID = id } end }

GuildToolImport = nil
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
local function talents() return (ns.db.chars["Badboi One"] or {}).talents or {} end
local function pts(s) local t = {} for _, tt in ipairs(s and s.tabs or {}) do t[#t + 1] = tt.p end return table.concat(t, "/") end
check(talents()[1] and pts(talents()[1]) == "31/5/15" and talents()[1].active, "spé 1 relevée à la connexion (" .. pts(talents()[1]) .. ")")

-- changement de spé : le n° change tout de suite, les talents 2 s plus tard, rafale d'événements pendant 4 s
state.group = 2
for k = 0, 4 do C_Timer.After(k, function() SIM.fire(k % 2 == 0 and "PLAYER_TALENT_UPDATE" or "TRAIT_CONFIG_UPDATED") end) end
C_Timer.After(2, function() state.cfg = 8250823 end)
SIM.run(60)
local t = talents()
check(t[1] and pts(t[1]) == "31/5/15" and not t[1].active, "spé 1 gardée, inactive (" .. pts(t[1]) .. ")")
check(t[2] and pts(t[2]) == "0/41/10" and t[2].active, "spé 2 relevée, active (" .. pts(t[2]) .. ")")
local sentT2 = 0
for _, m in ipairs(SIM.out) do if m:match("^X\tBadboi One\tT2\t") then sentT2 = sentT2 + 1 end end
check(sentT2 > 0, "spé 2 envoyée à la guilde")

-- relevé en plein changement (n° de spé déjà à 1, talents encore ceux de la spé 2) : rien d'écrasé
state.group = 1
SIM.fire("PLAYER_TALENT_UPDATE")
SIM.run(4)
check(pts(talents()[1]) == "31/5/15" and pts(talents()[2]) == "0/41/10", "changement pas fini : rien d'écrasé")
state.cfg = 1086130
SIM.run(60)
check(talents()[1].active and not talents()[2].active and pts(talents()[2]) == "0/41/10", "retour en spé 1 : les deux gardées")

-- spé 2 modifiée sans y passer (fenêtre des talents) : relue par l'identifiant de sa config
POINTS[8250823] = { 5, 36, 10 }
SIM.fire("TRAIT_CONFIG_UPDATED")
SIM.run(40)
check(pts(talents()[2]) == "5/36/10" and not talents()[2].active, "spé inactive relue par sa config (" .. pts(talents()[2]) .. ")")
-- le jeu donne les talents de la spé active pour l'autre config : ignorés
local realGet = C_Traits.GetNodeInfo
C_Traits.GetNodeInfo = function(cfg, id) return realGet(state.cfg, id) end
POINTS[8250823] = { 1, 1, 1 }
SIM.fire("TRAIT_CONFIG_UPDATED")
SIM.run(40)
check(pts(talents()[2]) == "5/36/10", "config inactive qui rend la spé active : ignorée")
C_Traits.GetNodeInfo = realGet

-- autre perso, jamais passé en spé 2 : identifiant trouvé dans la fenêtre des talents du jeu
ns.db.chars["Badboi One"].talents = { [1] = ns.db.chars["Badboi One"].talents[1] }
POINTS[5555] = { 0, 31, 20 }
local tf = CreateFrame("Frame", "PlayerTalentFrame")
tf.TalentsTab = { configID = 1086130, viewed = { configID = 5555 } }
SIM.fire("ADDON_LOADED", "Blizzard_TalentUI")
tf:GetScript("OnShow")(tf)
SIM.run(40)
check(talents()[2] and pts(talents()[2]) == "0/31/20" and talents()[2].cfg == 5555, "spé 2 trouvée par la fenêtre des talents (" .. pts(talents()[2]) .. ")")
check(talents()[1].active, "spé 1 toujours active")
-- diagnostic
local lines = {}
local p0 = print
print = function(t) lines[#lines + 1] = t end
ns:TalentDiag()
print = p0
check(#lines >= 4, "/gt talents : " .. #lines .. " lignes")
for _, l in ipairs(lines) do say("   " .. l) end
say(("spec2 : %d OK, %d échec(s)"):format(ok, fail))
