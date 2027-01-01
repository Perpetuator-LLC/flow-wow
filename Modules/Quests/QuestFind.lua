-------------------------------------------------------------------------------
-- Flow - Quests/QuestFind.lua
-- Finding a quest by anything in it (26.53.117): the one search behind Flow Quest Log's box and Flow Planner's.
--
-- "I can just type way, and it'll find the waylaid crates delivered. So it's searching through the names of the quest,
-- the text of the quest, the items, the deliverables, the people." Flow Planner's box looked at names only: "way" found
-- nothing, "hire" did.
--
-- What is looked through, and how a match is said (QF.KINDS, best first):
--   its name          nothing to say
--   its objectives    "objective: Waylaid Crates delivered"
--   its text, the items it wants, gives, starts from or rewards, its people, its mobs and objects, its zones
-- Your own quests come from the game (name, objectives, text, rewards) and Questie's data (the rest). Every other
-- quest comes from Questie's data alone.
--
-- Cost: names first, then the rest a quest at a time, a few ms a frame (ns.perf.Spread) and not in a fight. It begins
-- when a window's box is typed in (QF.Use) and all of it is forgotten when the last window using it closes (QF.Leave).
-- Nothing of Questie's is copied here or saved.
--
-- Pure: QF.Plain, QF.Match, QF.Entry, QF.Look, QF.Pick, QF.Where, QF.Snippet. From the game: QF.env (the tests stand in it).
-------------------------------------------------------------------------------

local _, ns = ...
local QF = {}
ns.questFind = QF

QF.LETTERS = 2       -- typed before it looks
QF.MOST = 40         -- quests that aren't yours, listed at once
QF.DROPS = 4         -- names of who drops an item
QF.SNIP = 24         -- letters of a quest's text shown on each side of the match
QF.TELL = 400        -- quests read between two repaints of the window
-- A part's kind: how it ranks (a name before an objective before the rest) and how it's said.
QF.KINDS = {
    name = { rank = 1 }, objective = { rank = 2, say = "objective" }, item = { rank = 3, say = "item" }, person = { rank = 3, say = "person" },
    mob = { rank = 3, say = "mob or object" }, zone = { rank = 3, say = "zone" }, text = { rank = 4, say = "text" },
}

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- Pure: capitals, apostrophes and line breaks don't matter.
function QF.Plain(s) return (tostring(s or ""):lower():gsub("\226\128\153", ""):gsub("['`]", ""):gsub("%s+", " ")) end
-- Pure: how well a text fits what was typed: 1 it begins with it, 2 one of its words does, 3 it's somewhere in it, 4 its
-- words are all there but apart; or nil. Both already plain.
function QF.Match(plain, text)
    local at = plain:find(text, 1, true)
    if at == 1 then return 1 end
    if at then return plain:find(" " .. text, 1, true) and 2 or 3 end
    if not text:find(" ", 1, true) then return nil end
    for word in text:gmatch("%S+") do if not plain:find(word, 1, true) then return nil end end
    return 4
end
-- Pure: what was typed, ready to look for, or nil (too short).
function QF.Typed(s)
    local text = QF.Plain(s):gsub("^ ", ""):gsub(" $", "")
    return #text >= QF.LETTERS and text or nil
end

-- Pure: a quest to look through. parts: { { kind, text } } (its name apart).
function QF.Entry(id, name, parts)
    local e = { id = id, name = tostring(name or "?"), parts = {} }
    e.plain = QF.Plain(e.name)
    e.all = e.plain
    return QF.Add(e, parts)
end
-- Pure: more of it (each words once).
function QF.Add(e, parts)
    local all, have = { e.all }, { [e.plain] = true }
    for _, p in ipairs(e.parts) do have[QF.Plain(p.text)] = true end
    for _, p in ipairs(parts or {}) do
        local text = type(p[2]) == "string" and p[2] or ""
        local plain = QF.Plain(text)
        if plain ~= "" and plain ~= " " and not have[plain] then
            have[plain] = true
            e.parts[#e.parts + 1] = { kind = p[1], text = text }
            all[#all + 1] = plain
        end
    end
    e.all = table.concat(all, "\n")   -- (one look says no for most quests)
    return e
end

-- Pure: a long text cut to what's around the match.
function QF.Snippet(s, text)
    s = s:gsub("%s+", " ")
    if #s <= 2 * QF.SNIP + #text then return s end
    local at = s:lower():find(text, 1, true) or s:lower():find(text:match("%S+"), 1, true) or 1
    local from, to = math.max(1, at - QF.SNIP), math.min(#s, at + #text + QF.SNIP)
    -- (Whole words: never half a letter of another alphabet.)
    if from > 1 then from = (s:find(" ", from, true) or from - 1) + 1; if from > at then from = at end end
    if to < #s then
        local cut = s:sub(1, to):match("^.*() ")
        if cut and cut > at + #text - 1 then to = cut - 1 else to = (s:find(" ", to, true) or #s + 1) - 1 end
    end
    return (from > 1 and "..." or "") .. s:sub(from, to) .. (to < #s and "..." or "")
end

-- Pure: does a quest fit? -> { id, name, kind, text (the part that fits), rank, how }, or nil. Its best part counts.
function QF.Look(e, text)
    if not QF.Match(e.all, text) then return nil end
    local how = QF.Match(e.plain, text)
    if how then return { id = e.id, name = e.name, kind = "name", rank = 1, how = how } end
    local best
    for _, p in ipairs(e.parts) do
        local fit, rank = QF.Match(QF.Plain(p.text), text), QF.KINDS[p.kind].rank
        if fit and (not best or rank < best.rank or (rank == best.rank and fit < best.how)) then
            best = { id = e.id, name = e.name, kind = p.kind, text = p.text, rank = rank, how = fit }
        end
    end
    if best then return best end
    -- Its words are in different parts ("hired textiles"): the first part with one the name hasn't got says where.
    for _, p in ipairs(e.parts) do
        local plain = QF.Plain(p.text)
        for word in text:gmatch("%S+") do
            if plain:find(word, 1, true) and not e.plain:find(word, 1, true) then
                return { id = e.id, name = e.name, kind = p.kind, text = p.text, word = word, rank = 5, how = 4 }
            end
        end
    end
    return nil
end
local function better(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.how ~= b.how then return a.how < b.how end
    if a.name ~= b.name then return a.name < b.name end
    return a.id < b.id
end
-- Pure: those that fit, best first: names, then objectives, then the rest. most: how many (nil: all). -> { hit }, how many more
function QF.Pick(entries, text, most)
    local fits = {}
    for _, e in ipairs(entries or {}) do
        local hit = QF.Look(e, text)
        if hit then fits[#fits + 1] = hit end
    end
    table.sort(fits, better)
    local out = {}
    for i = 1, math.min(#fits, most or #fits) do out[i] = fits[i] end
    return out, #fits - #out
end
-- Pure: where it matched, when that isn't its name: "objective: Waylaid Crates delivered". typed: as QF.Typed gave it.
function QF.Where(hit, typed)
    local k = QF.KINDS[hit.kind]
    if not k.say then return nil end
    return k.say .. ": " .. (hit.kind == "text" and QF.Snippet(hit.text, hit.word or typed or "") or (hit.text:gsub("%s+", " ")))
end
-- Pure: an objective's line without its count, wherever the game puts it: "1/3 Waylaid Crates delivered".
function QF.ObjectiveWords(s) return (tostring(s or ""):gsub("^%s*%d+%s*/%s*%d+%s*", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "")) end

-------------------------------------------------------------------------------
-- From the game and from Questie
-------------------------------------------------------------------------------
QF.env = {}
local E = QF.env
function E.log() return ns.quests.LogEntries() end
-- The game's words for a quest in your log -> its description, what it asks, { reward }
function E.told(id)
    local T = ns.questText.env
    local at = T.index(id)
    local ok, desc, obj
    if at then ok, desc, obj = T.text(at) end
    local got, okR, r = {}, pcall(T.rewards, id)
    for _, list in ipairs(okR and { r.choices, r.items } or {}) do
        for _, it in ipairs(list) do got[#got + 1] = it.name end
    end
    return ok and desc or nil, ok and obj or nil, got
end
function E.ids()
    local src = ns.quests.Source and ns.quests:Source()
    if not (src and src.allIds) then return nil end
    local ok, ids = pcall(src.allIds)
    return ok and ids or nil
end
function E.name(id)
    local src = ns.quests:Source()
    if src.name then return src.name(id) end
    local q = src.get(id)
    return q and q.name or nil
end
-- One field of Questie's: what: "Quest", "NPC", "Object" or "Item".
function E.field(what, id, field)
    local db = ns.quests.QuestieDB and ns.quests.QuestieDB()
    local fn = db and db["Query" .. what .. "Single"]
    if type(fn) ~= "function" or not id then return nil end
    local ok, v = pcall(fn, id, field)
    if ok then return v end
    return nil
end
function E.zone(area) return ns.quests:ZoneName(area) end

-- What Questie's data says of a quest, as parts. (Only names are asked for, a field at a time: far lighter than whole quests.)
function QF.DataParts(id)
    local out = {}
    local function add(kind, text) if type(text) == "string" and text ~= "" then out[#out + 1] = { kind, text } end end
    local function field(name) local v = E.field("Quest", id, name) return type(v) == "table" and v or {} end
    local function list(t, i) return type(t[i]) == "table" and t[i] or {} end
    local function zone(area) if type(area) == "number" and area > 0 then add("zone", E.zone(area)) end end
    local function npc(n, kind) add(kind, E.field("NPC", n, "name")); zone(E.field("NPC", n, "zoneID")) end
    local function object(n, kind) add(kind, E.field("Object", n, "name")); zone(E.field("Object", n, "zoneID")) end
    local function item(n, drops)
        if type(n) ~= "number" or n <= 0 then return end
        add("item", E.field("Item", n, "name"))
        if not drops then return end
        local from = E.field("Item", n, "npcDrops")
        for i, d in ipairs(type(from) == "table" and from or {}) do if i > QF.DROPS then break end npc(d, "mob") end
        from = E.field("Item", n, "objectDrops")
        for i, d in ipairs(type(from) == "table" and from or {}) do if i > QF.DROPS then break end object(d, "mob") end
    end
    local ob = field("objectives")
    for _, c in ipairs(list(ob, 1)) do add("objective", c[2]); npc(c[1], "mob") end
    for _, o in ipairs(list(ob, 2)) do add("objective", o[2]); object(o[1], "mob") end
    for _, i in ipairs(list(ob, 3)) do add("objective", i[2]); item(i[1], true) end
    for _, k in ipairs(list(ob, 5)) do add("objective", k[3]); for i, n in ipairs(list(k, 1)) do if i > QF.DROPS then break end npc(n, "mob") end end
    add("objective", field("triggerEnd")[1])
    local text = field("objectivesText")
    add("text", table.concat(text, " "))
    local starts, ends = field("startedBy"), field("finishedBy")
    for _, n in ipairs(list(starts, 1)) do npc(n, "person") end
    for _, n in ipairs(list(starts, 2)) do object(n, "mob") end
    for _, n in ipairs(list(starts, 3)) do item(n, true) end
    for _, n in ipairs(list(ends, 1)) do npc(n, "person") end
    for _, n in ipairs(list(ends, 2)) do object(n, "mob") end
    item(E.field("Quest", id, "sourceItemId"))
    for _, n in ipairs(field("requiredSourceItems")) do item(n) end
    zone(E.field("Quest", id, "zoneOrSort"))
    return out
end
-- A quest in your log, by the game's own words. q: E.log's entry.
function QF.LogEntry(q)
    local parts = {}
    for _, o in ipairs(q.objectives or {}) do parts[#parts + 1] = { "objective", QF.ObjectiveWords(ns.api.Safe(o.text)) } end
    local desc, obj, got = E.told(q.id)
    parts[#parts + 1] = { "text", ns.api.Safe(obj) }
    parts[#parts + 1] = { "text", ns.api.Safe(desc) }
    for _, name in ipairs(got or {}) do parts[#parts + 1] = { "item", ns.api.Safe(name) } end
    parts[#parts + 1] = { "zone", q.header }
    return QF.Entry(q.id, q.title or q.name or ns.questReview.QuestName(q.id), parts)
end

-------------------------------------------------------------------------------
-- What's been read, while a window needs it
-------------------------------------------------------------------------------
QF.mine = nil          -- your quests: { entry } (nil: to read again)
QF.names = nil         -- every quest of the data: { entry }, once all the names are in
QF.reading = false
QF.users = {}          -- [who] = fn(): what to do when more is in
local job, given = nil, {}   -- given[id]: the parts of the data for a quest of yours, kept while your log changes

local function tell() for _, fn in pairs(QF.users) do pcall(fn) end end
function QF.ReadMine()
    if QF.mine then return QF.mine end
    local out = {}
    for _, q in ipairs(E.log() or {}) do
        if q.id then
            local e = QF.LogEntry(q)
            if given[q.id] then QF.Add(e, given[q.id]) end
            out[#out + 1] = e
        end
    end
    QF.mine = out
    return out
end
-- The reading, run by ns.perf.Spread: every name, then all of your quests, then all of the others.
function QF.ReadAll(breathe, _, wait)
    local ids = E.ids()
    if not ids then return {} end
    local out = {}
    for _, id in ipairs(ids) do
        local ok, name = pcall(E.name, id)
        if ok and type(name) == "string" and name ~= "" then out[#out + 1] = QF.Entry(id, name) end
        breathe()
    end
    QF.names = out
    tell()
    local function more(e)
        while ns.InFight() and wait() do end
        local ok, parts = pcall(QF.DataParts, e.id)
        breathe()
        return ok and parts or {}
    end
    for _, e in ipairs(QF.ReadMine()) do
        given[e.id] = more(e)
        QF.Add(e, given[e.id])
    end
    tell()
    for i, e in ipairs(out) do
        QF.Add(e, more(e))
        if i % QF.TELL == 0 then tell() end
    end
end
-- A window starts looking: who: its name; after(): more has been read.
function QF.Use(who, after)
    QF.users[who] = after or function() end
    if QF.names or QF.reading or not E.ids() then return end
    QF.reading = true
    job = ns.perf.Spread("the quest search: reading the quest data", QF.ReadAll, function(ok, err)
        QF.reading, job = false, nil
        if not ok then
            QF.names = QF.names or {}
            ns:Log("quests", "quest search: " .. tostring(err))
        end
        tell()
    end, QF.later)
end
-- It's closed, or its box is empty for good: a few thousand quests aren't kept for nothing.
function QF.Leave(who)
    QF.users[who] = nil
    if next(QF.users) then return end
    if job then job.Stop() end
    job, given = nil, {}
    QF.names, QF.mine, QF.reading = nil, nil, false
end
function QF.Rush() if job then job.Rush() end end   -- (tests)
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do
    ns:On(event, function() QF.mine = nil end)
end

-- What fits. -> { short } (type more), or { typed, mine = { hit }, others = { hit }, more (others not listed),
-- moreMine, wait (still reading), none (no quest data) }
function QF.Search(typed, mostMine, most)
    local text = QF.Typed(typed)
    if not text then return { short = true } end
    local own, seen, rest = QF.ReadMine(), {}, {}
    for _, e in ipairs(own) do seen[e.id] = true end
    local out = { typed = text, wait = QF.reading or nil, none = E.ids() == nil or nil }
    out.mine, out.moreMine = QF.Pick(own, text, mostMine)
    for _, e in ipairs(QF.names or {}) do if not seen[e.id] then rest[#rest + 1] = e end end
    out.others, out.more = QF.Pick(rest, text, most or QF.MOST)
    return out
end
