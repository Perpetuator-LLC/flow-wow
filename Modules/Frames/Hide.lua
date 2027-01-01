-------------------------------------------------------------------------------
-- Flow - Frames/Hide.lua
-- (26.53.207) What of the game's own goes while Flow shows the same: a tick each for its unit frames, its party and raid frames, its buffs,
-- its debuffs and the raid's strip at the screen's side. "I have raid frames, which I would like to hide, and I'm not seeing the option that
-- hides those ... We can hide their buff frame because we have our flow buffs."
--
-- A tick says what you want; what goes is less: only what Flow stands in for right now (HD.Stands). Where it doesn't, the page says why.
--   unit frames, party and raid    UnitFrames.lua, kind by kind (UF.StockPlan)
--   buffs                          while Flow Buffs shows yours
--   debuffs                        while Flow Buffs shows them, in a fight too (BuffsFight.lua), or your own frame does
--   the raid's strip               only when you tick it: Flow has nothing for its raid marks and ready check
-- All of it by ns.fade: out of sight and not clickable, never moved or hidden for good, and back in sight at once when Flow's part goes, in a
-- fight too.
--
--   ns.frameHide.On(key), .Set(key, on)   your tick
--   ns.frameHide.Why(key)                 why it isn't hidden though it's ticked (nil: it is, or needn't be)
--   ns.frameHide.Buffs()                  the buffs and debuffs as asked now: after anything that shows or stops showing yours
-------------------------------------------------------------------------------

local _, ns = ...
local C = ns.frameChoices
local HD = {}
ns.frameHide = HD

HD.WHAT = {
    { key = "units", label = "Unit frames", tip = "You, your target, your focus, their targets, your pet and bosses: each goes while Flow's own of it stands." },
    { key = "group", label = "Party and raid", tip = "The game's party frames and its raid frames, in a raid or out of one. The raid's strip at the side of the screen is a tick of its own." },
    { key = "buffs", label = "Buffs", names = { "BuffFrame" }, tip = "While Flow Buffs shows yours. To cancel a buff with a right-click you need the game's own." },
    { key = "debuffs", label = "Debuffs", names = { "DebuffFrame" }, tip = "While Flow Buffs or your own frame shows them." },
    { key = "strip", label = "Raid strip", names = { "CompactRaidFrameManager" }, off = true,
        tip = "The strip at the side of the screen with the raid marks and the ready check. Flow has nothing in its place, so it stays until you tick this." },
}
local byKey = {}
for _, d in ipairs(HD.WHAT) do byKey[d.key] = d end
function HD.What(key) return byKey[key] end
-- Which tick a kind of Flow's frames goes by.
function HD.Of(kind) return (kind == "party" or kind == "partypet" or kind == "raid") and "group" or "units" end

local function screen() return ns.db and ns.db.screen or nil end
-- Your tick. Until you choose: as the one for the unit frames, which was all there was; the strip stays.
function HD.On(key)
    local d = byKey[key]
    if key == "units" then return ns.unitFrames.StockHidden() end
    local s = screen()
    local own
    if s and type(s.unitFrameHide) == "table" then own = s.unitFrameHide[key] end
    if type(own) == "boolean" then return own end
    return not d.off and ns.unitFrames.StockHidden()
end
-- The ones you haven't chosen follow the unit frames' tick: kept as they are now, before that one changes.
function HD.Pin()
    local s = screen()
    if not s then return end
    local was = {}
    for _, d in ipairs(HD.WHAT) do if d.key ~= "units" and not d.off then was[d.key] = HD.On(d.key) end end
    s.unitFrameHide = type(s.unitFrameHide) == "table" and s.unitFrameHide or {}
    for key, on in pairs(was) do s.unitFrameHide[key] = on end
end
function HD.Set(key, on)
    if not byKey[key] then return false end
    on = on and true or false
    if key == "units" then ns.unitFrames.SetStockHidden(on) return true end
    ns.db.screen = ns.db.screen or {}
    HD.Pin()
    ns.db.screen.unitFrameHide[key] = on
    if byKey[key].names and not byKey[key].off then HD.Buffs() else ns.unitFrames.Apply() end
    return true
end

-------------------------------------------------------------------------------
-- Your buffs and debuffs
-------------------------------------------------------------------------------
-- Does your own frame show every debuff on you, in a fight too?
function HD.OnYou()
    return ns.unitFrames.Stands("player") and C.Get("player", "debuffs") ~= "off" and C.Get("player", "debuffWhich") == "all" and ns.auraArea.can == true
end
function HD.Stands(key)
    local B = ns.buffStrip
    if key == "buffs" then return B.Stands() end
    if key == "debuffs" then return B.Stands() and B.ShowsDebuffs() and ns.buffsFight.Ready() or HD.OnYou() end
    return ns.unitFrames.Enabled()
end
function HD.Why(key)
    if HD.Stands(key) then return nil end
    local B = ns.buffStrip
    if key == "buffs" then return "Not now: Flow Buffs is off." end
    if key == "debuffs" then
        if B.Stands() and B.ShowsDebuffs() then return "Not now: in a fight the game won't let Flow Buffs show them here." end
        return "Not now: neither Flow Buffs nor your own frame shows all of them."
    end
    return "Not now: Flow Unit Frames are off."
end
-- The game's own that go now.
function HD.Plan()
    local go = {}
    for _, key in ipairs({ "buffs", "debuffs" }) do
        if HD.On(key) and HD.Stands(key) then for _, name in ipairs(byKey[key].names) do go[#go + 1] = name end end
    end
    return go
end
-- Everything that hides them goes through these two names (the tests stand in for them).
function HD.Fade(names, on) return ns.fade.Set("buffs", names, on, { deep = true }) end
function HD.Back(names) return ns.fade.Give("buffs", names) end
function HD.Fight() return InCombatLockdown() and true or false end
HD.gone = {}
function HD.Buffs()
    if HD.still then return end
    local go, is, back = HD.Plan(), {}, {}
    for _, name in ipairs(go) do is[name] = true end
    for _, name in ipairs(HD.gone) do if not is[name] then back[#back + 1] = name end end
    if #go == 0 and #HD.gone == 0 then return end          -- (never ticked, never touched)
    HD.gone = go
    -- (In a fight what's to come back comes back now, and what's to go goes after it.)
    if #back > 0 and HD.Fight() then HD.Back(back) end
    HD.Fade(go, #go > 0)
end
-- (A self-test starts with the usual ticks and leaves the game's buffs alone, unless it stands in for what hides them.)
ns:Register("testAside", "what of the game's is hidden", {
    take = function()
        local d = screen() or {}
        local that = { d, d.unitFrameHide, HD.still, HD.gone }
        d.unitFrameHide, HD.still, HD.gone = nil, true, {}
        return that
    end,
    back = function(that)
        that[1].unitFrameHide, HD.still, HD.gone = that[2], that[3], that[4]
        HD.Buffs()
    end,
})

-------------------------------------------------------------------------------
-- The ticks
-------------------------------------------------------------------------------
local function tip(d)
    local why = HD.Why(d.key)
    return why and d.tip .. " " .. why or d.tip
end
-- On the page (Frames/Page.lua).
function HD.Ticks()
    local out = {}
    for i, d in ipairs(HD.WHAT) do
        out[i] = { key = "hide", of = d.key, label = d.label, tip = tip(d), get = function() return HD.On(d.key) end, set = function(on) HD.Set(d.key, on) end,
            grey = (d.key == "buffs" or d.key == "debuffs") and not HD.Stands(d.key) }
    end
    return out
end
-- In Flow Buffs' own menu and options.
function HD.BuffRow(key)
    local d = byKey[key]
    local words = key == "buffs" and "Hide the game's own buffs" or "Hide the game's own debuffs"
    return { kind = "buffs", key = "hide" .. key, text = words, stay = true, tip = tip(d), checked = HD.On(key),
        refresh = function(it) it.checked = HD.On(key) end, func = function() HD.Set(key, not HD.On(key)) end }
end
function HD.Lines()
    local on, out = {}, {}
    for i, d in ipairs(HD.WHAT) do on[i] = d.label .. " " .. (HD.On(d.key) and "ticked" or "not ticked") end
    out[1] = "the game's own, hidden by: " .. table.concat(on, ", ") .. "; away now: " .. (#HD.gone > 0 and table.concat(HD.gone, ", ") or "no buffs of its")
    for _, d in ipairs(HD.WHAT) do
        for _, name in ipairs(d.names or {}) do out[#out + 1] = "  " .. (type(_G[name]) == "table" and ns.fade.Say(name) or name .. ": not on this client") end
    end
    return out
end
