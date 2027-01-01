-------------------------------------------------------------------------------
-- A dungeon's levels, from the game (0.35.957).
--
-- "Our dungeon levels don't align with what the game shows, can we data drive
-- this so we are always in sync?" Flow never had a level written down for a
-- dungeon: it took the levels of the dungeon's quests in Questie's data (and
-- of its wings' bosses), which reads "Blackrock Depths 1-60" when one quest
-- is level 1, and nothing at all for a dungeon with no quests. The game has
-- its own numbers, the ones its group finder lists. This file asks for them:
--
--   game      what the client says this session: the group finder's
--             activities (C_LFGList.GetActivityInfoTable) first, then the
--             older dungeon list (GetLFGDungeonInfo). Each is asked for by
--             number, a few a frame, once a session, never in a fight; only
--             read, nothing of the game's is called on or changed.
--   learned   what the game said on an earlier session (ns.db.facts.
--             dungeonLevels, the whole account): kept so a client that only
--             lists dungeons near your level still knows the others.
--   shared    what it said for another player (Learned\Facts.lua, "D" lines;
--             /flow places share and tools\share-facts.ps1).
--   guess     Flow's own, from the quests: only when none of those has it.
--
-- DL.Of is the one answer; Dungeons.lua's D.Levels / dungeonRange ask it, so
-- the Dungeons menu, Lower level dungeons, Flow Dungeon Quests' list and the
-- diagnostics all say the same.
--
-- The game's entries are matched to Flow's dungeons by name (Questie's name
-- and the game's own name for the area): "Scarlet Monastery - Graveyard" is
-- the Graveyard wing of Scarlet Monastery. Not checked in game yet: the
-- diagnostics' "dungeon levels" section lists every dungeon with both
-- answers, what the game listed that matched nothing, and the fields the
-- client's tables carry, and a difference is noted as a problem.
--
--   /flow dungeonlevels    the list
-------------------------------------------------------------------------------

local _, ns = ...
local DL = {}
ns.dungeonLevels = DL

DL.SCAN_ACTIVITIES = 2500   -- group finder activity numbers asked for
DL.SCAN_LFG = 3000          -- dungeon list numbers asked for
DL.PERF = "dungeon levels: asking the game"   -- (a few ms a frame: 26.53.145; it was 150 numbers, whatever they took)
DL.WAIT = 6                 -- seconds after login before the first read
DL.MAX_LEVEL = 90
-- Which of the game's two pairs is "the dungeon's levels" when a table has
-- both: its limits (minLevel, maxLevel) or its suggestion (minLevelSuggestion,
-- maxLevelSuggestion; recommended levels in the older list). Unconfirmed on
-- Forever: the diagnostics print both, so one look at the group finder says.
DL.PREFER = "limits"
-- Entries that are another difficulty of a dungeon, not a part of it.
DL.SKIP_WORDS = { "heroic", "mythic", "timewalking", "challenge" }
-- What the game may call a wing Flow names otherwise (the game's words, lower case).
DL.WING_ALIAS = { ["main gate"] = "Live", ["service entrance"] = "Undead", ["living"] = "Live" }
local PRIO = { finder = 2, list = 1 }

ns:OnLoad(function(saved)
    saved.facts = saved.facts or {}
    saved.facts.dungeonLevels = saved.facts.dungeonLevels or {}
end)

local function safe(v) return ns.api and ns.api.Safe and ns.api.Safe(v) or nil end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
-- A name to compare: lower case, no colour codes or punctuation, no leading "the".
function DL.Norm(name)
    if type(name) ~= "string" then return nil end
    local s = name:lower()
    s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
    s = s:gsub("|r", "")
    s = s:gsub("%p", " ")
    s = s:gsub("%s+", " ")
    s = s:gsub("^ ", "")
    s = s:gsub(" $", "")
    s = s:gsub("^the ", "")
    if s == "" then return nil end
    return s
end

local function level(v)
    v = tonumber(v)
    if v and v >= 1 and v <= DL.MAX_LEVEL then return math.floor(v) end
    return nil
end
-- The levels out of the game's numbers: its limits and its suggestion.
-- -> lo, hi (hi nil when the game gives no top), or nil.
function DL.Range(minLimit, maxLimit, minSuggest, maxSuggest, prefer)
    local a, b, c, d = level(minLimit), level(maxLimit), level(minSuggest), level(maxSuggest)
    local lo, hi
    if (prefer or DL.PREFER) == "limits" then
        lo, hi = a or c, b or d
        if a and b and b < a then lo, hi = c or a, d end
    else
        lo, hi = c or a, d or b
        if c and d and d < c then lo, hi = a or c, b end
    end
    if not lo then return nil end
    if hi and hi < lo then hi = nil end
    return lo, hi
end

-- The key a dungeon's (or one wing's) levels are kept under: "796", "796:Graveyard".
function DL.Key(key, wing)
    if wing and wing ~= "" then return tostring(key) .. ":" .. tostring(wing) end
    return tostring(key)
end

local function put(slot, e)
    local better = not slot.lo or (PRIO[e.src] or 0) > (PRIO[slot.src] or 0)
        or ((PRIO[e.src] or 0) == (PRIO[slot.src] or 0) and e.lo < slot.lo)
    if better then slot.lo, slot.hi, slot.src, slot.as, slot.raw = e.lo, e.hi, e.src, e.name, e.raw end
end
local function skipped(rest)
    for _, w in ipairs(DL.SKIP_WORDS) do if rest:find(w, 1, true) then return true end end
    return false
end

-- The game's entries set against Flow's dungeons.
--   game: { { name, lo, hi, src ("finder", "list"), raw } }
--   flow: { { key, name, names = { more names }, wings = { { name, title } } } }
-- -> byKey = { [key] = { lo, hi, src, as, union (true: its parts put together),
--      wings = { [wing] = { lo, hi, src, as } }, parts = { [words] = { lo, hi, src, as } } } },
--    unmatched = { entries no dungeon of Flow's is named like }
function DL.Match(game, flow)
    local byName, byTitle = {}, {}
    for _, f in ipairs(flow or {}) do
        local names = { f.name }
        for _, n in ipairs(f.names or {}) do names[#names + 1] = n end
        for _, n in ipairs(names) do
            local k = DL.Norm(n)
            if k and not byName[k] then byName[k] = f end
        end
        for _, w in ipairs(f.wings or {}) do
            local k = DL.Norm(w.title)
            if k then byTitle[k] = { f, w } end
        end
    end
    local out, unmatched = {}, {}
    local function slot(f)
        out[f.key] = out[f.key] or { wings = {}, parts = {} }
        return out[f.key]
    end
    for _, e in ipairs(game or {}) do
        local n = DL.Norm(e.name)
        if n and e.lo then
            n = n:gsub(" normal$", "")
            if byName[n] then
                put(slot(byName[n]), e)
            elseif byTitle[n] then
                local s = slot(byTitle[n][1])
                local wn = byTitle[n][2].name
                s.wings[wn] = s.wings[wn] or {}
                put(s.wings[wn], e)
            else
                local best, bl
                for fn, f in pairs(byName) do
                    if #fn > (bl or 0) and n:sub(1, #fn + 1) == fn .. " " then best, bl = f, #fn end
                end
                if not best then
                    unmatched[#unmatched + 1] = e
                else
                    local rest = n:sub(bl + 2)
                    if not skipped(rest) then
                        local s, wing = slot(best), nil
                        for _, w in ipairs(best.wings or {}) do
                            local wn = DL.Norm(w.name)
                            if wn and (rest == wn or rest:find(wn, 1, true) or DL.WING_ALIAS[rest] == w.name) then wing = w.name end
                        end
                        local t = wing and s.wings or s.parts
                        local k = wing or rest
                        t[k] = t[k] or {}
                        put(t[k], e)
                    end
                end
            end
        end
    end
    -- A dungeon the game lists only in parts: all of them together.
    for _, s in pairs(out) do
        if not s.lo then
            local lo, hi, src, open = nil, nil, nil, false
            for _, t in ipairs({ s.wings, s.parts }) do
                for _, p in pairs(t) do
                    if not lo or p.lo < lo then lo = p.lo end
                    if p.hi then if not hi or p.hi > hi then hi = p.hi end else open = true end
                    src = src or p.src
                end
            end
            if lo then s.lo, s.hi, s.src, s.union = lo, (not open) and hi or nil, src, true end
        end
    end
    return out, unmatched
end

-- The one answer, from the four places in their order. game / own / shared:
-- { lo, hi } or nil; the guess: Flow's own. A top the game doesn't give is
-- the guess's (never under the game's bottom).
-- -> lo, hi, from ("game", "learned", "shared", "guess"), or nil.
function DL.Resolve(game, own, shared, guessLo, guessHi)
    for _, c in ipairs({ { game, "game" }, { own, "learned" }, { shared, "shared" } }) do
        local e = c[1]
        local lo = type(e) == "table" and level(e.lo) or nil
        if lo then
            local hi = level(e.hi)
            if not hi or hi < lo then hi = (guessHi and guessHi >= lo) and guessHi or lo end
            return lo, hi, c[2]
        end
    end
    if guessLo then return guessLo, guessHi or guessLo, "guess" end
    return nil
end

-- Pure: do two ranges differ? (nil: one of them isn't known.)
function DL.Differs(lo, hi, lo2, hi2)
    if not (lo and lo2) then return nil end
    return lo ~= lo2 or (hi or lo) ~= (hi2 or lo2)
end

local function rangeText(lo, hi)
    if not lo then return "?" end
    hi = hi or lo
    return lo == hi and tostring(lo) or (lo .. "-" .. hi)
end
DL.RangeText = rangeText

-- Pure: what the game said, into the saved table ({ [DL.Key] = { lo, hi } }): the game's latest wins.
-- -> how many changed.
function DL.Learn(store, byKey)
    local n = 0
    local function keep(k, e)
        if not (e and level(e.lo)) then return end
        local old = store[k]
        if not old or old.lo ~= e.lo or old.hi ~= e.hi then store[k] = { lo = e.lo, hi = e.hi }; n = n + 1 end
    end
    for key, s in pairs(byKey or {}) do
        keep(DL.Key(key), s)
        for wing, w in pairs(s.wings or {}) do keep(DL.Key(key, wing), w) end
    end
    return n
end

-- Pure: the lines to share: "D|796|Graveyard|26|36" (the wing may be empty, the top 0 when not known).
function DL.ShareLines(store)
    local lines = {}
    for k, e in pairs(store or {}) do
        local key, wing = tostring(k):match("^(%d+):?(.*)$")
        if key and type(e) == "table" and level(e.lo) and not wing:find("[|\n\"\\]") and #wing <= 40 then
            lines[#lines + 1] = string.format("D|%s|%s|%d|%d", key, wing, e.lo, level(e.hi) or 0)
        end
    end
    table.sort(lines)
    return lines
end

-- Pure: one shared list's dungeon levels into `into.dungeonLevels` (Facts.lua F.Shared).
function DL.SharedInto(into, data)
    into.dungeonLevels = into.dungeonLevels or {}
    for k, e in pairs(data and data.dungeonLevels or {}) do
        if type(e) == "table" and level(e.lo) then into.dungeonLevels[tostring(k)] = { lo = level(e.lo), hi = level(e.hi) } end
    end
    return into
end

-------------------------------------------------------------------------------
-- Asking the game
-------------------------------------------------------------------------------
DL.game = nil      -- DL.Match's byKey, once read and matched
DL.unmatched = nil
DL.entries = nil   -- what the game listed
DL.state = "not asked yet"

-- One group finder activity -> an entry, or nil.
function DL.ReadActivity(id, get)
    get = get or (C_LFGList and C_LFGList.GetActivityInfoTable)
    if not get then return nil end
    local ok, info = pcall(get, id)
    if not ok or type(info) ~= "table" then return nil end
    local name = safe(info.fullName) or safe(info.shortName)
    if type(name) ~= "string" or name == "" then return nil end
    if not DL.fields then
        local keys = {}
        for k in pairs(info) do if type(k) == "string" then keys[#keys + 1] = k end end
        table.sort(keys)
        DL.fields = keys
    end
    local a, b, c, d = safe(info.minLevel), safe(info.maxLevel), safe(info.minLevelSuggestion), safe(info.maxLevelSuggestion)
    local lo, hi = DL.Range(a, b, c, d)
    return { name = name, lo = lo, hi = hi, src = "finder", id = id,
        raw = string.format("limits %s-%s, suggested %s-%s", tostring(a), tostring(b), tostring(c), tostring(d)) }
end
-- One entry of the older dungeon list -> an entry, or nil.
function DL.ReadListed(id, get)
    get = get or GetLFGDungeonInfo
    if not get then return nil end
    local ok, name, _, _, a, b, _, c, d = pcall(get, id)
    name = ok and safe(name) or nil
    if type(name) ~= "string" or name == "" then return nil end
    a, b, c, d = safe(a), safe(b), safe(c), safe(d)
    local lo, hi = DL.Range(a, b, c, d)
    return { name = name, lo = lo, hi = hi, src = "list", id = id,
        raw = string.format("limits %s-%s, recommended %s-%s", tostring(a), tostring(b), tostring(c), tostring(d)) }
end

-- Flow's dungeons with every name each may go by (Questie's, and the game's own for the area).
function DL.Flow()
    local D = ns.dungeons
    local list = D and D.LevelGuesses and D.LevelGuesses()
    if not list then return nil end
    local area = C_Map and C_Map.GetAreaInfo
    for _, f in ipairs(list) do
        f.names = {}
        if area and type(f.key) == "number" then
            local ok, name = pcall(area, f.key)
            name = ok and safe(name) or nil
            if type(name) == "string" and name ~= "" then f.names[1] = name end
        end
    end
    return list
end

-- What was read, set against Flow's dungeons (again once Questie's dungeons are in), kept, and compared.
function DL.Apply()
    if not DL.entries then return false end
    local flow = DL.Flow()
    if not flow then return false end
    local ok, byKey, unmatched = pcall(DL.Match, DL.entries, flow)
    if not ok then
        DL.game, DL.unmatched = {}, {}   -- (asked once: not again at every reading)
        DL.state = "matching failed: " .. tostring(byKey)
        return false
    end
    DL.game, DL.unmatched = byKey, unmatched
    local store = ns.db and ns.db.facts and ns.db.facts.dungeonLevels
    local changed = store and DL.Learn(store, byKey) or 0
    local matched = 0
    for _ in pairs(byKey) do matched = matched + 1 end
    DL.state = string.format("read: %d entries from the game, %d of Flow's %d dungeons matched", #DL.entries, matched, #flow)
    if changed > 0 then ns:Log("facts", string.format("dungeon levels: %d read from the game (new or changed)", changed)) end
    -- The lists made before this was known are made again.
    if ns.dungeons and (changed > 0 or not DL.applied) then ns.dungeons.dirty = true end
    DL.applied = true
    DL.CheckSoon(1)
    return true
end

-- Asks the game for every entry by number, a few ms a frame. Once a session.
function DL.Scan()
    if DL.scanning or DL.entries then return end
    local hasA = C_LFGList and C_LFGList.GetActivityInfoTable
    local hasL = GetLFGDungeonInfo
    if not (hasA or hasL) then
        DL.entries = {}
        DL.state = "this client has neither C_LFGList.GetActivityInfoTable nor GetLFGDungeonInfo: nothing to ask"
        return
    end
    DL.scanning = true
    DL.state = "reading"
    local list, counts = {}, { finder = 0, list = 0 }
    local function ask(breathe)
        for i = hasA and 1 or DL.SCAN_ACTIVITIES + 1, DL.SCAN_ACTIVITIES + (hasL and DL.SCAN_LFG or 0) do
            local ok, e
            if i <= DL.SCAN_ACTIVITIES then ok, e = pcall(DL.ReadActivity, i)
            else ok, e = pcall(DL.ReadListed, i - DL.SCAN_ACTIVITIES) end
            if ok and e then
                list[#list + 1] = e
                counts[e.src] = counts[e.src] + 1
            end
            breathe()
        end
    end
    DL.job = ns.perf.Spread(DL.PERF, ask, function(ok, err)
        if not ok then ns:Log("error", DL.PERF .. ": " .. tostring(err)) end
        DL.scanning = false
        DL.entries, DL.counts = list, counts
        DL.state = string.format("read: %d entries from the game, Flow's dungeons not in yet", #list)
        DL.Apply()
    end, ns.perf.OutOfFights(2))
end

-- The answer for a dungeon (wing: one wing's). guessLo, guessHi: Flow's own.
function DL.Of(key, wing, guessLo, guessHi)
    if DL.entries and not DL.game then pcall(DL.Apply) end
    local g = DL.game and DL.game[key]
    if g and wing then g = g.wings and g.wings[wing] end
    local k = DL.Key(key, wing)
    local own = ns.db and ns.db.facts and ns.db.facts.dungeonLevels and ns.db.facts.dungeonLevels[k]
    local sh = ns.facts and ns.facts.Shared and ns.facts.Shared().dungeonLevels
    return DL.Resolve(g, own, sh and sh[k], guessLo, guessHi)
end

-------------------------------------------------------------------------------
-- The diagnostics, and a difference as a problem
-------------------------------------------------------------------------------
-- Every dungeon of Flow's with each answer: { { key, name, wing, lo, hi, from,
-- game = { lo, hi, as, src, raw, union }, guess = { lo, hi }, differs } }.
function DL.Rows()
    local flow = DL.Flow()
    local rows = {}
    for _, f in ipairs(flow or {}) do
        local g = DL.game and DL.game[f.key]
        local lo, hi, from = DL.Of(f.key, nil, f.lo, f.hi)
        rows[#rows + 1] = { key = f.key, name = f.name, lo = lo, hi = hi, from = from, game = g, guess = { lo = f.lo, hi = f.hi },
            quests = f.quests, differs = from ~= "guess" and DL.Differs(lo, hi, f.lo, f.hi) or nil }
        for _, w in ipairs(f.wings or {}) do
            local gw = g and g.wings and g.wings[w.name]
            local wl, wh, wf = DL.Of(f.key, w.name, w.lo, w.hi)
            rows[#rows + 1] = { key = f.key, name = f.name, wing = w.name, lo = wl, hi = wh, from = wf, game = gw,
                guess = { lo = w.lo, hi = w.hi }, differs = wf ~= "guess" and DL.Differs(wl, wh, w.lo, w.hi) or nil }
        end
    end
    return rows
end

-- Pure: the problem's words for the rows that differ (a few named), or nil.
function DL.ProblemText(rows)
    local names, n = {}, 0
    for _, r in ipairs(rows or {}) do
        if r.differs then
            n = n + 1
            if #names < 6 then
                names[#names + 1] = string.format("%s%s %s (Flow's guess %s)", tostring(r.name), r.wing and (" " .. r.wing) or "",
                    rangeText(r.lo, r.hi), rangeText(r.guess.lo, r.guess.hi))
            end
        end
    end
    if n == 0 then return nil end
    return string.format("%d dungeon(s) or wing(s) whose levels in the game differ from Flow's guess from their quests; the game's are used: %s%s",
        n, table.concat(names, ", "), n > #names and ", ..." or "")
end
-- Pure: the problem's words when the game listed dungeons and none (or few) of Flow's matched.
function DL.MatchProblem(entries, matched, withQuests)
    if entries > 0 and withQuests > 0 and matched == 0 then
        return string.format("the game listed %d entries and none is named like any of Flow's %d dungeons with quests: the names don't line up", entries, withQuests)
    end
    return nil
end

-- (Once Questie's dungeons are all in: before that Flow's guesses aren't whole.)
function DL.Check()
    if not (DL.game and ns.problems and ns.problems.Note) then return false end
    local D = ns.dungeons
    if not (D and D.Catalog and D:Catalog()) then return false end
    DL.checked = true
    local rows = DL.Rows()
    local text = DL.ProblemText(rows)
    if text then ns.problems.Note("data", "dungeon levels", text) end
    local matched, withQuests = 0, 0
    for _, r in ipairs(rows) do
        if not r.wing and (r.quests or 0) > 0 then
            withQuests = withQuests + 1
            if r.game then matched = matched + 1 end
        end
    end
    local m = DL.MatchProblem(#(DL.entries or {}), matched, withQuests)
    if m then ns.problems.Note("data", "dungeon levels: names", m) end
    return true
end
DL.CHECK_TRIES = 8
function DL.CheckSoon(try)
    local ok, done = pcall(DL.Check)
    if ok and done then return end
    if try < DL.CHECK_TRIES and C_Timer and C_Timer.After then C_Timer.After(15, function() DL.CheckSoon(try + 1) end) end
end

-- What this client has to ask (names only: nothing is called here).
DL.PROBES = {
    "C_LFGList.GetActivityInfoTable", "C_LFGList.GetAvailableCategories", "C_LFGList.GetAvailableActivities",
    "C_LFGList.GetAvailableActivityGroups", "C_LFGList.GetActivityGroupInfo", "C_LFGList.GetCategoryInfo",
    "C_LFGInfo.GetDungeonInfo", "C_LFGInfo.GetAllEntriesForCategory", "GetLFGDungeonInfo", "GetLFDChoiceInfo",
    "GetLFDChoiceOrder", "GetNumRandomDungeons", "GetLFGRandomDungeonInfo", "GetNumRFDungeons", "GetRFDungeonInfo",
    "EJ_GetInstanceByIndex", "EJ_GetInstanceInfo", "EJ_GetNumTiers", "C_EncounterJournal.GetInstanceForGameMap",
    "GetInstanceInfo", "C_Map.GetAreaInfo",
}
function DL.Has(path)
    local a, b = path:match("^([%w_]+)%.([%w_]+)$")
    if a then return type(_G[a]) == "table" and _G[a][b] ~= nil end
    return _G[path] ~= nil
end

function DL.Lines()
    if not DL.checked then pcall(DL.Check) end
    local out = { "dungeon levels (DungeonLevels.lua): " .. tostring(DL.state)
        .. "; the game's first, then what it listed before, then other players', then Flow's guess from the quests" }
    local has, hasnt = {}, {}
    for _, p in ipairs(DL.PROBES) do
        local t = DL.Has(p) and has or hasnt
        t[#t + 1] = p
    end
    out[#out + 1] = "  this client has: " .. (#has > 0 and table.concat(has, ", ") or "none")
    out[#out + 1] = "  it doesn't have: " .. (#hasnt > 0 and table.concat(hasnt, ", ") or "none")
    if DL.counts then
        out[#out + 1] = string.format("  listed by the game: %d group finder activities (numbers 1-%d), %d in the older dungeon list (1-%d); a table's levels are taken as its %s first",
            DL.counts.finder, DL.SCAN_ACTIVITIES, DL.counts.list, DL.SCAN_LFG, DL.PREFER)
    end
    if DL.fields then out[#out + 1] = "  an activity's table carries: " .. table.concat(DL.fields, ", ") end
    local rows = DL.Rows()
    if #rows == 0 then
        out[#out + 1] = "  Flow's dungeons aren't in yet (Questie's list is still being read, or Questie isn't loaded)"
    end
    local used = { game = 0, learned = 0, shared = 0, guess = 0, none = 0 }
    local diff = 0
    for _, r in ipairs(rows) do
        used[r.from or "none"] = (used[r.from or "none"] or 0) + 1
        if r.differs then diff = diff + 1 end
    end
    if #rows > 0 then
        out[#out + 1] = string.format("  %d dungeons and wings: %d by the game now, %d as it listed before, %d from other players, %d by Flow's guess, %d with no level; %d differ from the guess",
            #rows, used.game, used.learned, used.shared, used.guess, used.none, diff)
    end
    for _, r in ipairs(rows) do
        local g = r.game
        local gameText = "the game: nothing"
        if g and g.lo then
            gameText = string.format("the game: %s%s%s", rangeText(g.lo, g.hi),
                g.union and " (its parts together)" or (g.as and (" as \"" .. tostring(g.as) .. "\"") or ""),
                g.raw and (" [" .. tostring(g.src) .. ": " .. g.raw .. "]") or "")
        end
        out[#out + 1] = string.format("  %s%s%s [%s]: %s; Flow's guess: %s; used: %s (%s)", r.differs and "DIFFERS " or "",
            tostring(r.name), r.wing and (" / " .. r.wing) or "", tostring(r.key), gameText, rangeText(r.guess.lo, r.guess.hi),
            rangeText(r.lo, r.hi), tostring(r.from or "nothing known"))
        if g and not r.wing then
            local parts = {}
            for words, p in pairs(g.parts or {}) do parts[#parts + 1] = string.format("%s %s", words, rangeText(p.lo, p.hi)) end
            table.sort(parts)
            if #parts > 0 then out[#out + 1] = "      parts the game lists that aren't wings of Flow's: " .. table.concat(parts, ", ") end
        end
    end
    local un = DL.unmatched or {}
    if #un > 0 then
        local names, seen = {}, {}
        for _, e in ipairs(un) do
            local label = string.format("%s %s", tostring(e.name), rangeText(e.lo, e.hi))
            if not seen[label] then seen[label] = true; names[#names + 1] = label end
        end
        table.sort(names)
        out[#out + 1] = string.format("  the game lists %d that no dungeon of Flow's is named like (other kinds of activity too):", #names)
        for i = 1, math.min(#names, 60) do out[#out + 1] = "      " .. names[i] end
        if #names > 60 then out[#out + 1] = string.format("      ... and %d more", #names - 60) end
    end
    return out
end

ns.commands.dungeonlevels = function()
    if not DL.entries and not DL.scanning then DL.Scan() end
    for i, l in ipairs(DL.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
ns:Register("help", "dungeonlevels", { order = 62, title = "Dungeon levels from the game", lines = {
    "A dungeon's levels are the game's own (its group finder's list), kept for when it doesn't list them, and shared with /flow places share.",
    "/flow dungeonlevels: each dungeon with the game's levels, Flow's guess from its quests, and which is used.",
} })

ns:On("PLAYER_LOGIN", function()
    ns.startUp.Queue("dungeon levels", "advice", function() pcall(DL.Scan) end, DL.WAIT)
end)
