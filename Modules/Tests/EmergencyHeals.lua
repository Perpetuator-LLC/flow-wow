-------------------------------------------------------------------------------
-- Flow - Tests/EmergencyHeals.lua
-- (26.52.117) Emergency heals on the Heal button: a form's own on its key, the potion where nothing can be cast.
--   "In bear form tanking ... Frenzied Regeneration should show up as one of my heals in that mode." EmergencyHeals.lua.
-------------------------------------------------------------------------------
local _, ns = ...

local FR = "Frenzied Regeneration"
local ITEM = { healthstone = 5512, potion = 929, bandage = 6450 }
local NAME = { ["item:5512"] = "healthstone", ["item:929"] = "potion", ["item:6450"] = "bandage" }
local function set(...) local o = {} for _, v in ipairs({ ... }) do o[v] = true end return o end
-- Button 1 fights, button 3 heals. pins: presses of button 3 you chose.
local function buttons(pins)
    return { { b = 1, kinds = set("attack", "utility"), fights = true, keyHeld = true },
        { b = 3, kinds = set("heal", "emergency", "rez"), only = true, pinned = pins, pinWhy = pins and { key = "yours", more = "yours" } or nil } }
end
local DRUID = { quick = "Rejuvenation", hots = { "Rejuvenation", "Regrowth" }, heals = { "Healing Touch" }, res = { "Rebirth", "Revive" } }
local PALADIN = { quick = "Flash of Light", heals = { "Holy Light", "Word of Glory" }, res = { "Redemption" }, save = { "Lay on Hands" } }
local WARRIOR = { save = { "Last Stand" } }
-- What the plan would offer. o: { fight, form (your form's own heal shows), noSeed, items = { "healthstone", ... } }
local function offered(who, o)
    local EH, out = ns.emergencyHeals, {}
    local function add(step, kind, score, more)
        local c = { step = step, kind = kind, score = score }
        for k, v in pairs(more or {}) do c[k] = v end
        out[#out + 1] = c
    end
    if o.form then add(EH.SpellStep(FR, o.form), "emergency", 96, { formHeal = true }) end
    local seen = {}
    local function heal(s, score) if s and not seen[s] then seen[s] = true; add({ spell = s, kind = "heal", unit = "auto" }, "heal", score) end end
    heal(who.quick, 95)
    for i, s in ipairs(who.hots or {}) do heal(s, 90 - i) end
    for i, s in ipairs(who.heals or {}) do heal(s, 85 - i) end
    for _, s in ipairs(who.save or {}) do add(EH.SpellStep(s), "emergency", 80.9, { rare = true }) end
    for i, what in ipairs(o.items or {}) do add(EH.ItemStep({ item = "item:" .. ITEM[what], what = what }), "emergency", 81 - i, { rare = true, spare = true }) end
    for _, s in ipairs(who.res or {}) do
        if not (o.fight and s ~= "Rebirth") and not (o.noSeed and s == "Rebirth") then add({ spell = s, kind = "rez" }, "rez", s == "Rebirth" and 70 or 40, { rare = true }) end
    end
    return out
end
local function row(who, o, pins)
    local BP, EH = ns.buttonPlan, ns.emergencyHeals
    local list = buttons(pins)
    local steady = BP.SteadyHomes(BP.SteadyCands(who), list)
    local homes, cands, now = EH.Place({ homes = steady, cands = offered(who, o), buttons = list, fight = o.fight,
        noFight = function(s) return s == "Revive" or s == "Redemption" end, lacks = function(s) return o.noSeed and s == "Rebirth" or false end })
    local plan = BP.Allocate(cands, list, {}, homes, o.fight)
    local out = {}
    for _, slot in ipairs({ "key", "shift", "ctrl", "alt", "more" }) do
        local s = plan[3][slot]
        out[#out + 1] = s and (s.spell or NAME[s.item]) or "-"
    end
    return table.concat(out, ", "), now
end

ns:Register("test", "emergency heals: Frenzied Regeneration on the Heal button's key in Bear Form, the other heals where they were", function(t)
    local all = { "healthstone", "potion", "bandage" }
    t:eq(row(DRUID, { fight = true }), "Rejuvenation, Regrowth, Healing Touch, Rebirth, -", "no form")
    t:eq(row(DRUID, { fight = true, form = "Bear Form" }), FR .. ", Regrowth, Healing Touch, Rebirth, -", "Bear Form")
    t:eq(row(DRUID, { form = "Dire Bear Form" }), FR .. ", Regrowth, Healing Touch, Rebirth, Revive", "Dire Bear Form, out of a fight")
    t:eq(row(DRUID, { fight = true, form = "Bear Form", items = { "potion", "bandage" }, noSeed = true }), FR .. ", Regrowth, Healing Touch, bandage, potion",
        "with a potion and bandages, and no seed for Rebirth: every press can be used")
    t:eq(row(DRUID, { fight = true, items = { "potion", "bandage" }, noSeed = true }), "Rejuvenation, Regrowth, Healing Touch, bandage, potion", "the same presses in no form")
    t:eq(row(DRUID, { fight = true, items = all, noSeed = true }), "Rejuvenation, Regrowth, Healing Touch, potion, healthstone", "the healthstone first; with no press left the bandage isn't shown")
    t:eq(row(DRUID, { fight = true, items = all }), "Rejuvenation, Regrowth, Healing Touch, Rebirth, healthstone", "Rebirth can be cast: it keeps its press")
    t:eq(row(DRUID, { items = all }), "Rejuvenation, Regrowth, Healing Touch, Rebirth, Revive", "out of a fight Revive has its press")
    t:eq(row(DRUID, { items = { "potion", "bandage" }, noSeed = true }), "Rejuvenation, Regrowth, Healing Touch, bandage, Revive", "and the bandage already stands where the fight has it")
end)

ns:Register("test", "emergency heals: a press you chose is never taken", function(t)
    local tranq = { spell = "Tranquility" }
    t:eq(row(DRUID, { fight = true, form = "Bear Form", items = { "potion" } }, { key = tranq }), "Tranquility, Regrowth, Healing Touch, Rebirth, potion", "your key in Bear Form")
    t:eq(row(DRUID, { fight = true, items = { "potion" } }, { more = tranq }), "Rejuvenation, Regrowth, Healing Touch, Rebirth, Tranquility", "your Ctrl + Shift: the potion waits")
end)

ns:Register("test", "emergency heals: a class without forms", function(t)
    t:eq(row(PALADIN, { fight = true, items = { "potion", "bandage" } }), "Flash of Light, Holy Light, Word of Glory, potion, Lay on Hands", "a paladin: Lay on Hands has a press, the potion Redemption's")
    t:eq(row(PALADIN, { items = { "potion" } }), "Flash of Light, Holy Light, Word of Glory, Redemption, Lay on Hands", "out of a fight")
    t:eq(row(WARRIOR, { fight = true, items = { "healthstone", "potion", "bandage" } }), "healthstone, -, bandage, Last Stand, potion", "no heals of your own: the healthstone is on the key")
    -- Each class's spells come from the registry.
    local EH = ns.emergencyHeals
    local own, class = EH.Split(ns:Each("emergencyHeal"), function(s) return s == "Lay on Hands" end, nil)
    t:ok(own == nil and class[1] == "Lay on Hands" and #class == 1, "a paladin's")
    own, class = EH.Split(ns:Each("emergencyHeal"), function(s) return s == FR end, "Cat Form")
    t:ok(own == nil and #class == 0, "a cat has none")
    t:eq((EH.Split(ns:Each("emergencyHeal"), function(s) return s == FR end, "Dire Bear Form")), FR, "a bear has")
end)

ns:Register("test", "emergency heals: the Heal button's key follows your form in a fight, and gives back what it had", function(t)
    local FF, EH, X = ns.formFollow, ns.emergencyHeals, ns.extraButtons
    local function press(at) return { at = at, GetAttribute = function(_, n) return at[n] end, SetAttribute = function(_, n, v) at[n] = v end } end
    local keep = EH.now
    EH.now = { b = 3, keyStep = { spell = "Rejuvenation", kind = "heal", unit = "player" }, at = {} }
    local ok, err = pcall(function()
        -- Pulled in form 1 (Bear), 3 (Cat) or none (0): the same three answers.
        for _, pulled in ipairs({ 1, 3, 0 }) do
            local start = pulled == 1 and { { spell = FR, unit = "player" }, { spell = "Regrowth" } } or { { spell = "Rejuvenation", unit = "player" }, { spell = "Regrowth" } }
            local three, head, refs = press({}), press({}), {}
            for name, v in pairs(X.Attrs(start, function(s) return s.unit end, "")) do three.at[name] = v or nil end
            local n = 0
            for _, tg in ipairs(FF.TargetsOf(3, three, nil, "extra")) do
                if tg.slot == "key" then
                    n = n + 1
                    refs["f" .. n] = three
                    head.at["pre" .. n], head.at["suf" .. n] = tg.pre, tg.suf
                    local now = FF.Held(tg, function(a) return three.at[a] end)
                    for state, key in pairs({ [1] = FR, [3] = "Rejuvenation", [0] = "Rejuvenation" }) do
                        local step = { spell = key, unit = "player" }
                        head.at["s" .. n .. "-" .. state], head.at["u" .. n .. "-" .. state] = FF.Entry({ [3] = { key = { step = step } } }, 3, "key", now, state == pulled)
                    end
                end
            end
            head.at.count = n
            head.GetFrameRef = function(_, name) return refs[name] end
            local fn = loadstring("local self, newstate, PlayerInCombat = ...\n" .. FF.SNIPPET)
            for _, s in ipairs({ 1, 3, 1, 0 }) do
                fn(head, s, function() return true end)
                t:eq(X.AttrStepOf(function(a) return three.at[a] end).spell, s == 1 and FR or "Rejuvenation", "pulled in form " .. pulled .. ", now in form " .. s)
                t:eq(X.PressStepOf(function(a) return three.at[a] end, 1).spell, "Regrowth", "Shift stays")
            end
        end
        -- The other form's row, as Flow Buttons shows it and the handler is given it.
        local r = EH.RowIn(3, { key = EH.SpellStep(FR, "Bear Form"), shift = { spell = "Regrowth" } }, "Cat Form")
        t:ok(r.key.spell == "Rejuvenation" and r.shift.spell == "Regrowth", "Bear to Cat: Rejuvenation is back")
        t:eq(EH.RowIn(2, { key = { spell = "Rip" } }, "Bear Form").key.spell, "Rip", "another button's row is left alone")
    end)
    EH.now = keep
    t:ok(ok, tostring(err))
end)

ns:Register("test", "emergency heals: the potion you carry is offered whatever your second key does", function(t)
    -- It was set on button 1's Alt only, and cleared once your heals had moved to another key: on no button at all.
    local EH, BP = ns.emergencyHeals, ns.buttonPlan
    local keep = EH.Carried
    EH.Carried = function() return { { item = "item:929", what = "potion" }, { item = "item:6450", what = "bandage" } } end
    local ok, err = pcall(function()
        for _, fight in ipairs({ true, false }) do
            local n = 0
            for _, c in ipairs(BP.Candidates(fight)) do if c.spare then n = n + 1 end end
            t:eq(n, 2, fight and "in a fight" or "out of one")
        end
    end)
    EH.Carried = keep
    BP.Invalidate()
    t:ok(ok, tostring(err))
    t:runs("the diagnostics' lines", EH.Lines)
end)

ns:Register("test", "emergency heals: what the game lets a form use is written down", function(t)
    local EH, s = ns.emergencyHeals, {}
    EH.Note(s, "Bear Form", "potion", "usable", false)
    EH.Note(s, "Bear Form", "potion", "refused", "Can't do that")
    EH.Note(s, "Bear Form", "potion", "refused", "Can't do that")
    EH.Note(s, nil, "potion", "used")
    t:eq(EH.FormText("potion", s["Bear Form"].potion), "potion: the game calls it not usable; used 0 time(s), refused 2 (\"Can't do that\")", "refused")
    t:eq(s["no form"].potion.used, 1, "used in no form")
end)

ns:Register("test", "click: the tick \"Emergency heals you carry\" in the Heal job's options", function(t)
    local r = ns.db.rotation
    local keep, row1 = r.emergencyItems, nil
    for _, item in ipairs(ns.buttons.HealOptions(3)) do if item.text == "Emergency heals you carry" then row1 = item end end
    t:ok(row1 ~= nil, "it's there")
    if row1 then
        r.emergencyItems = false
        t:eq(#ns.emergencyHeals.Carried(), 0, "off: none of them is offered")
        r.emergencyItems = nil
        t:runs("clicked", row1.func)
        t:eq(r.emergencyItems, false, "a click turns it off")
    end
    r.emergencyItems = keep
    ns.buttonPlan.Invalidate()
end)
