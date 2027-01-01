-- Self-tests for the dot on a profession's icon on Flow Top Bar (Crafting/ProfNear.lua, 26.53.203). The professions, their next
-- rank and the quest that teaches it are made up, and so is where you stand.

local _, ns = ...

-- Stands in for Flow's own functions while fn runs. list: { table, key, value, ... }
local function stand(list, fn)
    local was = {}
    for i = 1, #list, 3 do was[i] = rawget(list[i], list[i + 1]) list[i][list[i + 1]] = list[i + 2] end
    local ok, err = pcall(fn)
    for i = #list - 2, 1, -3 do list[i][list[i + 1]] = was[i] end
    if not ok then error(err, 0) end
end

local QUEST, HERE, THERE = 900001, 990001, 990002   -- (a quest nobody has done, two zones that are no map of the game's)
local function spot(y, map) return { map = map or HERE, x = 50, y = 50, cont = 1, wx = 0, wy = y, npc = "Somebody" } end
-- "Basketry" is learned from a trainer (in s.ways: its tier), "Kitecraft" by a quest. fn(PN, s): s.me where you stand, s.steps the
-- route's, s.log the quest's entry in your log, s.mine your choice, s.money; s.look() looks again as after an event.
local function near(fn)
    local PN, CC, IB = ns.profNear, ns.craftCap, ns.infoBar
    local s = { me = { map = HERE, cont = 1, wx = 0, wy = 0 }, steps = {}, mine = {}, money = 100000, drawn = 0, shown = true, route = {}, said = {},
        have = { { name = "Basketry", rank = 130, max = 150 }, { name = "Kitecraft", rank = 225, max = 225 } },
        tier = { Basketry = { name = "Expert", cap = 150, level = 20, skill = 125, how = "trainer", ready = true },
                 Kitecraft = { name = "Artisan", cap = 225, level = 35, skill = 225, how = "quest", quests = { QUEST }, ready = true } },
        goal = { Basketry = { key = "train:Basketry", text = "Train Expert Basketry", cost = 5000, points = { spot(900) } },
                 Kitecraft = { key = "train:Kitecraft", text = "Somebody: accept \"A test\"", takesQuest = QUEST, takesName = "A test", points = { spot(900) } } } }
    s.look = function() PN.dirty = true CC.Forget() return PN.Look() end
    PN.testing = true
    stand({
        ns.api, "Professions", function() return s.have end,
        ns.api, "Skill", function(name) for _, p in ipairs(s.have) do if p.name == name then return p.rank, p.max, p.unsure end end end,
        ns.skillPlan, "Tier", function(prof) return s.tier[prof] end,
        ns.skillPlan, "TierGoal", function(prof) return not (s.log and prof == "Kitecraft") and s.tier[prof].ready and s.goal[prof] or nil, s.tier[prof] end,
        ns.craftFirst, "TownAt", function() return "Sometown" end,
        ns.quests, "LogEntries", function() return s.log and { { id = QUEST, title = "A test" } } or {} end,
        ns.profChoice, "Mine", function(prof) return s.mine[prof] or ns.profChoice.ASGO end,
        CC, "CantGo", (function() local real = CC.CantGo; return function(w) return real(w, s.money) end end)(),
        ns.nav, "PlayerPos", function() return s.me end,
        ns.nav, "ZoneOf", function(map) return map end,
        ns.nav, "allSteps", s.steps,
        ns.nav, "Goals", function() return s.route end,
        ns.nav, "RequestCollect", function() end,
        ns.nav, "CtrlHeld", function() return s.ctrl == true end,
        IB, "Shown", function() return s.shown end,
        IB, "IsChosen", function() return true end,
        IB, "Again", function() s.drawn = s.drawn + 1 end,
        ns, "Print", function(_, text) s.said[#s.said + 1] = tostring(text) end,
    }, function() fn(PN, s) end)
    CC.Forget()
end

ns:Register("test", "profession dot: there close by and not far off, and no flicker at the edge", function(t)
    near(function(PN, s)
        s.look()
        t:ok(not PN.Dot("Basketry") and not PN.Dot("Kitecraft"), "900 yards off: none")
        t:eq(s.drawn, 0, "and the bar isn't drawn again")
        s.me.wy = 900 - PN.YARDS + 5
        t:ok(PN.Look() and PN.Dot("Basketry") == ns.theme.profPointer and PN.Dot("Kitecraft") ~= nil, "within 400: both, in the professions' colour")
        t:eq(s.drawn, 1, "drawn once")
        s.me.wy = 900 - PN.YARDS - 50
        t:ok(not PN.Look() and PN.Dot("Basketry"), "a little past the edge: it stays")
        s.me.map = THERE
        t:ok(not PN.Look() and PN.Dot("Basketry"), "over the zone's border and back: it stays")
        s.me.wy = 900 - PN.LEAVE - 5
        t:ok(PN.Look() and not PN.Dot("Basketry"), "gone once you've left")
        s.me.wy = 900 - PN.YARDS - 50; s.me.map = HERE
        t:ok(not PN.Look() and not PN.Dot("Basketry"), "and not back before you're within 400")
        s.me.wy, s.me.map = 800, THERE
        PN.Look()
        t:ok(not PN.Dot("Basketry"), "near, but in another zone: none")
        s.me = { map = HERE, cont = 0, wx = 0, wy = 900 }
        PN.Look()
        t:ok(not PN.Dot("Basketry"), "the other continent: none")
        s.me = nil
        PN.Look()
        t:ok(not PN.Dot("Basketry"), "no position: none")
    end)
end)

ns:Register("test", "profession dot: none for Not now, for a rank you can't learn yet, can't pay, or that is a book", function(t)
    near(function(PN, s)
        s.me.wy = 890
        s.mine.Basketry = ns.profChoice.NOTNOW
        s.look()
        t:ok(not PN.Dot("Basketry") and PN.Dot("Kitecraft"), "Not now: none; the other keeps its own")
        s.mine.Basketry = nil
        PN.Look()
        t:ok(PN.Dot("Basketry"), "taken up again: there, with nothing else to tell it")
        s.tier.Basketry.ready = false; s.tier.Basketry.level = 999
        s.look()
        t:ok(not PN.Dot("Basketry") and PN.why.Basketry:find("level 999", 1, true), "too low a level: none, and it says why")
        s.tier.Basketry.ready = true; s.money = 4999
        s.look()
        t:ok(not PN.Dot("Basketry"), "it costs more than you have: none")
        s.money = 5000
        s.look()
        t:ok(PN.Dot("Basketry"), "enough")
        s.tier.Basketry.how, s.tier.Basketry.book = "book", 1
        s.look()
        t:ok(not PN.Dot("Basketry"), "a book to buy: none")
        s.tier.Basketry = nil
        s.have[2].unsure = true
        s.look()
        t:ok(not PN.Dot("Basketry") and not PN.Dot("Kitecraft"), "no rank after it, or a skill the game doesn't say: none")
    end)
end)

ns:Register("test", "profession dot: the quest that teaches it counts at every stage, a failed one too", function(t)
    near(function(PN, s)
        s.me.wy = 882
        s.look()
        t:eq(PN.Words("Kitecraft", PN.lit.Kitecraft), "Kitecraft: take A test, Somebody, 18 yd", "to take")
        s.log = true
        local steps = ns.nav.allSteps
        steps[1] = { key = "900002:1", points = { spot(882) } }
        steps[2] = { key = QUEST .. ":1", points = { spot(880), spot(600) }, npcs = { "A wounded one" } }
        steps[3] = { key = QUEST .. ":done", points = { spot(882) }, deps = { QUEST .. ":1" }, npcs = { "Somebody" } }
        s.look()
        t:eq(PN.Tip("Kitecraft")[1], "Kitecraft: go on with A test, 2 yd", "taken: what it asks for, nobody named to talk to")
        table.remove(steps, 2)
        PN.Look()
        t:eq(PN.Tip("Kitecraft")[1], "Kitecraft: hand in A test, Somebody, 0 yd", "done: hand it in")
        steps[2] = { key = QUEST .. ":failed", failed = true, points = { spot(900) }, npcs = { "Somebody" } }
        PN.Look()
        t:eq(PN.Tip("Kitecraft")[1], "Kitecraft: retake A test, Somebody, 18 yd", "failed: take it again")
        steps[2].blockedBy = "nobody knows where"
        PN.Look()
        t:ok(not PN.Dot("Kitecraft"), "it can't be done now: none")
    end)
end)

ns:Register("test", "profession dot: the tooltip's line says what and where, and whether it's on your route", function(t)
    near(function(PN, s)
        s.me.wy = 882
        s.look()
        local tip = PN.Tip("Basketry")
        t:eq(tip[1], "Basketry: train Expert, Somebody, 18 yd", "what, who and how far")
        t:eq(tip[2], "Right-click, \"Take me there\": it goes first.", "and the click")
        t:eq(PN.Tip("Fletching"), nil, "no dot: no line")
        s.route[1] = s.goal.Basketry
        t:ok(PN.Tip("Basketry")[2]:find("It's on your route. Right-click", 1, true), "on the route already")
        ns.nav.plan = { { goal = s.goal.Basketry } }   -- (put back after the test: TestAside.lua)
        t:eq(PN.Tip("Basketry")[2], "It's first on your route.", "first already: no click to name")
        ns.nav.plan = {}
        local p = { name = "Basketry", rank = 150, max = 150 }
        local l = ns.profBar.Lines(p, { near = tip, next = "Train Expert Basketry, Sometown." })
        t:eq(table.concat(l, "|"), tip[1] .. "|" .. tip[2] .. "|Ctrl: more", "in the tooltip: in place of the words for the cap, the rest under Ctrl")
        l = ns.profBar.Lines(p, { near = tip, next = "Train Expert Basketry, Sometown.", ctrl = true })
        t:ok(table.concat(l, "|"):find("Next rank: Train Expert Basketry, Sometown.", 1, true), "with Ctrl")
        local line = PN.Line()
        t:ok(line:find("Basketry: train Expert, Somebody, 18 yd (DOT, on the route)", 1, true), "the diagnostics say which has one")
        s.mine.Kitecraft = ns.profChoice.NOTNOW
        PN.Look()
        t:ok(PN.Line():find("Kitecraft none, you said Not now", 1, true), "and why another has none")
    end)
end)

ns:Register("test", "click: a profession's dot: Take me there puts the step first, and professions mode carries on", function(t)
    local PF = ns.profFocus
    local focus = ns.db.prof.focus
    near(function(PN, s)
        stand({ PF, "testing", true, ns.db.prof, "focus", { on = true, picks = { Cooking = true } } }, function()
            s.me.wy = 882
            s.look()
            t:ok(PF.On() and not ns.picks.Any(), "professions mode is on for another one, nothing put first")
            local function rows()
                local out = {}
                for _, r in ipairs(ns.infoBar.ItemRows("professions")) do if r.kind == "near" then out[#out + 1] = r end end
                return out
            end
            local r = rows()
            t:ok(#r == 2 and r[1].text == "Take me there: Basketry, train Expert" and r[2].text == "Take me there: Kitecraft, take A test", "a line for each")
            t:eq(ns.infoBar.ItemRows("professions")[2].kind, "near", "at the top of its menu, under its name")
            t:runs("the click", r[1].func)
            t:eq((ns.picks.List()[1] or {}).key, "train:Basketry", "its step goes first")
            t:ok(PF.On() and ns.db.prof.focus.picks.Cooking, "professions mode is still on, for the same one")
            t:ok(ns.craftCap.Asked("Basketry"), "it's a step though it's below its cap and the mode doesn't raise it")
            r = rows()
            t:ok(r[1].disabled and r[1].text:find("On your route", 1, true), "and the line says so")
            s.log = true
            ns.nav.allSteps[1] = { key = QUEST .. ":failed", failed = true, points = { spot(900) }, npcs = { "Somebody" } }
            s.look()
            t:runs("the click for a quest in your log", rows()[2].func)
            t:eq((ns.picks.List()[1] or {}).quest, QUEST, "that quest goes first")
            t:ok(PF.On(), "professions mode is still on")
        end)
    end)
    t:eq(ns.db.prof.focus, focus, "your own professions mode is as it was")
end)

ns:Register("test", "profession dot: drawn on the corner of its icon; the click on the icon stays, and an error takes only the dot", function(t)
    local PN, IB, PB = ns.profNear, ns.infoBar, ns.profBar
    ns.tests.BarSandbox(function(d)
        local left = ns.db.prof.barOff
        ns.db.prof.barOff = nil
        stand({ ns.api, "ProfessionSlots", function() return { { name = "Cooking", rank = 225, max = 225, line = 1 }, { name = "Fishing", rank = 9, max = 75, line = 2 } } end }, function()
            d.infoBar, d.infoBarMetrics = true, "professions"
            IB.Refresh()
            local function tile(name) for _, b in ipairs(IB.Buttons()) do if b:IsShown() and b.part == name then return b end end end
            local b = tile("Cooking")
            t:ok(b and not b.dot:IsShown() and not b.dotEdge:IsShown(), "no dot by itself")
            if not b then return end
            local wide = b:GetWidth()
            PN.lit = { Cooking = { act = "take", what = "A test", yards = 5, key = "train:Cooking" } }
            IB.Again(PB.ID)
            t:ok(b.dot:IsShown() and b.dotEdge:IsShown() and not tile("Fishing").dot:IsShown(), "a dot, on that one only")
            t:near(b:GetWidth(), wide, 0.5, "nothing beside it moves")
            t:ok(IB.DOT / 2 + 1 - 1 < IB.GAP, "it ends before the number")
            local clicked
            stand({ PB, "Click", function(p) clicked = p end }, function() b:GetScript("OnClick")(b, "LeftButton") end)
            t:eq(clicked, "Cooking", "a click opens the profession, as ever")
            PN.testing = true
            ns.fallBack.OnPurpose(function()
                stand({ PN, "Wanted", function() error("broken on purpose") end }, PN.Look)
            end)
            t:ok(not b.dot:IsShown() and b:IsShown() and b.icon:IsShown() and tostring(b.text:GetText()):find("225", 1, true), "an error: the dot goes, the icon and its level stay")
        end)
        ns.db.prof.barOff = left
    end)
end)

ns:Register("test", "profession dot: nothing is looked for in a dungeon or with the bar off", function(t)
    near(function(PN, s)
        s.me.wy = 890
        s.look()
        t:ok(PN.Dot("Basketry"), "outside: there")
        PN.Clear()
        t:ok(not PN.Dot("Basketry") and s.drawn == 2, "walking in: gone, and the bar drawn")
        local asked = 0
        stand({ ns.craftCap, "Way", function() asked = asked + 1 end }, function()
            stand({ ns, "Paused", function() return "in a dungeon" end }, function() s.look() end)
            s.shown = false
            s.look()
        end)
        t:eq(asked, 0, "nothing was asked")
        t:ok(PN.Line():find("not looking", 1, true), "the diagnostics say so")
    end)
end)
