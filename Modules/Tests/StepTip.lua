-- Self-tests: a step's tooltip is an overview, Ctrl has the rest (Modules/Nav/StepTip.lua). Same harness as
-- Modules/Tests.lua; whatever they touch is put back.
local _, ns = ...
local with = ns.tests.With

local function plain(lines)
    local out = {}
    for i, l in ipairs(lines) do out[i] = ns.stepTip.Plain(l) end
    return out
end
local function has(lines, text)
    for _, l in ipairs(lines) do if l:find(text, 1, true) then return true end end
    return false
end
local function show(lines) return table.concat(lines, " / ") end
local function rowsOf(lines)
    local n = 0
    for _, l in ipairs(lines) do n = n + ns.stepTip.RowsOf(l) end
    return n
end
-- You at a place of the tests' own, `plan` your route, Ctrl held or not; fn(fill): fill(show) -> the tooltip's lines.
local function scene(plan, ctrl, fn)
    local N = ns.nav
    with(N, "plan", plan, function() with(N, "MoreHeld", function() return ctrl end, function()
        with(N, "PlayerPos", function() return { cont = 0, map = 1, x = 0, y = 0, wx = 0, wy = 0 } end, function()
            with(ns.stepTip, "Objectives", function(id) return id == 990581 and { { text = "3/9 Test Tusk" } } or nil end, function()
                fn(function(filler)
                    local tt = N._textTooltip()
                    filler(tt)
                    return plain(tt.lines)
                end)
            end)
        end)
    end) end)
end
local function mobs(n)
    local out = {}
    for i = 1, n do out[i] = { id = 990000 + i, name = "Test Mob Of A Long Name " .. i, min = 20, max = 21, rate = 60 - i } end
    return out
end
local function step(i, title, text, kind, more)
    local g = { key = "99" .. i .. ":1", title = title, text = text, kind = kind, level = 20, provider = "test",
        points = { { cont = 0, map = 1, wx = 300, wy = 400 }, { cont = 0, map = 1, wx = 310, wy = 400 } },
        details = { "Quest: " .. title, "XP: 1200", "A detail of " .. title } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function route(...)
    local plan = {}
    for i, g in ipairs({ ... }) do plan[i] = { goal = g, point = g.points[1] } end
    return plan
end
local function fillOf(g, footer) return function(tt) ns.nav:FillTooltip(tt, g, footer) end end

ns:Register("test", "step tooltip: the overview says what, how many and how far; Ctrl has the rest", function(t)
    local ST = ns.stepTip
    local g = step("0191", "Test Mastery", "Test Mastery: 4 -> 10 Test Panther slain", "kill")
    local tusk = step("0581", "Test Hunt", "Kill Test Warrior, Test Scout or others for Test Tusk", "collect", { target = "Test Tusk", droppers = mobs(9) })
    tusk.key = "990581:1"
    scene(route(g, tusk), false, function(fill)
        local l = fill(fillOf(g, "Click: open it. Right-click: menu."))
        t:eq(#l, 5, "five lines: " .. show(l))
        t:ok(l[1]:find("Test Mastery", 1, true) and l[1]:find("Step 1, 500 yd", 1, true), "the quest, its number and how far")
        t:eq(l[2], "Test Panther 4 of 10", "what's left to do")
        t:eq(l[3], "Why it's here: It's a quest in your log.", "why, in one line")
        t:eq(l[4], "Click: open it. Right-click: menu.", "what the clicks do")
        t:eq(l[5], ns.tipRows.HINT, "and where the rest is")
        l = fill(fillOf(tusk))
        t:eq(l[2], "Kill Test Warrior, Test Scout or others for Test Tusk: 3 of 9", "one with no count of its own: the quest log's")
        t:eq(#l, 4, "no more than that: " .. show(l))
    end)
    scene(route(g, tusk), true, function(fill)
        local l = fill(fillOf(g, "Click: open it. Right-click: menu."))
        for _, s in ipairs({ "Step 1, 500 yd", "Test Mastery", "4 -> 10 Test Panther slain", "XP: 1200", "A detail of Test Mastery", "Click: open it", "Right-click: menu" }) do
            t:ok(has(l, s), "Ctrl: \"" .. s .. "\"")
        end
        t:ok(not has(l, "Hold Ctrl"), "and no hint")
    end)
    t:eq(ST.Do({ text = "Accept: Test quest" }), "Accept: Test quest", "a step that isn't counted: its own words")
    t:eq(ST.Do({ title = "Q", text = "Q: 1 -> 3 Test Crates delivered" }), "Test Crates delivered 1 of 3", "the count comes last")
    t:eq(ST.Do({ text = "Kill X for Y 0/1" }), "Kill X for Y 0 of 1", "wherever it stood")
end)

ns:Register("test", "step tooltip: a step with nothing more to say doesn't offer Ctrl", function(t)
    local g = { key = "test:tip:plain", text = "Go there", kind = "use", points = {} }
    scene({}, false, function(fill)
        local bare = function(tt) ns.stepTip.Overview(tt, g) end
        with(ns.nav, "FillDetails", function(_, tt) tt:AddLine("Go there") tt:AddLine(" ") tt:AddLine("Go there") end, function()
            t:eq(show(fill(bare)), "Go there", "one line, said once")
        end)
        with(ns.nav, "FillDetails", function(_, tt) tt:AddLine("Go there") tt:AddLine("Mind the gap") end, function()
            t:eq(show(fill(bare)), "Go there / " .. ns.tipRows.HINT, "more to say: the hint")
        end)
    end)
end)

ns:Register("test", "step tooltip: an area's row is a line a thing, at most ten rows", function(t)
    local kinds = { "Test Panther", "Test Raptor", "Test Troll", "Test Ogre", "Test Naga", "Test Crab", "Test Bear", "Test Ape" }
    local function area(n)
        local list = {}
        for i = 1, n do
            list[i] = step("07" .. i, "Quest Of " .. kinds[i], string.format("Quest Of %s: %d -> 10 %s slain", kinds[i], i, kinds[i]), "kill", { areaGroup = "test:area" })
        end
        return list
    end
    with(ns.areas, "On", function() return true end, function()
        local list = area(3)
        list[3].kind, list[3].target, list[3].droppers = "collect", "Test Tusk", mobs(3)
        list[3].text = "Quest Of Test Troll: 3 -> 10 Test Tusk"
        list[4] = step("074", "Another Quest", "Another Quest: 0 -> 5 Test Panther slain", "kill", { areaGroup = "test:area" })
        scene(route(unpack(list)), false, function(fill)
            local l = fill(fillOf(list[2], "Click: open it."))
            t:ok(l[1]:find("In this area", 1, true) and l[1]:find("Step 1, 500 yd", 1, true), "the area, its number and how far: " .. show(l))
            t:eq(l[2], "Test Panther 1 of 10 and 0 of 5", "one kind for two quests is one line")
            t:eq(l[3], "Test Raptor 2 of 10", "a line a thing")
            t:ok(l[4]:find("^Test Tusk 3 of 10%s+from Test Mob Of A Long Name 1 or others$"), "who has it: " .. l[4])
            t:eq(l[5] .. " / " .. l[6], "Click: open it. / " .. ns.tipRows.HINT, "the click, then the hint")
            t:ok(not has(l, "Quest Of"), "the quests' names wait for Ctrl")
        end)
        list = area(8)
        scene(route(unpack(list)), false, function(fill)
            local l = fill(fillOf(list[1]))
            t:ok(rowsOf(l) <= ns.stepTip.ROWS and #l == 8, "eight kinds: " .. show(l))
            t:eq(l[#l], "and 2 more. " .. ns.tipRows.HINT, "six of them, the rest counted")
        end)
        scene(route(unpack(list)), true, function(fill)
            local l = fill(fillOf(list[1], "Click: open it."))
            for i = 1, 8 do t:ok(has(l, "Quest Of " .. kinds[i]) and has(l, kinds[i] .. " " .. i .. "/10"), "Ctrl: " .. kinds[i] .. "'s quest and count") end
            t:ok(has(l, "Click: open it"), "and what a click does")
        end)
        -- Every quest's own lines stand before anybody's list of mobs.
        for i = 1, 4 do list[i].kind, list[i].details, list[i].moreMobs = "collect", ns.quests.MobLines(mobs(20), true), ns.quests.MoreMobs(mobs(20), true) end
        scene(route(list[1], list[2], list[3], list[4]), true, function(fill)
            local l = fill(fillOf(list[1]))
            for i = 1, 4 do t:ok(has(l, kinds[i] .. " " .. i .. "/10"), "long lists: " .. kinds[i] .. " is still there") end
            t:ok(#l <= ns.tipRows.TALL + 8 and has(l, "more"), "and they say how many are left out: " .. #l .. " lines")
        end)
    end)
end)

ns:Register("test", "step tooltip: only a note that says so is in the overview, and one at a time", function(t)
    local ST = ns.stepTip
    local g = step("0500", "Test Notes", "Test Notes: 1 -> 2 Test Things", "use")
    local own, n = {}, 0
    -- Every note there is says twenty lines: none of them gets in without Ctrl, all of them do with it.
    for key, def in ns:Each("stepNote") do
        t:ok(type(def.lines) == "function" or type(def.now) == "function", key .. ": says something somewhere")
        t:ok(not def.now or type(def.rank) == "number", key .. ": a line for the overview has its rank")
        own[#own + 1] = { def = def, lines = rawget(def, "lines"), now = rawget(def, "now") }
        n = n + 1
        if def.lines then
            local loud = {}
            for i = 1, 20 do loud[i] = "LOUD " .. key .. " " .. i end
            def.lines = function() return loud end
        end
        def.now = nil
    end
    local ok, err = pcall(function()
        scene(route(g), false, function(fill)
            local l = fill(fillOf(g))
            t:ok(#l == 4 and not has(l, "LOUD"), "the notes wait for Ctrl: " .. show(l))
            for i, o in ipairs(own) do o.def.now = function() return "NOW " .. i .. " " .. ("very long words "):rep(30) end end
            l = fill(fillOf(g))
            local now = 0
            for _, s in ipairs(l) do if s:find("NOW", 1, true) then now = now + 1 end end
            t:eq(now, 1, "each has a line that matters now: one of them is said")
            t:ok(rowsOf(l) <= ST.ROWS, "still within its rows: " .. rowsOf(l))
        end)
        scene(route(g), true, function(fill)
            local l = fill(fillOf(g))
            for _, o in ipairs(own) do o.said = o.lines and has(l, "LOUD") end
            local kinds = {}
            for _, s in ipairs(l) do local k = s:match("^LOUD (.+) %d+$") if k then kinds[k] = true end end
            local count, want = 0, 0
            for _ in pairs(kinds) do count = count + 1 end
            for _, o in ipairs(own) do if o.lines then want = want + 1 end end
            t:eq(count, want, "Ctrl: every note")
        end)
    end)
    for _, o in ipairs(own) do o.def.lines, o.def.now = o.lines, o.now end
    t:ok(ok, tostring(err))
    t:ok(n >= 10, "the notes were all looked at (" .. n .. ")")
end)

ns:Register("test", "step tooltip: the line that changes what you do now", function(t)
    local ST = ns.stepTip
    t:eq(ST.Now({ step("0501", "A", "A: 0 -> 1 b", "kill") }), nil, "nothing in the way: no line")
    local cases = {
        { { blockedBy = "needs 90g (you have 63.4g)", helping = "Tester" }, "Blocked: needs 90g (you have 63.4g)" },
        { { how = { fetch = "You need Test Haunch first: from Test Wolf." } }, "You need Test Haunch first: from Test Wolf." },
        { { how = { done = true, fetch = "You need Test Haunch first." } }, nil },
        { { timed = "Timed (8 min): do it on its own." }, "Timed (8 min): do it on its own." },
        { { amongElites = { kinds = { { name = "Test Brute", min = 40, max = 42 } } } }, "Among elites: Test Brute (40-42). Hard alone at your level." },
        { { elite = true, helping = "Tester" }, "Elite: hard to solo at this level." },
        { { helping = "Tester" }, "Tester's quest: you're helping them." },
        { { helping = "Tester", doneForYou = true }, "You've done this part yourself: it's for Tester." },
    }
    for i, c in ipairs(cases) do t:eq(ST.Now({ step("051" .. i, "A", "A: 0 -> 1 b", "kill", c[1]) }), c[2], "case " .. i) end
    -- A step with no room for it in the quest log yet.
    local g = { key = "pickup:990700", text = "Accept: Test", points = {}, roomAfter = { "990701:done" } }
    with(ns.nav, "Goals", function() return { g } end, function() t:eq(ST.Now({ g }), ns.logRoom.WAITS, "the quest log's full") end)
end)

ns:Register("test", "step tooltip: the longest step there is stays within ten rows", function(t)
    local ST = ns.stepTip
    local long = ("a very long name of a quest nobody could read "):rep(6)
    local details = {}
    for i = 1, 40 do details[i] = "Detail " .. i .. " " .. long end
    local g = step("0600", long, "Kill " .. long .. " for " .. long, "collect", { target = "Test Tusk", droppers = mobs(40),
        moreMobs = ns.quests.MoreMobs(mobs(40), true), details = details, blockedBy = long .. ". " .. long .. ".", helping = long })
    local plan = route(g)
    for i = 1, 12 do plan[#plan + 1] = { goal = step("061" .. i, "Other", "Other: " .. long, "use"), point = g.points[1] } end
    scene(plan, false, function(fill)
        for name, filler in pairs({
            ["the Flow Tracker's"] = fillOf(g, "Click: open it. Right-click: menu. (Change the route on the world map.)"),
            ["a mark's"] = function(tt) ns.markTip.Fill(tt, g, { footer = "Click: open it.", head = "1 [20]" }) end,
        }) do
            local l = fill(filler)
            t:ok(rowsOf(l) <= ST.ROWS, name .. ": " .. rowsOf(l) .. " rows")
            t:ok(l[#l]:find(ns.tipRows.HINT, 1, true) and has(l, "Blocked: ") and has(l, "500 yd"), name .. ": what's in the way, how far, and the hint")
        end
    end)
    -- Your own route, whatever it is now.
    local n = 0
    with(ns.nav, "MoreHeld", function() return false end, function()
        for i, s in ipairs(ns.nav.plan or {}) do
            if i > 8 then break end
            local tt = ns.nav._textTooltip()
            t:runs("your step " .. i, ns.nav.FillTooltip, ns.nav, tt, s.goal, "Click: open it.")
            if rowsOf(plain(tt.lines)) > ST.ROWS or #tt.lines < 2 then n = n + 1 end
        end
    end)
    t:eq(n, 0, "your next steps: none is longer")
end)

ns:Register("test", "step tooltip: Ctrl down or up over it changes it at once", function(t)
    local ST = ns.stepTip
    local owner, other = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
    for _, f in ipairs({ owner, other }) do f:SetSize(10, 10); f:SetPoint("CENTER") end
    local filled = 0
    owner:SetScript("OnEnter", function(self)
        filled = filled + 1
        ns.Tip(self, "ANCHOR_RIGHT")
        ST.Keep(self)
        GameTooltip:AddLine("Test step")
        GameTooltip:Show()
    end)
    owner:GetScript("OnEnter")(owner)
    t:ok(ST.CtrlChanged(), "over it: filled again")
    t:eq(filled, 2, "once")
    ns.nav.CtrlChanged(true)
    t:eq(filled, 3, "and by the key itself")
    GameTooltip:Hide()
    t:ok(not ST.CtrlChanged(), "the mouse has gone: nothing")
    ns.Tip(other, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Something else")
    GameTooltip:Show()
    t:ok(not ST.CtrlChanged() and filled == 3, "another tooltip is up: left alone")
    GameTooltip:Hide()
    local got
    ST.Keep(owner, function(o) got = o end)
    ns.Tip(owner, "ANCHOR_RIGHT")
    GameTooltip:AddLine("Test step")
    GameTooltip:Show()
    ST.CtrlChanged()
    t:eq(got, owner, "a way of its own to fill it")
    GameTooltip:Hide()
    ST.Keep(nil)
    owner:Hide(); other:Hide()
end)

ns:Register("test", "step tooltip: the Flow Tracker's rows, the Flow Router's and the arrow say when Ctrl changes", function(t)
    local N, ST = ns.nav, ns.stepTip
    local g = step("0191", "Test Mastery", "Test Mastery: 4 -> 10 Test Panther slain", "kill")
    local function over(name, frame, field)
        if not (frame and frame:GetScript("OnEnter")) then return end
        local kept
        with(ST, "Keep", function(o) kept = o end, function()
            with(frame, field or "goal", g, function()
                t:runs(name, frame:GetScript("OnEnter"), frame)
                local leave = frame:GetScript("OnLeave")
                if leave then pcall(leave, frame) end
            end)
        end)
        t:eq(kept, frame, name .. " is filled again on Ctrl")
    end
    local f = ns.routeTracker._Frame()
    local row = f and f.rows and f.rows[1]
    if row then with(row, "entry", nil, function() with(row, "blocked", nil, function() over("a row of the Flow Tracker", row) end) end) end
    local M = ns.mapOverlay
    local rows = M._ListRows and M._ListRows()
    row = rows and rows[1]
    if row then
        with(row, "more", nil, function() with(row, "fold", nil, function() with(row, "blocked", nil, function()
            with(M, "PointAt", function() end, function() over("a row of the Flow Router", row) end)
        end) end) end)
    end
    if N.arrowFrame and N.arrowFrame.prof and N.arrowFrame.prof.hit then
        with(N, "profChoice", { goal = g, point = g.points[1] }, function() over("the profession arrow", N.arrowFrame.prof.hit) end)
    end
    -- The arrow, on the way and once you're there (what else is there is in it then).
    if N.arrowFrame and N.current and N.current.goal then
        for _, there in ipairs({ false, true }) do
            for _, ctrl in ipairs({ false, true }) do
                with(N, "arrived", there, function() with(N, "MoreHeld", function() return ctrl end, function()
                    t:runs("the arrow", N.arrowFrame:GetScript("OnEnter"), N.arrowFrame)
                end) end)
            end
        end
    end
    GameTooltip:Hide()
    ST.Keep(nil)
    ns.hoverList.Flush()
    t:ok(true, "(whichever of them this character has)")
end)
