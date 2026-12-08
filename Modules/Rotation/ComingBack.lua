-------------------------------------------------------------------------------
-- Flow - Rotation/ComingBack.lua
-- Spells coming back (0.35.808): small faces beside button 1 for the spells
-- Flow puts on your buttons that are on their own cooldown, greyed, with the
-- game's sweep and the seconds left. When one is ready it lights up for a
-- moment, then goes.
--
-- "Say I was in cat form and went Prowl, then switched to travel form. I'm
-- running between mobs, there are mobs up ahead, and I need to know when I
-- can switch back ... Will I be able to Prowl before I reach that group up
-- there? Things on cooldown: is there a way to show that on the Flow
-- buttons?"
--
-- Why beside the buttons and not on them: a button shows what its key casts
-- now, and in Travel Form no key casts Prowl (the game refuses it there), so
-- a button holding it would cast nothing. A spell that is on a Flow button
-- already (Prowl on button 2's key in Cat Form) draws its cooldown there and
-- gets no face here. So the faces are only what you can't see elsewhere.
-- (0.35.809) Which spells: by what each is for, every class alike, not by a
-- class's list ("fixes must be generic, for every class and spec"): every
-- spell you know with a role (SpellRoles.lua: going in hidden, closing in,
-- stopping a cast, staying alive, a cooldown you plan a pull around: Prowl
-- and Stealth, Charge and Intercept, Kick and Pummel, Evasion, Innervate),
-- in whatever form or stance it needs; and your class's own rotation spells
-- when their cooldown is one to plan around (CB.PLAN_SECS or longer), so a
-- 6-second strike never gets a face. Long ones (Rebirth, half an hour) stand
-- only for their last CB.SOON seconds, so the row stays short and quiet.
--
-- In a fight the game hides cooldown times from add-ons: the start and
-- length Flow read before the fight carry the face (a cooldown's end doesn't
-- move), and a spell cast in the fight is timed from the cast and its base
-- cooldown; the game's own frame draws the sweep where it can.
--
-- Look-only: no mouse, nothing secure. It hangs beside button 1 and grows
-- with it. "Spells coming back beside the buttons" (Flow Settings, Your easy
-- key) turns it off.
-------------------------------------------------------------------------------

local _, ns = ...
local A, E = ns.api, ns.rotation
local CB = {}
ns.comingBack = CB

CB.MAX = 5            -- faces at most
CB.GCD = 1.6          -- no longer than this: the global cooldown, never a face
CB.LONG = 120         -- a cooldown longer than this stands only for its last CB.SOON seconds
CB.SOON = 30
CB.PLAN_SECS = 20     -- a spell with no role: a face only for a cooldown this long or longer
CB.READY_HOLD = 4     -- seconds a face stays, lit, once its spell is ready
CB.TICK = 0.2
CB.FRAMES = { "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }

function CB.On() return not (ns.db and ns.db.comingBack == false) end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- The spells Flow would put on a button: every rule of your class's lists
-- (def.priority, def.priorities) and every spell of its form keys (forms:
-- { [form] = { key = spell or { spells }, ctrl = { spells }, ... } }).
-- -> a sorted list, no spell twice.
function CB.SpellsOf(def, forms)
    local set = {}
    local function addList(list)
        for _, rule in ipairs(type(list) == "table" and list or {}) do
            if type(rule) == "table" and type(rule.spell) == "string" then set[rule.spell] = true end
        end
    end
    if type(def) == "table" then
        addList(def.priority)
        for _, list in pairs(type(def.priorities) == "table" and def.priorities or {}) do addList(list) end
    end
    for _, form in pairs(type(forms) == "table" and forms or {}) do
        if type(form) == "table" then
            for _, slot in ipairs({ "key", "ctrl", "shift", "alt", "more" }) do
                local v = form[slot]
                if type(v) == "string" then set[v] = true
                elseif type(v) == "table" then
                    for _, spell in ipairs(v) do if type(spell) == "string" then set[spell] = true end end
                end
            end
        end
    end
    local out = {}
    for spell in pairs(set) do out[#out + 1] = spell end
    table.sort(out)
    return out
end

-- What Flow watches (0.35.809): every spell you know with a role that gets a face (roles: ns.spellRoles.All(),
-- { { spell, role } }; faces: { [role] = true }), then your class's own spells (ruleSpells: CB.SpellsOf)
-- with no role. knows(spell) -> bool. -> { { spell, role (nil: none) } }, sorted, no spell twice.
function CB.Watch(roles, ruleSpells, knows, faces)
    local out, seen = {}, {}
    for _, r in ipairs(roles or {}) do
        if not seen[r.spell] and (faces or {})[r.role] and knows(r.spell) then
            seen[r.spell] = true
            out[#out + 1] = { spell = r.spell, role = r.role }
        end
    end
    for _, spell in ipairs(ruleSpells or {}) do
        local roleOf = nil
        for _, r in ipairs(roles or {}) do if r.spell == spell then roleOf = r.role break end end
        -- (A form or stance from your class's lists: no face.)
        if not seen[spell] and not roleOf and knows(spell) then
            seen[spell] = true
            out[#out + 1] = { spell = spell }
        end
    end
    table.sort(out, function(a, b) return a.spell < b.spell end)
    return out
end

-- Is a cooldown worth a face? left, dur in seconds; role: the spell's (nil: none, then only a
-- cooldown of CB.PLAN_SECS or longer).
function CB.Worth(left, dur, role)
    if type(left) ~= "number" or type(dur) ~= "number" then return false end
    if dur <= CB.GCD or left <= 0 then return false end
    if not role and dur < CB.PLAN_SECS then return false end
    return dur <= CB.LONG or left <= CB.SOON
end

-- (0.35.837) Is the spell's own effect on you now: its form or stance, its buff, or (a stealth spell)
-- you're hidden? "Prowl's cooldown timer shows while Prowl is active ... while stealthed, they expect
-- it to show as on, not as cooling down." Toggles and aura spells, every class: Stealth, Prowl, the
-- forms and stances, Evasion while its buff is up. form: your form's spell (A.Form); buffed: its buff
-- is on you; stealthed: the game says you're hidden.
function CB.Active(spell, role, form, buffed, stealthed)
    if type(spell) ~= "string" then return false end
    if form == spell or buffed == true then return true end
    return role == "stealth" and stealthed == true
end
-- Pure: the record once the effect ends in a fight (the game hides the time then). A cooldown that ran
-- out while it was on starts as it ends (Stealth, Prowl); one that still runs goes on from its cast.
function CB.Ended(rec, now)
    if type(rec) ~= "table" or type(rec.start) ~= "number" or type(rec.dur) ~= "number" then return rec end
    if rec.start + rec.dur <= now then return { start = now, dur = rec.dur, role = rec.role } end
    return rec
end

-- One spell's face: rec = { start, dur, role } (what Flow last knew of its cooldown); active: its
-- effect is on you now (CB.Active).
-- -> "on", 0 (on you: no timer) | "cooling", left | "ready", 0 (came back within CB.READY_HOLD) | nil
function CB.State(rec, now, active)
    if type(rec) ~= "table" or type(rec.start) ~= "number" or type(rec.dur) ~= "number" then return nil end
    if active then return "on", 0 end
    if rec.dur <= CB.GCD then return nil end
    if not rec.role and rec.dur < CB.PLAN_SECS then return nil end
    local left = rec.start + rec.dur - now
    if left > 0 then
        if CB.Worth(left, rec.dur, rec.role) then return "cooling", left end
        return nil
    end
    if -left <= CB.READY_HOLD then return "ready", 0 end
    return nil
end

-- The faces, in order: the ones just back first (lit, you can use them now),
-- then the ones on you now, then the cooling ones, soonest first; on a tie, by
-- name. skip: { [spell] = true } for spells a Flow button already shows;
-- active: { [spell] = true } for those on you now. At most CB.MAX.
--   recs: { [spell] = { start, dur } } -> { { spell, state, left } }
function CB.Rows(recs, now, skip, active)
    local ready, on, cooling = {}, {}, {}
    for spell, rec in pairs(recs or {}) do
        if not (skip and skip[spell]) then
            local state, left = CB.State(rec, now, active and active[spell])
            if state == "on" then on[#on + 1] = { spell = spell, state = state, left = 0 }
            elseif state == "ready" then ready[#ready + 1] = { spell = spell, state = state, left = 0, at = rec.start + rec.dur }
            elseif state == "cooling" then cooling[#cooling + 1] = { spell = spell, state = state, left = left } end
        end
    end
    table.sort(ready, function(a, b)
        if a.at ~= b.at then return a.at > b.at end
        return a.spell < b.spell
    end)
    table.sort(cooling, function(a, b)
        if a.left ~= b.left then return a.left < b.left end
        return a.spell < b.spell
    end)
    table.sort(on, function(a, b) return a.spell < b.spell end)
    local out = {}
    for _, r in ipairs(ready) do if #out < CB.MAX then out[#out + 1] = r end end
    for _, r in ipairs(on) do if #out < CB.MAX then out[#out + 1] = r end end
    for _, r in ipairs(cooling) do if #out < CB.MAX then out[#out + 1] = r end end
    return out
end

-- What a read of the game says about a remembered cooldown. start, dur: the
-- read (0, 0: not cooling). -> the record to keep (nil: forget it).
-- A read that says "not cooling" while Flow thought it was (a reset, or the
-- cooldown ending between looks) marks it ready now, so it still lights up.
function CB.Merge(rec, start, dur, now, role)
    if type(start) == "number" and type(dur) == "number" and start > 0 and dur > CB.GCD then
        return { start = start, dur = dur, role = role }
    end
    if type(rec) == "table" and type(rec.start) == "number" and type(rec.dur) == "number" then
        local left = rec.start + rec.dur - now
        -- (back early; it keeps the length it was read with for "worth a face", ready now)
        if left > 0 and start == 0 then return { start = now - rec.dur, dur = rec.dur, role = rec.role } end
        if -left <= CB.READY_HOLD then return rec end
    end
    return nil
end

-------------------------------------------------------------------------------
-- What Flow watches
-------------------------------------------------------------------------------

local watched          -- { { spell, role } } (CB.Watch; nil: work it out again)
local recs = {}        -- [spell] = { start, dur, role }
local dirty = true     -- a cooldown changed: read them again (out of a fight)

local function watchList()
    if watched then return watched end
    local def = E and E.Definition and E:Definition()
    local forms
    if def and type(def.formKeys) == "function" then
        local ok, f = pcall(def.formKeys)
        if ok then forms = f end
    end
    local SR = ns.spellRoles
    watched = CB.Watch(SR and SR.All() or {}, CB.SpellsOf(def, forms), function(spell) return E:Knows(spell) end,
        SR and SR.FACES or {})
    return watched
end
CB.Watched = function() return watchList() end

-- (0.35.837) Which of the remembered spells are on you now (their form, buff or stealth), and what
-- that was at the last look: one that ends starts its cooldown then (CB.Ended), and out of a fight
-- the game is read again.
local wasOn = {}
local function activeNow(now)
    local active = {}
    local form = A.Form and A.Form() or nil
    local BB = ns.buffButton
    local okS, stealthed = pcall(function() return BB and BB.Stealthed and BB.Stealthed() end)
    stealthed = okS and stealthed or false
    for spell, rec in pairs(recs) do
        local okB, buffed = pcall(A.Buff, "player", spell)
        active[spell] = CB.Active(spell, rec.role, form, okB and buffed ~= nil and buffed ~= false, stealthed) or nil
        if wasOn[spell] and not active[spell] then
            recs[spell] = CB.Ended(rec, now)
            dirty = true   -- (out of a fight the game says the real time at the next look)
        end
    end
    wasOn = active
    return active
end

local function readAll(now)
    for _, w in ipairs(watchList()) do
        local ok, start, dur = pcall(A.CooldownRaw, w.spell)
        if ok then recs[w.spell] = CB.Merge(recs[w.spell], start, dur, now, w.role) end
    end
end

-- Spells a shown Flow button already holds (they draw their own cooldown).
local function onButtons()
    local skip = {}
    for _, name in ipairs(CB.FRAMES) do
        local f = _G[name]
        if f and f:IsShown() then
            local spell = f:GetAttribute("spell")
            if type(spell) == "string" then skip[spell] = true end
        end
    end
    local BB = ns.buffButton
    if BB and BB.Shown and BB.Shown() and BB.Current then
        local cur = BB.Current()
        if type(cur) == "table" and type(cur.spell) == "string" then skip[cur.spell] = true end
    end
    return skip
end

-------------------------------------------------------------------------------
-- The faces
-------------------------------------------------------------------------------

local row, faces = nil, {}
local shown = {}       -- the rows painted last
CB.size = 26

local function buildFace(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.back = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.back:SetPoint("TOPLEFT", -1, 1); f.back:SetPoint("BOTTOMRIGHT", 1, -1)
    f.back:SetColorTexture(0, 0, 0, 0.85)
    f.lit = f:CreateTexture(nil, "BACKGROUND", nil, -2)   -- the "ready" edge
    f.lit:SetPoint("TOPLEFT", -2, 2); f.lit:SetPoint("BOTTOMRIGHT", 2, -2)
    local c = ns.theme and ns.theme.arrow or { 0.9, 0.62, 0 }
    f.lit:SetColorTexture(c[1], c[2], c[3], 1)
    f.lit:Hide()
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints(); f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.timer = f:CreateFontString(nil, "OVERLAY")
    f.timer:SetPoint("CENTER")
    f.timer:SetTextColor(1, 0.95, 0.7)
    if ns.AddCooldown then ns.AddCooldown(f, f.timer) end
    f:EnableMouse(false)
    f:Hide()
    return f
end

-- (0.35.837) Pure: of the shown Flow buttons and what stands beside them ({ { name, right } }, right:
-- the screen x of its right edge), the one reaching furthest right. -> its name, or nil.
function CB.Outermost(list)
    local best
    for _, e in ipairs(list or {}) do
        if type(e.right) == "number" and (not best or e.right > best.right) then best = e end
    end
    return best and best.name or nil
end
-- Where a shown frame and its shown children reach: the right edge in screen pixels.
local function reach(f)
    local r = f.GetRight and f:GetRight()
    local s = f.GetEffectiveScale and f:GetEffectiveScale() or 1
    r = type(r) == "number" and r * s or nil
    for _, c in ipairs({ f:GetChildren() }) do
        if c.IsShown and c:IsShown() and c.GetRight then
            local cr = c:GetRight()
            local cs = c.GetEffectiveScale and c:GetEffectiveScale() or s
            if type(cr) == "number" and (not r or cr * cs > r) then r = cr * cs end
        end
    end
    return r
end
local function cfgPlace()
    ns.db.comingBackPlace = ns.db.comingBackPlace or {}
    return ns.db.comingBackPlace
end
-- (0.35.837) Its own stack, off to the side of the buttons: "the spells that are cooling down stacked
-- together off to the side ... not mixed into the main slots". It stood right of button 1, over
-- button 2 and its small icons when they stand in a row. Now a column past the outermost Flow button
-- and whatever stands beside it, its top level with button 1's; as big as half of button 1. Hold Ctrl
-- and drag it to put it where you like (it stays there).
local function place()
    if not row or InCombatLockdown() then return end
    local main = _G.FlowCastButton
    local w = main and main:GetWidth() or 52
    local saved = ns.db and ns.db.comingBackPlace
    if saved and saved.point then
        ns.RestorePlace(row, saved, 0, 0)
        CB.placedAs = "moved"
        CB.size = math.max(16, math.floor(w * 0.46))
        CB.Layout()
        return
    end
    local scale = 1
    if main and main.GetEffectiveScale and UIParent.GetEffectiveScale then
        local ms, us = main:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if ms and us and us > 0 then scale = ms / us end
    end
    row:SetScale(scale)
    CB.placedAs = string.format("%.2f/%.3f", w, scale)
    CB.size = math.max(16, math.floor(w * 0.46))
    local list = {}
    for _, name in ipairs(CB.FRAMES) do
        local f = _G[name]
        if f and f:IsShown() then list[#list + 1] = { name = name, right = reach(f) } end
    end
    local outer = CB.Outermost(list)
    local maxRight
    for _, e in ipairs(list) do if e.name == outer then maxRight = e.right end end
    CB.besideOf = outer
    row:ClearAllPoints()
    if main and maxRight and main:GetTop() then
        -- (Screen pixels back to the stack's own units; its top level with button 1's.)
        local rs = row:GetEffectiveScale()
        local x = maxRight / rs + math.floor(w * 0.3)
        local y = main:GetTop() * main:GetEffectiveScale() / rs
        row:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    else
        row:SetPoint("CENTER", UIParent, "CENTER", 120, -160)
    end
    CB.Layout()
end
CB.Place = place
-- The faces in a column, top down.
function CB.Layout()
    if not row then return end
    row:SetWidth(CB.size)
    for i, f in ipairs(faces) do
        f:SetSize(CB.size, CB.size)
        f:ClearAllPoints()
        if i == 1 then f:SetPoint("TOP", row, "TOP", 0, 0)
        else f:SetPoint("TOP", faces[i - 1], "BOTTOM", 0, -math.floor(CB.size * 0.18)) end
        f.timer:SetFont(STANDARD_TEXT_FONT, math.max(9, math.floor(CB.size * 0.46)), "OUTLINE")
    end
end

local function build()
    local f = CreateFrame("Frame", "FlowComingBack", UIParent)
    f:SetSize(1, 26)
    f:SetFrameStrata("MEDIUM")
    f:EnableMouse(false)
    for i = 1, CB.MAX do faces[i] = buildFace(f) end
    row = f
    -- (0.35.837) Ctrl-drag it like Flow's buttons; where you put it is kept.
    if ns.MoveHandle then CB.handle = ns:MoveHandle(f, { name = "spells coming back", save = cfgPlace }) end
    f:Hide()
    place()
    if ns.Placed then ns.Placed(f, place) end
    return f
end

local function paintFace(face, r, now)
    local _, tex = A.SpellInfo(r.spell)
    face.tex:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
    face.spell, face.state = r.spell, r.state
    if r.state == "ready" or r.state == "on" then
        face.tex:SetDesaturated(false)
        face:SetAlpha(1)
        -- (On you now: Flow's green edge and "on"; back and ready: the orange edge.)
        local c = (r.state == "on" and ns.theme and ns.theme.good) or (ns.theme and ns.theme.arrow) or { 0.9, 0.62, 0 }
        face.lit:SetColorTexture(c[1], c[2], c[3], 1)
        face.lit:Show()
        face.timer:SetTextColor(1, 1, 1)
        face.timer:SetText(r.state == "on" and "on" or "")
        if face.cd then pcall(face.cd.SetCooldown, face.cd, 0, 0) end
        return
    end
    face.tex:SetDesaturated(true)
    face:SetAlpha(0.8)
    face.lit:Hide()
    face.timer:SetTextColor(1, 0.95, 0.7)
    local rec = recs[r.spell]
    local drew = false
    if face.cd and ns.SetCooldownFrame then
        local ok, how = pcall(ns.SetCooldownFrame, face.cd, { spell = r.spell })
        drew = ok and ns.GameCounts and ns.GameCounts(how) or false
    end
    if not drew and face.cd and rec then pcall(face.cd.SetCooldown, face.cd, rec.start, rec.dur) end
    -- Flow's seconds, from what it knows (the game's own number shows where it counts in a fight).
    face.timer:SetText(drew and "" or (ns.CooldownText and rec and ns.CooldownText(rec.start, rec.dur, now) or ""))
end

local function tick()
    if not row then return end
    if not CB.On() then
        if row:IsShown() then row:Hide() end
        shown = {}
        return
    end
    local now = GetTime()
    -- (Button 1 resized with Ctrl + wheel: the faces follow its size.)
    local main = _G.FlowCastButton
    -- (0.35.837) And the buttons moved: the stack follows, once a second at most; not once you've put
    -- it somewhere yourself, and never while Ctrl is down (you may be dragging it).
    if main and row:IsShown() and not InCombatLockdown() and now - (CB.placedAt or 0) > 1
        and CB.placedAs ~= "moved" and not (ns.MoveKeyDown and ns.MoveKeyDown()) then
        CB.placedAt = now
        place()
    end
    if dirty and not InCombatLockdown() then
        dirty = false
        readAll(now)
    end
    -- (Forget what has gone past its lit moment: no reads needed for that.)
    local active = activeNow(now)
    for spell, rec in pairs(recs) do
        if not CB.State(rec, now, active[spell]) and rec.start + rec.dur <= now then recs[spell] = nil end
    end
    if next(recs) == nil then
        if row:IsShown() then row:Hide() end
        shown = {}
        return
    end
    local rows = CB.Rows(recs, now, onButtons(), active)
    for i = 1, CB.MAX do
        local r = rows[i]
        if r then paintFace(faces[i], r, now); faces[i]:Show()
        else faces[i]:Hide(); faces[i].spell = nil end
    end
    shown = rows
    local n = #rows
    if n == 0 then
        if row:IsShown() then row:Hide() end
    else
        row:SetHeight(n * CB.size + (n - 1) * math.floor(CB.size * 0.18))
        if not row:IsShown() then pcall(place); row:Show() end
    end
end
CB.Refresh = tick

-------------------------------------------------------------------------------
-- Wiring
-------------------------------------------------------------------------------

ns:OnLoad(function()
    build()
    local driver = CreateFrame("Frame")
    local elapsed = 1
    ns.perf.SetOnUpdate(driver, function(_, dt)
        elapsed = elapsed + dt
        if elapsed < CB.TICK then return end
        elapsed = 0
        local ok, err = pcall(tick)
        if not ok then CB.lastError = tostring(err) end
    end)
end)

local function relist() watched = nil; dirty = true end
ns:On("SPELLS_CHANGED", relist)
ns:On("LEARNED_SPELL_IN_SKILL_LINE", relist)
ns:On("PLAYER_ENTERING_WORLD", function() relist(); pcall(place) end)
-- A cooldown started or ended: read them at the next look (once, however many fire).
ns:On("SPELL_UPDATE_COOLDOWN", function() dirty = true end)
ns:On("PLAYER_REGEN_ENABLED", function() dirty = true; pcall(place) end)

-- A cast in a fight, where the game hides the time: timed from the cast and
-- the spell's base cooldown, for a spell Flow watches.
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not CB.On() or not InCombatLockdown() then return end
    local id = ns.api.Safe(spellID)
    if type(id) ~= "number" or not GetSpellBaseCooldown then return end
    local name = ns.api.Safe(A.SpellInfo(id))
    if type(name) ~= "string" then return end
    local mine
    for _, w in ipairs(watchList()) do if w.spell == name then mine = w break end end
    if not mine then return end
    local ok, ms = pcall(GetSpellBaseCooldown, id)
    ms = ok and ns.api.Safe(ms) or nil
    if type(ms) == "number" and ms > CB.GCD * 1000 then recs[name] = { start = GetTime(), dur = ms / 1000, role = mine.role } end
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "key",
        window = "buttons", label = "Spells coming back beside the buttons",
        note = "(a column off to the side: greyed counting down, \"on\" while it's on you, lit when ready)",
        tip = "A column of small faces off to the side of the buttons (hold Ctrl and drag it to move it) for your spells on cooldown that matter for the next pull and that no Flow button shows now: "
            .. "going in hidden (Stealth, Prowl), closing in (Charge, Intercept, Feral Charge), stopping a cast (Kick, Pummel), staying alive "
            .. "(Evasion, Shield Wall) and the long ones you plan around (Innervate, Recklessness), in any form or stance; your class's other "
            .. "spells only when their cooldown is 20 seconds or more. Greyed with the seconds left; \"on\" with a green edge while its effect is on you (stealthed, in its stance, its buff up); lit for a moment when one is ready, "
            .. "then gone. Long cooldowns only in their last 30 seconds. Off: none.",
        get = function() return CB.On() end,
        set = function(on)
            if on then ns.db.comingBack = nil else ns.db.comingBack = false end
            dirty = true
            pcall(tick)
        end,
    })
end

function CB.Lines()
    local out = { "spells coming back: " .. (CB.On() and "on" or "off (Flow Settings, Your easy key)") }
    local okW, list = pcall(watchList)
    local named = {}
    for i, w in ipairs(okW and list or {}) do if i <= 12 then named[#named + 1] = w.spell .. (w.role and ("=" .. w.role) or "") end end
    out[#out + 1] = string.format("  watched (spells you know with a role, and your class's with a cooldown of %d s or more): %s: %s%s",
        CB.PLAN_SECS, tostring(okW and #list or "?"), table.concat(named, ", "), (okW and #list > 12) and ", ..." or "")
    local now = GetTime()
    local n = 0
    for spell, rec in pairs(recs) do
        local state, left = CB.State(rec, now, wasOn[spell])
        n = n + 1
        if n <= 8 then
            out[#out + 1] = string.format("  %s: %s%s (length %.0f s)", spell, tostring(state or "not shown"),
                state == "cooling" and string.format(", %.0f s left", left) or "", rec.dur or 0)
        end
    end
    if n == 0 then out[#out + 1] = "  nothing cooling" end
    local faceNames = {}
    for _, r in ipairs(shown) do faceNames[#faceNames + 1] = r.spell .. " (" .. r.state .. ")" end
    out[#out + 1] = "  faces up: " .. (#faceNames > 0 and table.concat(faceNames, ", ") or "none")
    out[#out + 1] = "  stands: " .. ((CB.placedAs == "moved") and "where you put it (Ctrl-drag)" or ("in a column past " .. tostring(CB.besideOf or "button 1")))
    if CB.lastError then out[#out + 1] = "  last error: " .. CB.lastError end
    return out
end
ns.commands.comingback = function()
    for i, l in ipairs(CB.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
