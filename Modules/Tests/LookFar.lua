-------------------------------------------------------------------------------
-- Flow - Tests/LookFar.lua
-- Flow Look for a whole area at once, the nearest names first, and one that's too far away: said, and marked (26.53.59).
-------------------------------------------------------------------------------
local _, ns = ...

local with = ns.tests.With
local function withAll(list, fn, i)
    i = i or 1
    if i > #list then return fn() end
    local s = list[i]
    with(s[1], s[2], s[3], function() withAll(list, fn, i + 1) end)
end
local function nop() end
-- Fields of Flow Look (nil among them) as they were after fn.
local function kept(keys, fn)
    local L, was = ns.look, {}
    for _, k in ipairs(keys) do was[k] = L[k]; L[k] = nil end
    local ok, err = pcall(fn)
    for _, k in ipairs(keys) do L[k] = was[k] end
    if not ok then error(err, 0) end
end
-- Flow Look with these saved settings and nothing of the game touched. fn(d)
local function look(d, fn)
    local L, E = ns.look, ns.lookEye
    d.names = d.names or {}
    withAll({ { ns.db, "look", d }, { L, "SafeApply", nop }, { L, "Rescan", nop }, { L, "RefillNames", nop }, { L, "Host", nop }, { L, "WorldButton", nop },
        { L, "KeyNow", function(x) return L.KeyShown(x or d, nil) end }, { L, "Names", function() return d.names, d.exact, false end },
        { E, "All", function() return d.all or {} end }, { E, "events", {} }, { E, "goneAt", {} }, { E, "saidKey", true }, { E, "near", false },
        { ns.routeTracker, "Refresh", nop }, { ns.infoBar, "Tick", nop }, { ns, "Print", nop } }, function() fn(d) end)
end
local function kill(quest, name) return { key = quest .. ":1", kind = "kill", text = "Kill " .. name, droppers = { { id = quest, name = name, rank = 0, spots = 40 } } } end

ns:Register("test", "look eye: your area is the steps round you, all of an area's kills, and what's done on the way", function(t)
    local RT, N = ns.routeTracker, ns.nav
    local a, b, c, d = kill(1, "A"), kill(2, "B"), kill(3, "C"), kill(4, "D")
    local plan = { { goal = a }, { goal = b }, { goal = c }, { goal = d, along = true } }
    withAll({ { N, "IsHere", function(_, i) return i ~= 3 end }, { ns.onYourWay, "Here", function() return true end } }, function()
        local function keys(list) local out = {} for i, g in ipairs(list) do out[i] = g.key end return table.concat(out, " ") end
        t:eq(keys(RT.AreaGoals(plan, { 1, 2, 3 }, nil, false)), "1:1 2:1 4:1", "the one far off isn't; the one on your way is")
        t:eq(keys(RT.AreaGoals(plan, { 1, 2, 3 }, nil, true)), "1:1 2:1 3:1 4:1", "the tracker lists only what's here: all of them")
        t:eq(keys(RT.AreaGoals(plan, { 1 }, { members = { [1] = { a, b } } }, true)), "1:1 2:1 4:1", "one row for an area's kills: each of them")
        t:eq(#RT.AreaGoals({}, {}, nil, false), 0, "no route: none")
    end)
    local E = ns.lookEye
    local s = E.AreaSpecs({ a, b, a, { key = "pickup:9", npcs = { "Somebody" } }, { key = "8:1", kind = "explore" } })
    t:ok(#s == 2 and s[1].key == "1:1" and s[2].key == "2:1", "mobs only, each step once; nobody you go to talk to")
end)

ns:Register("test", "click: the eye on the Flow Tracker's title bar turns on every mob here, and all off again", function(t)
    local E, L, RT = ns.lookEye, ns.look, ns.routeTracker
    local host = CreateFrame("Frame", nil, UIParent)
    host:SetSize(200, 20)
    local b = RT.MakeButton(host, 16)
    local list = E.AreaSpecs({ kill(1, "Panther"), kill(2, "Raptor"), kill(3, "Bloodscalp Scout") })
    look({ key = "F12", names = { "Princess" }, all = list }, function(d)
        t:ok(not E.LayoutAll(b, { list[1] }) and not b:IsShown(), "one step: its row's own eye will do")
        t:ok(not E.LayoutAll(b, nil), "no list (a dungeon's group, folded): none")
        t:ok(E.LayoutAll(b, list) and b:IsShown() and not b.lit, "three steps: an eye, shut")
        E.Click({ list[2] })
        E.LayoutAll(b, list)
        t:ok(not b.lit and E.CountOn(list) == 1, "one of them on: still shut")
        local click = b:GetScript("OnClick")
        t:runs("clicked", click, b, "LeftButton")
        E.LayoutAll(b, list)
        t:ok(b.lit and E.CountOn(list) == 3, "all on: " .. E.Join(d.names))
        t:runs("its tooltip", b.def.tip)
        t:runs("one row's own eye", E.Click, { list[1] })
        t:eq(E.CountOn(list), 2, "a single eye works as before")
        click(b, "LeftButton")
        t:eq(E.CountOn(list), 3, "a click: that one again")
        click(b, "LeftButton")
        t:eq(E.CountOn(list), 0, "all on already: all off")
        t:eq(E.Join(d.names), "Princess", "and your own name is back")
        d.names = { "Panther" }   -- (one you typed, the others by their eyes)
        click(b, "LeftButton")
        t:eq(E.CountOn(list), 3, "with one of yours among them")
        click(b, "LeftButton")
        t:eq(E.CountOn(list), 0, "all off too: " .. E.Join(d.names))
        local menus = 0
        with(L, "Menu", function() menus = menus + 1 end, function() click(b, "RightButton") end)
        t:eq(menus, 1, "a right click: Flow Look's menu")
        d.noEyes = true
        t:ok(not E.LayoutAll(b, list) and not b:IsShown(), "the eyes switched off: this one too")
    end)
    host:Hide()
end)

ns:Register("test", "tracker: the title stops at the eye, the group's button or the locked count, whichever is there, and a long one is cut", function(t)
    local RT = ns.routeTracker
    local h = CreateFrame("Button", nil, UIParent)
    h:SetSize(200, 20)
    h:SetPoint("CENTER")
    h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h.text:SetPoint("LEFT", 31, 0)
    RT.TitleParts(h)
    h.text:SetText("Flow Tracker  a title far too long for the bar it stands on, 30 steps")
    h.locked:SetText(select(2, RT.Title(3, false, 9)))
    -- What a part's right side is held by (one only: the last set).
    local function stopsAt(part)
        for i = 1, part:GetNumPoints() do
            local at, rel = part:GetPoint(i)
            if at == "RIGHT" then return rel end
        end
    end
    local area, button = { kill(1, "Panther"), kill(2, "Raptor") }, { icon = 134269, tip = { "Map" } }
    look({ key = "F12" }, function(d)
        for _, c in ipairs({ { "neither: the locked count", nil, nil, h.locked }, { "steps here: the eye", nil, area, h.eye }, { "a dungeon: its button", button, nil, h.groupBtn },
            { "both asked for: the group's button only", button, area, h.groupBtn }, { "the eye again", nil, area, h.eye }, { "one step here: no eye", nil, { area[1] }, h.locked },
            { "gone again", nil, nil, h.locked } }) do
            local what, at = c[1], RT.LayoutTitle(h, c[2], c[3])
            t:ok(at == c[4] and stopsAt(h.text) == c[4], what .. ": the title stops there")
            t:eq(h.eye:IsShown(), c[4] == h.eye, what .. ": the eye")
            t:eq(h.groupBtn:IsShown(), c[4] == h.groupBtn, what .. ": the group's button")
            t:ok(at == h.locked or stopsAt(at) == h.locked, what .. ": the button before the lock")
            t:ok(stopsAt(h.locked) == h.pm, what .. ": the lock before the +/- button")
            local r, l = h.text:GetRight(), at:GetLeft()
            t:ok(not (r and l) or r <= l, what .. ": a long title ends before it")
        end
        d.noEyes = true
        t:ok(RT.LayoutTitle(h, nil, area) == h.locked and not h.eye:IsShown(), "the eyes switched off: the locked count")
    end)
    h:Hide()
end)

ns:Register("test", "look eye: the title bar's tooltip says which ones only a nameplate finds", function(t)
    local E = ns.lookEye
    local names = { "Panther", "Raptor", "Scout", "Warrior", "Hunter", "Mystic" }
    local function tip(o) o.names, o.steps = o.names or names, o.steps or 6; return table.concat(E.AreaTip(o), "\n") end
    local s = tip({ on = 0, key = "F" })
    t:ok(s:find("Click: all on", 1, true) and s:find("room for a few names", 1, true) and s:find("only once you see their nameplate", 1, true), "off, six names: what to expect: " .. s)
    s = tip({ on = 6, key = "F", find = E.FindLine(names, { noRoom = { "Hunter", "Mystic" } }) })
    t:ok(s:find("All on. Click: all off", 1, true) and s:find("the key finds 4 of them, the others once you see their nameplate, out of a fight: Hunter, Mystic.", 1, true), "on: which ones: " .. s)
    s = tip({ on = 2, names = { "Panther", "Raptor" }, steps = 2 })
    t:ok(not s:find("nameplate,", 1, true) and s:find("Right-click: set one", 1, true), "they all fit: nothing about it; no key: said")
    t:ok(tip({ on = 3, key = "F" }):find("3 of 6 on. Click: the rest too", 1, true) ~= nil, "some on")
    t:eq(ns.look.Few(names, 3), "Panther, Raptor, Scout and 3 more", "a long list in few words")
    t:eq(ns.look.Few({ "A", "B" }, 1), "A, B", "one more isn't worth saying")
end)

ns:Register("test", "look eye: the nearest steps' names go into the macro first, others as you walk", function(t)
    local E, L = ns.lookEye, ns.look
    local function entries(...) local out = {} for i, n in ipairs({ ... }) do out[i] = { name = n, whole = true } end return out end
    local function said(list) local out = {} for i, e in ipairs(list) do out[i] = e.name end return table.concat(out, " ") end
    local list = { { key = "1:1", names = { "Panther" } }, { key = "2:1", names = { "Raptor", "Scout" } }, { key = "3:1", names = { "Mystic" } } }
    local goals = { ["1:1"] = { points = { { cont = 1, wx = 300, wy = 0 } } }, ["2:1"] = { points = { { cont = 1, wx = 900, wy = 0 }, { cont = 1, wx = 40, wy = 0 } } },
        ["3:1"] = { points = { { cont = 2, wx = 1, wy = 0 } } } }
    local yards, mine = E.YardsOf(list, goals, { cont = 1, wx = 0, wy = 0 })
    t:ok(yards.panther == 300 and yards.raptor == 40 and yards.scout == 40 and yards.mystic == nil and mine.mystic, "each by its nearest spot; another continent: not known")
    t:eq(said(E.Order(entries("Panther", "Mystic", "Raptor", "Scout", "Princess"), yards, mine)), "Princess Raptor Scout Panther Mystic", "yours first, then the nearest, unknown last")
    t:eq(L.EntriesKey(entries("A", "B")), L.EntriesKey(entries("B", "A")), "another order: still the names you look for")
    -- Not to and fro: worked out again after some walking only.
    local at = { cont = 1, wx = 0, wy = 0 }
    local near = { wrote = "Panther", p = at }
    t:ok(E.NearGood(near, "Panther", { cont = 1, wx = 20, wy = 0 }) and not E.NearGood(near, "Panther", { cont = 1, wx = 30, wy = 0 }), "20 yards on: the same; 30: again")
    t:ok(not E.NearGood(near, "Raptor", at) and E.NearGood(near, "Panther", nil) and not E.NearGood(nil, "", at), "other names: again; your place not known: as it was")
    local asked = 0
    withAll({ { E, "Track", function() return { wrote = "Panther" } end }, { E, "near", near }, { L, "Ask", function() asked = asked + 1 end },
        { ns.nav, "PlayerPos", function() return at end }, { L, "macroDropped", { "Mystic" } }, { L, "macroWords", {} }, { L, "wordRest", {} } }, function()
        t:ok(not E.WalkTick(false) and asked == 0, "standing still: nothing")
        at = { cont = 1, wx = 90, wy = 0 }
        t:ok(not E.WalkTick(true) and asked == 0, "in a fight: nothing")
        t:ok(E.WalkTick(false) and asked == 1, "gone on: the macro is looked at")
        L.macroDropped = {}
        t:ok(not E.WalkTick(false) and asked == 1, "they all fit: no need")
    end)
end)

ns:Register("test", "look far: what counts as too far, for any spell or none, and never when it cast", function(t)
    local L = ns.look
    local function far(o)
        local f = { has = true, match = true, enemy = true, spell = "Faerie Fire", range = false }
        for k, v in pairs(o) do if v == "nil" then f[k] = nil else f[k] = v end end
        return L.TooFar(f)
    end
    t:ok(far({}), "the game says it's out of the spell's range")
    t:ok(far({ range = true, err = "Out of range." }), "in range by one word, refused by the other: too far")
    t:ok(not far({ range = true }) and not far({ range = "nil" }), "in range, or not known: nothing said")
    t:ok(not far({ range = true, cast = "Faerie Fire" }) and not far({ cast = "Faerie Fire" }), "the spell went off: never")
    t:ok(far({ cast = "Faerie Fire", failed = true }), "sent and refused")
    t:ok(not far({ sinceCast = 0.5 }), "right after a cast")
    t:ok(not far({ dead = true }) and not far({ taken = true }) and not far({ match = false }) and not far({ enemy = false }) and not far({ has = false }), "dead, someone else's, another mob, a friend, nobody")
    t:ok(not far({ near = 1 }) and not far({ err = "Target too close" }), "too close for a charge isn't too far")
    t:ok(not far({ fight = true, minRange = 8 }) and far({ fight = true, minRange = 8, err = "Out of range." }), "in a fight that can't be told: the game's words are")
    t:ok(far({ spell = "nil", range = "nil", beyond = true }) and far({ spell = "Attack", range = "nil", beyond = true }), "nothing to throw: beyond 28 yards")
    t:ok(not far({ spell = "nil", range = "nil" }) and not far({ spell = "nil", range = "nil", near = 2, err = "You are too far away!" }), "nearer: your attack walks there")
    t:ok(L.FarWord("Zu weit", { ERR_OUT_OF_RANGE = "Zu weit" }) and not L.FarWord("Not enough mana", {}) and not L.FarWord(nil, {}), "in the game's own language")
    local f = { has = true, match = true, enemy = true, power = true, spell = "Faerie Fire", tagHow = "tag", range = true, err = "Out of range." }
    t:eq(select(2, L.WhyNot(f)), "out of range", "the words under the button")
    f.err, f.range, f.near = nil, false, 1
    t:eq(select(2, L.WhyNot(f)), "too close", "and too close")
end)

ns:Register("test", "look far: which one the next press marks, once, and never one that has a mark", function(t)
    local L = ns.look
    local function which(cands, asked, now, saidFar)
        local c = L.MarkFor(L.PickMob(cands), cands, { asked = asked or {}, now = now or 100, saidFar = saidFar })
        return c and c.unit
    end
    local function plate(n, o)
        local c = { unit = "nameplate" .. n, guid = "p" .. n, name = "Panther", inRange = false }
        for k, v in pairs(o or {}) do c[k] = v end
        return c
    end
    local function mine(o) local c = plate(0, o); c.unit, c.isTarget = "target", true; return c end
    t:eq(which({ mine() }), "target", "your target, too far")
    t:eq(which({ mine({ inRange = true }) }), nil, "in range: no mark")
    t:eq(which({ mine({ mark = 8 }) }), nil, "it has one, yours or another's: left alone")
    t:eq(which({ mine({ mark = false }) }), nil, "the game hides whether it has one: left alone")
    t:eq(which({ mine({ friend = true, inRange = nil }) }), nil, "someone to talk to has its star")
    t:eq(which({ plate(3) }), "nameplate3", "the only one in sight, not targeted yet: the same press")
    t:eq(which({ plate(3), plate(4) }), nil, "two: the name could find either, so the press after")
    t:eq(which({ plate(3), plate(4, { inRange = true }) }), nil, "one in reach: that's the one the key goes for")
    t:eq(which({ plate(3), plate(4, { tapped = true }) }), "nameplate3", "someone else's doesn't count")
    t:eq(which({ mine({ inRange = "none", beyond = true }) }), nil, "(a spell's own word goes first)")
    t:eq(which({ { unit = "target", isTarget = true, guid = "x", beyond = true } }), "target", "no tag spell: beyond 28 yards")
    t:eq(which({ mine({ inRange = true }) }, nil, 100, { guid = "p0", at = 98 }), "target", "in range, but the game had said out of range: at the edge")
    t:eq(which({ mine({ inRange = true }) }, nil, 200, { guid = "p0", at = 98 }), nil, "long ago: no more")
    -- Asked for once: a second /tm would take it off.
    t:eq(which({ mine() }, { p0 = { at = 95, target = true } }), nil, "asked a moment ago: not again")
    t:eq(which({ mine() }, { p0 = { at = 60, target = true } }), "target", "it never came: later once more")
    t:eq(which({ mine() }, { p0 = { at = 10, target = true, got = true } }), nil, "it came and someone took it off: left alone")
    t:eq(which({ mine() }, { p0 = { at = 99 } }), "target", "asked by its nameplate, nothing came: as your target too")
end)

ns:Register("test", "look far: in a group the marks are the group's, unless you say so; none chosen, none asked for", function(t)
    local L = ns.look
    local d, grouped = {}, false
    withAll({ { ns.db, "look", d }, { L, "Grouped", function() return grouped end } }, function()
        kept({ "markNever", "fightBegins", "saidFar" }, function()
            local cands = { { unit = "target", isTarget = true, guid = "far one", name = "Panther", inRange = false } }
            local function now() local m = L.MarkNow(L.PickMob(cands), cands); return m and m.mark end
            t:eq(now(), 2, "the orange circle, unless you pick another")
            d.farMark = 7
            t:eq(now(), 7, "yours")
            d.farMark = 0
            t:eq(now(), nil, "none")
            d.farMark, grouped = nil, true
            t:eq(now(), nil, "in a group: none")
            d.farGroup = true
            t:eq(now(), 2, "ticked: there too")
            L.fightBegins = true
            t:eq(now(), nil, "the lines for a fight: none")
            L.fightBegins, L.markNever = nil, true
            t:eq(now(), nil, "the game took none: no longer asked for")
        end)
    end)
end)

ns:Register("test", "look far: a mark is asked for once, and whether the mob had it is kept", function(t)
    local L = ns.look
    local d, mark, guid = {}, nil, "far one"
    withAll({ { ns.db, "look", d }, { L, "asked", {} }, { L, "GuidOf", function() return guid end }, { L, "MarkOf", function() return mark end } }, function()
        kept({ "macroMark", "markAsk", "applyDue", "markFails", "markWorked", "markNever" }, function()
            local function ask(o)
                L.macroMark = { unit = "target", target = true, guid = "far one", name = "Panther", mark = 2 }
                local c = { combat = false, miss = { } }
                for k, v in pairs(o or {}) do c[k] = v end
                L.NoteAsk(c)
                return c
            end
            local c = ask({ combat = true })
            t:ok(c.mark == nil and d.marks == nil, "in a fight the line does nothing: not counted")
            c = ask()
            t:ok(c.mark and L.macroMark == nil and L.applyDue, "asked: the macro is written again without it as the press ends")
            t:ok(L.asked["far one"] ~= nil, "and it isn't asked for again")
            t:eq(L.MarkResult(), nil, "not there yet: waited for")
            mark = 2
            t:eq(L.MarkResult(), true, "it came")
            t:ok(c.markHad and L.asked["far one"].got and d.marks.target.had == 1, "kept")
            mark = nil
            c = ask()
            t:eq(L.MarkResult(true), false, "a second later still none")
            t:ok(d.marks.target.asked == 2 and d.marks.target.no == 1 and c.miss.marksNo == 1, "kept too")
            guid = "another"
            ask()
            t:eq(L.MarkResult(true), nil, "out of sight: not known")
            t:ok(d.marks.target.asked == 3 and d.marks.target.no == 1, "and said so, not as a no")
            guid, mark = "far one", false
            ask()
            t:eq(L.MarkResult(), true, "there, and the game hides which: it had none before, so it came")
            mark = nil
            guid, L.markWorked, L.markFails = "far one", nil, nil
            for i = 1, L.MARK_TRIES do ask(); L.MarkResult(true); t:eq(L.markNever == true, i == L.MARK_TRIES, "none of " .. i) end
            local lines = table.concat(L.FarLines(), "\n")
            t:ok(lines:find("asked for on your target: 7 time(s); it had it after 2, not after 4, not known 1", 1, true) and lines:find("never yet", 1, true), "the diagnostics: " .. lines)
        end)
    end)
    local e = {}
    t:eq(L.MissMarks(e), "; no mark asked for", "a press without")
    L.MissMark(e); L.MissMark(e, true); L.MissMark(e)
    t:eq(L.MissMarks(e), "; a mark asked for 2 time(s): it had it after 1, not after 0", "a kept press with")
end)

ns:Register("test", "look far: said once for a mob, with a sound, and again only after a while", function(t)
    local L = ns.look
    local shown, sounds, asked = {}, 0, 0
    local far = { has = true, match = true, enemy = true, spell = "Faerie Fire", range = false, name = "Panther", guid = "far one" }
    withAll({ { L, "farSaid", {} }, { L, "MarkOf", nop }, { L, "Ask", function() asked = asked + 1 end },
        { L, "ShowFar", function(name, line) shown[#shown + 1] = name .. "|" .. tostring(line) end } }, function()
        kept({ "macroMark", "farOne", "saidFar", "watch" }, function()
            t:ok(not L.CheckFar({ has = true, match = true, enemy = true, spell = "Faerie Fire", range = true, cast = "Faerie Fire" }) and #shown == 0, "it cast: nothing")
            L.macroMark = { unit = "target", target = true, guid = "far one", mark = 2 }
            t:ok(L.CheckFar(far), "too far")
            t:eq(shown[1], "Panther|Press again: the orange circle goes over its head.", "found by name: the next press marks it, and it says so")
            t:ok(L.CheckFar(far) and #shown == 1, "the next press: not again")
            far.guid, L.macroMark = "another", nil
            t:ok(L.CheckFar(far) and shown[2] == "Panther|nil", "another one: said")
            L.farSaid["far one"], far.guid = GetTime() - L.FAR_AGAIN, "far one"
            t:ok(L.CheckFar(far) and #shown == 3, "a while later: again")
            t:eq(asked, 0, "the macro has what it needs")
            far.range, far.err = true, "Out of range."
            t:ok(L.CheckFar(far) and asked == 1 and L.saidFar.guid == "far one", "in range by its word, refused: the macro is asked to mark it")
            -- With nobody targeted: the only ones in sight are too far.
            local cands = { { unit = "nameplate3", name = "Raptor", guid = "r", inRange = false } }
            with(L, "Candidates", function() return cands end, function()
                L.watch = { names = { "Raptor" } }
                t:ok(L.CheckFar({ enemy = true }) and shown[4] == "Raptor|nil", "nobody found, one in sight too far: said")
                cands[2] = { unit = "nameplate4", name = "Raptor", guid = "r2", inRange = true }
                t:ok(not L.CheckFar({ enemy = true }), "one in reach: no")
            end)
        end)
    end)
    t:eq(L.FarWords(2), "It has the orange circle over its head.", "it has it")
    t:eq(L.FarWords(nil, nil), nil, "no mark: only that it's too far")
    with(L, "FarSound", function() sounds = sounds + 1 end, function()
        local f = L.ShowFar("Panther", "Press again")
        t:ok(f:IsShown() and f.name:GetText() == "Panther: too far" and sounds == 1, "on the screen, with a sound")
        t:ok(not f:IsMouseEnabled(), "the mouse goes through it")
        f:Hide()
    end)
end)

ns:Register("test", "click: which mark goes on one that's too far, in Flow Look's menu and in Flow Settings", function(t)
    local L, S = ns.look, ns.settings
    local d, asked = { names = {} }, 0
    withAll({ { ns.db, "look", d }, { L, "Ask", function() asked = asked + 1 end }, { L, "Host", nop } }, function()
        kept({ "markNever", "markFails" }, function()
            local menu = L.MenuItems(d)
            local run
            for _, r in ipairs(S.ChoiceRuns(menu)) do if r.choice == L.MARK_CHOICE then run = r end end
            t:ok(run and #run.options == 9 and run.options[1] == "None", "none and the eight marks, in its menu")
            local wide = -4
            for i, o in ipairs(run.options) do wide = wide + 4 + (run.faces[i] and 30 or math.max(40, #o * 7 + 16)) end
            t:ok(run.faces[1] == nil and run.faces[9] ~= nil and wide <= 330, "in Flow Settings each is a button with its picture, in one row: " .. wide)
            local function now() return S.ChoiceNow(L.MarkRows(), L.MARK_CHOICE) end
            t:ok((now() or ""):find("Orange circle", 1, true), "the orange circle, unless you pick another")
            for i, o in ipairs(run.options) do
                L.markNever = true
                S.ChoiceItem(L.MarkRows(), L.MARK_CHOICE, o).func()
                t:ok(L.FarMark(d) == i - 1 and now() == o and not L.markNever, "clicked: " .. o)
            end
            t:eq(asked, 9, "the macro is looked at each time")
            local tick = S.FindMenuItem(L.MarkRows(), "In a group too")
            t:ok(tick and not tick.checked, "in a group: off")
            tick.func(); tick.refresh(tick)
            t:ok(tick.checked and d.farGroup, "ticked")
            tick.func(); tick.refresh(tick)
            t:ok(not tick.checked and d.farGroup == nil, "and off")
        end)
    end)
    t:ok(ns:Get("settingsSection", "look") == nil and S.HOMES.look, "in Flow Look's own menu, not on Flow's page")
end)
