-- Loots > Bislist (lecture seule) : données réelles de la guilde (export exe _bis_game), spés, sets, phases
local say = SIM.print
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
SIM.run(20)
ns.db.bisList = {
	specs = {
		["PALADIN:Shockadin"] = {
			ep = {},
			talents = {},
			sets = {
				{
					n = "Bis",
					g = {},
				},
			},
			ph = {},
		},
		["PALADIN:Retribution"] = {
			ep = {
				Ap = 1.0,
				Mp5 = 0.05,
				Agility = 1.13,
				MeleeDps = 7.33,
				Strength = 2.53,
				HitRating = 1.96,
				Intellect = 0.15,
				CritRating = 1.16,
				SpellDamage = 0.32,
				FireResistance = 0.5,
				SpellHitRating = 0.41,
				SpellCritRating = 0.01,
			},
			talents = {
				["9452"] = 3,
				["20049"] = 3,
				["20101"] = 5,
				["20111"] = 3,
				["20117"] = 5,
				["20224"] = 3,
				["20262"] = 5,
				["20375"] = 1,
				["25956"] = 2,
				["26022"] = 2,
				["1237268"] = 2,
				["1310735"] = 1,
				["1311074"] = 3,
				["1311084"] = 3,
				["1311085"] = 2,
				["1311087"] = 1,
			},
			sets = {
				{
					n = "Bis",
					g = {
						["1"] = 252485,
						["2"] = 273049,
						["3"] = 19058,
						["5"] = 252484,
						["6"] = 19137,
						["7"] = 15065,
						["8"] = 275627,
						["9"] = 279256,
						["10"] = 19049,
						["11"] = 18821,
						["12"] = 13097,
						["15"] = 277205,
						["16"] = 279260,
						["18"] = 249442,
					},
				},
				{
					n = "Bis 2",
					g = {
						["1"] = 252485,
					},
				},
			},
			ph = {
				["0"] = {
					{
						n = "Bis",
						g = {
							["1"] = 252485,
							["2"] = 273049,
							["3"] = 19058,
							["5"] = 252484,
							["6"] = 19137,
							["7"] = 15065,
							["8"] = 275627,
							["9"] = 279256,
							["10"] = 19049,
							["11"] = 18821,
							["12"] = 13097,
							["15"] = 277205,
							["16"] = 279260,
							["18"] = 249442,
						},
					},
					{
						n = "Bis 2",
						g = {
							["1"] = 252485,
						},
					},
					{
						n = "",
						g = {},
					},
				},
				["1"] = {
					{
						n = "Bis",
						g = {
							["1"] = 252485,
							["2"] = 273049,
							["3"] = 19058,
							["5"] = 252484,
							["6"] = 19137,
							["7"] = 15065,
							["8"] = 275627,
							["9"] = 279256,
							["10"] = 19049,
							["11"] = 18821,
							["12"] = 13097,
							["15"] = 277205,
							["16"] = 279260,
							["18"] = 249442,
						},
					},
					{
						n = "",
						g = {
							["3"] = 15051,
						},
					},
				},
			},
		},
	},
	stats = {
		["19049"] = {
			Armor = 107,
			Strength = 21,
			Agility = 14,
			Stamina = 9,
		},
		["277205"] = {
			Armor = 26,
			Strength = 5,
			Stamina = 5,
		},
		["15065"] = {
			Armor = 142,
			Strength = 28,
			Agility = 18,
			Stamina = 12,
		},
		["275627"] = {
			Armor = 417,
			Strength = 19,
			Stamina = 10,
			NatureResistance = 4,
		},
		["273049"] = {
			Intellect = 6,
			Ap = 12.0,
		},
		["279260"] = {
			Strength = 18,
			Stamina = 27,
			SpellDamage = 28.0,
			Healing = 28.0,
			MeleeDps = 61.52,
		},
		["19137"] = {
			Armor = 494,
			Strength = 31,
			Stamina = 11,
			CritRating = 1.0,
			HitRating = 1.0,
		},
		["252484"] = {
			Armor = 187,
			Strength = 33,
			Agility = 18,
			CritRating = 1.0,
		},
		["18821"] = {
			Strength = 5,
			Stamina = 8,
			CritRating = 1.0,
			Ap = 30.0,
		},
		["252485"] = {
			Armor = 152,
			Strength = 18,
			Agility = 14,
			Stamina = 33,
		},
		["279256"] = {
			Armor = 182,
			Strength = 16,
			Stamina = 14,
			Intellect = 10,
		},
		["13097"] = {
			Strength = 8,
			Agility = 3,
		},
		["19058"] = {
			Armor = 129,
			Strength = 13,
			Agility = 11,
			Stamina = 20,
		},
	},
	items = {
		["19049"] = {
			n = "Timbermaw Brawlers",
			q = 3,
			ic = "inv_gauntlets_26",
		},
		["277205"] = {
			n = "Cloak of the Divine Storm",
			q = 3,
			ic = "inv_misc_cape_04",
		},
		["15065"] = {
			n = "Warbear Woolies",
			q = 3,
			ic = "inv_pants_wolf",
		},
		["275627"] = {
			n = "Clutchlord's Stompers",
			q = 3,
			ic = "inv_boots_plate_07",
		},
		["273049"] = {
			n = "Archmagister's Faceted Pendant",
			q = 3,
			ic = "inv_misc_necklacea8",
		},
		["279260"] = {
			n = "Forest Defender's Axe",
			q = 4,
			ic = "inv_axe_2h_raidhyjalc60_d_01",
		},
		["19137"] = {
			n = "Onslaught Girdle",
			q = 4,
			ic = "inv_belt_29",
		},
		["252484"] = {
			n = "Timbermaw Tunic",
			q = 4,
			ic = "inv_chest_fur",
		},
		["18821"] = {
			n = "Quick Strike Ring",
			q = 4,
			ic = "inv_jewelry_ring_07",
		},
		["249442"] = {
			n = "Libram of Invocation",
			q = 3,
			ic = "inv_relics_libramofhope",
		},
		["252485"] = {
			n = "Warbear Helm",
			q = 4,
			ic = "inv_helmet_31",
		},
		["279256"] = {
			n = "Tranquil Wristguards",
			q = 4,
			ic = "inv_bracer_02",
		},
		["13097"] = {
			n = "Thunderbrow Ring",
			q = 3,
			ic = "inv_jewelry_ring_09",
		},
		["19058"] = {
			n = "Golden Mantle of the Dawn",
			q = 3,
			ic = "inv_shoulder_26",
		},
	},
}
local steps = {
    { "fenêtre", function() ns:Toggle() end },
    { "Loots bis (1re spé, vide)", function() ns.lootTab = "bis" ns:ShowPage("loots") ns:Refresh() end },
    { "spé Retribution", function() ns.db.ui.bisSpec = "PALADIN:Retribution" ns:Refresh() end },
    { "phase 1", function() ns.lootPhase = 1 ns:Refresh() end },
    { "phase 2", function() ns.lootPhase = 2 ns:Refresh() end },
    { "phase 4 (repli sur la 2)", function() ns.lootPhase = 4 ns:Refresh() end },
    { "All (phase de la guilde)", function() ns.lootPhase = nil ns:Refresh() end },
    { "menu des sets", function() local it = ns:LootsBisSetMenu() say("  sets : " .. #it .. " (" .. it[1].text .. ", " .. (it[2] and it[2].text or "-") .. ")") it[2].func() end },
    { "clic sur une spé", function() local b = ns.lootsBis.specs[5] b:GetScript("OnClick")(b) b:GetScript("OnEnter")(b) b:GetScript("OnLeave")(b) end },
    { "Shockadin", function() ns.db.ui.bisSpec = "PALADIN:Shockadin" ns:Refresh() end },
    { "sans Bislist", function() ns.db.bisList = {} ns:Refresh() end },
    { "retour Tables", function() ns.lootTab = "boss" ns:Refresh() end },
    { "Members (talents partagés)", function() ns:ShowPage("members") ns:RefreshMembers() end },
}
ns.db.ui.bisSpec = "PALADIN:Retribution"
for _, s in ipairs(steps) do
    local okk, err = pcall(s[2])
    say((okk and "ok      " or "ERREUR  ") .. s[1] .. (okk and "" or (" : " .. tostring(err))))
    if s[1] == "phase 1" or s[1] == "spé Retribution" then
        local v = ns.lootsBis
        local ep, n = nil, 0
        for _, r in ipairs(v.recap.rows) do if r:IsShown() then n = n + 1 ep = r.val:GetText() end end
        local items = 0
        for _, b in pairs(v.slots) do if b.itemID then items = items + 1 end end
        say("  set=" .. tostring(v.setBtn.value:GetText()) .. " objets=" .. items .. " lignes du récap=" .. n .. " EP=" .. tostring(ep) .. " visible=" .. tostring(v:IsShown()))
    end
end
say("recherche cachée sur Bislist : " .. tostring(not (ns.lootsQ and ns.lootsQ:IsShown())))
