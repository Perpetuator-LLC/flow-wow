-------------------------------------------------------------------------------
-- Flow - Rotation/SpellQueueLog.lua
-- (26.53.62) What the game does with presses made during a cast, counted, so nobody has to guess (SpellQueue.lua).
--
-- Three things about this client only the game can say, and one evening's play answers them under "--- spell queue":
--   how long the window is     for each press during a cast or a global cooldown: how long before the end it came, and
--                              whether its spell followed. The longest that were kept and the shortest that were refused
--                              stand on either side of the window
--   can it be made longer      the game's setting (SpellQueueWindow), its default, whether it's locked, and for each value
--                              you've chosen what the game made of it; presses are counted apart for each value
--   does holding a key cast    a key held for two seconds or more: how often its spell began meanwhile, with the game's own
--                              "press and hold" setting as it was
--
-- And the setting itself, among the suggested WoW settings: "Queue a spell this early". Flow never changes it by itself.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = {}
ns.spellQueueLog = L

L.STEP = 0.1       -- seconds a row of the table
L.TOP = 2          -- presses longer before the end than this stand in one row
L.EDGE = 5         -- how many of the longest kept and shortest refused are remembered
L.SETS = 6         -- how many settings' counts are kept
L.ODD = 8          -- how many disagreements
L.HOLD = 2         -- seconds a key is down to count as held
L.AGAIN = 4        -- a button pressed again within this, with no word of the key coming up: still the same hold
L.HOLDS = 10
L.CHOICES = { 200, 400, 600, 800, 1000 }   -- milliseconds (400: WoW's own)

local function db() return ns.db and ns.db.spellQueue end
ns:OnLoad(function(saved)
    saved.spellQueue = saved.spellQueue or {}
    local d = saved.spellQueue
    d.by, d.odd, d.holds, d.asked = d.by or {}, d.odd or {}, d.holds or {}, d.asked or {}
end)
-- (Shared by your characters: it's the game that is measured, not one of them.)
ns:Register("testAside", "spell queue saved", { of = db, empty = { "by", "odd", "holds", "asked" } })
ns:Register("testAside", "spell queue keys", { of = function() return L end, empty = { "down" } })

-------------------------------------------------------------------------------
-- Each press
-------------------------------------------------------------------------------
-- Pure: what a press came to. -> "followed", "refused" (too early), "other" (refused for something else), "replaced", "nothing"
function L.Outcome(p, tooSoon)
    if p.refused then return (p.est == "early" or tooSoon(p.words)) and "refused" or "other" end
    if p.how == "followed" then return "followed" end
    if p.how == "replaced" then return "replaced" end
    return "nothing"
end
-- Pure: may it say something about the window? Not when the cast's end moved, the spell had a cooldown of its own, it went
-- at once, or it was pressed in a channel (that ends when you press).
function L.Counts(p) return not (p.moved or p.cd or p.how == "at once" or p.kind == "channel") and (p.left or 0) > 0 end
-- Pure: v put into a list of the L.EDGE largest (or smallest).
function L.Edge(list, v, smallest)
    list[#list + 1] = math.floor(v * 1000 + 0.5) / 1000
    table.sort(list, function(a, b) if smallest then return a < b end return a > b end)
    list[L.EDGE + 1] = nil
    return list
end
-- Adds a press to a setting's counts (r).
function L.Add(r, p, what)
    r.n = (r.n or 0) + 1
    r.rows = r.rows or {}
    local key = math.min(math.floor(p.left / L.STEP + 0.001), math.floor(L.TOP / L.STEP + 0.5))
    local row = r.rows[key] or {}
    r.rows[key] = row
    row[what] = (row[what] or 0) + 1
    if what == "followed" then
        r.kept = L.Edge(r.kept or {}, p.left)
        local after = math.max(0, p.after or 0)
        r.after, r.afterMost = (r.after or 0) + after, math.max(r.afterMost or 0, after)
        -- (Whether the game's own answer said it waited: only where it could, another spell than the one being cast.)
        if p.spell ~= p.during and p.t + (ns.spellQueue.ASK or 0) < p.free then
            local k = p.told and "yes" or "no"
            r[k] = (r[k] or 0) + 1
        end
        if p.sent then
            local k = p.sent < p.free - 0.02 and "sentEarly" or "sentLate"
            r[k] = (r[k] or 0) + 1
        end
    elseif what == "refused" then
        r.refused = L.Edge(r.refused or {}, p.left, true)
    end
end
local function set(d, key)
    local r = d.by[key]
    if r then r.at = time(); return r end
    local n, oldest = 0, nil
    for k, v in pairs(d.by) do
        n = n + 1
        if not oldest or (v.at or 0) < (d.by[oldest].at or 0) then oldest = k end
    end
    if n >= L.SETS and oldest then d.by[oldest] = nil end
    r = { at = time() }
    d.by[key] = r
    return r
end
function L.Keep(p)
    local d = db()
    if not (d and p) then return end
    if p.odd then
        table.insert(d.odd, { at = date("%d %b %H:%M:%S"), spell = p.spell, left = p.left, during = p.during, kind = p.kind, what = p.odd, win = p.win })
        while #d.odd > L.ODD do table.remove(d.odd, 1) end
        d.odds = (d.odds or 0) + 1
    end
    if not L.Counts(p) then d.aside = (d.aside or 0) + 1 return end
    L.Add(set(d, tostring(ns.spellQueue.ms or "none")), p, L.Outcome(p, ns.spellQueue.TooSoon))
end
-- Has the game's own answer proved itself on this client? (All settings together.)
function L.Tells()
    local d = db()
    local yes, no = 0, 0
    for _, r in pairs(d and d.by or {}) do yes, no = yes + (r.yes or 0), no + (r.no or 0) end
    return ns.spellQueue.Tells(yes, no), yes, no
end

-- Pure: what the counts say of the window, in words. kept: the longest before the end that were cast; refused: the shortest
-- that weren't. (The very last on each side may be a slow frame or a slow server, so the second of each is used.)
function L.Verdict(kept, refused)
    kept, refused = kept or {}, refused or {}
    local lo, hi = kept[2], refused[2]
    if #kept < 3 and #refused < 3 then return "too few presses to say yet" end
    if lo and hi and lo <= hi + 0.05 then return string.format("the window is between %.2f and %.2f s", math.min(lo, hi), math.max(lo, hi)), (lo + hi) / 2 end
    if lo and hi then return string.format("no clear edge: kept up to %.2f s before the end, refused from %.2f s", lo, hi) end
    if lo then return string.format("at least %.2f s (no press was refused as too early)", lo), lo end
    if hi then return string.format("less than %.2f s (no press was kept)", hi), hi end
    return "too few presses to say yet"
end

-------------------------------------------------------------------------------
-- A key held down
-------------------------------------------------------------------------------
L.down = {}   -- { [press] = { t, spell, casts, downs } }
-- A click of one of the buttons: the key down, or up again. (nil: this client doesn't say which.)
function L.Key(btn, button, down, spell, now)
    if down == nil then return end
    local id = tostring(btn.GetName and btn:GetName() or btn) .. ":" .. tostring(button)
    local h = L.down[id]
    if down then
        -- (Not the line: its key is bound to Interact while the line is out, so its coming up may never be told.)
        if spell == ns.spellQueue.LINE then L.down[id] = nil return end
        if h and now - h.last < L.AGAIN then h.downs, h.last = h.downs + 1, now
        else L.down[id] = { t = now, last = now, spell = spell, casts = 0, downs = 1 } end
        return
    end
    L.down[id] = nil
    local d = db()
    if not (h and d) or now - h.t < L.HOLD then return end
    table.insert(d.holds, { spell = h.spell, secs = math.floor((now - h.t) * 10 + 0.5) / 10, casts = h.casts, downs = h.downs, hold = L.Read("ActionButtonUseKeyHeldDown"),
        keydown = L.Read("ActionButtonUseKeyDown") })
    while #d.holds > L.HOLDS do table.remove(d.holds, 1) end
    return d.holds[#d.holds]
end
function L.Went(spell)
    for _, h in pairs(L.down) do if h.spell == spell then h.casts = h.casts + 1 end end
end
local function went(unit, _, id)
    if unit ~= "player" or not next(L.down) then return end
    id = A.Safe(id)
    local name = id and A.SpellInfo(id)
    if name then L.Went(name) end
end
-- (A cast counts as it ends, an instant spell as it goes, a channel as it starts: the game says SUCCEEDED for each, once.)
ns:On("UNIT_SPELLCAST_SUCCEEDED", went)

-------------------------------------------------------------------------------
-- The game's settings
-------------------------------------------------------------------------------
-- A game setting as it is: its value, its default, and what's special about it ("locked"), nil when this client has none.
function L.Read(name)
    local ok, v = pcall(GetCVar or tostring, name)
    v = GetCVar and ok and A.Safe(v) or nil
    if v == nil then return nil end
    local okD, def = pcall(GetCVarDefault or tostring, name)
    local more = {}
    if C_CVar and C_CVar.GetCVarInfo then
        local okI, _, _, _, _, locked, secure, readOnly = pcall(C_CVar.GetCVarInfo, name)
        if okI then
            if A.Safe(locked) then more[#more + 1] = "locked" end
            if A.Safe(secure) then more[#more + 1] = "not to be set in a fight" end
            if A.Safe(readOnly) then more[#more + 1] = "read only" end
        end
    end
    return tostring(v), GetCVarDefault and okD and tostring(A.Safe(def)) or "not said", table.concat(more, ", ")
end
local function said(name)
    local v, def, more = L.Read(name)
    if v == nil then return name .. ": this client has no such setting" end
    return string.format("%s: %s (default %s%s)", name, v, def, more ~= "" and ", " .. more or "")
end
-- Sets the window as you chose it, and reads back what the game made of it. write: the game's, or a test's.
function L.Choose(ms, write, read)
    write = write or function(v) SetCVar(ns.spellQueue.CVAR, tostring(v)) end
    read = read or ns.spellQueue.Setting
    local ok, err = pcall(write, ms)
    local got = read()
    local d = db()
    if d then d.asked[tostring(ms)] = ok and (got and tostring(got) or "nothing") or ("error: " .. tostring(err)) end
    ns.spellQueue.win = nil
    if got ~= ms then ns:Print(string.format("the game kept it at %s ms.", tostring(got or "?"))) end
    return got
end
-- Pure: the choices to show: the five, and what it's set to now when it's none of them.
function L.Options(now)
    local list, has = {}, false
    for _, ms in ipairs(L.CHOICES) do list[#list + 1] = ms; has = has or ms == now end
    if now and not has then list[#list + 1] = now; table.sort(list) end
    local out = {}
    for _, ms in ipairs(list) do out[#out + 1] = { string.format("%g", ms / 1000), ms, 42 } end
    return out
end
ns:Register("setupItem", "spellQueue", {
    order = 53.5, label = "Queue a spell this early (seconds)",
    why = "Press a spell this long before a cast or the global cooldown ends and the game keeps it and casts it at once; earlier than that the press is lost. WoW's own is 0.4. "
        .. "The drawback: with a longer time you decide earlier, and a kept spell goes off unless you press another in time.",
    available = function() return (ns.spellQueue.Setting()) ~= nil end,
    now = function() return string.format("%g", (ns.spellQueue.Setting() or 0) / 1000) end,
    choices = function() return L.Options((ns.spellQueue.Setting())) end,
    get = function() return (ns.spellQueue.Setting()) end,
    set = function(ms) if not ns.AfterCombat("setup:spellQueue", function() L.Choose(ms) end) then return end ns:Print("the game's setting changes after this fight.") end,
})

-------------------------------------------------------------------------------
-- The diagnostics: "--- spell queue"
-------------------------------------------------------------------------------
local WHAT = { { "followed", "cast" }, { "refused", "too early" }, { "other", "refused for something else" }, { "replaced", "pressed again" }, { "nothing", "nothing came" } }
local function edge(list)
    local out = {}
    for i, v in ipairs(list or {}) do out[i] = string.format("%.2f", v) end
    return #out > 0 and table.concat(out, " ") or "none"
end
-- Pure: one setting's counts, in lines.
function L.SetLines(key, r)
    local out = { string.format("  with %s: %d press(es) during a cast or a global cooldown; %s", key == "none" and "no such setting" or key .. " ms", r.n or 0, (L.Verdict(r.kept, r.refused))) }
    out[#out + 1] = string.format("    longest before the end that were cast: %s s; shortest that were too early: %s s", edge(r.kept), edge(r.refused))
    local keys = {}
    for k in pairs(r.rows or {}) do keys[#keys + 1] = k end
    table.sort(keys)
    local cast = 0
    for _, k in ipairs(keys) do
        local parts = {}
        for _, w in ipairs(WHAT) do if r.rows[k][w[1]] then parts[#parts + 1] = r.rows[k][w[1]] .. " " .. w[2] end end
        cast = cast + (r.rows[k].followed or 0)
        out[#out + 1] = string.format("    %.1f s%s before the end: %s", k * L.STEP, k * L.STEP >= L.TOP and " or more" or "", table.concat(parts, ", "))
    end
    if cast > 0 then
        out[#out + 1] = string.format("    a kept spell began %.2f s after the end on average, %.2f at most; the game said it waited: %d time(s), never said so: %d; sent as it was pressed %d, at the end %d",
            (r.after or 0) / cast, r.afterMost or 0, r.yes or 0, r.no or 0, r.sentEarly or 0, r.sentLate or 0)
    end
    return out
end
function L.Lines()
    local SQ, d = ns.spellQueue, db() or {}
    local ways = {}
    for how, n in pairs(SQ.ways) do ways[#ways + 1] = how .. " x" .. n end
    table.sort(ways)
    local out = { string.format("spell queue: %s; a press counts from %.2f s before the end%s; the global cooldown read from: %s", SQ.On() and "shown" or "off", SQ.Window(),
        SQ.ms and "" or " (assumed)", #ways > 0 and table.concat(ways, ", ") or "nothing yet") }
    out[#out + 1] = "  " .. said(SQ.CVAR)
    for ms, got in pairs(d.asked or {}) do out[#out + 1] = string.format("  you chose %s ms: the game has %s", ms, got) end
    local tells, yes, no = L.Tells()
    out[#out + 1] = string.format("  is a spell waiting, asked of the game: %s (said so for %d that followed, not for %d); IsCurrentSpell %s, IsCurrentAction %s",
        tells and "it says" or "not proved here yet, Flow reckons", yes, no, (C_Spell and C_Spell.IsCurrentSpell or IsCurrentSpell) and "there" or "missing", IsCurrentAction and "there" or "missing")
    local keys = {}
    for k in pairs(d.by or {}) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return (tonumber(a) or 0) < (tonumber(b) or 0) end)
    if #keys == 0 then out[#out + 1] = "  no press during a cast yet" end
    for _, k in ipairs(keys) do for _, l in ipairs(L.SetLines(k, d.by[k])) do out[#out + 1] = l end end
    out[#out + 1] = string.format("  left out (the cast was set back or stopped, a cooldown of its own, a channel, or it went at once): %d", d.aside or 0)
    out[#out + 1] = string.format("  where Flow and the game disagreed: %d", d.odds or 0)
    for _, o in ipairs(d.odd or {}) do
        out[#out + 1] = string.format("    %s %s, %.2f s before the end of %s (%s), window %.2f: %s", tostring(o.at), tostring(o.spell), o.left or 0, tostring(o.during), tostring(o.kind), o.win or 0, tostring(o.what))
    end
    out[#out + 1] = "  holding a key: " .. said("ActionButtonUseKeyHeldDown") .. "; " .. said("ActionButtonUseKeyDown")
        .. "; IsPressHoldReleaseSpell " .. ((C_Spell and C_Spell.IsPressHoldReleaseSpell or IsPressHoldReleaseSpell) and "there" or "missing")
    if #(d.holds or {}) == 0 then out[#out + 1] = "    no key held for 2 s yet (hold Wrath's key on a dummy)" end
    for _, h in ipairs(d.holds or {}) do
        out[#out + 1] = string.format("    held %.1f s: %s went off %d time(s), %d press(es) reached the button; hold setting %s, on key down %s", h.secs or 0, tostring(h.spell), h.casts or 0, h.downs or 0, tostring(h.hold), tostring(h.keydown))
    end
    return out
end
