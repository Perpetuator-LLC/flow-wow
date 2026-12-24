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
