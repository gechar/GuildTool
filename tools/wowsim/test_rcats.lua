-- Onglet Craft : catégories du jeu de toutes les recettes relevées à l'ouverture du métier (GuildToolDB.recipeCats)
local ok, fail = 0, 0
local say = SIM.print
local function check(cond, label) if cond then ok = ok + 1 else fail = fail + 1 say("ÉCHEC : " .. label) end end

-- métier simulé : catégorie 1 = Cooking (racine), 2 = Stamina Food, 3 = Everyday Meals ; 3 recettes dont 1 apprise
local CATS = { [1] = { name = "Cooking" }, [2] = { name = "Stamina Food", parentCategoryID = 1, uiOrder = 4 },
               [3] = { name = "Everyday Meals", parentCategoryID = 1, uiOrder = 2 } }
local RECIPES = { [100] = { name = "Kebab", categoryID = 2, learned = true }, [101] = { name = "Bread", categoryID = 3 },
                  [102] = { name = "Soup", categoryID = 3 } }
C_TradeSkillUI = {
    GetAllRecipeIDs = function() return { 100, 101, 102 } end,
    GetRecipeInfo = function(id) return RECIPES[id] end,
    GetCategoryInfo = function(id) return CATS[id] end,
    IsTradeSkillReady = function() return true end,
    GetBaseProfessionInfo = function() return { professionName = "Cooking" } end,
    GetRecipeSchematic = function() return { outputItemID = 1 } end,
}
GuildToolImport = nil
SIM.me, SIM.class = "Badboi", "PALADIN"
SIM.roster = { { "Badboi One-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
SIM.fire("TRADE_SKILL_SHOW")
SIM.run(2)
local rc = (ns.db.recipeCats or {}).Cooking
check(rc ~= nil, "catégories relevées")
check(rc and rc.r[100] and table.concat(rc.r[100], ">") == "Cooking>Stamina Food", "recette apprise : Cooking > Stamina Food")
check(rc and rc.r[102] and rc.r[102][2] == "Everyday Meals", "recette pas apprise aussi")
check(rc and rc.o["Everyday Meals"] == 2 and rc.o["Stamina Food"] == 4, "ordre de la fenêtre du métier")
check(#(ns.db.chars["Badboi One"].recipes.Cooking or {}) == 1, "recettes apprises toujours relevées")
say(("rcats : %d OK, %d échec(s)"):format(ok, fail))
