-------------------------------------------------------------------------------
-- Flow - Nav/TrainTrip.lua
-- Is a trip to your class trainer worth it now, and to which one? (26.52.82)
--
-- "We set our Hearthstone to Undercity, but I don't think that there's a trainer
-- for druids in Undercity. So now I'm being told by Flow Improvements that I need
-- to go do all these class trainers because they got a level, but I can't really
-- do that at Undercity, so it's kind of annoying." Eight yellow rows, one a spell,
-- after every level, with the only trainer Flow considered (the last one used)
-- across the sea.
--
-- Now the spells are one row that opens to the list, and the row says which trainer
-- and how. The trip is weighed (TT.Look, a piece a frame):
--   * every trainer of your class Flow knows and you can use, with the way there as
--     you can really travel it (HearthWhere.lua's travel answers: walks, flights,
--     zeppelins, your travel spells) and the way back to your next step, by your
--     hearthstone too when it's ready by then (its cooldown counts);
--   * less the way you'd go anyway: a trainer beside your road costs next to nothing;
--   * against what waits: TT.EACH minutes for each spell you use in fights or your
--     rotation has (SpellUse.lua), a little for the others, TT.MOST at most; half
--     of it while you save for riding and the training is dear.
-- Worth it: the step is on the route as before, at that trainer. Not worth it: the
-- row is low and quiet ("Thunder Bluff, when you're next there") and the step is an
-- optional one: it joins the route when you pass a trainer anyway.
-- A yes stays a yes (half as much again) so the step doesn't come and go under you.
-- /flow training, and "--- class training" in the diagnostics: every trainer weighed.
-------------------------------------------------------------------------------

local _, ns = ...
local TT = {}
ns.trainTrip = TT

TT.EACH, TT.OTHER, TT.MOST = 180, 30, 900   -- seconds a trip may cost for each spell you use, each other one, and in all
TT.STICK = 1.5         -- a trip that was worth it stays so up to this much over
TT.TALK = 20           -- seconds at the trainer
TT.DEAR = 0.1          -- of what you still need for riding: training over this share is dear
TT.HERE = 120          -- seconds out of your way or less: say "while you're here"
TT.KEEP, TT.MOVED = 120, 500   -- seconds an answer is kept, and yards you may move meanwhile
TT.DETOUR = 400        -- yards an optional step at a trainer may add, at least
TT.STARTER = 10        -- a trainer this many levels under you may teach only a beginner's spells

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: the seconds a trip may cost. n: spells you use; others: the rest; dear: money's tight for it
function TT.Allowed(n, others, dear)
    return math.min(TT.MOST, n * TT.EACH + others * TT.OTHER) * (dear and 0.5 or 1)
end
-- Pure: the spells your money reaches, those you use first and the cheapest first. uses: { { cost, matters } };
-- have: copper (nil: not known, all of them). -> how many you use, how many others, the price of those you use
function TT.Payable(uses, have)
    local list = {}
    for i, u in ipairs(uses) do list[i] = u end
    table.sort(list, function(a, b)
        if a.matters ~= b.matters then return a.matters end
        return (a.cost or 0) < (b.cost or 0)
    end)
    local n, others, price, left = 0, 0, 0, have or math.huge
    for _, u in ipairs(list) do
        local c = u.cost or 0
        if c <= left then
            left = left - c
            if u.matters then n, price = n + 1, price + c else others = others + 1 end
        end
    end
    return n, others, price
end
-- Pure: what training asks against what's still to save. price: copper; need: copper still needed (nil: not saving)
function TT.Dear(price, need) return need ~= nil and need > 0 and price > need * TT.DEAR end

-- Pure: the best way to and from one trainer. Seconds throughout; nil: no such way.
--   o = { go (by road, flight, sea), goCast = { { sec, name } } (a travel spell first, then on), goHome (from your
--         inn on), back (to your next step), backCast = { { sec, name } }, backHome (from your inn), left (your
--         hearthstone's cooldown), cast, straight (the way you'd go without training) }
-- -> { sec = out of your way, go, by, back, backBy = "hearth" | a spell | nil }, or nil
function TT.Round(o)
    local go, by = o.go, nil
    for _, c in ipairs(o.goCast or {}) do
        if c.sec and (not go or c.sec < go) then go, by = c.sec, c.name end
    end
    local home = o.left and o.goHome and (o.left + o.cast + o.goHome) or nil
    if home and (not go or home < go) then go, by = home, "hearth" end
    if not go then return nil end
    local back, backBy = o.back, nil
    for _, c in ipairs(o.backCast or {}) do
        if c.sec and (not back or c.sec < back) then back, backBy = c.sec, c.name end
    end
    if by ~= "hearth" and o.left and o.backHome then
        local h = math.max(0, o.left - go - TT.TALK) + o.cast + o.backHome
        if not back or h < back then back, backBy = h, "hearth" end
    end
    if not back then return nil end
    return { sec = math.max(0, go + TT.TALK + back - (o.straight or 0)), go = go, by = by, back = back, backBy = backBy }
end

-- Pure: worth it? list: { { place, now = TT.Round, ready = the same with the hearthstone ready } }; allowed: seconds;
-- was: it was a trip for the same spells last time.
-- -> "trip" | "hearth" (once the hearthstone is ready) | "pass", the entry
function TT.Judge(list, allowed, was)
    local function best(field)
        local e
        for _, x in ipairs(list or {}) do if x[field] and (not e or x[field].sec < e[field].sec) then e = x end end
        return e
    end
    local now, ready = best("now"), best("ready")
    if now and allowed > 0 and now.now.sec <= allowed * (was and TT.STICK or 1) then return "trip", now end
    if ready and allowed > 0 and ready.ready.sec <= allowed then return "hearth", ready end
    return "pass", now or ready or (list or {})[1]
end

local function mins(sec) return string.format("%d min", math.max(1, math.floor(sec / 60 + 0.5))) end
TT.Mins = mins
-- Pure: "Teleport: Moonglade, then your hearthstone back"; nil: nothing worth a word
function TT.How(r)
    if not r then return nil end
    local there = r.by == "hearth" and "your hearthstone" or r.by
    local back = r.backBy == "hearth" and "your hearthstone" or r.backBy
    if there and back then return there .. " there, " .. back .. " back" end
    return there or (back and back .. " back") or nil
end
-- Pure: where and when, after "...at your class trainer". v: { state, place, r = the round trip, left }
function TT.Where(v)
    if not (v and v.place) then return "" end
    if v.state == "trip" then
        if v.r.sec <= TT.HERE and not TT.How(v.r) then return ": " .. v.place .. ", on your way" end
        local how = TT.How(v.r)
        return string.format(": %s and back in about %s%s", v.place, mins(v.r.sec), how and (" (" .. how .. ")") or "")
    end
    if v.state == "hearth" then return string.format(": %s, once your hearthstone is ready (%s)", v.place, mins(v.left or 0)) end
    return ": " .. v.place .. ", when you're next there"
end

-- Pure: the one row for the spells. items: the "trainer" advisor's rows that can be trained now ({ text, name, cost });
-- useOf(name) -> "fights" | "keys" | "bars" | nil; v: the verdict (nil: not weighed yet); money(copper) -> words;
-- have: your copper; had(name): you have a rank of it. -> the row, with sub = the rows it opens to
function TT.Row(items, useOf, v, money, have, had)
    local sub, total, unknown, matter, names = {}, 0, false, 0, {}
    for _, it in ipairs(items) do
        local use = it.name and useOf(it.name) or nil
        if ns.spellUse.MATTERS[use or ""] then matter = matter + 1 end
        if it.cost then total = total + it.cost else unknown = true end
        names[#names + 1] = tostring(it.name or it.text)
        local words = use == "fights" and "you use it in fights" or use == "keys" and "one of your presses" or use == "bars" and "on your bars"
            or (had and it.name and not had(it.name)) and "new" or nil
        sub[#sub + 1] = { text = it.text, importance = it.importance, improves = it.improves, goalKey = it.goalKey, cost = it.cost, source = it.source,
            short = tostring(it.name or it.text) .. (it.cost and (", " .. money(it.cost)) or "") .. (words and (": " .. words) or ""),
            rank = ns.spellUse.MATTERS[use or ""] and 2 or (use and 1 or 0) }
    end
    table.sort(sub, function(a, b) if a.rank ~= b.rank then return a.rank > b.rank end return a.short < b.short end)
    table.sort(names)
    local n = #items
    local text = n == 1 and ("1 spell to train at your class trainer (" .. names[1] .. ")") or (n .. " spells to train at your class trainer")
    if total > 0 then
        text = text .. (unknown and ", at least " or ", about ") .. money(total) .. ((have and have < total) and " (more than you carry)" or "")
    end
    local trip = v and v.state == "trip"
    local tips = {}
    if matter > 0 then tips[1] = string.format("%d of them you use in fights or your rotation presses.", matter)
    else tips[1] = "None of them is one you use in fights." end
    if v and v.state == "pass" and v.r then
        tips[2] = string.format("Not worth a trip of its own: about %s out of your way. It joins your route when you pass a trainer.", mins(v.r.sec))
    elseif v and v.state == "hearth" and v.r then
        tips[2] = string.format("With your hearthstone ready it's about %s out of your way (%s).", mins(v.r.sec), TT.How(v.r) or "there and back")
    elseif trip and v.r then
        tips[2] = string.format("About %s out of your way, worth it for these.", mins(v.r.sec))
    end
    return { importance = trip and (matter > 0 and 80 or 60) or (v and v.state == "hearth" and 45 or 30),
        text = text .. TT.Where(v), improves = { "Spells" }, goalKey = "train:class", tips = tips, sub = sub, source = "trainer",
        away = not trip or nil,   -- (Leaving.lua: nothing to do about it in the zone you're leaving)
        hideAs = "class training: " .. table.concat(names, ", ") }   -- (hidden until there's another spell to train)
end

-- Pure: what a spell is to you, for the diagnostics: one you've never had can't be "not used".
function TT.UseWords(use, had) return use or (had and "not used" or "new: you've never had it") end

-- Pure: a trainer's name kept? his: his level (nil: not known); mine: yours; last: the one you trained with last.
-- "Gart Mistrunner" in Camp Narache teaches a beginner's spells: nowhere to send a level 38.
function TT.Teaches(his, mine, last) return last or not his or his + TT.STARTER >= (mine or 1) end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------
local function spotOf(pt)
    local N = ns.nav
    if not (N and pt and pt.map and pt.x) then return nil end
    local ok, cont, wx, wy = pcall(N.ToWorld, N, pt.map, pt.x, pt.y)
    return ok and cont ~= nil and wx and { cont = cont, wx = wx, wy = wy, map = pt.map, x = pt.x, y = pt.y } or nil
end
local function placeOf(map)
    local N = ns.nav
    local zone = N.ZoneOf(map)
    return zone and N.ZoneNameOf(zone) or nil, zone
end

-- The trainers of your class you can use: { { name, points, spot, place, zone } }. Kept a while: a name can take the
-- quest data a moment.
TT.LIST_KEEP = 600
local known, knownAt, knownFor
function TT.Trainers(pause)
    local _, class = UnitClass("player")
    local last = ns.db.trainer and ns.db.trainer.npc
    local mine = UnitLevel("player") or 1
    local key = tostring(last) .. ":" .. mine
    if known and knownFor == key and GetTime() - knownAt < TT.LIST_KEEP then return known end
    local P, Q = ns.places, ns.quests
    local names, has = P:TrainersFor("class:" .. class), {}
    for _, n in ipairs(names) do has[n] = true end
    if last and not has[last] then table.insert(names, 1, last) end
    local okF, found = pcall(function() return Q.NPCsByName and Q:NPCsByName(names) end)
    local looked = okF and type(found) == "table"   -- (nil: the quest data's NPCs are still being looked through)
    found = looked and found or {}
    local out = {}
    for _, n in ipairs(names) do
        local id = type(found[n]) == "table" and found[n].id or nil
        local okN, npc = pcall(function() return id and Q.QuestieGet and Q:QuestieGet("GetNPC", id) or nil end)
        local his = okN and type(npc) == "table" and tonumber(npc.maxLevel or npc.minLevel) or nil
        if TT.Teaches(his, mine, n == last) then
            local ok, pts = pcall(P.Points, P, n)
            for _, pt in ipairs(ok and pts or {}) do
                local spot = spotOf(pt)
                if spot then
                    local place, zone = placeOf(pt.map)
                    out[#out + 1] = { name = n, points = pts, spot = spot, place = place or n, zone = zone, level = his }
                    break
                end
            end
        end
        if pause then pause() end
    end
    known, knownAt, knownFor = out, looked and GetTime() or GetTime() - TT.LIST_KEEP + 20, key
    return out
end

function TT.Money() return GetMoney and tonumber(ns.api.Safe(GetMoney())) or nil end
-- What can be trained now, one row a spell (the "trainer" advisor's own).
function TT.Items()
    local out = {}
    local ok, items = pcall(ns:Get("advisor", "trainer").check)
    for _, it in ipairs(ok and items or {}) do
        if it.goalKey == "train:class" and not it.waitsFor then out[#out + 1] = it end
    end
    return out
end
function TT.Had(name) return ns.rotation:Knows(name) and true or false end
local function sigOf(items)
    local names = {}
    for _, it in ipairs(items) do names[#names + 1] = tostring(it.name or it.text) end
    table.sort(names)
    return table.concat(names, ",")
end

-- How many of them your money reaches.
function TT.Count(items)
    local uses = {}
    for i, it in ipairs(items) do uses[i] = { cost = it.cost, matters = false } end
    return (select(2, TT.Payable(uses, TT.Money())))
end

-- Where you go next: the first step of the route that isn't this one, else where you stand.
local function nextSpot(me)
    for _, s in ipairs(ns.nav.plan or {}) do
        local pt = s.point
        if pt and pt.wx and pt.cont ~= nil and s.goal and s.goal.key ~= "train:class" and not (s.round or s.goal.toCont or s.goal.cast or s.goal.key == ns.roundTrip.GO) then
            return { cont = pt.cont, wx = pt.wx, wy = pt.wy, map = pt.map }, s.goal.key
        end
    end
    return { cont = me.cont, wx = me.wx, wy = me.wy, map = me.map }, "here"
end

-- Weigh them. -> { state, name, points, place, r, left, sig, allowed, matter, list, me, at }
function TT.Look(pause)
    local N, W, C, T, H = ns.nav, ns.hearthWhere, ns.crossings, ns.transit, ns.hearth
    local items = TT.Items()
    local me = N and N.PlayerPos and N:PlayerPos()
    if #items == 0 or not (me and me.wx and me.cont ~= nil and W and C and T) then return nil end
    local uses = {}
    for i, it in ipairs(items) do uses[i] = { cost = it.cost, matters = ns.spellUse.MATTERS[it.name and ns.spellUse.Of(it.name) or ""] and true or false } end
    local matter, others, price = TT.Payable(uses, TT.Money())
    local saving
    if ns.sellNotWear and ns.sellNotWear.Saving() then
        local ok, need = pcall(function() return ns.mounts.Price(ns.db.mount and ns.db.mount.riding) - (GetMoney() or 0) end)
        saving = ok and tonumber(need) or nil
    end
    local out = { sig = sigOf(items), at = GetTime(), matter = matter, n = #items, list = {}, me = { cont = me.cont, wx = me.wx, wy = me.wy, map = me.map } }
    out.allowed = TT.Allowed(matter, others, TT.Dear(price, saving))
    if pause then pause() end
    local speed = N.TravelSpeed()
    local cast = T.CAST + T.LOAD
    local yards = W.CostFn(C.OnwardFn(), C.List(), nil, W.RIDE * speed, cast * speed)
    local function sec(a, b)
        local yd = a and b and yards(a, b)
        if pause then pause() end
        return yd and yd / speed or nil
    end
    local lands = {}
    local okS, mine = pcall(function() return ns.travelSpells.Mine() end)
    for _, s in ipairs(okS and mine or {}) do
        local spot = spotOf({ map = s.map, x = 0.5, y = 0.5 })
        if spot then lands[#lands + 1] = { name = s.name, spot = spot } end
    end
    local home = spotOf((H:BindPoint()))
    local left = home and H:CooldownLeft() or nil
    out.left = left
    local dest, destKey = nextSpot(out.me)
    out.dest = destKey
    local straight = destKey ~= "here" and sec(out.me, dest) or 0
    local backHome = home and sec(home, dest) or nil
    for _, tr in ipairs(TT.Trainers(pause)) do
        local o = { go = sec(out.me, tr.spot), goCast = {}, backCast = {}, cast = cast, straight = straight, left = left, backHome = backHome,
                    back = sec(tr.spot, dest), goHome = home and sec(home, tr.spot) or nil }
        for _, l in ipairs(lands) do
            local a, b = sec(l.spot, tr.spot), sec(l.spot, dest)
            if a then o.goCast[#o.goCast + 1] = { name = l.name, sec = cast + a } end
            if b then o.backCast[#o.backCast + 1] = { name = l.name, sec = cast + b } end
        end
        local e = { name = tr.name, points = tr.points, place = tr.place, now = TT.Round(o) }
        if left and left > 0 then o.left = 0; e.ready = TT.Round(o) end
        out.list[#out.list + 1] = e
    end
    local kept = ns.db.trainer.trip
    local was = type(kept) == "table" and kept.state == "trip"   -- (also when a level brought more to train on the way)
    local state, e = TT.Judge(out.list, out.allowed, was)
    -- (The arrow's own step isn't taken from under you.)
    local first = N.plan and N.plan[1] and N.plan[1].goal
    if was and kept.sig == out.sig and state ~= "trip" and first and (first.key == "train:class" or first.key == ns.roundTrip.GO) then
        for _, x in ipairs(out.list) do if x.name == kept.name and x.now then state, e, out.held = "trip", x, true end end
    end
    out.state = state
    if e then out.name, out.points, out.place, out.r = e.name, e.points, e.place, state == "hearth" and e.ready or e.now or e.ready end
    return out
end

-- Pure: is an answer still good? sig: the spells now; me: where you are; now: seconds
function TT.Fresh(v, sig, me, now)
    if not (v and v.sig == sig and me and v.me.cont == me.cont) then return false end
    return now - v.at < TT.KEEP and ns.api.Dist(v.me.wx, v.me.wy, me.wx, me.wy) <= TT.MOVED
end
-- The answer kept, for these spells; a new one is worked out behind it when it's old (a piece a frame, never in a fight).
local running
function TT.Now(items)
    local sig = sigOf(items or TT.Items())
    local me = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    if not running and sig ~= "" and not (ns.tests and ns.tests.running) and not TT.Fresh(TT.now, sig, me, GetTime())
        and GetTime() - (TT.triedAt or -100) >= 5 then
        TT.triedAt = GetTime()
        running = ns.nav.Sliced(TT.Look, 3)
        local function step()
            if InCombatLockdown() then C_Timer.After(3, step) return end
            local ok, done, v = pcall(running)
            if ok and not done then C_Timer.After(0, step) return end
            running = nil
            if not ok then TT.err = tostring(done) return end
            if v then TT.Take(v) end
        end
        C_Timer.After(0, step)
    end
    local v = TT.now
    if v and v.sig == sig then return v end
    -- (Just after a reload: what it said last time, so the step doesn't change with the login.)
    local kept = ns.db.trainer and ns.db.trainer.trip
    -- (Or the list just changed, a level on the way there: the trip stands until it's weighed again, a moment.)
    if type(kept) == "table" and sig ~= "" and kept.state == "trip" then return { sig = sig, state = "trip", name = kept.name, place = kept.place, r = { sec = kept.sec or 600, by = kept.by, backBy = kept.backBy }, old = true } end
    return nil
end
function TT.Take(v)
    local old = TT.now
    TT.now, TT.err = v, nil
    ns.db.trainer.trip = { sig = v.sig, state = v.state, name = v.name, place = v.place, sec = v.r and v.r.sec, by = v.r and v.r.by, backBy = v.r and v.r.backBy }
    if not old or old.sig ~= v.sig or old.state ~= v.state or old.name ~= v.name then
        ns:Log("trainer", string.format("%d spell(s) to train, %d you use: %s %s, about %s out of your way of %s allowed", v.n, v.matter, v.state,
            tostring(v.place), v.r and mins(v.r.sec) or "?", mins(v.allowed)))
        ns.nav.RequestCollect("the trip to your class trainer was weighed")
        if ns.advisor and ns.advisor.Schedule then ns.advisor.Schedule() end
    end
end

-- The rows Flow Improvements shows for the "trainer" advisor: the spells you can train as one, the rest as they are.
-- hidden(item): one you hid on its own stays its own row, under Hidden.
function TT.Rows(items, hidden)
    local out, train, all = {}, {}, {}
    for _, it in ipairs(items or {}) do
        local mine = it.goalKey == "train:class" and not it.waitsFor
        if mine then all[#all + 1] = it end
        if mine and not (hidden and hidden(it)) then train[#train + 1] = it else out[#out + 1] = it end
    end
    if #train > 0 then
        out[#out + 1] = TT.Row(train, ns.spellUse.Of, TT.Now(all), ns.auction and ns.auction.Money or ns.Money, TT.Money(), TT.Had)
    end
    return out
end

-- The step (Goals.lua's errands): where, and whether it's a trip of its own.
-- -> { names, points, trip = true or nil, round (goal.roundTrip: RoundTrip.lua), detour, line }, or nil when no trainer of yours has a place Flow knows
function TT.Step()
    local list = TT.Trainers()
    if #list == 0 then return nil end
    local v = TT.Now()
    local out = { names = {}, points = {} }
    -- (26.53.9) On the trip already: it stays that trainer, whatever the weighing says from over there.
    local held = ns.roundTrip.Held("train:class")
    if held and held.name then v = { state = "trip", name = held.name, r = { sec = 0 }, old = true } end
    local trip = v and v.state == "trip"
    for _, tr in ipairs(list) do
        if not trip or tr.name == v.name then
            out.names[#out.names + 1] = tr.name
            for _, pt in ipairs(tr.points) do out.points[#out.points + 1] = pt end
        end
    end
    if #out.points == 0 then trip = false; for _, tr in ipairs(list) do out.names[#out.names + 1] = tr.name; for _, pt in ipairs(tr.points) do out.points[#out.points + 1] = pt end end end
    if trip then
        out.trip = true
        local items = TT.Items()
        out.round = { by = v.r.by, backBy = v.r.backBy, sec = v.r.sec, what = "to train", name = v.name, place = v.place, sig = sigOf(items), count = TT.Count(items) }
        out.line = not v.old and string.format("About %s out of your way%s.", mins(v.r.sec), TT.How(v.r) and (": " .. TT.How(v.r)) or "") or nil
    else
        out.detour = math.max(TT.DETOUR, math.min(1500, (v and v.allowed or 0) * 0.25 * ns.nav.TravelSpeed()))
        out.line = "Not worth a trip of its own right now: it's on your route when you pass a trainer."
    end
    return out
end

-- Pure: the line for an inn you may make your home. city: its name; class: "druid"; places: where your trainers are
function TT.CityLine(city, class, places)
    local where = {}
    for i = 1, math.min(2, #places) do where[i] = places[i] end
    return string.format("%s has no %s trainer%s.", city, class, #where > 0 and (": yours are in " .. table.concat(where, " and ")) or "")
end
-- nil: it has one, it's no city, or Flow can't tell (no quest data to list the trainers).
function TT.InnLine(inn, map)
    if not (inn and inn.city and map) then return nil end
    local Q = ns.quests
    if not (Q and Q.QuestieDB and Q.QuestieDB()) then return nil end
    local list = TT.Trainers()
    if #list == 0 then return nil end
    local zone = ns.nav.ZoneOf(map)
    local places, seen = {}, {}
    for _, tr in ipairs(list) do
        if tr.zone == zone then return nil end
        if tr.place and not seen[tr.place] then seen[tr.place] = true; places[#places + 1] = tr.place end
    end
    return TT.CityLine(inn.town, tostring((UnitClass("player"))):lower(), places)
end

-- (A new level's words in chat, Trainer.lua.) Pure: how many spells or ranks come at this level.
function TT.NewAt(level, services)
    local n = 0
    for _, s in ipairs(services or {}) do if s.level == level and s.category ~= "used" then n = n + 1 end end
    return n
end

function TT.Lines()
    local items = TT.Items()
    local v = TT.Now(items)
    local out = { string.format("Flow: class training: %d spell(s) to train; %s%s", #items,
        v and string.format("%s, %s (%s)%s", tostring(v.state), tostring(v.name), tostring(v.place), v.old and ", from last time" or "") or "not weighed yet",
        TT.err and ("; error: " .. TT.err) or "") }
    -- (26.53.9) Worth a trip: is it on the route, and if not, why?
    if v and v.state == "trip" then out[#out + 1] = "  the trip: " .. ns.roundTrip.Line("train:class") end
    if v and v.list then
        out[#out + 1] = string.format("  %d you use; a trip may cost %s; hearthstone: %s; back to: %s%s", v.matter, mins(v.allowed),
            v.left and mins(v.left) .. " left" or "not usable", tostring(v.dest), v.held and "; held: it's the step you're on" or "")
        for _, e in ipairs(v.list) do
            local function r(x) return x and string.format("%s out of your way (there %s%s, back %s%s)", mins(x.sec), mins(x.go), x.by and (" by " .. x.by) or "",
                mins(x.back), x.backBy and (" by " .. x.backBy) or "") or "no way known" end
            out[#out + 1] = string.format("  %s, %s: %s%s", e.name, tostring(e.place), r(e.now), e.ready and ("; with the hearthstone ready " .. r(e.ready)) or "")
        end
    end
    for _, it in ipairs(items) do
        out[#out + 1] = string.format("    %s, %s: %s", tostring(it.name or it.text), it.cost and ns.Money(it.cost) or "price not seen", TT.UseWords(it.name and ns.spellUse.Of(it.name), it.name and TT.Had(it.name)))
    end
    return out
end
ns.commands.training = function()
    for i, l in ipairs(TT.Lines()) do if i == 1 then ns:Print(l) else print(l) end end
end
