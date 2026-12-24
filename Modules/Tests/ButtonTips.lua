-- Self-tests for the Flow buttons' tooltips (26.52.46): "the tooltip on the buttons sometimes shows like this and it is
-- strange the top is empty": a rule with nothing above it, on a step with no spell or item of its own to show (a ring to
-- put on, a label only, nothing to press). Written into a tooltip of the test's own, so the game's is never touched.

local _, ns = ...
local with = ns.tests.With

local RING = 12345

-- A tooltip that only remembers: the game's spell and item tooltips are one line, "own:<id>". empty: it draws nothing.
local function fakeTip(empty)
    local tt = { lines = {} }
    function tt:AddLine(text) self.lines[#self.lines + 1] = text end
    function tt:NumLines() return #self.lines end
    local function own(self, id) self.lines = { not empty and ("own:" .. tostring(id)) or nil } end
    tt.SetSpellByID, tt.SetItemByID = own, own
    return tt
end
-- What a button's tooltip says for this info, with a modifier held (nil: none) and Ctrl's full view or not.
local function fill(info, full, held, empty)
    local BT, A = ns.buttonTip, ns.api
    local tt = fakeTip(empty)
    BT.Register(99, function() return info end)
    with(BT, "HeldNow", function() return held end, function()
        with(A, "SpellInfo", function(name) return name, nil, nil, name == "Claw" and 1082 or 774 end, function()
            with(A, "ItemInfo", function() return "Test Ring" end, function() BT.Fill(tt, 99, full or false) end)
        end)
    end)
    BT.Register(99, nil)
    return tt.lines
end
-- A rule first, last or beside another: what's wrong, or nil.
local function badRule(lines)
    local RULE = ns.itemTip.RULE
    if #lines == 0 then return "nothing written" end
    if lines[1] == RULE then return "a rule with nothing above it" end
    if lines[#lines] == RULE then return "a rule at the end" end
    for i = 2, #lines do if lines[i] == RULE and lines[i - 1] == RULE then return "two rules in a row" end end
end
local function count(lines, what)
    local n = 0
    for _, l in ipairs(lines) do if l:find(what, 1, true) then n = n + 1 end end
    return n
end

ns:Register("test", "button tooltips: a rule only between two things, whatever the step is", function(t)
    local ring = { type = "equip", tipItem = RING, label = "Equip Test Ring (that slot is empty)" }
    local presses = { ctrl = { spell = "Rejuvenation", unit = "player", reason = "You're hurt" }, shift = ring }
    local steps = {
        { "a spell", { spell = "Claw", reason = "Your attack" }, "own:1082" },
        { "an item", { type = "item", item = "item:" .. RING, label = "Use Test Ring" }, "own:" .. RING },
        { "something to put on", ring, "own:" .. RING },
        { "a label only", { type = "sit", label = "Sit by the campfire" }, "Button 99 · Q" },
        { "nothing to press", nil, "Button 99 · Q" },
    }
    for _, s in ipairs(steps) do
        for _, full in ipairs({ false, true }) do
            for _, held in ipairs({ "none", "ctrl", "shift", "alt" }) do
                local lines = fill({ step = s[2], key = "Q", presses = presses, more = { "Coming up:" }, menu = "Right-click: options" }, full, held)
                local what = s[1] .. (full and ", Ctrl's full view" or "") .. ", held: " .. held
                t:eq(badRule(lines), nil, what .. ": no stray rule")
                if held == "none" or held == "alt" then t:eq(lines[1], s[3], what .. ": what's at the top") end
            end
        end
    end
    t:eq(badRule(fill({ step = { spell = "Claw" }, key = "Q" }, false, nil, true)), nil, "the game drew nothing for the spell: no rule either")
    t:eq(badRule(fill({}, false)), nil, "a button with nothing to say")
end)

ns:Register("test", "button tooltips: the step's name once, from its own tooltip or from Flow", function(t)
    local ring = { type = "equip", tipItem = RING, label = "Equip Test Ring (that slot is empty)" }
    local lines = fill({ step = ring, key = "Q" })
    t:eq(count(lines, "Test Ring"), 0, "the ring's own tooltip names it: Flow doesn't again")
    t:eq(count(lines, "Equip it (that slot is empty)"), 1, "Flow says what the press does with it")
    t:eq(count(fill({ step = ring, key = "Q" }, false, nil, true), "Equip Test Ring (that slot is empty)"), 1, "no tooltip of its own: the whole of it")
    t:eq(count(fill({ step = { label = "Sit by the campfire" } }), "Sit by the campfire"), 1, "a label only: said")
    t:eq(count(fill({ step = { spell = "Claw" } }), "Claw"), 0, "a spell's own tooltip names it")
    t:eq(count(fill({ step = { spell = "Claw" } }, false, nil, true), "Claw"), 1, "the game drew nothing: Flow names it")
    local info = { step = { spell = "Claw" }, key = "Q", presses = { ctrl = { spell = "Rejuvenation", unit = "player" }, shift = ring } }
    lines = fill(info, false, "ctrl")
    t:eq(lines[1], "own:774", "Ctrl held: that press's spell heads it")
    t:ok(count(lines, "Rejuvenation") == 0 and count(lines, "Ctrl + Q: on you") == 1, "the press and who it goes on, not its name again")
    t:eq(count(lines, "Let go: Claw"), 1, "and the key's own by name")
    lines = fill(info, false, "shift")
    t:ok(lines[1] == "own:" .. RING and count(lines, "Shift + Q: Equip it (that slot is empty)") == 1, "a ring on the held press: its tooltip, and what it does")
    t:eq(count(fill(info, true), "Test Ring"), 1, "Ctrl's list names each press")
end)

ns:Register("test", "button tooltips: what a press does with its item, without the item's name", function(t)
    local BT = ns.buttonTip
    local function does(label, more)
        local s = { item = "item:1", label = label }
        for k, v in pairs(more or {}) do s[k] = v end
        return BT.Does(s, "Test Axe")
    end
    t:eq(does("Before the fight: equip Test Axe (upgrade +5)"), "Before the fight: equip it (upgrade +5)", "an upgrade")
    t:eq(does("Put on your weapon: Test Axe"), "Put on your weapon", "the name after a colon: left out")
    t:eq(does("Put your weapon back"), "Put your weapon back", "a label without the name: all of it")
    t:eq(does("Use Test Axe"), nil, "Use: the tooltip says it all")
    t:eq(does("Eat: Test Axe"), nil, "Eat: the same")
    t:eq(does("Test Axe"), nil, "only the name: nothing left")
    t:eq(does("Well Fed in", { countdown = 5 }), nil, "a countdown's label isn't a sentence")
    t:eq(does("Why not", { reason = "Why not" }), nil, "said by its reason already")
    t:eq(BT.Does({ spell = "Track Humanoids", label = "Turn on Track Humanoids" }, nil), nil, "a spell's step: its reason, as before")
end)

ns:Register("test", "button tooltips: a ring to put on shows itself, and the press still doesn't use it", function(t)
    if UnitIsDeadOrGhost("player") then return end
    local X = ns.actions
    local step
    with(X, "Upgrades", function() return { { id = RING, link = "item:" .. RING, name = "Test Ring", diff = 0, equipLoc = "INVTYPE_FINGER" } } end, function()
        with(X, "SlotFor", function() return 12 end, function() step = ns:Get("action", "gear:upgrade").get({ fishing = false }) end)
    end)
    t:ok(step and step.type == "equip" and step.item == nil, "nothing for the press to use")
    t:eq(ns.buttonTip.ItemOf(step), RING, "the tooltip knows the ring")
end)

ns:Register("test", "click: a small icon's tooltip starts with its spell or item, or with the press: never an empty line", function(t)
    local X = ns.extraButtons
    local tt = fakeTip()
    X.FillPress(tt, { type = "sit", label = "Sit by the campfire" }, 2, 3)
    t:eq(tt.lines[1], "CTRL + button 3's key: Sit by the campfire", "a label only: the press and what it does, first")
    tt = fakeTip()
    X.FillPress(tt, { type = "equip", tipItem = RING, label = "Put your ring back" }, 1, 3)
    t:eq(tt.lines[1], "own:" .. RING, "an item: its own tooltip first")
    t:eq(tt.lines[2], " ", "parted from Flow's lines")
    t:eq(tt.lines[3], "SHIFT + button 3's key: Put your ring back", "then the press")
    -- The hover itself, on the game's tooltip.
    local keep = X.lastTip
    local ok, err = pcall(X.PressTip, UIParent, { type = "sit", label = "Sit by the campfire" }, 2, 3)
    GameTooltip:Hide()
    X.lastTip = keep
    t:ok(ok, "the hover ran" .. (ok and "" or (": " .. tostring(err))))
end)

ns:Register("test", "tooltips: rules only between lines (ns.itemTip.TidyRules)", function(t)
    local IT = ns.itemTip
    local function say(rows, above)
        local s = {}
        for _, r in ipairs(IT.TidyRules(rows, above)) do s[#s + 1] = r.rule and "-" or r[1] end
        return table.concat(s)
    end
    local R = { rule = true }
    t:eq(say({ R, { "a" }, R, R, { "b" }, R }), "a-b", "none first, none twice, none last")
    t:eq(say({ R, R, { "a" } }, true), "-a", "lines above it: one rule parts them")
    t:eq(say({ R }, true), "", "nothing under it: none")
    t:eq(say({}), "", "nothing at all")
end)
