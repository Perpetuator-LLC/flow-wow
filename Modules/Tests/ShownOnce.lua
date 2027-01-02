-- Self-tests for 26.53.315's one spell, one picture (Modules/Rotation/ShownOnce.lua). Same harness as Modules/Tests.lua.
--   "now I have War Stomp twice, and then many of the times I will have multiple fairy fires that I can cast here."

local _, ns = ...
local with = ns.tests.With
local SO = ns.shownOnce

-- What's put away of these faces, in words: "4:alt>4 1:ctrl>1".
local function away(cells, held, mine)
    local out = {}
    for id, b in pairs(SO.Doubles(cells, held, function(b, slot) return mine ~= nil and mine[b .. ":" .. slot] == true end)) do out[#out + 1] = id .. ">" .. b end
    table.sort(out)
    return table.concat(out, " ")
end
-- Rows of names by button, in the order key, Shift, Ctrl, Alt, Ctrl + Shift ("-": nothing), as faces.
local function faces(rows)
    local out = {}
    for b = 1, 4 do
        local i = 0
        for name in (rows[b] or ""):gmatch("[^,]+") do
            i = i + 1
            if name ~= "-" then out[#out + 1] = { b = b, slot = SO.SLOTS[i], id = name } end
        end
    end
    return out
end

ns:Register("test", "shown once: a spell on a key isn't shown again on a press", function(t)
    t:eq(away(faces{ "Claw,Rake,Faerie Fire,Dash", "Ferocious Bite,Rip" }), "", "a cat's fight: each once, nothing put away")
    t:eq(away(faces{ "Faerie Fire,Rake,Faerie Fire,Dash" }), "1:ctrl>1", "Flow's pick and its own press")
    t:eq(away(faces{ "Wrath", "War Stomp,War Stomp,Barkskin" }), "2:shift>2", "out of your form: a key lent its first press's spell")
    t:eq(away(faces{ [4] = "Thorns,Remove Curse,Abolish Poison,Thorns,Mark of the Wild" }), "4:alt>4", "a buff that's off")
    t:eq(away(faces{ "War Stomp", "Starfire,War Stomp" }), "2:shift>1", "another button's key")
    t:eq(away(faces{ "Claw,item:5", [3] = "Regrowth,Shred,item:5" }), "3:ctrl>1", "two presses of one thing: the first")
end)

ns:Register("test", "shown once: held, your own choice, and nothing on the key", function(t)
    local buffs = faces{ [4] = "Thorns,-,-,Thorns,Mark of the Wild" }
    t:eq(away(buffs, "alt"), "", "its modifier held: its picture is back")
    t:eq(away(buffs, "shift"), "4:alt>4", "another held: not")
    t:eq(away(buffs, nil, { ["4:alt"] = true }), "", "a press you gave it: stays")
    t:eq(away(faces{ "Claw,Rake", [3] = "Regrowth,Rake" }, nil, { ["3:shift"] = true }), "1:shift>3", "two presses, one of them yours: yours is shown")
    t:eq(away(faces{ [4] = "-,-,-,Thorns" }), "", "nothing due: on its press")
end)

-- The planner's own rows of made-up spells, as faces.
local function planned(plan)
    local cells = {}
    for b = 1, 4 do
        for _, slot in ipairs(SO.SLOTS) do
            local s = plan[b] and plan[b][slot]
            if s then cells[#cells + 1] = { b = b, slot = slot, id = s.spell or s.item } end
        end
    end
    return cells
end
ns:Register("test", "shown once: a druid's buttons in each form and out of them, as the planner lays them", function(t)
    local BP = ns.buttonPlan
    local function c(spell, kind, score, more)
        local out = { step = { spell = spell, kind = kind }, kind = kind, score = score }
        for k, v in pairs(more or {}) do out[k] = v end
        return out
    end
    local forms = {
        ["Cat Form"] = { c("Claw", "damage", 100), c("Rake", "damage", 99), c("Ferocious Bite", "damage", 98) },
        ["Dire Bear Form"] = { c("Maul", "damage", 100), c("Swipe", "damage", 99) },
        ["Travel Form"] = { c("War Stomp", "utility", 60) },
        ["no form"] = { c("Wrath", "damage", 100), c("Moonfire", "damage", 99), c("Faerie Fire", "damage", 98), c("War Stomp", "utility", 60) },
    }
    local twice = 0
    for form, cands in pairs(forms) do
        for _, due in ipairs({ false, true }) do
            local list = { c("Mark of the Wild", "buff", 19, { keyDefault = not due or nil }), c("Thorns", "buff", 80, { now = due and "soft" or nil, due = due or nil }),
                c("Remove Curse", "dispel", 60), c("Regrowth", "heal", 70) }
            for _, x in ipairs(cands) do list[#list + 1] = x end
            local fights = BP.KindsOf({ "fight" })
            local pick = cands[#cands].step   -- (Flow's pick on button 1's key)
            local plan = BP.Allocate(list, { { b = 1, kinds = fights, fights = true, keyHeld = true, keyRepeat = true, pinned = { key = pick, ctrl = pick } },
                { b = 2, kinds = fights, fights = true }, { b = 3, kinds = BP.KindsOf({ "heal" }) }, { b = 4, kinds = BP.KindsOf({ "buffs", "cures" }) } }, {}, {})
            local cells = planned(plan)
            local gone, n = SO.Doubles(cells), {}
            for _, x in ipairs(cells) do
                if gone[x.b .. ":" .. x.slot] then twice = twice + 1 else n[x.id] = (n[x.id] or 0) + 1 end
            end
            for id, k in pairs(n) do t:eq(k, 1, form .. (due and ", Thorns off: " or ": ") .. id) end
        end
    end
    t:ok(twice >= 8, "and the planner does lay some twice, each on a key and its press: " .. twice)
end)

ns:Register("test", "shown once: your own plan shows no spell twice, in a fight and out of one", function(t)
    local BP, P = ns.buttonPlan, ns.buttonPins
    for _, fight in ipairs({ false, true }) do
        local ok, plan = pcall(BP.Plan, fight)
        t:ok(ok, "a plan " .. tostring(ok or plan))
        local cells = {}
        for b, row in pairs(ok and plan or {}) do
            for _, slot in ipairs(SO.SLOTS) do
                if BP.Id(row[slot]) then cells[#cells + 1] = { b = b, slot = slot, id = tostring(row[slot].spell or row[slot].item) } end
            end
        end
        local function mine(b, slot) return P.Now(b, slot, fight) ~= nil end
        local gone, seen = SO.Doubles(cells, nil, mine), {}
        for _, c in ipairs(cells) do
            if not gone[c.b .. ":" .. c.slot] and c.slot ~= "key" and not mine(c.b, c.slot) then
                t:ok(not seen[c.id], c.id .. " is shown once (button " .. c.b .. " " .. c.slot .. ")")
            end
            if not gone[c.b .. ":" .. c.slot] then seen[c.id] = true end
        end
    end
end)

ns:Register("test", "shown once: a put-away press is a faint place, quiet, and says why", function(t)
    local EP = ns.emptyPress
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(20, 20)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.timer = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    local s = { spell = "Thorns", kind = "buff", unit = "player" }
    EP.Place(f, false)
    ns.PaintPower(f, s)
    t:eq(f.faceId, "Thorns", "what it stands for is noted")
    EP.Twice(f, 4)
    t:ok(f.flowHole:IsShown() and not f.tex:IsShown(), "put away: faint, no picture")
    EP.Place(f, false)
    t:ok(not f.tex:IsShown(), "painted again: still put away")
    f.timer:SetText("")
    ns.PaintStatus(f.tex, f.timer, s, GetTime())
    t:ok(f.faceSpell == nil and f.faceId == "Thorns", "no cast bar or sparks on it, and it still stands for its spell")
    EP.Twice(f, nil)
    t:ok(f.tex:IsShown() and not f.flowHole:IsShown(), "the key is done with it: its picture again")
    EP.Twice(f, 4)
    EP.Place(f, true)
    EP.Twice(f, nil)
    t:ok(not f.tex:IsShown(), "emptied meanwhile: an empty place")
    f:Hide()
    t:ok(SO.Words(4):find("button 4", 1, true) and SO.Words(4):find("still casts", 1, true), "its tooltip: " .. SO.Words(4))
    local rows = ns.buttonTip.PressRows({ step = s, mod = "alt", b = 4, key = "F", twice = 4 }, false)
    local said = false
    for _, r in ipairs(rows) do if r[1] == SO.Words(4) then said = true end end
    t:ok(said, "and it's a line there")
end)

ns:Register("test", "shown once: advice on another of your buttons has no second picture in button 1's corner", function(t)
    local FM, E = ns.fightMark, ns.rotation
    with(ns.shownOnce, "CellOf", function(id) return id == "War Stomp" and { b = 2, slot = "ctrl", spell = id } or nil end, function()
        with(FM, "On", function() return true end, function()
            with(ns.fightOrder, "On", function() return true end, function()
                t:ok(FM.Has("War Stomp"), "on button 2's Ctrl: the sparks are there, not the corner")
                t:ok(not FM.Has("Moonfire"), "on none of them: the corner shows it")
            end)
        end)
        with(FM, "On", function() return false end, function() t:ok(not FM.Has("War Stomp"), "sparks turned off: the corner, as before") end)
    end)
    with(E, "advice", { spell = "Regrowth", kind = "heal" }, function()
        t:ok(FM.Advised("Regrowth") and not FM.Advised("Claw"), "what the key can't do")
    end)
end)

ns:Register("test", "shown once: your buttons as they are now", function(t)
    t:runs("painted", SO.Paint)
    for id in pairs(SO.now) do
        local f = ns.fightMark.Faces()[id]
        t:ok(f and f.flowTwice and not f.tex:IsShown(), id .. " is faint")
    end
    t:ok(#SO.Lines() == 1, "its diagnostics line")
    for _, f in pairs(ns.fightMark.Faces()) do if f.flowTwice then ns.emptyPress.Twice(f, nil) end end
end)
