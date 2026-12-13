-- Self-tests for the target job in a button's "Its jobs" (Rotation/Buttons.lua J.EXTRA_ONLY / J.CanTake,
-- Rotation/ExtraButton.lua X.Host / X.HostList, Nav/Look.lua L.Host / L.HostView). Same harness as
-- Modules/Tests.lua (ns:Register("test", ...)). Pure functions only: no game function is stood in for.

local _, ns = ...

-- The target job in a button's "Its jobs": only buttons 3 and 4 take it, never on by itself, and the plain
-- key of the button that has it is the one Flow Look binds to its macro.
ns:Register("test", "buttons: the target job is Buttons 3 and 4 only, and off until ticked", function(t)
    local J = ns.buttons
    t:ok(ns:Get("buttonJob", "target") ~= nil, "the job is registered")
    t:eq(J.CanTake(1, "target"), false, "not on button 1"); t:eq(J.CanTake(2, "target"), false, "not on button 2")
    t:eq(J.CanTake(3, "target"), true, "button 3 can"); t:eq(J.CanTake(4, "target"), true, "button 4 can")
    t:eq(J.CanTake(1, "fight"), true, "other jobs are not held back")
    for _, role in ipairs({ "dps", "heal" }) do
        for n = 1, J.MAX do
            local map = { v = 2, count = n, btn = J.Default(n, role) }
            t:eq(#J.ButtonsOfMap(map, "target"), 0, role .. ", " .. n .. ": Flow's own set-up never has it")
        end
    end
    local one = { v = 2, count = 1, btn = J.Default(1, "dps") }
    t:eq(J.HasOf(one, 1, "target"), false, "one button: not 'every job' either")
    local map = { v = 2, count = 4, btn = J.Default(4, "dps") }
    local on1 = J.WithJobOn(map, 1, "target", true)
    t:eq(J.HasOf(on1, 1, "target"), false, "ticked on button 1: refused")
    local on4 = J.WithJobOn(map, 4, "target", true)
    t:eq(J.HasOf(on4, 4, "target"), true, "ticked on button 4: on")
    t:eq(J.ButtonsOfMap(on4, "target")[1], 4, "button 4 is the target button")
    local on3 = J.WithJobOn(on4, 3, "target", true)
    t:eq(#J.ButtonsOfMap(on3, "target"), 1, "one button at a time")
    t:eq(J.ButtonsOfMap(on3, "target")[1], 3, "the last tick holds it")
    t:eq(J.HasOf(J.WithJobOn(on4, 4, "target", false), 4, "target"), false, "and off again")
    local swapped = J.WithSwap(on4, 2, 4)
    t:eq(#J.ButtonsOfMap(swapped, "target"), 0, "swapped onto button 2: it doesn't come along")
    t:ok(J.Default(4, "dps")[4].jobs.target == nil, "never in the defaults")
    local ex = ns.extraButtons
    if ex and ex.HostList then
        local a, b2 = { spell = "A" }, { spell = "B" }
        local l = ex.HostList({ a, b2 })
        t:eq(l[1], nil, "the key is left to Flow Look"); t:eq(l[2], a, "the first job moves to Shift"); t:eq(l[3], b2, "the next to Ctrl")
        t:eq(ex.HostList(nil), nil, "nothing to move")
    end
    local L = ns.look
    if L and L.HostKeys then
        local keyOf = function(b, n) return ({ "F5", "" })[n] end
        local ks = L.HostKeys(4, keyOf)
        t:eq(#ks, 1, "the host's keys: the empty one is skipped"); t:eq(ks[1], "F5", "the first")
        t:eq(#L.HostKeys(nil, keyOf), 0, "no host: no keys")
        local j = L.KeysJoined("F4", { "F5", "F4" })
        t:eq(#j, 2, "joined once each"); t:eq(j[1], "F4", "Look's own key first"); t:eq(j[2], "F5", "then the host's")
        t:eq(#L.KeysJoined(nil, {}), 0, "no keys")
    end
end)
