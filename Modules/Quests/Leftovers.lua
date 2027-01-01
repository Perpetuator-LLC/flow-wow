-- Quest items in your bags that no quest in your log asks for.
--
-- "Are you or the improvements able to check my bags for quest items I have
-- that I don't need or are not on the quest, and flag it?" (0.35.217)
--
-- A quest item stays in your bags after its quest is dropped (and sometimes
-- after it's handed in), where it takes a slot for good: vendors won't buy
-- it. Flow lists such an item in Flow Improvements, to look at and destroy
-- yourself. Flow never destroys anything.
--
-- An item counts as wanted when a quest in your log: has it as an objective,
-- gave it to you or needs it to be done (the quest data's source items),
-- names it in an objective or its title, or has it as the quest's own
-- usable item. Items that start a quest are never flagged. With no quest
-- data loaded (no Questie) only the names can be checked, so Flow says
-- nothing rather than guess.
--
-- /flow leftovers lists them (also in the diagnostics).

local _, ns = ...
local L = {}
ns.leftovers = L

-- Pure: is this quest item wanted? item: { id, name }; ids: { [itemID] =
-- true } for what your quests use; texts: lower-case objective texts and
-- titles.
function L.Wanted(item, ids, texts)
    if not item then return true end
    if item.id and ids and ids[item.id] then return true end
    local name = type(item.name) == "string" and item.name:lower() or nil
    if name and name ~= "" then
        for _, t in ipairs(texts or {}) do
            if t:find(name, 1, true) then return true end
        end
    end
    return false
end

-- Pure: the quest items nothing wants. rows: the inventory's ({ id, name,
-- kind, count }); starts(id) -> true when the item starts a quest.
-- provided(row) -> true for an item of another kind that only a quest gave you (0.35.829, L.ProvidedOnly).
function L.Pick(rows, ids, texts, starts, provided)
    local out = {}
    for _, r in ipairs(rows or {}) do
        local questKind = type(r.kind) == "string" and r.kind:find("^Quest") ~= nil
        if (questKind or (provided and r.id and provided(r))) and r.id
            and not (starts and starts(r.id)) and not L.Wanted(r, ids, texts) then
            out[#out + 1] = { id = r.id, name = r.name, count = r.count or 1, sell = r.sell }
        end
    end
    table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return out
end

-- Pure: adds what one quest uses to ids. raw: the quest data's entry.
function L.AddQuest(ids, raw)
    if type(raw) ~= "table" then return ids end
    local function add(v)
        if type(v) == "number" and v > 0 then ids[v] = true
        elseif type(v) == "table" then for _, x in pairs(v) do add(x) end end
    end
    add(raw.sourceItemId)
    add(raw.requiredSourceItems)
    add(ns.handFirst.Kept(raw))   -- (26.53.166: what calls up its mob, HandFirst.lua)
    for _, od in ipairs(type(raw.ObjectiveData) == "table" and raw.ObjectiveData or {}) do
        if type(od) == "table" and od.Type == "item" then add(od.Id) end
    end
    return ids
end

-- What's left over right now, and whether Flow could check at all.
-- rest (26.53.55): called between two quests and two items, for a caller that works a few ms a frame (nil: in one go).
function L.Now(rest)
    local call = rest and ns.perf.Try or pcall
    local slow = rest   -- (26.53.74: your bags a slot at a time too)
    rest = rest or function() end
    local Q, D = ns.quests, ns.disposition
    if not (Q and D and D.Inventory and Q.Source and Q:Source()) then return {}, false end
    local ids, texts = {}, {}
    for id in pairs(Q:LogIds() or {}) do
        L.AddQuest(ids, Q:QuestieGet("GetQuest", id))
        if C_QuestLog and C_QuestLog.GetQuestObjectives then
            local ok, objs = pcall(C_QuestLog.GetQuestObjectives, id)
            for _, o in ipairs(ok and objs or {}) do
                local text = ns.api.Safe(o.text)
                if type(text) == "string" then texts[#texts + 1] = text:lower() end
            end
        end
        if C_QuestLog and C_QuestLog.GetTitleForQuestID then
            local ok, title = pcall(C_QuestLog.GetTitleForQuestID, id)
            if ok and type(title) == "string" then texts[#texts + 1] = title:lower() end
        end
        rest()
    end
    local ok, rows = call(D.Inventory, D, slow)
    rest()
    if not ok then return {}, false end
    local function starts(id)
        local item = Q:QuestieGet("GetItem", id)
        return item ~= nil and type(item.startQuest) == "number" and item.startQuest > 0
    end
    local function provided(r)
        rest()
        local okP, only = pcall(L.ProvidedOnly, r.id, r.sell)
        return okP and only
    end
    return L.Pick(rows, ids, texts, starts, provided), true
end

-- The step to open for a leftover (0.35.296: "if it could show me a little
-- link to where on the map I can go and use them"): the quest that uses it
-- when you can pick that up now, else the part of its chain in your log
-- (what you finish first). Pure: from where the chain stands.
--   now: "accept" | "inlog"; firstId: the quest to do now
function L.KeyFor(now, firstId)
    if not firstId then return nil end
    if now == "accept" then return "pickup:" .. firstId end
    if now == "inlog" then return firstId .. ":done" end
    return nil
end
function L.StepKey(itemId)
    local ok, related = pcall(L.Related, itemId)
    for _, q in ipairs(ok and related or {}) do
        if not q.done and not q.gone then   -- (0.35.829: not to a quest you dropped or can't do)
            local key = L.KeyFor(q.now, q.firstId)
            if key then return key end
        end
    end
    return nil
end

-- Flow Improvements' line for a leftover: what the bags say, in a sentence.
-- link: the item's link, to show instead of its name (0.35.829: a line with no step to open opens the
-- item's tooltip, so you can find it in your bags).
function L.ImproveText(it, link)
    local shown = type(link) == "string" and link ~= "" and link or tostring(it.name)
    local ok, _, why = pcall(L.For, it.id, it.name, it.sell)
    if ok and why then return string.format("%s in your bags: %s.", shown, why) end
    return string.format("%s in your bags isn't for any quest in your log: probably left over.", shown)
end
-- One Flow Improvements line for a leftover: its step when a quest you can do uses it, the waypoint on
-- whoever takes it for repeatable hand-ins, else its item link.
function L.Entry(it)
    local entry = { importance = 25, improves = { "Bag space" }, text = L.ImproveText(it), goalKey = L.StepKey(it.id) }
    -- What repeatable hand-ins take: the link sets your waypoint on who takes it.
    local okF, _, _, use = pcall(L.For, it.id, it.name, it.sell)
    if okF and type(use) == "table" and use.point and ns.waypoint then
        entry.goalKey = nil
        entry.openLabel = "your waypoint on " .. tostring(use.who)
        entry.onClick = function()
            ns.waypoint:Set(use.point.map, use.point.x, use.point.y, tostring(use.who) .. ": repeatable hand-ins")
        end
    elseif not entry.goalKey and ns.api and ns.api.ItemInfo then
        local okI, _, link = pcall(ns.api.ItemInfo, it.id)
        if okI and type(link) == "string" then entry.text = L.ImproveText(it, link) end
    end
    return entry
end

ns:Register("advisor", "leftovers", {
    check = function(rest)
        local out = {}
        local ok, list = (rest and ns.perf.Try or pcall)(L.Now, rest)
        for i, it in ipairs(ok and list or {}) do
            if i > 3 then break end
            if rest then rest() end
            local okE, entry = pcall(L.Once, L.Entry, it)
            if okE and entry then out[#out + 1] = entry end
        end
        return out
    end,
})

function L.Lines()
    local rest = ns.diag and ns.diag.Rest or function() end   -- (26.53.66: the snapshot after a login reads it over frames)
    local list, could = L.Now(rest)
    if not could then return { "leftover quest items: Flow needs its quest data (Questie) to check" } end
    local out = { string.format("leftover quest items: %d in your bags that no quest in your log asks for", #list) }
    local okI, rows = pcall(function() return ns.disposition:Inventory() end)
    for _, r in ipairs(okI and rows or {}) do
        rest()
        local okQ, titles = pcall(L.QuestFor, r.id)
        if okQ and titles and tostring(r.kind or ""):find("^Quest") then
            out[#out + 1] = string.format("  for a quest in your log: %d x %s [%d]: %s", r.count or 1, tostring(r.name), r.id, table.concat(titles, ", "))
        end
    end
    for _, it in ipairs(list) do
        rest()
        local okA, what, why = pcall(L.For, it.id, it.name, it.sell)
        out[#out + 1] = string.format("  %d x %s [%d]: %s", it.count, tostring(it.name), it.id, okA and what and (what .. ": " .. tostring(why)) or "no advice")
        local okR, related = pcall(L.Related, it.id)
        for _, q in ipairs(okR and related or {}) do
            out[#out + 1] = string.format("      the quest data ties it to: %s [%d]%s, %s", tostring(q.name), q.id,
                q.level and (" level " .. q.level) or "",
                q.done and "done" or q.gone and ("not done: " .. q.gone .. (q.event and (" (" .. tostring(q.event) .. ")") or "")) or "not done")
        end
    end
    return out
end
ns.commands.leftovers = function()
    for i, l in ipairs(L.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end

-------------------------------------------------------------------------------
-- One answer for a leftover, in the bags and in Flow Improvements (0.35.266)
-------------------------------------------------------------------------------
-- "Flow says keep, it's a quest item, even though the improvement says I'm
-- not on the quest that needs it. Be consistent, and figure out what I
-- should do with it." The bag rule called anything of the game's Quest kind
-- "quest item: keep" without looking at your log. Both now go by the same
-- check, and by what the quest data says the item is for:
--   keep     a quest you haven't done uses it (named, so you can go get it)
--   sell     nothing left uses it and a vendor pays for it
--   destroy  nothing left uses it and vendors won't take it (Flow never
--            destroys anything: it says so and leaves it to you)

-- Pure: when the quest opens ("; it comes after Echeyakee, in your log").
-- q.now: where its chain stands ("accept": you can pick it up; "inlog": an
-- earlier part is in your log), q.first: that earlier quest's name.
function L.AfterText(q)
    if q.now == "accept" and q.first and q.first ~= q.name then return "; first pick up \"" .. q.first .. "\"" end
    if q.now == "accept" then return "; you can pick it up now" end
    if q.now == "inlog" and q.first then return "; it comes after \"" .. q.first .. "\", in your log" end
    return ""
end

-- Pure: what to do with a leftover. related: { { name, level, done } } the
-- quests the quest data ties the item to (none known: {}); price: copper a
-- vendor pays (0: won't buy).
-- level: yours. A quest many levels away isn't a reason to carry its item
-- when a vendor buys it (0.35.344: 2 Small Furry Paws for a level 60 quest,
-- in full bags at level 21).
L.FAR_LEVELS = 15

-- (0.35.829) A quest you no longer have, and won't do. "I abandoned Hypercapacitor Gizmo, Encrusted
-- Tail Fins, The Swarm Grows and Catch of the Day: is anything in my bags for those?" A dropped quest
-- isn't done, so its items read "keep: a quest you haven't done uses it" for good. An item is worth
-- carrying only while its quest can still be finished; these can't (q.gone says which):
--   dropped   you took it and it left your log with no hand-in (the quest journal, J.Dropped),
--             unless your route offers it again
--   over      its holiday is over (Events.lua)
--   past      the game won't give it any more: past its top level, closed by another quest, a
--             breadcrumb you're past, another class's or race's, not in this game (Q:WhyNot)
--   outgrown  L.OUTGROWN_LEVELS or more below you
-- Such an item goes like one for a quest you handed in: sold, or marked to destroy. Still kept: an
-- item that starts a quest (never flagged), and one any other quest you can still do uses.
L.OUTGROWN_LEVELS = 10
L.PAST = { outgrown = true, gone = true, race = true, class = true, exclusive = true, crumb = true }
-- Pure: why a quest you haven't done is closed to you, or nil. raw: the quest data's; level: yours;
-- dropped: J.Dropped's set; offered(qid) -> true when your route has its pickup; over(qid, raw) -> the
-- event's name when it's over; whyNot(raw) -> Q:WhyNot's code.
function L.Gone(qid, raw, level, dropped, offered, over, whyNot)
    if dropped and dropped[qid] and not (offered and offered(qid)) then return "dropped" end
    local event = over and over(qid, raw)
    if event then return "over", event end
    local code = raw and whyNot and whyNot(raw)
    if code and L.PAST[code] then return "past", code end
    local ql = raw and tonumber(raw.level)
    if ql and level and ql > 0 and level - ql >= L.OUTGROWN_LEVELS then return "outgrown" end
    return nil
end
-- Pure: the reason, in words, for one closed quest.
function L.GoneText(q)
    local name = tostring(q.name)
    if q.gone == "dropped" then return "for " .. name .. ", which you dropped" end
    if q.gone == "over" then return string.format("for %s, and %s is over", name, tostring(q.event or "its holiday")) end
    if q.gone == "past" then return "for " .. name .. ", which you can't take any more" end
    if q.gone == L.OFF_ROUTE then
        return string.format("for %s%s, which isn't in your log or on your route", name, q.level and string.format(" (level %d)", q.level) or "")
    end
    if q.gone == "outgrown" then
        return string.format("for %s%s, which you've outgrown", name, q.level and string.format(" (level %d)", q.level) or "")
    end
    return "left over from a quest you've done (" .. name .. ")"
end

-- (26.52.11) opts (nil: as before): letGo = true lets go of what's left over that Flow kept "to be safe" (the bags'
-- sweep: "I have tons of items from quests that I don't think we need"; the setting "Keep quest items Flow sees no
-- use for", BagSweep.lua):
--   * a quest you haven't done whose pickup isn't on your route (q.onRoute == false) doesn't keep it: it reads as
--     closed ("which isn't on your route");
--   * an item no quest uses at all goes by its worth: sold when a vendor pays, the auction house when that pays
--     (opts.ah, at least L.AH_LEAST), else marked to drop when you need the room.
-- (0.35.270, Sunscale Feathers: Flow said "destroy" of something a quest you got next used. Only once the look
-- through every quest is done, and the quests coming up (Q:QuestItems) are part of what's related: L.Related.)
L.OFF_ROUTE = "offroute"
function L.Advice(related, price, level, opts)
    local open, closed
    local letGo = type(opts) == "table" and opts.letGo
    for _, q in ipairs(related or {}) do
        local gone = q.gone
        if letGo and not q.done and not gone and q.onRoute == false then
            gone = L.OFF_ROUTE
            q = { name = q.name, level = q.level, gone = gone }
        end
        if not q.done and not gone and (not open or (q.level or 99) < (open.level or 99)) then open = q end
        if gone and not closed then closed = q end
    end
    if open and level and open.level and open.level - level >= L.FAR_LEVELS and (price or 0) > 0 then
        return "sell", string.format("its quest (%s, level %d) is %d levels away, and it's found again then: sell it",
            tostring(open.name), open.level, open.level - level)
    end
    if open then
        return "keep", string.format("no quest in your log uses it, but one you haven't done does: %s%s%s",
            tostring(open.name), open.level and string.format(" (level %d)", open.level) or "", L.AfterText(open))
    end
    -- No quest known for it at all: Flow doesn't know enough to say sell or
    -- destroy (0.35.270: it said "destroy" of Sunscale Feathers, which a quest
    -- you get next uses). Kept, and it says to read the item first.
    if #(related or {}) == 0 then
        if letGo then
            local why = "no quest in your log uses it, and no quest Flow knows of does"
            if (price or 0) > 0 then return "sell", why .. ": sell it" end
            local ah = tonumber(opts.ah)
            if ah and ah >= L.AH_LEAST then return "ah", string.format("%s; about %s each at the auction house", why, (opts.coin or tostring)(ah)) end
            return "destroy", why .. ", and it's worth nothing: drop it when you need the room (read its tooltip first)"
        end
        return "keep", "no quest in your log uses it, and Flow knows no quest for it: read its tooltip before you let it go"
    end
    local why = closed and L.GoneText(closed) or "left over from a quest you've done"
    if (price or 0) > 0 then return "sell", why .. ": sell it" end
    return "destroy", why .. ", and vendors won't take it: destroy it for the slot"
end

-- The quests the quest data ties an item to.
-- The quest data's own list for an item is often empty, so Flow also looks
-- through every quest for the item (as something it gives you, needs or has
-- as an objective): a few ms a frame, once per item, kept for
-- the session. L.scan[itemId] = { [questId] = true } when done.
local needsAt, needsIds, needsTexts = -100, nil, nil   -- (L.LogNeeds, below)
L.SCAN_PERF = "leftovers: quests that use an item"
-- (26.52.15) An item asked for while a scan runs waits for a scan of its own (L.scanQueue), started when that one
-- ends. It used to join the running scan part way round and saw only the quests after that point: a Blood Shard found
-- one of Mangletooth's hand-ins, or none ("no quest Flow knows of does: sell it"), and so did the Sapphire of Aku'Mai,
-- once 26.52.11's bank verdicts asked for many items at once.
L.scan, L.scanning, L.scanQueue = {}, nil, {}
-- Pure: where an item asked for goes. -> "done" (scanned, or being scanned from the start), "queued" (a scan is part
-- way round: it waits for the next), "start"
function L.ScanJoin(itemId, scan, scanning, queue)
    if scan[itemId] or (scanning and scanning.want[itemId]) then return "done" end
    if scanning then queue[itemId] = true; return "queued" end
    return "start"
end
function L.StartScan(itemId, more)
    if L.ScanJoin(itemId, L.scan, L.scanning, L.scanQueue) ~= "start" then return end
    local Q = ns.quests
    local src = Q and Q.Source and Q:Source()
    -- (26.52.53) Not ready (Questie takes some seconds after login) or empty: nothing is kept, and the next one to ask
    -- looks again. "No quests" was kept for the session: the bags' marks ask about every item you carry right after
    -- login, so whatever was in your bags then had "no quest Flow knows of" (a Blood Shard: "sell it").
    if not (src and src.allIds) then return end
    local ok, ids = pcall(src.allIds)
    if not ok or type(ids) ~= "table" or #ids == 0 then return end
    local wants = { [itemId] = {} }
    for id in pairs(more or {}) do if not L.scan[id] then wants[id] = {} end end
    local sc = { ids = ids, i = 1, want = wants }
    L.scanning = sc
    -- (26.53.97) As many quests as fit in its share of a frame, one after another: it was 150 a frame whatever they took, and
    -- just after a loading screen, with none of them read yet, that was one frame of 53 ms.
    local function look(breathe)
        while sc.i <= #sc.ids do
            local qid = sc.ids[sc.i]
            local uses = L.AddQuest({}, Q:QuestieGet("GetQuest", qid))
            for want, found in pairs(sc.want) do
                if uses[want] then found[qid] = true end
            end
            sc.i = sc.i + 1
            breathe()
        end
    end
    local function over(ok, err)
        if L.scanning ~= sc then return end   -- (another one's turn)
        -- (An error in it: no answer kept, and none looked for again, or the bags' marks would start it over and over.)
        if not ok then ns:Log("error", L.SCAN_PERF .. ": " .. tostring(err)) return end
        for want, found in pairs(sc.want) do L.scan[want] = found end
        L.scanning = nil
        needsAt = -100
        if ns.disposition and ns.disposition.Invalidate then ns.disposition:Invalidate() end
        -- The items that asked meanwhile: one scan for all of them.
        local more = L.scanQueue
        L.scanQueue = {}
        for id in pairs(more) do if L.scan[id] then more[id] = nil end end
        local first = next(more)
        if first then
            more[first] = nil
            L.StartScan(first, more)
        end
    end
    sc.job = ns.perf.Spread(L.SCAN_PERF, look, over)
end
-- Pure: one list of quest ids from the quest data's own and the scan's.
function L.MergeIds(own, scanned)
    local seen, out = {}, {}
    for _, qid in pairs(type(own) == "table" and own or {}) do
        if type(qid) == "number" and not seen[qid] then seen[qid] = true; out[#out + 1] = qid end
    end
    for qid in pairs(scanned or {}) do
        if not seen[qid] then seen[qid] = true; out[#out + 1] = qid end
    end
    table.sort(out)
    return out
end

-- What L.Gone asks of the game: the quests you dropped, whether your route offers one again, a
-- holiday that's over, and the game's own "can't take it" (0.35.829).
function L.GoneNow(qid, raw)
    local J, N, Q, EV = ns.journal, ns.nav, ns.quests, ns.events
    local dropped = J and J.DroppedNow and J.DroppedNow() or nil
    local function offered(id)
        for _, s in ipairs(N and N.plan or {}) do
            if s.goal and s.goal.key == "pickup:" .. id then return true end
        end
        return false
    end
    local function over(id, q) return EV and EV.Over and EV.Over(id, q) or nil end
    local function whyNot(q) return Q and Q.WhyNot and (Q:WhyNot(q)) or nil end
    return L.Gone(qid, raw, UnitLevel and UnitLevel("player") or nil, dropped, offered, over, whyNot)
end

-- (26.52.11) Pure: is a quest on your route? keys: the keys of every step Flow knows (on the route, locked or hidden);
-- nil: Flow can't tell (no route yet), and then it counts as on it. A step of the quest's own ("pickup:123", "123:1",
-- "123:done") counts.
function L.OnRoute(qid, keys)
    if type(keys) ~= "table" or type(qid) ~= "number" then return nil end
    local q = tostring(qid)
    return keys["pickup:" .. q] or keys[q .. ":done"] or keys[q .. ":1"] or keys[q] or false
end
-- (26.53.5) Pure: a quest with no step of its own that you can still come to now. Two pages of the Green Hills went to a
-- vendor a minute before the player took their quests: "for Chapter IV, which isn't in your log or on your route". The
-- chapters are offered only while the quest they belong to is in your log, and that one was there to be taken.
--   * Held back only by another quest (its parent, the part before it): judged by that one, which is in your log, on
--     your route, or near.
--   * Near: its zone is the one you're in or one you picked, at a level you can do it, and nothing else holds it back.
-- o: log(id), route(id) -> bool; why(id) -> Q:WhyNot's code and the quest it's about; near(id) -> bool
L.VIA = { needs = true, parent = true, crumbOn = true }
function L.Reach(id, o)
    local seen, close = {}, o.near(id)
    for _ = 1, 12 do
        if type(id) ~= "number" or seen[id] then return false end
        seen[id] = true
        if o.log(id) or o.route(id) then return true end
        local code, other = o.why(id)
        if not code then return (close or o.near(id)) and true or false end
        if not L.VIA[code] then return false end
        id = other
    end
    return false
end
local areas, areasAt = nil, -100
local function reachNow(qid, keys)
    local Q = ns.quests
    local src = Q:Source()
    if not (src and src.get) then return nil end
    if not areas or GetTime() - areasAt > 5 then
        areas, areasAt = Q:PickedAreas(), GetTime()
        local here = Q:HereArea()
        if here then areas[here] = true end
    end
    local level = ns.api.Safe(UnitLevel("player")) or 1
    return L.Reach(qid, {
        log = function(id) return Q:InLog(id) end,
        route = function(id) return L.OnRoute(id, keys) and true or false end,
        why = function(id)
            local raw = Q:QuestieGet("GetQuest", id)
            if not raw then return "unknown" end
            local code, other = Q:WhyNot(raw)
            -- (Several parts may come before it: the one that's yours to do.)
            if code == "needs" then
                local _, first = Q:ChainNow(id)
                if type(first) == "table" and first.id and first.id ~= id then other = first.id end
            end
            return code, other
        end,
        near = function(id)
            local q = src.get(id)
            return q ~= nil and Q.InPickupZone(q, areas) and Q.LevelFits(id, tonumber(q.level or (q.raw and q.raw.level)), level) and true or false
        end,
    })
end
-- The keys of every step Flow knows now (nil: none: no route built yet).
function L.RouteKeys()
    local N = ns.nav
    -- (Those in a step for several too: RareDrops.lua.)
    local ok, goals = pcall(function() return N and N.Goals and ns.rareDrops.With(N:Goals(), N.alongGoals) end)
    if not (ok and type(goals) == "table" and #goals > 0) then return nil end
    local keys = {}
    for _, g in ipairs(goals) do
        if type(g) == "table" and type(g.key) == "string" then
            keys[g.key] = true
            local q = g.key:match("^(%d+):")
            if q then keys[q] = true end
        end
    end
    return keys
end

-- (26.53.55) One line of Flow Improvements asks for it five times (its words, its step, who takes it): asked once a line (L.Entry).
local relatedNow
local relatedTo
function L.Related(itemId)
    if not relatedNow then return relatedTo(itemId) end
    if not relatedNow[itemId] then relatedNow[itemId] = relatedTo(itemId) end
    return relatedNow[itemId]
end
function L.Once(fn, ...)
    relatedNow = {}
    local ok, res = pcall(fn, ...)
    relatedNow = nil
    if not ok then error(res, 0) end
    return res
end
function relatedTo(itemId)
    local Q = ns.quests
    local out = {}
    local item = Q and Q.QuestieGet and Q:QuestieGet("GetItem", itemId)
    if not L.scan[itemId] then pcall(L.StartScan, itemId) end
    local ids = L.MergeIds(item and item.relatedQuests, L.scan[itemId])
    -- (26.52.11) A quest coming up that Flow's quest list ties it to (Q:QuestItems, the bags' questNeeds rule) is
    -- related too: 3 Shellfish read "Flow knows no quest for it" here and "for an upcoming quest: Fish in a Bucket" there.
    local okN, needs = pcall(function() return Q and Q.QuestItems and Q:QuestItems() end)
    local need = okN and type(needs) == "table" and needs[itemId] or nil
    if need and type(need.questID) == "number" then ids = L.MergeIds(ids, { [need.questID] = true }) end
    local routeKeys = L.RouteKeys()
    for _, qid in pairs(ids) do
        if type(qid) == "number" then
            local raw = Q:QuestieGet("GetQuest", qid)
            local entry = { id = qid, name = raw and raw.name or ("quest " .. qid), level = raw and tonumber(raw.level) or nil,
                            done = Q.IsCompleted and Q:IsCompleted(qid) and true or false }
            if not entry.done then
                local okG, gone, event = pcall(L.GoneNow, qid, raw)
                if okG and gone then entry.gone, entry.event = gone, event end
            end
            if not entry.done then
                entry.onRoute = L.OnRoute(qid, routeKeys)
                if entry.onRoute == false then
                    local okR, reach = pcall(reachNow, qid, routeKeys)
                    if okR then entry.onRoute = reach else ns:Log("sell", "can you come to quest " .. qid .. ": " .. tostring(reach)) end
                end
            end
            if not entry.done and Q.ChainNow then
                local okC, state, first = pcall(Q.ChainNow, Q, qid)
                if okC then
                    entry.now, entry.first = state, type(first) == "table" and first.name or nil
                    entry.firstId = type(first) == "table" and first.id or nil
                end
            end
            out[#out + 1] = entry
        end
    end
    return out
end

-- What your quest log uses (item ids, and its objective texts and titles):
-- read at most every few seconds, the bag rules ask for every slot.
function L.LogNeeds()
    if needsIds and GetTime() - needsAt < 5 then return needsIds, needsTexts end
    local Q = ns.quests
    if not (Q and Q.Source and Q:Source()) then return nil end
    local ids, texts = {}, {}
    for id in pairs(Q:LogIds() or {}) do
        L.AddQuest(ids, Q:QuestieGet("GetQuest", id))
        if C_QuestLog and C_QuestLog.GetQuestObjectives then
            local ok, objs = pcall(C_QuestLog.GetQuestObjectives, id)
            for _, o in ipairs(ok and objs or {}) do
                local text = ns.api.Safe(o.text)
                if type(text) == "string" then texts[#texts + 1] = text:lower() end
            end
        end
        if C_QuestLog and C_QuestLog.GetTitleForQuestID then
            local ok, title = pcall(C_QuestLog.GetTitleForQuestID, id)
            if ok and type(title) == "string" then texts[#texts + 1] = title:lower() end
        end
    end
    needsAt, needsIds, needsTexts = GetTime(), ids, texts
    return ids, texts
end

-- Which quest in your log an item is for (0.35.302: "I have 14 quest items,
-- which is kind of ridiculous"). Each one a quest in your log uses can only
-- leave your bags by doing that quest, so the tooltip names it.
-- Pure: quests: { { id, title, raw } } -> { [itemID] = { title, ... } }
function L.QuestsByItem(quests)
    local out = {}
    for _, q in ipairs(quests or {}) do
        for itemId in pairs(L.AddQuest({}, q.raw)) do
            out[itemId] = out[itemId] or {}
            table.insert(out[itemId], q.title)
        end
    end
    for _, list in pairs(out) do table.sort(list) end
    return out
end
local byItem, byItemAt = nil, 0
function L.QuestFor(itemId)
    local Q = ns.quests
    if not (itemId and Q and Q.Source and Q:Source()) then return nil end
    if not byItem or GetTime() - byItemAt > 5 then
        local quests = {}
        for id in pairs(Q:LogIds() or {}) do
            local raw = Q:QuestieGet("GetQuest", id)
            local title = raw and raw.name
            if not title and C_QuestLog and C_QuestLog.GetTitleForQuestID then
                local ok, t = pcall(C_QuestLog.GetTitleForQuestID, id)
                title = ok and type(t) == "string" and t or nil
            end
            quests[#quests + 1] = { id = id, title = title or ("quest " .. id), raw = raw }
        end
        byItem, byItemAt = L.QuestsByItem(quests), GetTime()
    end
    return byItem[itemId]
end
-- Pure: the tooltip's line.
function L.QuestForText(titles)
    if not titles or #titles == 0 then return nil end
    return "Flow: for your quest " .. table.concat(titles, ", ", 1, math.min(2, #titles)) .. (#titles > 2 and "..." or "")
end
-- Does the bags' line on this item's tooltip already say which quest it's for?
function L.SaidByBags(link)
    local D = ns.disposition
    if not (link and D and D.FindInBags and ns.db and ns.db.bags and ns.db.bags.enabled) then return false end
    local ok, bag, slot, l = pcall(D.FindInBags, D, link)
    if not (ok and bag) then return false end
    local okV, v = pcall(D.Decide, D, bag, slot, l)
    return okV and type(v) == "table" and type(v.reason) == "string" and v.reason:find("for your quest", 1, true) ~= nil
end
ns:Register("itemTip", "questFor", function(tooltip, link)
    local id = link and tonumber(link:match("item:(%d+)"))
    -- (In your bags, Flow's own line already names the quest: BagIcons.lua.)
    if L.SaidByBags(link) then return end
    local ok, titles = pcall(L.QuestFor, id)
    local text = ok and L.QuestForText(titles) or nil
    if text then tooltip:AddLine(text, 1, 0.82, 0, true); tooltip:Show() end
end)

-- For one item of the game's Quest kind: nil when a quest in your log uses
-- it (or Flow can't check); else what to do and why.
-- (0.35.829) Pure: is this item (of another kind than Quest) one only quests gave you? Vendors won't
-- buy it (one they buy, or the auction house values, is the other rules' to sell), the quest data ties
-- it to quests, and every one of them hands it over (its source item, or one it needs and provides):
-- a Crate With Holes for Blueleaf Tubers. One a quest only asks for (a Mark of Honor) isn't: it has
-- other uses. item: the quest data's item; questOf(qid) -> the quest data's quest.
function L.ProvidedBy(itemId, price, item, questOf)
    if (tonumber(price) or 0) > 0 or type(item) ~= "table" or type(item.relatedQuests) ~= "table" then return false end
    local any = false
    for _, qid in pairs(item.relatedQuests) do
        local raw = type(qid) == "number" and questOf(qid) or nil
        if type(raw) ~= "table" then return false end
        local gives = raw.sourceItemId == itemId
        for _, v in pairs(type(raw.requiredSourceItems) == "table" and raw.requiredSourceItems or {}) do
            if v == itemId then gives = true end
        end
        if not gives then return false end
        any = true
    end
    return any
end
-- (The bags ask this of every item they look at: the answer is kept for the session.)
L.providedMemo = {}
function L.ProvidedOnly(itemId, price)
    if (tonumber(price) or 0) > 0 then return false end
    local Q = ns.quests
    if not (itemId and Q and Q.QuestieGet and Q.Source and Q:Source()) then return false end
    local memo = L.providedMemo[itemId]
    if memo == nil then
        memo = L.ProvidedBy(itemId, 0, Q:QuestieGet("GetItem", itemId), function(qid) return Q:QuestieGet("GetQuest", qid) end)
        L.providedMemo[itemId] = memo
    end
    return memo
end

function L.For(id, name, price)
    local ids, texts = L.LogNeeds()
    if not ids then return nil end
    if L.Wanted({ id = id, name = name }, ids, texts) then return nil end
    local Q = ns.quests
    local item = Q:QuestieGet("GetItem", id)
    if item ~= nil and type(item.startQuest) == "number" and item.startQuest > 0 then return nil end
    local related = L.Related(id)
    if #related == 0 and not L.scan[id] then
        return "keep", "no quest in your log uses it; Flow is looking through the quest data for one"
    end
    -- Something repeatable hand-ins take (a Blood Shard, 0.35.430): what it buys, and from whom.
    local R = ns.repeatables
    if R and R.ForItem then
        local okU, use = pcall(R.ForItem, id, related, price)
        if okU and use then return "keep", use.text, use end
    end
    -- (26.52.11) The bags' sweep lets go of what Flow kept "to be safe" (L.Advice's opts; the setting in BagSweep.lua).
    local opts
    local BS = ns.bagSweep
    if BS and BS.LetGoQuestItems and BS.LetGoQuestItems() then
        local okA, ah = pcall(function() return ns.auction and ns.auction.Price and ns.auction:Price(id) end)
        opts = { letGo = true, ah = okA and ah or nil, coin = ns.auction and ns.auction.Money or ns.Money }
    end
    local what, why = L.Advice(related, price, UnitLevel and UnitLevel("player") or nil, opts)
    -- (0.35.652) A leftover the auction house pays clearly more for goes there, not to a vendor: "it sold
    -- all of my Shredder operating manuals, and those things I think we're actually selling for almost a gold.
    -- And they just sold for 62 copper each."
    if what == "sell" and ns.auction and ns.auction.Price then
        local okA, ah = pcall(ns.auction.Price, ns.auction, id)
        local ahWhat, ahWhy = L.AuctionInstead(price, okA and ah or nil, why, ns.auction.Money or ns.Money)
        if ahWhat then return ahWhat, ahWhy end
    end
    return what, why
end

-- (0.35.652) Pure: the auction house instead of a vendor, when it pays at least L.AH_TIMES what a vendor does
-- (and something worth the trip). -> "ah", why; or nil
L.AH_TIMES, L.AH_LEAST = 2, 50
function L.AuctionInstead(vendor, ah, why, coin)
    vendor, ah = tonumber(vendor) or 0, tonumber(ah)
    if not ah or ah < L.AH_LEAST or ah < vendor * L.AH_TIMES then return nil end
    local base = (tostring(why or "left over from a quest you've done")):gsub(": sell it$", "")
    return "ah", string.format("%s; about %s each at the auction house, a vendor pays %s", base, coin(ah), coin(vendor))
end

-- The bags' answer: before the plain "quest item: keep" (and before "vendors
-- won't buy it"), so a leftover reads the same there as in Flow Improvements.
-- (0.35.829) Pure: a profession that keeps it outranks "left over": the professions' own rule says.
-- profRule: the "professionMaterial" disposition rule (or nil).
function L.ProfessionKeeps(i, profRule)
    if not (profRule and profRule.check) then return false end
    local ok, v = pcall(profRule.check, i)
    return ok and type(v) == "table" and v.action == "keep" or false
end

ns:Register("disposition", "leftover", { order = 1.5, check = function(i)
    if not i.id then return nil end
    -- (0.35.829) Not of the Quest kind: only an item quests alone gave you (L.ProvidedBy).
    if i.classID ~= 12 then
        local okP, only = pcall(L.ProvidedOnly, i.id, i.sellPrice)
        if not (okP and only) then return nil end
    end
    local ok, what, why, use = pcall(L.For, i.id, i.name, i.sellPrice)
    if not ok or not what then return nil end
    -- (26.52.11) A leftover bought to resell through Flow Trader (2 Shellfish): back on the auction house, as the resale
    -- rule says (until Flow Auctions gives up on it). That rule comes after the plain "quest item: keep".
    -- (26.53.60: a resale deal only, and one Flow Auctions would list: D.ResaleOf.)
    local resale = ns.disposition.ResaleOf and ns.disposition.ResaleOf(i)
    if resale then return resale end
    if what ~= "keep" and L.ProfessionKeeps(i, ns:Get("disposition", "professionMaterial")) then return nil end
    -- (0.35.722) Only a repeatable hand-in uses it now: the blue repeatable mark (QuestIcons.lua).
    local QI = ns.questIcons
    if use and QI then return { action = "keep", reason = why, icon = QI.Repeat(), icons = QI.BagMarks(false, true) } end
    if what == "sell" then return { action = "sell", reason = why } end
    if what == "ah" then return { action = "ah", ahCandidate = true, reason = why } end   -- (0.35.652)
    -- (0.35.661) Done with, and no vendor buys it: kept only until you destroy it. Flow Banker
    -- takes it out of the bank for that, and never puts it back (destroy = true).
    if what == "destroy" then return { action = "keep", destroy = true, reason = why } end
    return { action = "keep", reason = why }
end })
