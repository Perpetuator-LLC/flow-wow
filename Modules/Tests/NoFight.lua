-- Self-tests for spells kept off a fight's presses (Modules/Rotation/NoFight.lua, 0.35.880): the pull
-- record had Prowl on a Fight button's press at every Cat Form pull. Same harness as Modules/Tests.lua
-- (ns:Register("test", ...)); anything they touch is put back. No game function is stood in for (CLAUDE.md:
-- it would taint the Flow key): only Flow's own (E.Knows, E.Definition, BP.DropsNow).

local _, ns = ...

ns:Register("test", "buttons: a spell the game won't cast in a fight: known built in, and learned from the game's words", function(t)
    local NF = ns.noFight
    t:ok(NF.No("Prowl", {}) and NF.No("Stealth", {}), "Prowl and Stealth: never in a fight")
    t:ok(not NF.No("Claw", {}), "Claw: in a fight as ever")
    t:ok(NF.No("Shadowmeld", { Shadowmeld = 1 }), "one the game refused: kept off too")
    t:ok(not NF.No(nil, {}), "no spell: no")
    -- The game's words, its own strings.
    t:ok(NF.IsCombatError("You are in combat", { "You are in combat" }), "\"You are in combat\": the game's no")
    t:ok(not NF.IsCombatError("Not enough energy", { "You are in combat" }), "another error: not")
    -- The failed cast and the words, either first, in the same moment.
    local st = {}
    t:eq(NF.Pair(st, "spell", "Shadowmeld", 10), nil, "a failed cast alone: nothing yet")
    t:eq(NF.Pair(st, "error", true, 10.1), "Shadowmeld", "with the game's words a moment later: that spell")
    st = {}
    t:eq(NF.Pair(st, "error", true, 20), nil, "the words alone: nothing yet")
    t:eq(NF.Pair(st, "spell", "Feign Death", 20.2), "Feign Death", "words first, then the failed cast: that spell")
    st = {}
    NF.Pair(st, "spell", "Rake", 30)
    t:eq(NF.Pair(st, "error", true, 30 + NF.PAIR_SECS + 1), nil, "words long after a failed cast: not that spell")
    -- Kept once, never the built-in ones.
    local store = {}
    t:ok(NF.Learn(store, "Shadowmeld", 5), "a new one is kept")
    t:ok(not NF.Learn(store, "Shadowmeld", 6), "only once")
    t:ok(not NF.Learn(store, "Prowl", 6), "a built-in one isn't stored")
    t:ok(type(NF.Lines()[1]) == "string", "the snapshot's line")
end)

ns:Register("test", "buttons: Prowl is never on a press in a fight; out of one it's offered as before", function(t)
    local BP, E = ns.buttonPlan, ns.rotation
    -- A druid in Cat Form while prowling (Classes/Druid/Rotation.lua: Prowl first on Ctrl + Shift, to leave it).
    local def = {
        pullLock = function() return "Claw" end,
        fightKeys = function() return { ctrl = { "Ferocious Bite", "Rip", "Rake" }, shift = { "Rake", "Rip" },
            alt = { "Faerie Fire" }, more = { "Prowl", "Rip", "Cower" } } end,
    }
    local known = { Claw = true, Rake = true, Rip = true, ["Ferocious Bite"] = true, ["Faerie Fire"] = true, Cower = true, Prowl = true }
    local oldKnows, oldDef, oldDrops = E.Knows, E.Definition, BP.DropsNow
    -- (0.35.987) The fight order (0.35.983) reads the character playing: off here, so the druid above is the list.
    local FO = ns.fightOrder
    local oldOn = FO and FO.On
    local inFight, outFight, fightCands, calmCands
    local ok, err = pcall(function()
        E.Knows = function(_, spell) return known[spell] == true end
        E.Definition = function() return def end
        BP.DropsNow = function() return nil end
        if FO then FO.On = function() return false end end
        local slots = { "ctrl", "shift", "alt", "more" }
        inFight = BP.ClassPresses(def, slots, true)
        outFight = BP.ClassPresses(def, slots, false)
        fightCands = BP.Candidates(true)
        calmCands = BP.Candidates(false)
    end)
    E.Knows, E.Definition, BP.DropsNow = oldKnows, oldDef, oldDrops
    if FO then FO.On = oldOn end
    if BP.Invalidate then BP.Invalidate() end
    t:ok(ok, "ran: " .. tostring(err))
    t:eq(inFight and inFight.more and inFight.more.spell, "Rip", "button 1's Ctrl + Shift in a fight: the next of its list, not Prowl")
    t:eq(outFight and outFight.more and outFight.more.spell, "Prowl", "out of a fight: Prowl, to leave stealth (0.35.648)")
    local function has(cands, spell)
        for _, c in ipairs(cands or {}) do if c.step and c.step.spell == spell then return true end end
        return false
    end
    t:ok(not has(fightCands, "Prowl"), "the fight's candidates: no Prowl for any button")
    t:ok(has(fightCands, "Rake"), "the fight's other attacks are there")
    t:ok(has(calmCands, "Prowl"), "out of a fight: Prowl is a candidate as before")
end)
