-------------------------------------------------------------------------------
-- Flow - Quests/DropChance.lua
-- Is an item that starts a quest worth killing a mob for? (26.52.77)
--
-- "I'm up in the Alterac Mountains, and it's got exclamation mark above a bunch of mobs, and that wasn't there
-- before ... I've killed tons of these mobs", and nothing dropped "that gives me the Crystal in the Mountains."
-- The mark was Flow's: those mobs can drop the Pendant of Myzrael, which starts that quest. But 287 kinds of mob
-- in 15 zones can, each hardly ever: a world drop. A "!" over a whole camp says "kill these", and that was wrong.
--
-- One rule for the nameplate's "!" (QuestMarks.lua) and the Flow Tracker's "quest drop" line (Q:DropNear):
--   * your own looting of that mob, once you've looted DC.LOOTED of them;
--   * else the chance in the quest data (QuestieDB.GetItemDroprate, asked while you play, never kept in Flow):
--     DC.WORTH in a hundred or better is worth it. It hardly ever has one for an item that starts a quest
--     (1 of 123 on 27 Dec 2026), so mostly:
--   * else how widely it drops: more than DC.MANY kinds of mob, or DC.SOME kinds over DC.ZONES zones, is a
--     world drop. (On that day the real ones had 17 kinds of mob at most, the world drops 35 and up.) Questie's
--     own "too many sources" list counts as one too.
-- One that isn't worth it gets no "!" and no line: with Ctrl the mob's tooltip says quietly that it can drop it, rarely
-- (without Ctrl nothing, 26.53.2: "this tooltip is too much"). Questie's own line for it: DropLines.lua (26.53.65).
-------------------------------------------------------------------------------

local _, ns = ...
local DC = {}
ns.dropChance = DC

DC.WORTH = 2       -- percent a kill (about 50 kills)
DC.LOOTED = 60     -- looted this many of one kind of mob: your own count decides
DC.MANY = 20       -- more kinds of mob than this: a world drop
DC.SOME, DC.ZONES = 8, 4   -- or this many kinds, over this many zones
DC.ICON = "Interface\\GossipFrame\\AvailableQuestIcon"

-- Pure: is it worth killing this mob for the item?
--   o: { rate = percent or nil, looted, got = your own looting of this mob, kinds, zones = how many kinds of mob
--        drop it and in how many zones, many = Questie says it has too many sources }
-- -> true / false, why ("yours", "chance", "world", "few"), the chance used (percent) or nil
function DC.Judge(o)
    local looted, got = tonumber(o.looted) or 0, tonumber(o.got) or 0
    if looted >= DC.LOOTED then
        local rate = got / looted * 100
        return rate >= DC.WORTH, "yours", rate
    end
    local rate = tonumber(o.rate)
    if rate then return rate >= DC.WORTH, "chance", rate end
    local kinds, zones = o.kinds or 0, o.zones or 0
    if o.many or kinds > DC.MANY or (kinds >= DC.SOME and zones >= DC.ZONES) then return false, "world", nil end
    return true, "few", nil
end

-- Pure: how likely, in words. why, rate: DC.Judge's; o: what it was asked with.
function DC.Words(why, rate, o)
    o = o or {}
    if why == "yours" then
        if (o.got or 0) == 0 then return string.format("you've looted %d of them and none had it", o.looted or 0) end
        return string.format("%d of the %d you looted had it", o.got, o.looted or 0)
    elseif why == "chance" and rate then
        if rate >= 100 then return "every time" end
        return rate > 0 and string.format("about 1 in %d", math.max(1, math.floor(100 / rate + 0.5))) or "hardly ever"
    elseif why == "world" then
        if (o.kinds or 0) <= 1 then return "a rare drop from many mobs" end
        return string.format("a rare drop from %d kinds of mob%s", o.kinds, (o.zones or 0) > 1 and (" in " .. o.zones .. " zones") or "")
    end
    if (o.kinds or 1) <= 1 then return "chance not known; only this mob drops it" end
    return string.format("chance not known; only %d kinds of mob drop it", o.kinds)
end

-- Pure: the tooltip's lines for one item a mob drops. e: { item, quest, worth, words, rate }; full: Ctrl held.
-- -> { { text, quiet } }: one that's worth it is one line, with Ctrl two; a rare one only shows with Ctrl
function DC.TipLines(e, full)
    if e.worth then
        local text = string.format("Yellow !: it drops %s, which starts the quest %s", e.item or "an item", e.quest or "?")
        if not full then return { { text = text .. (e.rate and e.words and (" (" .. e.words .. ")") or "") } } end
        return { { text = text }, { text = "How likely: " .. (e.words or "not known"), quiet = true } }
    end
    if not full then return {} end
    return { { text = string.format("Can drop %s (starts %s), rarely%s", e.item or "an item", e.quest or "?",
        e.words and (": " .. e.words) or ""), quiet = true } }
end
-- Do you have the item already, wherever it lies?
function DC.Have(id)
    if not id then return false end
    local ok, n = pcall(function() return (tonumber(ns.api.Count(id)) or 0) + ns.questHeld.InBank(id) + ns.questHeld.InMail(id) end)
    return ok and n > 0
end

-- What Flow knows of one mob and item, judged. info: Q:DropInfo's; m: one of its `list`. -> worth it, words, why, percent or nil
function DC.Of(info, m)
    local DL = ns.dropLog
    -- (Only for what the log counts: the Pendant is armor to the game, so a drop of it would never show there.)
    local t = DL and ns.db and ns.db.dropLog and info.itemId and DL.Counts(info.itemId) and DL.Tally(ns.db.dropLog, info.itemId, { m.name }) or nil
    local o = { rate = m.rate, looted = t and t.looted, got = t and t.got, kinds = info.kinds, zones = info.zones, many = info.many }
    local worth, why, rate = DC.Judge(o)
    return worth, DC.Words(why, rate, o), why, rate
end

-- The mobs worth killing for it: { m, words } and their spots, kept a minute (a world drop has hundreds of mobs).
function DC.Near(info)
    local now = GetTime()
    if info.near and now - info.near.at < 60 then return info.near end
    local near = { at = now, mobs = {}, spawns = {} }
    for _, m in ipairs(info.list or {}) do
        local worth, words = DC.Of(info, m)
        if worth then
            near.mobs[#near.mobs + 1] = { name = m.name, words = words }
            if m.spawns then near.spawns[#near.spawns + 1] = m.spawns end
        end
    end
    if #near.mobs > 0 then
        for _, s in ipairs(info.objects or {}) do near.spawns[#near.spawns + 1] = s end
    end
    info.near = near
    return near
end

-- The mobs that drop something starting a quest you can take now. drops: Q:Drops(). -> { [lower mob name] =
-- { { item, itemId, quest, questId, worth, words, why, rate } } }, the ones worth it first
function DC.Marks(drops)
    local out = {}
    for _, d in ipairs(drops or {}) do
        local seen = {}
        for _, m in ipairs(d.info.list or {}) do
            local key = m.name:lower()
            local worth, words, why, rate = DC.Of(d.info, m)
            local e = seen[key]
            if not e then
                e = { item = d.info.item, itemId = d.info.itemId, quest = d.quest.name, questId = d.quest.id, worth = worth, words = words, why = why, rate = rate }
                seen[key] = e
                out[key] = out[key] or {}
                table.insert(out[key], worth and 1 or #out[key] + 1, e)
            elseif worth and not e.worth then   -- (two kinds of one name: the better one speaks for it)
                e.worth, e.words, e.why, e.rate = worth, words, why, rate
                for i, x in ipairs(out[key]) do if x == e then table.remove(out[key], i); break end end
                table.insert(out[key], 1, e)
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Since when, and why it counts: "that wasn't there before". The quests come from Q:Missed(), which looks only
-- at zones you picked, quested in or stand in, so a mark can turn up over mobs you've killed for days. The
-- diagnostics couldn't say which it was; now each such quest keeps when it came on the list and what let it in.
-------------------------------------------------------------------------------

-- Pure: keeps `store` in step with the quests on the list. ids: { [quest id] = true }; reason(id) -> words
function DC.Follow(store, ids, now, level, reason)
    for id in pairs(store) do if not ids[id] then store[id] = nil end end
    for id in pairs(ids) do
        if not store[id] then store[id] = { at = now, lv = level, why = reason(id) } end
    end
    return store
end
-- Pure: why a quest's zone counts. zone: its name.
function DC.WhyZone(zone, picked, here)
    if picked then return zone .. " is one of your zones" end
    if here then return "you were in " .. zone end
    return "you've quested in " .. zone
end

function DC.Note(drops)
    local Q = ns.quests
    if not (ns.db and drops) or Q:Missed() == nil or Q:MissedScanning() then return end   -- (not worked out yet: nothing forgotten)
    local ids, by = {}, {}
    for _, d in ipairs(drops) do ids[d.quest.id] = true; by[d.quest.id] = d.quest end
    local picked, here = nil, nil
    ns.db.quests.dropSince = DC.Follow(ns.db.quests.dropSince or {}, ids, time(), UnitLevel("player"), function(id)
        if not picked then picked, here = Q:PickedAreas(), Q:HereArea() end
        local zone = by[id].zoneId
        return DC.WhyZone(zone and Q:ZoneName(zone) or "its zone", zone and picked[zone], zone and zone == here)
    end)
end
ns:PerCharacter("quests.dropSince")

-- For the diagnostics' "quest marks": what starts from a drop, whether its mobs are marked, how likely, since when.
function DC.Lines(drops, since)
    local out = {}
    for _, d in ipairs(drops or {}) do
        local marked, quiet, words, first = 0, 0, nil, nil
        for _, m in ipairs(d.info.list or {}) do
            local worth, w = DC.Of(d.info, m)
            if worth then marked = marked + 1 else quiet = quiet + 1 end
            if worth and marked == 1 or not words then words, first = w, m.name end
        end
        local s = since and since[d.quest.id]
        out[#out + 1] = string.format("  quest drop: %s starts %s [%s]: %d kind(s) of mob marked with a !, %d too rare; %s: %s; %s%s", tostring(d.info.item),
            tostring(d.quest.name), tostring(d.quest.id), marked, quiet, tostring(first), tostring(words),
            s and string.format("counts since %s at level %s: %s", date("%d %b %H:%M", s.at), tostring(s.lv), tostring(s.why)) or "since when isn't known",
            quiet > 0 and ("; " .. ns.dropLines.Word(d.quest.id)) or "")
    end
    return out
end
