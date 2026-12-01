-- Self-tests for Flow's buttons and their jobs (Modules/Rotation/Buttons.lua, 0.35.551).
-- Same harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back.

local _, ns = ...

local function with(tbl, key, value, fn)
    local old = tbl[key]
    tbl[key] = value
    local ok, err = pcall(fn)
    tbl[key] = old
    if not ok then error(err, 0) end
end

-- "if there is 1 it gets everything, 2 the user can split and pick which get which"
ns:Register("test", "buttons: the jobs, and the map from the settings the buttons had", function(t)
    local J = ns.buttons
    local keys = {}
    for _, j in ipairs(J.Jobs()) do keys[#keys + 1] = j.key end
    t:eq(table.concat(keys, ","), "fight,heal,cure,recover,buffs,fishing,gather,group,healOthers", "the jobs, in Flow's order")
    -- Today's two buttons (the player's own settings): nothing moves.
    local m = J.FromFlags({ enabled = true }, {}, {})
    t:eq(m.count, 2, "the self button on: two buttons")
    t:ok(m.jobs.fight == 1 and m.jobs.gather == 1 and m.jobs.group == 1, "the target button keeps fighting, gathering, buffing the group")
    t:ok(m.jobs.heal == 2 and m.jobs.cure == 2 and m.jobs.recover == 2 and m.jobs.buffs == 2 and m.jobs.fishing == 2,
        "the self button: heals, cures, eating and drinking, your buffs, fishing")
    t:eq(m.jobs.healOthers, 0, "healing the group: nobody yet")
    -- One button: it gets everything.
    m = J.FromFlags({}, {}, {})
    t:eq(m.count, 1, "no self button: one")
    local all = true
    for k, b in pairs(m.jobs) do if k ~= "healOthers" and b ~= 1 then all = false end end
    t:ok(all, "one button does every job")
    -- Each old switch.
    t:eq(J.FromFlags({ enabled = true, care = false }).jobs.heal, 1, "heals and potions kept on the target button")
    local k = J.FromFlags({ enabled = true, keepOnMain = true }).jobs
    t:ok(k.heal == 2 and k.recover == 1 and k.cure == 1, "\"Flow's key keeps its heal\": healing up and cures stay on the target button")
    t:eq(J.FromFlags({ enabled = true }, { fishOnSelf = false }).jobs.fishing, 1, "fishing on the target button")
    t:eq(J.FromFlags({ enabled = true }, {}, { groupBuffs = false }).jobs.group, 0, "group buffs off: nobody")
    -- And back: the settings from the map are the ones it came from.
    local f = J.FlagsOf(J.FromFlags({ enabled = true, care = false }, { fishOnSelf = false }, { groupBuffs = false }))
    t:ok(f.enabled == true and f.care == false and f.fishOnSelf == false and f.groupBuffs == false, "the map gives back the same settings")
end)

ns:Register("test", "buttons: changing how many, moving a job, presets; a job on one button only", function(t)
    local J = ns.buttons
    local two = J.FromFlags({ enabled = true }, {}, {})
    local one = J.WithCount(two, 1)
    t:eq(one.count, 1, "down to one")
    t:ok(one.jobs.heal == 1 and one.jobs.buffs == 1 and one.jobs.group == 1, "the self button's jobs go to the target button")
    t:eq(one.jobs.healOthers, 0, "a job nobody did stays off")
    local back = J.WithCount(one, 2)
    t:ok(back.jobs.heal == 2 and back.jobs.buffs == 2 and back.jobs.fishing == 2 and back.jobs.fight == 1,
        "back to two: the self button takes the jobs about you again")
    t:eq(J.WithCount(two, 9).count, J.MAX, "no more buttons than Flow has")
    local moved = J.WithJob(two, "buffs", 1)
    t:ok(moved.jobs.buffs == 1 and two.jobs.buffs == 2, "a job moved (the map it came from is left alone)")
    t:eq(J.WithJob(one, "buffs", 2).jobs.buffs, 1, "to a button you don't have: the target button")
    local p = J.WithPreset(two, 2, "buff")
    t:ok(p.jobs.buffs == 2 and p.jobs.group == 2 and p.jobs.fight == 1, "the self button as a Buff button: your buffs and the group's")
    local ev = J.WithPreset(two, 1, "everything")
    local onOne = true
    for key, b in pairs(ev.jobs) do if b ~= 0 and b ~= 1 then onOne = false end if key == "healOthers" and b ~= 0 then onOne = false end end
    t:ok(onOne, "Everything on the target button: every job that's on")
    -- A job is a number, so it can only be on one button.
    for key, b in pairs(p.jobs) do t:ok(type(b) == "number", key .. ": one button") end
end)

ns:Register("test", "buttons: per character, or the same on every character; the old switches change the map", function(t)
    local J = ns.buttons
    with(ns.db, "buttons", { count = 2, jobs = J.FromFlags({ enabled = true }).jobs }, function()
        with(ns.db, "buttonsAll", nil, function()
            with(ns.db, "buttonsShare", nil, function()
                with(ns.db, "buffButton", { enabled = true }, function()
                    with(ns.db, "actions", {}, function()
                        with(ns.db, "rotation", ns.db.rotation, function()
                            local wasGroup = ns.db.rotation.groupBuffs
                            t:eq(J.Count(), 2, "this character's map")
                            J.SetShared(true)
                            t:ok(J.Shared() and ns.db.buttonsAll and ns.db.buttonsAll.count == 2, "shared: this character's map is everyone's")
                            J.SetShared(false)
                            t:ok(not J.Shared(), "back to this character's")
                            -- An old switch: fishing on the target button.
                            J.Noted("fishOnSelf", false)
                            t:eq(J.Where("fishing"), 1, "\"Fishing on the self button\" off: the fishing job on the target button")
                            -- The map writes what the buttons read.
                            J.Save(J.WithJob(J.Map(), "group", 0))
                            t:eq(ns.db.rotation.groupBuffs, false, "group job off: \"Target button buffs your group\" off")
                            J.Save(J.WithJob(J.Map(), "group", 1))
                            t:eq(ns.db.rotation.groupBuffs, true, "and on again")
                            ns.db.rotation.groupBuffs = wasGroup
                        end)
                    end)
                end)
            end)
        end)
    end)
    local said = {}
    with(ns, "Print", function(_, s) said[#said + 1] = tostring(s) end, function() ns.commands.jobs("") end)
    t:ok(said[1] and said[1]:find("Flow buttons:", 1, true) ~= nil, "/flow jobs says what each button does")
    t:ok(ns.buffButton and ns.buffButton.JobHere ~= nil, "the self button asks the job map")
end)
