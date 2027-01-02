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

-- (26.53.302) "Pointing at the small icon of a press shows only Flow's words": now the spell's own tooltip, then the press.
-- What a small icon's tooltip says, on button 2 with its key MB5 (key: another, "" for none).
local function press(mod, s, o)
    o = o or {}
    local BT, A = ns.buttonTip, ns.api
    local tt = fakeTip(o.empty)
    with(A, "SpellInfo", function(name) if not o.noSpell then return name, nil, nil, 9896 end end, function()
        with(A, "ItemInfo", function() return o.item or "Test Draught" end, function()
            with(ns.buttons, "KeyWord", function() return o.key or "MB5" end, function()
                with(ns.buffCycle, "TakesOff", function() return o.takes end, function() BT.FillPress(tt, 2, mod, s, o.click ~= false, o.full or false) end)
            end)
        end)
    end)
    return tt.lines
end
local RIP = { spell = "Rip", kind = "damage", unit = "target", reason = "Finisher: spends your combo points. Number 4 of your fight spells, best first" }
local function same(t, got, want, what)
    for i = 1, math.max(#got, #want) do t:eq(got[i], want[i], what .. ", line " .. i) end
end

ns:Register("test", "button tooltips: a small icon: the spell's own, the press by its key, why; the rest with Ctrl", function(t)
    local RULE, HINT = ns.itemTip.RULE, ns.itemTip.HINT
    same(t, press("shift", RIP), { "own:9896", RULE, "Shift + MB5", RIP.reason, HINT }, "Rip on Shift")
    with(ns.db, "buttonsModSwap", false, function()
        same(t, press("more", RIP, { full = true }), { "own:9896", RULE, "Ctrl + Shift + MB5", RIP.reason, "Click: cast it.",
            "Hold Ctrl + Shift: this icon is ringed green. In a fight it stays as it was at the pull." }, "with Ctrl")
        t:eq(count(press("shift", RIP, { full = true, click = false }), "Click"), 0, "only a picture: no click promised")
    end)
    with(ns.db, "buttonsModSwap", true, function()
        t:eq(count(press("alt", RIP, { full = true }), "Hold Alt: the big icon shows it."), 1, "with the big icon following")
    end)
    -- Who it goes on: once.
    local heal = { spell = "Rejuvenation", kind = "heal", unit = "auto", reason = "Your heal over time, on you" }
    same(t, press("ctrl", heal), { "own:9896", RULE, "Ctrl + MB5: on your friendly target, else you", "Your heal over time", HINT }, "a heal")
    heal.unit = "mouseover"
    t:eq(count(press("ctrl", heal, { full = true }), "Click: cast it, on "), 1, "over the icon the mouse is over nobody: who a click heals")
    local BT = ns.buttonTip
    t:eq(BT.ClickWords({ spell = "Regrowth", unit = "auto" }, true, nil), "Click: cast it.", "who it goes on is said above")
    t:eq(BT.ClickWords({ spell = "Regrowth", unit = "auto" }, true, "player"), "Click: cast it, on you.", "the game set not to cast on you by itself: a click is for you")
    t:eq(BT.ClickWords({ spell = "Regrowth", unit = "mouseover" }, true, nil), "Click: cast it, on your friendly target, else you.", "hover: not whoever is under the mouse")
    local lines = press("ctrl", { spell = "Regrowth", kind = "heal", unit = "target", reason = "Regrowth on your target" })
    t:ok(lines[3] == "Ctrl + MB5: on your target" and lines[4] == HINT, "a reason that says only that: left out")
    t:eq(press("shift", RIP, { takes = "Casting it takes you out of Bear Form." })[5], "Casting it takes you out of Bear Form.", "what it costs you, as its button says it")
    t:eq(press("shift", RIP, { key = "" })[3], "Shift + button 2's key", "no key yet: whose press it is")
end)

ns:Register("test", "button tooltips: a small icon with an item, or with nothing of its own: the name first, no line twice", function(t)
    local RULE, HINT = ns.itemTip.RULE, ns.itemTip.HINT
    local potion = { item = "item:" .. RING, kind = "emergency", reason = "Your healthstone or healing potion" }
    same(t, press("alt", potion), { "own:" .. RING, RULE, "Alt + MB5", potion.reason, HINT }, "a potion")
    t:eq(count(press("alt", potion, { full = true }), "Click: use it."), 1, "a click uses it")
    same(t, press("shift", { type = "equip", tipItem = RING, label = "Put your ring back" }), { "own:" .. RING, RULE, "Shift + MB5: Put your ring back", HINT }, "a ring to put on")
    -- Nothing drawn: Flow's words, the name first.
    same(t, press("shift", RIP, { empty = true }), { "Rip", "Shift + MB5", RIP.reason, HINT }, "the game drew nothing")
    same(t, press("shift", RIP, { noSpell = true }), { "Rip", "Shift + MB5", RIP.reason, HINT }, "a spell the game doesn't know")
    same(t, press("alt", potion, { empty = true }), { "Test Draught", "Alt + MB5", potion.reason, HINT }, "an item it hasn't loaded")
    same(t, press("ctrl", { type = "sit", label = "Sit by the campfire", reason = "Sit by the campfire" }), { "Sit by the campfire", "Ctrl + MB5", HINT }, "a label only, said once")
    with(ns.api, "ItemInfo", function() return nil end, function()
        t:ok(not ns.buttonTip.Name(potion):find("item:", 1, true), "never an item's number for its name")
    end)
    -- The item's own tooltip says "Hold Ctrl" itself: not again.
    local rows = ns.buttonTip.PressRows({ step = potion, mod = "alt", key = "MB5", b = 2, ownTip = true, hinted = true }, false)
    t:eq(rows[#rows][1], potion.reason, "the hint is there already")
    GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    GameTooltip:AddLine("Test Draught")
    GameTooltip:AddLine(HINT)
    t:ok(ns.buttonTip.Says(GameTooltip, HINT) and not ns.buttonTip.Says(GameTooltip, "Test"), "read from the tooltip, whole lines only")
    GameTooltip:Hide()
end)

-- The icons themselves, one of each button (a test stays short), as the mouse finds them: { button, press, icon, where its step is kept }.
local function smallIcons()
    local out = {}
    local ic = ns.careKeys._icons.more
    if ic then out[#out + 1] = { b = 2, mod = "more", f = ic, tip = ic, at = ic, key = "step", click = true } end
    local d = ns.rotation.icon and ns.rotation.icon.deck and ns.rotation.icon.deck[1]
    if d then
        local mod = ns.queue.ORDER[1]
        out[#out + 1] = { b = 1, mod = mod, f = d, tip = d, at = d, key = "entry" }
        local over = ns.clickSlots.buttons[mod]
        if over then out[#out + 1] = { b = 1, mod = mod, f = over, tip = d, at = d, key = "entry", click = true } end
    end
    for b, btn in pairs(ns.extraButtons._Buttons()) do
        if btn.presses and btn.presses[1] then
            out[#out + 1] = { b = b, mod = "shift", f = btn.presses[1], tip = btn.presses[1], at = btn, key = "flowSteps", list = true, click = true }
        end
    end
    return out
end
local ATTRS = { "type", "spell", "item", "unit", "target-slot" }
local function attrs(f)
    local out = {}
    for i, a in ipairs(ATTRS) do out[i] = tostring(f.GetAttribute and f:GetAttribute(a)) end
    return table.concat(out, " ")
end

ns:Register("test", "click: a small icon of every button shows the same tooltip, follows Ctrl, and what it casts stays", function(t)
    local BT = ns.buttonTip
    -- (What a change of form in a fight leaves on a press: FormFollow.lua.)
    local step = { spell = "Flow's Test Spell", unit = "target", kind = "damage", reason = ns.extraButtons.FORM_WORDS }
    local icons = smallIcons()
    if #icons == 0 then t:ok(true, "(no small icon built on this character)") return end
    for _, ic in ipairs(icons) do
        local what = "button " .. ic.b .. "'s " .. ic.mod
        local was, before = ic.at[ic.key], attrs(ic.f)
        ic.at[ic.key] = ic.list and { false, step } or step
        local head = BT.PressHead(ic.mod, ns.buttons.KeyWord(ic.b), ic.b)
        if t:runs(what .. ": the hover", ic.f:GetScript("OnEnter"), ic.f) then
            local said = BT.lastPress
            t:ok(said[1] == step.spell and said[2] == head and said[3] == step.reason, what .. ": name, press, why: " .. table.concat(said, " / "))
            t:eq(BT.owner, ic.tip, what .. ": it will follow Ctrl")
            t:eq(count(said, "Click"), 0, what .. ": an overview")
            with(ns.hands, "stand", { ctrl = true }, function() t:runs(what .. ": again with Ctrl", ic.tip:GetScript("OnEnter"), ic.tip) end)
            t:eq(count(BT.lastPress, "In a fight it stays"), 1, what .. ": the rest with Ctrl")
            if ic.click and ic.b > 1 then t:eq(count(BT.lastPress, "Click: cast it"), 1, what .. ": a click casts it") end
        end
        ic.at[ic.key] = was
        t:runs(what .. ": the mouse goes", ic.f:GetScript("OnLeave"), ic.f)
        t:eq(BT.owner, nil, what .. ": let go")
        t:eq(attrs(ic.f), before, what .. ": what it casts is as it was")
    end
    GameTooltip:Hide()
end)

ns:Register("test", "button tooltips: a press in Flow Buttons and a cooldown start with the spell's own", function(t)
    local V, CD = ns.buttonsView, ns.cooldowns
    with(V, "CellStep", function() return { spell = "Claw" } end, function()
        t:ok(V.CellTip(2, "shift")[1]:find(": Claw", 1, true), "alone it names the spell")
        t:ok(not V.CellTip(2, "shift", true)[1]:find("Claw", 1, true), "under the spell's own it doesn't again")
    end)
    local f, own = CreateFrame("Frame", nil, UIParent), nil
    f:Hide()
    with(ns.buttonTip, "Own", function(tt, s) own = s; tt:AddLine("own"); return true end, function()
        local got
        ns.TipOnHover(f, function(has) got = has; return { "Button 2, Shift" } end, function() return RIP end)
        t:runs("the hover", f:GetScript("OnEnter"), f)
        t:ok(own == RIP and got == true, "its step's own tooltip, and the lines are told")
        ns.TipOnHover(f, function(has) got = has; return { "Words" } end)
        t:runs("the hover, with no step", f:GetScript("OnEnter"), f)
        t:eq(got, false, "no step: only the words")
        f.spell, f.kind, own = "Dash", "on", nil
        t:runs("a cooldown", CD.Tip, f)
        t:eq(own and own.spell, "Dash", "its spell's own tooltip, by the same function")
    end)
    GameTooltip:Hide()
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
