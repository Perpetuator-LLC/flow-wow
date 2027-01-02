-- Flow Meters: small lists (threat, damage per second... any you pick), each
-- a few people tall, in rows of meters you choose (0.35.605).
--
-- "I need to be able to see threat, so in a raid or party a small threat +
-- DPS meter would be awesome, shown at training dummies too. By default the
-- top, the second, and me; if I'm either of those, add the third. Allow
-- picking all 5 or 10, default 3; small enough to stack one on the other,
-- each 3 rows with the member and their amount; for DPS maybe a total of the
-- group." (0.35.211)
--
-- Where the numbers come from (both the game's own, nothing is counted from
-- a combat log, which this client doesn't give add-ons):
--   damage  C_DamageMeter.GetCombatSessionFromType(Current, DamageDone): one
--           entry per player, with its amount per second; whether an entry
--           is you is always readable (isLocalPlayer).
--   threat  UnitDetailedThreatSituation(unit, "target") for you and each
--           group member: the share of the tank's threat, in percent.
-- In a fight the game may hide the amounts (and the names) from add-ons:
-- "secret" values, which can be shown but not compared. Flow copes both ways:
--   readable  the rows are sorted here, biggest first;
--   hidden    the rows keep the order the game gives them (damage) or the
--             group's order (threat), and the hidden number is handed
--             straight to the text. /flow meters says which it is.
--
-- Shown in a group, and solo while your target is a training dummy. After a
-- fight the last numbers stay until the next one. Ctrl + drag moves them.
-- Right-click them: Show in combat, in group, always, or Hide; which meters, rows of meters, people in each.
-- Flow menu, Flow windows, Meters: unticked exactly when hidden; ticking brings them back always shown
-- (0.35.963). Hide, /flow meters off and that tick are one saved thing: ns.db.meters.off.

local _, ns = ...
local A = ns.api
local M = {}
ns.meters = M
-- (A value the game may hide, as a yes or no: Engine.lua.)
local function Yes(v, unknown)
    v = A.Safe(v)
    if v == nil then return unknown end
    return v and true or false
end

M.ROW_H = 13
M.WIDTH = 150
M.HEAD_H, M.HEAD_ACCENT = 12, 3   -- each list's heading bar, and its orange accent
M.ROWS = { 3, 5, 10 }
-- (0.35.581's "Columns" is Rows of meters now, 0.35.605: M.MeterRows, M.Place. A saved one column is one above the other.)

ns:OnLoad(function(saved) saved.meters = saved.meters or {} end)
local function cfg() return ns.db.meters end
function M.On() return cfg().off ~= true end
function M.RowCount()
    local n = tonumber(cfg().rows) or 3
    return (n == 5 or n == 10) and n or 3
end

-- How many players each list shows (0.35.258). "When we set it to 5 I'd
-- expect the group and then each individual: the total shouldn't count as
-- one of them. Compact really only needs the total and the other 2; 2 for
-- threat is enough." So the choice is players: compact (saved as 3, its old
-- name) shows 2, the others 5 or 10; the damage list has the group's row on
-- top of those, not among them.
-- Pure: players per list for a saved choice.
function M.PlayerRows(n)
    n = n or M.RowCount()
    return n == 3 and 2 or n
end
-- Pure: the choice's name in the menus.
function M.RowsLabel(n)
    return tostring(M.PlayerRows(n))
end

-- What stretch the second list counts over (0.35.258): this fight (it
-- starts again at every pull), or every fight since you last reset it (all
-- the damage over all the time in combat). Both are the game's own counts.
-- (0.35.937) Or this run: your whole stay in a dungeon or raid, added up by Flow from the same count
-- fight by fight (MeterRuns.lua), with who took part in how many of its fights.
function M.SpanKey(saved) return (saved == "all" or saved == "run") and saved or "fight" end
function M.SetSpan(key)
    cfg().span = (key == "all" or key == "run") and key or nil
    pcall(M.Update)
end
M.SPANS = {
    { key = "fight", short = "Fight", menu = "This fight (starts again at every pull)", tip = "This fight: it starts again at every pull." },
    { key = "all",   short = "All",   menu = "All fights (everything since the last reset)", tip = "All fights since the counts were last reset (the game's own count)." },
    { key = "run",   short = "Run",   menu = "This run (the whole dungeon or raid, and who took part)", tip = "This run: totals for your whole stay in this dungeon or raid, and how many of its fights each member took part in." },
}
M.STRIP_H = 12   -- the Fight / All / Run switch above the meters
-- Pure: is the switch shown? Inside a dungeon or raid, or while the meters show a run.
function M.StripShown(span, inRun) return (span == "run" or inRun) and true or false end
-- The game's name for it, or nil when this client keeps no such count.
function M.SessionType(span)
    local T = Enum and Enum.DamageMeterSessionType
    if not T then return nil end
    if span == "all" then return T.Overall end
    return T.Current
end
function M.Reset()
    local DM = C_DamageMeter
    if not (DM and DM.ResetAllCombatSessions) then return false end
    local ok = pcall(DM.ResetAllCombatSessions)
    pcall(M.Update)
    return ok
end

-- Pure: which entries of a list (best first, `count` long) to show in `rows`
-- rows. me: your place in it (nil: not in it). Three rows: the top two and
-- you; when you are one of those, the third. More rows: the top ones, with
-- you in the last row if you'd fall off the end.
function M.Pick(count, rows, me)
    local out = {}
    rows = math.min(rows or 3, count or 0)
    for i = 1, rows do out[i] = i end
    if me and me > rows and rows >= 1 then out[rows] = me end
    return out
end

-- Pure: "1.23K", "34.5K", "1.23M" (Numbers.lua, as everywhere); a number under a thousand to `decimals`
-- places (0: whole).
function M.Short(n, decimals)
    n = tonumber(n)
    if not n then return "" end
    if n >= 1e3 then return ns.numbers.Short(n) end
    return string.format("%." .. math.max(0, math.min(3, math.floor(tonumber(decimals) or 0))) .. "f", n)
end

-- Pure: sorts entries by .value (a number), biggest first; entries whose
-- value isn't readable keep their order, after the readable ones.
function M.Sort(list)
    local out = {}
    for i, e in ipairs(list or {}) do out[i] = e; e.order = i end
    table.sort(out, function(a, b)
        local av, bv = tonumber(a.value), tonumber(b.value)
        if av and bv and av ~= bv then return av > bv end
        if (av ~= nil) ~= (bv ~= nil) then return av ~= nil end
        return a.order < b.order
    end)
    return out
end

-- Pure: is this a training dummy's name?
function M.IsDummy(name)
    return type(name) == "string" and name:lower():find("dummy", 1, true) ~= nil
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------
local function classColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.6, 0.6, 0.6
end

-- What the second list counts (0.35.249: "RMB and select total damage, HPS
-- and total healing"): the game's own figures for this fight. kind: the
-- game's Enum.DamageMeterType name; field: per second, or the whole amount.
M.MODES = {
    dps     = { title = "DPS",     menu = "Damage per second (DPS)",  kind = "DamageDone",  field = "amountPerSecond", empty = "no damage yet" },
    damage  = { title = "Damage",  menu = "Total damage",             kind = "DamageDone",  field = "totalAmount",     empty = "no damage yet" },
    hps     = { title = "HPS",     menu = "Healing per second (HPS)", kind = "HealingDone", field = "amountPerSecond", empty = "no healing yet" },
    healing = { title = "Healing", menu = "Total healing",            kind = "HealingDone", field = "totalAmount",     empty = "no healing yet" },
    -- 0.35.356: "add to the meter the amount of damage taken, and then
    -- interrupts, and deaths". The game counts all three itself.
    taken      = { title = "Taken",      menu = "Damage taken",  kind = "DamageTaken", field = "totalAmount", empty = "no damage taken yet" },
    interrupts = { title = "Interrupts", menu = "Interrupts",    kind = "Interrupts",  field = "totalAmount", empty = "no interrupts yet" },
    -- (26.53.83) "a section for decurses and poison cleanses and whatever else ... just to see if the people in the raid are
    -- actually taking care of" them. One number a person: the game doesn't say which kind each was. spells: hovering says with what.
    dispels    = { title = "Dispels",    menu = "Dispels |cff999999(curses, poisons, diseases, magic)|r", kind = "Dispels", field = "totalAmount", empty = "no dispels yet", spells = true,
                   tip = "How many curses, poisons, diseases and magic effects each person took off, all in one number: the game doesn't tell the kinds apart. Good effects taken off enemies (a shaman's Purge) may be in it too." },
    deaths     = { title = "Deaths",     menu = "Deaths (left-click the meter: the play-by-play)", kind = "Deaths", field = "totalAmount", empty = "nobody has died" },
}
M.MODE_ORDER = { "dps", "damage", "hps", "healing", "taken", "interrupts", "dispels", "deaths" }
-- Pure: the mode a saved choice stands for (anything else: DPS).
function M.ModeKey(saved) return M.MODES[saved] and saved or "dps" end
function M.Mode() return M.MODES[M.ModeKey(cfg().mode)] end

-------------------------------------------------------------------------------
-- Which meters, and how they're laid out (0.35.605)
-------------------------------------------------------------------------------
-- "It'd be nice if we could just bring it down to a single meter ... you could do 2 rows, 2 columns,
-- and have 4 meters running in a small square ... what we're calling the rows today are actually each
-- table's entries ... we need to use clearer terminology ... what all meters do you want? You pick 4
-- ... 1 row, 2 rows ... and then we have entries per meter."
-- So, in the right-click menu: Meters (tick any number: threat and each count the game keeps), Rows
-- of meters (1 up to how many you show: 4 in 2 rows is a square), and People in each meter. Each meter
-- is a list as before; threat is one of them.
M.THREAT = { title = "Threat", menu = "Threat on your target" }
M.ALL = { "threat", "dps", "damage", "hps", "healing", "taken", "interrupts", "dispels", "deaths" }
function M.MeterDef(key) return key == "threat" and M.THREAT or M.MODES[key] end
-- Pure: the meters shown, in M.ALL's order. saved: your ticks (a list of keys; nil: never chosen);
-- mode: the older "second list counts" choice.
function M.MetersOf(saved, mode)
    local on = {}
    if type(saved) == "table" then for _, k in ipairs(saved) do on[k] = true end end
    if not next(on) then on.threat = true; on[M.ModeKey(mode)] = true end
    local out = {}
    for _, k in ipairs(M.ALL) do if on[k] and M.MeterDef(k) then out[#out + 1] = k end end
    if #out == 0 then out[1] = "dps" end
    return out
end
function M.Meters() return M.MetersOf(cfg().meters, cfg().mode) end
function M.Has(key)
    for _, k in ipairs(M.Meters()) do if k == key then return true end end
    return false
end
-- A meter on or off (never the last one off). -> true when it changed
function M.SetMeter(key, on)
    if not M.MeterDef(key) then return false end
    local list = M.Meters()
    local set = {}
    for _, k in ipairs(list) do set[k] = true end
    if (set[key] or false) == (on and true or false) then return false end
    if not on and #list <= 1 then return false end
    set[key] = on and true or nil
    local out = {}
    for _, k in ipairs(M.ALL) do if set[k] then out[#out + 1] = k end end
    cfg().meters = out
    pcall(M.Update)
    return true
end
-- (Its older name: what the second list counts. The first meter that isn't threat becomes this one.)
function M.SetMode(key)
    cfg().mode = (M.MODES[key] and key ~= "dps") and key or nil
    if type(cfg().meters) == "table" and M.MODES[key] then
        local list, done = M.Meters(), false
        for i, k in ipairs(list) do if k ~= "threat" and not done then list[i] = key; done = true end end
        if not done then list[#list + 1] = key end
        cfg().meters = M.MetersOf(list)
    end
    pcall(M.Update)
end
-- Pure: rows of meters for n meters (saved: your choice; stacked: the older "one column" choice).
function M.MeterRowsOf(saved, n, stacked)
    n = math.max(1, n or 1)
    local r = tonumber(saved) or (stacked and n or 1)
    return math.max(1, math.min(n, math.floor(r)))
end
function M.MeterRows() return M.MeterRowsOf(cfg().meterRows, #M.Meters(), cfg().columns == 1) end
-- Pure: how many across, for n meters in `rows` rows.
function M.Across(n, rows) return math.ceil(math.max(1, n) / math.max(1, rows or 1)) end
-- Pure: where each meter goes, left to right, then down: { { x, y } } (y down from the top, negative),
-- and the size round them all. heights: each meter's height, in order.
function M.Place(heights, rows, width, gap)
    width, gap = width or M.WIDTH, gap or 2
    local n = #heights
    local across = M.Across(n, rows)
    local out, rowH, y, w = {}, {}, 0, 0
    for i = 1, n do
        local r = math.floor((i - 1) / across) + 1
        rowH[r] = math.max(rowH[r] or 0, heights[i] or 0)
    end
    local top = {}
    for r = 1, #rowH do top[r] = y; y = y + rowH[r] + gap end
    for i = 1, n do
        local r, c = math.floor((i - 1) / across) + 1, (i - 1) % across
        out[i] = { x = c * (width + gap), y = -top[r] }
        w = math.max(w, (c + 1) * width + c * gap)
    end
    return out, w, math.max(0, y - gap)
end
-- Pure: a choice of rows in the menu, for n meters: "1 row", "2 rows, 2 across", "4 rows: one above the other".
function M.RowsText(r, n)
    if r == 1 then return n == 1 and "1 row" or "1 row: side by side" end
    if r >= n then return string.format("%d rows: one above the other", r) end
    return string.format("%d rows, %d across", r, M.Across(n, r))
end

-- The game's meter and its list of kinds (a self-test stands in for this one, never for the game's own).
function M.Game() return C_DamageMeter, Enum and Enum.DamageMeterType end
-- Does the game count this meter's kind here?
function M.Counts(key)
    local _, kinds = M.Game()
    return (kinds and M.MODES[key] and kinds[M.MODES[key].kind] ~= nil) and true or false
end

-- The second list's figures (mode: one of M.MODES, default DPS):
-- { { name, raw (may be hidden), value (number or nil), class, me } }, in
-- the game's order; total (may be hidden); readable?
function M.ReadDamage(mode, span)
    mode = mode or M.MODES.dps
    span = span or M.SpanKey(cfg().span)
    local DM, kinds = M.Game()
    if not (DM and DM.GetCombatSessionFromType and kinds and M.SessionType("fight") ~= nil) then
        return nil, nil, false, "this client has no damage meter"
    end
    if DM.IsDamageMeterAvailable then
        local okA, avail = pcall(DM.IsDamageMeterAvailable)
        if okA and A.Safe(avail) == false then return nil, nil, false, "the game's damage meter is switched off" end
    end
    local kind = kinds[mode.kind]
    if kind == nil then return nil, nil, false, "the game's meter doesn't count that here" end
    local sessionType = M.SessionType(span)
    if sessionType == nil then return nil, nil, false, "the game keeps no count over all fights here" end
    local ok, session = pcall(DM.GetCombatSessionFromType, sessionType, kind)
    if not ok or type(session) ~= "table" then return nil, nil, false, "no fight recorded yet" end
    local list, readable = {}, true
    local okL, sources = pcall(function() return session.combatSources end)
    for _, src in ipairs(okL and type(sources) == "table" and sources or {}) do
        local amount = src[mode.field]
        local value = A.Safe(amount)
        if type(value) ~= "number" then readable = false; value = nil end
        list[#list + 1] = { name = src.name, raw = amount, value = value, bar = amount,
                            class = A.Safe(src.classFilename), me = A.Safe(src.isLocalPlayer) == true,
                            -- (A death carries the game's recap of it: Flow Deaths reads it.)
                            recap = A.Safe(src.deathRecapID),
                            guid = mode.spells and A.Safe(src.sourceGUID) or nil }
    end
    return list, session.totalAmount, readable
end

-- (26.53.83) One person's count spell by spell, as the game's own meter lists it when you click a person: { { id, name, n } },
-- most first; nil when it can't be read (in a fight the game hides it). e: their entry in M.ReadDamage's list.
function M.ReadSpells(mode, e, span)
    local DM, kinds = M.Game()
    if not (DM and DM.GetCombatSessionSourceFromType and kinds and e and e.guid) then return nil end
    local kind, sessionType = kinds[mode.kind], M.SessionType(span or M.SpanKey(cfg().span))
    if kind == nil or sessionType == nil then return nil end
    local ok, spells = pcall(function() return DM.GetCombatSessionSourceFromType(sessionType, kind, e.guid).combatSpells end)
    if not ok or type(spells) ~= "table" then return nil end
    local out, at = {}, {}
    for _, s in ipairs(spells) do
        local id, n = A.Safe(s.spellID), A.Safe(s.totalAmount)
        if type(id) ~= "number" or type(n) ~= "number" then return nil end
        local name = A.Safe((A.SpellInfo(id))) or ("spell " .. id)
        -- (Ranks of one spell are one line.)
        if not at[name] then at[name] = { id = id, name = name, n = 0 }; out[#out + 1] = at[name] end
        at[name].n = at[name].n + n
    end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.name < b.name
    end)
    return out
end
-- Pure: "Purify 5, Cleanse 2", the first `max` of them, then "and 3 more" (3: how many times, not how many spells).
function M.SpellsText(spells, max)
    local parts, rest = {}, 0
    for i, s in ipairs(spells or {}) do
        if i <= (max or 4) then parts[i] = string.format("%s %d", s.name, s.n) else rest = rest + s.n end
    end
    return table.concat(parts, ", ") .. (rest > 0 and string.format(", and %d more", rest) or "")
end
-- The dispels, for the meters' tooltip: what is counted, then who did it with what (as many people as the meter shows).
function M.DispelLines()
    local mode, out = M.MODES.dispels, {}
    local span = M.SpanKey(cfg().span)
    if span == "run" then return out end   -- (a run keeps each person's number, not the spells: RunTip says it)
    local list, _, readable = M.ReadDamage(mode, span)
    if not list or #list == 0 then return out end
    if not readable then return { "Who used what: after the fight, the game hides it now." } end
    list = M.Sort(list)
    for i = 1, math.min(#list, M.PlayerRows()) do
        local e = list[i]
        local said = M.SpellsText(M.ReadSpells(mode, e, span))
        if A.Safe(e.name) and (e.value or 0) > 0 then out[#out + 1] = string.format("%s: %s", e.name, said ~= "" and said or tostring(e.value)) end
    end
    return out
end

-- Pure: the pet of each unit ("player" -> "pet", "party2" -> "partypet2",
-- "raid7" -> "raidpet7").
function M.PetUnits(units)
    local out = {}
    for _, u in ipairs(units or {}) do
        if u == "player" then out[#out + 1] = "pet"
        else
            local kind, n = u:match("^(%a+)(%d+)$")
            if kind == "party" or kind == "raid" then out[#out + 1] = kind .. "pet" .. n end
        end
    end
    return out
end
local function groupUnits()
    local units = { "player" }
    if IsInRaid and IsInRaid() then
        for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do
            if not Yes(UnitIsUnit("raid" .. i, "player"), false) then units[#units + 1] = "raid" .. i end
        end
    else
        for i = 1, 4 do
            if UnitExists("party" .. i) then units[#units + 1] = "party" .. i end
        end
    end
    -- Pets: yours, and the others' ("pets don't show on the threat meter",
    -- 0.35.249: only your own was asked about).
    for _, pet in ipairs(M.PetUnits(units)) do
        if UnitExists(pet) then units[#units + 1] = pet end
    end
    return units
end
M._GroupUnits = groupUnits

-- Pure: the threat figure shown (0.35.486). "It shows my threat at 255% ...
-- it should cap out at that 100%." The game gives two percentages: one of the
-- tank's threat as it stands (it runs past 100, and reads 255 for whoever the
-- mob is on), and one scaled so that 100 is the point where the mob turns on
-- you. Flow showed the first. Now: the scaled one, 100 for whoever it's on,
-- and never over 100.
--   tanking: it's attacking this unit; scaled, raw: the game's two figures (numbers or nil)
function M.ThreatPct(tanking, scaled, raw)
    if tanking then return 100 end
    local v = tonumber(scaled) or tonumber(raw)
    if not v then return nil end
    return math.max(0, math.min(100, v))
end
-- Threat on your target: the same shape as ReadDamage's list; readable?
function M.ReadThreat()
    if not UnitDetailedThreatSituation then return nil, false, "this client has no threat call" end
    if not (UnitExists("target") and Yes(UnitCanAttack("player", "target"), false)) then return nil, false, "no enemy targeted" end
    local list, readable = {}, true
    for _, unit in ipairs(groupUnits()) do
        -- (The share of the tank's threat, which runs past 100: a mob turns on
        -- you only some way over.)
        local ok, tanking, status, scaled, rawPct = pcall(UnitDetailedThreatSituation, unit, "target")
        -- (The scaled figure first; a hidden one is handed on as it is.)
        local pct = scaled
        local hidden = issecretvalue and issecretvalue(scaled)
        if not hidden and scaled == nil then pct = rawPct end
        -- (nil: not on its threat list. A hidden value can't be compared, not even with nil.)
        local onList = (issecretvalue and issecretvalue(status)) or status ~= nil
        if ok and onList then
            local value = A.Safe(pct)
            if type(value) ~= "number" then readable = false; value = nil
            else value = M.ThreatPct(A.Safe(tanking) == true, A.Safe(scaled), A.Safe(rawPct)) end
            local _, class = UnitClass(unit)
            list[#list + 1] = { name = UnitName(unit), raw = pct, value = value, class = A.Safe(class),
                                me = unit == "player", pct = true, tank = A.Safe(tanking) == true }
        end
    end
    return list, readable
end

-- When the meters show: in a group, or with a training dummy targeted.
-- When they show (0.35.261: "show in combat, show in group, always show").
-- Pure: the saved choice ("combat", "group" or "always"; group is the usual).
-- "hide" (0.35.963) is the one saved "off" (c.off, what /flow meters off writes), under the name the menu gives it.
M.HIDE_HINT = "To get them back: the Flow menu, Flow windows, tick Meters, or /flow meters on."
function M.WhenKey(c)
    if c and c.off == true then return "hide" end
    if c and c.always then return "always" end
    if c and c.when == "combat" then return "combat" end
    return "group"
end
-- Pure: shown now? In a group also counts a training dummy as your target.
function M.ShowNow(when, inGroup, inCombat, dummy)
    if when == "hide" then return false end
    if when == "always" then return true end
    if when == "combat" then return inCombat and true or false end
    return (inGroup or dummy) and true or false
end
-- Hide keeps the choice under it (always / in combat), so /flow meters on brings back what was chosen.
function M.SetWhen(key)
    if key == "hide" then
        local was = cfg().off == true
        cfg().off = true
        pcall(M.Update)
        -- (A hidden meter can't be right-clicked: say once how to get it back.)
        if not was and not M.quiet then ns:Print("Flow Meters: hidden. " .. M.HIDE_HINT) end
        return
    end
    cfg().always = (key == "always") and true or nil
    cfg().when = (key == "combat") and "combat" or nil
    cfg().off = nil
    pcall(M.Update)
end
function M.Wanted()
    if not M.On() then return false end
    if ns.ButtonsEditing() then return true end          -- (26.53.293: alone and out of a fight too, to be moved)
    local grouped = ((IsInGroup and IsInGroup()) or (IsInRaid and IsInRaid())) and true or false
    local fighting = (InCombatLockdown() or Yes(UnitAffectingCombat("player"), false)) and true or false
    return M.ShowNow(M.WhenKey(cfg()), grouped, fighting, M.IsDummy(A.Safe(UnitName("target"))))
end

-------------------------------------------------------------------------------
-- The two lists
-------------------------------------------------------------------------------
local frame

local function makeList(parent, title)
    local l = CreateFrame("Frame", nil, parent)
    l:SetWidth(M.WIDTH)
    -- Its heading looks like every Flow view's title bar, small (0.35.250:
    -- "give the Threat and the DPS a Flow header looking background"): the
    -- same dark bar, orange accent at the left and gold title (ns.theme).
    local th = ns.theme
    l.bar = l:CreateTexture(nil, "BACKGROUND")
    l.bar:SetPoint("TOPLEFT"); l.bar:SetPoint("TOPRIGHT")
    l.bar:SetHeight(M.HEAD_H)
    l.bar:SetColorTexture(th.BAR[1], th.BAR[2], th.BAR[3], th.BAR[4])
    l.barColor = th.BAR   -- (a plain colour texture doesn't report its colour: kept for the tests)
    l.accent = l:CreateTexture(nil, "BORDER")
    l.accent:SetPoint("TOPLEFT"); l.accent:SetSize(M.HEAD_ACCENT, M.HEAD_H)
    l.accent:SetColorTexture(th.arrow[1], th.arrow[2], th.arrow[3], 1)
    l.accentColor = th.arrow
    l.head = l:CreateFontString(nil, "OVERLAY")
    l.head:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
    l.head:SetPoint("TOPLEFT", M.HEAD_ACCENT + 3, -1)
    l.head:SetTextColor(1, 0.82, 0.25)
    l.head:SetText(title)
    l.total = l:CreateFontString(nil, "OVERLAY")
    l.total:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
    l.total:SetPoint("TOPRIGHT", -2, -1)
    l.total:SetTextColor(0.8, 0.8, 0.8)
    l.rows = {}
    -- (0.35.993) Its heading's tooltip, where it has one (the run's "(4/6)"): mouse only then, so the meters still drag.
    l.headHit = CreateFrame("Frame", nil, l)
    l.headHit:SetPoint("TOPLEFT"); l.headHit:SetPoint("TOPRIGHT"); l.headHit:SetHeight(M.HEAD_H)
    l.headHit:EnableMouse(false)
    l.headHit:SetScript("OnEnter", function(self)
        if not l.headTip then return end
        ns.Tip(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Taking part", 1, 0.82, 0)
        GameTooltip:AddLine(l.headTip, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    l.headHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return l
end

-- (0.35.993) Taking part: how many of this run's fights each person was in, after their name.
M.PART_TIP = "(4/6) after a name: how many of this run's fights each person was in (4 of the 6 fights since they joined). Red rows in the run's tooltip: in few of them. Right-click, Taking part, to turn it off."
function M.PartOn() return cfg().takingPart == true end
function M.SetPartOn(on) cfg().takingPart = on and true or nil; pcall(M.Update) end
-- Pure: the rows with "(fights/present)" after each member's name; the group's row as it is.
function M.WithPart(rows, run)
    local out = {}
    for i, e in ipairs(rows or {}) do
        local m = not e.group and run and run.members and run.members[e.name]
        if m and (m.present or 0) > 0 then
            local c = {}
            for k, v in pairs(e) do c[k] = v end
            c.name = string.format("%s (%d/%d)", tostring(e.name), m.fights or 0, m.present)
            out[i] = c
        else
            out[i] = e
        end
    end
    return out
end

-- Decimals shown after a number under a thousand (0 to 3; the meter's
-- right-click menu). "It will at times show many, many decimals: make it
-- show 0 for now" (0.35.232).
function M.Decimals()
    local d = tonumber(cfg().decimals) or 0
    return math.max(0, math.min(3, math.floor(d)))
end

-- A row's number as text. Readable: shortened here. Hidden (a "secret"
-- value in a fight): the game formats it for us where it will, to the same
-- decimals; else it's handed over as it is.
function M.Text(e, decimals)
    decimals = decimals or M.Decimals()
    if e.text then return e.text end   -- (a row with words of its own: "14/17  66%")
    if e.value then return M.Short(e.value, decimals) .. (e.pct and "%" or "") end
    if e.raw == nil then return "" end
    local ok, text = pcall(string.format, "%." .. decimals .. "f" .. (e.pct and "%%" or ""), e.raw)
    if ok then return text end
    return e.raw
end

-- Pure: the damage list's rows. list: players, best first ({ name, value,
-- raw, class, me, bar }); rows: how many rows there are; sum: the group's
-- damage per second (nil: hidden); total: the game's own group figure, for
-- when sum is hidden; maxBar: the top player's bar value (nil: the first
-- entry's). Row 1 is the group; then the top players, with you in the last
-- row if you'd fall off. Each player's bar is measured against the top
-- player's, so the top one is full.
function M.DamageRows(list, rows, sum, total, maxBar)
    local out = {}
    list = list or {}
    if #list == 0 then return out end
    local me
    for i, e in ipairs(list) do if e.me then me = i break end end
    -- (0.35.486: on your own the group's row said the same as yours: "hide the
    -- group one if I'm not in a group". It shows when someone else is counted.)
    if not M.Alone(list) then out[1] = { name = "Group", value = sum, raw = total, group = true, full = true } end
    local top = maxBar
    if top == nil then top = list[1].bar end
    for _, i in ipairs(M.Pick(#list, math.max(1, (rows or 3) - 1), me)) do
        local e = list[i]
        out[#out + 1] = { name = e.name, value = e.value, raw = e.raw, class = e.class, me = e.me, bar = e.bar, barMax = top }
    end
    return out
end

-- Pure: is the list just you? (Then the group's row would repeat yours.)
function M.Alone(list)
    return #(list or {}) == 1 and list[1].me == true
end

-- Pure: threat, in the order that matters: whoever it's attacking first,
-- then the most threat. (Readable numbers only; hidden ones keep the
-- group's order.)
function M.SortThreat(list)
    local out = {}
    for i, e in ipairs(list or {}) do out[i] = e; e.order = i end
    table.sort(out, function(a, b)
        if (a.tank and true or false) ~= (b.tank and true or false) then return a.tank and true or false end
        local av, bv = tonumber(a.value), tonumber(b.value)
        if av and bv and av ~= bv then return av > bv end
        if (av ~= nil) ~= (bv ~= nil) then return av ~= nil end
        return a.order < b.order
    end)
    return out
end

-- Pure: the threat list's rows. Bars run to 100% (the tank's threat), or to
-- the highest figure when someone is past it (110%, 120%: a boss turns on
-- them only some way over the tank).
function M.ThreatRows(list, rows, readable)
    local out = {}
    list = list or {}
    local me, top = nil, 100
    for i, e in ipairs(list) do
        if e.me and not me then me = i end
        if readable and tonumber(e.value) and e.value > top then top = e.value end
    end
    for _, i in ipairs(M.Pick(#list, rows or 3, me)) do
        local e = list[i]
        out[#out + 1] = { name = e.name, value = e.value, raw = e.raw, class = e.class, me = e.me, pct = true, tank = e.tank,
                          bar = e.value or e.raw, barMax = top }
    end
    return out
end

local function row(l, i)
    local r = l.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, l)
    r:SetSize(M.WIDTH, M.ROW_H)
    r:SetPoint("TOPLEFT", 0, -12 - (i - 1) * M.ROW_H)
    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(0, 0, 0, 0.35)
    -- The bar: a status bar, which the game fills even from a hidden number.
    r.bar = ns.ui.Bar(r, { area = "meters" })
    r.bar:SetPoint("TOPLEFT", 0, -1)
    r.bar:SetPoint("BOTTOMRIGHT", 0, 0)
    r.bar:SetMinMaxValues(0, 1)
    r.bar:SetValue(1)
    r.text = CreateFrame("Frame", nil, r)
    r.text:SetAllPoints()
    r.text:SetFrameLevel(r.bar:GetFrameLevel() + 2)
    r.name = r.text:CreateFontString(nil, "OVERLAY")
    r.name:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    r.name:SetPoint("LEFT", 3, 0)
    r.name:SetWidth(M.WIDTH - 52)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.value = r.text:CreateFontString(nil, "OVERLAY")
    r.value:SetFont(STANDARD_TEXT_FONT, 10, "OUTLINE")
    r.value:SetPoint("RIGHT", -3, 0)
    l.rows[i] = r
    return r
end

-- Fills one list from its rows (M.DamageRows / M.ThreatRows).
local function fill(l, entries, rows, empty)
    local decimals = M.Decimals()
    for i = 1, math.max(rows, #l.rows) do
        local r = (i <= rows) and row(l, i) or l.rows[i]
        local e = entries and entries[i]
        if r and e then
            local cr, cg, cb = classColor(e.class)
            if e.group then cr, cg, cb = 1, 0.82, 0.25 end
            r.bar:SetStatusBarColor(cr, cg, cb, (e.me or e.group) and 0.8 or 0.55)
            -- (A hidden number can't be compared here, but the bar takes it.)
            local okB = false
            if not e.full and e.bar ~= nil and e.barMax ~= nil then
                okB = pcall(r.bar.SetMinMaxValues, r.bar, 0, e.barMax) and pcall(r.bar.SetValue, r.bar, e.bar)
            end
            if not okB then r.bar:SetMinMaxValues(0, 1); r.bar:SetValue(1) end
            r.bar:Show()
            if not pcall(r.name.SetText, r.name, e.name) then r.name:SetText("?") end
            -- (What the row says, kept as Flow wrote it: a font string that once held a hidden name hands back a
            -- hidden value from then on, even for a name of Flow's own, so reading it back tells nothing.)
            r.said = ns.api.Safe(e.name)
            if not pcall(r.value.SetText, r.value, M.Text(e, decimals)) then r.value:SetText("") end
            if e.low then r.value:SetTextColor(1, 0.35, 0.3) else r.value:SetTextColor(1, 1, 1) end   -- (in few of the run's fights)
            r.low = e.low and true or false
            r:Show()
        elseif r then
            r.said = nil
            if i == 1 and empty then
                r.bar:Hide()
                r.name:SetText("|cff888888" .. empty .. "|r")
                r.value:SetText("")
                r:Show()
            else
                r:Hide()
            end
        end
    end
    l:SetHeight(13 + rows * M.ROW_H)
end

function M.First(f) f:SetPoint("RIGHT", UIParent, "RIGHT", -220, -120) end
function M.Home()
    cfg().point = nil
    if frame then frame:ClearAllPoints(); M.First(frame) end
end
local function build()
    local f = CreateFrame("Frame", "FlowMeters", UIParent)
    f:SetSize(M.WIDTH, 2 * (13 + 3 * M.ROW_H) + 2)
    f:SetFrameStrata("LOW")
    local p = cfg().point
    if p then f:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else M.First(f) end
    f.bg = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.03, 0.03, 0.05, 0.55)
    f.lists = {}   -- (0.35.605: each meter you picked, made by M.Update)
    f:EnableMouse(true)
    ns:MakeMovable(f, ns.PointIn(cfg, "point"), true)
    f:SetScript("OnEnter", function(self)
        ns.Tip(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Flow Meters", 1, 0.82, 0)
        GameTooltip:AddLine("Threat on your target (100% is where it turns on you) and damage or healing in this fight (per second or in all: right-click), from the game's own counts. In a dungeon or raid, Run above them: the whole run and who took part.", 1, 1, 1, true)
        GameTooltip:AddLine(M.note or "DPS: the group, then the top player (a full bar) and the rest against them. Threat: who it's on first; 100% is where it turns on you.", 0.7, 0.7, 0.7, true)
        GameTooltip:AddLine("Ctrl + drag: move. Right-click: which meters (threat, damage, healing, damage taken, interrupts, dispels such as decurses, deaths), rows of meters, people in each, decimals, when they show.", 0.6, 0.6, 0.6, true)
        pcall(M.RunTip)
        if M.Has("dispels") then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Dispels", 1, 0.82, 0)
            GameTooltip:AddLine(M.MODES.dispels.tip, 0.7, 0.7, 0.7, true)
            local okS, lines = pcall(M.DispelLines)
            for _, l in ipairs(okS and lines or {}) do GameTooltip:AddLine(l, 0.9, 0.9, 0.9, true) end
        end
        if M.Has("deaths") then GameTooltip:AddLine("Click: Flow Deaths, the play-by-play of each death.", 1, 0.82, 0, true) end
        GameTooltip:Show()
    end)
    -- Right-click: its own menu (rows, decimals, when it shows).
    f:SetScript("OnMouseUp", function(_, button) M.Click(button) end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:Hide()
    return f
end
function M._Frame() return frame end

-- (0.35.937) The run the meters show, in the tooltip: each member's fights, time active and totals.
function M.RunTip()
    local R = ns.meterRuns
    if not (R and M.SpanKey(cfg().span) == "run") then return end
    local run = R.Shown()
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(R.Title(run), 1, 0.82, 0, true)
    if not run then return end
    for _, e in ipairs(R.PartRows(run)) do
        local m = run.members[e.name]
        GameTooltip:AddLine(string.format("%s: %s; %s damage, %s healing, %d interrupt%s%s", e.name, R.PartText(m), M.Short(m.d), M.Short(m.h), m.i, m.i == 1 and "" or "s", R.DispelText(run, m)),
            e.low and 1 or 0.9, e.low and 0.35 or 0.9, e.low and 0.3 or 0.9, true)
    end
    GameTooltip:AddLine("A fight is your own time in combat in the instance. Active: the seconds their damage, healing or interrupts grew.", 0.6, 0.6, 0.6, true)
end

-- The Fight / All / Run switch: three small buttons above the meters, one click each.
local function buildStrip(f)
    local s = CreateFrame("Frame", nil, f)
    s:SetPoint("TOPLEFT"); s:SetPoint("TOPRIGHT")
    s:SetHeight(M.STRIP_H)
    s.buttons = {}
    local th = ns.theme
    for i, sp in ipairs(M.SPANS) do
        local b = CreateFrame("Button", nil, s)
        b:SetSize(36, M.STRIP_H)
        b:SetPoint("TOPLEFT", (i - 1) * 37, 0)
        b.bg = b:CreateTexture(nil, "BACKGROUND")
        b.bg:SetAllPoints()
        b.label = b:CreateFontString(nil, "OVERLAY")
        b.label:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
        b.label:SetPoint("CENTER")
        b.label:SetText(sp.short)
        b.span = sp.key
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        b:SetScript("OnClick", function(_, button)
            if button == "RightButton" then M.Click(button) else M.SetSpan(sp.key) end
        end)
        b:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("Flow Meters", 1, 0.82, 0)
            GameTooltip:AddLine(sp.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        s.buttons[i] = b
    end
    function s:Paint(span)
        for _, b in ipairs(self.buttons) do
            local on = b.span == span
            if on then b.bg:SetColorTexture(th.arrow[1], th.arrow[2], th.arrow[3], 0.55) else b.bg:SetColorTexture(th.BAR[1], th.BAR[2], th.BAR[3], th.BAR[4]) end
            if on then b.label:SetTextColor(1, 1, 1) else b.label:SetTextColor(0.7, 0.7, 0.7) end
            b.on = on
        end
    end
    return s
end

-- A click on the meters. Right: their menu. Left, while the second list
-- counts Deaths: Flow Deaths, the play-by-play of each (Deaths.lua).
function M.Click(button)
    if button == "RightButton" then
        if ns.menu and ns.menu.Open then ns.menu:Open(M.ContextItems()) end
        return "menu"
    end
    if M.Has("deaths") and ns.deaths and not ns.hands.Ctrl() then
        ns.deaths:Show()
        return "deaths"
    end
    return nil
end

M.state = {}   -- what the last update saw, for /flow meters
function M.Update()
    if not M.Wanted() then
        if frame and frame:IsShown() then frame:Hide() end
        return
    end
    frame = frame or build()
    -- (0.35.605) Each meter you picked, a list of its own, laid out in your rows of meters.
    local keys = M.Meters()
    local rows = M.PlayerRows()   -- people in each meter; a count's list has the group's row on top of them
    -- (0.35.937) This run: the counts come from Flow's record of the run, and "Taking part" is added.
    local R = ns.meterRuns
    local span = M.SpanKey(cfg().span)
    local byRun = span == "run" and R ~= nil
    local run = byRun and R.Shown() or nil
    -- (0.35.993) "Taking part" was a list of its own beside them, always on, and widened the meters:
    -- now a choice (right-click, off at first), shown as "(4/6)" after each name in the run's lists.
    local partOn = byRun and M.PartOn()
    local stripOn = M.StripShown(span, R ~= nil and R.cur ~= nil)
    if stripOn and not frame.strip then frame.strip = buildStrip(frame) end
    if frame.strip then
        frame.strip:SetShown(stripOn)
        if stripOn then frame.strip:Paint(span) end
    end
    local top = stripOn and (M.STRIP_H + 1) or 0
    frame.lists = frame.lists or {}
    frame.threat, frame.damage, frame.part = nil, nil, nil
    local heights, notes = {}, {}
    local threat, tReadable, tWhy
    local firstDamage
    for i, key in ipairs(keys) do
        local l = frame.lists[i]
        if not l then l = makeList(frame, ""); frame.lists[i] = l end
        if key == "threat" then
            threat, tReadable, tWhy = M.ReadThreat()
            if threat and tReadable then threat = M.SortThreat(threat) end
            l.head:SetText(M.THREAT.title)
            fill(l, M.ThreatRows(threat, rows, tReadable), rows, tWhy or "nobody on its list")
            l.total:SetText("")
            if threat and not tReadable then notes.hidden = true end
            frame.threat = frame.threat or l
        elseif byRun then
            local mode = M.MODES[key]
            local damage = run and R.Rows(run, key) or {}
            l.head:SetText(mode.title .. " (run)")
            local sum = run and R.GroupValue(run, key) or nil
            local shown = M.DamageRows(damage, rows + 1, sum, nil)
            if partOn then shown = M.WithPart(shown, run) end
            fill(l, shown, rows + 1, not run and "no run yet: enter a dungeon" or (key == "dispels" and not run.p and "not counted in this run") or mode.empty)
            l.total:SetText("")
            l.headTip = partOn and M.PART_TIP or nil
            if partOn and not frame.part then frame.part = l end
            if not firstDamage then
                firstDamage = { list = damage, readable = true, sum = sum }
                frame.damage = l
            end
        else
            local mode = M.MODES[key]
            local damage, total, dReadable, dWhy = M.ReadDamage(mode)
            l.head:SetText(mode.title .. (M.SpanKey(cfg().span) == "all" and " (all fights)" or ""))
            if damage and dReadable then damage = M.Sort(damage) end
            -- The group's total: every entry's amount, where readable.
            local sum
            if damage and dReadable then
                sum = 0
                for _, e in ipairs(damage) do sum = sum + (e.value or 0) end
            end
            -- Row 1 the group, then the players against the top one.
            fill(l, M.DamageRows(damage, rows + 1, sum, nil), rows + 1, dWhy or mode.empty)
            l.total:SetText("")
            if not dReadable then notes.hidden = true end
            l.key = key
            if not firstDamage then
                firstDamage = { list = damage, total = total, readable = dReadable, why = dWhy, sum = sum }
                frame.damage = l
            end
        end
        l.key = key
        if not (byRun and partOn) or key == "threat" then l.headTip = nil end
        if l.headHit then l.headHit:EnableMouse(l.headTip ~= nil) end
        l:Show()
        heights[i] = l:GetHeight()
    end
    for i = #keys + 1, #frame.lists do frame.lists[i]:Hide() end
    local pos, w, h = M.Place(heights, M.MeterRows(), M.WIDTH, 2)
    for i = 1, #keys do
        local l = frame.lists[i]
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", frame, "TOPLEFT", pos[i].x, pos[i].y - top)
    end
    frame:SetSize(math.max(w, 1), math.max(h + top, 1))
    M.note = notes.hidden and "The game hides some of these numbers from add-ons in a fight: those rows aren't sorted by Flow." or nil
    local d = firstDamage or {}
    M.state = { threat = threat and #threat or 0, threatReadable = tReadable, threatWhy = tWhy,
                damage = d.list and #d.list or 0, damageReadable = d.readable, damageWhy = d.why,
                totalReadable = A.Safe(d.total) ~= nil, sum = d.sum, list = d.list, meters = keys, span = span, strip = stripOn }
    if not frame:IsShown() then frame:Show() end
end

local driver = CreateFrame("Frame")
ns.perf.SetOnUpdate(driver, function()
    local ok, err = pcall(M.Update)
    if not ok and err ~= M.lastError then M.lastError = err; ns:Log("meters", "update failed: " .. tostring(err)) end
end, function() return (ns.Lite and ns.Lite()) and 1 or 0.5 end)   -- (lite: once a second, with 40 players to read)

-- After a fight in a group or at a dummy: the numbers, for the log (so the
-- rotation can be judged by them). A second later: the game shows them then.
ns:On("PLAYER_REGEN_ENABLED", function()
    if not (C_Timer and M.On()) then return end
    C_Timer.After(1.5, function()
        local ok, list, _, readable = pcall(M.ReadDamage, M.MODES.dps, "fight")
        if not (ok and list and #list > 0) then return end
        local parts, sum = {}, 0
        for i, e in ipairs(readable and M.Sort(list) or list) do
            sum = sum + (e.value or 0)
            if i <= 5 or e.me then
                parts[#parts + 1] = string.format("%s%s %s", e.me and "*" or "", tostring(A.Safe(e.name) or "?"), e.value and M.Short(e.value) or "hidden")
            end
        end
        ns:Log("meters", string.format("fight over: dps %s; group %s (%d in it, numbers %s)", table.concat(parts, ", "),
            readable and M.Short(sum) or "hidden", #list, readable and "readable" or "hidden"))
    end)
end)

-------------------------------------------------------------------------------
-- /flow meters, the menu
-------------------------------------------------------------------------------
function M.Lines()
    local out = { string.format("Flow Meters: %s, %d rows; shown now: %s", M.On() and "on" or "off", M.RowCount(), tostring(frame ~= nil and frame:IsShown())) }
    local DM = C_DamageMeter
    out[#out + 1] = "  the game's damage meter: " .. ((DM and DM.GetCombatSessionFromType) and "there" or "missing")
        .. "; threat call: " .. (UnitDetailedThreatSituation and "there" or "missing")
        .. "; says threat is hidden: " .. tostring(C_Secrets and C_Secrets.ShouldUnitThreatValuesBeSecret
            and select(2, pcall(C_Secrets.ShouldUnitThreatValuesBeSecret, "player", "target")) or "can't ask")
    -- What the game's meter can count here (for the menu's choices).
    local kinds = {}
    for k in pairs((Enum and Enum.DamageMeterType) or {}) do kinds[#kinds + 1] = tostring(k) end
    table.sort(kinds)
    out[#out + 1] = "  meters: " .. table.concat(M.Meters(), ", ") .. " in " .. M.MeterRows() .. " row(s); the game's meter kinds: " .. (#kinds > 0 and table.concat(kinds, ", ") or "none")
    local okD, list, total, readable, why = pcall(M.ReadDamage, M.Mode())
    if okD then
        out[#out + 1] = string.format("  damage now: %d entr%s, numbers %s, total %s%s", list and #list or 0, (list and #list == 1) and "y" or "ies",
            readable and "readable" or "hidden", A.Safe(total) ~= nil and "readable" or "hidden", why and (" (" .. why .. ")") or "")
        for i, e in ipairs(list or {}) do
            if i <= 5 then
                out[#out + 1] = string.format("    %d. %s %s%s", i, tostring(A.Safe(e.name) or "(name hidden)"), e.value and M.Short(e.value) or "(hidden)", e.me and " (you)" or "")
            end
        end
    else
        out[#out + 1] = "  damage: failed: " .. tostring(list)
    end
    local okT, tl, tr, tw = pcall(M.ReadThreat)
    if okT then
        out[#out + 1] = string.format("  threat now: %d on the list, numbers %s%s", tl and #tl or 0, tr and "readable" or "hidden", tw and (" (" .. tw .. ")") or "")
    else
        out[#out + 1] = "  threat: failed: " .. tostring(tl)
    end
    if M.lastError then out[#out + 1] = "  last error: " .. tostring(M.lastError) end
    -- (26.53.83) The dispels over all fights, spell by spell with its number: is it the spell cast or the effect taken off,
    -- and is a Purge in it? The game's documentation doesn't say; this line and the combat log file do.
    local okP, pl = pcall(M.ReadDamage, M.MODES.dispels, "all")
    out[#out + 1] = "  dispels over all fights: " .. (not okP and "failed" or not pl and "not counted here" or #pl .. " people")
    for i, e in ipairs(okP and pl or {}) do
        if i <= 5 then
            local okS, spells = pcall(M.ReadSpells, M.MODES.dispels, e, "all")
            local parts = {}
            for n, s in ipairs(okS and spells or {}) do if n <= 8 then parts[n] = string.format("%s (%d) x%d", s.name, s.id, s.n) end end
            out[#out + 1] = string.format("    %s%s %s: %s", e.me and "*" or "", tostring(A.Safe(e.name) or "(name hidden)"), tostring(e.value or "(hidden)"),
                #parts > 0 and table.concat(parts, ", ") or "no spells told")
        end
    end
    out[#out + 1] = "  counting: " .. M.SpanKey(cfg().span)
    if ns.meterRuns then for _, l in ipairs(ns.meterRuns.Lines()) do out[#out + 1] = "  " .. l end end
    return out
end
ns.commands.meters = function(arg)
    arg = (arg or ""):lower()
    if arg == "runs" or arg == "run" then
        -- (0.35.937) /flow meters runs: the kept runs and what each member did; /flow meters run: show this run too.
        if arg == "run" then M.SetSpan("run") end
        for i, l in ipairs(ns.meterRuns and ns.meterRuns.Lines() or { "Flow Meters: no runs kept." }) do if i == 1 then ns:Print(l) else print(l) end end
        return
    end
    if arg == "off" then M.quiet = true; M.SetWhen("hide"); M.quiet = nil; ns:Print("Flow Meters: hidden. " .. M.HIDE_HINT)
    elseif arg == "on" then cfg().off = nil; pcall(M.Update)
    elseif tonumber(arg) then cfg().rows = tonumber(arg) end
    for i, l in ipairs(M.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow meters on|off   /flow meters 3|5|10   /flow meters run (show this run)   /flow meters runs (the kept runs)")
end
-- /flow meter: show them now and keep them shown (alone too); again: back
-- to "in a group or at a dummy". ("How can I open the meter if I want to
-- see it at any time?", 0.35.213)
function M.SetAlways(on)
    cfg().always = on and true or nil
    if on then cfg().off = nil end
    pcall(M.Update)
end
ns.commands.meter = function(arg)
    arg = (arg or ""):lower()
    if arg ~= "" then return ns.commands.meters(arg) end
    M.SetAlways(not cfg().always)
    ns:Print(cfg().always and "Flow Meters: shown all the time now (/flow meter again: only in a group or at a training dummy)."
        or "Flow Meters: back to showing in a group or at a training dummy.")
end
ns:Register("help", "meters", { order = 33, title = "Flow Meters", lines = {
    "In a group (and at a training dummy): threat on your target and damage per second, the top two and you.",
    "In a dungeon or raid a Fight / All / Run switch stands above them. Run: your whole stay, with totals and how many of its fights each member took part in (also right-click, Counting). /flow meters run shows it, /flow meters runs lists the kept runs.",
    "Right-click them, Show: in combat, in group, always, or Hide. Hidden, they come back with the Meters tick (Flow menu, Flow windows) or /flow meters on.",
    "/flow meter: show them all the time (again: back to groups and dummies). /flow meters on|off (off is Hide), /flow meters 3|5|10 (people in each meter). Right-click them: which meters, rows of meters. Ctrl + drag moves them.",
} })

-- The meters' own menu (right-click them): rows, decimals, when they show.
function M.ContextItems()
    local items = { { title = true, text = "Flow Meters" } }
    -- Show: when.
    items[#items + 1] = { title = true, text = "Show" }
    for _, w in ipairs({ { "combat", "Show in combat" }, { "group", "Show in group" }, { "always", "Always show" }, { "hide", "Hide" } }) do
        items[#items + 1] = { text = w[2], radio = true, stay = true, when = w[1],
            tip = w[1] == "hide" and ("Never shown: not in a group, a fight or at a training dummy. " .. M.HIDE_HINT) or nil,
            checked = M.WhenKey(cfg()) == w[1], refresh = function(it) it.checked = M.WhenKey(cfg()) == w[1] end,
            func = function() M.SetWhen(w[1]) end }
    end
    -- (0.35.605) Which meters: tick any number, one at least.
    items[#items + 1] = { title = true, text = "Meters |cff999999(tick the ones you want)|r" }
    for _, key in ipairs(M.ALL) do
        local def = M.MeterDef(key)
        items[#items + 1] = { text = def.menu, stay = true, meter = key, tip = def.tip,
            checked = M.Has(key), refresh = function(it) it.checked = M.Has(key) end,
            func = function()
                if not M.SetMeter(key, not M.Has(key)) and M.Has(key) then ns:Print("Flow Meters: one meter at least.") end
            end }
    end
    -- Rows of meters: 1 (side by side) up to one above the other; 4 meters in 2 rows are a square.
    local n = #M.Meters()
    items[#items + 1] = { title = true, text = "Rows of meters" }
    for r = 1, n do
        items[#items + 1] = { text = M.RowsText(r, n), radio = true, stay = true, meterRows = r,
            checked = M.MeterRows() == r, refresh = function(it) it.checked = M.MeterRows() == r end,
            func = function() cfg().meterRows = r; pcall(M.Update) end }
    end
    -- People in each meter (a count's meter has the group's row on top of them).
    items[#items + 1] = { title = true, text = "People in each meter" }
    for _, k in ipairs(M.ROWS) do
        items[#items + 1] = { text = M.RowsLabel(k), radio = true, stay = true,
            checked = M.RowCount() == k, refresh = function(it) it.checked = M.RowCount() == k end,
            func = function() cfg().rows = k; pcall(M.Update) end }
    end
    items[#items + 1] = { title = true, text = "Counting" }
    for _, sp in ipairs(M.SPANS) do
        items[#items + 1] = { text = sp.menu, radio = true, stay = true, span = sp.key,
            checked = M.SpanKey(cfg().span) == sp.key, refresh = function(it) it.checked = M.SpanKey(cfg().span) == sp.key end,
            func = function() M.SetSpan(sp.key) end }
    end
    items[#items + 1] = { text = "Taking part (this run)", stay = true, part = true, tip = M.PART_TIP,
        checked = M.PartOn(), refresh = function(it) it.checked = M.PartOn() end,
        func = function() M.SetPartOn(not M.PartOn()) end }
    items[#items + 1] = { text = "Reset the counts", tip = "The game's counts (This fight, All fights). A run is kept.", func = function() M.Reset() end }
    -- (0.35.937) The kept runs: which one "This run" shows, and starting a new one.
    if ns.meterRuns then
        local okR, more = pcall(ns.meterRuns.MenuItems)
        for _, it in ipairs(okR and type(more) == "table" and more or {}) do items[#items + 1] = it end
    end
    items[#items + 1] = { text = "Deaths: the play-by-play (Flow Deaths)", func = function() if ns.deaths then ns.deaths:Show() end end }
    items[#items + 1] = { title = true, text = "Numbers" }
    for d = 0, 3 do
        items[#items + 1] = { text = d == 0 and "Whole numbers" or string.format("%d decimal%s", d, d == 1 and "" or "s"), radio = true, stay = true,
            checked = M.Decimals() == d, refresh = function(it) it.checked = M.Decimals() == d end,
            func = function() cfg().decimals = d; pcall(M.Update) end }
    end
    -- ("Turn Flow Meters off" stood here until 0.35.963: it is Hide, under Show, now.)
    return items
end

-- The Flow menu's entries (Menu.lua puts them under Flow windows).
-- The Flow menu's tick (0.35.963; until then ticked meant "always shown" and
-- nothing in a menu hid them): unticked exactly when the meters are hidden
-- (Hide on their own right-click menu, /flow meters off: the same saved
-- thing). Ticking brings them back as Always show; unticking hides them. In
-- combat or in a group is chosen on the meters themselves, and the tick is on.
-- Pure: is the tick on?
-- (0.35.998) Ticked only when always shown: in combat or in a group shows unticked, so one tick brings them up to set.
function M.MenuTicked(on, when) return (on and when == "always") and true or false end
-- Pure: what a click on it does: the "when" to set.
function M.MenuClick(ticked)
    return ticked and "hide" or "always"
end
-- Pure: the tick's tooltip, saying when they show now.
M.WHEN_TEXT = { combat = "Shown in combat now.", group = "Shown in a group (and at a training dummy) now.", always = "Always shown now.", hide = "Hidden now." }
function M.MenuTip(when)
    return (M.WHEN_TEXT[when] or M.WHEN_TEXT.group) .. " Ticked only when always shown. Untick: hidden, everywhere. Tick: always shown. Right-click the meters themselves for in combat, in a group, the rows and what they count."
end
function M.MenuItems()
    return { { text = "Meters", stay = true, checked = M.MenuTicked(M.On(), M.WhenKey(cfg())),
        tip = M.MenuTip(M.WhenKey(cfg())),
        refresh = function(it) it.checked = M.MenuTicked(M.On(), M.WhenKey(cfg())); it.tip = M.MenuTip(M.WhenKey(cfg())) end,
        func = function()
            M.SetWhen(M.MenuClick(M.MenuTicked(M.On(), M.WhenKey(cfg()))))
        end } }
end

-------------------------------------------------------------------------------
-- What the game reports around a taunt (0.35.274)
-------------------------------------------------------------------------------
-- "If Growl sets my threat to the same as whoever has aggro, it isn't
-- reflected in our threat meter, and it should be." The meter shows the
-- game's own figure for you on your target and adds nothing to it, so the
-- question is what the game says after a taunt: your share at the moment of
-- the cast and again a moment later go in the log (the diagnostics), with
-- whether the game let Flow read it. Then the cause can be seen, not guessed.
M.TAUNTS = { Growl = true, Taunt = true, ["Mocking Blow"] = true, ["Challenging Shout"] = true,
             ["Challenging Roar"] = true, ["Righteous Defense"] = true, ["Hand of Reckoning"] = true }
-- Pure: your threat on your target, in words. entry: your row of
-- M.ReadThreat's list (nil: you're not on its list); readable: the numbers
-- can be read; why: the reason there's no list.
function M.ThreatNote(entry, readable, why)
    if not entry then return why and ("no figure: " .. why) or "you're not on its threat list" end
    local on = entry.tank and "on you" or "not on you"
    if not readable or entry.value == nil then return "hidden by the game (" .. on .. ")" end
    return string.format("%d%% of whoever it's on (%s)", math.floor(entry.value + 0.5), on)
end
function M.MyThreat()
    local list, readable, why = M.ReadThreat()
    for _, e in ipairs(list or {}) do
        if e.me then return e, readable, why end
    end
    return nil, readable, why
end
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local name = A.SpellInfo(A.Safe(spellID) or 0)
    if not (name and M.TAUNTS[name]) then return end
    local okB, before = pcall(function() return M.ThreatNote(M.MyThreat()) end)
    ns:Log("meters", string.format("%s cast: your threat right then: %s", name, okB and before or "unreadable"))
    if C_Timer then
        C_Timer.After(1.5, function()
            local okA, after = pcall(function() return M.ThreatNote(M.MyThreat()) end)
            ns:Log("meters", string.format("%s, 1.5 s later: %s", name, okA and after or "unreadable"))
        end)
    end
end)

-- The Flow menu, Show (0.35.987: Modules/MenuWindows.lua; 26.53.297: ShowMenu.lua). Its tick has three states (in combat, in a group, always): its own rows.
ns:Register("menuWindow", "meters", { label = "Meters", title = "Flow Meters", kind = "bar", part = "main", order = 40, items = M.MenuItems })
