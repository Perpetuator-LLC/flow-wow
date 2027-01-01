-- Self-tests for Flow Buttons as the one place to set the buttons up (26.52.56): the one Heal job and how older
-- set-ups come over (Rotation/Buttons.lua), Flow's own set-up beside yours, one button's reset.
-- Same harness as Modules/Tests.lua. The set-ups here are made up in the test; what is saved is put back.

local _, ns = ...

local with = ns.tests.With

-- Button b's kinds of step, as a sorted line ("cure,emergency,heal").
local function kinds(map, b)
    local out = {}
    for k in pairs(ns.buttons.KindsOfMap(map, b)) do out[#out + 1] = k end
    table.sort(out)
    return table.concat(out, ",")
end
local function set(...)
    local jobs = {}
    for _, j in ipairs({ ... }) do jobs[j] = true end
    return { jobs = jobs }
end
-- What a button took with the two heal jobs, before 26.52.56 (its kinds and who its heals went on).
local OLD = { fight = { "attack", "utility" }, heal = { "heal", "emergency" }, healOthers = { "heal", "rez" }, cures = { "cure" },
    buffs = { "buff", "group" }, rest = { "food", "bandage" }, world = { "world" } }
local function oldKinds(btn)
    local has, out = {}, {}
    for j in pairs(btn.jobs) do for _, k in ipairs(OLD[j]) do has[k] = true end end
    for k in pairs(has) do out[#out + 1] = k end
    table.sort(out)
    return table.concat(out, ",")
end
local function oldMouse(btn) return (btn.jobs.healOthers and not btn.jobs.heal) and true or false end

ns:Register("test", "buttons: one Heal job: older set-ups take the same spells on the same buttons, their heals go where they went", function(t)
    local J = ns.buttons
    local cases = {
        ["four: fight, fight, both heals, the rest"] = { set("fight"), set("fight"), set("heal", "healOthers"), set("cures", "buffs", "rest", "world") },
        ["Flow's own four"] = { set("fight", "world"), set("fight"), set("heal", "cures", "rest"), set("buffs", "healOthers") },
        ["Flow's own three"] = { set("fight", "world"), set("heal", "cures", "rest"), set("buffs", "healOthers") },
        ["a healer's two"] = { set("fight", "world"), set("healOthers", "heal", "cures", "rest", "buffs") },
        ["a healer's three"] = { set("fight", "world"), set("healOthers", "heal"), set("buffs", "cures", "rest") },
    }
    for name, btns in pairs(cases) do
        local old = { v = 2, count = #btns, btn = btns, layout = "pairs" }
        local new = J.Upgrade(old)
        t:ok(new.v == J.V and new.count == #btns and new.layout == "pairs", name .. ": how many and where they go stay")
        for b = 1, #btns do
            t:eq(kinds(new, b), oldKinds(btns[b]), name .. ", button " .. b .. ": the same kinds of spell")
            t:eq(J.HoverOf(new, b), oldMouse(btns[b]), name .. ", button " .. b .. ": its heals go where they went")
            t:eq(new.btn[b].jobs.healOthers, nil, name .. ", button " .. b .. ": the old job is gone")
        end
        t:ok(J.Upgrade(new) == new, name .. ": brought over once")
        t:ok(btns[1].jobs.fight and old.v == 2, name .. ": the saved one it came from is left alone")
    end
    -- A healer's four: the button for the group and the one for you too keep apart (bringing back is the group one's).
    local four = J.Upgrade({ v = 2, count = 4, btn = { set("fight", "world"), set("healOthers"), set("healOthers", "heal"), set("buffs", "cures", "rest") } })
    t:ok(J.HoverOf(four, 2) and not J.HoverOf(four, 3), "a healer's four: button 2 on the mouse, button 3 on your target, else you")
    t:eq(kinds(four, 2), "heal,rez", "button 2 brings a friend back"); t:eq(kinds(four, 3), "emergency,heal", "button 3 has your potion")
    -- What you had chosen for a button yourself stays, whichever way.
    local mine = J.Upgrade({ v = 2, count = 3, hover = { [2] = true, [3] = false }, btn = { set("fight"), set("heal"), set("healOthers") } })
    t:ok(J.HoverOf(mine, 2) and not J.HoverOf(mine, 3), "your own choice for a button stays")
    -- One button does every job, its heals on a friendly target, else you, unless you chose the mouse.
    local one = J.Upgrade({ v = 2, count = 1, btn = { set("fight", "heal", "healOthers", "cures", "buffs", "rest", "world") } })
    t:ok(J.HasOf(one, 1, "heal") and not J.HoverOf(one, 1), "one button: Heal, on your target, else you")
    t:ok(J.KindsOfMap(one, 1).rez and J.KindsOfMap(one, 1).emergency, "with your potion and bringing a friend back")
    t:ok(J.HoverOf(J.Upgrade({ v = 2, count = 1, hover = { [1] = true }, btn = { set("fight") } }), 1), "with the mouse chosen: the mouse")
    -- The set-ups kept for the other numbers of buttons, and one kept from before 0.35.843.
    local kept = J.Upgrade({ v = 2, count = 1, btn = { set("fight") },
        byCount = { [3] = { btn = { set("fight"), set("heal"), set("healOthers") }, hover = {} }, [2] = { jobs = { fight = 1, healOthers = 2 } } } })
    local three, two = J.WithCountKept(kept, 3, "dps"), J.WithCountKept(kept, 2, "dps")
    t:ok(J.HasOf(three, 3, "heal") and J.HoverOf(three, 3) and not J.HoverOf(three, 2), "three, as you left it: brought over too")
    t:ok(J.HasOf(two, 2, "heal") and J.HoverOf(two, 2), "and two, from before 0.35.843")
end)

ns:Register("test", "buttons: Flow's own set-up beside yours for every count and role, and one button's reset", function(t)
    local J = ns.buttons
    for _, role in ipairs({ "dps", "heal" }) do
        for n = 1, J.MAX do
            local map = J.DefaultMap(n, role)
            for b = 1, n do
                t:ok(J.AsFlow(map, b, role), role .. ", " .. n .. ", button " .. b .. ": Flow's jobs")
                for _, j in ipairs(J.Jobs()) do
                    t:eq(J.Suggested(n, role, b, j.key), J.HasOf(map, b, j.key), role .. ", " .. n .. ", button " .. b .. ": Flow suggests " .. j.key)
                end
            end
        end
    end
    t:ok(J.Suggested(4, "heal", 2, "heal") and not J.Suggested(4, "dps", 2, "heal"), "a healer's second button heals, a fighter's fights")
    -- Yours, and one button put back.
    local mine = J.WithOnly(J.WithJobOn(J.WithJobOn(J.DefaultMap(4, "dps", "pairs"), 2, "heal", true, false), 3, "rest", false), 3, true)
    mine = J.WithHover(mine, 2, true, false)
    t:ok(not J.AsFlow(mine, 2, "dps") and not J.AsFlow(mine, 3, "dps") and J.AsFlow(mine, 4, "dps"), "changed: 2 and 3, not 4")
    local back = J.WithReset(mine, 3, "dps", false)
    t:ok(J.AsFlow(back, 3, "dps") and not J.OnlyOf(back, 3), "button 3's reset: Flow's jobs, Only these jobs off")
    t:ok(J.HasOf(back, 2, "heal") and J.HoverOf(back, 2), "button 2 stays yours")
    t:ok(back.layout == "pairs" and back.count == 4 and not J.HasOf(mine, 3, "rest"), "where they go and how many stay; the set-up it came from is left alone")
    t:ok(J.AsFlow(J.WithReset(mine, 2, "dps", false), 2, "dps"), "button 2's: its heal choice too")
    t:ok(J.HoverOf(J.WithReset(J.WithHover(mine, 4, false, false), 4, "dps", false), 4), "button 4's: its heals on the mouse again")
    -- With a job kept to one button, one that comes back leaves the button that had it.
    local moved = J.WithJobOn(J.DefaultMap(4, "dps"), 2, "rest", true, true)
    t:ok(J.HasOf(moved, 2, "rest") and not J.HasOf(moved, 3, "rest"), "one button only: Rest moved to button 2")
    local reset = J.WithReset(moved, 3, "dps", true)
    t:ok(J.HasOf(reset, 3, "rest") and not J.HasOf(reset, 2, "rest"), "button 3's reset takes it back")
end)

ns:Register("test", "buttons: who a Heal button's heals go on is that button's choice; one job on one button leaves the mouse ones", function(t)
    local J = ns.buttons
    local four = J.DefaultMap(4, "dps")
    t:ok(not J.HoverOf(J.WithJobOn(four, 2, "heal", true, false), 2), "Heal ticked: on a friendly target, else you")
    t:ok(J.HoverOf(J.WithJobOn(four, 2, "healOthers", true, false), 2), "by its old name, Heal your group: on whoever the mouse is over")
    local off = J.WithJobOn(four, 4, "heal", false)
    t:ok(not J.HasOf(off, 4, "heal") and not J.HoverOf(off, 4), "Heal off: the choice goes with it")
    t:ok(not J.HoverOf(J.WithJobOn(off, 4, "heal", true, false), 4), "ticked again: Flow's usual way")
    t:ok(J.HoverOf(J.WithJobOn(four, 4, "heal", true, false), 4), "ticked where it was already: the choice stays")
    -- The tick "A job is on one button only": one button heals you, any number the people you point at.
    local on2 = J.WithJobOn(four, 2, "heal", true, true)
    t:eq(table.concat(J.ButtonsOfMap(on2, "heal"), ","), "2,4", "Heal on button 2: taken off button 3, button 4's (the mouse) stays")
    local both = J.WithHover(on2, 4, false, true)
    t:eq(table.concat(J.ButtonsOfMap(both, "heal"), ","), "4", "button 4 set to heal you: the last one you chose has it")
    t:ok(select(2, J.Tidy(four, true)) == nil, "Flow's own set-up is tidy as it is")
    -- In words, and by the command.
    t:eq(J.JobWordsOf(four, 4), "Heal (mouse), Buffs", "button 4 in words")
    if InCombatLockdown() then return end
    local got
    with(ns, "Print", function() end, function()
        with(J, "Lines", function() return {} end, function()
            with(J, "SetJobOn", function(b, job, o) got = b .. ":" .. job .. ":" .. tostring(o) end, function()
                ns.commands.jobs("healOthers 4")
                t:eq(got, "4:healothers:true", "/flow jobs healOthers 4 still works, with its old meaning")
                ns.commands.jobs("heal 3 off")
                t:eq(got, "3:heal:false", "/flow jobs heal 3 off")
            end)
        end)
    end)
end)

-------------------------------------------------------------------------------
-- 26.52.57: Flow Buttons, a tab for each button
-------------------------------------------------------------------------------
-- The player's four of 24 December 2026, as saved now (button 3: heal yourself and your group, before 26.52.56).
local function playersMap()
    return ns.buttons.Upgrade({ v = 2, count = 4, layout = "row",
        btn = { set("fight"), set("fight"), set("heal", "healOthers"), set("cures", "buffs", "rest", "world") } })
end
-- Runs fn(f) with Flow Buttons open at a tab, on a set-up of the test's own; everything put back.
-- (Flow's own "write the settings the buttons read" stood in for: the real one shows, hides and keys your buttons.)
local function inWindow(t, map, at, fn)
    if InCombatLockdown() or not ns.db then t:ok(true, "(in a fight: skipped)") return end
    local J, V, BE, M = ns.buttons, ns.buttonsView, ns.buttonEdit, ns.menu
    local key = J.Shared() and "buttonsAll" or "buttons"
    local mine, was = ns.db[key], BE.active
    local ok, err
    with(ns.db, key, map, function()
        with(J, "Mirror", function() end, function()
            with(J, "Role", function() return "dps" end, function()
                with(J, "OneButton", function() return false end, function()
                    with(M, "Open", function(_, items) V.testItems = items return true end, function()
                        ok, err = pcall(function() fn(V:Open(at), V, J) end)
                    end)
                end)
            end)
        end)
    end)
    V.testItems, V.armedAt = nil, nil
    if was then V:Open("all") else BE.Leave() end
    t:ok(ns.db[key] == mine, "the player's own set-up is back")
    t:ok(ok, "ran: " .. tostring(err))
end
local function click(t, V, text, mb)
    local c
    for _, s in ipairs(V.Shown()) do if s.name == text then c = s.frame end end   -- (the last: a tab may have the same words)
    t:ok(c ~= nil, "there to click: " .. text)
    if not c then return end
    local ok, err = pcall(c:GetScript("OnClick"), c, mb or "LeftButton")
    t:ok(ok, "clicked: " .. text .. " " .. tostring(err or ""))
    return c
end
local function rowOf(V, b, job)
    for _, r in ipairs(V.JobRows(b)) do if r.job == job then return r end end
end

ns:Register("test", "settings: every setting of the buttons says which group of Flow Buttons it's in", function(t)
    local S, V, BS = ns.settings, ns.buttonsView, ns.buttonsStay
    local groups = { set = true, looks = true, show = true, keys = true }
    for _, j in ipairs(ns.buttons.Jobs()) do groups[j.key] = true end
    local shown = {}
    for g in pairs(groups) do for _, d in ipairs(S.PartChecks("buttons", g)) do shown[d] = (shown[d] or 0) + 1 end end
    local n = 0
    for _, d in ipairs(S.extraChecks) do
        if S.InWindow(d, "buttons") then
            n = n + 1
            local name = tostring(d.label)
            t:ok(d.part ~= nil and groups[d.part], name .. ": part = a job, \"set\", \"looks\", \"show\" or \"keys\" (" .. tostring(d.part) .. ")")
            if d.own then t:ok(type(d.own) == "string" and shown[d] == nil, name .. ": drawn by the window itself (" .. tostring(d.own) .. ")")
            else t:eq(shown[d], 1, name .. ": drawn once") end
            t:ok(d.part == "keys" or #(d.short or d.label) <= 46, name .. ": short enough for its row (short = \"...\")")
            t:ok(S.PlaceOf(d, "subject") ~= nil or S.Home(d) ~= nil, name .. ": still found from Flow Settings")
        end
    end
    t:ok(n >= 25, n .. " of them")
    t:eq(#BS.CHOICES, 3, "when a button shows: three choices")
    t:ok(#V.SetTicks("looks") > 5 and #V.SetTicks("set") >= 2, "how they look, and what the jobs go by")
end)

ns:Register("test", "buttons: Flow suggests is Flow's own set-up for as many buttons and your role", function(t)
    local J, V = ns.buttons, ns.buttonsView
    for _, role in ipairs({ "dps", "heal", "tank" }) do
        for count = 1, J.MAX do
            local flows, wrong = J.DefaultMap(count, role), nil
            for b = 1, count do
                for _, j in ipairs(J.Jobs()) do
                    if J.Suggested(count, role, b, j.key) ~= J.HasOf(flows, b, j.key) then wrong = b .. " " .. j.key end
                end
                t:ok(J.AsFlow(flows, b, role), string.format("%d button(s), %s: button %d is as Flow sets it up", count, role, b))
            end
            t:eq(wrong, nil, count .. " button(s), " .. role)
        end
    end
    t:eq(V.JobSays(true, true, {}, false, false), "Flow suggests", "ticked, and Flow's own")
    t:eq(V.JobSays(false, true, { 4 }, nil, false), "Flow suggests, on button 4", "Flow's own for it, but on another")
    t:eq(V.JobSays(true, false, { 1, 2, 4 }, false, false), "also on buttons 1, 2 and 4", "yours, and on others")
    t:eq(V.JobSays(true, false, {}, true, false), "on your mouse", "heals on the mouse, your choice")
    t:eq(V.JobSays(true, true, {}, true, true), "Flow suggests it on your mouse", "and Flow's own")
    t:eq(V.JobSays(false, false, {}, nil, false), "", "neither: nothing said")
end)

ns:Register("test", "click: Flow Buttons on the player's four: a tab each, Flow's own marked, one button reset, then all", function(t)
    inWindow(t, playersMap(), 3, function(f, V, J)
        t:eq(V.TabNow(), 3, "it opens at the button asked for")
        for b = 1, 4 do t:ok(f.tabs[b]:IsShown(), "a tab for button " .. b) end
        t:ok(rowOf(V, 3, "heal").item.checked and rowOf(V, 3, "heal").suggested, "button 3: Heal, as Flow suggests")
        local cures = rowOf(V, 3, "cures")
        t:ok(not cures.item.checked and cures.says == "Flow suggests, on button 4", "Cures: Flow suggests it here, and it's on button 4")
        t:ok(select(1, V.JobsLine(3)):find("Heal, Cures, Rest", 1, true) ~= nil, "changed, and what Flow's are: " .. V.JobsLine(3))
        t:ok(select(2, V.JobsLine(2)), "button 2 is as Flow sets it up")
        -- A tick.
        click(t, V, "Cures")
        t:ok(J.Has(3, "cures"), "ticking Cures puts it on button 3")
        click(t, V, "Cures")
        t:ok(not J.Has(3, "cures"), "and off again")
        -- This button only.
        click(t, V, "Reset to Flow's")
        t:ok(J.AsFlow(J.Map(), 3, "dps") and J.Has(3, "cures") and J.Has(3, "rest"), "reset: button 3 has Flow's jobs")
        t:ok(J.Has(4, "cures") and J.Has(4, "world") and not J.Has(1, "world"), "the others are as you had them")
        t:ok(select(2, V.JobsLine(3)), "and the tab says so")
        -- All of them, asked once more.
        click(t, V, "All buttons")
        t:eq(V.TabNow(), "all", "the last tab: all of them")
        click(t, V, "Reset every button to Flow's")
        t:ok(J.Has(4, "cures"), "the first click changes nothing")
        click(t, V, "Sure? Click again")
        for b = 1, 4 do t:ok(J.AsFlow(J.Map(), b, "dps"), "the second: button " .. b .. " is as Flow sets it up") end
        -- A button's own line leads to its tab.
        click(t, V, J.Title(2))
        t:eq(V.TabNow(), 2, "a button's name there opens its tab")
    end)
end)

ns:Register("test", "click: a job's options open under it, say whom they're for, and who a Heal button's heals go on", function(t)
    inWindow(t, playersMap(), 3, function(_, V, J)
        t:ok(V.Find("Options") ~= nil and V.Find("On whoever your mouse is over") == nil, "closed at first")
        t:ok(not rowOf(V, 3, "fight").options, "a job that isn't ticked has none to open")
        click(t, V, "Options")
        t:eq(V.optionsOf, "heal", "the ticked job's, opened")
        local groups = V.Options("heal", 3)
        t:eq(groups[1].note, "This button's heals go", "first this button's own choice")
        t:eq(groups[2].note, "For every button with Heal", "then what holds for every button with Heal")
        t:ok(V.Find("On a friendly target, else you"):GetChecked(), "on a friendly target, else you: as it came over")
        click(t, V, "On whoever your mouse is over")
        t:ok(J.Hover(3) and V.Find("On whoever your mouse is over"):GetChecked(), "whoever the mouse is over: this button's heals")
        t:ok(not select(2, V.JobsLine(3)), "it's a change from Flow's")
        click(t, V, "On a friendly target, else you")
        t:ok(not J.Hover(3), "and back")
        -- One of the settings for every Heal button, by its short words.
        local def
        for _, d in ipairs(ns.settings.PartChecks("buttons", "heal")) do def = def or d end
        local was = def.get()
        click(t, V, def.short or def.label)
        t:eq(def.get() and true or false, not was, (def.short or def.label) .. ": a click turns it over")
        def.set(was)
        V:Fill()
        click(t, V, "Hide options")
        t:eq(V.optionsOf, nil, "closed")
        -- The groups each job has.
        for _, job in ipairs({ "fight", "heal", "buffs", "rest" }) do t:ok(#V.Options(job, 4) > 0, job .. " has options") end
    end)
end)

ns:Register("test", "click: Rest's options: the order after a fight and the bandage, picked from a list", function(t)
    local d = ns.db and ns.db.buffButton
    inWindow(t, playersMap(), 4, function(_, V)
        V.SetOptions("rest")
        local picks = 0
        for _, it in ipairs(V.Options("rest", 4)[1].items) do
            if it.value ~= nil then
                picks = picks + 1
                V.testItems = nil
                click(t, V, it.text .. ": " .. it.value)
                t:ok(type(V.testItems) == "table" and #V.testItems >= 2, it.text .. ": its list opens")
            end
        end
        t:eq(picks, 2, "the order and the bandage")
    end)
    t:ok(d == nil or ns.db.buffButton == d, "your settings are the same table")
end)

ns:Register("test", "click: when a button shows is one choice, and what you had carries over", function(t)
    local BS = ns.buttonsStay
    t:ok(BS.QuietOf(nil, nil) and not BS.QuietOf(nil, false), "the old tick for all of them holds until a button has its own")
    t:ok(BS.QuietOf(true, false) and not BS.QuietOf(false, true), "a button's own choice wins")
    if InCombatLockdown() or not ns.db then return end
    local keepAll, keepE, keepB = ns.db.buttonsQuiet, ns.db.extraButtons, ns.db.buffButton
    local ok, err = pcall(function()
        ns.db.extraButtons, ns.db.buffButton = {}, {}
        ns.db.buttonsQuiet = nil
        t:eq(BS.Show(3), "hide", "nothing chosen: it hides with nothing to do")
        ns.db.buttonsQuiet = false
        t:ok(BS.Show(3) == "due" and BS.Show(2) == "due", "\"goes away after half a minute\" unticked before: it stays while something is due")
        ns.db.buffButton.fillKey = true
        t:eq(BS.Show(2), "always", "\"Button 2 always shows its key\" ticked before: it always shows")
        inWindow(t, playersMap(), 3, function(_, V)
            for _, c in ipairs(BS.CHOICES) do
                click(t, V, c.text)
                t:eq(BS.Show(3), c.key, "button 3: " .. c.text)
                t:ok(V.Find(c.text):GetChecked(), "and it's the one marked")
            end
            t:eq(BS.Show(4), "due", "button 4 keeps what it had")
            V.SetTab(1)
            t:eq(V.Find(BS.CHOICES[1].text), nil, "button 1 is the Flow key: no such choice")
        end)
    end)
    ns.db.buttonsQuiet, ns.db.extraButtons, ns.db.buffButton = keepAll, keepE, keepB
    if ns.buttons.Mirror and not InCombatLockdown() then pcall(ns.buttons.Mirror) end
    t:ok(ok, "ran: " .. tostring(err))
end)

ns:Register("test", "click: a press on a button's tab opens its spells; a button reset leaves the spells you chose", function(t)
    if not ns.db then return end
    local P = ns.buttonPins
    local saved = ns.db.buttonPins
    ns.db.buttonPins = {}
    inWindow(t, playersMap(), 3, function(f, V, J)
        local now = ns.situations.Now()
        local cell = f.cells.shift
        t:ok(cell:IsShown() and cell.b == 3, "button 3's Shift")
        pcall(cell:GetScript("OnClick"), cell, "LeftButton")
        t:ok(V.testItems and V.testItems[1].title and V.testItems[1].text:find("Shift", 1, true) ~= nil, "a click: the spells for it")
        P.Set(3, "shift", { spell = "Flow Test Spell" }, now)
        click(t, V, "Reset to Flow's")
        t:ok(P.Of(3, "shift", now) ~= nil and J.AsFlow(J.Map(), 3, "dps"), "the jobs are Flow's, the spell you chose stays (its own reset is beside it)")
    end)
    ns.db.buttonPins = saved
    if ns.buttonPlan then ns.buttonPlan.Invalidate() end
end)

ns:Register("test", "buttons: every tab with any job's options open fits the smallest screen, and one button too", function(t)
    local V, P = ns.buttonsView, ns.editPanes
    t:eq(P.TopFor(900, 700, 1200), 900, "room below: the window's top stays where it was")
    t:eq(P.TopFor(500, 700, 1200), 700, "too low for its new height: moved up just enough")
    t:eq(P.TopFor(500, 1300, 1200), 1200, "never past the top of the screen")
    t:ok(P.PAGE_Y + V.MAX_H <= 768, "the window with the highest page fits the lowest screen")
    for _, map in ipairs({ playersMap(), ns.buttons.DefaultMap(1, "dps") }) do
        inWindow(t, map, "all", function(f)
            t:ok(f:GetHeight() <= V.MAX_H, string.format("%d button(s), All buttons: %d high", map.count, f:GetHeight()))
            for b = 1, map.count do
                V.SetTab(b)
                for _, r in ipairs(V.JobRows(b)) do
                    V.SetOptions(r.options and r.job or nil)
                    t:ok(f:GetHeight() <= V.MAX_H, string.format("%d button(s), button %d, %s open: %d high", map.count, b, r.job, f:GetHeight()))
                end
            end
        end)
    end
end)

ns:Register("test", "click: in Flow Edit Mode a click on a button opens its tab", function(t)
    inWindow(t, playersMap(), "all", function(f, V)
        local dummy = CreateFrame("Frame", nil, UIParent)
        dummy:SetSize(30, 30); dummy:SetPoint("CENTER")
        local h = ns:MoveHandle(dummy, { name = "a test button", save = {}, edit = true, pane = "buttons", paneAt = 3 })
        pcall(h:GetScript("OnMouseDown"), h, "LeftButton")
        pcall(h:GetScript("OnMouseUp"), h, "LeftButton")
        t:eq(V.TabNow(), 3, "a click on button 3 (a stand-in: a real one would move it): its tab")
        t:ok(f.cells.shift:IsShown() and f.cells.shift.b == 3, "drawn")
        ns.editPanes.Select("cooldowns")
        ns.editPanes.Select("buttons", 2)
        t:eq(V.TabNow(), 2, "from another pane too")
        ns.DropMoveHandle(h); dummy:Hide()
    end)
end)
