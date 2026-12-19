-- Self-tests: developer mode (Core.lua ns.Dev, Modules/DevMode.lua) and gear set marks on your bags
-- (Modules/Gear/SetMarks.lua). The saved developer-mode choice is put back after each test.
local _, ns = ...

-- fn(said) with the developer-mode choice set to `choice` and Flow's chat lines kept (said), then put back.
local function devSandbox(choice, fn)
    ns.db.dev = ns.db.dev or {}
    local had, oldPrint, hadCmd = ns.db.dev.on, ns.Print, ns.inCommand
    ns.inCommand = 0   -- (/flow test runs inside a typed command: here, nothing is typed)
    ns.db.dev.on = choice
    local said = {}
    ns.Print = function(_, msg) said[#said + 1] = tostring(msg) end
    local ok, err = pcall(fn, said)
    ns.Print = oldPrint
    ns.db.dev.on = had
    ns.inCommand = hadCmd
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
    -- (0.35.1028) The set's mark is top right, a reason it's kept (KeepCorner.lua), not top left.
    t:eq(ns:Get("bagMark", "set").group, "kind", "the set's picture sits top right")
    t:ok(ns:Get("bagMark", "set") ~= nil, "the mark is registered")
    t:ok(type(SM.For(nil)) == "table" and pcall(SM.Refresh), "the game's sets read without an error")
end)

-- 0.35.1041: what the self-test can't cover (every login handler) is counted as it happens.
ns:Register("test", "dev: chat at login nobody asked for is counted for the diagnostics", function(t)
    local DM = ns.devMode
    t:ok(DM.Unasked(110, 100, 0), "10 s after login, nothing typed: unasked")
    t:ok(not DM.Unasked(110, 100, 1), "while a typed command runs: an answer")
    t:ok(not DM.Unasked(100 + DM.LOGIN_SECS + 1, 100, 0), "after the first minute: not counted")
    t:ok(not DM.Unasked(110, nil, 0), "before login: not counted")
    t:eq(DM.Head("|cffff0000the game put|r Moonfire on your bar"), "the game put", "only its first words, no colours")
    local ok, lines = pcall(DM.Lines)
    t:ok(ok and type(lines) == "table" and lines[1]:find("developer mode", 1, true) == 1, "its diagnostics section reads")
    devSandbox(false, function(said)
        ns.inCommand = 1
        ns:Debug("progress of a typed command")
        ns.inCommand = 0
        t:eq(said[1], "progress of a typed command", "a developer line while a typed command runs answers it")
    end)
end)

ns:Register("test", "bags: the gear set marks' diagnostics say what this client reads", function(t)
    local ok, lines = pcall(ns.setMarks.Lines)
    t:ok(ok and type(lines) == "table" and #lines == 2, "two lines" .. (ok and "" or (": " .. tostring(lines))))
    t:ok(ok and lines[1]:find("GetItemIDs", 1, true) ~= nil, "it says whether GetItemIDs is there")
end)

ns:Register("test", "settings: Flow Settings' own arrow, map and Flow Seller rows stand on their windows", function(t)
    if InCombatLockdown() then t:ok(true, "(not in a fight)") return end
    local S = ns.settings
    local ok, f = pcall(S._Build, "use")
    t:ok(ok and f ~= nil, "the page builds")
    if not (ok and f) then return end
    local b = f.builtInHomes or {}
    t:ok(#(b.arrow or {}) > 0, "the arrow's look: on the arrow")
    t:ok(#(b.map or {}) > 0, "the route on the map and the minimap: on Flow Router")
    t:ok(#(b.seller or {}) > 0, "auto-sell: on Flow Seller")
    t:ok(f.homeTop and f.homeTop.arrow ~= nil and f.homeTop.map ~= nil and f.homeTop.seller ~= nil, "each has its part under On their windows")
    local function has(label)
        for _, c in ipairs(S:Checks()) do if (c.label:GetText() or ""):find(label, 1, true) == 1 then return true end end
        return false
    end
    t:ok(has("Flow Seller: auto-sell at vendors") and has("Path moves along the route"), "still on the page, so the search finds them")
end)
