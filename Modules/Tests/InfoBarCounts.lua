-- Self-tests for two counts on Flow Top Bar (26.53.254): the quests in your log (InfoBarQuests.lua), and the free slots in
-- your bags, your bank or both. Your own log, bags and bank are stood in for, and the secure button is only looked at.

local _, ns = ...

local with, sandbox = ns.tests.With, ns.tests.BarSandbox

-- with() for a list of { table, name, value }.
local function withAll(list, fn, i)
    i = i or 1
    local w = list[i]
    if not w then return fn() end
    with(w[1], w[2], w[3], function() withAll(list, fn, i + 1) end)
end
local function button(id)
    for _, b in ipairs(ns.infoBar.Buttons()) do if b.id == id and b:IsShown() then return b end end
end
-- (Without the colour codes.)
local function plain(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

ns:Register("test", "info bar: the quests in your log are the game's count, without headings and hidden ones", function(t)
    local Q = ns.quests
    t:eq(Q.CountOf(32, 32, 0), 32, "as both say")
    t:eq(Q.CountOf(32, 27, 0), 32, "five under a folded heading: the game's count")
    t:eq(Q.CountOf(32, 33, 0), 32, "one Flow has twice: the game's count")
    t:eq(Q.CountOf(34, 32, 2), 32, "two hidden ones the game counts: left out")
    t:eq(Q.CountOf(32, 32, 2), 32, "two hidden ones it doesn't count: nothing to leave out")
    t:eq(Q.CountOf(nil, 12, 1), 12, "the game doesn't say: what Flow has")
    with(ns.routeReady, "Total", function() return 31 end, function()
        local n, max = Q:LogCount()
        local free, most = Q:FreeSlots()
        t:ok(max > 0 and most == max, "the most is the game's: " .. tostring(max))
        t:eq(free, math.max(0, max - n), "the route's free slots are the same count")
    end)
    -- As it would be with one handed in: one fewer, and as before after.
    local id = next(Q:LogIds())
    if id then
        local before, during = Q:LogCount(), nil
        Q:AsIfHandedIn(id, function() during = Q:LogCount() end)
        t:eq(during, before - 1, "one handed in: one fewer")
        t:eq(Q:LogCount(), before, "and back")
    end
    t:runs("the diagnostics' line", Q.CountLine)
end)

ns:Register("test", "info bar: quests: 32/40, amber when nearly full, red when full, nothing before the log is read", function(t)
    local IB, IQ, LL = ns.infoBar, ns.infoBarQuests, ns.leanLog
    local amber, red = IB.Hex(ns.theme.arrow), IB.Hex(ns.theme.bad)
    t:eq(IQ.Text({ n = 20, max = 40 }), "20/40", "room: plain")
    t:eq(IQ.Text({ n = 32, max = 40 }), amber .. "32/40|r", "nearly full: amber")
    t:eq(IQ.Text({ n = 40, max = 40 }), red .. "40/40|r", "full: red")
    t:eq(IQ.Text({ n = 41, max = 40 }), red .. "41/40|r", "over it: red too")
    t:eq(IQ.State(40 - LL.STOP, 40), "nearly", "from where Flow stops taking new ones")
    t:eq(IQ.State(40 - LL.STOP - 1, 40), nil, "and not before")
    t:eq(IQ.State(0, 20), nil, "an empty one")
    t:eq(IQ.Text(nil), nil, "the game won't say: n/a")
    withAll({ { ns.quests, "LogCount", function() return 32, 40 end }, { ns.routeReady, "LogIn", function() return false end } }, function()
        t:eq(IQ.Read(), false, "not read yet")
        t:eq(#IB.Tiles({ "quests" }, { quests = IQ.Read() }, nil, {}), 0, "nothing stands on the bar")
        ns.routeReady.LogIn = function() return true end
        local tiles = IB.Tiles({ "quests" }, { quests = IQ.Read() }, nil, {})
        t:ok(#tiles == 1 and plain(tiles[1].text) == "32/40", "read: there it is")
    end)
    withAll({ { ns.routeReady, "sawLog", false }, { ns.routeReady, "Total", function() return 0 end } }, function()
        t:ok(not ns.routeReady.LogIn(), "none, and no word from the game yet: not read")
        ns.routeReady.sawLog = true
        t:ok(ns.routeReady.LogIn(), "none, and it said so: an empty log")
        ns.routeReady.sawLog, ns.routeReady.Total = false, function() return 3 end
        t:ok(ns.routeReady.LogIn(), "a count is a count")
    end)
end)

ns:Register("test", "info bar: the quests' tooltip: how many, ready, free; under Ctrl what Flow Quest Log would drop", function(t)
    local IB, IQ = ns.infoBar, ns.infoBarQuests
    local function lines(n, c) return table.concat(IQ.Lines({ n = n, max = 40 }, c), "|") end
    t:eq(lines(32, { questReady = 7 }), "7 ready to hand in|8 free slots: nearly full", "nearly full")
    t:eq(lines(39, { questReady = 0 }), "0 ready to hand in|1 free slot: nearly full", "one left")
    t:eq(lines(10, {}), "30 free slots", "room, the rest not known")
    t:eq(lines(40, {}), "No free slot: hand one in or drop one to take another", "full")
    local drops = { "A", "B", "C", "D", "E", "F", "G", "H" }
    t:eq(lines(10, { questDrops = drops }), "30 free slots|Ctrl: the 8 Flow would drop", "what Ctrl has is said")
    t:eq(lines(10, { questDrops = drops, ctrl = true }), "30 free slots|Flow would drop:|  A|  B|  C|  D|  E|  F|  and 2 more, in Flow Quest Log", "six named")
    t:eq(lines(10, { questDrops = {}, ctrl = true }), "30 free slots", "none to drop: nothing said")
    local tip = IB.ItemTip("quests", { n = 32, max = 40 }, { questReady = 7 })
    t:ok(tip[1] == "Quests" and tip[2] == "32 of 40 in your log" and tip[3] == "7 ready to hand in", "the title, then how many")
    t:ok(IQ.Tip(false, "L"):find("Click: Flow Quest Log", 1, true) and IQ.Tip(false, "L"):find("Shift-click: WoW's quest log", 1, true), "both clicks")
    t:ok(IQ.Tip(true, "L"):find("in a fight: press L", 1, true) and IQ.Tip(true, nil):find("not from here in a fight", 1, true), "in a fight: your key")
    -- Only what the list has read already.
    local QR = ns.questReview
    withAll({ { QR, "Rows", function() error("read again") end }, { QR, "Facts", function() error("read again") end },
              { ns.questHeld, "Finished", function() return { [900001] = true, [900002] = true }, {} end } }, function()
        local c = {}
        t:runs("the mouse comes onto it", IQ.Hover, c)
        t:ok(c.questReady == 2 and c.ctrl == false, "two are ready")
    end)
end)

ns:Register("test", "click: the quests on Flow Top Bar: Flow Quest Log on a click, WoW's own through the game's button on Shift", function(t)
    local IB, IQ, O, QR = ns.infoBar, ns.infoBarQuests, ns.mapOpen, ns.questReview
    sandbox(function(d, calls)
        d.infoBar, d.infoBarMetrics = true, "gold quests clock"
        local toggled, open, menu = 0, false, nil
        withAll({ { ns.quests, "LogCount", function() return 32, 40 end }, { ns.routeReady, "LogIn", function() return true end },
                  { QR, "Toggle", function() toggled = toggled + 1 end }, { O, "LogKey", function() return "L" end },
                  { O, "LogShown", function() return open end }, { O, "MapShown", function() error("asked about the map") end },
                  { O, "Target", function(kind) return kind == "quests" and UIParent or nil, "test" end }, { O, "Rect", function() return 0, 0, 2, 2 end },
                  { IB, "OpenItemMenu", function(id) menu = id return true end } }, function()
            local was, zoneWas = O.toggledLog, O.toggled
            O.toggledLog = nil
            t:runs("the bar comes up", IB.Refresh)
            local b = button("quests")
            t:ok(b ~= nil and plain(b.text:GetText()) == "32/40", "32/40 stands on it")
            if not b then O.toggledLog = was return end
            -- Without the secure button (a fight): the item's own click.
            t:runs("a click", b:GetScript("OnClick"), b, "LeftButton")
            t:eq(toggled, 1, "Flow Quest Log")
            with(ns.hands, "stand", { shift = true }, function() t:runs("Shift-click", b:GetScript("OnClick"), b, "LeftButton") end)
            t:ok(toggled == 1 and calls.said[1] and calls.said[1]:find("press L for WoW's quest log", 1, true), "your key for WoW's")
            if not InCombatLockdown() then
                calls.said[1] = nil
                t:runs("the mouse comes onto it", b:GetScript("OnEnter"), b)
                t:ok(O.ArmedOn(b), "a secure button lies over it")
                local over = O._Overlay()
                local function click(which, after)
                    t:runs(which .. ": before", over:GetScript("PreClick"), over, which, false)
                    if after then after() end
                    t:runs(which .. ": after", over:GetScript("PostClick"), over, which, false)
                end
                t:ok(over:GetAttribute("shift-type1") == "click" and over:GetAttribute("clickbutton") == UIParent, "Shift + the left button goes to the game's button")
                t:ok(over:GetAttribute("*type1") == nil and over:GetAttribute("type") == nil and over:GetAttribute("ctrl-type1") == nil, "no other click does")
                with(ns.hands, "stand", { shift = true }, function()
                    click("LeftButton", function() open = true end)
                    t:ok(#calls.said == 0 and O.toggledLog.passed == 1 and O.toggledLog.failed == 0 and O.ArmedOn(b), "opened; the next click is ready")
                    click("LeftButton")
                    t:ok(O.toggledLog.failed == 1 and calls.said[1] and calls.said[1]:find("press L", 1, true), "it didn't close: your key")
                end)
                t:eq(toggled, 1, "Flow's stayed as it was")
                t:eq(O.toggled, zoneWas, "and the zone's own count too")
                click("LeftButton")
                t:ok(toggled == 2 and not O.ArmedOn(b), "a plain click: Flow Quest Log")
                t:runs("the mouse on it again", b:GetScript("OnEnter"), b)
                click("RightButton")
                t:eq(menu, "quests", "a right-click: its options")
                O.Disarm()
                -- The zone's button keeps its own clicks after it.
                t:ok(not O.IsMapClick("LeftButton", true, { shift = true }, true) and O.IsMapClick("LeftButton", false, { shift = true }, true), "Shift alone")
            end
            t:ok(O.ToggleLine(true):find("^quests: "), "the diagnostics' line")
            O.toggledLog = was
        end)
    end)
    t:runs("its key is said", IQ.Tip, false, nil)
end)

ns:Register("test", "info bar: free slots: the bank's are counted as the bags', from your last visit", function(t)
    local B = ns.banker
    with(ns.db, "bank", nil, function()
        local free, at = B.BankFree(true)
        t:ok(free == nil and at == nil, "never at a bank: not known")
        ns.db.bank = { seenAt = 5, parts = { { bag = 6, slots = 48, used = 11 }, { bag = 7, slots = 12, used = 12 }, { bag = 8, slots = 10, used = 2 } },
            bags = { { bag = 7, kind = 0 }, { bag = 8, kind = 6 } } }
        free, at = B.BankFree(true)
        t:ok(free == 37 and at == 5, "the herb bag's 8 aren't counted, and when it was read: " .. tostring(free))
        t:eq((B.BankFree()), 45, "Flow Banker's own number has them")
        ns.db.bank.parts = { { bag = 6, slots = 24, used = 24 } }
        t:eq((B.BankFree(true)), 0, "full: none, which isn't unknown")
    end)
end)

ns:Register("test", "info bar: free slots: bags, bank or both, and how old the bank's number is", function(t)
    local IB = ns.infoBar
    local v = { bags = 12, bank = 5, at = 1, mode = "bags" }
    t:eq(IB.RoomText(v), "12", "the bags, as before")
    v.mode = "bank"; t:eq(IB.RoomText(v), "Bank 5", "the bank")
    v.mode = "both"; t:eq(IB.RoomText(v), "12  Bank 5", "both")
    t:eq(IB.RoomText({ bags = 12, mode = "both" }), "12  Bank ?", "both, before the first visit")
    t:eq(IB.RoomText({ bags = 12, mode = "bank" }), "Bank ?", "the bank, before it")
    t:eq(IB.RoomText({ bags = 0, bank = 0, mode = "both" }), "0  Bank 0", "full is none, not unknown")
    t:eq(IB.BankWords(5, "2 h ago"), "In your bank: 5, as of your last visit, 2 h ago", "how old it is")
    t:eq(IB.BankWords(5, nil), "In your bank: 5", "open now: just the number")
    t:eq(IB.BankWords(nil, "2 h ago"), "In your bank: not known yet, visit a bank once", "before the first visit")
    for _, mode in ipairs({ "bags", "bank", "both" }) do
        with(ns.banker, "AtBank", function() return false end, function()
            local tip = IB.ItemTip("bags", { bags = 12, bank = 5, at = time() - 7200, mode = mode }, {})
            t:ok(tip[1] == "Free slots" and tip[2] == "In your bags: 12 (those that take anything)" and tip[3] == "In your bank: 5, as of your last visit, 2 h ago",
                mode .. ": the tooltip has both numbers")
            t:ok(tip[4]:find("Ctrl-click", 1, true) and tip[4]:find("Shift-click: the keyring", 1, true), "and the clicks")
        end)
    end
    t:eq(IB.NextOf(IB.ROOM_MODES, "bags") .. IB.NextOf(IB.ROOM_MODES, "bank") .. IB.NextOf(IB.ROOM_MODES, "both") .. IB.NextOf(IB.ROOM_MODES, "x"), "bankbothbagsbags", "in turn")
end)

ns:Register("test", "click: the free slots on Flow Top Bar: a click still opens the bags, Ctrl-click goes on to the bank's", function(t)
    local IB = ns.infoBar
    sandbox(function(d)
        d.infoBar, d.infoBarMetrics = true, "bags clock"
        local opened, bank = {}, 5
        withAll({ { IB, "OpenBags", function(keys) opened[#opened + 1] = keys and "keys" or "bags" end }, { ns.lootRoom, "Free", function() return 12 end },
                  { ns.banker, "BankFree", function() return bank, time() - 7200 end } }, function()
            t:runs("the bar comes up", IB.Refresh)
            local function says() local b = button("bags"); return b and plain(b.text:GetText()) or "no item" end
            local function click(hold)
                with(ns.hands, "stand", hold, function() t:runs("a click", button("bags"):GetScript("OnClick"), button("bags"), "LeftButton") end)
            end
            t:eq(says(), "12", "the bags at first")
            click({}); click({ shift = true })
            t:eq(table.concat(opened, " "), "bags keys", "a click: the bags; Shift-click: the keyring")
            click({ ctrl = true })
            t:ok(says() == "Bank 5" and IB.RoomMode() == "bank" and d.infoBarRoom == "bank", "Ctrl-click: the bank's, kept: " .. says())
            click({ ctrl = true })
            t:eq(says(), "12  Bank 5", "then both")
            bank = 4
            t:runs("the bank was read again", IB.Again, "bags")
            t:eq(says(), "12  Bank 4", "the bar follows")
            click({})
            t:ok(#opened == 3 and IB.RoomMode() == "both", "a click still opens the bags")
            click({ ctrl = true })
            t:ok(says() == "12" and d.infoBarRoom == nil and #opened == 3, "then the bags again")
            -- The same three in its right-click menu.
            local rows = {}
            for _, r in ipairs(IB.ItemRows("bags")) do if r.kind == "room" then rows[#rows + 1] = r end end
            t:ok(#rows == 3 and rows[1].checked and not rows[2].checked, "three choices, the bags' ticked")
            for i, mode in ipairs({ "bags", "bank", "both" }) do
                t:runs("picked: " .. mode, rows[i].func)
                t:eq(IB.RoomMode(), mode, "it's that")
                local on = 0
                for _, r in ipairs(rows) do r.refresh(r); if r.checked then on = on + 1 end end
                t:ok(on == 1 and rows[i].checked, "and only that one ticked")
            end
            t:eq(IB.SetRoomMode("nonsense"), false, "anything else changes nothing")
        end)
    end)
end)
