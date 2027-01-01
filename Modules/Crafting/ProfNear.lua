-------------------------------------------------------------------------------
-- Flow - Crafting/ProfNear.lua
-- A small dot on a profession's icon on Flow Top Bar: its next rank can be learned close to where you are (26.53.203).
--
-- "I don't know if we can put like some kind of star or indicator on the professions ... to indicate that you should do
-- something here before you leave ... I don't necessarily want to make it obnoxious. Sometimes the user's like, no, that's
-- not what I'm doing. I'm just questing." Hammerfall was left with Artisan First Aid a few steps away: professions mode was on
-- for Cooking alone, so the route said nothing of it.
--
-- So it says what the route leaves out, and nothing more: no line in chat, no sound, no step of its own accord.
--   What counts   only what unlocks the next rank of a profession you have and can be done now: the trainer who teaches it, or
--                 the quest that does, at any stage (take it, do it, hand it in, take it again after it failed). CraftCap.lua
--                 is the one answer to what, from whom and whether you can (CC.Way); a book to buy isn't counted.
--   Close by      PN.YARDS in the zone you're in. Once it's on it stays to PN.LEAVE, so it doesn't flicker at the edge or
--                 at a zone's border.
--   Never for     a profession you said "Not now" to.
--   The click     the icon opens the profession, as ever. Right-click: "Take me there" is the first line of its menu, the click
--                 the capped profession's box has (CC.Take): the step goes first, and professions mode carries on after it.
--
-- What could be done is asked when something changes (a skill, a level, your quests, a trainer, the zone); every PN.EVERY
-- seconds only the distance. Nothing at all in a dungeon, with the bar off, or without the professions on it.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local PN = {}
ns.profNear = PN

PN.YARDS, PN.LEAVE = 400, 500   -- yards: on within the first, off beyond the second
PN.EVERY = 3                    -- seconds between two looks at how far it is
PN.AGAIN = 60                   -- seconds what could be done is kept, if nothing tells it changed

PN.lit = {}      -- [profession] = { act, what, who, yards, keys }: it has a dot
PN.ways = {}     -- [profession] = CC.Way's answer: it could be done, wherever it is
PN.why = {}      -- [profession] = why it has none (the diagnostics)
PN.dirty = true

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- Is it close by? d: yards (nil: not known, or another continent); here: it's in your zone; was: it had its dot already
function PN.Close(d, here, was)
    if not d then return false end
    if was then return d <= PN.LEAVE end
    return here and d <= PN.YARDS or false
end
-- "First Aid: retake Triage, Doctor Gregory Victor, 18 yd"
function PN.Words(prof, e)
    return string.format("%s: %s %s%s, %d yd", prof, e.act, e.what, e.who and (", " .. e.who) or "", math.floor(e.yards + 0.5))
end
-- The step to do now of a quest in your log: the nearest of its own that waits for nothing. steps: every step there is
-- -> the step, its spot, the yards; nil: none with a place on your continent
function PN.QuestStep(id, steps, me)
    local mine, best, spot, bestD = {}, nil, nil, nil
    for _, g in ipairs(steps or {}) do if ns.focus.QuestOf(g.key) == id then mine[#mine + 1] = g; mine[g.key] = true end end
    for _, g in ipairs(mine) do
        local waits = g.blockedBy ~= nil
        for _, dep in ipairs(g.deps or {}) do waits = waits or mine[dep] and not (g.softDeps and g.softDeps[dep]) end
        if not waits then
            local pt, d = ns.craftCap.SpotOf(g.points, me)
            if d and (not bestD or d < bestD) then best, spot, bestD = g, pt, d end
        end
    end
    return best, spot, bestD
end
-- What there is to do for it nearest you, in words' parts. w: CC.Way's; steps: every step there is
-- -> { act, what, who, yards, key }, its spot; nil: no place known on your continent
function PN.Nearest(w, steps, me)
    if w.questId then
        local g, pt, d = PN.QuestStep(w.questId, steps, me)
        if not g then return nil end
        local npc = pt.npc or g.npcs and g.npcs[1]
        local e = { what = w.quest or g.title or "its quest", yards = d, key = g.key, act = "go on with" }   -- (its objectives: whom to fight isn't who to look for)
        if g.failed then e.act, e.who = "retake", npc
        elseif g.key:find(":done$") then e.act, e.who = "hand in", npc end
        return e, pt
    end
    local g = w.goal
    local pt, d = ns.craftCap.SpotOf(g.points, me)
    if not d then return nil end
    return { act = g.takesQuest and "take" or "train", what = g.takesQuest and (g.takesName or "its quest") or w.tier.name,
        who = pt.npc or g.npcs and g.npcs[1], yards = d, key = g.key }, pt
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
-- Which professions' next rank can be learned now, wherever that is.
local function readWays()
    PN.dirty, PN.readAt, PN.costs = nil, GetTime(), nil
    local CC = ns.craftCap
    wipe(PN.ways) wipe(PN.why)
    for _, p in ipairs(A.Professions()) do
        if not p.other then
            local w = not p.unsure and CC.Way(p.name, true) or nil
            if p.unsure then PN.why[p.name] = "its skill isn't known"
            elseif not w then PN.why[p.name] = "no rank after this one"
            elseif not w.ready then PN.why[p.name] = "not yet: " .. w.words
            elseif w.tier.how == "book" then PN.why[p.name] = "its next rank is a book"
            else
                if w.goal and (w.goal.cost or 0) > 0 then PN.costs = true end
                if w.no then PN.why[p.name] = w.no else PN.ways[p.name] = w end
            end
        end
    end
end
-- Is it where the dots would be seen, and is there a place to measure from?
function PN.Wanted()
    return not ns.Paused() and ns.infoBar.Shown() and ns.infoBar.IsChosen(ns.profBar.ID)
end

local function look()
    local was = PN.lit
    local lit = {}
    if PN.Wanted() then
        if PN.dirty or GetTime() - (PN.readAt or -PN.AGAIN) >= PN.AGAIN then readWays() end
        local N = ns.nav
        local me = next(PN.ways) and N:PlayerPos() or nil
        for prof, w in pairs(PN.ways) do
            local e, pt
            if ns.profChoice.Mine(prof) == ns.profChoice.NOTNOW then PN.why[prof] = "you said Not now"
            elseif not (me and me.wx) then PN.why[prof] = "where you are isn't known"
            else
                e, pt = PN.Nearest(w, N.allSteps, me)
                local here = pt and (pt.map == nil or N.ZoneOf(pt.map) == N.ZoneOf(me.map)) or false
                if not e then PN.why[prof] = "no place known for it on this continent"
                elseif PN.Close(e.yards, here, was[prof] ~= nil) then lit[prof] = e; PN.why[prof] = nil
                else PN.why[prof] = string.format("%s: too far%s", PN.Words(prof, e), here and "" or ", another zone") end
            end
        end
    end
    PN.lit = lit
end
-- Looks again, and has the bar drawn when a dot came or went. An error leaves the bar as it is without dots. -> did one?
function PN.Look()
    if ns.tests and ns.tests.running and not PN.testing then return false end   -- (a self-test isn't about where you stand)
    local was = PN.lit
    if not ns.fallBack.Try("profession dots", look) then PN.lit = {} end
    local changed = false
    for prof in pairs(was) do changed = changed or not PN.lit[prof] end
    for prof in pairs(PN.lit) do changed = changed or not was[prof] end
    if changed then ns.infoBar.Again(ns.profBar.ID) end
    return changed
end

-- The dot's colour for this profession, or nil: none. (The professions' own: their arrow, line and pointer have it.)
function PN.Dot(prof) return PN.lit[prof] and ns.theme.profPointer or nil end
-- Is its step the first of your route, somewhere on it, or not? -> "first", "on", nil
function PN.OnRoute(prof)
    local e, w = PN.lit[prof], PN.ways[prof]
    if not (e and w) then return nil end
    local N = ns.nav
    local top = N.plan and N.plan[1] and N.plan[1].goal
    if ns.craftCap.Leads(w) or top and top.key == e.key then return "first" end
    for _, g in ipairs(N:Goals() or {}) do if g.key == e.key then return "on" end end
    return nil
end
-- The tooltip's two lines: what and where, and the click. nil: it has no dot
function PN.Tip(prof)
    local e = PN.lit[prof]
    if not e then return nil end
    local on = PN.OnRoute(prof)
    if on == "first" then return { PN.Words(prof, e), "It's first on your route." } end
    return { PN.Words(prof, e), (on and "It's on your route. " or "") .. "Right-click, \"" .. ns.craftCap.GO .. "\": it goes first." }
end
-- The i-th line at the top of the item's menu, or nil. (Its words say which profession: there may be two.)
function PN.Row(i)
    local names = {}
    for prof in pairs(PN.lit) do names[#names + 1] = prof end
    table.sort(names)
    local prof = names[i]
    if not prof then return nil end
    local e, CC = PN.lit[prof], ns.craftCap
    local first = PN.OnRoute(prof) == "first"
    return { kind = "near", prof = prof, disabled = first, text = string.format("%s: %s, %s %s", first and CC.ON or CC.GO, prof, e.act, e.what),
        tip = PN.Words(prof, e) .. ". " .. (first and "It's first on your route." or ns.nav.CustomAddTip(nil, nil, ns.nav.CtrlHeld(), true)),
        func = function() CC.Take(prof, true) end }
end

-- For the diagnostics.
function PN.Line()
    if not PN.readAt then return "  dots: not looked yet" end
    local out = {}
    for prof, e in pairs(PN.lit) do out[#out + 1] = PN.Words(prof, e) .. " (DOT" .. (PN.OnRoute(prof) and ", " .. PN.OnRoute(prof) .. " the route" or "") .. ")" end
    for prof, why in pairs(PN.why) do out[#out + 1] = prof .. " none, " .. why end
    table.sort(out)
    return string.format("  dots (within %d yd, off past %d%s): %s", PN.YARDS, PN.LEAVE, PN.Wanted() and "" or "; not looking: in a dungeon, or not on the bar",
        #out > 0 and table.concat(out, "; ") or "no professions")
end

-------------------------------------------------------------------------------
-- When
-------------------------------------------------------------------------------
-- (After CraftCap.lua's own on the same events: it forgets its words first.)
for _, ev in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED", "TRAINER_CLOSED", "ZONE_CHANGED_NEW_AREA" }) do
    ns:On(ev, function() PN.dirty = true end)
end
ns:On("PLAYER_MONEY", function() if PN.costs then PN.dirty = true end end)
-- In a dungeon nothing looks any more: the dots go as you walk in.
function PN.Clear()
    if not next(PN.lit) then return end
    PN.lit = {}
    ns.infoBar.Again(ns.profBar.ID)
end
ns:Register("insidePause", "profession dots", { came = PN.Clear })
ns.perf.After(6, function()
    PN.Look()
    ns.perf.Every(PN.EVERY, "professions: a next rank close by", PN.Look, { calm = true, outside = true })
end)

ns:Register("testAside", "profession dots", { of = function() return PN end, none = { "testing", "readAt", "costs" }, empty = { "lit", "ways", "why" }, keep = { "dirty" } })
