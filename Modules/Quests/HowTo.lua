-------------------------------------------------------------------------------
-- Flow - Quests/HowTo.lua (26.53.38)
-- A quest's step says what has to be done first, and the arrow goes where that is done.
--
-- "I don't know where to get it ... I don't see where to get it. It's not on my quest line, so this is something
-- that we need to figure out." The step said "Kill Frostmaw for Frostmaw's Mane"; he comes only when a Fresh Carcass is
-- used at the Flame of Uzel. The quest data said just that, in words and with the place, and Flow showed neither.
--
-- The quest data marks such things apart from the objectives (its "special objectives": words, an icon, which objective,
-- and the things or creatures it's done at). They're read here while the game runs and turned into the step's words:
--   "Use Fresh Carcass at the Flame of Uzel, then kill Frostmaw"
-- The step's text, spots and details are changed where the step is built (Goals.lua calls H.Apply for each quest), so the
-- Flow Tracker, Flow Router, the arrow, the map and the tooltips all say it without knowing of this file.
--
-- Words that are too long for a row, or that don't read as something to do, become a "How:" line in the tooltip instead.
-- With no instruction in the data, the quest item's own "Use:" words serve ("Place upon the Flame of Uzel.").
-- The arrow goes to the mob once Flow sees it's done: the item was used, the one to talk to was talked to, or the mob is
-- there. Where nothing can tell, it stays at the place, which is never wrong while the objective is open.
-------------------------------------------------------------------------------

local _, ns = ...
local H = {}
ns.howTo = H

H.LEAD_MAX = 72      -- letters an instruction may have to lead a row
H.ROW_MAX = 96       -- letters of the whole row
H.NEAR_YARDS = 60    -- a mob this near the place, and nowhere else, comes from it
H.COMES_SPOTS = 2    -- a mob seen at more places than this is simply out there
H.FAR_YARDS = 200    -- the objective this far from the place: being there says you've done it
H.COMES_SECS = 300   -- a summoned mob you didn't kill is gone after this: the arrow goes back to the place
H.DONE_SECS = 1800   -- anything else done this long ago, with the objective still open, may need doing again

local function trim(s) return (s:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end
local function has(s, what) return s:lower():find(what:lower(), 1, true) ~= nil end
local function lowerFirst(s)
    if s:match("^%u%u") or s:match("^%u%.") then return s end
    return (s:gsub("^%u", string.lower))
end
local function upperFirst(s) return (s:gsub("^%l", string.upper)) end

-------------------------------------------------------------------------------
-- Pure: the words
-------------------------------------------------------------------------------

-- A thing's name as a player knows it, or nil (the data names some spots for itself: "... Spell Focus (DND)").
function H.Name(name)
    if type(name) ~= "string" or name == "" then return nil end
    if name:find("DND", 1, true) or name:find("Spell Focus", 1, true) or name:find("Doodad", 1, true) or name:find("Trigger", 1, true) then return nil end
    return name
end
-- "the Flame of Uzel", "Kuramaa's Stump", "The Jewel of the Southsea" -> "the Jewel of ..."
function H.The(name)
    if name:find("^The ") then return "the" .. name:sub(4) end
    if name:find("^%u[%a'%-]*'s? ") then return name end
    return "the " .. name
end

-- What the quest data says to do for a quest, apart from its objectives, in its order:
-- { { at (its number), desc, icon, index (the objective it's for, 0: the quest), kind, names, ids, spawns } }
function H.Read(quest)
    local out = {}
    for at, so in pairs(ns.quests.Marked(quest)) do
        if type(so.spawnList) == "table" and type(so.Description) == "string" and so.Description ~= "" then
            local p = { at = tonumber(at) or 0, desc = so.Description, icon = tonumber(so.Icon), index = tonumber(so.RealObjectiveIndex) or 0,
                kind = so.Type, names = {}, ids = {}, spawns = {}, spots = 0 }
            local seen, keys = {}, {}
            for k in pairs(so.spawnList) do keys[#keys + 1] = k end
            table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
            for _, k in ipairs(keys) do
                local e = so.spawnList[k]
                if type(e) == "table" then
                    local name = H.Name(e.Name)
                    if name and name ~= so.Description and not seen[name] then
                        seen[name] = true
                        p.names[#p.names + 1] = name
                        p.ids[#p.names] = e.Id
                    end
                    if type(e.Spawns) == "table" and next(e.Spawns) then
                        p.spawns[#p.spawns + 1] = e.Spawns
                        p.spots = p.spots + ns.quests.SpawnCount(e.Spawns)
                    end
                end
            end
            out[#out + 1] = p
        end
    end
    table.sort(out, function(a, b) return a.at < b.at end)
    return out
end

-- The data's sentence, tidied: no "Step 2:", no dot at the end, "Use a Fresh Carcass" -> "Use Fresh Carcass" (it's one
-- certain thing, named as in your bags). tools: { { id, name } }
function H.Tidy(desc, tools)
    local s = trim(desc):gsub("^Step %d+: ?", ""):gsub("^Part %d+: ?", "")
    s = upperFirst(trim((s:gsub("[%.!%s]+$", ""))))
    for _, tool in ipairs(tools or {}) do
        local from = tool.name and s:lower():find(tool.name:lower(), 1, true)
        if from then
            local before = s:sub(1, from - 1):gsub("%f[%a][Aa]n? $", "")
            s = before .. s:sub(from)
        end
    end
    return s
end

-- The item the quest needs first that an instruction gets you, or nil: "Gather Coalesced Mana Crystals ...", or one done at
-- who or what the data says has the item, whatever its words. Done once you carry it.
--   p: one of H.Read's; get(kind, id): the quest data's record
local WITH = { use = true, place = true, put = true, throw = true, apply = true, combine = true, give = true, plant = true }
function H.Gets(p, quest, get)
    local s = H.Tidy(p.desc):lower()
    local verb = s:match("^(%a+)")
    local what = (verb == "obtain" or verb == "gather" or verb == "get" or verb == "collect") and s:match("^%a+ (.*)$") or nil
    local found
    for _, id in ipairs(ns.quests.SourceItems(quest)) do
        local item = get("GetItem", id)
        local name = item and item.name and item.name:lower()
        local at = name and s:find(name, 1, true)
        if at then
            local said = what and what:find(name, 1, true)
            if said and said <= 6 then found = id end
            -- (Using it on one that drops it gets you no other: "Use the Fresh Carcass on a wolf".)
            if not found and not WITH[verb] then
                for _, list in ipairs({ item.npcDrops or {}, item.objectDrops or {}, item.vendors or {} }) do
                    for _, x in pairs(list) do for i = 1, #p.names do if p.ids[i] == x then found = id end end end
                end
            end
        end
    end
    return found
end

-- Something to do, or only a name ("Silithyst") or nothing?
local function isDoing(s, names)
    if not s:find(" ", 1, true) then return false end
    for _, n in ipairs(names) do if s:lower() == n:lower() then return false end end
    return true
end

-- Done at a place, so the place is said ("Place the meat" says nothing of where); the others act on the thing itself.
local AT = { place = true, put = true, plant = true, release = true, summon = true, apply = true, ignite = true, combine = true, use = true, throw = true }
local BARE = { kill = true, slay = true, defeat = true, gather = true, collect = true, obtain = true, get = true, fish = true, talk = true, ask = true, teleport = true, form = true, exorcise = true }
local PLACED = { " at ", " near ", " on ", " onto ", " into ", " in ", " upon ", " over ", " inside ", " before ", " behind ", " from ", " and " }

-- Do they share a word that says which thing ("Open the cage", "Cage Door")?
local function shares(s, name)
    local words = {}
    for w in s:lower():gmatch("[%a']+") do if #w >= 4 then words[(w:gsub("s$", ""))] = true end end
    for w in name:lower():gmatch("[%a']+") do if #w >= 4 and words[(w:gsub("s$", ""))] then return true end end
    return false
end
local function namesTool(s, tools)
    for _, tool in ipairs(tools or {}) do if tool.name and has(s, tool.name) then return true end end
    return false
end

-- An instruction as it leads a row, or nil when it can't (too long, not something to do); second: all of it, tidied;
-- third: it is something to do.
--   p: one of H.Read's; tools: { { id, name } }; person(name) -> is it someone (for who to talk to)
function H.Lead(p, tools, person)
    local full = H.Tidy(p.desc, tools)
    if not isDoing(full, p.names) then return nil, full, false end
    local ICON = ns.questGivers.ICON
    local one = #p.names == 1 and p.names[1] or nil
    local mob = p.kind == "monster"
    -- (A creature of one or two places is somebody: "Polly", not "the Polly".)
    local called = one and ((mob and p.spots <= 2) and one or H.The(one)) or nil
    local s = full
    -- "Use it", "... into it": say what.
    if called then
        s = s:gsub("^(%a+) it$", function(v) return v .. " " .. called end)
        s = s:gsub("^(%a+) it ", function(v) return v .. " " .. called .. " " end)
        -- ("Get shrunk and decurse it": "it" is something the sentence said.)
        if not s:find(" and ", 1, true) then s = s:gsub(" it$", function() return " " .. called end) end
    elseif s:find("^%a+ it$") or s:find("^%a+ it ") then
        return nil, full, true
    end
    full = s
    if #s > H.LEAD_MAX then s = s:match("^(.-)%. ") or s end
    if #s > H.LEAD_MAX then s = s:match("^(.-),? once you have ") or s end
    if #s > H.LEAD_MAX then return nil, full, true end
    local verb = (s:match("^(%a+)") or ""):lower()
    if p.icon == ICON.talk then
        local who
        for _, n in ipairs(p.names) do if #p.names == 1 or (person and person(n)) then who = who or n end end
        if who and not has(s, who) then
            local with = "Talk to " .. who .. ": " .. lowerFirst(s)
            if #with <= H.LEAD_MAX then s = with end
        end
        return s, full, true
    end
    if not one or BARE[verb] or has(s, one) or p.icon == ICON.slay then return s, full, true end
    for _, w in ipairs(PLACED) do if s:find(w, 1, true) then return s, full, true end end
    local with
    if AT[verb] and not (verb == "use" and shares(s, one) and not namesTool(s, tools)) then
        with = s .. ((mob and (verb == "use" or verb == "throw")) and " on " or " at ") .. called
    elseif not shares(s, one) then
        with = s .. " (" .. one .. ")"
    end
    if with and #with <= H.LEAD_MAX then s = with end
    return s, full, true
end

-- The same at the thing itself: "Use Fresh Carcass here".
function H.Here(lead, name)
    for _, w in ipairs({ " at ", " on " }) do
        for _, n in ipairs({ H.The(name), name }) do
            local a, b = lead:find(w .. n, 1, true)
            if a then return lead:sub(1, a - 1) .. " here" .. lead:sub(b + 1) end
        end
    end
    return (lead:gsub(" %(" .. name:gsub("%p", "%%%0") .. "%)$", ""))
end

local function kills(s)
    local l = " " .. s:lower()
    return l:find(" kill ", 1, true) ~= nil or l:find(" slay ", 1, true) ~= nil or l:find(" defeat ", 1, true) ~= nil
end
-- Do the words summon one of these mobs ("Summon Lord Kragaru", "... to summon Razelikh")? By any word of its name.
function H.Summons(s, mobs)
    local what = s:lower():match("^summon (.*)$") or s:lower():match(" to summon (.*)$")
    if not what then return false end
    what = what:match("^(.-) at ") or what
    for _, m in ipairs(mobs or {}) do if shares(what, m) then return true end end
    return false
end

-- How the mob comes to be there, when the data shows it isn't simply out there: "comes" (this brings it), "behind"
-- (you get to it by this: a cage, a chest it guards), or nil (nothing to say).
--   mobs: { { name, spots } }; yards: how far the mob's place is from where it's done (nil: not known)
local OPENS = { open = true, unlock = true, take = true, teleport = true }
function H.Comes(p, lead, mobs, tools, yards)
    if #mobs == 0 or #mobs > 4 then return nil end
    local names, none, few = {}, true, true
    for i, m in ipairs(mobs) do
        names[i] = m.name
        if (m.spots or 0) > 0 then none = false end
        if (m.spots or 0) > H.COMES_SPOTS then few = false end
    end
    -- (Done to the mob itself: it is there.)
    for _, n in ipairs(p.names) do for _, m in ipairs(names) do if n == m then return nil end end end
    local s = lead or H.Tidy(p.desc, tools)
    if H.Summons(s, names) then return "comes" end
    if kills(s) or p.icon == ns.questGivers.ICON.slay then return nil end
    local verb = (s:match("^(%a+)") or ""):lower()
    local how = (OPENS[verb] or s:lower():find("key", 1, true)) and "behind" or "comes"
    if none then return how end
    if few and #mobs == 1 and yards and yards <= H.NEAR_YARDS then return how end
    return nil
end
function H.ComesLine(how, names)
    local who = ns.quests.OrList(names)
    if how == "comes" then return who .. " isn't standing there: it comes when you do this." end
    return "You get to " .. who .. " by doing this first."
end

local function counted(have, need)
    return (need and need > 1) and (" " .. ns.ProgressText(string.format("%d/%d", have or 0, need))) or ""
end
-- The whole row for the instructions still to do.
--   leads: { "Use Fresh Carcass at the Flame of Uzel", ... } still to do; done, all: how many were, how many there are
--   goal: { mobs = { names }, comes, same (done to those mobs), item (what it collects), loot (picked up, no mob drops it),
--           fight (true: to be killed), words (the quest log's), have, need, elite }
function H.Row(leads, done, all, goal)
    local count = counted(goal.have, goal.need)
    local last = leads[#leads]
    local joined = leads[1]
    for i = 2, #leads do joined = joined .. ", then " .. lowerFirst(leads[i]) end
    -- What comes after it, the most said first; the first that fits is the row.
    local ways = {}
    if goal.fight then
        local who = #goal.mobs > 2 and "what comes" or ns.quests.OrList(goal.mobs)
        local whoElite = (goal.elite and #goal.mobs == 1) and (who .. " (elite)") or who
        local forItem = (goal.item and (goal.same or count ~= "") and not has(joined, goal.item)) and (" for " .. goal.item) or ""
        for i, w in ipairs({ whoElite, who, who }) do
            local tail = (i < 3 and forItem or "") .. count
            if has(last, "corpse") and not kills(last) then ways[i] = "Kill " .. w .. ", then " .. lowerFirst(joined) .. tail
            elseif goal.same or kills(last) then ways[i] = joined .. tail
            else ways[i] = joined .. ", then kill " .. ((goal.comes and H.Summons(last, goal.mobs)) and "it" or w) .. tail end
        end
    elseif goal.item then
        ways[1] = joined .. (has(joined, goal.item) and "" or goal.loot and (", then loot " .. goal.item) or (" for " .. goal.item)) .. count
    elseif goal.words and goal.words ~= "" and not has(goal.words, joined) and not has(joined, goal.words) then
        ways[1] = joined .. " (" .. ns.ProgressText(goal.words) .. ")"
    end
    ways[#ways + 1] = joined .. count
    for _, row in ipairs(ways) do if #row <= H.ROW_MAX then return row end end
    if all > 1 then return string.format("%d of %d: %s", done + 1, all, leads[1]) end
    return joined   -- (one, and the rest doesn't fit: what to do is what the row is for)
end

-- Pure: what you need for it and whether you have it.
--   at: "bags", "keyring", "bank", "mail", "both" or nil; from: { names } that drop it; given: the quest hands it to you
function H.NeedLine(name, at, from, given)
    if at == "bags" then return "You have " .. name .. "." end
    if at == "keyring" then return "You have " .. name .. ", on your keyring." end
    if at then return "You have " .. name .. ", but it's " .. ns.questHeld.WORDS[at] .. ": take it out first." end
    if given then return "You need " .. name .. ", which the quest gives you when you take it. It isn't in your bags." end
    if from and #from > 0 then
        local some = {}
        for i = 1, math.min(3, #from) do some[i] = from[i] end
        return "You need " .. name .. " first: from " .. ns.quests.OrList(some) .. (#from > 3 and " and others" or "") .. "."
    end
    return "You need " .. name .. " first, and don't have it yet."
end

-- Not with you: that's said before anything else about the step (StepTip.lua).
ns:Register("stepNote", "howTo", { rank = 30, now = function(goal) return goal.how and not goal.how.done and goal.how.fetch or nil end })

-- Pure: a quest item's own "Use:" words as something to do, or nil. "Place upon the Flame of Uzel." of the Fresh Carcass
-- -> "Place Fresh Carcass upon the Flame of Uzel". Only where they say a place; the rest is a line in the tooltip.
local WHERE = { upon = true, at = true, on = true, onto = true, ["in"] = true, into = true, near = true, over = true, inside = true }
local USES = { place = true, put = true, plant = true, throw = true, pour = true, lay = true, attach = true, use = true, set = true }
function H.FromUse(text, name)
    if type(text) ~= "string" or not name then return nil end
    local s = trim(text):gsub("[%.!]+$", "")
    if #s > 50 or s:find(". ", 1, true) then return nil end
    local verb, second, rest = s:match("^(%a+) (%a+) (.+)$")
    if not verb or not USES[verb:lower()] or not WHERE[second:lower()] then return nil end
    local lead = string.format("%s %s %s %s", upperFirst(verb), name, second, rest)
    return #lead <= H.LEAD_MAX and lead or nil
end

-------------------------------------------------------------------------------
-- What you've done of it. ns.db.quests.howDid[quest][instruction] = when, for this character
-------------------------------------------------------------------------------
H.live = {}   -- [quest] = { title, tools = { ids }, parts = { those still to do }, mobs = { [name] = true } }

local function didOf(id)
    local all = ns.db and ns.db.quests and ns.db.quests.howDid
    return all and all[id] or nil
end
-- Pure: is it done? did: { [instruction] = when }; carried(item) -> you have it, or had it and it's used up; far: you're at the objective,
-- which is nowhere near the place; repeats: it takes doing again for each one that counts
function H.IsDone(p, did, now, carried, far, repeats)
    if p.gets then return carried(p.gets) end
    if repeats and p.icon ~= ns.questGivers.ICON.talk then return false end
    if far then return true end
    local when = did and did[p.at]
    if not when then return false end
    return now - when < (p.comes and H.COMES_SECS or H.DONE_SECS)
end
function H.Did(id, p, why)
    local q = ns.db and ns.db.quests
    if not q then return end
    q.howDid = q.howDid or {}
    q.howDid[id] = q.howDid[id] or {}
    local had = q.howDid[id][p.at]
    q.howDid[id][p.at] = time()
    if had and time() - had < H.COMES_SECS then return end   -- (seen again a moment later: nothing new)
    ns:Log("quests", string.format("quest %d: done, %s (%s)", id, H.Whole(p), why))
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("did: " .. H.Whole(p)) end
end
function H.Forget(id)
    H.live[id] = nil
    local all = ns.db and ns.db.quests and ns.db.quests.howDid
    if all then all[id] = nil end
end

-- You used something: a spell of a quest's item, or the game's own "Opening" at the place.
H.OPENING = { [3365] = true, [6247] = true, [6477] = true, [6478] = true, [21651] = true, [22810] = true }
local function itemSpell(id)
    local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not get then return nil end
    local ok, _, spell = pcall(get, id)
    return ok and tonumber(spell) or nil
end
H.ItemSpell = itemSpell   -- (tests)
function H.OnCast(spell, atPlace)
    if not spell then return end
    for id, l in pairs(H.live) do
        local p = l.parts[1]
        if p then
            for _, tool in ipairs(l.tools) do
                if H.ItemSpell(tool.id) == spell then
                    for _, x in ipairs(l.parts) do if tool.name and has(x.desc, tool.name) then p = x break end end
                    H.Did(id, p, "its item was used")
                    p = nil
                    break
                end
            end
            if p and H.OPENING[spell] and p.points and atPlace(p.points) then H.Did(id, p, "opened there") end
        end
    end
end
-- The mob it brings is there, alive.
function H.OnSeen(name)
    if not name then return end
    for id, l in pairs(H.live) do
        if l.mobs and l.mobs[name] then
            for _, p in ipairs(l.all) do if p.comes == "comes" then H.Did(id, p, name .. " is there") end end
        end
    end
end
function H.OnTalk(name)
    if not name then return end
    for id, l in pairs(H.live) do
        for _, p in ipairs(l.parts) do
            for _, n in ipairs(p.names) do if n == name then H.Did(id, p, "talked to " .. name) break end end
        end
    end
end

-------------------------------------------------------------------------------
-- From the game: where a thing of yours is, its "Use:" words
-------------------------------------------------------------------------------
local function onKeyring(id)
    local bag = ns.infoBar and ns.infoBar.KEYRING
    local C = C_Container
    if not (bag and C and C.GetContainerNumSlots and C.GetContainerItemID) then return false end
    local ok, n = pcall(C.GetContainerNumSlots, bag)
    for slot = 1, ok and tonumber(n) or 0 do
        local okI, item = pcall(C.GetContainerItemID, bag, slot)
        if okI and item == id then return true end
    end
    return false
end
H.OnKeyring = onKeyring
-- -> "bags", "keyring", "bank", "mail", "both" or nil
function H.WhereIs(id)
    if H.OnKeyring(id) then return "keyring" end
    if (ns.api.Count and ns.api.Count(id) or 0) > 0 then return "bags" end
    local bank, mail = ns.questHeld.InBank(id) > 0, ns.questHeld.InMail(id) > 0
    return bank and mail and "both" or bank and "bank" or mail and "mail" or nil
end
local useText, askedAt = {}, {}
function H.UseText(id)
    if useText[id] then return useText[id] end
    local now = GetTime()
    if askedAt[id] and now - askedAt[id] < 60 then return nil end   -- (the game sends an item's words a moment after it's asked)
    askedAt[id] = now
    if not (C_TooltipInfo and C_TooltipInfo.GetItemByID and ns.bagPurpose) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetItemByID, id)
    useText[id] = ok and type(data) == "table" and ns.bagPurpose.UseText(data.lines) or nil
    return useText[id]
end

-------------------------------------------------------------------------------
-- The quest's steps
-------------------------------------------------------------------------------

-- Yards between the nearest of two lists of map spots (nil: not known).
function H.Apart(a, b)
    local N, best = ns.nav, nil
    local function world(list)
        local out = {}
        for _, pt in ipairs(list or {}) do
            local c, x, y = pt.cont, pt.wx, pt.wy
            if not (c and x) then c, x, y = N:ToWorld(pt.map, pt.x, pt.y) end
            if c and x then out[#out + 1] = { c, x, y } end
        end
        return out
    end
    local wb = world(b)
    for _, p in ipairs(world(a)) do
        for _, q in ipairs(wb) do
            if p[1] == q[1] then
                local dx, dy = p[2] - q[2], p[3] - q[3]
                local d = dx * dx + dy * dy
                if not best or d < best then best = d end
            end
        end
    end
    return best and math.sqrt(best) or nil
end

-- All an instruction says: the row's words when they say more (where, who), else the data's.
function H.Whole(p)
    local full = p.full:gsub("^How: ", "")
    return p.lead and #p.lead > #full and p.lead or full
end

-- Which objectives an instruction is for: its own, else every open one but a reputation and what the instruction is done with.
local function isFor(p, i, od, item, tools)
    if p.index > 0 then return p.index == i end
    if od and od.Type == "reputation" then return false end
    -- ("Use Chest of Containment Coffers on ...": getting that chest is an objective of its own, before this.)
    return not (item and #tools == 0 and p.desc:lower():find("^use ") and has(p.desc, item))
end

local function addLines(goal, lines)
    goal.details = goal.details or {}
    local at = 1
    while goal.details[at] and (goal.details[at]:find("^Quest: ") or goal.details[at]:find("^Objective: ") or goal.details[at]:find("^Quest log: ")) do at = at + 1 end
    for i, l in ipairs(lines) do table.insert(goal.details, at + i - 1, l) end
end

-- goals: the route's, this quest's from `from` on; quest: the quest data's; q: your log's.
--   env = { get(kind, id) -> the quest data's record, points(tables) -> map spots, now = time() }
function H.Apply(goals, from, quest, q, env)
    local Q, get = ns.quests, env.get
    local function nameOf(kind, id) local r = id and get(kind, id) return r and r.name or nil end
    local function carried(id) return not ns.needsFirst.ToGet(quest, q, id, nameOf("GetItem", id), get) end
    -- What it's done with: what the quest needs first and what it gives you.
    local tools, given = {}, tonumber(quest.sourceItemId)
    if given == 0 then given = nil end
    local listed = {}
    local function tool(id)
        if id and not listed[id] then listed[id] = true; tools[#tools + 1] = { id = id, name = nameOf("GetItem", id) } end
    end
    for _, id in ipairs(Q.SourceItems(quest)) do tool(id) end
    tool(given)

    local finishers = {}
    local fin = Q.FinisherOf(quest)
    for _, id in ipairs(fin.NPC or {}) do finishers[#finishers + 1] = nameOf("GetNPC", id) end
    local parts, notes = {}, {}
    for _, p in ipairs(H.Read(quest)) do
        local people = {}
        for i, n in ipairs(p.names) do people[n] = nameOf("GetNPC", p.ids[i]) == n end
        local doing
        p.lead, p.full, doing = H.Lead(p, tools, function(name) return people[name] end)
        -- It gets you a thing the quest needs first ("Gather Coalesced Mana Crystals ..."): done once you carry it.
        p.gets = H.Gets(p, quest, get)
        -- It ends with whoever takes the quest: that's the hand-in's step, not a place to go first.
        -- (By name in the sentence, not in a thing's: "Yeh'kinya's Bramble".)
        local ends = false
        for _, n in ipairs(finishers) do
            local _, e = p.desc:lower():find(n:lower(), 1, true)
            if e and p.desc:sub(e + 1, e + 2) ~= "'s" then ends = true end
        end
        if not doing then
            p.full = "Marked for it: " .. Q.OrList(p.names)
            if #p.names > 0 then notes[#notes + 1] = p end
        else
            p.full = "How: " .. p.full
            if ends then notes[#notes + 1] = p else parts[#parts + 1] = p end
        end
    end

    -- No objectives at all: nothing for a step to say it on but the hand-in.
    if #(q.objectives or {}) == 0 then
        for i = from, #goals do
            if goals[i].key == q.id .. ":done" then
                local lines = {}
                for _, p in ipairs(parts) do lines[#lines + 1] = "How: " .. H.Whole(p) .. "." end
                for _, p in ipairs(notes) do lines[#lines + 1] = p.full .. "." end
                addLines(goals[i], lines)
            end
        end
        H.live[q.id] = nil
        return
    end
    if q.complete then H.Forget(q.id) return end

    -- With no instruction: the item's own words.
    if #parts == 0 and #notes == 0 then
        for _, x in ipairs(tools) do
            local text = H.UseText(x.id)
            local lead = H.FromUse(text, x.name)
            if lead and #parts == 0 then
                parts[1] = { at = 0, desc = lead, lead = lead, full = "How: " .. lead, index = 0, names = {}, ids = {}, spawns = {}, spots = 0, own = true }
            elseif text and x.name and #notes == 0 then
                notes[1] = { at = 0, desc = text, full = x.name .. ": " .. trim(text):gsub("%.$", ""), index = 0, names = {}, spawns = {} }
            end
        end
    end
    if #parts == 0 and #notes == 0 then H.live[q.id] = nil return end

    local live = { title = q.title or quest.name, tools = tools, parts = {}, all = {}, mobs = {} }
    local did, inLive = didOf(q.id), {}
    local pos = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    local itemStep = {}   -- [item] = this quest's own step that gets it
    for i = from, #goals do
        local id = tonumber(tostring(goals[i].key):match("^" .. q.id .. ":item:(%d+)$"))
        if id then itemStep[id] = goals[i] end
    end

    for g = from, #goals do
        local goal = goals[g]
        local own = tonumber(tostring(goal.key):match("^" .. q.id .. ":(%d+)$"))
        local itemId = tonumber(tostring(goal.key):match("^" .. q.id .. ":item:(%d+)$"))
        if goal.key == q.id .. ":wp" then
            -- (A reputation has nothing done for it but the kills Goals.lua lists: the one other objective is meant.)
            own = nil
            for _, i in ipairs(goal.forObjectives or {}) do
                local od = (quest.ObjectiveData or {})[i]
                if not (od and od.Type == "reputation") then own = own and -1 or i end
            end
            if not own then H.Plain(goal, parts, q, quest) end
        end
        if itemId then
            for _, p in ipairs(parts) do
                if p.gets == itemId then
                    p.shown = true
                    local spots = #p.spawns > 0 and env.points(p.spawns) or {}
                    if #spots > 0 then goal.points, goal.known = spots, nil end
                    if goal.blockedShort == ns.nav.NO_SPOT and #spots > 0 then goal.blockedBy, goal.blockedShort = nil, nil end
                    if p.lead then goal.text = p.lead end
                    goal.how = { text = H.Whole(p), done = false }
                end
            end
        elseif own and not goal.rep and not goal.mailed and not goal.learnsFor then
            local od, obj = (quest.ObjectiveData or {})[own], q.objectives[own]
            local item = od and od.Type == "item" and nameOf("GetItem", od.Id) or nil
            local mine, extra = {}, {}
            for _, p in ipairs(parts) do
                if (own == -1 and p.index == 0 or own > 0 and isFor(p, own, od, item, tools)) and not (p.gets and itemStep[p.gets]) then mine[#mine + 1] = p end
            end
            for _, p in ipairs(notes) do if own == -1 or isFor(p, own, od, item, tools) then extra[#extra + 1] = p end end
            -- (A crowd to kill says it already: Goals.lua.)
            if #mine == 1 and mine[1].icon == ns.questGivers.ICON.slay and has(tostring(goal.text), mine[1].desc) then mine[1].shown = true; mine = {} end
            for _, p in ipairs(mine) do p.shown = true end
            for _, p in ipairs(extra) do p.shown = true end
            H.Step(goal, mine, extra, { od = od, obj = obj, item = item, tools = tools, given = given, quest = quest, q = q, env = env, did = did, pos = pos,
                live = live, inLive = inLive, nameOf = nameOf, carried = carried, itemStep = itemStep })
        end
    end
    H.live[q.id] = #live.all > 0 and live or nil
    -- An instruction no step had a place for: the hand-in, which waits for all of it, says it.
    local left = {}
    for _, list in ipairs({ parts, notes }) do for _, p in ipairs(list) do if not p.shown then left[#left + 1] = p end end end
    for g = from, #goals do
        if #left > 0 and goals[g].key == q.id .. ":done" then
            local lines = {}
            for i, p in ipairs(left) do lines[i] = p.full .. "." end
            addLines(goals[g], lines)
        end
    end
end

-- Goals.lua words the step of an objective it can't place by the data's instruction. Pure but for `goal`: where that is
-- another objective's (a reputation beside a mob to summon) or too long for a row, the quest log's words come back.
function H.Plain(goal, parts, q, quest)
    for _, p in ipairs(parts) do
        if p.icon == ns.questGivers.ICON.slay then
            p.shown = p.shown or has(tostring(goal.text), p.desc)
        elseif has(tostring(goal.text), p.desc) then
            local obj = q.objectives[(goal.forObjectives or {})[1] or 0]
            goal.text = (q.title or quest.name or "?") .. ": " .. ns.ProgressText(ns.quests.Words(obj and obj.text, "see your quest log"))
        end
    end
end

-- One objective's step.
function H.Step(goal, mine, extra, c)
    local Q, od, obj = ns.quests, c.od, c.obj
    local lines = {}
    if #mine == 0 then
        for _, p in ipairs(extra) do lines[#lines + 1] = p.full .. "." end
        if #lines > 0 then addLines(goal, lines) end
        return
    end
    -- Whom the objective is about.
    local mobs = {}
    if od and od.Type == "item" then
        -- (A step without a place of its own lists what the instruction is done at, not who drops it.)
        for _, m in ipairs(goal.forObjectives and {} or goal.droppers or {}) do mobs[#mobs + 1] = { name = m.name, spots = m.spots } end
        -- (No place for it, so Goals.lua named none: a mob that's only ever summoned. Someone friendly is no mob.)
        local rec = #mobs == 0 and not goal.inWorld and c.env.get("GetItem", od.Id) or nil
        for _, id in ipairs(rec and rec.npcDrops or {}) do
            local npc = #mobs < 5 and c.env.get("GetNPC", id) or nil
            if npc and npc.name and not (type(npc.friendlyToFaction) == "string" and npc.friendlyToFaction ~= "") then mobs[#mobs + 1] = { name = npc.name, spots = Q.SpawnCount(npc.spawns) } end
        end
    elseif od and (od.Type == "monster" or od.Type == "killcredit") then
        for _, id in ipairs(Q.ActedOn(od)) do
            local npc = c.env.get("GetNPC", id)
            if npc and H.Name(npc.name) then mobs[#mobs + 1] = { name = npc.name, spots = Q.SpawnCount(npc.spawns) } end
        end
    end
    local names, same = {}, false
    for i, m in ipairs(mobs) do names[i] = m.name end
    local fight = #mobs > 0 and not goal.inWorld
    if fight and od.Type ~= "item" then
        -- ("Portals Banished 0/3" is no kill, whatever has to be fought for it: its own words are said instead.)
        local words = obj and obj.text or nil
        fight = ns.questGivers.DeedOf(od, words, c.quest, names) == "kill"
            and (not words or has(words, ns.questGivers.SlainWord(QUEST_MONSTERS_KILLED)))
    end
    local have, need = Q.Counts(obj or {})
    local at = goal.points or {}

    -- What's done of it already.
    local states, todo = {}, {}
    for i, p in ipairs(mine) do
        p.points = p.points or (#p.spawns > 0 and c.env.points(p.spawns)) or {}
        p.comes = p.comes or H.Comes(p, p.lead, fight and mobs or {}, c.tools, #p.points > 0 and #at > 0 and #mobs == 1 and H.Apart(p.points, at) or nil)
        local far = false
        -- (At the objective's own place, far across from this one: the portal is taken, the boat rowed. A few spots
        -- only: a mob found all over is met on the way there too.)
        if c.pos and c.pos.wx and #at > 0 and #at <= 3 and #p.points > 0 and need ~= nil and need <= 1 then
            local toMob, toPlace = H.Apart({ c.pos }, at), H.Apart({ c.pos }, p.points)
            far = toMob ~= nil and toPlace ~= nil and toMob <= H.NEAR_YARDS and toPlace >= H.FAR_YARDS
        end
        if far then
            local all = ns.db.quests.howDid   -- (kept, or a few steps away from the mob would undo it)
            all[c.q.id] = all[c.q.id] or {}
            all[c.q.id][p.at] = c.env.now
        end
        states[i] = H.IsDone(p, c.did, c.env.now, c.carried, far, need ~= nil and need > 1)
        for _, n in ipairs(p.names) do for _, m in ipairs(names) do if n == m then same = true end end end
    end
    -- (Something later is done, or the mob it brings is there: so is what came before it.)
    for i = #mine - 1, 1, -1 do if states[i + 1] then states[i] = true end end
    for i, p in ipairs(mine) do if not states[i] then todo[#todo + 1] = p end end

    -- The words, and where.
    local leads, comes, whole = {}, nil, true
    for i, p in ipairs(todo) do leads[i] = p.lead or ""; whole = whole and p.lead ~= nil end
    for _, p in ipairs(mine) do comes = comes or p.comes end
    local first = todo[1]
    if first and not first.lead then H.Plain(goal, mine, c.q, c.quest) end
    if first and first.lead then
        if not whole then leads = { first.lead } end
        local prefix = goal.text:match("^%[Elite%] ") or ""
        goal.text = (fight and "" or prefix) .. (not whole and string.format("%d of %d: %s", #mine - #todo + 1, #mine, first.lead)
            or H.Row(leads, #mine - #todo, #mine, { mobs = names, comes = comes, same = same, item = c.item,
            loot = goal.inWorld or false, fight = fight, words = obj and obj.text, have = have, need = need, elite = goal.elite }))
    end
    if first then
        if #first.points > 0 and not (same and #first.names > 0) then
            goal.points, goal.known = first.points, nil
            if #first.points <= 3 then goal.area = nil end   -- (a thing to walk up to, not a place to search)
            goal.roams = nil
        end
    end
    goal.how = { text = H.Whole(first or mine[#mine]), done = first == nil, comes = comes, own = mine[1].own }

    -- The tooltip: all of it, how the mob comes, and what you need.
    if #mine > 1 then
        for i, p in ipairs(mine) do lines[#lines + 1] = string.format("%d. %s%s", i, H.Whole(p), states[i] and " (done)" or "") end
        if fight and not kills(H.Whole(mine[#mine])) then lines[#lines + 1] = string.format("%d. Kill %s", #mine + 1, Q.OrList(names)) end
    elseif not first then
        lines[1] = "Done: " .. H.Whole(mine[1]) .. "." .. (comes == "comes" and " If it's gone again, do this again: the arrow goes back there in a few minutes." or "")
    else
        local p = mine[1]
        if not p.lead or not has(p.lead, H.Whole(p)) then lines[1] = p.full .. "." end
        if #p.names == 1 and p.icon ~= ns.questGivers.ICON.slay and not has(goal.text .. (lines[1] or ""), p.names[1]) then lines[#lines + 1] = "Where: " .. H.The(p.names[1]) .. "." end
    end
    for _, p in ipairs(extra) do lines[#lines + 1] = p.full .. "." end
    if first and comes and fight then lines[#lines + 1] = H.ComesLine(comes, names) end
    if first then
        local named = {}
        for _, x in ipairs(c.tools) do
            for _, p in ipairs(todo) do if x.name and has(p.desc, x.name) then named[#named + 1] = x break end end
        end
        if #named == 0 and #c.tools <= 2 then named = c.tools end
        for _, x in ipairs(named) do
            if x.name then
                local where = H.WhereIs(x.id)
                local step, rec = c.itemStep[x.id], c.env.get("GetItem", x.id)
                local drops = {}
                for _, id in ipairs(rec and rec.npcDrops or {}) do local n = c.nameOf("GetNPC", id) if n and #drops < 5 then drops[#drops + 1] = n end end
                lines[#lines + 1] = H.NeedLine(x.name, where, step and step.npcs or drops, x.id == c.given)
                if step then step.whyFor = step.whyFor or goal.key end   -- (why it's here: it's for this)
                c.live.need = c.live.need or lines[#lines]
                if where ~= "bags" and where ~= "keyring" then goal.how.fetch = goal.how.fetch or lines[#lines] end
                goal.how.needs = (goal.how.needs and goal.how.needs .. "; " or "") .. x.name .. ": " .. (where or "not yet")
            end
        end
    end
    addLines(goal, lines)
    if first and not c.live.row then c.live.row = goal.text end

    -- What Flow watches for.
    for i, p in ipairs(mine) do
        if not c.inLive[p] then
            c.inLive[p] = true
            c.live.all[#c.live.all + 1] = p
            if not states[i] then c.live.parts[#c.live.parts + 1] = p end
        end
        if p.comes == "comes" then for _, n in ipairs(names) do c.live.mobs[n] = true end end
    end
end

-- What to do now for a quest of your log, in a line for Flow Quest Log, or nil. "Use ..., then kill Frostmaw. You have Fresh Carcass."
function H.Say(id)
    local l = H.live[id]
    if not (l and l.row) then return nil end
    return l.row .. "." .. (l.need and (" " .. l.need) or "")
end
-- For the diagnostics and the export: "shown \"Use ...\" (still to do), Fresh Carcass: bags".
function H.Told(how)
    return string.format("%s [%s%s]%s", tostring(how.text), how.done and "done" or "to do", how.comes and (", the mob " .. how.comes) or "",
        how.needs and (" needs " .. how.needs) or "")
end

-------------------------------------------------------------------------------
-- The thing's own tooltip: what your quest does there
-------------------------------------------------------------------------------
-- The game names on it what it asks for itself, which may be another quest's: the Flame of Uzel is also where Helcular's
-- rod is charged. So Flow says which of your quests uses it, and with what.
-- -> { "For Frostmaw: use Fresh Carcass here", ... }
function H.ThingLines(name)
    local out = {}
    if type(name) ~= "string" or name == "" then return out end
    for _, l in pairs(H.live) do
        for _, p in ipairs(l.parts) do
            -- (The item's own words name the thing, and nothing else does.)
            for _, n in ipairs(p.own and has(p.lead, name) and { name } or p.names) do
                if n == name then
                    local short
                    for _, x in ipairs(l.tools) do
                        if not short and x.name and has(p.desc, x.name) then
                            local where = H.WhereIs(x.id)
                            if where ~= "bags" and where ~= "keyring" then short = where and (" (it's " .. ns.questHeld.WORDS[where] .. ")") or " (you don't have it yet)" end
                        end
                    end
                    out[#out + 1] = "For " .. tostring(l.title) .. ": " .. lowerFirst(H.Here(H.Whole(p), name)) .. (short or "")
                    break
                end
            end
        end
    end
    table.sort(out)
    return out
end
local function onObject(tt, data)
    if tt ~= GameTooltip or not next(H.live) then return end
    local first = type(data) == "table" and type(data.lines) == "table" and data.lines[1]
    local name = first and ns.api.Safe(first.leftText)
    if type(name) ~= "string" then return end
    for _, l in ipairs(H.ThingLines(name)) do tt:AddLine(l, 1, 0.82, 0.25, true) end
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Object then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Object, function(tt, data) pcall(onObject, tt, data) end)
end

-- Every quest in your log with something to do first, as shown now: for the diagnostics. only: one quest
function H.Lines(only)
    local out, shown = {}, {}
    for _, list in ipairs({ ns.nav and ns.nav:Goals() or {}, ns.nav and ns.nav.blockedGoals or {}, ns.nav and ns.nav.hiddenGoals or {} }) do
        for _, g in ipairs(list) do
            local id = tonumber(tostring(g.key):match("^(%d+):"))
            if g.how and id and (not only or only == id) and not shown[g.key] then
                shown[g.key] = true
                out[#out + 1] = string.format("%s \"%s\": %s", tostring(g.key), tostring(g.text), H.Told(g.how))
            end
        end
    end
    table.sort(out)
    return out
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not next(H.live) then return end
    H.OnCast(ns.api.Safe(spellID), function(points)
        local pos = ns.nav and ns.nav:PlayerPos()
        local d = pos and pos.wx and H.Apart({ pos }, points)
        return d ~= nil and d <= 20
    end)
end)
local function seen(unit)
    if not next(H.live) then return end
    local dead = UnitIsDead and ns.api.Safe(UnitIsDead(unit))
    local name = ns.api.Safe(UnitName(unit))
    if type(name) == "string" and dead ~= true then H.OnSeen(name) end
end
ns:On("PLAYER_TARGET_CHANGED", function() pcall(seen, "target") end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() pcall(seen, "mouseover") end)
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) pcall(seen, unit) end)
ns:On("GOSSIP_SHOW", function()
    if not next(H.live) then return end
    local name = ns.api.Safe(UnitName("npc"))
    if type(name) == "string" then H.OnTalk(name) end
end)
ns:On("QUEST_REMOVED", function(id) if type(id) == "number" then H.Forget(id) end end)

ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.howDid = saved.quests.howDid or {}
end)
ns:PerCharacter("quests.howDid")
ns:Register("testAside", "how to", { of = function() return ns.howTo end, empty = { "live" } })
