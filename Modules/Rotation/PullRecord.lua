-------------------------------------------------------------------------------
-- Flow - Rotation/PullRecord.lua (0.35.866)
-- What every Flow button held at the pull, and why: the "[pull]" lines.
--
-- A fight in Cat Form: button 1's key was Claw alone, Prowl was on a modifier and Cower was locked on
-- button 2 for the whole fight. Nothing kept what each button held at that pull, so the chain that put
-- them there couldn't be shown. At each pull (PLAYER_REGEN_DISABLED, after every button has locked in
-- what it casts for the fight) this reads each button's key and its four presses back from the secure
-- button itself (what the game will cast, not what Flow meant to set), and names the rule that put
-- each one there:
--   lock     button 1's key: the class's pull lock (Claw in Cat Form, Wrath as yourself)
--   stealth  button 1's key: the opener while you're stealthed (Ravage while prowling)
--   pick     button 1's key: the rotation's own pick (a class without a pull lock)
--   helper   button 1's key: the game's own assistant spell
--   pin      the plan kept it there (button 1's key on the plan)
--   class    button 1's press: your class's own for this form (0.35.878, BP.ClassPresses)
--   yours    a spell you gave that press in Flow Buttons (0.35.879)
--   home     the press the spell had first in this form, kept (0.35.878, BP.Allocate's homes)
--   deal     the plan dealt it to this button as one of its jobs' own (BP.Allocate)
--   rare     the plan dealt it to Alt or Ctrl + Shift as a rare one of the button's jobs
--   fill     the plan filled an empty press with another job's spell
--   up       the plan moved a press up into an empty key
--   form     the form driver's spell for this form (Cast.lua C.SetFormKeys)
--   held     the key holds nothing this fight: its spell would drop your form (FS.FightKey)
--   pole     button 2 puts your weapon back (a fight begun with the fishing pole on)
--   empty    nothing on that press
--   ?        none of these: something else set it (worth a look)
-- With the plan's score and where the step came from (ButtonPlan's candidates: list = the class's
-- presses for your form, Q.MoreList; "list:stealth" while stealthed, the list turned round so Prowl
-- comes first). Also your form, stealth, target and group, and (0.35.881) in a form your class has no
-- spell list for, which spells were kept off its presses: "no list: Aquatic Form, kept off Wrath, ..."
-- (FormsNoList.lua).
-- (0.35.942) And whether each modifier of button 1's key is bound, "b1 keys: S bound, C bound, A bound, CS -"
-- (Cast.lua C.KeyWords: a press a form can fill mid-fight must be bound at the pull).
--
-- One pass at the pull, nothing on a timer. It reads attributes only: it never sets one. Kept per
-- character, the last PR.MAX pulls (ns.db.pulls). In the diagnostics: a "[pull]" line in the log at
-- each pull, and "--- pull" in the snapshot (Diag.lua) with every kept pull; a death adds the last
-- pull's line to its "[death]" lines (Engine.lua). /flow buttons pull prints the last one.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local PR = {}
ns.pullRecord = PR

PR.MAX = 20
PR.SLOTS = { "key", "shift", "ctrl", "alt", "more" }   -- (the plan's own order, BP.SLOTS)
PR.SHORT = { key = "K", shift = "S", ctrl = "C", alt = "A", more = "CS" }

ns:OnLoad(function(saved)
    saved.pulls = saved.pulls or {}
    saved.pulls.list = saved.pulls.list or {}
    saved.pulls.next = saved.pulls.next or 1
end)
ns:PerCharacter("pulls")   -- (your character's fights and buttons)

-------------------------------------------------------------------------------
-- Reading a button (attributes only)
-------------------------------------------------------------------------------
-- Pure: what a secure button casts for one press, from its attributes.
-- get(name) -> value; names: { type, spell, item } attribute names. -> { spell } / { item } /
-- { other = type } or nil.
function PR.ReadPress(get, names)
    local kind = get(names.type)
    if kind == nil or ns.emptyPress.Empty(kind) then return nil end   -- (26.52.25: an empty press holds a type that does nothing)
    if kind == "spell" then
        local s = get(names.spell)
        return s and s ~= "" and { spell = s } or nil
    end
    if kind == "item" then
        local it = get(names.item)
        return it and it ~= "" and { item = tostring(it) } or nil
    end
    return { other = tostring(kind) }
end

-- The attribute names of each press, per button (each module's own: Cast's SLOT_BUTTON, CareKeys'
-- K.BUTTON, ExtraButton's X.PRESSES). -> { [slot] = { type, spell, item } }
local KEY_NAMES = { type = "type", spell = "spell", item = "item" }
local function starNames(name) return { type = "*type-" .. name, spell = "*spell-" .. name, item = "*item-" .. name } end
function PR.Names(b)
    local out = { key = KEY_NAMES }
    if b == 1 then
        local SB = (ns.cast and ns.cast.SLOT_BUTTON) or { ctrl = "ctrl", shift = "heal", alt = "emerg", more = "more" }
        for slot, name in pairs(SB) do out[slot] = starNames(name) end
    elseif b == 2 then
        local KB = (ns.careKeys and ns.careKeys.BUTTON) or { shift = "careshift", ctrl = "carectrl", alt = "carealt", more = "caremore" }
        for slot, name in pairs(KB) do out[slot] = starNames(name) end
    else
        -- ("shift-type1" ...: the modifier's own prefix on the button's first mouse button.)
        local mods = { shift = "shift-", ctrl = "ctrl-", alt = "alt-", more = "ctrl-shift-" }
        for slot, p in pairs(mods) do out[slot] = { type = p .. "type1", spell = p .. "spell1", item = p .. "item1" } end
    end
    return out
end
PR.FRAMES = { "FlowCastButton", "FlowBuffButton", "FlowButton3", "FlowButton4" }
function PR.Frame(b) return _G[PR.FRAMES[b] or ""] end

-------------------------------------------------------------------------------
-- The rule (pure)
-------------------------------------------------------------------------------
local function idOf(s)
    if type(s) ~= "table" then return nil end
    if s.spell then return "spell:" .. s.spell end
    if s.item then return "item:" .. (tostring(s.item):match("(%d+)") or tostring(s.item)) end
    return nil
end
PR.Id = idOf
-- b, slot; step: what the button casts there (PR.ReadPress) or nil; ctx:
--   { plan = { [b] = row }, why = { [b] = { [slot] = pass } }, byId = { [id] = cand },
--     lock (button 1's pull lock), stealthed, helper (assistant spell), pick (the rotation's),
--     held = { [b] = spell } (FS.heldBack), form = { [slot] = spell } (button 1's form driver, this form),
--     pole (button 2 is your weapon back) }
-- -> rule, score, from, note
function PR.Rule(b, slot, step, ctx)
    ctx = ctx or {}
    if not step then
        local held = slot == "key" and ctx.held and ctx.held[b]
        if held then return "held", nil, nil, held end
        return "empty"
    end
    local id = idOf(step)
    local c = id and ctx.byId and ctx.byId[id]
    local function fromOf()
        local f = c and c.from
        if f == "list" and ctx.stealthed then f = "list:stealth" end
        return f
    end
    if b == 1 and slot == "key" then
        if ctx.helper and step.spell == ctx.helper then return "helper" end
        if ctx.lock and step.spell == ctx.lock then return ctx.stealthed and "stealth" or "lock", 100, "lock" end
        if ctx.pick and step.spell == ctx.pick then return "pick", c and c.score, fromOf() end
    end
    if b == 2 and slot == "key" and ctx.pole then return "pole" end
    local row = ctx.plan and ctx.plan[b]
    if id and row and idOf(row[slot]) == id then
        local why = ctx.why and ctx.why[b] and ctx.why[b][slot] or "deal"
        return why, c and c.score, fromOf()
    end
    -- (Only button 1 follows your form: Cast.lua's handler.)
    if b == 1 and step.spell and ctx.form and ctx.form[slot] == step.spell then return "form", c and c.score, fromOf() end
    -- (The plan has it on another press: say where, it's why the two disagree.)
    local note
    for ob, orow in pairs(ctx.plan or {}) do
        for _, os in ipairs(PR.SLOTS) do
            if id and idOf(orow[os]) == id then note = "plan: b" .. ob .. " " .. PR.SHORT[os] end
        end
    end
    return "?", c and c.score, fromOf(), note
end

-------------------------------------------------------------------------------
-- The situation
-------------------------------------------------------------------------------
local function yes(v) return ns.rotation and ns.rotation.Yes and ns.rotation.Yes(v, false) or false end
local function safe(v) return A and A.Safe and A.Safe(v) or nil end
function PR.Situation()
    local out = {}
    local okF, form = pcall(function() return A.Form() end)
    out.form = okF and form or nil
    local okS, st = pcall(function() return IsStealthed and IsStealthed() end)
    out.stealthed = okS and safe(st) == true or false
    local okT, t = pcall(function()
        if not yes(UnitExists("target")) then return { kind = "none" } end
        local r = { level = safe(UnitLevel("target")), class = safe(UnitClassification("target")) }
        r.dead = yes(UnitIsDead("target"))
        if yes(UnitCanAttack("player", "target")) then r.kind = "enemy" elseif yes(UnitIsFriend("player", "target")) then r.kind = "friend" else r.kind = "neutral" end
        -- (A player's name stays out: a mob's is the game's.)
        if yes(UnitIsPlayer("target")) then r.name = "a player" else r.name = safe(UnitName("target")) end
        return r
    end)
    out.target = okT and t or { kind = "?" }
    local okG, g = pcall(function()
        if IsInRaid and yes(IsInRaid()) then return "raid" end
        if IsInGroup and yes(IsInGroup()) then return "group" end
        return "solo"
    end)
    out.group = okG and g or "?"
    return out
end
-- Pure: the situation as words.
function PR.SituationText(s)
    s = s or {}
    local parts = { tostring(s.form or "no form") .. (s.stealthed and ", stealthed" or "") }
    local t = s.target or {}
    if t.kind == "none" or t.kind == nil then
        parts[#parts + 1] = "no target"
    else
        local tags = {}
        if t.level then tags[#tags + 1] = "lv " .. tostring(t.level == -1 and "??" or t.level) end
        if t.class and t.class ~= "normal" and t.class ~= "minus" then tags[#tags + 1] = tostring(t.class) end
        if t.dead then tags[#tags + 1] = "dead" end
        parts[#parts + 1] = string.format("%s %s%s", tostring(t.kind), tostring(t.name or "?"), #tags > 0 and (" (" .. table.concat(tags, ", ") .. ")") or "")
    end
    parts[#parts + 1] = tostring(s.group or "?")
    return table.concat(parts, ", ")
end

-------------------------------------------------------------------------------
-- The record
-------------------------------------------------------------------------------
-- The context for PR.Rule, read now.
function PR.Context(situation)
    local E, C, BP, FS = ns.rotation, ns.cast, ns.buttonPlan, ns.formSpells
    local ctx = { stealthed = situation and situation.stealthed or false }
    if C and C.Locked then ctx.lock = C.Locked() end
    if C and C.Assistant then local ok, h = pcall(C.Assistant); ctx.helper = ok and h or nil end
    ctx.pick = E and E.current and E.current.spell or nil
    if BP and BP.Explain then
        local keyStep = ctx.lock and { spell = ctx.lock } or false
        local ok, plan, why, byId = pcall(BP.Explain, true, keyStep)
        if ok then ctx.plan, ctx.why, ctx.byId = plan, why, byId end
    end
    ctx.held = FS and FS.heldBack or nil
    local FN = ns.formsNoList
    if FN and FN.Record then
        local okN, nl = pcall(FN.Record, ctx.byId)
        ctx.noList = okN and nl or nil
    end
    -- (The form driver: this form's spells, as a change of form would set them.)
    if C and C.formPlan then
        local index = 0
        local okI, list = pcall(A.StanceSpells)
        for _, s in ipairs(okI and list or {}) do if s.active then index = s.index break end end
        if ctx.stealthed and C.formPlan.stealthForm == index and C.STEALTH_STATE then index = C.STEALTH_STATE end
        local p = C.formPlan[index]
        if p then ctx.form = { key = p.key, ctrl = p.ctrl, shift = p.shift, alt = p.alt, more = p.more } end
    end
    -- (0.35.942) Is each modifier of button 1's key bound? ("S bound, C bound, A bound, CS -": Cast.lua C.KeyWords.)
    if C and C.KeyWords then local okK, kw = pcall(C.KeyWords); ctx.keys = okK and kw or nil end
    local BB = ns.buffButton
    local cur = BB and BB.Current and BB.Current()
    ctx.pole = type(cur) == "table" and cur.fish == true or nil
    return ctx
end

-- What one press is, as saved: { what, rule, score, from, note }.
local function itemName(item)
    local id = tonumber(tostring(item):match("(%d+)"))
    local ok, name = pcall(function() return id and A.ItemInfo and A.ItemInfo(id) end)
    return ok and type(name) == "string" and name or nil
end
function PR.Entry(step, rule, score, from, note)
    local what
    if step then what = step.spell or (step.item and (itemName(step.item) or step.item)) or step.other end
    return { what = what, rule = rule, score = score and math.floor(score + 0.5) or nil, from = from, note = note }
end

-- Every Flow button and every press now. frames(b) -> the button or nil (tests pass their own).
-- -> { at, sit, buttons = { [b] = { shown, presses = { [slot] = entry } } } }
function PR.Take(frames, ctx, count)
    frames = frames or PR.Frame
    local sit = PR.Situation()
    ctx = ctx or PR.Context(sit)
    count = count or (ns.buttons and ns.buttons.Count and ns.buttons.Count()) or 1
    -- (0.35.903) The day and Flow's version too: the pulls kept span sessions and versions, and a read
    -- of the diagnostics couldn't tell whether a pull ran before or after a fix.
    local rec = { at = date("%H:%M:%S"), day = date("%m-%d"), v = ns.Version and ns.Version() or nil, sit = sit, buttons = {} }
    -- (0.35.903) The form without a list comes with the context (PR.Context reads your form now), so a
    -- pull a test makes up isn't given the form you happened to reload in: a reload in Travel Form put a
    -- "no list" line under the test's own pull.
    rec.noList = ctx and ctx.noList or nil
    rec.keys = ctx and ctx.keys or nil
    -- (26.51.17) Your saved choices as one number: PressWatch.lua compares only pulls with the same ones.
    if ns.pressWatch and ns.pressWatch.PinSig and ns.db then rec.pins = ns.pressWatch.PinSig(ns.db.buttonPins) end
    -- (26.52.115) And what the buttons without Fight are laid out from; entry.steady: this is one of them.
    rec.layout = ns.buttonPlan and ns.buttonPlan.LayoutKey() or nil
    for b = 1, math.min(count, #PR.FRAMES) do
        local f = frames(b)
        local entry = { presses = {}, steady = ns.buttons and b > 1 and not ns.buttons.Has(b, "fight") or nil }
        if not (f and f.GetAttribute) then
            entry.missing = true
            for _, slot in ipairs(PR.SLOTS) do entry.presses[slot] = PR.Entry(nil, "empty") end
        else
            entry.shown = f.IsShown and f:IsShown() and true or false
            local names = PR.Names(b)
            local get = function(name) return f:GetAttribute(name) end
            for _, slot in ipairs(PR.SLOTS) do
                local okR, step = pcall(PR.ReadPress, get, names[slot])
                step = okR and step or nil
                local okW, rule, score, from, note = pcall(PR.Rule, b, slot, step, ctx)
                if not okW then rule, score, from, note = "?", nil, nil, tostring(rule) end
                entry.presses[slot] = PR.Entry(step, rule, score, from, note)
            end
        end
        rec.buttons[b] = entry
    end
    return rec
end

-- Pure: the last `max` kept, newest last; numbered.
function PR.Push(store, rec, max)
    store.list = store.list or {}
    rec.id = store.next or 1
    store.next = rec.id + 1
    store.list[#store.list + 1] = rec
    while #store.list > (max or PR.MAX) do table.remove(store.list, 1) end
    return rec
end

-- Pure: one press as text: "Claw(lock 100)", "Prowl(fill 87 list:stealth)", "-".
function PR.PressText(e)
    if not e then return "-" end
    if e.rule == "empty" then return "-" end
    if e.rule == "held" then return "-(held " .. tostring(e.note) .. ")" end
    local tags = { e.rule }
    if e.score then tags[#tags + 1] = tostring(e.score) end
    if e.from and e.from ~= e.rule then tags[#tags + 1] = e.from end
    if e.note then tags[#tags + 1] = e.note end
    return string.format("%s(%s)", tostring(e.what), table.concat(tags, " "))
end
-- Pure: when a pull was, as "12-10 21:30:10 v0.35.903" (a pull kept from before 0.35.903: the time only).
function PR.When(rec)
    local s = tostring(rec.at or "?")
    if rec.day then s = rec.day .. " " .. s end
    if rec.v then s = s .. " v" .. tostring(rec.v) end
    return s
end
-- Pure: a pull as one line.
function PR.Line(rec)
    if type(rec) ~= "table" then return "no pull recorded yet" end
    local parts = { string.format("#%s %s %s", tostring(rec.id or "?"), PR.When(rec), PR.SituationText(rec.sit)) }
    for b = 1, #PR.FRAMES do
        local e = rec.buttons and rec.buttons[b]
        if e then
            local p = {}
            if e.missing then p[1] = "(not made)"
            else
                for _, slot in ipairs(PR.SLOTS) do p[#p + 1] = PR.SHORT[slot] .. ":" .. PR.PressText(e.presses[slot]) end
                if e.shown == false then p[#p + 1] = "(hidden)" end
            end
            parts[#parts + 1] = "b" .. b .. " " .. table.concat(p, " ")
        end
    end
    local FN = ns.formsNoList
    local nl = FN and FN.Text and FN.Text(rec.noList)
    if nl then parts[#parts + 1] = nl end
    if rec.keys then parts[#parts + 1] = "b1 keys: " .. tostring(rec.keys) end
    return table.concat(parts, " || ")
end

function PR.Store() return ns.db and ns.db.pulls end
function PR.Last()
    local st = PR.Store()
    return st and st.list and st.list[#st.list] or nil
end
-- For a "[death]" line: what the keys held at the pull of the fight you died in.
function PR.DeathLine()
    local last = PR.Last()
    return "  keys at the pull: " .. (last and PR.Line(last) or "not recorded")
end
-- The snapshot's "--- pull": the situation now, then every pull kept, oldest first.
function PR.Lines()
    local out = { "situation now: " .. PR.SituationText(PR.Situation()) }
    local st = PR.Store()
    local list = st and st.list or {}
    if #list == 0 then out[#out + 1] = "no pull recorded yet (one is kept at the start of each fight)" end
    for _, rec in ipairs(list) do out[#out + 1] = "[pull] " .. PR.Line(rec) end
    -- (26.51.17) What they show: a spell on two presses, a spell of Flow's that moved (PressWatch.lua).
    if ns.pressWatch and ns.pressWatch.Lines and #list > 0 then
        local okW, lines = pcall(ns.pressWatch.Lines, list)
        for _, l in ipairs(okW and lines or {}) do out[#out + 1] = l end
    end
    return out
end

-- /flow buttons pull: the last pull, a line per button.
PR.NAMES = { key = "key", shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl+Shift" }
function PR.PrintLines(rec)
    rec = rec or PR.Last()
    if not rec then return { "no pull recorded yet: one is kept at the start of each fight" } end
    local out = { string.format("the last pull (#%s at %s): %s", tostring(rec.id or "?"), PR.When(rec), PR.SituationText(rec.sit)) }
    for b = 1, #PR.FRAMES do
        local e = rec.buttons and rec.buttons[b]
        if e then
            local p = {}
            if e.missing then p[1] = "not made"
            else
                for _, slot in ipairs(PR.SLOTS) do p[#p + 1] = PR.NAMES[slot] .. " " .. PR.PressText(e.presses[slot]) end
            end
            out[#out + 1] = string.format("  button %d%s: %s", b, e.shown == false and " (hidden)" or "", table.concat(p, ", "))
        end
    end
    local FN = ns.formsNoList
    local nl = FN and FN.Text and FN.Text(rec.noList)
    if nl then out[#out + 1] = "  " .. nl .. " (they'd take you out of it)" end
    if rec.keys then out[#out + 1] = "  button 1's modifier keys: " .. tostring(rec.keys) .. " (-: nothing can be on it in any form, left to your own binding)" end
    out[#out + 1] = "  (lock: the class's spell for the fight; deal / rare / fill / up: the plan; form: the form's; held: it would drop your form; ?: something else)"
    return out
end

-- The pull. Registered after every button's own PLAYER_REGEN_DISABLED (this file loads after
-- theirs, Flow.toc), so it reads what they just locked in.
-- (26.53.85) What the buttons hold is read in that very frame (a change of form or coming out of stealth may move them
-- in the next one); comparing it with the pulls before and the line in the log wait for the frames after.
-- later(fn): does that then (nil: at once).
function PR.OnPull(later)
    local st = PR.Store()
    if not st then return nil end
    local ok, rec = pcall(PR.Take)
    if not ok then ns:Log("pull", "couldn't record the pull: " .. tostring(rec)) return nil end
    PR.Push(st, rec, PR.MAX)
    local function rest()
        -- (26.51.17) A spell on two presses of a button, or one of Flow's moved between pulls of a form: Flow Problems.
        if ns.pressWatch and ns.pressWatch.Check then pcall(ns.pressWatch.Check, rec, st.list) end
        ns:Log("pull", PR.Line(rec))
    end
    if later then later(rest) else rest() end
    return rec
end
function PR.Later(fn) ns.perf.Soon("the pull: written down", fn) end
ns:On("PLAYER_REGEN_DISABLED", function() PR.OnPull(PR.Later) end)
