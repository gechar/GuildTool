-- Rappel « Raid in X » (officiers) : seulement si l'event a une compo ; « Don't remind again » coupe les rappels
local ok, fail = 0, 0
local function check(c, l) if c then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. l) end end
GuildToolImport = nil
SIM.me, SIM.class = "Pexing", "PALADIN"
SIM.rank = { "Guild Master", 0 }
SIM.roster = { { "Pexing Test-Realm", "PALADIN", 60, true } }
SIM.fire("ADDON_LOADED", "GuildTool")
ns:ScanRoster()
SIM.fire("PLAYER_LOGIN")
ns.db.mainChannel = "M"
local t0 = time() + 40 * 60
ns.db.events = { { id = "e1", chId = "M", title = "Main Raid", start = t0, signups = {} } }
local ws = ns:WeekStart(t0)
ns.db.weeks[tostring(ws)] = { comps = {}, t = 1 }
local shown = 0
local orig = ns.ShowGroupPopup
ns.ShowGroupPopup = function(self, evs) shown = shown + 1 return orig(self, evs) end
SIM.run(60)
check(shown == 0, "sans compo : pas de rappel")
local c = ns:NewComp(ns:GetPhase().raids[1].key, "e1")
table.insert(ns.db.weeks[tostring(ws)].comps, c)
SIM.run(40)
check(shown == 1 and ns.groupPopup and ns.groupPopup:IsShown(), "avec compo : rappel")
ns.groupPopup.mute:GetScript("OnClick")(ns.groupPopup.mute)
check(not ns.groupPopup:IsShown() and ns.db.groupingMute.e1, "Don't remind again")
-- salons Main Raid 10 / 40 : leurs events comptent aussi (rappel, calendrier, rangées des compos)
ns.db.mainChannels, ns.db.mainArchive = { "M10", "M40" }, "MA"
check(ns:IsMainChan("M10") and ns:IsMainChan("M40") and ns:IsMainChan("M") and ns:IsMainChan("MA")
      and not ns:IsMainChan("MA", true) and not ns:IsMainChan("C"), "salons Main 10 / 20 / 40")
ns.db.events[#ns.db.events + 1] = { id = "e2", chId = "M40", title = "Main 40", start = t0 + 30, signups = {} }
local c2 = ns:NewComp(ns:GetPhase().raids[1].key, "e2")
table.insert(ns.db.weeks[tostring(ws)].comps, c2)
shown = 0
SIM.run(40)
check(shown == 1, "event du salon Main 40 : rappel")
-- invitations automatiques : seulement dans le raid du grouping, arrêtées 1 h après le lancement, 10 min après l'heure
-- de l'event ou raid complet (avant : tout groupe dont l'officier était chef, 6 h durant → spam après le raid)
do
    local invited = {}
    local grp = { inGroup = false, raid = false, lead = false, n = 1, names = {} }
    C_PartyInfo = C_PartyInfo or {}
    C_PartyInfo.InviteUnit = function(n) invited[#invited + 1] = n end
    IsInGroup = function() return grp.inGroup end
    IsInRaid = function() return grp.raid end
    GetNumGroupMembers = function() return grp.n end
    UnitIsGroupLeader = function() return grp.lead end
    UnitIsGroupAssistant = function() return false end
    UnitInRaid = function() return nil end
    UnitInParty = function() return nil end
    local un = UnitName
    UnitName = function(u) local i = tonumber((u or ""):match("%d+")) if u ~= "player" and i and grp.names[i] then return grp.names[i] end return un(u) end
    -- compo : un perso prévu
    local comp = ns.db.weeks[tostring(ws)].comps[1]
    comp.c[1] = "Alpha Bravo"
    ns.db.events[1].start = time() + 30 * 60
    ns.db.groupingMute = {}
    local function inv() invited = {} SIM.fire("CHAT_MSG_GUILD", "inv", "Alpha Bravo-Realm") return #invited end
    -- grouping reçu d'un autre officier : je suis chef d'un autre groupe (pas son raid) → aucune invitation
    ns:GroupingReceived("Other Off", comp.event, comp.id)
    grp.inGroup, grp.raid, grp.lead, grp.n, grp.names = true, false, true, 2, { "Someone" }
    check(inv() == 0, "officier chef d'un autre groupe : pas d'invitation")
    -- dans le raid du raid builder, assistant / chef → invite
    grp.raid, grp.n, grp.names = true, 3, { "Other", "Someone" }
    check(inv() == 1, "officier chef dans le raid du builder : invite")
    -- raid complet → fini
    local raid = ns:RaidByKey(comp.raid)
    grp.n = raid.size
    check(inv() == 0 and ns.db.grouping[comp.event].autoOff == "full", "raid complet : arrêté")
    -- raid builder : 1 h après le lancement → fini ; 10 min après l'heure de l'event → fini
    ns:StartGrouping(comp)
    grp.n = 3
    check(inv() == 1, "builder : invite")
    ns.db.grouping[comp.event].t = time() - 3601
    check(inv() == 0 and ns.db.grouping[comp.event].autoOff == "1 h", "1 h après le lancement : arrêté")
    ns:StartGrouping(comp)
    ns.db.events[1].start = time() - 601
    check(inv() == 0 and ns.db.grouping[comp.event].autoOff == "start + 10 min", "10 min après l'heure du raid : arrêté")
    -- builder sorti du raid (raid fini), seul : plus rien
    ns.db.events[1].start = time() + 30 * 60
    ns:StartGrouping(comp)
    check(inv() == 1, "builder dans son raid : invite")
    grp.inGroup, grp.raid, grp.n = false, false, 1
    check(inv() == 0, "builder seul après le raid : pas d'invitation")
    UnitName = un
end
SIM.print(("remind : %d OK, %d échec(s)"):format(ok, fail))
