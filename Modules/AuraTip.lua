-------------------------------------------------------------------------------
-- Flow - AuraTip.lua (26.52.18)
-- The tooltip of a buff or debuff, wherever Flow draws one: Flow Buffs and Flow Unit Frames.
--
-- "When I hover over the buffs, I don't get anything in my tooltip. It'd be nice if we showed the same
-- information that shows when you hover over buffs on the unit frames for the default unit frames."
-- Flow's own tooltip had the name and the time left and never asked the game for the rest; Flow Unit
-- Frames' icons had none at all.
--
-- Now the game fills it, by the first of these ways that works (T.Fill):
--   instance  by the aura's own ID on the unit: always that aura, whatever moved since Flow read it
--   index     by its place among the unit's auras, looked for as you point (a place goes stale)
--   spell     the spell's tooltip (what it does), with the time left and "A debuff" from Flow
--   weapon    a stone, oil or poison on a weapon is no aura (26.52.28): the weapon's own tooltip, or the short one
--   short     the name and the time left, when the game gives nothing (it may hide auras in a fight)
-- Then the view's hint, if it has one. It is filled again T.EVERY seconds while you point, so the time
-- counts down; a row given to another buff fills it with that one at once (T.Changed); a buff that ended
-- closes it. Only the tooltip's own methods are called; nothing of the game's is hooked or replaced.
--
-- A view calls T.Attach(frame, get, opts) once and T.Changed(frame) when it draws the frame again.
--   get(frame) -> { unit, name, harm, inst, spell, at, who, view, hint, plain, slot, says } or nil when it shows no aura
--     inst: the aura's instance ID; at: when it runs out (math.huge: no end); who: whose auras they are, when
--     the unit can become someone else (a target); view: the view's name for the diagnostics; plain: not an
--     aura (Flow Buffs' row in edit mode), only its name and the hint; slot: a weapon's slot, for what is on that
--     weapon; says: lines the short tooltip has under the name.
--   opts.anchor: the side it opens on when tooltips open beside what you point at; opts.clicks: the frame
--     takes clicks too (else they go through it to the world).
-- The diagnostics' "--- aura tooltips" (T.Lines) says which way the last ones were filled and why a better
-- one failed, and whether something else closed the tooltip or lay over the row.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local T = {}
ns.auraTip = T

T.EVERY = 0.2    -- seconds between fills while you point (the game's own pace)
T.AGAIN = 3      -- a tooltip something else closed while you point is put back this often, then left
T.WAYS = { "instance", "index", "spell", "weapon", "short" }
T.SAYS = { instance = "the game's, by the aura's ID", index = "the game's, by its place among the auras",
    spell = "the spell's tooltip", weapon = "the weapon's own", short = "Flow's short one" }
T.NO_TEXT = "The game gives no description just now."
T.NOTHING, T.NOT_THERE, T.HIDDEN = "nothing", "not among the auras", "the game hides the auras"

local function finite(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end

-------------------------------------------------------------------------------
-- Which aura
-------------------------------------------------------------------------------
-- One aura as the game has it now: name, instance ID, end; nil when there's none at i; false when refused.
local function auraAt(unit, i, filter)
    local U = C_UnitAuras
    if U and U.GetAuraDataByIndex then
        local ok, a = pcall(U.GetAuraDataByIndex, unit, i, filter)
        if not ok then return false end
        if type(a) ~= "table" then return nil end
        return { name = A.Safe(a.name), inst = A.Safe(a.auraInstanceID), at = A.Safe(a.expirationTime) }
    end
    local older = (filter == "HARMFUL") and UnitDebuff or UnitBuff
    if not older then return false end
    local ok, name, _, _, _, _, at = pcall(older, unit, i)
    if not ok then return false end
    if issecretvalue and issecretvalue(name) then return {} end
    if not name then return nil end
    return { name = name, at = A.Safe(at) }
end
-- A unit's auras in the game's order, each only as far as the game says; nil when it won't say.
function T.Read(unit, filter)
    local out = {}
    for i = 1, 40 do
        local a = auraAt(unit, i, filter)
        if a == false then return nil end
        if not a then break end
        if type(a.at) == "number" and a.at <= 0 then a.at = math.huge end
        out[i] = a
    end
    return out
end
-- Pure: the place of aura a in a list just read: by its ID; else by its name and end; else by a name only one
-- has. -> index, or nil and why. Never a guess between two of one name.
function T.IndexOf(list, a)
    if type(list) ~= "table" then return nil, T.HIDDEN end
    local byName, names, unread = nil, 0, false
    for i, x in ipairs(list) do
        if a.inst ~= nil and x.inst ~= nil then
            if x.inst == a.inst then return i end
        elseif x.name == nil then
            unread = true
        elseif x.name == a.name then
            if x.at ~= nil and x.at == a.at then return i end
            byName, names = i, names + 1
        end
    end
    if names == 1 then return byName end
    if names > 1 then return nil, "more than one of that name" end
    return nil, unread and T.HIDDEN or T.NOT_THERE
end
-- Pure: what tells one aura from another on a frame.
function T.Key(a)
    if not a then return nil end
    if a.slot then return "slot" .. a.slot .. ":" .. tostring(a.name) end
    local id = a.inst ~= nil and ("#" .. tostring(a.inst)) or (tostring(a.name) .. ":" .. tostring(a.spell))
    return (a.harm and "-" or "+") .. id .. "@" .. tostring(a.who or a.unit)
end
-- Does the game say this aura is no longer on the unit? (Refused or hidden: no, it isn't known.)
function T.Gone(a)
    local U = C_UnitAuras
    if a.inst == nil or not (U and U.GetAuraDataByAuraInstanceID) then return false end
    local ok, d = pcall(U.GetAuraDataByAuraInstanceID, a.unit, a.inst)
    if not ok or (issecretvalue and issecretvalue(d)) then return false end
    return d == nil
end
-- Pure: has the aura ended, now that only `way` works? best: the best way that worked for this same aura
-- before; why: what each way said; gone: does the game say it's gone (T.Gone).
function T.Ended(best, way, why, gone)
    if way ~= "spell" and way ~= "short" then return false end
    if best == "instance" then return why.instance == T.NOTHING and gone == true end
    if best == "index" then return why.index == T.NOT_THERE end
    return false
end

-------------------------------------------------------------------------------
-- Filling it
-------------------------------------------------------------------------------
-- The methods that may do it, by way: a client has some of them (the diagnostics list which).
T.METHODS = {
    instance = { HELPFUL = { "SetUnitAuraByAuraInstanceID", "SetUnitBuffByAuraInstanceID" },
                 HARMFUL = { "SetUnitAuraByAuraInstanceID", "SetUnitDebuffByAuraInstanceID" } },
    index = { HELPFUL = { "SetUnitAura", "SetUnitBuff" }, HARMFUL = { "SetUnitAura", "SetUnitDebuff" } },
    spell = { HELPFUL = { "SetSpellByID" }, HARMFUL = { "SetSpellByID" } },
    weapon = { HELPFUL = { "SetInventoryItem" }, HARMFUL = { "SetInventoryItem" } },
}

-- Fills tooltip tt for aura a and shows it. env (tests pass their own): own() makes tt this frame's again when a
-- failed try let it go; read(unit, filter) the unit's auras now. -> the way that worked, { [way] = why it didn't }
function T.Fill(tt, a, env)
    local own, read = env and env.own or nil, env and env.read or T.Read
    local filter = a.harm and "HARMFUL" or "HELPFUL"
    local why, way = {}, nil
    local function try(kind, ...)
        local said = "this client has no such call"
        for _, m in ipairs(T.METHODS[kind][filter]) do
            if type(tt[m]) == "function" then
                if own then own() end
                tt:ClearLines()   -- (so lines counted after are this try's, not the last fill's)
                local ok, res = pcall(tt[m], tt, ...)
                if not ok then
                    said = "error: " .. tostring(A.Safe(res) or "hidden"):sub(1, 160)
                elseif A.Safe(res) == false then
                    said = T.NOTHING
                else
                    local okN, n = pcall(tt.NumLines, tt)
                    n = okN and A.Safe(n) or nil
                    if n ~= 0 then way = kind return end
                    said = T.NOTHING
                end
            end
        end
        why[kind] = said
    end
    if a.slot then
        try("weapon", a.unit, a.slot)
    elseif not a.plain then
        if a.unit and a.inst ~= nil then try("instance", a.unit, a.inst, filter) else why.instance = "no instance ID read" end
        if not way then
            local i, no
            if a.unit then i, no = T.IndexOf(read(a.unit, filter), a) else no = "no unit" end
            if i then try("index", a.unit, i, filter) else why.index = no end
        end
        if not way then
            if type(a.spell) == "number" then try("spell", a.spell) else why.spell = "no spell ID read" end
        end
    end
    if not way then
        way = "short"
        if own then own() end
        tt:ClearLines()
        tt:SetText(a.name or "?", 1, 0.82, 0)
    end
    -- What the spell's tooltip and the short one don't say by themselves.
    if not a.plain and (way == "spell" or way == "short") then
        if way == "short" then for _, l in ipairs(a.says or {}) do tt:AddLine(l, 1, 1, 1) end end
        local left = finite(a.at) and math.max(0, a.at - GetTime()) or nil
        if left then tt:AddLine((ns.buffStrip.Time(left) or "") .. " left", 1, 1, 1)
        elseif a.at == math.huge then tt:AddLine("No end", 0.7, 0.7, 0.7) end
        if a.harm then tt:AddLine("A debuff", 1, 0.3, 0.3) end
        if way == "short" then tt:AddLine(T.NO_TEXT, 0.7, 0.7, 0.7, true) end
    end
    if a.hint then tt:AddLine(a.hint, 0.6, 0.6, 0.6) end
    tt:Show()
    return way, why
end
-- Pure: why each better way than `way` failed, in words; "" when it was the best one.
function T.WhyText(way, why)
    local out = {}
    for _, w in ipairs(T.WAYS) do
        if w == way or way == "weapon" then break end
        -- (A weapon's enchant has only the weapon to ask, an aura never does.)
        if (w == "weapon") == (why ~= nil and why.weapon ~= nil) then
            out[#out + 1] = w .. ": " .. tostring(why and why[w] or "not tried")
        end
    end
    return table.concat(out, "; ")
end

-------------------------------------------------------------------------------
-- While you point at one
-------------------------------------------------------------------------------
T.stats = { hovers = 0, ways = {}, closed = 0, covered = 0 }
local hover    -- { f, get, anchor, key, best, ended, again }
local driver
function T.Hovering() return hover and hover.f or nil end
local function tooltip() return T.tt or GameTooltip end   -- (T.tt: a test's stand-in)

local function ownIt(tt, h)
    if tt == GameTooltip then ns.Tip(h.f, h.anchor) else tt:SetOwner(h.f, h.anchor) end
end
-- Whose is the tooltip now: "ours" (this frame's, on screen), "other" (someone else's), "none" (closed).
function T.Whose(tt, f)
    if not tt:IsShown() then return "none" end
    if tt.IsOwned and not tt:IsOwned(f) then return "other" end
    return "ours"
end
local function note(a, way, why)
    local s = T.stats
    s.hovers = s.hovers + 1
    s.ways[way] = (s.ways[way] or 0) + 1
    local fight = InCombatLockdown() and true or false
    s[fight and "fight" or "calm"] = { view = a.view, name = a.name, harm = a.harm, way = way, why = T.WhyText(way, why), when = date("%H:%M:%S") }
    return s[fight and "fight" or "calm"]
end

local function stop()
    hover = nil
    if driver then driver:Hide() end
end
local function fill(h, a)
    local tt = tooltip()
    local way, why = T.Fill(tt, a, { own = function()
        if not (tt.IsOwned and tt:IsOwned(h.f)) then ownIt(tt, h) end
    end })
    if T.Ended(h.best, way, why, why.instance == T.NOTHING and T.Gone(a)) then
        h.ended = true
        tt:Hide()
        return way, why
    end
    if way == "instance" or (way == "index" and h.best ~= "instance") then h.best = way end
    return way, why
end
-- The pointed-at frame again: its aura's time, another aura, or none (closed). drawn: a view just drew it, so
-- only another aura matters (the timer does the rest).
function T.Refresh(drawn)
    local h = hover
    if not h then return end
    local a = h.f:IsVisible() and h.get(h.f) or nil
    if not a then T.Leave(h.f) return end
    local key = T.Key(a)
    local other = key ~= h.key
    if drawn and not other then return end
    if other then h.key, h.best, h.ended, h.again = key, nil, nil, 0 end
    if h.ended then return end
    local whose = T.Whose(tooltip(), h.f)
    if h.rec and h.rec.stood == nil and not other then h.rec.stood = whose end
    if whose == "other" then return end   -- (someone else's tooltip is up: not ours to write in)
    if whose == "none" and not other then
        if h.again >= T.AGAIN then return end
        h.again = h.again + 1
        T.stats.closed = T.stats.closed + 1
    end
    fill(h, a)
end
function T.Enter(f, get, anchor)
    local a = get(f)
    if not a then return end
    local h = { f = f, get = get, anchor = anchor, key = T.Key(a), again = 0 }
    hover = h
    ownIt(tooltip(), h)
    local way, why = fill(h, a)
    if not a.plain then h.rec = note(a, way, why) end
    if not driver then
        driver = CreateFrame("Frame")
        driver:Hide()
        ns.perf.SetOnUpdate(driver, function(self, dt)
            self.acc = (self.acc or 0) + (dt or 0)
            if self.acc < T.EVERY then return end
            self.acc = 0
            T.Refresh()
        end)
    end
    driver.acc = 0
    driver:Show()
end
function T.Leave(f)
    local tt = tooltip()
    if hover and hover.f == f then stop() end
    if not tt.IsOwned or tt:IsOwned(f) then tt:Hide() end
end
-- A view drew this frame again: another aura in it is shown at once, never the old one's words.
function T.Changed(f)
    if hover and hover.f == f then T.Refresh(true) end
end

function T.Attach(f, get, opts)
    local anchor = opts and opts.anchor or "ANCHOR_BOTTOMRIGHT"
    f:SetScript("OnEnter", function(self) T.Enter(self, get, anchor) end)
    f:SetScript("OnLeave", T.Leave)
    -- (After the scripts: on this client an OnEnter turns the whole mouse on, clicks too.)
    if opts and opts.clicks then f:EnableMouse(true) else ns.HoverOnly(f) end
end

-------------------------------------------------------------------------------
-- For the diagnostics
-------------------------------------------------------------------------------
-- The mouse stands in one of these frames but the frame wasn't told: something lies over it (or it takes no
-- mouse). A view with a timer asks now and then. under() -> the names of the frames under the mouse.
function T.Covered(list, under)
    for _, f in ipairs(list) do
        if f:IsVisible() and f:IsMouseOver() then
            if hover and hover.f == f then return false end
            local names = (under or ns.clickCheck.Under)()
            T.stats.covered = T.stats.covered + 1
            T.stats.coveredBy = names[1] or "nothing (the row didn't hear the mouse)"
            return true
        end
    end
    return false
end
function T.LastLine(what, r)
    if not r then return "  last one " .. what .. ": none this session" end
    return string.format("  last one %s: %s%s in %s at %s: %s%s; a moment later %s", what, tostring(r.name or "?"),
        r.harm and " (a debuff)" or "", tostring(r.view or "?"), r.when, T.SAYS[r.way] or tostring(r.way),
        r.why ~= "" and (" (" .. r.why .. ")") or "",
        r.stood == "ours" and "still up" or r.stood == "other" and "another tooltip had taken its place"
            or r.stood == "none" and "something had closed it" or "you had moved off")
end
function T.Lines()
    local s, ways, has = T.stats, {}, {}
    for _, w in ipairs(T.WAYS) do ways[#ways + 1] = w .. " " .. (s.ways[w] or 0) end
    local seen = {}
    for _, w in ipairs({ "instance", "index", "spell", "weapon" }) do
        for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
            for _, m in ipairs(T.METHODS[w][filter]) do
                if not seen[m] then
                    seen[m] = true
                    has[#has + 1] = m .. (type(GameTooltip[m]) == "function" and " yes" or " no")
                end
            end
        end
    end
    return {
        string.format("aura tooltips: %d buffs and debuffs pointed at this session; filled by: %s", s.hovers, table.concat(ways, ", ")),
        "  this client has: " .. table.concat(has, ", "),
        T.LastLine("out of a fight", s.calm),
        T.LastLine("in a fight", s.fight),
        string.format("  closed by something else while you pointed: %d; the mouse on a Flow Buffs row that didn't get it: %d time(s)%s",
            s.closed, s.covered, s.coveredBy and (", last under " .. s.coveredBy) or ""),
    }
end
