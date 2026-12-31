-- Self-tests for Flow's Make buttons in a form that forbids crafting (26.53.90, Crafting/CraftForm.lua), and for the
-- words that say why a button makes fewer than the plan (CraftHint.lua H.NowWords). Same harness as Modules/Tests.lua.
--
-- "I clicked make 4, and it just kept telling me that I was shape-shifted, and it almost feels like it should just
-- break me out of that." No game function is stood in for: the form is F.stand's, the craft Flow's own H.Craft.

local _, ns = ...

local CLAMS, MEAT, SPICE = "Goblin Deviled Clams", 5504, 2692

-- Stands in for Flow's own functions while fn runs. list: { table, key, value, ... }
local function stand(list, fn)
    local was = {}
    for i = 1, #list, 3 do was[i] = rawget(list[i], list[i + 1]) list[i][list[i + 1]] = list[i + 2] end
    local ok, err = pcall(fn)
    for i = #list - 2, 1, -3 do list[i][list[i + 1]] = was[i] end
    if not ok then error(err, 0) end
end

ns:Register("test", "craft form: what a click on Make does, in a form and out of one", function(t)
    local F = ns.craftForm
    t:eq(F.Plan({}), "make", "no form: the plain craft")
    t:eq(F.Plan({ form = "Cat Form", refuses = true }), "leave", "in a form that forbids it: out of it first")
    t:eq(F.Plan({ form = "Cat Form", refuses = false }), "make", "a bandage: made in the form")
    t:eq(F.Plan({ form = "Cat Form", refuses = true, fight = true }), "make", "in a fight nothing changes")
    t:eq(F.Plan({ form = "Travel Form", refuses = true, mounted = true }), "make", "mounted: the game's to say")
    t:eq(F.Plan({ form = "Travel Form", refuses = true, air = true }), "make", "in the air: never out of the form")
    t:eq(F.Plan({ form = "Cat Form", refuses = true, moving = true }), "make", "running: not out of the form for a craft that can't start")
    t:eq(F.Plan({ form = "Cat Form", refuses = true, needs = "Cooking Fire" }), "station", "no fire: not out of the form for nothing")
    t:eq(F.Plan({ form = "Cat Form", refuses = true, stuck = true }), "stuck", "neither way got you out")
    t:eq(F.Words("make", "Cat Form", "Make 4"), nil, "nothing to say about a plain craft")
    t:eq(F.Words("station", "Cat Form", "Make 4", "Cooking Fire"), "This needs: Cooking Fire.", "what's missing")
    t:eq(F.After(true, "Travel Form", "Make 4"), "You're out of Travel Form. Press Make 4.", "one line for the second press")
end)

ns:Register("test", "craft form: which recipes a form forbids goes by what the game did", function(t)
    local F = ns.craftForm
    t:ok(F.Refuses("Cat Form", nil, "Cooking"), "cooking, never seen in a form")
    t:ok(not F.Refuses("Cat Form", nil, "First Aid"), "a bandage: seen made in three forms")
    t:ok(not F.Refuses(nil, nil, "Cooking"), "no form")
    t:ok(not F.Refuses("Cat Form", { keep = { ["Cat Form"] = true } }, "Cooking"), "seen made in this form")
    t:ok(not F.Refuses("Bear Form", { keep = { ["Cat Form"] = true } }, "Leatherworking"), "seen made in another form")
    t:ok(F.Refuses("Bear Form", { no = { ["Cat Form"] = true } }, "First Aid"), "seen refused in another form")
    t:ok(F.Refuses("Travel Form", { out = { ["Travel Form"] = true }, keep = { ["Cat Form"] = true } }, "Cooking"), "this form's own record first")
    -- Which forms: the game's numbers, or the name.
    t:ok(F.IsShape(1) and F.IsShape(3) and F.IsShape(31) and F.IsShape(16), "Cat, Travel, Moonkin, Ghost Wolf")
    t:ok(not F.IsShape(28, "Shadowform") and not F.IsShape(30, "Stealth") and not F.IsShape(17, "Battle Stance"), "Shadowform, stealth and stances are none")
    -- Refused after all: remembered, so the next click leaves the form.
    local store = {}
    t:ok(F.Learn("Wool Bandage", "Cat Form", "in a form", "in a form", store), "the game's words for it: news")
    t:ok(F.Refuses("Cat Form", store["Wool Bandage"], "First Aid"), "and from then on it counts")
    t:ok(not F.Learn("Wool Bandage", "Cat Form", "something else", "in a form", store), "another error teaches nothing")
end)

-- The Make button's own click, as the secure button over it gives it: a press, then the release.
ns:Register("test", "click: craft form: Make leaves the form on the press and makes it on the release", function(t)
    if InCombatLockdown() then return end   -- (a secure button is set up here)
    local F, H, FS = ns.craftForm, ns.craftHint, ns.formSpells
    local p, b = H.Panel(), F.Overlay()
    local goal, now, prof, link = p.goal, p.makeNow, p.prof, b.link
    local made, said, later = {}, {}, nil
    local function press() b.link = p.btn b:GetScript("PreClick")(b, "LeftButton", true) end
    local function release() b:GetScript("PostClick")(b, "LeftButton", false) end
    p.goal, p.makeNow, p.prof = { recipe = CLAMS, makeCount = 7 }, 4, "Cooking"
    local ok, err = pcall(stand, { H, "Craft", function(r, n) made[#made + 1] = r .. " " .. n return true end, H, "Refresh", function() end,
        F, "Needs", function() return nil end, F, "Usable", function() return nil end, FS, "Store", function() return {} end,
        ns.perf, "Later", function(_, fn) later = fn end, ns, "Print", function(_, s) said[#said + 1] = s end }, function()
        -- One click: the form went between the press and the release.
        F.stand = { form = "Cat Form" }
        press()
        t:eq(b:GetAttribute("*type1"), "spell", "the press casts a spell")
        t:eq(b:GetAttribute("spell"), "Cat Form", "the form's own")
        t:eq(#made, 0, "nothing made yet")
        F.stand = F.NOTHING
        release()
        t:eq(table.concat(made, ","), CLAMS .. " 4", "the release makes them")
        t:eq(F.Said(CLAMS), nil, "nothing to say")
        t:ok(F.log[1].sent, "the diagnostics know it was one click")
        -- The form went late: nothing sent to be refused, one line, and the next click makes them.
        F.stand = { form = "Travel Form" }
        press() release()
        t:eq(#made, 1, "still in the form: not sent")
        press()
        t:eq(b:GetAttribute("*type1"), nil, "a second press at once doesn't cast the form again")
        release()
        t:eq(#made, 1, "and still sends nothing")
        F.stand = F.NOTHING
        F.Gone()
        t:eq(F.Said(CLAMS), "You're out of Travel Form. Press " .. tostring(p.btn:GetText()) .. ".", "the box says to press again")
        press()
        t:eq(b:GetAttribute("*type1"), nil, "out of the form: the press does nothing of the game's")
        release()
        t:eq(#made, 2, "the second click makes them")
        -- The form stays: the other way, then Flow says so and stops trying.
        F.stand = { form = "Cat Form" }
        press() release() later()
        t:ok((F.Said(CLAMS) or ""):find("Still in Cat Form", 1, true), "it says so")
        press()
        t:eq(b:GetAttribute("*type1"), "cancelaura", "the next press goes the other way")
        release() later()
        press()
        t:eq(b:GetAttribute("*type1"), nil, "neither worked: not tried again")
        release()
        t:ok((said[#said] or ""):find("Leave it yourself", 1, true), "and you're told")
        t:eq(#made, 2, "nothing was sent in the form")
        -- Running, or in a bandage's case, the click is the plain one.
        F.way, F.stand = 1, { form = "Cat Form", moving = true }
        press()
        t:eq(b:GetAttribute("*type1"), nil, "running: you keep your form")
        release()
        t:eq(#made, 3, "and the game says what's in the way")
    end)
    p.goal, p.makeNow, p.prof, b.link = goal, now, prof, link
    b:SetAttribute("*type1", nil) b:SetAttribute("spell", nil)
    if not ok then error(err, 0) end
end)

ns:Register("test", "craft form: the key leaves the form, and Flow Batch keeps its tick", function(t)
    local F, B, FS = ns.craftForm, ns.craftBatch, ns.formSpells
    local picks, made = B.picks, 0
    local ok, err = pcall(stand, { FS, "Store", function() return {} end, F, "Needs", function() return nil end, B, "Busy", function() return false end,
        ns, "Print", function() end, B, "Refresh", function() end, ns.craftHint, "Refresh", function() end }, function()
        t:eq(F.KeyStep(CLAMS, "Cooking", "make them"), nil, "no form: the key presses Make")
        F.stand = { form = "Cat Form" }
        local s = F.KeyStep(CLAMS, "Cooking", "make them") or {}
        t:eq(s.type, "spell", "in a form the key casts")
        t:eq(s.spell, "Cat Form", "the form's own spell")
        t:eq(s.label, "Leave Cat Form to make them", "and says why")
        t:eq(F.KeyStep("Wool Bandage", "First Aid", "make them"), nil, "a bandage is made in the form")
        B.Frame()
        B.picks = { [CLAMS] = "all" }
        local rows = { { recipe = CLAMS, count = 4 } }
        t:eq(B.MakeNext(rows, function() made = made + 1 return true end, "Cooking"), false, "Flow Batch in the form: not sent")
        t:eq(B.picks[CLAMS], "all", "still ticked")
        F.stand = F.NOTHING
        t:ok(B.MakeNext(rows, function() made = made + 1 return true end, "Cooking"), "out of it: made")
        t:eq(made, 1, "once")
    end)
    B.picks = picks
    if not ok then error(err, 0) end
end)

ns:Register("test", "crafting: Make 4 under \"make 7\" says why", function(t)
    local H = ns.craftHint
    local g = { recipe = CLAMS, reagents = { [MEAT] = 1, [SPICE] = 1 } }
    local function words(bags, bank, sold, left)
        local out
        stand({ H, "_itemName", function(id) return id == MEAT and "Tangy Clam Meat" or "Hot Spices" end }, function()
            local _, now, holds = H.MaterialLines(g, left or 7, function(id) return bags[id] or 0 end, function(id) return bank[id] or 0 end)
            out = H.NowWords(now, left or 7, holds, function(id) return id == sold end)
        end)
        return out
    end
    t:eq(words({ [MEAT] = 4, [SPICE] = 7 }, { [MEAT] = 3 }), "4 now; 3 more Tangy Clam Meat are in your bank.", "the player's own case")
    t:eq(words({ [MEAT] = 6, [SPICE] = 7 }, { [MEAT] = 1 }), "6 now; 1 more Tangy Clam Meat is in your bank.", "one")
    t:eq(words({ [MEAT] = 7, [SPICE] = 4 }, {}, SPICE), "4 now; buy 3 more Hot Spices from a vendor.", "a vendor sells it")
    t:eq(words({ [MEAT] = 4, [SPICE] = 7 }, {}), "4 now; 3 more Tangy Clam Meat still to get.", "missing altogether")
    t:eq(words({ [MEAT] = 4, [SPICE] = 7 }, { [MEAT] = 1 }), "4 now; 1 more Tangy Clam Meat is in your bank, 2 still to get.", "some of each")
    t:eq(words({ [MEAT] = 2, [SPICE] = 4 }, { [MEAT] = 5 }), "2 now; 5 more Tangy Clam Meat are in your bank (all below).", "two short: the one that stops you first")
    t:eq(words({ [MEAT] = 7, [SPICE] = 7 }, {}), nil, "all of them: nothing to explain")
    t:eq(words({ [SPICE] = 7 }, { [MEAT] = 7 }), nil, "none yet: the box's own words say so")
end)
