-------------------------------------------------------------------------------
-- Flow - Nav/WhyOff.lua
-- Why a step Flow knows of isn't on the route (26.52.84): the other side of WhyHere.lua.
--
-- "Blood in the Streets: Flow has a step for it but it isn't on the route and nothing says why." The step was
-- gathered, passed every tick, zone and hold, and was cut by the planner, which weighs the 30 nearest steps: the one
-- place that took steps off without a word. Now every place that leaves a step out says why, and one reader words it:
--   * the planner (Planner.lua `leftOff`, on the plan as plan.left): across the sea, no place, too far, waiting for
--     your zones, after a step that is off itself, an optional one (or a spread-out one) too far out of your way;
--   * the whole way (WholeWay.lua WW.NoteOff, on plan.left too): behind a crossing with no row there;
--   * each cut of N:Collect (your ticks, zones, a run, a custom route, a party): WO.Left, by its stage;
--   * a step held back or hidden carries its own words already (blockedBy, the hidden list).
-- Read by /flow nav why, the export (tools\route-check.ps1) and the diagnostics "off the route". A step with no
-- reason goes on the problems list: whatever took it off must write one.
-------------------------------------------------------------------------------

local _, ns = ...
local WO = {}
ns.whyOff = WO

-- What each cut of N:Collect means (the stages of its left(...) calls; HandIns.lua words them for a finished quest).
WO.STAGES = {
    kinds = "its kind of step is unticked (Flow menu, Route)",
    run = "your route is only the dungeon run now",
    custom = "your custom route leaves it out",
    party = "your route is only a party member's quests now",
    inside = "you're in a dungeon: it's back once you're out",
    hidden = "you skipped it (" .. ns.nav.CLEAR_SKIP .. ")",
    round = "you're on a trip there and back: it's on the route again once you're home, or when you put it first",   -- (RoundTrip.lua)
    order = "what your route is set to go for leaves it out (Flow Router)",
    held = "it's held back",
    zones = "it's in a zone you haven't picked (Flow menu, Zones)",
}

-- Pure: the words for one reason. off: { code, ... }; i: { sea = the continent's name, crossing = its crossing step's
-- text (on the route), zone = its zone's name, after = the text of the step it waits for, afterWhy = that one's words,
-- place = why it has no place, words = N.awayWords, mode = what a route mode says of it, prof = that's professions mode } -> words, or nil for a code it doesn't know
function WO.Words(off, i)
    i = i or {}
    local c = type(off) == "table" and off.code or nil
    if c == "stage" and i.mode and (off.stage == "custom" or i.prof) then return i.mode end
    if c == "stage" then return WO.STAGES[off.stage] or ("the cut \"" .. tostring(off.stage) .. "\" took it off") end
    if c == "sea" then
        local where = "it's in " .. (i.sea or "another continent")
        return where .. (i.crossing and (": " .. i.crossing .. " takes you there") or ", and no crossing to it is on your route")
    end
    if c == "place" then return i.place or "Flow knows no place for it" end
    if c == "zones" then
        return string.format("it's in %s and comes %s: the route plans %d steps at a time", i.zone or "another zone", i.words or "after your zones", off.most or 30)
    end
    if c == "far" then return string.format("the route plans the %d nearest steps: it comes when some of those are done", off.most or 30) end
    if c == "after" then
        return string.format("it waits for \"%s\"%s", i.after or tostring(off.key), i.afterWhy and (", which isn't on the route: " .. i.afterWhy) or ", which isn't on the route")
    end
    if c == "feeds" then   -- (26.53.258: BankFetch.lua BF.Feed)
        return string.format("it's for \"%s\", which needs something from your bank first: both in one trip then", i.after or tostring(off.key))
    end
    if c == "over" then   -- (26.53.162: WholeWay.lua WW.NoteOff)
        local after = i.after or tostring(off.key)
        if i.bank or i.passing then return string.format("it waits for the next town you pass with a %s, after \"%s\"", i.bank and "bank" or "trainer", after) end
        return string.format("it comes after \"%s\": the route looks at it again once you've crossed", after)
    end
    -- (26.53.42: a profession's training, TrainStop.lua: it isn't far, it's for later.)
    if c == "detour" and i.bank then
        return string.format("it waits for the next town you pass with a bank (now more than %d yd out of your way)", math.floor((off.yards or 0) + 0.5))
    end
    if c == "detour" and i.passing then
        return string.format("it waits for the next town you pass with a trainer (now more than %d yd out of your way)", math.floor((off.yards or 0) + 0.5))
    end
    if c == "detour" then return string.format("optional, and more than %d yd out of your way", math.floor((off.yards or 0) + 0.5)) end
    if c == "along" then return "optional and spread out: what's left of it after the steps around it is too far out of your way" end   -- (26.52.95)
    if c == "full" then return ns.logRoom.FULL end
    if c == "bank" and off.wait then return ns.bankFetch.WaitWords(off) end   -- (26.53.217)
    if c == "bank" and off.step then return "no bank is on your way" .. (off.at and (": " .. off.at .. " is the nearest") or "") .. ". It comes when your route passes one" end
    if c == "bank" then return "nothing on the route needs those things yet: it comes at the last bank before the step that does" end   -- (BankFetch.lua)
    if c == "shop" then return ns.shopAhead.WHY[off.why] or "it couldn't be placed" end   -- (ShopAhead.lua)
    if c == "party" then return "your party's shared route leaves it out" end
    if c == "unplanned" then return "no route is planned at the moment" end
    if c == "new" then return "it came after the route was last planned" end
    return nil
end

-------------------------------------------------------------------------------
-- The cuts of N:Collect
-------------------------------------------------------------------------------
-- Pure: the steps to watch through the cuts. Not the quests to pick up: there can be hundreds, and OffRoute.lua says
-- why one you're offered isn't a step.
function WO.Watch(list)
    local on = {}
    for _, g in ipairs(list or {}) do
        -- (26.53.107: nor a plan's own bank step: one visit stands for all of them, CraftBank.lua.)
        if type(g) == "table" and type(g.key) == "string" and not g.key:find("^pickup:") and not g.craftFetch then on[g.key] = g end
    end
    return { on = on, off = {} }
end
-- Pure: after a cut: those no longer in `list` went at `stage`.
function WO.Left(w, stage, list)
    if not w then return end
    local here = {}
    for _, g in ipairs(list or {}) do if g.key then here[g.key] = true end end
    for key, g in pairs(w.on) do
        if not here[key] then w.off[key] = { goal = g, stage = stage }; w.on[key] = nil end
    end
end
WO.cut = {}
-- The end of a gathering. (A step held back or hidden is in those lists, with its own words.)
function WO.Done(w) WO.cut = w and w.off or {} end

-- The steps a cut took that no other list shows, sorted: { { goal, stage }... }. blocked, hidden: those lists
function WO.CutList(cut, blocked, hidden)
    local listed, out = {}, {}
    for _, l in ipairs({ blocked or {}, hidden or {} }) do for _, g in ipairs(l) do listed[g.key] = true end end
    for key, e in pairs(cut or {}) do if not listed[key] then out[#out + 1] = e end end
    table.sort(out, function(a, b) return a.goal.key < b.goal.key end)
    return out
end

-------------------------------------------------------------------------------
-- From the route as it is
-------------------------------------------------------------------------------
local function textOf(key)
    local N = ns.nav
    for _, l in ipairs({ N:Goals() or {}, N.blockedGoals or {}, N.hiddenGoals or {} }) do
        for _, g in ipairs(l) do if g.key == key then return g.text or g.title, g end end
    end
end
local function planned(key)
    for _, s in ipairs(ns.nav.plan or {}) do if s.goal and s.goal.key == key then return true end end
    return false
end
-- The reason a step that was gathered isn't planned: { code, ... }, or nil (none noted). On the plan: false
function WO.Reason(goal)
    local N = ns.nav
    if planned(goal.key) then return false end
    local e = WO.cut[goal.key]
    if e and e.goal == goal then return { code = "stage", stage = e.stage } end
    local plan = N.plan
    local r = plan and plan.left and plan.left[goal.key]
    if r then return r end
    if ns.crossings and ns.crossings.AwayOf and ns.crossings.AwayOf(goal) ~= nil then return { code = "sea" } end
    if #(goal.points or {}) == 0 then return { code = "place" } end
    if not plan then return { code = "unplanned" } end
    if N.planShared then return { code = "party" } end
    if N.planDirty or (ns.planJob and ns.planJob.Is("route")) then return { code = "new" } end
    return nil
end
-- (26.53.201) Was it professions mode that took this step off at that cut, and not a tick of yours or a custom route? A failed
-- quest beside its giver said "its kind of step is unticked", with every tick on. -> words naming the mode, or nil
function WO.ProfMode(stage, goal)
    local PF, N = ns.profFocus, ns.nav
    if not (stage == "kinds" or stage == "custom") or not PF.On() then return nil end
    if stage == "kinds" then
        local def = ns:Get("routeKind", goal.routeKind or N.StepKind(goal) or "")
        if not def or def.group and not N:GroupOn(def.group) or PF.Kind(def) ~= false then return nil end
    end
    return (PF.Title():gsub("^Professions mode: (.+)$", "professions mode (%1)"):gsub("^P", "p")) .. " leaves it out"
end
-- -> words, code; nil, "none" when nothing said why; nil, nil when it's on the route
function WO.Of(goal, depth)
    if goal.blockedBy then return goal.blockedBy, "held" end
    local N, C = ns.nav, ns.crossings
    local r = WO.Reason(goal)
    if r == false then return nil, nil end
    if not r then return nil, "none" end
    local i = { words = N.awayWords, place = goal.offWhy, zone = goal.awayZone, passing = goal.trainWhen == "passing", bank = goal.passing or goal.provider == "banker" }
    local D = ns.dungeons
    -- (26.52.85: a route mode cuts where a custom route would, RouteMode.lua. Its own words: "parked: ..." for a quest.)
    i.mode = r.code == "stage" and WO.ProfMode(r.stage, goal) or nil
    i.prof = i.mode ~= nil
    local mode = not i.mode and r.stage == "custom" and ns.routeMode.On()
    if mode then
        local id = tonumber(tostring(goal.key):match("^(%d+):"))
        i.mode = id and ns.routeMode.Ask("parked", id) or (tostring(mode.word) .. " leaves it out")
    end
    if r.code == "place" and not i.place and D and D.TAG and tostring(goal.text or goal.title):find(D.TAG, 1, true) then
        i.place = "it's inside a dungeon: the run's own list has it"
    end
    if r.code == "sea" and C then
        local cont = C.AwayOf(goal)
        i.sea = cont ~= nil and C.NAMES and C.NAMES[cont] or nil
        local step = cont ~= nil and C.StepFor(cont, N:Goals()) or nil
        i.crossing = step and planned(step.key) and ns.handIns.CrossingName(step.text or step.title) or nil
    elseif r.code == "after" or r.code == "over" or r.code == "feeds" then
        local text, g = textOf(r.key)
        i.after = text
        if g and (depth or 0) < 3 then i.afterWhy = WO.Of(g, (depth or 0) + 1) end
    end
    return WO.Words(r, i), r.code
end

-- The steps off the route with why: { { goal, words, code }... } in the order gathered, the cut ones last.
function WO.List()
    local N, out = ns.nav, {}
    local function add(g)
        local ok, words, code = pcall(WO.Of, g)
        if not ok then words, code = nil, "none" end
        if code then out[#out + 1] = { goal = g, words = words, code = code } end
    end
    for _, g in ipairs(N:Goals() or {}) do add(g) end
    for _, e in ipairs(WO.CutList(WO.cut, N.blockedGoals, N.hiddenGoals)) do add(e.goal) end
    return out
end

WO.MAX = 40   -- lines in the diagnostics
WO.NONE = "nothing noted why (Flow's to fix)"
function WO.Lines()
    local list = WO.List()
    local out, codes, none = {}, {}, {}
    for _, e in ipairs(list) do
        codes[e.code] = (codes[e.code] or 0) + 1
        if e.code == "none" then none[#none + 1] = tostring(e.goal.key) end
        if #out < WO.MAX then
            out[#out + 1] = string.format("  %s [%s]: (%s) %s", tostring(e.goal.text or e.goal.title), tostring(e.goal.key), e.code, e.words or WO.NONE)
        end
    end
    local kinds = {}
    for c, n in pairs(codes) do kinds[#kinds + 1] = string.format("%s %d", c, n) end
    table.sort(kinds)
    table.insert(out, 1, string.format("Flow: %d step(s) known and not on the route%s", #list, #kinds > 0 and ": " .. table.concat(kinds, ", ") or ""))
    if #list > WO.MAX then out[#out + 1] = string.format("  and %d more", #list - WO.MAX) end
    for _, l in ipairs(ns.nav.ProfPlaceLines("beside")) do out[#out + 1] = l end   -- (26.53.42: split off, so not among those above)
    if #none > 0 and ns.problems and ns.problems.Note then
        ns.problems.Note("route", "off the route", "a step isn't on the route and nothing noted why (see \"off the route\")")
    end
    return out
end
