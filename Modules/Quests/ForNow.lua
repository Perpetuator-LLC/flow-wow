-------------------------------------------------------------------------------
-- Flow - Quests/ForNow.lua
-- Dropping a quest for now, and taking it again when it's time.
--
-- "I want a clean quest log ... sometimes there's quests that span 10 levels, and I'm just not at the highest level to do
-- the final quest ... maybe we drop those quests until it is time for us to come back. As soon as we fly into the new area
-- again, we can just accept the quest again ... humans would keep these quests as a reminder. But with you doing the
-- planning, we don't need that."
--
-- A quest that isn't finished and can't be done now may be dropped for now (FN.Why): too high, one for a group, for a
-- dungeon you haven't ticked, or in zones you haven't ticked. Flow remembers it, for this character: who gives it, what it
-- waits for, your level then. While it waits it isn't a step, isn't called new and isn't taken for you (Q:Missed, the quest
-- window). When nothing is in its way any more (FN.Waits: your level, its dungeon's tick, its zone's tick) it's a step to
-- pick up again, whichever zone its giver is in.
--
-- Not offered, with the reason on its row (FN.Bar): your class's, one you chose, one for the next run, one begun by an item
-- or an object, an event's, a timed or repeatable one, one Flow isn't sure you could take again.
--
-- Flow never drops one by itself. FN.Offer says once, when a zone is done for now or you leave one, how many could wait; the
-- window (ForNowWindow.lua) lists them with a tick each, and what's lost. No there is kept: those aren't offered again.
--
-- Deciding is apart from the game: FN.Why, FN.Bar, FN.Lost, FN.Waits and the words take values and give an answer.
-------------------------------------------------------------------------------

local _, ns = ...
local FN = {}
ns.forNow = FN

FN.LOG_MAX = 80      -- lines of history kept
FN.EVERY = 60        -- seconds between two counts of what could be dropped
FN.VERIFY = 1.5      -- seconds after a drop: has it left the log?
FN.BIG_N, FN.BIG_Z = 3, 2   -- quests, or headings, the log changed by since the last line about its size

local NONE = {}
local function many(n, one, more) return string.format("%d %s", n, n == 1 and one or more) end
-- Your level. (Asked nowhere else here: a self-test stands its own in.)
function FN.Level() return UnitLevel("player") or 0 end

-------------------------------------------------------------------------------
-- Pure: may it be dropped for now?
-------------------------------------------------------------------------------
-- Pure: the zones a quest is done in when you've ticked none of them, by number; nil: one is ticked, or none is known.
-- zones: GR.Zones' ({ [zone] = { name, hand } }); on(zone) -> is it ticked (a city always is)
function FN.ZonesOff(zones, on)
    local out = {}
    for z, e in pairs(zones or NONE) do
        if type(z) == "number" and not e.hand then
            if on(z) then return nil end
            out[#out + 1] = z
        end
    end
    table.sort(out)
    return #out > 0 and out or nil
end

-- Pure: why a quest in your log can't be done now. r: Flow Quest Log's row; o: { level = yours, unpicked = its dungeon isn't
-- ticked, zonesOff = FN.ZonesOff's }
-- -> { why = "level" | "group" | "dungeon" | "zone", till = a level, dungeon }, or nil: it's finished, on your route, or to do here
function FN.Why(r, o)
    if r.complete or r.parked or r.had or r.deliver or r.onRoute or r.battleground then return nil end
    if r.dungeon then return o.unpicked and { why = "dungeon", dungeon = r.dungeon } or nil end
    if r.heldAt and r.tough and r.heldAt > (o.level or 0) then
        return { why = (r.heldWhy == "elite" or r.heldWhy == "elites" or r.heldWhy == "died") and "group" or "level", till = r.heldAt }
    end
    if o.zonesOff and not (r.place and r.place.unknown) then return { why = "zone" } end
    return nil
end

-- Pure: why one that can't be done now is kept all the same, in words, or nil. b: { class, chosen, nextRun (its name), known
-- (Flow has its giver), item, object, event, timed, repeatable, cant (words: what the quest data says is in the way) }
function FN.Bar(b)
    if b.class then return "your class's quest" end
    if b.chosen then return "you chose it" end
    if b.nextRun then return "for your next run, " .. tostring(b.nextRun) end
    if b.event then return "an event's: it may not come back" end
    if b.timed then return "it runs on a timer" end
    if b.item then return "an item starts it, and that would be gone" end
    if b.object then return "an object starts it: Flow couldn't take you back" end
    if b.repeatable then return "a repeatable one: Flow doesn't plan those" end
    if not b.known then return "Flow doesn't know who gives it" end
    if b.cant then return "you may not get it again: " .. tostring(b.cant) end
    return nil
end

-- Pure: what dropping it loses. objectives: { { done, need, finished } }; things: { { id, n } } of it you hold; own: { [item] =
-- true } its objectives' things and the one its giver hands you (counted already, or given again)
-- -> words ("7/10, and 2 quest items"), or nil: nothing
function FN.Lost(objectives, things, own)
    local parts, n = {}, 0
    for _, ob in ipairs(objectives or NONE) do
        local done, need = tonumber(ob.done) or 0, tonumber(ob.need) or 0
        if need > 1 and done > 0 then parts[#parts + 1] = done .. "/" .. need
        elseif ob.finished or (need == 1 and done > 0) then parts[#parts + 1] = "1/1" end
    end
    for _, t in ipairs(things or NONE) do if not (own and own[t.id]) then n = n + (t.n or 1) end end
    local words = table.concat(parts, ", ")
    if n == 0 then return words ~= "" and words or nil end
    return (words ~= "" and words .. ", and " or "") .. many(n, "quest item", "quest items")
end

-- Pure: why it can wait, in words, for its row in the window.
function FN.WhyWords(w, zone)
    if w.why == "group" then return string.format("elite: until level %d, or a group", w.till) end
    if w.why == "level" then return string.format("too high: until level %d", w.till) end
    if w.why == "dungeon" then return string.format("for %s, which you haven't ticked", tostring(w.dungeon)) end
    return string.format("in %s, which you haven't ticked", tostring(zone or "a zone"))
end

-------------------------------------------------------------------------------
-- Pure: when does it come back?
-------------------------------------------------------------------------------
-- Pure: what a dropped quest still waits for. e: its record { till, dungeon, zones, zoneName, ql, now }; o: { level, floor
-- (quests under it are low for you; nil: those are on your route), unpicked() -> its dungeon isn't ticked, on(zone) }
-- -> nil: nothing, it's time; else "level" | "dungeon" | "zone" | "low", and the words
function FN.Waits(e, o)
    if e.now then return nil end
    if e.till and (o.level or 0) < e.till then return "level", "back at level " .. e.till end
    if e.dungeon then
        if o.unpicked() then return "dungeon", "back when you tick " .. tostring(e.dungeon) end
    elseif e.zones and #e.zones > 0 then
        local on = false
        for _, z in ipairs(e.zones) do on = on or o.on(z) end
        if not on then return "zone", "back when you tick " .. tostring(e.zoneName or "its zone") end
    end
    if e.ql and o.floor and e.ql < o.floor then return "low", "low level for you now" end
    return nil
end

-- Pure: the line that offers it. o: { zone = the one that's done (nil: none), handed = quests handed in there, n = how many could
-- wait, link }
function FN.OfferWords(o)
    local first = o.zone and string.format("%s is done for now%s. ", o.zone,
        (o.handed or 0) > 0 and (": " .. many(o.handed, "quest", "quests") .. " handed in") or "") or ""
    return string.format("%s%s in your log can wait: %s", first, many(o.n, "quest", "quests"), o.link)
end

-- Pure: the quests handed in since `at`. events: the journal's
function FN.HandedSince(events, at)
    local n = 0
    for i = #(events or NONE), 1, -1 do
        local e = events[i]
        if (e.t or 0) < at then break end
        if e.e == "d" then n = n + 1 end
    end
    return n
end

-- Pure: has the log changed enough for a line? was: { n, z } (nil: no line yet)
function FN.Changed(was, n, z)
    if n == 0 then return false end   -- (not read yet, after a load)
    return was == nil or math.abs(n - was.n) >= FN.BIG_N or math.abs(z - was.z) >= FN.BIG_Z
end

-------------------------------------------------------------------------------
-- What's kept: this character's
-------------------------------------------------------------------------------
-- quests.forNow = { list = { [quest] = { id, title, ql, why, till, dungeon, zones, zoneName, giver, giverZone, at (your level),
--   when, lost, items, now (you asked for it back), back (when it became a step again) } }, no = { [quest] = time() },
--   said = the zone it was last offered for, size = { n, z }, log = { lines } }
ns:PerCharacter("quests.forNow")
ns:OnLoad(function(saved)
    saved.quests = saved.quests or {}
    saved.quests.forNow = saved.quests.forNow or {}
end)
local function store()
    local q = ns.db.quests
    q.forNow = q.forNow or {}
    local s = q.forNow
    s.list, s.no, s.log = s.list or {}, s.no or {}, s.log or {}
    return s
end
FN.Store = store
ns:Register("testAside", "for now saved", { of = function() return ns.db and ns.db.quests end, empty = { "forNow" } })
ns:Register("testAside", "for now", { of = function() return FN end, none = { "was", "stood", "pending", "count" }, keep = { "stale" } })

-- A line of the history: what was dropped, came back, was taken again.
local function history(text)
    local log = store().log
    log[#log + 1] = string.format("%s level %s: %s", date("%m-%d %H:%M"), tostring(FN.Level()), text)
    while #log > FN.LOG_MAX do table.remove(log, 1) end
    ns:Log("quests", "for now: " .. text)
end
local function label(e) return string.format("%s [%s]", tostring(e.title), tostring(e.id)) end

-------------------------------------------------------------------------------
-- The one answer: does a dropped quest still wait?
-------------------------------------------------------------------------------
local function asks(id)
    local N = ns.nav
    local level = FN.Level()
    return { level = level, floor = not N:Includes("lowQuests") and level - (N.LOW_QUEST_BELOW or 4) or nil, on = N.ZoneOn,
        unpicked = function() return ns.autoDungeons.Unpicked(id) ~= nil end }
end
-- -> nil (you never dropped it for now, or it's time), or what it waits for and the words
function FN.Waiting(id)
    local e = id and ns.db and ns.db.quests and store().list[id]
    if not e then return nil end
    return FN.Waits(e, asks(id))
end
-- Is it time to take a dropped one again?
function FN.Due(id)
    local e = id and ns.db and ns.db.quests and store().list[id]
    return e ~= nil and FN.Waits(e, asks(id)) == nil
end
-- "you dropped it for now: back at level 44", or nil.
function FN.WaitWords(id)
    local code, words = FN.Waiting(id)
    return code and ("you dropped it for now: " .. words) or nil
end
-- Is this step the pick-up of one it's time for? (No cut by zone takes it off: you have begun it once.)
function FN.Back(goal)
    local id = type(goal.key) == "string" and tonumber(goal.key:match("^pickup:(%d+)$"))
    return id ~= nil and FN.Due(id)
end
-- The steps, with those a cut by zone took out put back. before: the steps there were
function FN.Keep(now, before)
    if not next(store().list) then return now end
    local keys
    for _, g in ipairs(before) do if FN.Back(g) then keys = keys or {}; keys[g.key] = true end end
    return ns.picks.Keep(now, before, keys)
end
-- FinishZone.lua's: it's time for it, and it's done in the zone being finished (its giver may stand in another).
function FN.For(goal, zone)
    local zones = FN.Back(goal) and ns.nav.CityQuestLeadsTo(goal)
    return type(zones) == "table" and zones[zone] == true
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
-- Does the game count time for it?
function FN.Timed(id)
    local f = C_QuestLog and C_QuestLog.GetTimeAllowed
    if not f then return false end
    local ok, total = pcall(f, id)
    total = ok and ns.api.Safe(total)
    return type(total) == "number" and total > 0
end
-- Its objectives: { { done, need, finished } }.
function FN.Objectives(id)
    local out = {}
    if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return out end
    local ok, objs = pcall(C_QuestLog.GetQuestObjectives, id)
    for _, o in ipairs(ok and type(objs) == "table" and objs or NONE) do
        out[#out + 1] = { done = ns.api.Safe(o.numFulfilled), need = ns.api.Safe(o.numRequired), finished = ns.api.Safe(o.finished) == true }
    end
    return out
end
-- Who gives it: { name, zone }, or nil; then the quest data's entry, when it has one.
function FN.Giver(id)
    local Q, N = ns.quests, ns.nav
    local src = Q:Source()
    local ok, q = pcall(function() return src and src.get(id) end)
    q = ok and type(q) == "table" and q or nil
    if q then
        local s = q.starter
        return s and s.spawns and { name = s.name, zone = s.zoneId and Q:ZoneName(s.zoneId) or nil } or nil, q
    end
    -- (One of WoW: Forever's own: as its NPC offered it, NewQuests.lua.)
    local e = ns.newQuests.Offer(id)
    return e and e.m and e.x and { name = e.npc, zone = N.ZoneNameOf(N.ZoneOf(e.m)) } or nil, nil
end
-- What FN.Bar asks of a quest in your log.
function FN.Facts(r)
    local id, Q = r.id, ns.quests
    local giver, q = FN.Giver(id)
    local raw = q and q.raw or nil
    local b = { known = giver ~= nil, nextRun = r.nextRun, timed = FN.Timed(id),
        class = raw ~= nil and ns.nav.QuestKind(raw) == "class",
        chosen = (ns.flowPlan.Wants(id) or ns.picks.At("pickup:" .. id) ~= nil or ns.picks.At(id .. ":done") ~= nil) and true or false,
        event = r.eventOver ~= nil or r.gone ~= nil or (ns.events.State(id, raw)) == true }
    if q then
        local starts = type(raw.Starts) == "table" and raw.Starts or NONE
        b.item = not q.starter and type(starts.Item) == "table" and starts.Item[1] ~= nil
        b.object = not q.starter and q.objectStarter ~= nil
        b.repeatable = ns.repeatables.Is(raw) and true or false
        local code, arg = Q:WhyNot(raw, 0, true)
        b.cant = code and Q.WhyText(code, arg, FN.Level(), function(n) local p = Q:QuestieGet("GetQuest", n) return p and p.name end) or nil
    end
    return b, giver, raw
end

-- The quests in your log that can't be done now. rows: QR.Rows' (nil: asked for); rest: see QR.Facts
-- -> { { id, title, level, ok, tick (starts ticked), w = FN.Why's, words, no = why it's kept, lost, giver, giverZone, zones, zoneName,
--      items } }: those that may be dropped first
function FN.Now(rows, rest)
    local N, out = ns.nav, {}
    rows = rows or ns.questReview.Rows(rest)
    local level, by = FN.Level(), nil
    local function yours(zone) return N.ZoneOn(zone) or N.ZoneTicked(zone) end   -- (26.53.216: one Auto comes to later is yours too)
    for _, r in ipairs(rows) do
        local un = r.dungeon and ns.autoDungeons.Unpicked(r.id) or nil
        local off = FN.ZonesOff(r.zones, yours)
        local w = FN.Why(r, { level = level, unpicked = un ~= nil and not un.reading, zonesOff = off })
        if w then
            by = by or ns.tidy.ByQuest(ns.tidy.HeldNow())
            local b, giver, raw = FN.Facts(r)
            local things, own, items = {}, {}, {}
            for _, t in ipairs(by[r.id] or NONE) do
                things[#things + 1] = { id = t.id, n = (t.bags or 0) + (t.bank or 0) }
                items[#items + 1] = t.id
            end
            if raw then
                if type(raw.sourceItemId) == "number" then own[raw.sourceItemId] = true end
                for _, od in ipairs(type(raw.ObjectiveData) == "table" and raw.ObjectiveData or NONE) do
                    if od.Type == "item" and od.Id then own[od.Id] = true end
                end
            end
            local zones = {}
            for z, e in pairs(r.zones or NONE) do if type(z) == "number" and not e.hand then zones[#zones + 1] = z end end
            table.sort(zones)
            local no = FN.Bar(b)
            local lost = FN.Lost(FN.Objectives(r.id), things, own)
            out[#out + 1] = { id = r.id, title = r.title, level = r.level, ok = no == nil, no = no, tick = no == nil and lost == nil,
                w = w, words = FN.WhyWords(w, r.zoneName), lost = lost, giver = giver and giver.name, giverZone = giver and giver.zone,
                zones = not r.dungeon and zones or nil, zoneName = r.zoneName, items = items }
        end
        if rest then rest() end
    end
    table.sort(out, function(a, b)
        if a.ok ~= b.ok then return a.ok end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return tostring(a.title) < tostring(b.title)
    end)
    return out
end
-- Flow Quest Log's rows, just read: what can wait, for its button and its rows' menus. -> how many
FN.may = {}
function FN.Fresh(rows)
    local ok, list = pcall(FN.Now, rows)
    if not ok then ns:Log("quests", "drop for now: " .. tostring(list)); list = {} end
    FN.may = {}
    for _, c in ipairs(list) do if c.ok then FN.may[c.id] = true end end
    return FN.Count(list)
end
function FN.May(id) return FN.may[id] == true end

-- Pure: how many of them may be dropped; no: { [quest] = true } said No to, not counted
function FN.Count(list, no)
    local n = 0
    for _, c in ipairs(list) do if c.ok and not (no and no[c.id]) then n = n + 1 end end
    return n
end

-------------------------------------------------------------------------------
-- Dropping, and back
-------------------------------------------------------------------------------
-- Drops these for now (FN.Now's entries). Your click only. -> how many the game took
function FN.Drop(list)
    local QR, s, n = ns.questReview, store(), 0
    local gone = {}
    for _, c in ipairs(list) do
        if c.ok and QR.InLog(c.id) and QR.Abandon(c.id, c.title, true) then
            n = n + 1
            s.no[c.id] = nil
            s.list[c.id] = { id = c.id, title = c.title, ql = c.level, why = c.w.why, till = c.w.till, dungeon = c.w.dungeon, zones = c.zones,
                zoneName = c.zoneName, giver = c.giver, giverZone = c.giverZone, at = FN.Level(), when = time(), lost = c.lost, items = c.items }
            gone[#gone + 1] = c.id
            history(string.format("dropped %s: %s%s", label(c), c.words, c.lost and ("; lost " .. c.lost) or ""))
        end
    end
    if n > 0 then
        ns.perf.Later(FN.VERIFY, function() FN.Verify(gone) end)
        FN.Touch("quests dropped for now")
    end
    return n
end
-- Did they leave the log? One that's still there isn't remembered as dropped, and you're told.
function FN.Verify(ids)
    local s, left, n = store(), {}, 0
    for _, id in ipairs(ids) do
        local e = s.list[id]
        if e and ns.quests.IsOnQuest(id) then
            s.list[id] = nil
            left[#left + 1] = tostring(e.title)
            history("still in the log after dropping it: " .. label(e))
        elseif e then n = n + 1 end
    end
    if n > 0 then ns:Print(string.format("dropped %s for now. Flow brings each back when it's time (Flow Quest Log, Dropped for now).", many(n, "quest", "quests"))) end
    if #left > 0 then
        ns:Print("still in your log: " .. table.concat(left, ", ") .. ". Drop them in the game's own quest log.")
        ns.problems.Note("quests", "drop for now", "the game kept a quest Flow dropped")
    end
    pcall(ns.questReview.Refresh)
    return n, #left
end
-- Back on the route now, whatever it waits for.
function FN.BringBack(id)
    local e = store().list[id]
    if not e then return false end
    e.now = true
    history("brought back by you: " .. label(e))
    FN.Look()
    return true
end
-- Not remembered any more: to Flow it's a quest like any other.
function FN.Forget(id)
    local e = store().list[id]
    if not e then return false end
    store().list[id] = nil
    history("forgotten by you: " .. label(e))
    FN.Touch("a dropped quest forgotten")
    return true
end
-- No to all that were offered: not offered again by themselves (the window still lists them).
function FN.No(list)
    local s = store()
    for _, c in ipairs(list) do if c.ok then s.no[c.id] = time() end end
    FN.count = 0
end

-- Something changed: counted again, and the route asked.
function FN.Touch(why)
    FN.stale = true
    if why and ns.nav.RequestCollect then ns.nav.RequestCollect(why) end
end
-- What it's time for, now that a level, a tick or your zone changed. -> the titles that came back
function FN.Look()
    local back = {}
    for id, e in pairs(store().list) do
        local due = FN.Due(id)
        if due and not e.back then
            e.back = time()
            back[#back + 1] = tostring(e.title)
            history("back on the route: " .. label(e))
            ns.quests:AddMissed(id)
        elseif not due and e.back then
            e.back = nil
            history("waits again: " .. label(e) .. ", " .. tostring((select(2, FN.Waiting(id)))))
        end
    end
    if #back > 0 then
        table.sort(back)
        ns:Print("time for what you dropped: " .. table.concat(back, ", ") .. ". On your route again, to pick up.")
        FN.Touch("a dropped quest is due")
        pcall(ns.questReview.Refresh)
    end
    return back
end

-- Taken again, by Flow or by you, or handed in some other way.
function FN.Taken(id)
    local s = store()
    local e = id and s.list[id]
    if id then s.no[id] = nil end
    if not e then return false end
    history(string.format("taken again by %s: %s", tostring(ns.autoTurnIn.Who(id) or "you"), label(e)))
    s.list[id] = nil
    return true
end
local function idOf(...)   -- (the last number: the game gives the quest's place in the log first on older clients)
    local id
    for i = 1, select("#", ...) do
        local v = ns.api.Safe((select(i, ...)))
        if type(v) == "number" and v > 0 then id = v end
    end
    return id
end
ns:On("QUEST_ACCEPTED", function(...) FN.stale = true; pcall(FN.Taken, idOf(...)) end)
ns:On("QUEST_TURNED_IN", function(questID) FN.stale = true; store().list[ns.api.Safe(questID) or 0] = nil end)
ns:On("QUEST_REMOVED", function() FN.stale = true end)
ns:On("PLAYER_LEVEL_UP", function() FN.stale = true; ns.perf.Later(2, function() pcall(FN.Look) end) end)

-------------------------------------------------------------------------------
-- The quiet offer
-------------------------------------------------------------------------------
-- The link in the chat line. ("addon": the link kind the game leaves to add-ons. Read by a hook after the game's own, as
-- ChatCopy.lua's is.)
FN.LINK = "addon:Flow:fornow"
function FN.Link() return "|cff71d5ff|H" .. FN.LINK .. "|h[Drop them for now]|h|r" end
function FN.Clicked(link)
    if type(link) ~= "string" or link:sub(1, #FN.LINK) ~= FN.LINK then return false end
    FN.Open()
    return true
end
ns:On("PLAYER_LOGIN", function()
    if hooksecurefunc then pcall(hooksecurefunc, "SetItemRef", function(link) pcall(FN.Clicked, ns.api.Safe(link)) end) end
end)
function FN.Open() return ns.forNowWindow.Show() end

-- Says it, once a visit to a zone. zone: the one you're done with or leaving; name: its name when it's done, nil when you leave
-- -> the line, or nil
function FN.Say(zone, name, handed)
    local s, n = store(), FN.count or 0
    if n == 0 or not FN.SayOn() or s.said == zone then return nil end
    s.said = zone
    return FN.OfferWords({ zone = name, handed = handed, n = n, link = FN.Link() })
end
function FN.SayOn() return store().quiet ~= true end
-- Leaving.lua's: what its line adds, or nil.
function FN.LeaveWords(zone) return FN.Say(zone) end

-- Every few seconds: is the zone that was being finished done, and is there something to say of it? The count is made a few
-- ms a frame, out of a fight and never in a dungeon.
FN.stale, FN.counting, FN.countedAt = true, false, -1000
FN.PERF = "quests that could be dropped for now"
function FN.Recount()
    if FN.counting then return end
    FN.counting, FN.stale = true, false
    ns.perf.Spread(FN.PERF, function(breathe) return FN.Count(FN.Now(nil, breathe), store().no) end, function(ok, n)
        FN.counting, FN.countedAt = false, GetTime()
        if ok then FN.count = n else ns:Log("quests", "drop for now: " .. tostring(n)) end
    end, ns.perf.OutOfFights(1))
end
-- Pure: is the zone that was being finished done? was: { zone }; now: FZ.now (nil: no zone has anything left)
function FN.Done(was, now)
    if not was then return false end
    if not now then return true end
    local r = now.tally and now.tally[was.zone]
    return now.zone ~= was.zone and (r == nil or r.n == 0)
end
function FN.Watch()
    local FZ, s = ns.finishZone, store()
    FN.Look()
    if FN.stale then FN.Size() end
    local here = ns.leaving.ground and ns.leaving.ground.zone
    if here and FN.stood and here ~= FN.stood and s.said == here then s.said = nil end   -- (back there: another visit)
    FN.stood = here or FN.stood
    if FZ.On() and ns.nav.plan then
        local now = FZ.now
        -- (None at all: asked twice, for a gathering with no place for you yet.)
        if now or FN.none then
            if FN.Done(FN.was, now) then
                FN.pending = { zone = FN.was.zone, name = FN.was.name, handed = FN.HandedSince(ns.db.journal, FN.was.at) }
                FN.stale, FN.countedAt = true, -1000
            end
            if not now then FN.was = nil
            elseif not FN.was or FN.was.zone ~= now.zone then FN.was = { zone = now.zone, name = now.name, at = ns.db.nav.finishing.at or time() } end
        end
        FN.none = now == nil
    end
    if FN.stale and GetTime() - FN.countedAt >= FN.EVERY then FN.Recount() end
    if FN.pending and not FN.stale and not FN.counting and not InCombatLockdown() then
        local p = FN.pending
        FN.pending = nil
        local line = FN.Say(p.zone, p.name, p.handed)
        if line then ns:Print(line) end
    end
end
ns.perf.Every(5, "quests dropped for now (every 5 s)", FN.Watch, { outside = true })

ns.settings:AddCheck{ group = "quests", topic = "travel", label = "Say when quests in your log can wait",
    tip = "When a zone is done for now, or you leave one: one line in chat, with a link to drop them for now. Once a visit, and never again for quests you said No to.",
    window = "questlog", get = FN.SayOn, set = function(on) store().quiet = not on or nil end }

-------------------------------------------------------------------------------
-- What's left of them in your bank
-------------------------------------------------------------------------------
-- The things of quests you dropped that are in your bank and nothing else needs: { { id, name, n, title } }.
function FN.InBank()
    local bank, out, seen = ns.db.bank and ns.db.bank.items or NONE, {}, {}
    for _, e in pairs(store().list) do
        for _, id in ipairs(e.items or NONE) do
            local n = not e.back and tonumber(bank[id]) or 0
            if n > 0 and not seen[id] then
                seen[id] = true
                local name = ns.itemName.Say(id)
                local ok, what = pcall(ns.leftovers.For, id, name, 0)
                if ok and what and what ~= "keep" then out[#out + 1] = { id = id, name = name, n = n, title = e.title } end
            end
        end
    end
    table.sort(out, function(a, b) return a.id < b.id end)
    return out
end
-- Pure: "No longer needed in your bank, from quests you dropped for now: 3 x A, 1 x B."
function FN.BankWords(list)
    local names = {}
    for _, t in ipairs(list) do names[#names + 1] = t.n .. " x " .. tostring(t.name) end
    return "No longer needed in your bank, from quests you dropped for now: " .. table.concat(names, ", ") .. "."
end
ns:Register("advisor", "forNowBank", { check = function()
    local list = FN.InBank()
    if #list == 0 then return {} end
    return { { importance = 15, improves = { "Bag space" }, text = FN.BankWords(list) } }
end })

-------------------------------------------------------------------------------
-- For Flow Quest Log, and the diagnostics
-------------------------------------------------------------------------------
-- The dropped ones as rows of Flow Quest Log (QuestGroups.lua), the next to come back first.
function FN.Rows()
    local out = {}
    for id, e in pairs(store().list) do
        local code, words = FN.Waiting(id)
        out[#out + 1] = { id = id, title = e.title, level = e.ql, away = true, word = "away", zoneName = e.zoneName, till = code and e.till or 0,
            why = words or "on your route again",
            more = string.format("%s gives it%s. Dropped at level %s.", tostring(e.giver or "Someone"), e.giverZone and (" in " .. e.giverZone) or "", tostring(e.at)) }
    end
    table.sort(out, function(a, b)
        if a.till ~= b.till then return a.till < b.till end
        return tostring(a.title) < tostring(b.title)
    end)
    return out
end

-- How many quests and headings your log holds, a line each time that changes much.
function FN.Size()
    local heads, n, z = {}, 0, 0
    for _, q in ipairs(ns.quests.LogEntries()) do
        n = n + 1
        local h = q.header or "?"
        if not heads[h] then heads[h] = true; z = z + 1 end
    end
    local s = store()
    if not FN.Changed(s.size, n, z) then return false end
    s.size = { n = n, z = z }
    history(string.format("the log holds %s under %s", many(n, "quest", "quests"), many(z, "heading", "headings")))
    return true
end

function FN.Lines()
    local s, out = store(), {}
    local ids, nos = {}, 0
    for id in pairs(s.list) do ids[#ids + 1] = id end
    for _ in pairs(s.no) do nos = nos + 1 end
    table.sort(ids)
    out[1] = string.format("%s dropped for now; %s said No to; the line in chat is %s, last for %s; %s could be dropped at the last count", many(#ids, "quest", "quests"),
        many(nos, "quest", "quests"), FN.SayOn() and "on" or "off", s.said and tostring(ns.nav.ZoneNameOf(s.said)) or "none", tostring(FN.count or "none counted"))
    for _, id in ipairs(ids) do
        local e, _, words = s.list[id], FN.Waiting(id)
        out[#out + 1] = string.format("  %s, level %s, dropped at level %s on %s (%s): %s; from %s, %s%s", label(e), tostring(e.ql or "?"), tostring(e.at),
            date("%m-%d %H:%M", e.when or 0), tostring(e.why), words or "on the route again", tostring(e.giver), tostring(e.giverZone or "?"), e.lost and ("; lost " .. e.lost) or "")
    end
    local ok, list = pcall(FN.Now)
    for _, c in ipairs(ok and list or NONE) do
        out[#out + 1] = string.format("  %s %s (%s): %s%s%s", c.ok and "could wait:" or "stays:", label(c), tostring(c.level or "?"), c.words,
            c.no and ("; " .. c.no) or "", c.lost and ("; would lose " .. c.lost) or "")
    end
    if not ok then out[#out + 1] = "  which could wait: failed: " .. tostring(list) end
    local off = {}
    for _, e in ipairs(ns.db.journal or NONE) do if e.e == "a" and e.off then off[#off + 1] = e end end
    out[#out + 1] = string.format("  quests taken in a zone you hadn't ticked: %d", #off)
    for i = math.max(1, #off - 14), #off do
        local e = off[i]
        out[#out + 1] = string.format("    %s %s [%s] in %s, by %s", date("%m-%d %H:%M", e.t or 0), tostring(e.n), tostring(e.q), tostring(e.off),
            e.by == "Flow" and ("Flow: " .. tostring(e.rule)) or tostring(e.by or "you"))
    end
    out[#out + 1] = "  history:"
    for i = math.max(1, #s.log - 29), #s.log do out[#out + 1] = "    " .. s.log[i] end
    return out
end
ns.commands.fornow = function() FN.Open() end
