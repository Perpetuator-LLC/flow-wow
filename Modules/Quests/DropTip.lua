-------------------------------------------------------------------------------
-- Flow - Quests/DropTip.lua
-- A mob's tooltip says what it drops for your quests, and how often (0.35.754).
--
-- "I'm also doing the Hardened Shells. And I've killed quite a few of these turtles, and it's still 0 of
-- 9. So if I hold Ctrl while hovering over one of them and targeting them, I'd expect it to show me the
-- drop rate based off a level and mob name."
--
-- Pointing at a mob that drops an item a quest in your log still needs, its tooltip gets a line:
--     Flow: Hardened Tortoise Shell (Hardened Shells, 0 -> 9): 18% from it
-- (the quest data's chance for this very mob). Holding Ctrl (Flow's key for more) adds what your own
-- looting has shown ("Your looting: 5 of them, none dropped it yet") and which other mobs drop the
-- item, each with its chance, your time a kill and so how long one takes from it (26.52.92, KillCost.lua).
-- Pressing or letting go of Ctrl over it redraws it (Modules/UnitTip.lua, the one hook).
--
-- (26.53.2) "this tooltip is too much": a Bloodscalp Axe Thrower drops fifteen pages of the Green Hills of
-- Stranglethorn, a line each. Now everything Flow says of what a mob drops is one part of its tooltip, and it fits
-- (Modules/TipRows.lua): at most three lines, what your route's next step wants first, then the best chance.
-- What belongs together (one quest or its line, names that differ only in a number or an ending) is one line:
--     Flow: Green Hills pages: 15 you need, about 1 in 8 kills drops one
-- What you have enough of, wherever it lies, isn't listed. With Ctrl: which pages, the details of what the next step
-- wants, and what it drops rarely (QuestMarks.lua and DropChance.lua write those).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local DT = {}
ns.dropTip = DT

DT.OTHERS = 4   -- other droppers named under Ctrl

-- Pure: the mob's number from its GUID ("Creature-0-4372-1-30-4143-0000123456" -> 4143), or nil.
function DT.NpcId(guid)
    if type(guid) ~= "string" then return nil end
    local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
    if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
    return nil
end
-- Pure: the steps this mob drops something for. goals: the route's goals (Goals.lua: item, npcs = names,
-- text, title); name: the mob's. -> { goal }
function DT.StepsFor(goals, name)
    local out = {}
    if type(name) ~= "string" then return out end
    for _, g in ipairs(goals or {}) do
        if g.item and type(g.npcs) == "table" then
            for _, n in ipairs(g.npcs) do
                if n == name then out[#out + 1] = g; break end
            end
        end
    end
    return out
end
-- Pure: a chance in words ("18%", "2.5%", "not known").
function DT.Pct(rate)
    if type(rate) ~= "number" then return "chance not known" end
    return rate >= 10 and string.format("%d%%", math.floor(rate + 0.5)) or string.format("%.1f%%", rate)
end
-- Pure: a step's words without its quest's name in front ("Hardened Shells: 0 -> 9 Hardened Tortoise Shell" -> "0 -> 9").
function DT.Progress(g)
    local text = tostring(g.text or "")
    return text:match("(%d+ %-> %d+)") or text:match("(%d+/%d+)") or text:match("(%d+ of about %d+)")
end
-- Pure (0.35.758): one line for each mob that drops it:
-- "  Highland Strider (30-31): 40%, your 8 of 20, 14 s a kill, about 35 s each (fastest for you, best chance)".
-- list: K.Rank's (KillCost.lua): the quickest first where the times are known, then the best chance, then the lowest level.
-- The chance is the quest data's, moved toward your own looting as that grows. (26.52.92) "Fastest for you" stands
-- beside the other two marks, and only when the numbers tell; a mark every line would have isn't written.
-- most: how many of them (nil: DT.OTHERS and two).
function DT.ListLines(list, most)
    most = most or DT.OTHERS + 2
    local K = ns.killCost
    if #list == 0 then return {} end
    local lowest, best, levels, chances = nil, nil, {}, {}
    local nLevels, nChances = 0, 0
    for _, m in ipairs(list) do
        if m.min and (not lowest or m.min < lowest) then lowest = m.min end
        if m.chance and (not best or m.chance > best) then best = m.chance end
        if m.min and not levels[m.min] then levels[m.min] = true; nLevels = nLevels + 1 end
        local c = m.chance or 0
        if not chances[c] then chances[c] = true; nChances = nChances + 1 end
    end
    local verdict = K.Verdict(list)
    local out = { list[1].each and "  Dropped by, quickest first:" or "  Dropped by, best chance first:" }
    for i, m in ipairs(list) do
        if i > most then out[#out + 1] = string.format("  and %d more", #list - i + 1); break end
        local lv = m.min and ((m.max and m.max > m.min) and string.format(" (%d-%d)", m.min, m.max) or string.format(" (%d)", m.min)) or ""
        local marks = {}
        if i == 1 and verdict == "win" then marks[#marks + 1] = "fastest for you" end
        if nChances > 1 and m.chance and m.chance == best then marks[#marks + 1] = "best chance" end
        if nLevels > 1 and m.min == lowest then marks[#marks + 1] = "lowest level" end
        local t = m.tally
        out[#out + 1] = string.format("    %s%s: %s%s%s%s", m.name, lv, DT.Pct(m.chance and math.min(100, m.chance * 100)),
            t and string.format(", your %d of %d", t.got, t.looted) or "", K.Words(m), #marks > 0 and (" (" .. table.concat(marks, ", ") .. ")") or "")
    end
    for _, l in ipairs(K.Under(list, verdict)) do out[#out + 1] = "  " .. l end
    return out
end
-- droppers: { { name, min, max, rate } } (Goals.lua); tallyOf(name) -> { looted, got } or nil; killOf(m) -> K.Kill's
-- or nil (no times: in a fight).
function DT.DropperLines(droppers, tallyOf, killOf, most)
    return DT.ListLines(ns.killCost.Rank(droppers, { tally = tallyOf, kill = killOf }), most)
end
-------------------------------------------------------------------------------
-- What belongs together is one line (26.53.2)
-------------------------------------------------------------------------------

-- Pure: what a name shares with others of its kind, and what's its own: "Green Hills of Stranglethorn - Page 14" ->
-- "Green Hills of Stranglethorn - Page #", "14"; "Tower Key (Left Half)" -> "Tower Key", "Left Half". nil: neither a
-- number nor an ending of its own.
function DT.Family(name)
    if type(name) ~= "string" then return nil end
    local stem, n = name:gsub("%d+", "#")
    if n == 1 then return stem, name:match("%d+") end
    local head, tag = name:match("^(.-)%s*%(([^()]+)%)$")
    if not head then head, tag = name:match("^(.+)%s+%-%s+(.-)$") end
    if not head then head, tag = name:match("^(.+):%s+(.-)$") end
    if not head then head, tag = name:match("^(.+)%s+([IVX]+)$") end
    if head and head ~= "" and tag ~= "" then return head, tag end
    return nil
end
local function plural(w) return w:find("s$") and w or (w:find("[^aeiou]y$") and w:gsub("y$", "ies") or w .. "s") end
-- Pure: a family's name in a few words, and one of them: "Green Hills pages", "Page"; "Relic Fragments", "Fragment".
function DT.FamilyName(stem)
    local head, noun = stem:match("^(.+)%s+%-%s+(%a+)%s*#$")
    if head then return (head:match("^(.-)%s+of%s") or head) .. " " .. plural(noun:lower()), noun end
    local all = stem:match("^(.-)%s*#$")
    if all then return plural(all), all:match("(%a+)$") end
    return (stem:gsub("%s*#%s*", " ")), nil
end

-- Pure: the chance that a kill drops at least one of several. rates: percents, false where it isn't known.
-- -> percent or nil (none known), whether some weren't known
function DT.AnyOf(rates)
    local miss, known, some = 1, 0, false
    for _, r in ipairs(rates or {}) do
        if type(r) == "number" then known = known + 1; miss = miss * (1 - math.min(100, math.max(0, r)) / 100) else some = true end
    end
    if known == 0 then return nil, some end
    return (1 - miss) * 100, some
end
-- Pure: that chance in words.
function DT.Odds(rate, some)
    if not rate then return "chance not known" end
    if rate <= 0 then return "hardly ever one" end
    if rate >= 99.5 then return "every kill drops one" end
    if rate >= 50 then return string.format("%s %d%% of kills drop one", some and "at least" or "about", math.floor(rate + 0.5)) end
    return string.format("%s 1 in %d kills drops one", some and "at least" or "about", math.floor(100 / rate + 0.5))
end

-- Pure: do you have what a step still wants? h: { bags, bank, mail, coming } (on its way from the auction house); have,
-- need: the step's count where it says one. Without one, all a thing needs is to be there.
function DT.Enough(g, h, have, need)
    if g.helping then return false end   -- (a friend's quest: yours don't count for it)
    local away = (h.bank or 0) + (h.mail or 0) + (h.coming or 0)
    if need then return math.max(h.bags or 0, have or 0) + away >= need end
    if g.left then return away >= g.left end
    return (h.bags or 0) + away >= 1
end

-- Pure: a mob's steps in groups. steps: DT.StepsFor's; o: name(item) -> its name or nil, rate(item) -> percent or nil,
-- enough(step), next = { [step's key] = true } (what the route wants next), chain(step) -> what its line of quests is
-- known by, or nil. -> { { { g, name, rate, next } (the best first), rate, some, next } }, the most useful first
function DT.Groups(steps, o)
    o = o or {}
    local groups, by, seen = {}, {}, {}
    for _, g in ipairs(steps or {}) do
        local who = tostring(g.helping or "")
        local same = who .. "|" .. tostring(g.title) .. "|" .. tostring(g.item)
        if not seen[same] and not (o.enough and o.enough(g)) then
            seen[same] = true
            local name = tostring((o.name and o.name(g.item)) or g.target or ns.itemName.Say(g.item))
            local stem = DT.Family(name)
            local chain = o.chain and o.chain(g)
            local keys = { stem and (who .. "|like|" .. stem) or false, g.title and (who .. "|quest|" .. g.title) or false,
                chain and (who .. "|line|" .. tostring(chain)) or false }
            local mine
            for _, k in ipairs(keys) do
                local other = k and by[k]
                if other and not mine then mine = other
                elseif other and other ~= mine then   -- (it ties two groups together: one from now on)
                    for _, m in ipairs(other) do mine[#mine + 1] = m end
                    for k2, v in pairs(by) do if v == other then by[k2] = mine end end
                    other.gone = true
                end
            end
            if not mine then mine = {}; groups[#groups + 1] = mine end
            for _, k in ipairs(keys) do if k then by[k] = mine end end
            mine[#mine + 1] = { g = g, name = name, stem = stem, rate = o.rate and o.rate(g.item) or nil, at = #seen,
                next = o.next and g.key ~= nil and o.next[g.key] or false }
        end
    end
    local out = {}
    for _, m in ipairs(groups) do
        if not m.gone then
            local rates = {}
            for i, e in ipairs(m) do e.at = i; rates[i] = e.rate or false; m.next = m.next or e.next end
            m.rate, m.some = DT.AnyOf(rates)
            table.sort(m, function(a, b)
                if a.next ~= b.next then return a.next end
                if (a.rate or -1) ~= (b.rate or -1) then return (a.rate or -1) > (b.rate or -1) end
                return a.at < b.at
            end)
            out[#out + 1] = m
        end
    end
    return DT.Order(out)
end
-- Pure: the most useful first: what the route's next step wants, then the best chance, then as they came.
function DT.Order(list)
    for i, m in ipairs(list) do m.at = i end
    table.sort(list, function(a, b)
        if (a.next or false) ~= (b.next or false) then return a.next and true or false end
        if (a.rate or -1) ~= (b.rate or -1) then return (a.rate or -1) > (b.rate or -1) end
        return a.at < b.at
    end)
    return list
end

-- Pure: the quests of a group, in the order of their names, and what all its names share (nil: nothing).
local function about(m)
    local titles, seen, stem = {}, {}, m[1].stem
    for _, e in ipairs(m) do
        if e.stem ~= stem then stem = nil end
        local q = tostring(e.g.title or "your quest")
        if not seen[q] then seen[q] = true; titles[#titles + 1] = q end
    end
    table.sort(titles)
    return titles, stem
end
-- Pure: a group's one line.
function DT.HeadOf(m)
    local e = m[1]
    if #m == 1 then
        local prog = DT.Progress(e.g)
        return string.format("Flow: %s (%s%s): %s from it", e.name, tostring(e.g.title or "your quest"), prog and (", " .. prog) or "", DT.Pct(e.rate))
    end
    local titles, stem = about(m)
    local what = stem and DT.FamilyName(stem) or (titles[1] .. (#titles > 1 and string.format(" and %d more quest%s", #titles - 1, #titles == 2 and "" or "s") or ""))
    return string.format("Flow: %s: %d %s%s, %s", what, #m, stem and "" or "things ",
        e.g.helping and (tostring(e.g.helping) .. " needs") or "you need", DT.Odds(m.rate, m.some))
end
DT.TAGS = 60   -- letters of numbers or endings on one line
-- Pure: a group spelled out: "  Pages 1, 4, 6, 8, 10: about 1% each" and which quests they're for, or a line a thing.
function DT.SpellOut(m)
    local out = {}
    if #m == 1 then return out end
    local titles, stem = about(m)
    if stem then
        local tags, lo, hi = {}, nil, nil
        for i, e in ipairs(m) do
            local _, tag = DT.Family(e.name)
            tags[i] = tag
            if e.rate then lo, hi = math.min(lo or e.rate, e.rate), math.max(hi or e.rate, e.rate) end
        end
        table.sort(tags, function(a, b)
            local na, nb = tonumber(a), tonumber(b)
            if na and nb and na ~= nb then return na < nb end
            return a < b
        end)
        local text, shown = tags[1], 1
        for i = 2, #tags do
            if #text + #tags[i] + 2 > DT.TAGS then break end
            text, shown = text .. ", " .. tags[i], i
        end
        local _, noun = DT.FamilyName(stem)
        local each = "chance not known"
        if lo then each = hi - lo < 1 and string.format("about %d%% each", math.max(1, math.floor((lo + hi) / 2 + 0.5))) or (DT.Pct(lo) .. " to " .. DT.Pct(hi) .. " each") end
        out[1] = string.format("  %s%s%s: %s", noun and (plural(noun) .. " ") or "", text, shown < #tags and " ..." or "", each)
        out[2] = "  For " .. table.concat(titles, ", ", 1, math.min(#titles, DT.OTHERS)) .. (#titles > DT.OTHERS and string.format(" and %d more quests", #titles - DT.OTHERS) or "")
        return out
    end
    for _, e in ipairs(m) do
        local prog = DT.Progress(e.g)
        out[#out + 1] = string.format("  %s%s: %s", e.name, prog and (" (" .. prog .. ")") or "", DT.Pct(e.rate))
    end
    return (ns.tipRows.Cut(out, DT.OTHERS + 1, "  and %d more"))
end
-- Pure: what Ctrl shows of one thing: your looting, and every mob that drops it (0.35.758), with its levels and its
-- chance, the best chance first, and what your looting of each has shown: "the different levels of those mobs probably
-- have different drop rates. If it doesn't matter, I want to pick the lowest. If it does, the one that gives me the
-- highest drop rate." most: how many mobs.
function DT.Details(g, tally, killOf, most)
    local rows = {}
    local t = tally and tally(g.item, g.npcs)
    if t then
        rows[#rows + 1] = t.got > 0 and string.format("  Your looting: %d of %d dropped it (about 1 in %d)", t.got, t.looted, math.max(1, math.floor(t.looted / t.got + 0.5)))
            or string.format("  Your looting: %d of them, none dropped it yet", t.looted)
    end
    for _, line in ipairs(DT.DropperLines(g.droppers, tally and function(name) return tally(g.item, { name }) end or nil, killOf, most)) do
        rows[#rows + 1] = line
    end
    if not g.droppers then
        local others = {}
        for _, n in ipairs(g.npcs or {}) do others[#others + 1] = n end
        if #others > 1 then
            rows[#rows + 1] = "  Also from: " .. table.concat(others, ", ", 1, math.min(#others, DT.OTHERS)) .. (#others > DT.OTHERS and string.format(" and %d more", #others - DT.OTHERS) or "")
        end
    end
    return rows
end

-- Pure: the groups as blocks for TipRows.lua. Only the first has its details: one of its things when the next step
-- wants that one, or when it's the only thing in it. -> { { head, lines, rate, next } }
function DT.Blocks(groups, full, tally, killOf)
    local out = {}
    for i, m in ipairs(groups) do
        local lines = full and DT.SpellOut(m) or {}
        if full and i == 1 and (#m == 1 or m[1].next) then
            if #m > 1 then lines[#lines + 1] = string.format("  %s, your next step:", m[1].name) end
            for _, l in ipairs(DT.Details(m[1].g, tally, killOf, #groups + #m > 2 and DT.OTHERS or nil)) do lines[#lines + 1] = l end
        end
        out[i] = { head = DT.HeadOf(m), lines = lines, rate = m.rate, next = m.next }
    end
    return out
end
-- Pure: the blocks laid out. A quiet one (it drops, but it isn't worth hunting) shows with Ctrl only, and last.
function DT.Lay(blocks, full)
    local loud, quiet = {}, {}
    for _, b in ipairs(blocks) do local to = b.quiet and quiet or loud; to[#to + 1] = b end
    DT.Order(loud)
    if full then
        for _, b in ipairs(quiet) do loud[#loud + 1] = b end
        return (ns.tipRows.Blocks(loud, ns.tipRows.LONG))
    end
    local heads = {}
    for i, b in ipairs(loud) do heads[i] = b.head end
    return ns.tipRows.Short(heads)
end
-- Pure: the rows for a mob's steps. rateOf(itemId, npcId); npcId: this mob's; full: Ctrl held; tally(itemId, droppers)
-- -> { looted, got } or nil (your looting); nameOf(itemId); killOf(m): DT.DropperLines'; o: DT.Groups' enough, next, chain.
function DT.Rows(steps, rateOf, npcId, full, tally, nameOf, killOf, o)
    o = o or {}
    local groups = DT.Groups(steps, { name = nameOf, rate = function(item) return npcId and rateOf(item, npcId) or nil end,
        enough = o.enough, next = o.next, chain = o.chain })
    return DT.Lay(DT.Blocks(groups, full, tally, killOf), full), groups
end

local function questieDB()
    local Q = ns.quests
    local f = Q and Q.QuestieDB
    if type(f) == "function" then local ok, db = pcall(f); return ok and db or nil end
    return f
end
local function rateOf(itemId, npcId) return ns.quests and ns.quests.DropRate and ns.quests.DropRate(questieDB(), itemId, npcId) or nil end
local function tally(itemId, droppers)
    local DL = ns.dropLog
    return DL and DL.Tally and ns.db and ns.db.dropLog and DL.Tally(ns.db.dropLog, itemId, droppers, not DL.Counts(itemId)) or nil
end
DT.Tally = tally   -- (KillCost.lua)
local function nameOf(id) return A.ItemInfo and (A.ItemInfo(id)) or nil end

-- (26.52.92) What a profession's plan has you loot from this mob (SkillPlan.lua's farm steps): with Ctrl, the same list of
-- who drops it, once there's anything to say of any. goals: lists of steps; listOf(goal) -> K.Rank's or nil. -> rows
function DT.FarmRows(goals, name, listOf)
    local rows, seen = {}, {}
    for _, of in ipairs(goals) do
        for _, g in ipairs(of) do
            local mine = false
            for _, n in ipairs(g.farm and not seen[g.key] and g.npcs or {}) do if n == name then mine = true end end
            local list = mine and listOf(g) or nil
            if list and list[1] and list[1].chance then
                seen[g.key] = true
                rows[#rows + 1] = string.format("Flow: %s (%s%s)", tostring(g.loot), tostring(g.prof or "your plan"),
                    g.need and string.format(", %d/%d", g.have or 0, g.need) or "")
                for _, l in ipairs(DT.ListLines(list)) do rows[#rows + 1] = l end
            end
        end
    end
    return rows
end

-- Pure: those rows as blocks for TipRows.lua, one a "Flow:" line with what's under it.
function DT.FarmBlocks(rows)
    local out = {}
    for _, r in ipairs(rows) do
        if r:find("^Flow:") then out[#out + 1] = { head = r, lines = {} }
        elseif out[1] then table.insert(out[#out].lines, r) end
    end
    return out
end

-- What the route wants next: the arrow's step, the route's first, and those on its row. -> { [key] = true }
function DT.NextKeys(N)
    local out = {}
    local function add(g) if g and g.key then out[g.key] = true end end
    local cur, first = N and N.current, N and N.plan and N.plan[1]
    add(cur and cur.goal)
    add(first and first.goal)
    for _, g in ipairs(first and ns.areas and ns.areas.MembersOf(N.plan, first.goal) or {}) do add(g) end
    return out
end
-- Enough of what a step wants, in your bags, your bank, your mail or on its way from the auction house (QuestHeld.lua).
local function enough(g)
    local QH, BL = ns.questHeld, ns.buyLog
    local have, need = ns.areas.Count(g)
    return DT.Enough(g, { bags = tonumber(A.Count(g.item)) or 0, bank = QH.InBank(g.item), mail = QH.InMail(g.item), coming = BL.Coming(g.item) }, have, need)
end
-- (26.53.168) What this mob has for your quests: the route's steps, and what a quest of your log needs first and has no step
-- for now (held, or another zone first). From the same list as the sign on its nameplate (NeedsFirst.lua's NF.ToFind).
function DT.StepsOf(goals, name)
    local out, seen = DT.StepsFor(goals, name), {}
    for _, g in ipairs(out) do if g.key then seen[g.key] = true end end
    for _, g in ipairs(type(name) == "string" and ns.questMarks.NeedsFrom(name) or {}) do
        if not seen[g.key] then seen[g.key] = true; out[#out + 1] = g end
    end
    return out
end
-- The line of quests a step's is in, known by its first one.
local function chain(g)
    local id = ns.focus and ns.focus.QuestOf(g.key)
    return id and ns.questLine and (ns.questLine.ChainOf(id))[1] or nil
end
-- (A part of Flow that fails here costs its own answer, never the tooltip; the problem list has it.)
local function try(fn)
    return function(g)
        local ok, v = pcall(fn, g)
        if ok then return v end
        if not ns.tests.running then pcall(ns.problems.Caught, v) end
        return nil
    end
end
DT._enough, DT._chain = enough, chain   -- (tests)

-- Everything Flow says of what a mob drops, from your route as it is. -> rows: texts, or { text, r, g, b }
function DT.RowsFor(name, npcId, full)
    local N, K = ns.nav, ns.killCost
    local goals = N and N.Goals and ns.rareDrops.With(N:Goals(), N.alongGoals) or {}   -- (those in one step too)
    local now = full and not K.Busy()   -- (the times: never in a fight)
    local nextKeys = DT.NextKeys(N)
    local groups = DT.Groups(DT.StepsOf(goals, name), { name = nameOf, rate = function(item) return npcId and rateOf(item, npcId) or nil end,
        enough = try(enough), next = nextKeys, chain = try(chain) })
    local blocks = DT.Blocks(groups, full, tally, now and K.Killer() or nil)
    -- What a profession wants of it, and what it drops that starts a quest (QuestMarks.lua).
    local farm = now and DT.FarmBlocks(DT.FarmRows({ goals, N and N.alongGoals or {} }, name, K.ListFor)) or nil
    for _, b in ipairs(ns.questMarks.TipBlocks(name, full, nextKeys, farm)) do blocks[#blocks + 1] = b end
    return DT.Lay(blocks, full)
end

local unitOf = ns.TipUnit
function DT.Add(tt)
    local unit = unitOf(tt)
    if not unit or A.Safe(UnitIsPlayer(unit)) then return false end
    local name = A.Safe(UnitName(unit))
    if type(name) ~= "string" then return false end
    local rows = DT.RowsFor(name, DT.NpcId(A.Safe(UnitGUID(unit))), ns.hands.Ctrl())
    if #rows == 0 then return false end
    for _, r in ipairs(rows) do
        if type(r) == "table" then tt:AddLine(r[1], r[2], r[3], r[4], true)
        elseif r:find("^Flow:") then tt:AddLine(r, 1, 0.82, 0.25)
        else tt:AddLine(r, 0.75, 0.75, 0.75) end
    end
    tt:Show()
    return true
end
ns:Register("unitTipPart", "questDrops", { order = 10, write = function(tt) return DT.Add(tt) end })   -- (UnitTip.lua)
