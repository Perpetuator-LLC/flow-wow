-------------------------------------------------------------------------------
-- Flow - Rotation/PressWatch.lua
-- (26.51.17) Two things a press must never do, said in Flow Problems and under the diagnostics' "--- pull".
--
-- "I'm seeing that the Faerie Fire shows both for Alt and Control, and then it's kind of switching between
-- those ... on the opening it's for Control, but then when I'm in battle it switches to Alt."
--   twice   one spell on two of a button's presses at the pull
--   moved   a spell Flow placed (the fight's order, "order" in the pull record) on one press in one pull and
--           another press in another pull of the same form: hidden or not, the same form is one layout
--           (Situations.lua S.Kin). Only pulls of one Flow version and the same choices of yours (Flow Buttons) are
--           compared: an update or a change you made in Flow Buttons may move a spell on purpose.
-- Read from what the buttons held at each pull (PullRecord.lua's records), after the record is written.
-- Nothing on a timer; it sets nothing on the buttons.
-------------------------------------------------------------------------------

local _, ns = ...
local PW = {}
ns.pressWatch = PW

PW.SLOTS = { "key", "shift", "ctrl", "alt", "more" }
PW.MODS = { "shift", "ctrl", "alt", "more" }
PW.NAMES = { key = "key", shift = "Shift", ctrl = "Ctrl", alt = "Alt", more = "Ctrl + Shift" }

local function pressOf(rec, b, slot)
    local btn = rec and rec.buttons and rec.buttons[b]
    return btn and btn.presses and btn.presses[slot] or nil
end
local function buttonsOf(rec)
    local out = {}
    for b in pairs(rec and rec.buttons or {}) do if type(b) == "number" then out[#out + 1] = b end end
    table.sort(out)
    return out
end

-- Pure: the spells on two (or more) of a button's Shift, Ctrl, Alt and Ctrl + Shift in one pull.
-- rec: a pull record. -> { { b, what, slots = { slot, ... } } }
function PW.Twice(rec)
    local out = {}
    for _, b in ipairs(buttonsOf(rec)) do
        local at, order = {}, {}
        for _, slot in ipairs(PW.MODS) do
            local e = pressOf(rec, b, slot)
            local what = e and e.what
            if what then
                if not at[what] then at[what] = {}; order[#order + 1] = what end
                table.insert(at[what], slot)
            end
        end
        for _, what in ipairs(order) do
            if #at[what] > 1 then out[#out + 1] = { b = b, what = what, slots = at[what] } end
        end
    end
    return out
end

-- Pure: the form a pull's layout is: being hidden is its form's (Cat Form), a form that is itself hiding (a
-- rogue's Stealth, should the game call it a form) no form's. isHiding(name) -> bool.
function PW.Family(sit, isHiding)
    local f = type(sit) == "table" and sit.form or nil
    if type(f) ~= "string" or f == "" or (isHiding and isHiding(f)) then return "none" end
    return f
end
-- Pure: the situation's words for a pull ("Cat Form, in a fight"; "Hidden (Prowl, Stealth), in a fight").
function PW.SitName(sit)
    local S = ns.situations
    sit = type(sit) == "table" and sit or {}
    if not S then return tostring(sit.form or "no form") .. (sit.stealthed and ", stealthed" or "") end
    return S.Name(S.Key(S.FormKey(sit.form, sit.stealthed), "fight"))
end
-- Pure: your saved choices (ButtonPins.lua's store) as one short number, kept with each pull (PullRecord.lua
-- PR.Take): only pulls with the same choices are compared. Two stores with the same choices give the same number.
function PW.PinSig(store)
    local parts = {}
    for b, row in pairs(type(store) == "table" and store or {}) do
        for slot, conds in pairs(type(row) == "table" and row or {}) do
            for key, p in pairs(type(conds) == "table" and conds or {}) do
                if type(p) == "table" then
                    parts[#parts + 1] = table.concat({ tostring(b), tostring(slot), tostring(key),
                        tostring(p.spell or p.item or (p.pick and "pick") or (p.flow and "flow") or "") }, "\1")
                end
            end
        end
    end
    if #parts == 0 then return 0 end
    table.sort(parts)
    local text, h = table.concat(parts, "\2"), 5381
    for i = 1, #text do h = (h * 33 + text:byte(i)) % 2147483647 end
    return h
end
-- Pulls compared with each other: one Flow version, one form, the same choices of yours (rec.pins).
local function groupOf(rec, isHiding)
    return table.concat({ tostring(rec.v), PW.Family(rec.sit, isHiding), tostring(rec.pins) }, "|")
end
-- Pure: what one pull (rec) moved against the latest earlier place of each spell in pulls of its group. -> as PW.Moves
function PW.MovedNow(list, rec, isHiding)
    local out = {}
    if not rec then return out end
    local group, seen = groupOf(rec, isHiding), {}
    for _, r in ipairs(list or {}) do
        if r ~= rec and groupOf(r, isHiding) == group then
            for _, b in ipairs(buttonsOf(r)) do
                for _, slot in ipairs(PW.SLOTS) do
                    local e = pressOf(r, b, slot)
                    if e and e.what and e.rule == "order" then seen[e.what] = { b = b, slot = slot, sit = PW.SitName(r.sit) } end
                end
            end
        end
    end
    for _, b in ipairs(buttonsOf(rec)) do
        for _, slot in ipairs(PW.SLOTS) do
            local e = pressOf(rec, b, slot)
            local was = e and e.what and e.rule == "order" and seen[e.what]
            if was and (was.b ~= b or was.slot ~= slot) then
                out[#out + 1] = { what = e.what, family = PW.Family(rec.sit, isHiding), a = was, z = { b = b, slot = slot, sit = PW.SitName(rec.sit) } }
            end
        end
    end
    return out
end
-- Pure: every spell of Flow's fight order on another press in another pull of its group (each spell once a
-- group: the first place seen and the first other). list: pull records, oldest first; isHiding (PW.Family's).
--   -> { { what, family, v, a = { b, slot, sit }, z = { b, slot, sit } } }
function PW.Moves(list, isHiding)
    local out, at, said = {}, {}, {}
    for _, rec in ipairs(list or {}) do
        local fam = PW.Family(rec.sit, isHiding)
        local group = groupOf(rec, isHiding)
        at[group] = at[group] or {}
        local seen = at[group]
        for _, b in ipairs(buttonsOf(rec)) do
            for _, slot in ipairs(PW.SLOTS) do
                local e = pressOf(rec, b, slot)
                if e and e.what and e.rule == "order" then
                    local here = { b = b, slot = slot, sit = PW.SitName(rec.sit) }
                    local was = seen[e.what]
                    if not was then seen[e.what] = here
                    elseif (was.b ~= b or was.slot ~= slot) and not said[group .. e.what] then
                        said[group .. e.what] = true
                        out[#out + 1] = { what = e.what, family = fam, v = rec.v, a = was, z = here }
                    end
                end
            end
        end
    end
    return out
end
-- (26.52.115) Pure: a heal, a cure, a buff or a res on another press in another pull, whatever the form: on a button
-- without Fight each has one press (SteadyPress.lua). Pulls of one Flow version, the same choices of yours and the same
-- layout (your jobs, the spells you know, a potion or none) are compared. only: that pull's alone (nil: every pull's).
--   -> as PW.Moves
PW.STEADY_RULES = { home = true, deal = true, rare = true, fill = true }
function PW.Strays(list, only)
    local out, at, said = {}, {}, {}
    for _, rec in ipairs(list or {}) do
        if rec.layout then
            local group = table.concat({ tostring(rec.v), tostring(rec.pins), rec.layout }, "|")
            at[group] = at[group] or {}
            for _, b in ipairs(buttonsOf(rec)) do
                for _, slot in ipairs(rec.buttons[b].steady and PW.SLOTS or {}) do
                    local e = pressOf(rec, b, slot)
                    if e and e.what and PW.STEADY_RULES[e.rule] then
                        local here = { b = b, slot = slot, sit = PW.SitName(rec.sit) }
                        local was = at[group][e.what]
                        if was and (was.b ~= b or was.slot ~= slot) and not said[group .. e.what] and (not only or only == rec) then
                            said[group .. e.what] = true
                            out[#out + 1] = { what = e.what, v = rec.v, a = was, z = here }
                        end
                        at[group][e.what] = here
                    end
                end
            end
        end
    end
    return out
end
local function place(p) return string.format("button %d %s (%s)", p.b, PW.NAMES[p.slot] or p.slot, p.sit) end
-- Pure: the words for each.
function PW.TwiceText(e)
    local names = {}
    for _, slot in ipairs(e.slots or {}) do names[#names + 1] = PW.NAMES[slot] or slot end
    return string.format("%s on %s of one button at the pull", tostring(e.what), table.concat(names, " and "))
end
function PW.MoveText(m)
    -- (Each pair said one way round, so Flow Problems counts it once.)
    local a, z = place(m.a), place(m.z)
    if z < a then a, z = z, a end
    return string.format("%s, Flow's own, moved: %s, then %s", tostring(m.what), a, z)
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------
local function isHiding(name)
    local SR = ns.spellRoles
    return SR and SR.Of and (SR.Of(name)) == "stealth" or false
end
-- At the pull, once its record is written (PullRecord.lua PR.OnPull): each one found, a problem.
function PW.Check(rec, list)
    local Pr = ns.problems
    if not (Pr and Pr.Note and rec) then return 0 end
    local n = 0
    for _, e in ipairs(PW.Twice(rec)) do
        Pr.Note("press", "button " .. e.b, PW.TwiceText(e))
        n = n + 1
    end
    -- (Only what this pull moved: its places against the earlier pulls'.)
    for _, m in ipairs(PW.MovedNow(list, rec, isHiding)) do
        Pr.Note("press", "button " .. m.z.b, PW.MoveText(m))
        n = n + 1
    end
    for _, m in ipairs(PW.Strays(list, rec)) do
        Pr.Note("press", "button " .. m.z.b, PW.MoveText(m))
        n = n + 1
    end
    return n
end
-- Under "--- pull": what the kept pulls show.
function PW.Lines(list)
    local out = {}
    local twice = 0
    for _, rec in ipairs(list or {}) do
        for _, e in ipairs(PW.Twice(rec)) do
            twice = twice + 1
            if twice <= 5 then out[#out + 1] = string.format("  #%s: %s", tostring(rec.id), PW.TwiceText(e)) end
        end
    end
    local moves = PW.Moves(list, isHiding)
    -- (26.51.18) A move in pulls of an older Flow is history, not news: it's marked so, and the count says how
    -- many are this version's, so a fix isn't read as broken by the pulls kept from before it.
    local now = ns.Version and ns.Version() or nil
    local mine = 0
    for i, m in ipairs(moves) do
        local old = now and m.v ~= now
        if not old then mine = mine + 1 end
        if i <= 8 then
            out[#out + 1] = string.format("  v%s%s: %s", tostring(m.v), old and " (an older Flow)" or "", PW.MoveText(m))
        end
    end
    table.insert(out, 1, string.format("presses kept (%d pulls): %s on two presses of one button, %s of Flow's moved between the pulls of one form%s",
        #(list or {}), twice == 0 and "no spell" or (twice .. " time(s) a spell"), #moves == 0 and "none" or (#moves .. " spell(s)"),
        (#moves > 0 and now) and string.format(" (%d in this version, %s)", mine, tostring(now)) or ""))
    local strays = PW.Strays(list)
    out[#out + 1] = string.format("  heals, cures and buffs on the buttons without Fight: %s", #strays == 0 and "each on one press in every form" or (#strays .. " moved"))
    for i, m in ipairs(strays) do if i <= 8 then out[#out + 1] = string.format("  v%s: %s", tostring(m.v), PW.MoveText(m)) end end
    return out
end
