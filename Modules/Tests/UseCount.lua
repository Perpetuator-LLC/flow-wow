-- Self-tests for 26.53.315's count of what the buttons are used for (Modules/Rotation/UseCount.lua). Same harness as
-- Modules/Tests.lua; your own count is put aside for them (testAside).

local _, ns = ...
local with = ns.tests.With
local UC = ns.useCount

ns:Register("test", "use count: which press a click was", function(t)
    for _, c in ipairs({ { 1, "LeftButton", "key" }, { 1, "flowkey", "key" }, { 1, "heal", "shift" }, { 1, "emerg", "alt" }, { 1, "more", "more" },
                         { 3, "flowkey", "key" }, { 3, "carealt", "alt" }, { 4, "caremore", "more" }, { 2, "icon:ctrl", "ctrl" }, { 4, "LeftButton+alt", "alt" } }) do
        t:eq(UC.SlotOf(c[1], c[2]), c[3], "button " .. c[1] .. " " .. c[2])
    end
end)

ns:Register("test", "use count: a cast is its press's, or the frame's under the mouse, or another way", function(t)
    UC._Forget()
    local saved = ns.db.buttonUse
    saved.weeks = {}
    local onFrame = false
    with(UC, "OnFrame", function() return onFrame end, function()
        UC.Pressed(3, "flowkey", 100)
        UC.Sent(nil, "a", "Made Up Heal", 100.05)
        t:ok(saved.weeks[2900] == nil and next(saved.weeks) == nil, "sent only: not counted yet")
        t:ok(UC.Done("a", 2900 * 604800 + 345600 + 5), "it went off")
        UC.Pressed(3, "flowkey", 100.2)
        UC.Sent(nil, "b", "Made Up Heal", 100.3)
        UC.Done("b", 2900 * 604800 + 345600 + 6)
        onFrame = true
        UC.Sent(nil, "c", "Made Up Heal", 110)
        UC.Done("c", 2900 * 604800 + 345600 + 7)
        UC.Pressed(2, "carealt", 120)
        UC.Sent(nil, "d", "Made Up Heal", 120)   -- (stopped: it never goes off)
        t:ok(not UC.Done("z", 1) and not UC.Done(nil, 1), "a cast Flow never saw sent: a trinket's, not counted")
    end)
    local w = saved.weeks[2900]
    t:eq(w.press["3:key"], 1, "one press of button 3's key")
    t:eq(w.press["2:alt"], nil, "a cast that was stopped: none")
    local s = w.spells["Made Up Heal"]
    t:eq((s.button or 0) .. "/" .. (s.frame or 0) .. "/" .. (s.other or 0), "1/1/1", "buttons, frames, another way: the key coming up is no second press")
    UC._Forget()
end)

ns:Register("test", "use count: by week, the old ones dropped, nothing kept but numbers", function(t)
    t:eq(UC.Week(1799020800), UC.Week(1799020800 + 6 * 86400), "Monday 4 January 2027 to its Sunday: one week")
    t:eq(UC.Week(1799020800 - 1), UC.Week(1799020800) - 1, "the second before: the week before")
    local saved = {}
    for week = 1, 20 do UC.Add(UC.Of(saved, week), { press = "4:alt", spell = "Thorns", heal = week == 20 and "alt:them" or nil }) end
    local sum, n = UC.Sum(saved.weeks)
    t:eq(n, UC.KEEP, "six weeks kept")
    t:eq(sum.press["4:alt"], 6, "added up")
    t:eq(sum.spells.Thorns.button, 6, "by spell too")
    local text = table.concat(UC.LinesOf(saved.weeks, function() return false end), "\n")
    t:ok(text:find("button 4: key 0, Shift 0, Ctrl 0, Alt 6", 1, true) and text:find("Thorns 6/0/0", 1, true), "its lines: " .. text)
    t:eq(#UC.LinesOf({}, function() end), 1, "nothing yet: says so")
    t:runs("yours", UC.Lines)
end)

ns:Register("test", "use count: who a heal went on, with a friend targeted", function(t)
    t:eq(UC.HealOn("alt", "Them", "Them", "Me"), "alt:them", "Alt, on them")
    t:eq(UC.HealOn("alt", "Me", "Them", "Me"), "alt:you", "Alt, on you: the self-cast key after all")
    t:eq(UC.HealOn("shift", "Them", "Them", "Me"), "rest:them", "another press")
    t:eq(UC.HealOn("alt", "Me", nil, "Me"), nil, "no friend targeted: tells nothing")
    t:eq(UC.HealOn("alt", nil, "Them", "Me"), nil, "the game doesn't say: nothing")
end)
