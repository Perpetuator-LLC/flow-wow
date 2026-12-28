-------------------------------------------------------------------------------
-- Flow Missing Buffs (26.52.113): a buff that's off is on your screen until it's on again.
--
-- "I'm not getting any of my flow buttons to show me to buff myself when my buffs fall off. Like, there's no
-- indicator." The buttons offer a buff only when a press is right (not prowling, not with an enemy targeted from Cat
-- Form, not in Travel Form), go away when nobody presses them, and give their key to a step out in the world. Those are
-- rules for a PRESS, and each was a player's wish. But the button was also the only thing that said a buff was missing,
-- so every one of those rules hid the fact as well. Here the fact has a place of its own: a row of small icons by the
-- button that casts your buffs, once a second, out of a fight only:
--   yours     each buff your rotation keeps up that's off or about to run out, with the press that casts it
--   group     each of your buffs someone near you in your group lacks, with their name
--   items     food that makes you Well Fed, an elixir, scroll or other buff item, a stone for your weapon: what you carry
--             and don't have on (not in a city or an inn, where it would only run down)
-- A buff on a key you can see isn't shown twice. They cast nothing and take no clicks; they go in a fight.
-- Nothing here changes what a button offers. The diagnostics ("your buffs") say for each one since when it's off, since
-- when it's shown, and the ONE reason it isn't on a key.
--
-- For any class: a rotation says when a buff is missing apart from why a press must wait (E.KeepRule, Engine.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local E, A = ns.rotation, ns.api
local W = {}
ns.buffWatch = W

W.NAME = "Flow Missing Buffs"
W.EVERY = 1        -- seconds between two looks
W.MAX = 6          -- faces at most; the last says how many more
W.SIZE, W.GAP = 26, 8
W.PEOPLE = 5       -- group members read each second (a raid takes turns)
W.LOG = 12         -- changes kept for the diagnostics

-------------------------------------------------------------------------------
-- What's missing (pure: what's read is handed in)
-------------------------------------------------------------------------------
-- rows: BB.BuffRows' (spell, known, on, left, missing, held, ready).
function W.Yours(rows)
    local out = {}
    for _, r in ipairs(rows or {}) do
        if r.known and r.missing then
            out[#out + 1] = { id = "own:" .. r.spell, kind = "own", spell = r.spell, held = r.held, ready = r.ready,
                              left = r.on and r.left and r.left < 1e6 and r.left or nil }
        end
    end
    return out
end
-- list: the class's groupBuffs; lacks: { { rule, name } }; held: words why the key can't now (nil: it can).
-- One entry a spell, with who lacks it.
function W.Group(list, lacks, held)
    local out, bySpell = {}, {}
    for _, rule in ipairs(list or {}) do
        for _, l in ipairs(lacks or {}) do
            if l.rule == rule then
                local e = bySpell[rule.spell]
                if not e then
                    e = { id = "group:" .. rule.spell, kind = "group", spell = rule.spell, held = held, who = {}, ready = true }
                    bySpell[rule.spell] = e
                    out[#out + 1] = e
                end
                e.who[#e.who + 1] = l.name
            end
        end
    end
    return out
end
-- missing: BI.MissingOf's; foodLeft: seconds of Well Fed left (nil: off); moving; killing: a fight near.
function W.Items(missing, foodLeft, moving, killing)
    local out = {}
    for _, m in ipairs(missing or {}) do
        out[#out + 1] = { id = "item:" .. m.kind, kind = m.kind, item = "item:" .. m.it.id, name = m.it.name, more = m.more, ready = true,
                          left = m.kind == "food" and foodLeft or nil,
                          held = (m.kind == "food" and moving and "you eat standing still")
                              or (not killing and "it waits for a fight or a step with things to kill") or nil }
    end
    return out
end
function W.StepId(e) return e.item or ("spell:" .. tostring(e.spell)) end

-- The press that uses it: rows { [b] = { [slot] = step } }, id(step), up { [b] = on screen }. -> { b, slot, up } or nil.
-- A group member's buff only counts where the press is for someone else (a step with their unit).
function W.PressOf(e, rows, slots, id, up)
    local found
    for b, row in pairs(rows or {}) do
        for _, slot in ipairs(slots) do
            local s = row[slot]
            if s and id(s) == W.StepId(e) then
                local other = s.unit ~= nil and s.unit ~= "player"
                if e.item or (e.kind == "group") == other then
                    local p = { b = b, slot = slot, up = up and up[b] or false }
                    if slot == "key" then return p end
                    if not found or b < found.b then found = p end
                end
            end
        end
    end
    return found
end
W.MODS = { shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "C+S" }
function W.PressWord(p, key)
    if not (p and key) then return nil end
    return p.slot == "key" and key or (W.MODS[p.slot] .. " " .. key)
end

-- Why it isn't on a key: one reason, in the order they decide. nil: it is, on a button you can see.
-- o: { press = W.PressOf's, held, ready, drops (your form's name), onKey (what has that button's key), waits, quiet }
function W.KeyWhy(o)
    local p = o.press
    if p and p.slot == "key" then
        if p.up then return nil end
        return string.format("it's on button %d's key, and that button isn't on screen%s", p.b, o.quiet and " (you left it alone, so it went)" or "")
    end
    if o.held then return o.held end
    if o.ready == false then return "it can't be cast now (mana, a cooldown, your form)" end
    if o.drops then return "casting it takes you out of " .. o.drops .. ", so it keeps its own press" end
    if o.waits then return o.waits end
    if p then return o.onKey and string.format("%s has button %d's key", o.onKey, p.b) or string.format("button %d's key is for something else", p.b) end
    if o.noJob then return "no button of yours has the Buffs job" end
    return "no button offers it now"
end

-- The faces: what's missing but what a key you see already offers. -> list, how many didn't fit
function W.Faces(entries, max)
    local out, more = {}, 0
    for _, e in ipairs(entries or {}) do
        if e.why ~= nil then
            if #out < (max or W.MAX) then out[#out + 1] = e else more = more + 1 end
        end
    end
    return out, more
end

-- Kept between looks: since when each is off and shown, the seconds each reason held it from a key, the last changes.
-- st: { [id] = { off, shown, why, secs = { [why] = n } } }, log: list. shown: { [id] = true }; hidden: why no icons at all.
function W.Follow(st, log, entries, shown, hidden, now, clock)
    local here = {}
    local function say(e, words) table.insert(log, string.format("%s %s: %s", clock or "", W.Title(e), words)) end
    for _, e in ipairs(entries) do
        here[e.id] = true
        local s = st[e.id]
        if not s then
            s = { off = now, secs = {}, e = e }
            st[e.id] = s
            say(e, e.left and "about to run out" or "off")
        end
        s.e = e
        if s.at and s.why then s.secs[s.why] = (s.secs[s.why] or 0) + (now - s.at) end
        s.at = now
        local why = e.why or false
        if s.why ~= why then
            say(e, why and ("not on a key: " .. why) or "on a key you see")
            s.why = why
        end
        local on = shown[e.id] and true or false
        if on and not s.shown then s.shown = now elseif not on then s.shown = nil end
        s.hidden = not on and why and (hidden or "no room") or nil
    end
    for id, s in pairs(st) do
        if not here[id] then say(s.e, string.format("on again after %d s", now - s.off)); st[id] = nil end
    end
    while #log > W.LOG do table.remove(log, 1) end
end

function W.Title(e)
    if e.kind == "group" then return e.spell .. " for " .. W.Who(e.who) end
    if e.kind == "food" then return "Well Fed (" .. tostring(e.name) .. ")" end
    return tostring(e.spell or e.name)
end
function W.Who(who)
    local n = #(who or {})
    return n > 1 and string.format("%s +%d", who[1], n - 1) or tostring(who and who[1] or "someone")
end
-- Under a face: the press, or who it's for.
function W.Label(e) return e.kind == "group" and W.Who(e.who) or e.word or "" end

-- A face's tooltip. -> title, lines
function W.TipOf(e)
    local out = {}
    if e.kind == "group" then out[#out + 1] = "Missing on " .. table.concat(e.who, ", ") .. "."
    elseif e.left then out[#out + 1] = string.format("Runs out in %d seconds.", e.left)
    elseif e.kind == "food" then out[#out + 1] = "You aren't Well Fed, and you carry this."
    elseif e.kind == "weapon" then out[#out + 1] = "Your weapon has no stone or oil on it, and you carry this."
    elseif e.item then out[#out + 1] = "You carry this and don't have its buff on."
    else out[#out + 1] = "This buff of yours is off." end
    if (e.more or 0) > 0 then out[#out + 1] = string.format("And %d more like it in your bags.", e.more) end
    if e.word then out[#out + 1] = "Press " .. e.word .. " for it." end
    if e.drops and not (e.why and e.why:find("takes you out", 1, true)) then out[#out + 1] = "It takes you out of " .. e.drops .. "." end
    if e.why then out[#out + 1] = "Not on a key by itself: " .. e.why .. "." end
    return e.kind == "group" and e.spell or e.name or e.spell, out
end

-------------------------------------------------------------------------------
-- Settings (on as they come)
-------------------------------------------------------------------------------
function W.On() return not (ns.db and ns.db.screen and ns.db.screen.missingBuffs == false) end
function W.ItemsOn() return not (ns.db and ns.db.screen and ns.db.screen.missingItems == false) end
local function set(key, on)
    ns.db.screen = ns.db.screen or {}
    if on then ns.db.screen[key] = nil else ns.db.screen[key] = false end
    W.Look()
end
function W.Set(on) set("missingBuffs", on) end
function W.SetItems(on) set("missingItems", on) end

-------------------------------------------------------------------------------
-- Reading it, once a second
-------------------------------------------------------------------------------
local function yes(fn, ...)
    if not fn then return false end
    local ok, v = pcall(fn, ...)
    return ok and A.Safe(v) and true or false
end
-- Your group: who lacks what, read a few people a second and remembered until their next turn.
W.people = {}   -- { [guid or name] = { name, lacks = { rule, ... }, at } }
local turn = 0
function W.ReadGroup(list, units, now, covered)
    local wants = E:GroupWants(list, units)
    local n, here = #units, {}
    for i = 1, math.min(n, W.PEOPLE) do
        turn = turn % n + 1
        local u = units[turn]
        local lacks = {}
        for _, rule in ipairs(list) do
            if wants[turn][rule] and not covered(u, rule, now) then lacks[#lacks + 1] = rule end
        end
        W.people[u.guid or u.name] = { lacks = lacks }
        if i == n then break end
    end
    local out = {}
    for _, u in ipairs(units) do
        local key = u.guid or u.name
        here[key] = true
        for _, rule in ipairs(W.people[key] and W.people[key].lacks or {}) do out[#out + 1] = { rule = rule, name = u.name } end
    end
    for key in pairs(W.people) do if not here[key] then W.people[key] = nil end end
    return out
end

function W.Read(def, ctx, now)
    local out = {}
    local function add(list) for _, e in ipairs(list) do out[#out + 1] = e end end
    -- (The game won't show your buffs, so nothing can be called missing: what was read last stands.)
    if A.Buffs and A.Buffs("player", W.auras) == nil then return W.entries or out, "the game won't show your buffs just now" end
    if def then
        add(W.Yours(ns.buffButton.BuffRows(def, ctx)))
        local list = def.groupBuffs
        if list and ns.db.rotation.groupBuffs ~= false and yes(IsInGroup) and not E.Resting() then
            local can = E.GroupCan(list)
            local held = E.GroupHeld(list, true, ctx, false, can)
            add(W.Group(list, W.ReadGroup(list, E.GroupUnits(), now, E.GroupCovered), held))
        end
    end
    local BI = ns.buffItems
    if W.ItemsOn() and BI and BI.Missing and not E.Resting() then
        local X = ns.actions
        local okX, act = pcall(function() return X and X:Context() or nil end)   -- (it knows the step you are at)
        local missing, left = BI.Missing()
        add(W.Items(missing, left, BI.Moving(), BI.Killing(okX and act or ctx)))
    end
    return out
end

local function frameOf(b) return _G[b == 1 and "FlowCastButton" or b == 2 and "FlowBuffButton" or ("FlowButton" .. b)] end
W.FrameOf = frameOf
-- Each entry's press, and why it isn't on a key.
function W.Reason(entries)
    local J, BP, BS, FS = ns.buttons, ns.buttonPlan, ns.buttonsStay, ns.formSpells
    local rows, up = {}, {}
    if J and BP then
        local okP, plan = pcall(BP.Plan, false)
        if not okP then plan = {} end
        for b = 1, J.Count() do
            local f = frameOf(b)
            rows[b], up[b] = plan[b], f ~= nil and f:IsVisible() and true or false
        end
    end
    local form = A.Form and A.Form() or nil
    for _, e in ipairs(entries) do
        local step = { spell = e.spell, item = e.item, kind = "buff", unit = e.kind ~= "group" and "player" or nil }
        local p = BP and W.PressOf(e, rows, BP.SLOTS, BP.Id, up) or nil
        local okD, drops = pcall(function() return e.spell and FS and FS.Drops(step) or false end)
        e.press, e.word = p, p and J and W.PressWord(p, J.KeyWord(p.b)) or nil
        e.drops = okD and drops and (form or "stealth") or nil
        local onKey = p and rows[p.b] and rows[p.b].key
        local okW, waits = pcall(function() return BP and BP.WaitsWhy(step) or nil end)
        local quiet = p and BS and BS.state[p.b] and BS.state[p.b].quiet or false
        e.why = W.KeyWhy({ press = p, held = e.held, ready = e.ready, drops = e.drops, waits = okW and waits or nil, quiet = quiet,
                           onKey = onKey and tostring(onKey.spell or onKey.label or onKey.item or "a step") or nil,
                           noJob = J ~= nil and J.Where("buffs") == 0 })
    end
    return entries
end

-------------------------------------------------------------------------------
-- The icons
-------------------------------------------------------------------------------
local frame
W.faces = {}
local function place() ns.db.screen = ns.db.screen or {}; ns.db.screen.missingBuffsPlace = ns.db.screen.missingBuffsPlace or {}; return ns.db.screen.missingBuffsPlace end
-- By the button that casts your buffs: over buttons 1 and 3, under 2 and 4 (a pair stands one over the other), clear of
-- button 1's own small icons and the words under a button. Where you put it once you moved it.
function W.SpotOf(b) if b == 2 or b == 4 then return "TOP", "BOTTOM", -24 end return "BOTTOM", "TOP", b == 1 and 46 or 26 end
function W.Button() return ns.buttons and ns.buttons.Where("buffs") or 0 end
function W.Place()
    if not frame then return end
    local save, b = place(), W.Button()
    W.placedFor = b
    if save.point then ns.RestorePlace(frame, save); return end
    local f = frameOf(b > 0 and b or 1) or frameOf(1)
    frame:SetScale(ns.ClampScale(save.scale or 1))
    frame:ClearAllPoints()
    if f then
        local p, rp, y = W.SpotOf(b)
        frame:SetPoint(p, f, rp, 0, y)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, -200)
    end
end
local function faceAt(i)
    if W.faces[i] then return W.faces[i] end
    local f = CreateFrame("Frame", nil, frame)
    f:SetSize(W.SIZE, W.SIZE)
    f.edge = f:CreateTexture(nil, "BACKGROUND")
    f.edge:SetPoint("TOPLEFT", -1, 1); f.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    local o = ns.theme.arrow
    f.edge:SetColorTexture(o[1], o[2], o[3], 0.9)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints(); f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.left = f:CreateFontString(nil, "OVERLAY")
    f.left:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    f.left:SetPoint("CENTER")
    f.label = f:CreateFontString(nil, "OVERLAY")
    f.label:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
    f.label:SetPoint("TOP", f, "BOTTOM", 0, -2)
    f:SetScript("OnEnter", function(self)
        if not self.entry then return end
        local title, lines = W.TipOf(self.entry)
        ns.Tip(self, "ANCHOR_TOP")
        GameTooltip:AddLine(tostring(title), 1, 0.82, 0)
        for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    ns.HoverOnly(f)
    W.faces[i] = f
    return f
end
local function build()
    frame = CreateFrame("Frame", "FlowMissingBuffs", UIParent)
    frame:SetSize(W.SIZE, W.SIZE)
    frame:SetFrameStrata("MEDIUM")   -- (under the game's own windows)
    W.frame = frame
    W.Place()
    if ns.Placed then ns.Placed(frame, W.Place) end
    if ns.MoveHandle then
        W.handle = ns:MoveHandle(frame, { name = "missing buffs", save = place, edit = true, onDone = W.Place })
    end
    frame:Hide()
end
local function iconOf(e)
    if e.item then
        local id = tonumber(e.item:match("%d+"))
        return id and A.ItemIcon and A.ItemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark"
    end
    local _, tex = A.SpellInfo(e.spell)
    return tex or "Interface\\Icons\\INV_Misc_QuestionMark"
end
-- A name is cut to its face and gap, so two never run together.
function W.Draw(list, more)
    if not frame then
        if #list == 0 then return end
        build()
    end
    local n = #list
    for i = 1, math.max(n, #W.faces) do
        local e, f = list[i], W.faces[i]
        if e then
            f = f or faceAt(i)
            f.entry = e
            f.tex:SetTexture(iconOf(e))
            f.tex:SetDesaturated(e.sample and true or false)
            f.left:SetText(e.left and string.format("%d", e.left) or (more > 0 and i == n and "+" .. more) or "")
            f.label:SetWidth(W.SIZE + W.GAP + 6)
            if f.label.SetWordWrap then f.label:SetWordWrap(false) end
            f.label:SetText(W.Label(e))
            f:ClearAllPoints()
            f:SetPoint("LEFT", frame, "LEFT", (i - 1) * (W.SIZE + W.GAP), 0)
            f:Show()
        elseif f then
            f.entry = nil
            f:Hide()
        end
    end
    frame:SetWidth(math.max(1, n) * (W.SIZE + W.GAP) - W.GAP)
    frame:SetShown(n > 0)
end

-- Why no icon may stand now (nil: they may).
function W.HiddenWhy(o)
    if not o.on then return "turned off (Flow Settings: Show missing buffs)" end
    if o.combat then return "you're in a fight" end
    if o.dead then return "you're dead" end
    if o.taxi then return "you're on a flight" end
    return nil
end

W.entries, W.state, W.log, W.auras = {}, {}, {}, {}   -- (auras: the list read again each second, its rows reused)
W.SAMPLE = { { id = "sample", kind = "own", name = "A missing buff", why = "a sample, to move it", sample = true, item = "item:0", word = "" } }
-- Nothing read (a fight): the icons go, what was off stays known, and the time until the next look counts for no reason.
function W.Pause()
    for _, s in pairs(W.state) do s.at, s.shown = nil, nil end
    W.Draw({}, 0)
end
function W.Look()
    if not ns.db then return end
    local now = GetTime()
    local hidden = W.HiddenWhy({ on = W.On(), combat = InCombatLockdown() or yes(UnitAffectingCombat, "player"),
                                 dead = yes(UnitIsDeadOrGhost, "player"), taxi = yes(UnitOnTaxi, "player") })
    W.hidden = hidden
    if hidden == "you're in a fight" or hidden == "you're dead" then W.Pause(); return end
    local okD, def = pcall(E.Definition, E)
    local okC, ctx = pcall(E.Context, E)
    local entries, stale = W.Read(okD and def or nil, okC and ctx or {}, now)
    W.stale = stale
    W.entries = W.Reason(entries)
    local list, more = {}, 0
    if not hidden then list, more = W.Faces(W.entries) end
    local shown = {}
    for _, e in ipairs(list) do shown[e.id] = true end
    W.Follow(W.state, W.log, W.entries, shown, hidden, now, date("%H:%M:%S"))
    if #list == 0 and W.On() and ns.ButtonsEditing and ns.ButtonsEditing() then list = W.SAMPLE end
    if frame and W.placedFor ~= W.Button() then W.Place() end   -- (another button casts your buffs now)
    W.Draw(list, more)
end
function W.Safely()
    local ok, err = pcall(W.Look)
    if not ok and W.err ~= err then
        W.err = err
        if ns.problems then ns.problems.Note("lua", "BuffWatch.lua", tostring(err)) end
    end
end

-------------------------------------------------------------------------------
-- The diagnostics ("your buffs")
-------------------------------------------------------------------------------
function W.Lines(now)
    now = now or GetTime()
    local out = { string.format("  %s: %s%s", W.NAME, W.hidden and ("none shown: " .. W.hidden) or string.format("%d missing, looked at each second", #(W.entries or {})),
        W.stale and (" (" .. W.stale .. ")") or "") }
    if W.err then out[#out + 1] = "    failed: " .. tostring(W.err) end
    for _, e in ipairs(W.entries or {}) do
        local s = W.state[e.id]
        if s then
            local parts = {}
            for why, secs in pairs(s.secs) do if secs >= 1 then parts[#parts + 1] = { why = why, secs = secs } end end
            table.sort(parts, function(a, b) return a.secs > b.secs end)
            local words = {}
            for i = 1, math.min(3, #parts) do words[i] = string.format("%d s %s", parts[i].secs, parts[i].why) end
            out[#out + 1] = string.format("    %s: off %d s; %s; %s%s", W.Title(e), now - s.off,
                s.shown and string.format("its icon shown %d s%s", now - s.shown, e.word and (" with " .. e.word) or "") or (s.why and "no icon: " .. tostring(s.hidden) or "no icon: it's on a key you see"),
                s.why and ("not on a key: " .. s.why) or "on a key",
                #words > 0 and (" (so far: " .. table.concat(words, "; ") .. ")") or "")
        end
    end
    if #W.log > 0 then
        out[#out + 1] = "    last changes:"
        for _, l in ipairs(W.log) do out[#out + 1] = "      " .. l end
    end
    return out
end

-------------------------------------------------------------------------------
-- Running it
-------------------------------------------------------------------------------
ns:OnLoad(function() ns.perf.NewTicker(W.EVERY, W.Safely) end)
ns:On("PLAYER_REGEN_DISABLED", function() W.hidden = "you're in a fight"; W.Pause() end)
ns:On("PLAYER_REGEN_ENABLED", W.Safely)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "key", topic = "buffs", window = "buttons", part = "buffs", label = "Show missing buffs",
        note = "(small icons by the button that casts them)",
        synonyms = { "buff is down", "buff fell off", "reminder", "indicator", "party buffs", "well fed" },
        tip = "Out of a fight, a small icon for each buff of yours that's off or about to run out, with the press that casts it, and for each of your buffs someone in your group lacks, with their name. "
            .. "It stays until the buff is on, whatever the buttons are busy with. Move them in Flow Edit Mode.",
        get = W.On, set = W.Set }
    ns.settings:AddCheck{ group = "key", topic = "buffs", window = "buttons", part = "buffs", short = "Missing: food, scrolls and stones too", label = "Missing buffs: food, elixirs and scrolls you carry",
        note = "(not in a city or an inn)",
        synonyms = { "well fed", "food", "scroll", "elixir", "sharpening stone", "consumables" },
        tip = "With Show missing buffs: an icon too for Well Fed food, an elixir, scroll or other buff item, and a stone or oil for your weapon, when you carry one and don't have it on.",
        get = W.ItemsOn, set = W.SetItems }
end
