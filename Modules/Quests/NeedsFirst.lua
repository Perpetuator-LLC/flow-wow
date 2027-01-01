-------------------------------------------------------------------------------
-- Flow - Quests/NeedsFirst.lua (26.53.56)
-- What a quest needs first: got once, and then never asked for again.
--
-- "I got Cozzle's key and it keeps telling me to go back to Cozzle, it should take me to the footlocker." The blueprints lie
-- in Cozzle's Footlocker, and the key to it is on Cozzle. The quest data lists the key apart from the objectives, and once
-- Questie has drawn the quest that entry also holds everyone who drops it. Flow took it for an instruction with a place, so
-- the step stood at Cozzle with the key in the bags, and so did every other quest with a needed item (about half of them).
-- Those entries are left out now where they're read (ns.quests.Marked), and the needed things are handled here:
--   * how many it needs, by the quest's own words ("collect 5 Intact Elemental Bracers"), else one
--   * whether you have it: in your bags, on the keyring, just used up, or gone into the next of them (a card that opens the
--     next card's machine)
--   * the words: "Get Cozzle's Key from Foreman Cozzle, then open Cozzle's Footlocker", and with the key
--     "Loot Fuel Regulator Blueprints from Cozzle's Footlocker (you have the key)"
--   * the moment you get or lose one: the steps are gathered at once (NF.Look), and where you were held at the mob the
--     hold goes on to what it was for (NF.After, RouteWatch.lua).
-- Goals.lua makes the steps ("<quest>:item:<item>"); this words them.
-------------------------------------------------------------------------------

local _, ns = ...
local NF = {}
ns.needsFirst = NF

NF.USED_SECS = 300   -- used up this long ago: what it was used for is still going on
NF.OPEN_SECS = 5     -- it left your bags this soon after you opened something: used up on it

NF.live = {}    -- [quest] = { [item] = { name, want } }: the quests of your log that need something first
NF.after = {}   -- [the step that gets it] = the step it was for
NF.had = {}     -- [item] = how many you had when last looked
NF.opened = nil   -- when you last opened something (GetTime())

local function db(id, make)
    local q = ns.db and ns.db.quests
    if not q then return nil end
    q.howDid = q.howDid or {}
    if make then q.howDid[id] = q.howDid[id] or {} end
    return q.howDid[id]
end

-------------------------------------------------------------------------------
-- Pure
-------------------------------------------------------------------------------
local NUMBER = { two = 2, three = 3, four = 4, five = 5, six = 6, seven = 7, eight = 8, nine = 9, ten = 10, twelve = 12, fifteen = 15, twenty = 20 }
-- How many of it the quest needs, by its own words: the number right before its name. NF.Number: nil when there's none.
function NF.Want(words, name) return NF.Number(words, name) or 1 end
function NF.Number(words, name)
    if type(words) ~= "string" or type(name) ~= "string" or name == "" then return nil end
    words, name = words:lower(), name:lower()
    local from = 1
    while true do
        local s, e = words:find(name, from, true)
        if not s then return nil end
        local w = words:sub(1, s - 1):match("(%w+) $")
        local n = w and (tonumber(w) or NUMBER[w])
        if n and n >= 1 and n <= 20 then return math.floor(n) end
        from = e + 1
    end
end

-- A key, as far as its name says.
function NF.IsKey(name) return type(name) == "string" and (" " .. name:lower() .. " "):find("%Akey%A") ~= nil end

-- Which of these keys opens this thing: the one that shares a name with it ("Cozzle's Key", "Cozzle's Footlocker"), or
-- the quest's only key where it has only one thing to open. keys: { { id, name } }; things: how many -> one of them, or nil
function NF.KeyTo(holder, keys, things)
    if #keys == 1 and (things or 1) <= 1 then return keys[1] end
    local found
    for _, k in ipairs(keys) do
        for w in k.name:lower():gmatch("[%a']+") do
            if #w >= 4 and holder:lower():find(w, 1, true) then
                if found and found ~= k then return nil end
                found = k
            end
        end
    end
    return found
end

-- How much is left to do of a quest, all its open objectives together.
function NF.Left(objectives)
    local n = 0
    for _, o in ipairs(objectives or {}) do
        if not o.finished then
            local have, need = ns.quests.Counts(o)
            n = n + math.max(1, (need or 1) - (have or 0))
        end
    end
    return n
end

-- "Get Cozzle's Key from Foreman Cozzle, then open Cozzle's Footlocker", the longest that fits a row.
--   o: { name, title, from = { names }, have, want, about (26.53.166: how many isn't known for sure), opens = the thing it opens }
function NF.GetText(o)
    local count = (o.want or 1) > 1 and string.format(o.about and " (%d of about %d)" or " %d/%d", o.have or 0, o.want) or ""
    local who = #o.from > 0 and #o.from <= 2 and (" from " .. ns.quests.OrList(o.from)) or ""
    local get = "Get " .. o.name .. count
    local title = o.title and (o.title .. ": ") or ""
    local ways = {}
    if o.opens then ways[1] = get .. who .. ", then open " .. o.opens end
    ways[#ways + 1] = title .. get .. who
    ways[#ways + 1] = get .. who
    for _, w in ipairs(ways) do if #w <= ns.howTo.ROW_MAX then return w end end
    return title .. get
end

-- "Loot Fuel Regulator Blueprints from Cozzle's Footlocker (you have the key)", or nil when it's too long for a row.
function NF.LootText(item, holder, key, only, have, need)
    local count = (need and need > 1) and string.format(" %d/%d", have or 0, need) or ""
    for _, k in ipairs({ only and "the key" or key, "the key" }) do
        local s = string.format("Loot %s%s from %s (you have %s)", item, count, holder, k)
        if #s <= ns.howTo.ROW_MAX then return s end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Do you have it?
-------------------------------------------------------------------------------
-- How many are with you, the keyring's too.
function NF.Have(id)
    local n = tonumber(ns.api.Count and ns.api.Count(id)) or 0
    if n > 0 then return n end
    return ns.howTo.OnKeyring(id) and 1 or 0
end
-- id: the item's number (26.53.166: a hand-in that calls up the quest's mob says how many it takes, HandFirst.lua)
function NF.WantOf(quest, name, id)
    if type(quest) ~= "table" then return 1 end
    local n = id and ns.handFirst.Want(quest, id)
    if n then return n end
    return NF.Want(ns.questGivers.Text(quest), name)
end
-- It was used up a moment ago, and no more than one thing is left to do with it: nothing to get again.
function NF.UsedUp(questID, itemId, objectives)
    local did = db(questID)
    local at = did and did["used" .. itemId]
    return at ~= nil and time() - at < NF.USED_SECS and NF.Left(objectives) <= 1
end
-- Gone into the next: an instruction got you another of the needed things with this one ("Obtain the Yellow Punch Card. You
-- need the White Punch Card"), or came after it, and that other is with you.
function NF.Passed(quest, itemId, get)
    local rec = get("GetItem", itemId)
    local name = rec and rec.name and rec.name:lower()
    local found = false
    for _, p in ipairs(name and ns.howTo.Read(quest) or {}) do
        local gets = ns.howTo.Gets(p, quest, get)
        if gets == itemId then found = true
        elseif gets then
            found = found or p.desc:lower():find(name, 1, true) ~= nil
            if found and NF.Have(gets) > 0 then return true end
        end
    end
    return false
end
-- (26.53.258) Made of the thing the quest gave you? "Nimboya's Laden Pike" is Nimboya's Pike with a skull on it. The quest data
-- lists it with what the quest needs first, and nothing and nobody that has it: Flow sent you to look for it where the skulls
-- are. So: nothing is known to have it, and what the quest gives is the same kind of thing by its name's last word.
-- item: its record; given: the number of what the quest gives -> that thing's name, or nil
function NF.MadeFrom(item, given, get)
    given = tonumber(given) or 0
    if type(item) ~= "table" or type(item.name) ~= "string" or given == 0 or item.Id == given then return nil end
    for _, k in ipairs({ "npcDrops", "objectDrops", "itemDrops", "vendors", "questRewards" }) do
        if type(item[k]) == "table" and next(item[k]) ~= nil then return nil end
    end
    local from = get("GetItem", given)
    local name = from and from.name
    local last = type(name) == "string" and name:lower():match("(%a%a%a+)$")
    return last and name ~= item.name and item.name:lower():match("(%a+)$") == last and name or nil
end
-- Is such a thing with you already? Then what went into it isn't needed again.
function NF.MadeIt(quest, itemId, get)
    for _, id in ipairs(ns.quests.SourceItems(quest)) do
        if id ~= itemId and NF.Have(id) > 0 and NF.MadeFrom(get("GetItem", id), quest.sourceItemId, get) then return true end
    end
    return false
end
-- The quest's own steps say how to come by it. goals[from..]; mine: what this quest's keys begin with; made: { { name, from } }
function NF.SayMade(goals, from, mine, made)
    for i = #made > 0 and from or #goals + 1, #goals do
        local g = goals[i]
        if type(g.key) == "string" and g.key:sub(1, #mine) == mine and g.key:sub(#mine + 1):find("^%d+$") and type(g.details) == "table" then
            for _, m in ipairs(made) do
                g.details[#g.details + 1] = string.format("%s has no place of its own: it seems to be made of %s, which the quest gave you. Try using that from your bags.", m.name, m.from)
            end
        end
    end
end
-- Still to get? get(kind, id): the quest data's record.
function NF.ToGet(quest, q, itemId, name, get)
    if NF.Have(itemId) >= NF.WantOf(quest, name, itemId) then return false end
    if select(3, ns.handFirst.Want(quest, itemId)) then return true end   -- (26.53.169: handed in and for nothing: all of them again)
    if NF.MadeIt(quest, itemId, get) then return false end
    return not NF.UsedUp(q.id, itemId, q.objectives) and not NF.Passed(quest, itemId, get)
end

-- (26.53.168) What a quest of your log needs first and is still to be found on mobs: the one list for the sign on their
-- nameplates (QuestMarks.lua) and the line in their tooltip (DropTip.lua). "It's not telling me to go get the gorilla fangs
-- from the gorillas." As the steps have it: as many as it takes, your bank's and mail's counted, not one used up.
-- objectives: the quest log's, { { text, finished } }; get(kind, id): the quest data's record
-- -> { { id, name, have, want (nil: nobody has said), sure, from = { the mobs' names } } }
function NF.ToFind(raw, objectives, get)
    local out, Q = {}, ns.quests
    if type(raw) ~= "table" or Q.Unfinished(objectives) == 0 then return out end
    for _, id in ipairs(Q.SourceItems(raw)) do
        local item = get("GetItem", id)
        if item and item.name and type(item.npcDrops) == "table" and not Q.TooManySources(id) then
            local want, sure, link = ns.handFirst.Want(raw, id)
            if not link then want, sure = NF.WantOf(raw, item.name), true end
            local have, away = NF.Have(id), ns.questHeld.InBank(id) + ns.questHeld.InMail(id)
            if have + away < (want or 1) and NF.ToGet(raw, { id = raw.Id, objectives = objectives }, id, item.name, get)
                and not Q.ForDoneObjective(ns.howTo.ItemSpell(id), objectives) then
                local e = { id = id, name = item.name, have = have, want = want, sure = sure, from = {} }
                for _, n in ipairs(item.npcDrops) do
                    local npc = get("GetNPC", n)
                    if npc and npc.name then e.from[#e.from + 1] = npc.name end
                end
                out[#out + 1] = e
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- The words of a quest's steps (Goals.lua, once they're made and HowTo.lua has had its say)
-------------------------------------------------------------------------------
local function unique(list)
    local out, seen = {}, {}
    for _, n in ipairs(list or {}) do
        local name = ns.howTo.Name(n)
        if name and not seen[name] then seen[name] = true; out[#out + 1] = name end
    end
    return out
end

-- goals[from..]: this quest's steps; get(kind, id): the quest data's record
function NF.Apply(goals, from, quest, q, get)
    local H = ns.howTo
    local needs, keys = {}, {}
    NF.live[q.id] = nil
    if q.complete then return end
    for _, id in ipairs(ns.quests.SourceItems(quest)) do
        local rec = get("GetItem", id)
        if rec and rec.name then
            local n = { id = id, name = rec.name, want = NF.WantOf(quest, rec.name, id), have = NF.Have(id), rec = rec }
            local about, sure
            about, sure, n.link = ns.handFirst.Want(quest, id)   -- (for a hand-in first: HandFirst.lua says it)
            n.about = about ~= nil and not sure
            needs[#needs + 1] = n
            if NF.IsKey(rec.name) then keys[#keys + 1] = n end
        end
    end
    if #needs == 0 then return end
    local live = {}
    for _, n in ipairs(needs) do
        live[n.id] = { name = n.name, want = n.want }
        NF.had[n.id] = n.have
    end
    NF.live[q.id] = live

    local steps, getting = {}, {}   -- { goal, index }: the objectives' own; [item] = the step that gets it
    for i = from, #goals do
        local rest = tostring(goals[i].key):match("^" .. q.id .. ":(.+)$")
        if rest and rest:match("^%d+$") then steps[#steps + 1] = { goal = goals[i], i = tonumber(rest) }
        elseif rest and rest:match("^item:%d+$") then getting[tonumber(rest:match("%d+"))] = goals[i] end
    end

    -- What lies in a thing you open with a key.
    local opens, locked, things = {}, {}, 0   -- [key's item] = the thing; [step] = what it's in
    for _, s in ipairs(steps) do
        local od = (quest.ObjectiveData or {})[s.i]
        local holders = unique(s.goal.holders)
        s.item = od and od.Type == "item" and get("GetItem", od.Id) or nil
        if #holders == 1 and #(s.goal.droppers or {}) == 0 and s.item and s.item.name and holders[1] ~= s.item.name then
            locked[s] = holders[1]
            things = things + 1
        end
    end
    for _, s in ipairs(steps) do
        local goal, item = s.goal, s.item
        local holders = { locked[s] }
        local key = locked[s] and #keys > 0 and NF.KeyTo(locked[s], keys, things) or nil
        if key then
            opens[key.id] = holders[1]
            if key.have > 0 and not goal.how then
                local have, need = ns.quests.Counts(q.objectives[s.i])
                goal.text = NF.LootText(item.name, holders[1], key.name, #keys == 1, have, need) or goal.text
            end
        end
        -- You have all of it and the data has no place for the rest: it's done with what's in your bags, or by your quest
        -- log's words. It used to send you back to whoever had the first of it.
        if goal.blockedShort == ns.nav.NO_SPOT and #(goal.points or {}) == 0 then
            local all, names = true, {}
            for i, n in ipairs(needs) do all = all and n.have >= n.want; names[i] = n.name end
            local inside, holder
            if item then inside, holder = ns.quests.HeldIn(item, NF.Have, function(id) local it = get("GetItem", id) return it and it.name end) end
            if inside then
                goal.text = (goal.title and (goal.title .. ": ") or "") .. "Open " .. inside .. " for " .. item.name
                goal.blockedBy, goal.blockedShort = item.name .. " is in " .. inside .. ", in your bags: open it there.", "in your bags"
                goal.useItem, goal.inBags = holder, true   -- (26.53.109: the (o) on it, UseNow.lua)
            elseif all then
                goal.blockedBy = "You have what it needs first" .. (#names <= 3 and (" (" .. ns.quests.AndList(names) .. ")") or "")
                    .. ", and the quest data has no place for the rest: your quest log says how. Try using it from your bags."
                goal.blockedShort = "you have what it needs"
            end
        end
        -- (HowTo.lua says it where the data has an instruction.)
        if not goal.how and #needs <= 3 then
            goal.details = goal.details or {}
            for _, n in ipairs(needs) do
                local where = not n.link and H.WhereIs(n.id)
                if where or not n.link and getting[n.id] then goal.details[#goal.details + 1] = H.NeedLine(n.name, where, getting[n.id] and getting[n.id].npcs) end
            end
        end
    end

    for _, n in ipairs(needs) do
        local goal = getting[n.id]
        if goal then
            local where = H.WhereIs(n.id)
            if n.have == 0 and (where == "mail" or where == "both") then
                -- (The step to a mailbox is BuySteps.lua's, as for a thing an objective asks for.)
                goal.points, goal.known, goal.npcs, goal.area, goal.mailed = {}, nil, nil, nil, true
                goal.text = (goal.title and (goal.title .. ": ") or "") .. "take " .. n.name .. " out of your mail"
                goal.blockedBy, goal.blockedShort = H.NeedLine(n.name, where), ns.questHeld.WORDS[where]
                goal.details = { "Quest: " .. tostring(goal.title or "?"), goal.blockedBy }
            elseif not goal.how and not goal.allOver and #(goal.points or {}) > 0 then
                local names = unique(goal.npcs)
                if #names == 0 then
                    for _, id in ipairs(n.rec.objectDrops or {}) do local o = get("GetObject", id) names[#names + 1] = o and o.name end
                    names = unique(names)
                    if #names > 0 and names[1]:find(n.name, 1, true) == 1 then names = {} end   -- (it lies there itself)
                end
                goal.text = NF.GetText({ name = n.name, title = goal.title, from = names, have = n.have, want = n.want, about = n.about, opens = opens[n.id] })
            end
            local first
            for _, s in ipairs(steps) do first = first or s.goal end
            for i = from, #goals do if not first and goals[i].key == q.id .. ":wp" then first = goals[i] end end
            NF.after[goal.key] = first and first.key or nil
        end
    end
end

-------------------------------------------------------------------------------
-- The moment it changes
-------------------------------------------------------------------------------
-- You stood at the one who has it, and have it now: what it was for goes on being the first step (RouteWatch.lua).
-- (26.53.166) And at whoever calls up the mob, when you've handed in: the mob.
-- key: the step first until now; present: the route's keys -> { key, text, cont, wx, wy }, or nil
function NF.After(key, present, p)
    local id = type(key) == "string" and tonumber(key:match(":item:(%d+)$"))
    local hand = type(key) == "string" and key:find("^%d+:hand:%d+$") ~= nil
    local nextKey = (id or hand) and NF.after[key]
    if not nextKey or present[key] or not present[nextKey] or id and NF.Have(id) == 0 or not (p and p.wx) then return nil end
    for _, g in ipairs(ns.nav:Goals() or {}) do
        if g.key == nextKey then
            local best, bestD
            for _, pt in ipairs(g.points or {}) do
                if pt.wx and pt.cont == p.cont then
                    local d = ns.api.Dist(p.wx, p.wy, pt.wx, pt.wy)
                    if not bestD or d < bestD then best, bestD = pt, d end
                end
            end
            return best and { key = nextKey, text = g.text, cont = best.cont, wx = best.wx, wy = best.wy } or nil
        end
    end
    return nil
end

-- Your bags changed: did a needed thing come or go? Then the steps are gathered at once, in a fight too.
function NF.Look()
    local news
    for quest, items in pairs(NF.live) do
        for id, n in pairs(items) do
            local have, had = NF.Have(id), NF.had[id]
            if had and have ~= had and (math.min(have, n.want) ~= math.min(had, n.want)) then
                news = string.format("%s: %d, was %d", n.name, have, had)
                if have == 0 and NF.opened and GetTime() - NF.opened <= NF.OPEN_SECS then db(quest, true)["used" .. id] = time() end
            end
        end
    end
    for _, items in pairs(NF.live) do for id in pairs(items) do NF.had[id] = NF.Have(id) end end
    if news then
        ns:Log("quests", "needed first, " .. news)
        ns.nav.GotIt("needed first, " .. news)
    end
    return news
end
-- You used something: the needed thing itself, or you opened something with it.
function NF.OnCast(spell)
    if not spell then return end
    if ns.howTo.OPENING[spell] then NF.opened = GetTime() end
    for quest, items in pairs(NF.live) do
        for id in pairs(items) do
            if ns.howTo.ItemSpell(id) == spell then db(quest, true)["used" .. id] = time() end
        end
    end
end
ns:On("BAG_UPDATE_DELAYED", function() if next(NF.live) then NF.Look() end end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit == "player" and next(NF.live) then NF.OnCast(ns.api.Safe(spellID)) end
end)
ns:On("QUEST_REMOVED", function(id) if type(id) == "number" then NF.live[id] = nil end end)
ns:Register("testAside", "needed first", { of = function() return ns.needsFirst end, empty = { "live", "after", "had" }, none = { "opened" } })
