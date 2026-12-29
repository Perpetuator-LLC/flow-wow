-- Self-tests for the one place Flow binds keys in (Modules/Rotation/Binds.lua, 26.53.48): what a self-test does to your keys is
-- undone before the next one, and the run says which test did it. Same harness as Modules/Tests.lua.

local _, ns = ...
local with = ns.tests.With
local B = ns.binds

-- What each of your Flow keys does now, alone and with every modifier, as the game says it.
local function bound()
    local out = {}
    for _, key in ipairs(ns.emptyPress.FlowKeys()) do
        out[key] = GetBindingAction(key, true)
        for _, mods in ipairs(ns.emptyPress.COMBOS) do out[mods .. key] = GetBindingAction(mods .. key, true) end
    end
    return out
end

ns:Register("test", "keys: a self-test that sets Flow Buttons to one button leaves all your keys, and buttons 3 and 4, as they were", function(t)
    if InCombatLockdown() then t:ok(true, "in a fight: not looked at") return end
    local J, X = ns.buttons, ns.extraButtons
    local key = J.Shared() and "buttonsAll" or "buttons"
    local before, shown, during, lost = bound(), {}, nil, false
    for b, btn in pairs(X._Buttons()) do shown[b] = btn:IsShown() end
    local acc = { passed = 0, failed = 0, checks = 0, out = {} }
    with(ns, "disposition", nil, function() with(ns, "diag", nil, function() with(ns.tests, "running", true, function()
        ns.tests.RunOne("made-up", function(tt)
            with(ns.db, key, J.DefaultMap(1, "dps"), function() X.Refresh() end)
            during = bound()
            tt:ok(true, "ran")
            error("stopped here", 0)
        end, acc)
    end) end) end)
    for k, v in pairs(before) do if during[k] ~= v then lost = true end end
    t:eq(acc.keysNow ~= nil, lost, "said when it had let go of any: " .. tostring(acc.keysNow))
    local after = bound()
    for k, v in pairs(before) do if after[k] ~= v then t:eq(after[k], v, k .. " after it") end end
    for b, was in pairs(shown) do t:eq(X._Buttons()[b]:IsShown(), was, "button " .. b .. " on the screen as before") end
end)

ns:Register("test", "keys: put back exactly: what each did, over what, and what the file remembers of it", function(t)
    if InCombatLockdown() then t:ok(true, "in a fight: not looked at") return end
    local K1, K2 = "ALT-CTRL-SHIFT-F11", "ALT-CTRL-SHIFT-F12"
    local mine, remade = "as bound", 0
    with(B, "owners", {}, function() with(B, "snap", nil, function() with(B, "changes", B.changes, function()
        local o = B.Owner("a test", { state = function() return mine end, back = function(was) mine = was end, remake = function() remade = remade + 1 end })
        local other = B.Owner("another", { remake = function() remade = remade + 100 end })
        B.Click(o, true, K1, "FlowEmptyPress", "LeftButton")
        local s = B.Take()
        t:ok(B.Take() == s, "nothing changed: the same look again, at no cost")
        t:eq(B.Back(s), nil, "and nothing to put back")
        -- One more key, without letting go of the first: the look taken before isn't changed by it.
        mine = "something else"
        B.Command(o, false, K2, "TOGGLEMAP")
        t:eq(B.Back(s), K2, "one more: named")
        t:ok(o.list[K2] == nil and o.list[K1] and o.list[K1][1] == "CLICK FlowEmptyPress:LeftButton" and o.list[K1][2] == true, "gone again, the first as it was")
        t:eq(GetBindingAction(K2, true) == "TOGGLEMAP", false, "in the game too")
        t:eq(mine, "as bound", "the file remembers what is bound")
        t:eq(remade, 1, "only the one that changed is set up again")
        B.Clear(o)
        B.Command(o, true, K1, "TOGGLEMAP")
        B.Click(other, true, K2, "FlowEmptyPress", "LeftButton")
        t:eq(B.Back(s), K1 .. ", " .. K2, "let go of and bound to something else: both named")
        t:ok(o.list[K1][1] == "CLICK FlowEmptyPress:LeftButton" and next(other.list) == nil, "both as before")
        B.Clear(o); B.Clear(other)
    end) end) end)
end)

ns:Register("test", "keys: the run says which tests changed your keys", function(t)
    local R = ns.testRun
    t:eq(R.KeysText(nil), nil, "none: no line")
    local st = R.New("1", 2, 0)
    local function one(keys) return { passed = 1, failed = 0, checks = 1, out = {}, keysNow = keys } end
    R.Count(st, 1, "a: quiet", one(nil), 1)
    R.Count(st, 2, "b: one button", one("R, SHIFT-R"), 1)
    t:eq(R.KeysText(st.keys), "1 test(s) changed the keys Flow has bound for you (put back after each): b: one button (R, SHIFT-R)", "the test and the keys")
    local many = {}
    for i = 1, R.KEYS_SHOWN + 2 do many[i] = { "t" .. i, "F" } end
    t:ok(R.KeysText(many):find("; and 2 more$") ~= nil, "a long list: cut, and says so")
end)
