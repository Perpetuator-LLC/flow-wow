-- Self-tests for 0.35.990: the situations a Flow button can be in and the one rule for a press
-- (Modules/Rotation/Situations.lua, docs/BUTTONS.md). Same harness as Modules/Tests.lua. Pure: tables
-- handed in, never the character playing.
--   "understand those cases, document them and make them clean"          -> S.FormsOf, S.KeysOf, S.Name
--   "deterministic based on the conditions; reduce the conditions"       -> S.Resolve: yours, else Flow's
--   (the pins of 0.35.910: Always, a form, a situation)                  -> S.Strip, S.Adopt, S.OldFor
--   "copy that to another mode ... a reset to default"                   -> S.Copy, S.Reset

local _, ns = ...

local function isStealth(n) return n == "Stealth" end

ns:Register("test", "situations: a form and a mode, every class's from its own bar", function(t)
    local S = ns.situations
    t:ok(S and S.Resolve, "loaded")
    if not S then return end
    t:eq(S.Key("Cat Form", "fight"), "Cat Form|fight", "a key")
    t:eq(S.Key(nil, nil), "none|calm", "no form, out of a fight")
    local f, m = S.Split("Cat Form|fight")
    t:ok(f == "Cat Form" and m == "fight", "split back")
    t:ok(S.Split("*|fight") == nil and S.Split("Cat Form|*") == nil and S.Split("*|*") == nil and S.Split("x") == nil, "a wide condition isn't a situation")
    t:eq(S.Name("Cat Form|fight"), "Cat Form, in a fight", "named as a player says it")
    t:eq(S.Name("none|calm"), "No form, out of a fight", "no form")
    t:ok(S.Name("stealth|fight"):find("Hidden", 1, true) ~= nil, "hidden is its own")
    t:eq(S.FormKey("Cat Form", false), "Cat Form", "in a form")
    t:eq(S.FormKey("Cat Form", true), "stealth", "prowling in it: hidden wins")
    t:eq(S.FormKey(nil, true), "stealth", "a rogue's Stealth")
    t:eq(S.FormKey(nil, false), "none", "neither")
    -- A druid: none, four forms, hidden. 12 situations.
    local druid = S.FormsOf({ "Bear Form", "Aquatic Form", "Cat Form", "Travel Form" }, isStealth, true)
    t:eq(table.concat(druid, ","), "none,Bear Form,Aquatic Form,Cat Form,Travel Form,stealth", "a druid's forms, hidden last")
    t:eq(#S.KeysOf(druid), 12, "each in a fight and out")
    t:eq(S.KeysOf(druid)[1], "none|fight", "the fight first")
    -- A rogue: Stealth is on the bar; it's the one hidden situation, not a form of its own too.
    t:eq(table.concat(S.FormsOf({ "Stealth" }, isStealth, false), ","), "none,stealth", "a rogue: no form and hidden")
    t:eq(table.concat(S.FormsOf({ "Battle Stance", "Defensive Stance", "Berserker Stance" }, isStealth, false), ","),
        "none,Battle Stance,Defensive Stance,Berserker Stance", "a warrior's stances")
    t:eq(#S.KeysOf(S.FormsOf({}, isStealth, false)), 2, "a class with no forms: in a fight, out of one")
    t:eq(#S.KeysOf(S.FormsOf(nil, nil, nil)), 2, "nothing read yet: the same two")
end)

ns:Register("test", "situations: a press is your choice for the situation, else Flow's default", function(t)
    local S = ns.situations
    local conds = { ["Cat Form|fight"] = { spell = "Rip" }, ["*|*"] = { spell = "Wrath" }, ["Cat Form|*"] = { spell = "Rake" } }
    local flow = { spell = "Ferocious Bite" }
    local got, whose = S.Resolve(conds, "Cat Form|fight", flow)
    t:ok(got.spell == "Rip" and whose == "yours", "yours for this situation")
    got, whose = S.Resolve(conds, "Cat Form|calm", flow)
    t:ok(got == flow and whose == "flow", "nothing of yours here: Flow's default (a wider pin isn't read)")
    got, whose = S.Resolve(conds, "Bear Form|fight", flow)
    t:ok(got == flow and whose == "flow", "another form: Flow's default")
    got, whose = S.Resolve(conds, "Cat Form|fight", flow, function() return false end)
    t:ok(got == flow and whose == "flow", "yours can't be cast: Flow's default")
    got, whose = S.Resolve(conds, "Bear Form|fight", nil)
    t:ok(got == nil and whose == nil, "neither: the press holds nothing")
    t:ok(S.Choice(nil, "Cat Form|fight") == nil and S.Choice({ ["Cat Form|fight"] = {} }, "Cat Form|fight") == nil, "no table, an empty pin: no choice")
    -- The same answer whatever else is going on: only the key and the two tables are read.
    local a = S.Resolve(conds, "Cat Form|fight", flow)
    local b = S.Resolve(conds, "Cat Form|fight", flow)
    t:ok(a == b, "asked twice: the same")
end)

ns:Register("test", "situations: the old pins are written into each situation they covered, once", function(t)
    local S = ns.situations
    local conds = { ["*|*"] = { spell = "Wrath" }, ["*|fight"] = { spell = "Moonfire" },
                    ["Cat Form|*"] = { spell = "Rake" }, ["Cat Form|fight"] = { spell = "Rip" } }
    t:eq(S.OldFor(conds, "Cat Form", "fight").spell, "Rip", "form and mode first")
    t:eq(S.OldFor(conds, "Cat Form", "calm").spell, "Rake", "then the form")
    t:eq(S.OldFor(conds, "Bear Form", "fight").spell, "Moonfire", "then the mode")
    t:eq(S.OldFor(conds, "none", "calm").spell, "Wrath", "then always")
    t:eq(S.OldFor(conds, "stealth", "fight", "Cat Form").spell, "Rip", "hidden took its form's pin (prowling in Cat Form)")
    t:eq(S.OldFor(conds, "stealth", "calm", nil).spell, "Wrath", "a rogue's: no form's")
    t:ok(S.OldFor({}, "none", "fight") == nil and S.OldFor(nil, "none", "fight") == nil, "nothing: nothing")
    -- The store: wide keys out, a copy kept, each form written when first seen.
    local store = { [2] = { shift = { ["*|*"] = { spell = "Wrath" }, ["Cat Form|*"] = { spell = "Rake" }, ["Cat Form|fight"] = { spell = "Rip" } } },
                    [4] = { alt = { ["*|calm"] = { item = "item:929" } } } }
    local old = S.Strip(store)
    t:ok(old and old[2].shift["*|*"].spell == "Wrath" and old[4].alt["*|calm"].item == "item:929", "a copy of what was there")
    t:ok(store[2].shift["*|*"] == nil and store[2].shift["Cat Form|*"] == nil and store[2].shift["Cat Form|fight"].spell == "Rip", "only situations left in the store")
    t:ok(store[4] == nil, "a press with only wide ones: empty until written")
    t:ok(S.Strip(store) == nil, "a second time: nothing to take out")
    local seen = {}
    local n = S.Adopt(store, old, seen, { "none", "Cat Form" }, "Cat Form")
    t:eq(store[2].shift["none|fight"].spell, "Wrath", "no form, in a fight: the always pin")
    t:eq(store[2].shift["none|calm"].spell, "Wrath", "and out of one")
    t:eq(store[2].shift["Cat Form|fight"].spell, "Rip", "the situation's own stays")
    t:eq(store[2].shift["Cat Form|calm"].spell, "Rake", "Cat Form out of a fight: the form's")
    t:eq(store[4].alt["none|calm"].item, "item:929", "an item, out of a fight only")
    t:ok(store[4].alt["none|fight"] == nil and store[4].alt["Cat Form|fight"] == nil, "not in a fight")
    t:eq(n, 5, "five presses written")
    t:ok(store[2].shift["none|fight"] ~= old[2].shift["*|*"], "copies, not the same table")
    -- You change one; the same forms again write nothing; a form learned later is written then.
    store[2].shift["none|fight"] = nil
    t:eq(S.Adopt(store, old, seen, { "none", "Cat Form" }, "Cat Form"), 0, "seen forms: never again (your change stands)")
    t:ok(store[2].shift["none|fight"] == nil, "what you gave back stays Flow's")
    t:eq(S.Adopt(store, old, seen, { "none", "Cat Form", "Bear Form", "stealth" }, "Cat Form"), 6, "Bear Form and hidden, first seen: theirs written")
    t:eq(store[2].shift["Bear Form|fight"].spell, "Wrath", "Bear Form: the always pin")
    t:eq(store[2].shift["stealth|fight"].spell, "Rip", "hidden: Cat Form's")
    t:eq(S.Adopt(store, nil, {}, { "none" }, nil), 0, "nothing from before: nothing")
end)

ns:Register("test", "situations: copy one to another, and reset one or all", function(t)
    local S = ns.situations
    local function fresh()
        return { [1] = { shift = { ["Cat Form|fight"] = { spell = "Rake" }, ["Bear Form|fight"] = { spell = "Swipe" } },
                         key = { ["Cat Form|fight"] = { spell = "Claw" } } },
                 [2] = { key = { ["Cat Form|fight"] = { spell = "Rip" } }, ctrl = { ["Bear Form|fight"] = { spell = "Bash" } } } }
    end
    local function pinnable(b, slot) return not (b == 1 and slot == "key") end
    local s = fresh()
    t:eq(S.Count(s, "Cat Form|fight"), 3, "three presses of yours in Cat Form, in a fight")
    t:eq(S.Copy(s, "Cat Form|fight", "Bear Form|fight", pinnable), 2, "copied: the two that can be chosen")
    t:eq(s[1].shift["Bear Form|fight"].spell, "Rake", "Shift: Cat's")
    t:eq(s[2].key["Bear Form|fight"].spell, "Rip", "button 2's key: Cat's")
    t:ok(s[2].ctrl == nil, "a press Cat Form left to Flow is Flow's in Bear Form too (its own choice went)")
    t:ok(s[1].key["Bear Form|fight"] == nil, "button 1's key is never copied")
    t:ok(s[1].shift["Bear Form|fight"] ~= s[1].shift["Cat Form|fight"], "a copy, not the same table")
    t:eq(S.Copy(s, "Cat Form|fight", "Cat Form|fight", pinnable), 0, "onto itself: nothing")
    t:eq(S.Copy(s, "*|*", "Cat Form|fight", pinnable), 0, "from a wide condition: nothing")
    s = fresh()
    t:eq(S.Reset(s, "Cat Form|fight"), 3, "one situation back to Flow's default")
    t:ok(S.Count(s, "Cat Form|fight") == 0 and S.Count(s, "Bear Form|fight") == 2, "the others stay")
    t:ok(s[1].key == nil and s[2].key == nil, "empty presses go")
    t:eq(S.Reset(s, nil), 2, "every situation")
    t:ok(next(s) == nil, "nothing left")
    t:eq(S.Reset(nil, nil), 0, "no store: nothing")
end)

ns:Register("test", "situations: Flow's default fight rows, and the lines for the diagnostics", function(t)
    local S = ns.situations
    local rows = S.FightRows({ [1] = { shift = "Rake" }, [2] = { key = "Ferocious Bite" } }, 1, "Claw")
    t:eq(rows[1].key.spell, "Claw", "the lock on button 1's key")
    t:eq(rows[1].shift.spell, "Rake", "its Shift")
    t:eq(rows[2].key.spell, "Ferocious Bite", "button 2's key")
    t:eq(S.FightRows(nil, 1, nil)[1], nil, "nothing: nothing")
    local ok, lines = pcall(S.Lines)
    t:ok(ok and type(lines) == "table" and lines[1]:find("situation now", 1, true) ~= nil, "the diagnostics lines: " .. tostring(lines))
    local okK, keys = pcall(S.Keys)
    t:ok(okK and #keys >= 2 and #keys % 2 == 0, "this character's situations come in pairs")
    local okD, def = pcall(S.Default, keys[1])
    t:ok(okD and type(def) == "table", "Flow's default for one: " .. tostring(def))
end)
