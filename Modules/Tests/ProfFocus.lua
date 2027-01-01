-- Self-tests: professions mode (Crafting/ProfFocus.lua) and the places to fish (Crafting/FishSpots.lua), 26.52.3.
-- "Go get my fishing up right now, where is the closest to get my next level - this mode is no quests."

local _, ns = ...
local with = ns.tests.With

local NAMES = { "Alchemy", "Herbalism", "Skinning", "Cooking", "First Aid", "Fishing" }
local MINE = {
    { name = "Herbalism", rank = 40, max = 75 }, { name = "Alchemy", rank = 75, max = 75 },
    { name = "Fishing", rank = 87, max = 150 }, { name = "Swords", rank = 90, max = 100, other = true },
}

-- Runs fn with the mode's own saved data (none to start with) and MINE as your professions. Nothing is
-- gathered, printed or kept: everything is put back. said: what it printed.
local function mode(fn)
    local PF, pr, N = ns.profFocus, ns.db.prof, ns.nav
    local saved, said = pr.focus, {}
    local pick, key = N.selection, ns.db.nav.selectedKey
    pr.focus, PF.testing = nil, true
    local ok, err = pcall(function()
        with(ns.api, "Professions", function() return MINE end, function()
            with(ns.api, "Skill", function(name)
                for _, p in ipairs(MINE) do if p.name == name then return p.rank, p.max end end
            end, function()
                with(N, "RequestCollect", function() end, function()
                    with(ns.professions, "Changed", function() end, function()
                        with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function() fn(PF, said) end)
                    end)
                end)
            end)
        end)
    end)
    pr.focus, PF.testing = saved, nil
    N.selection, ns.db.nav.selectedKey = pick, key
    if ns.fishSpots then ns.fishSpots.Forget() end
    ns.theme:UpdateRoute()
    pcall(PF.UpdateBar); pcall(PF.UpdateArrowLine)
    if not ok then error(err, 0) end
end
local function has(list, words)
    for _, s in ipairs(list) do if s:find(words, 1, true) then return true end end
    return false
end

ns:Register("test", "professions mode: what it can do for each one, and a cap said plainly", function(t)
    local PF = ns.profFocus
    local expert = { name = "Expert", level = 20, skill = 125, ready = false }
    local s = PF.StatusOf("Fishing", { rank = 87, max = 150 }, expert, true, 15)
    t:ok(s.kind == "go" and not s.stuck and s.short == "87/150", "under its cap: it goes on")
    s = PF.StatusOf("Fishing", { rank = 150, max = 150 }, expert, true, 15)
    t:ok(s.kind == "capped" and s.stuck, "at its cap, too low a level for the next tier: stuck")
    t:eq(s.text, "Fishing can't go any higher yet: it's capped at 150 until you're level 20 (then Expert Fishing).", "and it says until when")
    s = PF.StatusOf("Mining", { rank = 150, max = 150 }, { name = "Expert", level = 20, wait = "it was red at the trainer" }, true, 30)
    t:ok(s.kind == "capped" and s.text:find("red at the trainer", 1, true) and not s.text:find("until you're level", 1, true), "held back by something else: that, not a level you have")
    s = PF.StatusOf("Alchemy", { rank = 75, max = 75 }, { name = "Journeyman", level = 10, ready = true }, true, 15)
    t:ok(s.kind == "train" and not s.stuck, "at its cap and able to train: train")
    t:eq(PF.StatusOf("Cooking", { rank = 300, max = 300 }, nil, true, 60).kind, "done", "300: done")
    t:eq(PF.StatusOf("Cooking", {}, nil, true, 5).kind, "learn", "not learned: learn it")
    t:ok(PF.StatusOf("Skinning", { rank = 40, max = 75 }, nil, false, 15).stuck, "no levelling guide: said, not planned")
    t:eq(PF.StatusOf("Skinning", { rank = 60, max = 75 }, { name = "Journeyman", ready = true }, false, 15).kind, "train", "but it can train: that's a step")
    t:ok(PF.StatusOf("Mining", { rank = 0, max = 0, unsure = true }, nil, true, 15).stuck, "a skill the game doesn't report: said")
end)

ns:Register("test", "professions mode: what can't go on is said once, and again after it changed", function(t)
    local PF = ns.profFocus
    local go = { name = "Fishing", status = { kind = "go", short = "87/150", text = "go" } }
    local cap = { name = "Fishing", status = { kind = "capped", stuck = true, short = "150/150, capped until level 20", text = "capped" } }
    local said = {}
    t:eq(#PF.News({ go }, said), 0, "going: nothing to say")
    local news = PF.News({ cap }, said)
    t:ok(#news == 2 and news[1] == "capped" and news[2]:find("until you stop it", 1, true), "capped, and nothing else to raise: both said")
    t:eq(#PF.News({ cap }, said), 0, "not said twice")
    t:eq(#PF.News({ go }, said), 0, "trained: going again")
    t:eq(#PF.News({ cap, { name = "Cooking", status = go.status } }, said), 1, "capped once more, the other goes on: only the cap")
    t:ok(not PF.AllStuck({ cap, go }) and PF.AllStuck({ cap }), "stuck only when all of them are")
end)

ns:Register("test", "professions mode: only the ticked professions' steps, their training and the way there", function(t)
    local PF, N = ns.profFocus, ns.nav
    local picked = function(p) return p == "Fishing" end
    local function keep(g) g.routeKind = N.KindOf(g, 20); return PF.Keep(g, picked) end
    t:ok(keep({ key = "skill:Fishing", provider = "skillplan", prof = "Fishing" }), "the fishing step")
    t:ok(keep({ key = "train:Fishing", provider = "errands" }), "its training")
    t:ok(not keep({ key = "train:Mining", provider = "errands" }), "not another profession's")
    t:ok(not keep({ key = "train:class", provider = "errands" }), "not the class trainer")
    t:ok(not keep({ key = "weapon:Staves", provider = "weaponskill" }), "nor a weapon master")
    t:ok(keep({ key = "craftbuy:1", provider = "craftbuy", profs = { "Alchemy", "Fishing" } }), "a buy for one of them")
    t:ok(not keep({ key = "craftbuy:1", provider = "craftbuy", profs = { "Alchemy" } }), "not a buy for another")
    t:ok(keep({ key = "repair", provider = "repair" }), "repairs still happen")
    t:ok(not keep({ key = "run:WC", provider = "dungeon" }), "a dungeon run waits")
    for _, kind in ipairs({ "quests", "newQuests", "lowQuests", "battlegrounds", ns.xpBonus.KIND }) do
        t:eq(PF.KindOf(ns:Get("routeKind", kind)), false, kind .. ": off")
    end
    t:ok(PF.KindOf(ns:Get("routeKind", "training")) and PF.KindOf(ns:Get("routeKind", "professions")), "training and professions: on")
    t:eq(PF.KindOf(ns:Get("routeKind", "town")), nil, "town errands: your usual tick")
    t:ok(PF.IsHigh(30, 20) and not PF.IsHigh(20, 18) and not PF.IsHigh(nil, 18), "a zone well above you is a high level area; a city has no level")
end)

ns:Register("test", "professions mode: the quest that teaches the next rank stays on it until it's handed in", function(t)
    mode(function(PF)
        local N = ns.nav
        local function route(steps)
            -- As N:Collect cuts them: the kinds, the mode, then the zones (none of these is in one of yours).
            local list = N.FilterKinds(steps, function(kind) return N:Includes(kind) end, 43, N.PickedIn(steps))
            list = PF.Filter(list)
            local out = {}
            for _, g in ipairs(ns.picks.Keep({}, list, N.PickedIn(list, true))) do out[g.key] = g end
            return out
        end
        for prof, other in pairs({ Cooking = "Fishing", ["First Aid"] = "Cooking", Fishing = "First Aid" }) do
            PF.Stop()
            PF.Start({ prof })
            local ids = ns.skillPlan.Tier(prof, 225, 225, 43).quests
            t:ok(not PF.Teaches(900001) and not PF.Teaches(ns.skillPlan.Tier(other, 225, 225, 43).quests[1]), prof .. ": no other quest")
            for _, id in ipairs(ids) do
                t:ok(PF.Teaches(id), prof .. ": its quest is known")
                local r = route({
                    { key = id .. ":1", provider = "questie", level = 45, heldAt = 44, heldWhy = "level", blockedBy = "level 45 quest: back on the route at level 44", blockedShort = "at level 44" },
                    { key = id .. ":2", provider = "questie", level = 45, heldAt = 50, heldWhy = "elite", blockedBy = "elite, hard to solo" },
                    { key = "qbuy:" .. id .. ":3", provider = "questbuy", kind = "buy" },
                    { key = id .. ":done", provider = "questie", level = 45, deps = { id .. ":1", id .. ":2" } },
                    { key = "900001:1", provider = "questie", level = 43 }, { key = "pickup:900002", provider = "pickups", level = 43 },
                })
                t:ok(r[id .. ":1"] and r[id .. ":2"] and r["qbuy:" .. id .. ":3"] and r[id .. ":done"], prof .. ": what it asks for and its hand-in")
                t:ok(not r["900001:1"] and not r["pickup:900002"], prof .. ": and no other quest's")
                t:ok(r[id .. ":1"] and not r[id .. ":1"].blockedBy and r[id .. ":2"] and r[id .. ":2"].blockedBy, prof .. ": a place that's hard for you is gone to, an elite still waits")
            end
        end
        PF.Stop()
        t:eq(PF.Asked({ { key = "6610:1" } }), nil, "off: nothing of it")
    end)
end)

ns:Register("test", "click: professions mode's ticks start it, add to it and stop it", function(t)
    mode(function(PF, said)
        local N, M, F = ns.nav, ns.menu, ns.focus
        local function row(which)
            for _, it in ipairs(PF.MenuItems()) do if it.profFocus == which then return it end end
        end
        t:ok(not PF.On() and row("Fishing") and not row("Fishing").checked, "off: nothing ticked")
        t:ok(row("Cooking") and row("Cooking").text:find("not learned", 1, true), "Cooking can be ticked before you have it")
        t:ok(not row("Skinning") and not row("Swords"), "a main profession you don't have can't, nor a weapon")
        t:ok(pcall(row("Fishing").func), "a click on Fishing runs")
        t:ok(PF.On() and PF.Picked("Fishing") and not PF.Picked("Alchemy"), "it's on, for Fishing alone")
        t:ok(has(said, "no quests, until you stop it"), "and says so in chat")
        t:ok(not N:Includes("quests") and not N:Includes("newQuests") and N:Includes("training") and N:Includes("professions"), "no quests; training and professions on")
        t:ok(not N:ProfPointerOn() and N.ProfMode() == "route", "its steps are on the main arrow, whatever way you chose for your usual route")
        with(F, "Custom", function() return true end, function()
            with(ns.db.nav, "focus", { { quest = 6 } }, function()
                t:ok(not F.Active(), "a custom route waits")
                t:eq(#ns.db.nav.focus, 1, "with its lines kept")
            end)
        end)
        t:eq(ns.theme.route[1], ns.theme.profPointer[1], "the route is violet")
        pcall(row("Alchemy").func)
        t:ok(PF.Picked("Fishing") and PF.Picked("Alchemy") and #PF.Plan() == 2, "Alchemy ticked too: both")
        pcall(row("Fishing").func)
        t:ok(PF.On() and not PF.Picked("Fishing"), "Fishing unticked: Alchemy goes on")
        pcall(row("all").func)
        t:ok(PF.Picked("Fishing") and PF.Picked("Herbalism") and not PF.Picked("Cooking"), "All: every one you have")
        pcall(row("Fishing").func)
        t:ok(PF.On() and PF.Picked("Herbalism") and not PF.Picked("Fishing") and not row("all").checked, "one unticked from All: the others stay")
        -- The menu: the way out on top, its own section after Route.
        local ok, items = pcall(M.RouteItemsRaw, M)
        local titles, stop = {}, nil
        for _, it in ipairs(ok and items or {}) do
            if it.title then titles[#titles + 1] = it.text end
            if it.profFocus == "stop" then stop = it end
        end
        t:eq(titles[1], "Professions mode", "the way out is the first thing in the Flow menu")
        t:ok(table.concat(titles, ","):find("Route,How it's planned,Professions,Quests", 1, true) ~= nil, "Professions after Route and how it's planned: " .. table.concat(titles, ","))
        t:ok(stop and pcall(stop.func) and not PF.On(), "Stop professions mode: off")
        t:ok(has(said, "Professions mode is off"), "said in chat")
        pcall(row("Fishing").func)
        pcall(row("Fishing").func)
        t:ok(not PF.On(), "the last tick taken out: off")
    end)
end)

ns:Register("test", "click: the bar under the Flow Tracker says professions mode is on and stops it", function(t)
    mode(function(PF)
        if not _G.FlowTracker then t:ok(true, "(no Flow Tracker yet)") return end
        PF.Start({ "Fishing" })
        t:ok(PF.bar and PF.bar:IsShown(), "the bar shows")
        t:ok((PF.bar.text:GetText() or ""):find("Professions mode: Fishing 87/150", 1, true) ~= nil, "it says what and how far: " .. tostring(PF.bar.text:GetText()))
        t:ok(pcall(PF.bar:GetScript("OnEnter"), PF.bar), "hovering it runs")
        GameTooltip:Hide()
        local opened
        with(ns.menu, "Open", function(_, items) opened = items end, function() pcall(PF.bar:GetScript("OnClick"), PF.bar, "RightButton") end)
        t:ok(opened and PF.On(), "right-click: which professions")
        t:ok(pcall(PF.bar:GetScript("OnClick"), PF.bar, "LeftButton") and not PF.On(), "a click stops it")
        t:ok(not PF.bar:IsShown(), "and the bar goes")
    end)
end)

ns:Register("test", "professions mode: aims at 300, keeps their materials, buys only when ticked", function(t)
    mode(function(PF)
        local SP, PC = ns.skillPlan, ns.profChoice
        with(ns.db.prof, "choice", { Alchemy = "notnow" }, function()
            t:ok(PC.IsNotNow("Alchemy"), "Alchemy on Not now")
            PF.Start({ "Fishing", "Alchemy" })
            local targets = SP:Targets()
            t:ok(targets.Fishing and targets.Fishing.target == 300 and not targets.Fishing.optional, "Fishing to 300, a step in its own right")
            t:ok(targets.Alchemy and not targets.Herbalism, "Alchemy too; Herbalism isn't ticked")
            t:eq(SP.PlannedCatch({ Fishing = targets.Fishing }), 63, "catches to come: up to your cap (150), not 300")
            t:ok(not PC.IsNotNow("Alchemy"), "not Not now while it's raised: its materials are kept")
            PF.SetBuy(true)
            t:ok(PC.IsFast("Alchemy") and PC.AnyFast() and not PC.IsFast("Fishing"), "buying ticked: bought for the craft; fish aren't")
            PF.SetBuy(false)
            t:ok(not PC.IsFast("Alchemy") and not PC.AnyFast(), "unticked: nothing bought")
            PF.Stop()
            t:ok(PC.IsNotNow("Alchemy"), "stopped: your own choice is back")
        end)
        with(ns.db.prof, "choice", { Alchemy = "fast" }, function()
            PF.State().buy = nil
            PF.Start({ "Alchemy" })
            t:ok(PF.Buying(), "never chosen here: buying ticked for one of them means buying")
        end)
    end)
end)

ns:Register("test", "professions mode: a pick, turning it on and off are your own choices", function(t)
    local LP = ns.loginPromise
    t:ok(LP.ChoiceWords({ order = "distance", custom = "" }, { order = "distance", custom = "", profs = "Fishing" }):find("turned professions mode on", 1, true), "turned on")
    t:ok(LP.ChoiceWords({ order = "distance", custom = "", profs = "Fishing" }, { order = "distance", custom = "" }):find("stopped", 1, true), "stopped")
    t:ok(LP.ChoiceKey({ order = "distance", custom = "" }) ~= LP.ChoiceKey({ order = "distance", custom = "", profs = "Fishing" }), "a trip's choice tells them apart")
    mode(function(PF)
        local N = ns.nav
        t:ok(not PF.TakePick(N, "skill:Fishing"), "off: a pick is a custom route, as ever")
        PF.Start({ "Fishing" })
        with(N, "Goals", function() return { { key = "skill:Fishing" } } end, function()
            t:ok(PF.TakePick(N, "skill:Fishing") and N.selection.first == "skill:Fishing", "on: one of its steps just goes first")
            t:ok(not PF.TakePick(N, "6:1"), "a quest's step isn't its: it joins your custom route, which waits")
            t:ok(PF.TakePick(N, nil) and N.selection == nil, "the pick cleared")
            -- (26.52.101) A click: any step goes first in it, and it goes on.
            N.CustomAdd(false, function() return N:Select("6:1") end)
            t:ok(PF.On() and N.selection.first == "6:1" and ns.focus.State() == "first", "a quest's step added with a click: first, professions mode goes on")
            t:ok(ns.focus.StateText():find("then professions mode", 1, true) ~= nil, "the bar: " .. ns.focus.StateText())
            ns.focus.ClearClick()
            t:ok(PF.On() and N.selection == nil, "undone")
        end)
    end)
end)

ns:Register("test", "professions mode: /flow prof focus", function(t)
    local PF = ns.profFocus
    t:eq(PF.Parse("focus off", NAMES), "off", "off")
    t:eq(PF.Parse("focus all", NAMES), "all", "all")
    t:eq(PF.Parse("focus buy", NAMES), "buy", "buy")
    local two = PF.Parse("focus fishing first aid", NAMES)
    t:ok(type(two) == "table" and #two == 2, "two at once")
    t:eq(PF.Parse("focus", NAMES), nil, "nothing named: it says how it stands")
    t:ok(pcall(PF.Lines) and pcall(ns.fishSpots.Lines), "the diagnostics' lines")
end)

ns:Register("test", "fishing: a catch is kept as a spot, once", function(t)
    local FS, N = ns.fishSpots, ns.nav
    with(ns.db, "fishSpots", {}, function()
        with(N, "ToWorld", function(_, _, x, y) return 1, x * 1000, y * 1000 end, function()
            t:ok(FS.Need(1441, ns.mapZoneLevels.ZONES) == 130 and FS.Need(1418, ns.mapZoneLevels.ZONES) == nil, "Thousand Needles' water asks for 130, the Badlands have none")
            t:ok(FS.Note({ map = 1413, x = 0.5, y = 0.5, cont = 1, wx = 500, wy = 500 }), "a new one")
            t:ok(not FS.Note({ map = 1413, x = 0.51, y = 0.5, cont = 1, wx = 510, wy = 500 }), "10 yards on: the same")
            t:ok(FS.Note({ map = 1413, x = 0.7, y = 0.5, cont = 1, wx = 700, wy = 500 }), "200 yards on: another")
            t:eq(#ns.db.fishSpots, 2, "two kept")
        end)
    end)
    t:ok(not FS.Note(nil), "nowhere: nothing")
end)

ns:Register("test", "route: a profession's next tier goes with the Trainers tick", function(t)
    -- "It needs to tell me to go to Thunder Bluff to level up my professions": the step was a profession
    -- step, off by default.
    local N = ns.nav
    t:eq(N.KindOf({ key = "train:Cooking", provider = "errands" }, 20), "training", "Journeyman Cooking: Trainers")
    t:ok(ns:Get("routeKind", "training").default == true, "on by default")
    local asked, out = {}, nil
    with(N, "Includes", function(_, kind) return kind == "training" end, function()
        with(ns, "ActiveProfessionPlan", function() return { { name = "Cooking" }, { name = "Mining" } } end, function()
            with(ns.api, "Skill", function(name) if name == "Cooking" then return 60, 75 end end, function()
                with(ns.skillPlan, "TierGoal", function(prof)
                    asked[#asked + 1] = prof
                    return { key = "train:" .. prof, points = { { map = 1456, x = 0.5, y = 0.5 } }, text = "Train Journeyman " .. prof }
                end, function()
                    local ok, res = pcall(ns:Get("navGoal", "errands").collect)
                    t:ok(ok, "the errands gather: " .. tostring(not ok and res or ""))
                    out = ok and res or {}
                end)
            end)
        end)
    end)
    local cooking, mining = false, false
    for _, g in ipairs(out or {}) do
        if g.key == "train:Cooking" then cooking = true end
        if g.key == "train:Mining" then mining = true end
    end
    t:ok(cooking and #asked == 1, "with profession steps off, the one you have is trained")
    t:ok(not mining, "one you only planned isn't: that waits for Profession steps")
end)

-- (26.53.204) It was on and read as off: "cooking focus" typed again said nothing at all.
ns:Register("test", "professions mode: choosing what it does already says it's on already, and begins nothing anew", function(t)
    mode(function(PF, said)
        local made = 0
        with(ns.professions, "Changed", function() made = made + 1 end, function()
            PF.Start({ "Fishing" })
            t:ok(has(said, "Professions mode is on: Fishing 87/150") and made == 1, "the first time: it's on")
            PF.Command("focus fishing")
            t:ok(has(said, "Professions mode is on already: Fishing 87/150"), "again: on already, and how far")
            t:eq(made, 1, "nothing begins anew")
            PF.Start({ "Alchemy" })
            t:ok(has(said, "Professions mode now raises: Alchemy 75/75") and made == 2 and not PF.Picked("Fishing"), "another: it says what it raises now")
            local it = PF.OnlyItem("Alchemy")
            t:ok(it.checked and it.tip:find("It's on already", 1, true), "its tick in a menu says so too, and that a click stops it")
            t:ok(pcall(it.func) and not PF.On() and has(said, "Professions mode is off"), "the click stops it, and says so")
        end)
        t:ok(PF.Same({ all = true }, true, {}) and not PF.Same({ all = true, picks = {} }, false, { Fishing = true }), "all is all")
        t:ok(PF.StartWords(false, false, "x", false):find("waits for your custom route", 1, true), "behind a custom route: it says it waits")
    end)
end)

ns:Register("test", "professions mode: the Flow Tracker's title bar says it's on and for what", function(t)
    local RT = ns.routeTracker
    mode(function(PF)
        PF.Start({ "Fishing" })
        local title = RT.Title("9 steps", false, 0, RT.Leading())
        t:ok(title:find("Professions mode: Fishing", 1, true) and title:find("9 steps", 1, true) and title:find(ns.theme.profPointer.hex, 1, true), "in its colour, with the steps: " .. title)
        PF.Stop()
        t:ok(RT.Title("9 steps", false, 0, RT.Leading()):find("Professions mode", 1, true) == nil, "off: not there")
    end)
end)

ns:Register("test", "professions mode: one part that breaks doesn't keep the bar or the arrow's line from saying it's on", function(t)
    local PF = ns.profFocus
    local ran, jobs = 0, {}
    with(ns.problems, "Job", function(name, err) jobs[#jobs + 1] = name .. ": " .. tostring(err) end, function()
        PF.Watch({ { "news", function() error("a made-up error", 0) end }, { "bar", function() ran = ran + 1 end } })
    end)
    t:eq(ran, 1, "the bar is still drawn")
    t:ok(#jobs == 1 and jobs[1]:find("news: a made-up error", 1, true), "and the error is on the problems list: " .. tostring(jobs[1]))
end)

ns:Register("test", "professions mode: the diagnostics say what of it is on the screen", function(t)
    local PF = ns.profFocus
    local f = { made = true, shown = true, visible = true, alpha = 1, x = 10, y = 20, w = 200, h = 16, text = "Professions mode" }
    t:eq(PF.ScreenLine("bar", f, 1000, 800), "bar: on screen at 10, 20, 200 x 16: \"Professions mode\"", "where and what")
    f.y, f.cut = -40, true
    t:ok(PF.ScreenLine("bar", f, 1000, 800):find("OFF THE SCREEN, cut short", 1, true), "below the screen, and cut: " .. PF.ScreenLine("bar", f, 1000, 800))
    f.visible = false
    t:ok(PF.ScreenLine("bar", f, 1000, 800):find("what it's on is hidden", 1, true), "its parent hidden")
    t:eq(PF.ScreenLine("bar", {}, 1000, 800), "bar: not made", "never made")
    mode(function()
        PF.Start({ "Fishing" })
        local lines = table.concat(PF.Lines(), "\n")
        t:ok(lines:find("the bar under it", 1, true) and lines:find("the line under the arrow", 1, true) and lines:find("the Flow Tracker's title", 1, true), "all three in its section")
    end)
end)
