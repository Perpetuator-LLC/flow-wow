-- Self-tests for what Flow's marks say when you point at them (Modules/Nav/MarkTip.lua, 0.35.856).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.
--
-- The case: the game's map pin, which Flow puts on your next step, said only "Map Pin" on the minimap.

local _, ns = ...

local with = ns.tests.With
local function has(lines, text)
    for _, l in ipairs(lines or {}) do
        if type(l) == "string" and l:find(text, 1, true) then return true end
    end
    return false
end
local function show(lines) return table.concat(lines or {}, " | ") end

-- A route of `n` steps at one spot (cont 0, 100/100), then one far off.
local function route(n)
    local plan = {}
    for i = 1, n do
        plan[i] = { goal = { key = "test:mark" .. i, text = "Turn in: Test Quest " .. i, points = {} }, point = { cont = 0, wx = 100 + i, wy = 100 } }
    end
    plan[#plan + 1] = { goal = { key = "test:far", text = "Far away", points = {} }, point = { cont = 0, wx = 5000, wy = 100 } }
    return plan
end

ns:Register("test", "mark tooltips: the step's own words, its number, distance and why", function(t)
    local MK = ns.markTip
    t:eq(MK.Head(3, 240, {}), "Step 3, 240 yd", "the line above it")
    t:eq(MK.Head(3, 240, MK.Why({ forcedBy = "arrived", optional = true })), "Step 3, 240 yd  (held: you got here; optional)", "and why")
    t:eq(MK.Head(nil, nil, {}), nil, "nothing known: no line")
    t:ok(has(MK.Why({ profession = "minimap" }), "on the minimap only"), "a profession step on the minimap only says so")
    t:eq(MK.Why({ forcedBy = "something new" })[1], "held: something new", "a reason with no words of its own still shows")
    local N = ns.nav
    local plan = route(1)
    with(N, "plan", plan, function()
        local tt = N._textTooltip()
        t:ok(MK.Fill(tt, plan[1].goal, { yards = 240 }), "filled")
        t:ok(has(tt.lines, "Step 1, 240 yd"), "its number and distance: " .. show(tt.lines))
        t:ok(has(tt.lines, "Turn in: Test Quest 1"), "the step's text")
        t:ok(not has(tt.lines, "Also here"), "alone at its spot: no 'Also here'")
    end)
end)

ns:Register("test", "mark tooltips: several steps at one spot are all listed, with a cap and Ctrl for all", function(t)
    local MK, N = ns.markTip, ns.nav
    local plan = route(7)
    with(N, "plan", plan, function()
        local at = MK.StepsAt(plan, plan[1].point, MK.SAME_YARDS, plan[1].goal.key)
        t:eq(#at, 6, "the other six at the spot, not the far one")
        with(N, "MoreHeld", function() return false end, function()
            local tt = N._textTooltip()
            MK.Fill(tt, plan[1].goal, { yards = 10 })
            t:ok(has(tt.lines, "Also here:"), "'Also here': " .. show(tt.lines))
            -- (As many as the overview has room for: StepTip.lua.)
            local n = 0
            for i = 2, 7 do if has(tt.lines, "Step " .. i .. ": Turn in: Test Quest " .. i) then n = n + 1 end end
            t:ok(n == 6 or n >= 3 and has(tt.lines, "and " .. (6 - n) .. " more. " .. N.MORE_HINT), "the first of them, the rest counted, Ctrl for all: " .. show(tt.lines))
            t:ok(#tt.lines <= ns.stepTip.ROWS, "still an overview: " .. #tt.lines .. " lines")
            t:ok(not has(tt.lines, "Far away"), "a step elsewhere isn't")
        end)
        with(N, "MoreHeld", function() return true end, function()
            local tt = N._textTooltip()
            MK.Fill(tt, plan[1].goal, { yards = 10 })
            t:ok(has(tt.lines, "Step 7: Turn in: Test Quest 7"), "Ctrl: every one of them")
            t:ok(not has(tt.lines, " more"), "and none left out")
        end)
    end)
end)

ns:Register("test", "mark tooltips: your own waypoint says it's yours", function(t)
    local MK = ns.markTip
    local tt = ns.nav._textTooltip()
    MK.Own(tt, { map = 1, x = 0.5, y = 0.5, note = "Camp" }, { yards = 120 })
    t:ok(has(tt.lines, "Your waypoint: Camp"), "named as yours, with its note: " .. show(tt.lines))
    t:ok(has(tt.lines, "You set it yourself"), "says you set it")
    t:ok(has(tt.lines, "120 yd"), "and how far")
    tt = ns.nav._textTooltip()
    MK.Fill(tt, { key = "user:wp", title = "Your waypoint", points = {} }, { yards = 50 })
    t:ok(has(tt.lines, "You set it yourself"), "the minimap's mark for it (key user:wp) says the same")
end)

ns:Register("test", "mark tooltips: a herb or vein says what to gather and why it's marked", function(t)
    local MK = ns.markTip
    local spot = { name = "Liferoot", prof = "Herbalism", skill = 150, cont = 0, wx = 0, wy = 0 }
    local lines = {}
    for _, l in ipairs(MK.NodeLines(spot, { rank = 190, d = 40, look = "ring", mode = "minimap" })) do lines[#lines + 1] = l[1] end
    t:eq(lines[1], "Pick Liferoot", "what to do there")
    t:ok(has(lines, "Herbalism 190 (needs 150): still raises your skill, until about 250"), "your skill and what it needs: " .. show(lines))
    t:ok(has(lines, "on the minimap only"), "why it's marked")
    t:ok(has(lines, "About 40 yd"), "how far")
    lines = {}
    for _, l in ipairs(MK.NodeLines(spot, { rank = 260, step = "Herbalism 190 -> 225" })) do lines[#lines + 1] = l[1] end
    t:ok(has(lines, "no longer raises your skill"), "past it: says so")
    t:ok(has(lines, "For your profession step: Herbalism 190 -> 225"), "the profession step it's for")
    t:eq(MK.GatherWords({ name = "Iron Deposit", prof = "Mining" }), "Mine Iron Deposit", "ore is mined")
    local g = MK.NodeGoal(spot)
    t:eq(g.text, "Pick Liferoot", "the minimap's profession pin names it the same way")
    local tt = ns.nav._textTooltip()
    MK.Fill(tt, g, { yards = 30 })
    t:ok(has(tt.lines, "Pick Liferoot"), "and its tooltip goes through the node's lines: " .. show(tt.lines))
end)

local secretTip   -- (made once, the first time the test runs)
ns:Register("test", "mark tooltips: the game's 'Map Pin' line is found, alone or among other names", function(t)
    local MK = ns.markTip
    t:ok(MK.HasPinWords("Map Pin", "Map Pin"), "alone")
    t:ok(MK.HasPinWords("Innkeeper Bates\nmap pin", "Map Pin"), "among the minimap's other names, any case")
    t:ok(not MK.HasPinWords("Map Pin Location", "Map Pin"), "not the pin's chat link words")
    t:ok(not MK.HasPinWords(nil, "Map Pin"), "nothing")
    -- A line the game hides (a secret) is never indexed: the taint log blamed MarkTip for it (0.35.859).
    local SECRET = "Map Pin"
    local realSafe = ns.api.Safe
    with(ns.api, "Safe", function(v) if v == SECRET then return nil end return realSafe(v) end, function()
        local ok, got = pcall(MK.HasPinWords, SECRET, "Map Pin")
        t:ok(ok and got == false, "a hidden line: unwrapped to nothing, not read")
        secretTip = secretTip or CreateFrame("GameTooltip", "FlowTestMarkTipSecret", UIParent, "GameTooltipTemplate")
        secretTip:SetOwner(UIParent, "ANCHOR_NONE")
        secretTip:AddLine(SECRET)
        secretTip:AddLine("Innkeeper Bates")
        local texts = MK.TipTexts(secretTip)
        secretTip:Hide()
        t:eq(texts[1], nil, "and a tooltip's hidden line isn't kept")
        t:eq(texts[2], "Innkeeper Bates", "its other lines are")
    end)
    local lines = MK.TaxiLines({ text = "Turn in: Gelkis Alliance" }, 180, 1)
    t:eq(lines[1], "Flow: fly here for step 1", "the ringed flight master says what it's for")
    t:ok(has(lines, "It lands you about 180 yd from it."), "and how near it lands you")
end)

-- A hover: the minimap's step mark (its OnEnter, as the mouse would), and the game's pin tooltip.
local testPin
ns:Register("test", "click: hovering the minimap's step mark and the game's map pin shows the step", function(t)
    local MK, N, P = ns.markTip, ns.nav, ns.minimapPin
    if not (GameTooltip and Minimap and P and P._MakePin) then t:ok(true, "no minimap here"); return end
    local plan = route(2)
    with(N, "plan", plan, function()
        testPin = testPin or P._MakePin(nil)
        testPin.goal, testPin.yards, testPin.spot = plan[1].goal, 240, plan[1].point
        local ok, err = pcall(testPin:GetScript("OnEnter"), testPin)
        t:ok(ok, "OnEnter ran: " .. tostring(err))
        t:ok(GameTooltip:IsOwned(testPin), "the tooltip is the mark's")
        local texts = MK.TipTexts(GameTooltip)
        t:ok(has(texts, "Turn in: Test Quest 1"), "the step's text: " .. show(texts))
        t:ok(has(texts, "Step 1, 240 yd"), "its number and distance")
        t:ok(has(texts, "Step 2: Turn in: Test Quest 2"), "the other step at the spot")
        t:ok(not has(texts, "Flow: Turn in"), "not the old one-liner")
        GameTooltip:Hide()
        testPin:Hide()
        -- The game's tooltip for its pin on Flow's step: Flow's lines follow its "Map Pin".
        with(MK, "PinIs", function() return "step", plan[1].goal, plan[1].point end, function()
            MK._Forget(GameTooltip)
            GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
            GameTooltip:SetText(MK.PIN_WORDS)
            GameTooltip:Show()
            local got = MK.TipTexts(GameTooltip)
            t:ok(has(got, MK.PIN_WORDS), "the game's words stay first")
            t:ok(has(got, "Turn in: Test Quest 1"), "Flow's step follows them: " .. show(got))
            GameTooltip:Hide()
        end)
        with(MK, "PinIs", function() return "own", { map = 1, x = 0.5, y = 0.5, note = "Camp" } end, function()
            MK._Forget(GameTooltip)
            GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
            GameTooltip:SetText(MK.PIN_WORDS)
            GameTooltip:Show()
            t:ok(has(MK.TipTexts(GameTooltip), "Your waypoint: Camp"), "a pin you set says it's yours")
            GameTooltip:Hide()
        end)
        -- Someone else's tooltip is left alone.
        MK._Forget(GameTooltip)
        GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
        GameTooltip:SetText("Something else")
        GameTooltip:Show()
        t:eq(GameTooltip:NumLines(), 1, "a tooltip without the pin's words gets nothing")
        GameTooltip:Hide()
    end)
end)
