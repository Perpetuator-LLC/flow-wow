-- Self-tests for 0.35.956: rest worked out with no rotation in use, every buff of yours that's off due on
-- its button's key one after another, the same for a buff someone in your group lacks, and what the
-- diagnostics say was read. Same harness as Modules/Tests.lua; anything they touch is put back.
--   "food was offered but no button on screen showed it" x56 (a level 1 warlock)  -> E:ChooseBare
--   "it doesn't switch to thorns ... it should show thorns when it is off"         -> BB.DueBuffs, BP.Allocate "soft"
--   "buff my party members when any one of them ... are missing my buff"           -> the same key rule for
--                                                                                     E.GroupBuff's step

local _, ns = ...

-- Stand in for one of Flow's own functions for the length of fn (never a game global).
local with = ns.tests.With

ns:Register("test", "rest: with no rotation in use the engine still works out healing up, out of a fight only", function(t)
    local E = ns.rotation
    t:ok(type(E.NO_ROTATION) == "table" and next(E.NO_ROTATION) == nil, "the empty rotation has nothing in it")
    local ctxWas, runsWas = E.lastCtx, E.bareRuns
    local asked
    local food = { item = "item:1707", kind = "heal", food = true }
    with(E, "Context", function() return { inCombat = false, fightType = "solo" } end, function()
        with(E, "HealStep", function(_, ctx, def) asked = { ctx = ctx, def = def }; return food end, function()
            t:eq(E:ChooseBare(), food, "out of a fight: what heals you up is the answer")
        end)
    end)
    t:ok(asked and asked.def == E.NO_ROTATION, "asked with the empty rotation, so no class's spells are needed")
    asked = nil
    with(E, "Context", function() return { inCombat = true, fightType = "solo" } end, function()
        with(E, "HealStep", function() asked = true; return food end, function()
            t:eq(E:ChooseBare(), nil, "in a fight: nothing (no rotation, nothing to press)")
        end)
    end)
    t:ok(not asked, "and healing up isn't even asked")
    with(E, "Context", function() error("no reading") end, function()
        t:eq(E:ChooseBare(), nil, "a reading that fails gives nothing, no error")
    end)
    E.lastCtx, E.bareRuns = ctxWas, runsWas
end)

ns:Register("test", "rest: the check says whether the plan was ever given the food it found", function(t)
    local R = ns.restWhy
    local a = R.Where({ rest = { 4 }, told = true })
    local b = R.Where({ rest = { 4 }, told = false })
    t:ok(type(a) == "string" and a:find("placed it nowhere", 1, true) ~= nil, "given and not placed: " .. tostring(a))
    t:ok(type(b) == "string" and b:find("never given it", 1, true) ~= nil, "never given: " .. tostring(b))
    -- (26.52.84) And the problems list says which, so two kinds of it are two lines.
    local gone = R.FaultWords({ b = 3, slot = "key", shown = false }, "it was hidden: nothing due")
    t:ok(gone:find("button 3's key", 1, true) ~= nil and gone:find("nothing due", 1, true) ~= nil, "its button gone: " .. gone)
    t:ok(R.FaultWords({ rest = { 4 }, told = false }) ~= gone, "never given to the plan: another line")
    with(ns.extraButtons, "up", { [3] = { shown = false, why = "gone quiet: Eat: Brie on its key, shown 30 s" }, [4] = { shown = true, why = "x" } }, function()
        t:eq(R.HiddenWhy(3), "it was hidden: gone quiet", "why it's hidden, its kind only")
        t:eq(R.HiddenWhy(4), nil, "one on screen has none")
        t:eq(R.HiddenWhy(nil), nil, "no button: none")
    end)
end)

ns:Register("test", "buffs: every buff of yours that's off is due, in your rotation's order", function(t)
    local BB, E = ns.buffButton, ns.rotation
    local off = { ["Mark of the Wild"] = true, ["Thorns"] = true, ["Omen of Clarity"] = false }
    local def = { priority = {
        { spell = "Wrath", kind = "attack" },
        { spell = "Mark of the Wild", kind = "buff", when = function() return off["Mark of the Wild"] end },
        { spell = "Thorns", kind = "buff", reason = "Thorns missing", when = function() return off["Thorns"] end },
        { spell = "Omen of Clarity", kind = "buff", when = function() return off["Omen of Clarity"] end },
        { spell = "Thorns", kind = "buff", when = function() return true end },
        { spell = "Unlearned Ward", kind = "buff" },
    } }
    local ctx = { fightType = "solo" }
    local list
    with(E, "Knows", function(_, spell) return spell ~= "Unlearned Ward" end, function()
        with(E, "Ready", function() return true end, function()
            with(BB, "OnAction", function() return false end, function()
                list = BB.DueBuffs(def, ctx)
                t:eq(#list, 2, "both that are off, each once; not the attack, the one that's on, or one you don't know")
                t:eq(list[1] and list[1].spell, "Mark of the Wild", "the rotation's first buff first")
                t:eq(list[2] and list[2].spell, "Thorns", "then Thorns: it was never handed on while the first was off")
                t:eq(list[2] and list[2].reason, "Thorns missing", "with its own words")
                off["Mark of the Wild"] = false
                local after = BB.DueBuffs(def, ctx)
                t:eq(#after, 1, "the first cast: one left")
                t:eq(after[1] and after[1].spell, "Thorns", "Thorns is next")
                t:eq(BB._pickBuff(def, ctx).spell, "Thorns", "and the self button's own pick agrees")
            end)
        end)
    end)
    local more = BB.MoreBuffs(list, list[1])
    t:ok(#more == 1 and more[1].spell == "Thorns", "after the one the button shows: the rest")
    t:eq(#BB.MoreBuffs(list, { spell = "Mark of the Wild", unit = "target" }), 2, "the button shows a buff for a friend you target: all of yours are still to come")
    t:eq(#BB.MoreBuffs(nil, nil), 0, "nothing in, nothing out")
end)

ns:Register("test", "buffs: a buff that's off takes its button's key, the next one after it, and a cure that's due keeps it", function(t)
    local BP = ns.buttonPlan
    local motw = { step = { spell = "Mark of the Wild", kind = "buff" }, kind = "buff", score = 75 }
    local thorns = { step = { spell = "Thorns", kind = "buff" }, kind = "buff", score = 74.9 }
    local function cands(m, th, curse)
        local out = {
            { step = { spell = "Remove Curse", kind = "dispel" }, kind = "cure", score = 59, due = curse or nil },
            { step = { spell = "Abolish Poison", kind = "dispel" }, kind = "cure", score = 58 },
            { step = { spell = "Tranquility", kind = "other", standby = true }, kind = "buff", score = 20, filler = true },
        }
        local function put(c, state)
            if state == "due" then out[#out + 1] = { step = c.step, kind = c.kind, score = c.score, due = true, now = "soft" }
            elseif state == "on" then out[#out + 1] = { step = { spell = c.step.spell, kind = "other", standby = true }, kind = "buff", score = 19 } end
        end
        put(motw, m); put(thorns, th)
        return out
    end
    local function buttons()
        return {
            { b = 1, kinds = { attack = true }, fights = true, keyHeld = true },
            { b = 4, kinds = { cure = true, buff = true, group = true } },
        }
    end
    local function where(plan, spell)
        for _, slot in ipairs(BP.SLOTS) do
            local s = plan[4][slot]
            if s and s.spell == spell then return slot end
        end
    end
    t:eq(BP.KEY_WHEN_DUE.buff and BP.KEY_WHEN_DUE.groupbuff and BP.KEY_WHEN_DUE.friend, true, "your buffs, your group's and a targeted friend's go by this rule")
    t:ok(not BP.PASSING.buff, "and a buff still has a press of its own for when it's on")
    -- Everything on: each spell learns its press.
    local homes = {}
    local plan = BP.Allocate(cands("on", "on"), buttons(), {}, homes)
    t:eq(plan[4].key.spell, "Remove Curse", "all buffs on: the key is the button's first spell")
    local motwHome = where(plan, "Mark of the Wild")
    t:ok(motwHome ~= nil and motwHome ~= "key", "Mark of the Wild has a press of its own: " .. tostring(motwHome))
    -- Both off: the first on the key, the second on a press too, both there to see.
    local why
    plan, why = BP.Allocate(cands("due", "due"), buttons(), {}, homes)
    t:eq(plan[4].key.spell, "Mark of the Wild", "both off: the first is on the key (it was a small icon on Ctrl)")
    t:eq(why[4].key, "now", "taken for as long as it's wanted")
    t:ok(where(plan, "Thorns") ~= nil, "Thorns has a press as well")
    t:ok(where(plan, "Remove Curse") ~= nil, "the key's own spell waits on another press")
    -- The first is cast: the second takes the key.
    plan = BP.Allocate(cands("on", "due"), buttons(), {}, homes)
    t:eq(plan[4].key.spell, "Thorns", "Mark of the Wild cast: Thorns on the key (\"it should show thorns when it is off\")")
    t:eq(where(plan, "Mark of the Wild"), motwHome, "and Mark of the Wild is back on its own press")
    -- Both cast: as it was.
    plan = BP.Allocate(cands("on", "on"), buttons(), {}, homes)
    t:eq(plan[4].key.spell, "Remove Curse", "both cast: the key's own spell is back")
    t:eq(homes["spell:Mark of the Wild"] and homes["spell:Mark of the Wild"].slot, motwHome, "the key never became a buff's own press")
    -- A curse on you: its cure keeps the key, the buff shows on another press.
    plan = BP.Allocate(cands("due", "on", true), buttons(), {}, homes)
    t:eq(plan[4].key.spell, "Remove Curse", "a curse on you: the cure keeps its key")
    t:ok(where(plan, "Mark of the Wild") ~= nil, "and the buff is still on a press")
    -- One your group lacks: the same rule, on that person.
    local c = cands("on", "on")
    c[#c + 1] = { step = { spell = "Mark of the Wild", kind = "buff", unit = "party2", target = "Tessa" }, kind = "group", score = 76, due = true, now = "soft" }
    plan = BP.Allocate(c, buttons(), {}, homes)
    t:ok(plan[4].key.spell == "Mark of the Wild" and plan[4].key.unit == "party2", "someone in your group lacks it: on the key, cast on them")
    -- One that would take you out of your form takes the key only while it may be cast (26.53.4: BuffCycle.lua's rule).
    c = cands("on", nil)
    c[#c + 1] = { step = { spell = "Thorns", kind = "buff" }, kind = "buff", score = 75, due = true, now = "soft", drops = true }
    plan = BP.Allocate(c, buttons(), {}, homes)
    t:ok(plan[4].key.spell ~= "Thorns", "a buff that drops your form and must wait doesn't take the key")
    c[#c].through = true
    plan = BP.Allocate(c, buttons(), {}, homes)
    t:eq(plan[4].key.spell, "Thorns", "Cat Form, nobody near: Thorns is on the key (\"hey, you need thorns\")")
end)

ns:Register("test", "buffs: someone with a stronger one is covered, and what was read is counted", function(t)
    local E = ns.rotation
    local rule = { spell = "Mark of the Wild", aura = { "Mark of the Wild", "Gift of the Wild" }, minutes = 30, rebuff = 60 }
    local u = { unit = "party1", name = "Flowtest Tessa", guid = "Flowtest-guid-1" }
    local now = 1000
    local function read(has, left)
        return function(_, names)
            for n in pairs(names) do if n == has then return true, left end end
            return false, 0
        end
    end
    t:eq(E.GroupCovered(u, rule, now, read("Gift of the Wild", 900)), true, "the group version on them: covered")
    t:eq(E.GroupCovered(u, rule, now, read("Mark of the Wild", 900)), true, "yours on them, any rank (the same name): covered")
    t:eq(E.GroupCovered(u, rule, now, read("Mark of the Wild", 20)), false, "running out: due again")
    t:eq(E.GroupCovered(u, rule, now, read(nil, 0)), false, "nothing on them: missing")
    -- Hidden: by what you cast on them.
    local hidden = function() return nil end
    local mem = E.buffMemory[u.guid]
    E.buffMemory[u.guid] = nil
    t:eq(E.GroupCovered(u, rule, now, hidden), false, "the game won't say and you haven't cast it: missing")
    E.buffMemory[u.guid] = { ["Mark of the Wild"] = now - 120 }
    t:eq(E.GroupCovered(u, rule, now, hidden), true, "the game won't say, you cast it two minutes ago: covered")
    E.buffMemory[u.guid] = mem
    -- "A more powerful spell is already active", remembered.
    local was = E.bounced[u.guid]
    E.bounced[u.guid] = { ["Mark of the Wild"] = now - 10 }
    t:eq(E.GroupCovered(u, rule, now, read(nil, 0)), true, "the game refused yours for a stronger one: covered for a while")
    E.bounced[u.guid] = was
    -- The counts (only the game's own reading is counted, never a test's).
    local r0, h0 = E.groupRead.read, E.groupRead.hidden
    E.GroupCovered(u, rule, now, hidden)
    t:ok(E.groupRead.read == r0 and E.groupRead.hidden == h0, "a reading handed in isn't counted")
    local text = E.GroupReadText({ read = 12, hidden = 3 }, 1)
    t:ok(text:find("12 time", 1, true) and text:find("hidden 3", 1, true) and text:find("1 person", 1, true), "the line says each: " .. text)
    t:ok(type(E.GroupReadLine()) == "string", "and the live line is there")
end)

ns:Register("test", "buffs: the diagnostics say for each buff whether it's on, off, due or why not", function(t)
    local BB = ns.buffButton
    local a = BB.BuffRowText({ spell = "Thorns", known = true, on = false, wanted = true, ready = true })
    t:ok(a:find("OFF", 1, true) and a:find("due", 1, true), "off and due: " .. a)
    local b = BB.BuffRowText({ spell = "Thorns", known = true, on = true, left = 412.7, wanted = false, ready = true })
    t:ok(b:find("412 s", 1, true) and b:find("not wanted", 1, true), "on: " .. b)
    local c = BB.BuffRowText({ spell = "Thorns", known = true, on = false, wanted = true, ready = false })
    t:ok(c:find("can't be cast", 1, true) ~= nil, "off but not castable: " .. c)
    local d = BB.BuffRowText({ spell = "Thorns", known = false })
    t:ok(d:find("don't know", 1, true) ~= nil, "not known: " .. d)
    local e = BB.BuffRowText({ spell = "Thorns", known = true, on = nil, wanted = true, ready = true })
    t:ok(e:find("won't say", 1, true) ~= nil, "the game hides it: " .. e)
    local ok, lines = pcall(BB.BuffLines)
    t:ok(ok and type(lines) == "table" and #lines >= 2, "the section is written for whoever is playing: " .. tostring(ok and #lines or lines))
end)
