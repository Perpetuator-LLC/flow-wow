-- Self-tests for 26.53.40: gear asked for in a fight goes on as the fight ends (Gear/AfterFight.lua, SetIcons.lua, KeepSets.lua
-- K.WearChosen, InfoBar.lua IB.BagLater, AfterCombat.lua AC.Put, UI/WaitMark.lua).
-- "If one of those buttons gets pressed, and the player's in combat, can we have it queue it so that as soon as they're out
-- of combat, we switch to that gear set?"
-- What you really have waiting is put aside by the testAsides "gear after the fight" and "after this fight".
local _, ns = ...
local with = ns.tests.With
local W, AC, SI, SE, SX, SB, K, IB, S = ns.gearWait, ns.afterCombat, ns.setIcons, ns.setEdit, ns.setChange, ns.setBuild, ns.keepSets, ns.infoBar, ns.bagSlots

-- Stand-ins one inside the other: { { table, name, value }, ... }
local function all(list, fn)
    local function nest(i)
        if not list[i] then return fn() end
        with(list[i][1], list[i][2], list[i][3], function() nest(i + 1) end)
    end
    nest(1)
end

-- A character in a fight with two sets, Cat on. fn(w):
--   w.fight, w.dead, w.cast, w.busy: what's going on; w.deaf: the game does nothing when asked; w.asked: the sets asked for;
--   w.said; w.over(): the fight ends; w.pull(): another begins; w.look(): the time a piece has to land is over; w.click(id)
local function scene(fn)
    local w = { fight = true, asked = {}, said = {}, sets = { { id = 1, name = "Cat", worn = true }, { id = 2, name = "Bear" }, { id = 3, name = "Resto" } } }
    local later = {}
    function w.over() w.fight = false; AC.Flush() end
    function w.pull() w.fight = true; W.Pulled() end
    function w.look() while later[1] do table.remove(later, 1)() end end
    function w.puton(id) for _, s in ipairs(w.sets) do s.worn = s.id == id end; W.Look() end
    function w.set(id) for _, s in ipairs(w.sets) do if s.id == id then return s end end end
    function w.click(id) return SI.Click(w.set(id), "LeftButton") end
    function w.waits() local j = SI.Job() return j and j.what or nil end
    all({
        { SE, "InFight", function() return w.fight end }, { SE, "Busy", function() return w.busy or false end },
        { W, "Dead", function() return w.dead or false end }, { W, "Casting", function() return w.cast or false end },
        { W, "After", function(_, f) later[#later + 1] = f end },
        { SI, "Has", function() return true end },
        { SI, "Sets", function() local o = {} for i, s in ipairs(w.sets) do o[i] = s end return o, 0 end },
        { SI, "Off", function(s) return s.worn and {} or { { slot = 1, id = 900001 } } end },
        { SX, "For", function(s) return s.worn and (w.better or {}) or { { slot = 1, state = "missing", id = 900001 } }, {} end },
        { SX, "Name", function() return "Thing" end },
        { SI, "Use", function(s)
            if w.fight then error("asked of the game in a fight") end
            w.asked[#w.asked + 1] = s.name
            if not w.deaf then for _, o in ipairs(w.sets) do o.worn = o == s end end
            return true
        end },
        { K, "Clicked", function(name) w.clicked = name end },
        { ns, "Print", function(_, s) w.said[#w.said + 1] = tostring(s) end },
    }, function()
        local busy, editing = SB.busy, SE.busy
        SB.busy, SE.busy = nil, nil
        local ok, err = pcall(fn, w)
        SB.busy, SE.busy = busy, editing
        if not ok then error(err, 0) end
    end)
    pcall(SI.Refresh)   -- (your own icons again)
end
local function ended() return W.log[#W.log] and W.log[#W.log].ended end

ns:Register("test", "gear after a fight: a set clicked in one goes on as it ends, once, by the way of any click", function(t)
    scene(function(w)
        t:eq(w.click(2), "queued", "in a fight: it waits")
        t:ok(w.waits() == "Bear" and #w.asked == 0, "and nothing is asked of the game")
        t:ok(#w.said == 1 and w.said[1]:find("as soon as the fight ends", 1, true), "one line says so: " .. tostring(w.said[1]))
        t:eq(AC.Flush(), 0, "looked at while the fight goes on: it stays")
        w.over()
        t:eq(table.concat(w.asked, ","), "Bear", "the fight ends: it goes on")
        t:eq(w.clicked, "Bear", "and is brought up to date like any click's")
        W.Look()
        t:ok(w.waits() == nil and ended() == "on", "it's on: nothing waits")
        w.look(); w.over()
        t:ok(#w.asked == 1 and #w.said == 1, "never a second time, and nothing more is said")
    end)
end)

ns:Register("test", "gear after a fight: another set clicked moves it, the same one takes it back, the one you wear ends it", function(t)
    scene(function(w)
        w.click(2)
        t:eq(w.click(3), "queued", "you change your mind")
        t:eq(w.waits(), "Resto", "one at a time: the last one")
        t:eq(w.click(3), "off", "clicked again: taken back")
        t:ok(w.waits() == nil and AC.Count() == 0, "nothing waits")
        w.click(2)
        t:eq(w.click(1), "worn", "the one you're wearing")
        t:ok(w.waits() == nil, "so the other isn't put on")
        w.better = { { slot = 5, state = "on", id = 900002, up = true } }
        t:eq(w.click(1), "queued", "but with something better for it in your bags it waits too")
        w.click(1); w.better = nil
        w.over()
        t:eq(#w.asked, 0, "the fight ends: nothing goes on")
        -- Out of a fight a click is what it was, and calls off one that waits (you're dead).
        w.fight = true; w.click(2); w.dead = true; w.over()
        t:eq(w.click(3), "use", "another one clicked out of the fight: now")
        t:ok(w.waits() == nil and w.asked[1] == "Resto", "and the one that waited is off")
    end)
end)

ns:Register("test", "gear after a fight: a new pull in between, and it's tried at the end of that one", function(t)
    scene(function(w)
        w.deaf = true
        w.click(2)
        w.over()
        t:eq(#w.asked, 1, "asked")
        w.pull()
        t:ok(w.waits() == "Bear" and SI.Job().state == "waiting", "a pull before it was on: it waits again")
        w.look()
        t:ok(SI.Job().state == "waiting" and #w.asked == 1, "the look from before changes nothing")
        w.deaf = false
        w.over()
        t:eq(#w.asked, 2, "the next end: asked again")
        w.look()
        t:ok(w.waits() == nil and ended() == "on" and #w.said == 1, "on, with nothing said about it")
        t:ok(W.Text(W.log[#W.log], "x"):find("came between 1 time", 1, true), "the diagnostics know: " .. W.Text(W.log[#W.log], "x"))
        -- The pull after it went on: over.
        w.puton(1); w.click(2); w.over(); w.pull()
        t:eq(w.waits(), nil, "on before the pull: nothing waits")
    end)
end)

ns:Register("test", "gear after a fight: the game refuses it: tried after the next fights, three times, never in a loop", function(t)
    scene(function(w)
        w.deaf = true
        w.click(2); w.over(); w.look()
        t:ok(#w.asked == 1 and w.waits() == "Bear" and w.said[2]:find("after your next fight", 1, true), "said: " .. tostring(w.said[2]))
        AC.Flush(); AC.Flush(true); w.look()
        t:eq(#w.asked, 1, "not asked again out of a fight")
        t:eq(SI.Waits(w.set(2)), "again", "its icon says what it waits for")
        for _ = 1, 2 do w.pull(); w.over(); w.look() end
        t:ok(#w.asked == 3 and w.waits() == nil, "three times, then Flow leaves it")
        t:ok(#w.said == 3 and w.said[3]:find("3 times", 1, true), "and says why: " .. tostring(w.said[3]))
        -- A click on a refused one tries now.
        w.fight = true; w.click(2); w.over(); w.look()
        w.deaf = false
        t:eq(w.click(2), "use", "clicked: now, not taken back")
        t:eq(w.waits(), nil, "nothing waits after it")
    end)
end)

ns:Register("test", "gear after a fight: dead, casting, a loading screen or Flow swapping gear are waited out", function(t)
    scene(function(w)
        w.click(2)
        w.dead = true; w.over()
        t:ok(#w.asked == 0 and SI.Waits(w.set(2)) == "dead", "dead: it waits")
        w.dead, w.cast = false, true; AC.Flush(true)
        t:ok(#w.asked == 0 and SI.Waits(w.set(2)) == "cast", "casting")
        w.cast, W.loading = false, true; AC.Flush(true)
        t:ok(#w.asked == 0 and SI.Waits(w.set(2)) == "load", "a loading screen")
        w.sets = {}; W.Look()
        t:eq(w.waits(), "Bear", "your sets can't be read there: it isn't taken for gone")
        w.sets = { { id = 2, name = "Bear" } }
        W.loading, w.busy = nil, true; AC.Flush(true)
        t:ok(#w.asked == 0 and SI.Waits(w.set(2)) == "swap", "Flow is swapping gear")
        w.busy = false; AC.Flush(true)
        t:eq(#w.asked, 1, "then it goes on")
    end)
    -- Flow was building sets as the fight began: that stops, and the build's own click is this one.
    scene(function(w)
        SB.busy = { after = { id = 3, name = "Resto" } }
        w.busy = true
        w.click(2)
        w.over()
        t:ok(SB.busy.after == nil and SB.busy.stop and SB.busy.soon, "the build is told to stop")
        SB.busy, w.busy = nil, false; AC.Flush(true)
        t:eq(table.concat(w.asked, ","), "Bear", "and the set clicked last goes on")
    end)
end)

ns:Register("test", "gear after a fight: a set deleted or on already is dropped; what the queue holds of others stays", function(t)
    scene(function(w)
        w.click(2)
        table.remove(w.sets, 2); W.Look()
        t:ok(w.waits() == nil and ended() == "the set is gone" and w.said[2]:find("gone", 1, true), "deleted meanwhile: dropped, and said")
        w.click(3); w.puton(3)
        t:ok(w.waits() == nil and ended() == "on already" and #w.said == 3, "on already: dropped, nothing said")
        w.over()
        t:eq(#w.asked, 0, "neither is put on")
        -- The diagnostics.
        t:ok(table.concat(W.Lines(), "\n"):find("Bear: the set is gone after", 1, true), "how each ended: " .. table.concat(W.Lines(), " | "))
        w.fight = true
        for i = 1, 12 do w.click(i % 2 == 0 and 1 or 3); w.click(1) end
        t:ok(#W.log <= W.KEEP, "the last few only")
        W.End(SI.JOB, "the test is over")
    end)
    -- AfterCombat's part: one that isn't ready stays, the others run, and one whose question errors runs.
    local ran, ready = {}, "no"
    AC.Put("test:wait", function() ran[#ran + 1] = "wait" end, function() return ready end)
    AC.Held("test:plain", function() ran[#ran + 1] = "plain" end, true)
    t:eq(AC.Flush(true), 0, "a look at the waiting ones leaves the plain one for the end of the fight")
    AC.Flush()
    t:ok(table.concat(ran, ",") == "plain" and AC.Waiting("test:wait") and not AC.RunOne("test:wait"), "the end of a fight: the plain one runs")
    ready = nil
    AC.Flush(true)
    t:ok(table.concat(ran, ",") == "plain,wait" and AC.Count() == 0, "ready: it runs, once")
    AC.Put("test:bad", function() ran[#ran + 1] = "bad" end, function() error("test error") end)
    AC.Flush()
    t:eq(ran[3], "bad", "never stuck")
end)

ns:Register("test", "click: a gear set icon clicked in a fight glows with a clock until the set is on, or it's clicked again", function(t)
    scene(function(w)
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:SetSize(300, 300); holder:SetPoint("CENTER")
        local bar = SI._MakeBar(holder)
        with(SI, "On", function() return true end, function() with(SI._Bars(), "test", bar, function()
            local ok, err = pcall(function()
                SI.Refresh()
                local b, other = bar.icons[2], bar.icons[3]
                local function press(x) x:GetScript("OnClick")(x, "LeftButton") end
                local U = ns.ui
                t:ok(b.set.name == "Bear" and not U.Waits(b), "no mark to begin with")
                press(b)
                t:ok(U.Waits(b) and not U.Waits(bar.icons[1]) and not U.Waits(other), "clicked: marked, and no other")
                t:ok(ns.pulse.Has(b.flowWait.glow) and not ns.pulse.Has(b.flowWait), "the glow pulses, the clock stands still")
                press(other)
                t:ok(U.Waits(other) and not U.Waits(b) and not ns.pulse.Has(b.flowWait.glow), "another: the mark moves")
                press(other)
                t:ok(not U.Waits(other), "again: gone")
                -- Bags closed as the fight ends: on all the same, and no mark when they open.
                press(b)
                holder:Hide()
                w.over(); W.Look()
                t:ok(w.asked[1] == "Bear" and not U.Waits(b), "your bags closed: it's on, and the mark is gone")
                holder:Show(); SI.Refresh()
                t:ok(not U.Waits(b), "open again: no mark")
                -- What the tooltip says.
                w.puton(1); w.fight = true
                local function tip(s) return table.concat(SI.Tip(s, w.fight, { "x" }, nil, SI.Waits(s)), "\n") end
                t:ok(tip(w.set(2)):find("In a fight: click to put it on as soon as the fight ends.", 1, true), "in a fight: " .. tip(w.set(2)))
                press(b)
                t:ok(tip(w.set(2)):find("Goes on when the fight ends.|r Click again to cancel.", 1, true), "waiting: " .. tip(w.set(2)))
                t:runs("and the mouse on it", SI.Hover, b); SI.Leave()
                press(b)
            end)
            for _, b in ipairs(bar.icons) do ns.ui.WaitMark(b, false) end
            holder:Hide(); bar:Hide()
            t:ok(ok, "ran whole: " .. tostring(err))
        end) end)
    end)
    t:eq(ns.ui.WaitClockSize(20), 12, "the clock on the smallest icon"); t:eq(ns.ui.WaitClockSize(34), 17, "and on the largest")
end)

ns:Register("test", "click: \"Put it on\" in a set's menu waits for the end of the fight too, and reads \"Don't put it on\" then", function(t)
    scene(function(w)
        local function row(text) for _, it in ipairs(SI.MenuItems(w.set(2))) do if it.text == text then return it end end end
        local it = row("Put it on")
        t:ok(it and not it.disabled and pcall(it.func), "in a fight: not greyed out")
        t:eq(w.waits(), "Bear", "it waits")
        t:ok(row("Put it on") == nil, "one entry, not two")
        it = row("Don't put it on")
        t:ok(it and it.tip:find("when the fight ends", 1, true) and pcall(it.func), "and it can be taken back there")
        t:ok(w.waits() == nil and row("Put it on") ~= nil, "taken back")
    end)
end)

ns:Register("test", "gear after a fight: \"Wear it\" on a piece in a fight puts it on as the fight ends", function(t)
    scene(function(w)
        local ID, worn, choice = 900010, {}, "wear"
        local puts = 0
        local role = ns.db.gear.onRole
        ns.db.gear.onRole = "dps"
        all({
            { K, "CountRoles", function() return { "dps" } end },
            { K, "Wants", function() return worn[1] ~= ID and not w.none and { { id = ID, link = "|cff1eff00|Hitem:900010::::|h[Hat]|h|r", slot = 1 } } or {} end },
            { ns.disposition, "Choice", function() return choice end },
            { SE, "Equip", function(_, slot) puts = puts + 1; worn[slot] = ID return true end },
            { SX, "Worn", function() local o = {} for s, id in pairs(worn) do o[s] = { id = id } end return o end },
        }, function()
            local now, _, after = K.WearChosen(ID)
            t:ok(now == nil and after == "when the fight ends" and puts == 0, "it waits: " .. tostring(after))
            t:eq(ns.sellNotWear.WearText("Hat", now, { "Bear" }, after), "Hat: goes on when the fight ends. Your Bear set takes it at its next click.", "and that's said")
            w.over(); W.Look()
            t:ok(worn[1] == ID and puts == 1 and ended() == "on", "on as it ends")
            worn, w.fight = {}, true
            K.WearChosen(ID); choice = "list"; w.over()
            t:ok(puts == 1 and ended() == "you chose otherwise", "you'd rather sell it after all: left alone")
            choice, w.fight = "wear", true
            K.WearChosen(ID); w.none = true; w.over()
            t:ok(puts == 1 and w.said[#w.said]:find("wasn't put on", 1, true), "no longer better: said why")
            w.none = nil
            t:eq((K.WearChosen(ID)), "dps", "out of a fight: at once, as before")
        end)
        ns.db.gear.onRole = role
    end)
end)

ns:Register("test", "click: a bag dropped on a bag slot of Flow Top Bar in a fight goes in as the fight ends", function(t)
    scene(function(w)
        local ID, held, inBag, calls = 900020, 1, true, {}
        local cursor = ID
        all({
            { S, "OnCursor", function() return cursor, "|cffffffff|Hitem:900020::::|h[Big Bag]|h|r" end },
            { S, "CursorFull", function() return cursor ~= nil end }, { S, "Drop", function() cursor = nil end },
            { S, "PutAway", function() cursor = nil end },
            { S, "Find", function(id) if inBag and id == ID then return 0, 4 end end },
            { S, "Pick", function() cursor = ID end }, { S, "Held", function() return held end },
            { ns.bankBags, "KindOf", function(id) return id == ID and 0 or nil end },
            { IB, "BagInvSlot", function(b) return 19 + b end }, { IB, "DrawBagSlots", function() end },
            { IB, "BagCall", function(kind, bag) calls[#calls + 1] = kind .. bag; held, cursor = cursor, nil return true end },
        }, function()
            t:eq(IB.BagAction("put", 2, true), "later", "dropped in a fight: it waits")
            t:ok(cursor == nil and #calls == 0 and IB.BagJob(2) ~= nil, "back in your bags till then, the slot marked")
            t:eq(IB.BagAction("open", 2, true), "open", "a bag still opens in a fight")
            calls, cursor = {}, ID
            IB.BagAction("put", 3, true)
            t:ok(IB.BagJob(2) == nil and IB.BagJob(3) ~= nil, "dropped on another slot: there instead")
            cursor = 5; w.over()
            t:ok(#calls == 0 and W.Until(IB.BagJob(3)) == "when nothing is on your pointer", "something of yours is on the pointer: it waits")
            cursor = nil; AC.Flush(true); W.Look()
            t:ok(table.concat(calls, ",") == "put3" and held == ID and IB.BagJob(3) == nil and cursor == nil, "then it's in")
            held, cursor, w.fight, inBag = 1, ID, true, false
            IB.BagAction("put", 2, true); w.over()
            t:ok(IB.BagJob(2) == nil and w.said[#w.said]:find("isn't in your bags any more", 1, true), "sold meanwhile: said")
            cursor, w.fight = 7, true
            t:eq(IB.BagAction("put", 2, true), nil, "what isn't a bag: as before")
        end)
    end)
end)
