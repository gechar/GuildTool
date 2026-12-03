-- totems d'air par groupe : chaman Windfury (WFGroup), Grace of Air (groupe de mêlée), Tranquil Air (groupe de casters)
local S, SR, W, M = { class = "SHAMAN", role = "Melee" }, { class = "SHAMAN", role = "Healer" }, { class = "WARRIOR", role = "Melee" }, { class = "MAGE", role = "Ranged" }
local function run(groups)
    local cls, out = {}, {}
    for g, list in ipairs(groups) do for k, m in ipairs(list) do cls[(g - 1) * 5 + k] = m.class end end
    local wf = ns.WFGroup(cls, #groups * 5)
    for g, list in ipairs(groups) do
        local on = ns.GroupBuffs(list, wf == g)
        out[#out + 1] = "G" .. g .. (on.GOA and "+GOA" or "") .. (on.TA and "+TA" or "")
    end
    return table.concat(out, " ")
end
local ok, fail = 0, 0
local function check(got, want) if got == want then ok = ok + 1 else fail = fail + 1 SIM.print("ÉCHEC : " .. got .. " (attendu " .. want .. ")") end end
check(run({ { S, W }, { M } }), "G1 G2")
check(run({ { S, W }, { S, W } }), "G1+GOA G2")
check(run({ { S, W }, { SR, M } }), "G1+GOA G2")
check(run({ { S, S, W }, { SR, M } }), "G1+GOA G2+TA")
check(run({ { M, SR }, { M, SR }, { S, W } }), "G1+TA G2+TA G3")
SIM.print(("totems : %d OK, %d échec(s)"):format(ok, fail))
