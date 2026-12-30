-------------------------------------------------------------------------------
-- Flow - Tests/LookEye.lua
-- The eye beside a named mob on the Flow Tracker (26.52.93): which rows get one, what each click does, your own names
-- kept, steps that end, a fight; and what a mob that comes back, or someone else's, is worth saying.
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
-- Flow Look with these saved settings, nothing of the game touched: no macro, no key, no frames, no chat line.
-- steps: what the route has (E.All). fn(d, said): d the settings, said the lines that would have been in chat.
local function look(d, fn, steps)
    local L, E, said = ns.look, ns.lookEye, {}
    d.names = d.names or {}
    local list = { { ns.db, "look", d }, { L, "SafeApply", nop }, { L, "Rescan", nop }, { L, "RefillNames", nop },
        { L, "Host", function() return nil end }, { L, "WorldButton", function() return nil end },
        { L, "KeyNow", function(x) return L.KeyShown(x or d, nil) end },   -- (not your own keys)
        { E, "All", function() return steps or {} end }, { E, "events", {} }, { E, "goneAt", {} }, { E, "saidKey", false },
        { ns, "Print", function(_, text) said[#said + 1] = tostring(text) end } }
    if ns.routeTracker then list[#list + 1] = { ns.routeTracker, "Refresh", nop } end
    if ns.infoBar then list[#list + 1] = { ns.infoBar, "Tick", nop } end
    -- (The step's own mob, another setting: not in these.)
    list[#list + 1] = { L, "Names", function() return d.names, d.exact, false end }
    withAll(list, function() fn(d, said) end)
end
local function mob(id, name, rank, spots) return { id = id, name = name, rank = rank or 0, spots = spots or 1 } end
local function step(n, name) return { key = "1164:" .. n, step = ns.lookEye.StepOf("1164:" .. n), names = { name } } end
local marcel, kenata, fardel = "Marcel Dabyrie", "Kenata Dabyrie", "Fardel Dabyrie"

ns:Register("test", "look eye: which steps get one, and which with a sound", function(t)
    local E = ns.lookEye
    local function spec(goal, o) return E.Spec(goal, o or {}) end
    -- The report: a head to loot from one named mob, seen at one or two spots, its rank common.
    local s = spec({ key = "1164:2", kind = "collect", droppers = { mob(1, marcel, 0, 2) } }, { need = 1 })
    t:ok(s and not s.common and s.names[1] == marcel, "a named mob's head: with a sound")
    s = spec({ key = "9:1", kind = "kill", droppers = { mob(2, "Plains Creeper", 0, 40) } }, { need = 10 })
    t:ok(s and s.common, "a common spider: an eye too, without a sound")
    s = spec({ key = "9:1", kind = "kill", droppers = { mob(2, "Rare Spider", 4, 20) } }, { need = 1 })
    t:ok(s and not s.common, "a rare: named, however many spots")
    s = spec({ key = "9:1", kind = "collect", droppers = { mob(3, "A", 0, 1), mob(4, "B", 0, 60) } }, { need = 1 })
    t:ok(s and s.common, "one of them common: no sound")
    s = spec({ key = "9:1", kind = "kill", dungeonStep = true, droppers = { mob(5, "Trash", 1, 1) } }, { need = 1 })
    t:ok(s and s.common, "a dungeon's common mob, which the data puts at one spot: common")
    s = spec({ key = "9:1", kind = "kill", dungeonStep = true, droppers = { mob(6, "The Boss", 3, 1) } }, { need = 1 })
    t:ok(s and not s.common, "its boss: named")
    -- Rank and spots the step doesn't carry come from the quest data.
    s = spec({ key = "9:1", kind = "kill", droppers = { { id = 7, name = "Far Seer" } } }, { need = 3, npc = function() return { rank = 0, spawns = 2 } end })
    t:ok(s and not s.common, "asked of the quest data")
    s = spec({ key = "9:1", kind = "kill", droppers = { { id = 7, name = "Raptor" } } }, { need = 3 })
    t:ok(s and s.common, "nothing known of it: common")
    local many = {}
    for i = 1, 7 do many[i] = mob(i, "Mob " .. i, 0, 1) end
    s = spec({ key = "9:1", kind = "kill", droppers = many }, { need = 1 })
    t:ok(s and s.common and #s.names == 7, "seven of them: all, no sound")
    -- People: whoever gives a quest or takes it in, standing still or walking about (Land Ho!, 26.52.106).
    local p = spec({ key = "pickup:663", npcs = { "Lolo the Lookout" } })
    t:ok(p and p.friendly and p.names[1] == "Lolo the Lookout" and not p.common, "a quest to accept: its giver")
    t:ok((spec({ key = "663:done", npcs = { "Shakes O'Breen" } }) or {}).friendly, "handing in: whoever takes it")
    t:ok((spec({ key = "9:2", kind = "use", npcs = { "Captain" } }) or {}).friendly, "someone to talk to for a quest")
    t:eq(spec({ key = "pickup:663" }), nil, "a quest an object gives: nobody")
    -- Not yours to look for now, or no mob at all.
    t:eq(spec({ key = "1164:2", helping = true, droppers = { mob(1, marcel) } }), nil, "someone else's quest")
    t:eq(spec({ key = "1164:2", blockedBy = "level 40", droppers = { mob(1, marcel) } }), nil, "a step that can't be done yet")
    t:eq(spec({ key = "wp:1", droppers = { mob(1, marcel) } }), nil, "not a quest's step")
    t:eq(spec({ key = "9:1", kind = "explore" }), nil, "nobody to look for")
end)

ns:Register("test", "look eye: an area's row has each of its steps", function(t)
    local E = ns.lookEye
    local a = { key = "1164:1", kind = "kill", droppers = { mob(1, marcel, 4) } }
    local b = { key = "1164:2", kind = "kill", droppers = { mob(2, kenata, 4) } }
    local c = { key = "1164:3", kind = "kill", droppers = { mob(3, "Plains Creeper", 0, 90) } }
    local list = E.RowSpecs(a, { a, b })
    t:eq(list and #list, 2, "the two named ones")
    t:eq(E.Join(E.NamesOf(list)), marcel .. ", " .. kenata, "both names")
    t:eq(#(E.RowSpecs(a, { a, b, c }) or {}), 3, "a common one among them too")
end)

ns:Register("test", "click: the look eyes are switches: on, off, three at once, Ctrl for only one", function(t)
    local E = ns.lookEye
    local m, k, f = { step(1, marcel) }, { step(2, kenata) }, { step(3, fardel) }
    look({}, function(d, said)
        t:eq(E.Click(m), "watch", "a click watches")
        t:eq(E.Join(d.names), marcel, "for that one")
        t:ok(d.exact == true, "by its whole name")
        t:eq(#said, 1, "no key: said once")
        t:eq(E.Click(k), "add", "a click on another")
        t:eq(E.Join(d.names), marcel .. ", " .. kenata, "adds it, the first stays on")
        t:eq(#said, 1, "not said again")
        E.Click(f)
        t:eq(#d.names, 3, "three at once")
        t:ok(E.IsOn(m[1]) and E.IsOn(k[1]) and E.IsOn(f[1]), "all three eyes lit")
        t:eq(E.Click(k), "stop", "a click on a lit one")
        t:eq(E.Join(d.names), marcel .. ", " .. fardel, "takes that one out, the others go on")
        t:eq(E.Click(k, true), "only", "Ctrl + click")
        t:eq(E.Join(d.names), kenata, "only that one")
        t:eq(E.Click(k, true), "only", "again")
        t:eq(E.Join(d.names), kenata, "still only that one")
        E.Click(k)
        t:eq(#d.names, 0, "the last one off: nothing")
        t:ok(d.track == nil and not d.exact, "as it was")
    end)
end)

ns:Register("test", "click: the look eye gives your own names back when the last goes off", function(t)
    local E, L = ns.lookEye, ns.look
    local m, k = { step(1, marcel) }, { step(2, kenata) }
    look({ names = { "shadowstalker" }, key = "F12" }, function(d, said)
        E.Click(m)
        t:eq(E.Join(d.names), marcel, "yours put aside")
        t:eq(#said, 0, "a key is set: nothing said")
        E.Click(k); E.Click(m)
        t:eq(E.Join(d.names), kenata, "one still on: yours wait")
        E.Click(k)
        t:eq(E.Join(d.names), "shadowstalker", "the last one off: yours back")
        t:ok(not d.exact, "and still a part of a name")
        -- /flow look stop: the same.
        E.Click(m)
        t:ok(E.Drop("test"), "ended by a command")
        t:eq(E.Join(d.names), "shadowstalker", "yours back")
        t:ok(not E.Drop("test"), "nothing left to end")
    end)
    -- One you typed yourself: lit, and a click takes it out (kept in the names you looked for before).
    look({ names = { marcel, "Echeyakee" }, key = "F12" }, function(d)
        t:eq(E.State(m, d.names, d.exact, false, E.Track()), "own", "lit by what you typed")
        t:eq(E.Click(m), "unown", "a click on it")
        t:eq(E.Join(d.names), "Echeyakee", "only that one goes")
        t:ok(type(d.history) == "table" and #d.history > 0, "Up in the window's box still has them")
    end)
    -- A part of a name you typed lights all three: each is still a switch of its own.
    local f = { step(3, fardel) }
    local all = { m[1], k[1], f[1] }
    look({ names = { "Dabyrie", "Echeyakee" }, key = "F12" }, function(d)
        t:ok(E.IsOn(m[1]) and E.IsOn(k[1]) and E.IsOn(f[1]), "\"Dabyrie\": all lit")
        E.Click(m)
        t:ok(not E.IsOn(m[1]) and E.IsOn(k[1]) and E.IsOn(f[1]), "one off: the others stay lit: " .. E.Join(d.names))
        t:ok(L.Match("Echeyakee", d.names, d.exact) ~= nil, "and your other name is still looked for")
    end, all)
    look({ names = { marcel }, exact = true, key = "F12" }, function(d)
        E.Click(k)
        t:eq(E.Join(d.names), marcel .. ", " .. kenata, "another turned on: the one you typed stays lit")
        E.Click(m); E.Click(k)
        t:eq(E.Join(d.names), marcel, "both off: yours back")
    end, all)
    local quiet = E.Adopt(all, k, function() return "step" end)
    t:ok(#quiet == 2 and quiet[1].common and not m[1].common, "the mob your step names stays on, quietly as it was")
end)

ns:Register("test", "click: the look eye's menu row turns on every mob of the quest, or all off", function(t)
    local E, L = ns.lookEye, ns.look
    local a, b, c = step(1, "Witherbark Axe Thrower"), step(2, "Witherbark Witch Doctor"), step(3, "Witherbark Headhunter")
    for _, s in ipairs({ a, b, c }) do s.title = "Call to Arms" end
    local other = { key = "7:1", step = E.StepOf("7:1"), names = { "Plains Creeper" } }
    local giver = { key = "1164:done", step = E.StepOf("1164:done"), names = { "Old Walker" }, friendly = true }
    look({ key = "F12" }, function(d)
        E.Click({ other }); E.Click({ b })
        local rows = E.QuestItems({ a })
        t:eq(#rows, 1, "one row")
        t:ok(rows[1].text:find("Call to Arms (1 of 3 on)", 1, true) ~= nil and not rows[1].checked, "the quest, and how many are on: " .. rows[1].text)
        rows[1].func()
        t:ok(E.IsOn(a) and E.IsOn(b) and E.IsOn(c) and E.IsOn(other), "all three on, and the other quest's stays")
        t:ok(L.Match("Old Walker", d.names, true) == nil, "not whoever takes the quest in")
        rows = E.QuestItems({ a })
        t:ok(rows[1].checked, "all on: ticked")
        rows[1].func()
        t:eq(E.Join(d.names), "Plains Creeper", "again: all three off, the other stays")
        t:eq(#E.QuestItems({ other }), 0, "a quest with one kind of mob: no row")
        -- (In the menu of Flow Look, from the eye.)
        local menu = L.MenuItems(d, E.QuestItems({ a }))
        t:ok(menu[2].text:find("Every mob of Call to Arms", 1, true) ~= nil, "first in Flow Look's menu, from an eye")
    end, { a, b, c, other, giver })
end)

ns:Register("test", "look eye: names set anywhere else end it, the window saved as it was doesn't", function(t)
    local E = ns.lookEye
    local m = { step(1, marcel) }
    look({ key = "F12" }, function(d)
        E.Click(m)
        E.TakeNames({ marcel }, true, { marcel })
        t:ok(E.Track() ~= nil and #E.Track().own.names == 0, "the window saved with the eye's name: still the eye's")
        t:eq(E.State(m, d.names, d.exact, false, E.Track()), "eye", "lit by the eye")
        d.names = { "Echeyakee" }
        t:eq(E.Track(), nil, "set elsewhere: over")
        t:eq(E.Join(d.names), "Echeyakee", "and left alone")
        t:eq(E.State(m, d.names, d.exact, false, nil), nil, "the eye is shut")
        t:eq(E.State(m, { marcel }, true, true, nil), "step", "the mob your step names, by its own setting")
    end)
end)

-- "Your own names put aside: Witherbark Axe Thrower", which an eye had set (27 Dec.).
ns:Register("test", "look eye: a name an eye set is never kept as one you typed", function(t)
    local E, L = ns.lookEye, ns.look
    local axe, doctor = step(1, "Witherbark Axe Thrower"), step(3, "Witherbark Witch Doctor")
    local finished = {}
    local g = { inLog = function() return true end, finished = function(_, n) return finished[n] == true end,
        completed = function() return false end, has = function() return false end }
    local function form(text, was, exact)
        return { box = { GetText = function() return text end }, exact = { GetChecked = function() return exact end }, was = was, key = "BUTTON4" }
    end
    look({ names = { "Kenata" }, key = "F12" }, function(d)
        E.Click({ axe })
        -- The window, only its key changed.
        L.SaveForm(form(E.Join(d.names), { axe.names[1] }, true))
        t:eq(d.key, "BUTTON4", "the key is saved")
        t:eq(E.Join(E.Track() and E.Track().own.names), "Kenata", "yours is still Kenata")
        t:eq(#(d.history or {}), 0, "and the eye's name isn't among those you looked for")
        finished[1] = true
        E.Check(g, 100, true)
        t:eq(E.Join(d.names), "Kenata", "its step done: yours back, the mob gone")
        -- Saved from a window that still shows the finished one.
        L.SaveForm(form("Witherbark Axe Thrower", { axe.names[1] }, true))
        t:eq(E.Join(d.names), "Kenata", "left as it was: nothing of it is saved")
        L.SaveForm(form("Witherbark Axe Thrower, Bob", { axe.names[1] }, true))
        t:eq(E.Join(d.names), "Bob", "a name typed beside it: only yours")
        E.Click({ doctor })
        t:eq(E.Join(E.Track().own.names), "Bob", "the next eye puts aside only yours")
    end)
    -- A name typed beside an eye that's still on; the eye's taken out by hand.
    finished = {}
    look({ key = "F12" }, function(d)
        E.Click({ axe }); E.Click({ doctor })
        L.SaveForm(form(E.Join(d.names) .. ", Bob", { axe.names[1], doctor.names[1] }, true))
        t:eq(#d.names, 3, "all three looked for")
        t:ok(E.IsOn(axe) and E.IsOn(doctor) and #E.Track().list == 2, "both eyes still on")
        finished[1] = true
        E.Check(g, 100, true)
        t:ok(not L.Match("Witherbark Axe Thrower", d.names, true) and L.Match("Bob", d.names, true) ~= nil, "one done: Bob and the other go on: " .. E.Join(d.names))
        L.SaveForm(form("Bob", { "Bob", doctor.names[1] }, true))
        t:eq(E.Join(d.names), "Bob", "the eye's taken out in the window")
        t:eq(E.Track(), nil, "no eye on")
        -- Typed on purpose, after its eye: yours, done or not.
        L.SaveForm(form("Witherbark Axe Thrower", { "Bob" }, true))
        E.Check(g, 200, true)
        t:eq(E.Join(d.names), "Witherbark Axe Thrower", "typed by you: it stays")
    end)
end)

ns:Register("test", "look eye: an older version's mistake is put right when its step is done", function(t)
    local E = ns.lookEye
    local doctor = step(3, "Witherbark Witch Doctor")
    local done = {}
    local g = { inLog = function() return true end, finished = function(_, n) return done[n] == true end,
        completed = function() return false end, has = function() return false end }
    local function kill(name) return name == "Witherbark Axe Thrower" and { quest = 1164, n = 1, done = done[1] } or nil end
    local d = { names = { doctor.names[1] }, exact = true, track = { list = { doctor }, wrote = doctor.names[1],
        own = { names = { "Witherbark Axe Thrower", "Echeyakee" }, exact = true } } }
    look(d, function()
        t:eq(E.FindOld(d, kill, {}), 1, "one of them is a mob a quest counts")
        t:eq(E.FindOld(d, kill, {}), 0, "looked at once")
        t:eq(E.Check(g, 100, true), 0, "still to do: left")
        t:eq(#d.track.own.names, 2, "both there")
        done[1] = true
        t:eq(E.Check(g, 101, false), 0, "the log not read yet: nothing")
        t:eq(E.Check(g, 102, true), 1, "done: it goes")
        t:eq(E.Join(d.track.own.names), "Echeyakee", "yours stays")
        t:eq(E.Join(d.names), doctor.names[1], "the eye that's on goes on")
        E.Click({ doctor })
        t:eq(E.Join(d.names), "Echeyakee", "the last eye off: only yours is back")
    end)
    d = { names = { "Witherbark Axe Thrower" }, exact = true }
    look(d, function()
        E.FindOld(d, kill, {})
        E.Check(g, 100, true)
        t:eq(#d.names, 0, "with no eye on: gone too")
    end)
end)

ns:Register("test", "look eye: a step done or gone stops it, the wait for a mob doesn't", function(t)
    local E = ns.lookEye
    local inLog, finished, completed, items = { [1164] = true }, {}, {}, {}
    local g = { inLog = function(q) return inLog[q] == true end, finished = function(q, n) return finished[q .. ":" .. n] == true end,
        completed = function(q) return completed[q] == true end, has = function(i) return items[i] == true end }
    look({ names = { "Echeyakee" }, key = "F12" }, function(d)
        E.Click({ step(1, marcel) }); E.Click({ step(2, kenata) })
        t:eq(E.Check(g, 100, true), 0, "still to do")
        t:eq(E.Check(g, 5000, true), 0, "and still, however long it takes to come back")
        finished["1164:1"] = true
        t:eq(E.Check(g, 5001, true), 1, "one looted")
        t:eq(E.Join(d.names), kenata, "the other one you picked goes on")
        inLog[1164] = nil
        t:eq(E.Check(g, 5002, false), 0, "a log not read yet (login) says nothing")
        E.goneAt = {}
        t:eq(E.Check(g, 5003, true), 0, "gone for a moment")
        t:eq(E.Check(g, 5004 + E.GONE_SECS, true), 1, "gone for good")
        t:eq(E.Join(d.names), "Echeyakee", "your own name back")
        t:eq(E.Check(g, 6000, true), 0, "nothing left to check")
    end)
    -- Only the one picked: its quest's others aren't taken up by themselves.
    inLog[1164] = true
    look({ key = "F12" }, function(d)
        E.Click({ step(1, marcel) })
        E.Check(g, 7000, true)
        t:eq(#d.names, 0, "done: nothing watched")
    end)
    t:eq(E.Ended(E.StepOf("pickup:5"), g), nil, "a quest not taken yet")
    inLog[5] = true
    t:eq(E.Ended(E.StepOf("pickup:5"), g), "done", "taken")
    inLog[5], completed[5] = nil, true
    t:eq(E.Ended(E.StepOf("5:done"), g), "done", "handed in")
    inLog[6], items[77] = true, true
    t:eq(E.Ended(E.StepOf("6:item:77"), g), "done", "the item in your bags")
end)

ns:Register("test", "look eye: in a fight the watching changes, the macro waits", function(t)
    local E, L, AC = ns.lookEye, ns.look, ns.afterCombat
    if AC.Waiting(E.JOB) then t:ok(true, "a real one waits: not now") return end
    local ran, scanned = 0, 0
    local waits = E.waits
    look({ key = "F12" }, function()
        withAll({ { L, "SafeApply", function() ran = ran + 1 end }, { L, "Rescan", function() scanned = scanned + 1 end } }, function()
            E.Apply(true)
            t:eq(scanned, 1, "looked around at once")
            t:eq(ran, 0, "the macro and the key wait")
            t:ok(E.waits and AC.Waiting(E.JOB), "for the fight's end")
            AC.Drop(E.JOB)
            E.Apply(false)
            t:eq(ran, 1, "out of one: at once")
            t:ok(not E.waits, "nothing waits")
        end)
    end)
    E.waits = waits
end)

ns:Register("test", "look eye: what its tooltip says", function(t)
    local E = ns.lookEye
    local function all(v) return table.concat(E.TipLines(v), "\n") end
    local s = all({ who = marcel, key = "F12" })
    t:ok(s:find("Off. Click: on", 1, true) and s:find("F12 targets it", 1, true) and s:find("Ctrl + click: only this one", 1, true), "off: what a click does, the key: " .. s)
    s = all({ who = marcel, state = "eye", own = { "Echeyakee" }, fight = true })
    t:ok(s:find("Click: off", 1, true) and s:find("Echeyakee", 1, true), "on: off, and yours come back")
    t:ok(s:find("No key targets it yet", 1, true) and s:find("as the fight ends", 1, true), "no key, and a fight")
    s = all({ who = marcel, on = { kenata, fardel }, platesOff = true, keyNote = "F12 is also a bag" })
    t:ok(s:find("On now: " .. kenata .. ", " .. fardel, 1, true) and s:find("nameplates are off", 1, true) and s:find("F12 is also a bag", 1, true), "what's on now, and what's in the way")
    t:ok(s:find("One press, one mob", 1, true) ~= nil and not all({ who = marcel, on = { kenata } }):find("One press", 1, true), "several on: which one a press takes")
    t:ok(s:find("The key can't find it", 1, true) == nil and all({ who = marcel, state = "eye", find = E.FindLine({ marcel }, { noRoom = { marcel } }) }):find("The key can't find it now", 1, true) ~= nil, "one the macro can't hold is said")
end)

ns:Register("test", "click: the look eye on a tracker's row, beside a quest item", function(t)
    local E, L, RT = ns.lookEye, ns.look, ns.routeTracker
    local goal = { key = "1164:2", kind = "kill", text = "Kill " .. marcel, droppers = { mob(1, marcel, 4) } }
    local none = { key = "1164:3", kind = "explore" }
    local rows = {}
    for i, g in ipairs({ goal, none }) do
        local r = CreateFrame("Frame", nil, UIParent)
        r:SetSize(200, 16)
        r.goal = g
        rows[i] = r
    end
    look({ key = "F12" }, function(d)
        local room = E.Layout(rows, true, { [1] = true })
        t:eq(room[1], E.ROOM, "room for the eye beside the item's")
        t:eq(room[2], nil, "none on a step with nobody to look for")
        local b = rows[1].eye
        t:ok(b and b:IsShown() and not b.lit, "an eye, shut")
        t:ok(not rows[2].eye, "the other row has none")
        t:eq(select(4, b:GetPoint(1)), -RT.ITEM_ROOM, "left of the item's icon")
        t:runs("clicked", b:GetScript("OnClick"), b, "LeftButton")
        t:eq(E.Join(d.names), marcel, "watching")
        E.Layout(rows, true, {})
        t:ok(b.lit, "open")
        t:eq(select(4, b:GetPoint(1)), 0, "no item: at the row's end")
        t:runs("its tooltip", E.Tip, E.RowSpecs(goal))
        local menus = 0
        with(L, "Menu", function() menus = menus + 1 end, function() b:GetScript("OnClick")(b, "RightButton") end)
        t:eq(menus, 1, "a right click: Flow Look's menu")
        local it = E.MenuItems(goal)[1]
        t:ok(it and it.checked, "the row's menu shows it ticked")
        t:runs("the menu's row clicked", it.func)
        t:eq(#d.names, 0, "stopped")
        t:eq(#E.MenuItems(none), 0, "nobody to look for: not in the menu")
        d.noEyes = true
        E.Layout(rows, true, {})
        t:ok(not b:IsShown(), "the setting off: no eyes")
        d.noEyes = nil
        E.Layout(rows, false, {})
        t:ok(not b:IsShown(), "the list folded: none")
        t:runs("the diagnostics", E.Lines)
    end)
    for _, r in ipairs(rows) do r:Hide() end
end)

ns:Register("test", "Flow Look: one that comes back is news again, someone else's is said so", function(t)
    local L = ns.look
    t:eq(L.AlertHow(nil, 100, "a", false, false), "here", "the first time")
    local last = { at = 100, guid = "a", how = "here" }
    t:eq(L.AlertHow(last, 105, "a", false, false), nil, "its nameplate again")
    t:eq(L.AlertHow(last, 105, "b", false, false), nil, "another of the name a moment later")
    last.dead = true
    t:eq(L.AlertHow(last, 105, "a", false, false), nil, "the dead one")
    t:eq(L.AlertHow(last, 105, "b", false, false), "here", "the next one after it died, however soon")
    t:eq(L.AlertHow(last, 105, "b", true, false), nil, "a corpse isn't news")
    t:eq(L.AlertHow(nil, 100, "a", false, true), "taken", "someone else tagged it")
    t:eq(L.AlertHow({ at = 100, guid = "a", how = "taken" }, 103, "a", false, false), "here", "and it's free again")
    t:eq(L.AlertHow({ at = 100, guid = "a", how = "here" }, 100 + L.ALERT_AGAIN, "a", false, false), "here", "later on: again")
end)

ns:Register("test", "Flow Look: a key that does something else says so", function(t)
    local L = ns.look
    t:eq(L.KeyTaken(nil, "X"), nil, "no key")
    t:eq(L.KeyTaken("F12", "MACRO " .. L.MACRO), nil, "on the macro, put there by you: fine")
    local s = L.KeyTaken("F12", "TOGGLEBACKPACK", "Toggle Backpack")
    t:ok(s and s:find("while it looks for something", 1, true) and s:find("Toggle Backpack", 1, true), "Flow Look's only while it looks: " .. tostring(s))
    t:eq(L.KeyTaken("F12", nil, nil), nil, "a free key: nothing to say")
    s = L.KeyTaken("BUTTON5", "ACTIONBUTTON3", "Action Button 3", true)
    t:ok(s and s:find("In here mouse button 5 does Action Button 3", 1, true), "given back in a dungeon: " .. tostring(s))
    t:ok(L.KeyTaken("BUTTON5", "", nil, true):find("left alone", 1, true) ~= nil, "nothing under it")
end)

ns:Register("test", "click: the look eye for common mobs, without a sound (the Plains Creeper report)", function(t)
    local E = ns.lookEye
    local goal = { key = "97539:1", kind = "collect", text = "Kill Plains Creeper or Giant Plains Creeper",
        droppers = { mob(1, "Plains Creeper", 0, 40), mob(2, "Giant Plains Creeper", 0, 40) } }
    local s = E.RowSpecs(goal)
    t:ok(s and s[1].common, "common ones")
    look({ key = "F12" }, function(d)
        t:eq(E.Click(s), "watch", "a click looks for both")
        t:eq(#d.names, 2, "both names")
        t:ok(E.Quiet(E.Track(), "Plains Creeper"), "one in view: no sound")
        E.Click({ step(1, marcel) })
        t:ok(not E.Quiet(E.Track(), marcel) and E.Quiet(E.Track(), "Giant Plains Creeper"), "a named one added: that one has it")
        t:ok(not E.Quiet(nil, "Plains Creeper"), "a name you typed always has it")
    end)
    t:ok(not E.Quiet({ list = s, keepOwn = true, own = { names = { "creeper" } } }, "Plains Creeper"), "your own name kept among them: with its sound")
    local tip = table.concat(E.TipLines({ who = "Plains Creeper", key = "F12", common = true }), "\n")
    t:ok(tip:find("F12 targets one", 1, true) and not tip:find("sound when", 1, true), "its tooltip: " .. tip)
end)
