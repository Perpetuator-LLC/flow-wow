-- Self-tests: developer mode (Core.lua ns.Dev, Modules/DevMode.lua) and gear set marks on your bags
-- (Modules/Gear/SetMarks.lua). The saved developer-mode choice is put back after each test.
local _, ns = ...

-- fn(said) with the developer-mode choice set to `choice` and Flow's chat lines kept (said), then put back.
local function devSandbox(choice, fn)
    ns.db.dev = ns.db.dev or {}
    local had, oldPrint = ns.db.dev.on, ns.Print
    ns.db.dev.on = choice
    local said = {}
    ns.Print = function(_, msg) said[#said + 1] = tostring(msg) end
    local ok, err = pcall(fn, said)
    ns.Print = oldPrint
    ns.db.dev.on = had
    if not ok then error(err, 0) end
end

ns:Register("test", "dev: developer mode is the player's choice, else on only on a developer install", function(t)
    t:eq(ns.DevFrom(nil, true), true, "not chosen, a developer install: on")
    t:eq(ns.DevFrom(nil, false), false, "not chosen, a release: off")
    t:eq(ns.DevFrom(false, true), false, "turned off on a developer install: off")
    t:eq(ns.DevFrom(true, false), true, "turned on on a release: on")
    t:ok(type(ns.Dev()) == "boolean", "ns.Dev() reads without an error")
end)

ns:Register("test", "dev: a release (developer mode off) says nothing unprompted", function(t)
    devSandbox(false, function(said)
        t:eq(ns:Debug("progress line"), false, "a developer line isn't said")
        t:eq(ns.HandlerError("PLAYER_LOGIN", "boom"), false, "an event handler's error isn't printed (the problems list keeps it)")
        t:eq(#said, 0, "nothing reached the chat")
    end)
    devSandbox(true, function(said)
        ns:Debug("progress line")
        t:eq(said[1], "progress line", "developer mode on: the line is said")
    end)
end)

ns:Register("test", "click: five taps at the bottom of Flow Settings turn developer mode on, and /flow dev", function(t)
    local DM = ns.devMode
    t:ok(not ns.settings.extraChecks or (function()
        for _, d in ipairs(ns.settings.extraChecks) do if d.label == DM.LABEL then return false end end
        return true end)(), "no developer tick among the players' settings")
    -- Pure: the countdown.
    local st, words = DM.Tap({}, false, 100)
    t:eq(words, "4 more", "first tap: 4 more")
    st, words = DM.Tap(st, false, 101); t:eq(words, "3 more", "second: 3 more")
    st = DM.Tap(st, false, 102); st = (DM.Tap(st, false, 103))
    local _, w5, ch = DM.Tap(st, false, 104)
    t:eq(ch, "on", "the fifth tap turns it on"); t:eq(w5, "Developer mode on", "and says so")
    local slow = DM.Tap({ n = 3, at = 100 }, false, 110)
    t:eq(slow.n, 1, "a slow tap starts the count again")
    local st2, words2, ch1 = DM.Tap({}, true, 200)
    t:ok(ch1 == nil and words2:find("again to turn it off", 1, true) ~= nil, "on: a tap offers to turn it off")
    local _, _, ch2 = DM.Tap(st2, true, 201); t:eq(ch2, "off", "the next tap turns it off")
    -- The button itself, clicked as a click would.
    devSandbox(false, function(said)
        local f = CreateFrame("Frame")
        local okB = pcall(ns.settings.PageEnd, f, -100)
        t:ok(okB and f.devButton ~= nil, "the button is at the bottom of the page")
        DM.tap = {}
        for _ = 1, 5 do pcall(f.devButton:GetScript("OnClick"), f.devButton) end
        t:eq(ns.Dev(), true, "five clicks: developer mode on")
        t:ok(#said > 0, "it says so in chat")
        local items = DM.Items()
        t:ok(#items >= 5, "the Dev section lists the developer views and switches")
        local okC = pcall(f.devButton:GetScript("OnClick"), f.devButton)
        okC = okC and pcall(f.devButton:GetScript("OnClick"), f.devButton)
        t:ok(okC and ns.Dev() == false, "two more clicks: off")
        t:eq(#DM.Items(), 0, "off: no Dev section")
        f:Hide()
        pcall(ns.commands.dev, "on"); t:eq(ns.Dev(), true, "/flow dev on")
        pcall(ns.commands.dev, "off"); t:eq(ns.Dev(), false, "/flow dev off")
        pcall(ns.commands.dev, "auto"); t:eq(ns.db.dev.on, nil, "/flow dev auto: back to the install's own")
    end)
end)

ns:Register("test", "bags: a piece kept for a gear set shows that set's picture top left", function(t)
    local SM = ns.setMarks
    local idx = SM.Index({
        { name = "Tank", icon = "Interface\\Icons\\INV_Shield_06", items = { [16] = 111, [17] = 222 } },
        { name = "Feral", icon = "Interface\\Icons\\Ability_Racial_BearForm", items = { "item:222:0", [5] = 0 } },
    })
    t:eq(#(idx[111] or {}), 1, "in one set")
    t:eq(#(idx[222] or {}), 2, "in two sets, by ID or by link")
    t:ok(idx[0] == nil, "an empty slot is no item")
    t:eq(SM.Icon(idx[222]), "Interface\\Icons\\INV_Shield_06", "two sets: the first one's picture")
    t:eq(SM.Icon({ { name = "Mine" } }), SM.FALLBACK, "a set with no picture: the usual chest")
    t:eq(SM.TipText(idx[222]), "Gear sets: Tank, Feral", "the tooltip names every set")
    t:eq(SM.TipText({}), nil, "in no set: no line")
    t:ok(SM.Wants({ v = { action = "keep" } }, idx[111]), "kept and in a set: the set's mark")
    t:ok(not SM.Wants({ v = { action = "sell" } }, idx[111]), "Flow sells it: the coin, not the set")
    t:ok(not SM.Wants({ v = { action = "keep" } }, {}), "kept for another reason: no set mark")
    -- In the corner, the set's mark goes after your step's (o) and before the bank's.
    local B = ns.bagIcons
    local list = {
        { key = "step", group = "action", order = 10, wants = function(c) return c.focus end },
        { key = "set", group = "action", order = SM.ORDER, wants = function(c) return SM.Wants(c, idx[c.id]) end },
        { key = "bank", group = "action", order = 20, wants = function(c) return c.bank end },
    }
    t:eq(B.PickMarks(list, { v = { action = "keep" }, id = 111, bank = true }).action, "set", "a set piece going to the bank: the set's picture")
    t:eq(B.PickMarks(list, { v = { action = "keep" }, id = 111, focus = true }).action, "step", "your step uses it: the (o) first")
    t:eq(B.PickMarks(list, { v = { action = "keep" }, id = 999, bank = true }).action, "bank", "not in a set: the bank as before")
    t:ok(ns:Get("bagMark", "set") ~= nil, "the mark is registered")
    t:ok(type(SM.For(nil)) == "table" and pcall(SM.Refresh), "the game's sets read without an error")
end)
