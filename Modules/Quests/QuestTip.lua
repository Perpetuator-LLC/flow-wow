-------------------------------------------------------------------------------
-- Flow - Quests/QuestTip.lua
-- Every step of a quest, from who gives it to who takes it, wherever a quest is pointed at (26.53.140).
--
-- "It would've helped if I could hover over the wow quests and see the flow objectives and steps for that quest (all of
-- them to complete it, start, all objectives, turn in". A Craftsman's Writ was taken at the Crossroads, and only after
-- that did it turn out to be handed in in Ashenvale.
--
-- T.Lines is the one answer, a line a step:
--     Start: Gazlowe, Ratchet  done
--     0/5 Lesser Mana Potion: to buy, about 10s for 5  next, step 4
--     Hand in: Ash'alari, Ashenvale, 2100 yd  step 5
-- With Ctrl: map spots, other zones, the whole reason one isn't on the route, XP and money. What isn't known is said to be
-- unknown. Your level holds steps off the route, never out of here.
--
-- Where: a small tooltip of Flow's own beside the game's, on the game's quest list and on its objective tracker; the line over
-- a quest that's offered (AcceptBar.lua); Flow Quest Log's panel, Flow Quest Line's rows, and a step's tooltip with Ctrl.
--
-- The game's side is only listened to: once its own tooltip is up it says so to anyone who asked (EventRegistry:
-- "QuestMapLogTitleButton.OnEnter", "OnQuestBlockHeader.OnEnter"; read in its own source for this client, 1.60.1), and calls
-- each listener apart from its own code. Nothing is written to its frames or its tooltip, and none of its quest map's
-- functions are called: Flow's tooltip is filled, placed and hidden by Flow alone, so it works in a fight.
--
-- Made when you point, from the quest data, your log and the route as it's planned. Nothing is planned for it.
-------------------------------------------------------------------------------

local _, ns = ...
local T = {}
ns.questTip = T

T.OBJECTIVES = 6     -- objectives named without Ctrl; T.MOST with it
T.MOST = 12
T.LINE = 96          -- letters a line has at most (without Ctrl)
T.WIDE = 78          -- letters of a line with its distance at the right edge, in a tooltip with Ctrl; T.NARROW without (TipWidth.lua).
T.NARROW = 50        -- A longer one is written as a sentence, which wraps: the game never wraps a line of two halves
T.BRIEF = 3          -- steps named in a step's overview
T.SPOTS = 12         -- spots looked at for the nearest one
T.KEEP = 1           -- seconds an answer is kept: pointing at a step's tooltip asks more than once
T.HEAD = "Flow's steps"
T.UNKNOWN = "Flow doesn't know where"
T.READING = "Flow's quest data is still being read: point again in a moment."

local function safe(x) return ns.api.Safe(x) end
local function text(s) s = safe(s) return type(s) == "string" and s:find("%S") and s or nil end

-------------------------------------------------------------------------------
-- What it asks (the tests hand in their own)
-------------------------------------------------------------------------------
T.env = {}
local E = T.env
function E.entry(id) return ns.questText.env.entry(id) end
function E.done(id) return ns.quests:IsCompleted(id) and true or false end
function E.held(entry) return (ns.questHeld.Of(entry)) end
-- The game's own objectives of a quest that isn't in your log (none until it has them; never asked for here).
function E.objectives(id)
    local ok, list = pcall(ns.stepTip.Objectives, id)
    return ok and type(list) == "table" and list or {}
end
function E.data(what, id) return ns.quests:QuestieGet(what, id) end
function E.reading() return QuestieLoader ~= nil and not ns.quests:Source() end
function E.learned(id, which) return ns.learnedSpots.Points(id, which) end
function E.step(id, which) return ns.questSteps.Of(id, which) end
-- (26.53.258) The steps that aren't an objective's: what it needs first, and what comes out of your bank for that.
function E.needs(id)
    local out, mine = {}, id .. ":"
    for _, list in ipairs({ ns.nav:Goals() or {}, ns.nav.blockedGoals or {} }) do
        for _, g in ipairs(list) do
            local rest = type(g.key) == "string" and g.key:sub(1, #mine) == mine and g.key:sub(#mine + 1)
            if rest and (rest == "bank" or rest:find("^item:%d+$")) then out[#out + 1] = g end
        end
    end
    table.sort(out, function(a, b) return a.key < b.key end)
    return out
end
function E.price(id) return ns.writs.Price(id) end
function E.maker(id) return (ns.keepCorner.MadeBy(id, ns.db.crafting)) end
function E.pos() return ns.nav:PlayerPos() end
function E.world(map, x, y) return ns.nav:ToWorld(map, x, y) end
function E.zone(map) return ns.nav.ZoneNameOf(ns.nav.ZoneOf(map)) end
function E.area(area) return ns.quests:ZoneName(area) end
function E.points(tables, map) return (ns.quests.SpreadPoints(tables, T.SPOTS, { map = map })) end
function E.why(id)
    local reason = ns.offRoute.Why(id)
    return reason and reason.words, reason and ns.offRoute.Words(reason)
end
-- How long that is as you travel now, straight ("~3m 10s", with a space in front; "": not known).
function E.walk(yards) return ns.nav.TravelSuffix(yards) end
-- -> XP, is it exact, money
function E.pays(id, level, inLog)
    local xp, exact = ns.xpValue.Worth(id, level, tonumber(safe(UnitLevel("player"))) or 1, inLog)
    local ok, money = pcall(GetQuestLogRewardMoney or error, id)
    return xp, exact, ok and tonumber(safe(money)) or nil
end
-- The quest on the page of the game's quest window, before you take it -> id, who offers it
function E.offered()
    local f = QuestFrameDetailPanel
    if not (f and f:IsShown() and GetQuestID) then return nil end
    local id = tonumber(safe(GetQuestID()))
    if not id or id <= 0 then return nil end
    local npc = safe(UnitExists("npc")) and not safe(UnitIsPlayer("npc")) and text(UnitName("npc")) or nil
    return id, npc
end

-------------------------------------------------------------------------------
-- Where a thing is
-------------------------------------------------------------------------------

-- Pure but for env: the nearest spot of these things to you, and its zone.
-- list: { { name, spawns } }; points: spots known already (the route's, or learned). -> { zone, others (zones too), map, x, y, yards, cont } or nil
function T.Where(list, points, env)
    local tables, p = {}, env.pos()
    for _, th in ipairs(list or {}) do if type(th.spawns) == "table" then tables[#tables + 1] = th.spawns end end
    local pts = points and #points > 0 and points or env.points(tables, p and p.map) or {}
    local best, names, seen = nil, {}, {}
    for _, pt in ipairs(pts) do
        local cont, wx, wy = pt.cont, pt.wx, pt.wy
        if not wx then cont, wx, wy = env.world(pt.map, pt.x, pt.y) end
        local yards = p and p.wx and wx and cont == p.cont and math.sqrt((wx - p.wx) ^ 2 + (wy - p.wy) ^ 2) or nil
        local zone = env.zone(pt.map)
        if zone and not seen[zone] then seen[zone] = true; names[#names + 1] = zone end
        -- (One on your continent before one that isn't, then the nearest.)
        if not best or (yards and (not best.yards or yards < best.yards)) then
            best = { zone = zone, map = pt.map, x = pt.x, y = pt.y, yards = yards, cont = cont, away = p ~= nil and cont ~= nil and cont ~= p.cont }
        end
    end
    -- (No map for it, a dungeon: the place's own name, when there's one only.)
    if not best then
        local area, n
        for _, s in ipairs(tables) do for a in pairs(s) do if a ~= area then area, n = a, (n or 0) + 1 end end end
        if n == 1 then return { zone = env.area(area), others = {} } end
        return nil
    end
    best.others = {}
    for _, z in ipairs(names) do if z ~= best.zone then best.others[#best.others + 1] = z end end
    return best
end

local function things(env, npcs, objects)
    local out = {}
    for _, k in ipairs({ { "GetNPC", npcs }, { "GetObject", objects } }) do
        for i, id in ipairs(type(k[2]) == "table" and k[2] or {}) do
            if i > 4 then break end   -- (dozens drop some things: the first few say where)
            local d = env.data(k[1], id)
            if d then out[#out + 1] = { name = d.name, spawns = d.spawns } end
        end
    end
    local n = math.max(#out, #(type(npcs) == "table" and npcs or {}) + #(type(objects) == "table" and objects or {}))
    return out, n
end
-- "Raptor", "Raptor or Bloodtalon", "Raptor or others"
local function names(list, n)
    local a, b = list[1] and list[1].name, list[2] and list[2].name
    if not a then return nil end
    if n <= 1 or (n == 2 and a == b) then return a end
    return a .. (n == 2 and b and (" or " .. b) or " or others")
end
-- Who or what, and where, in one piece: "Gazlowe, Ratchet"
local function at(who, where)
    local zone = where and where.zone
    if who and zone then return who .. ", " .. zone end
    return who and (who .. (where and "" or ", " .. T.UNKNOWN)) or zone
end

-------------------------------------------------------------------------------
-- The steps
-------------------------------------------------------------------------------

-- What you'd do for objective i, and where. -> say, where, more (a line for Ctrl)
local function doing(env, raw, id, i, left)
    local od = raw and raw.ObjectiveData and raw.ObjectiveData[i]
    local learned = env.learned(id, i)
    if type(od) == "table" and od.Type == "item" and od.Id then
        for _, it in ipairs(raw.Starts and raw.Starts.Item or {}) do if it == od.Id then return "you have it once you take the quest" end end
        local item = env.data("GetItem", od.Id)
        local from, n = things(env, item and item.npcDrops, item and item.objectDrops)
        if #from > 0 then
            local where = T.Where(from, learned, env)
            return "from " .. (at(names(from, n), where) or "?"), where
        end
        local prof, each = env.maker(od.Id), tonumber(env.price(od.Id))
        local buy = each and string.format("%sbuy, about %s%s", prof and "" or "to ", ns.Money(each * left), left > 1 and (" for " .. left) or "") or nil
        if prof then return "make it with " .. prof .. (buy and (", or " .. buy) or "") end
        if buy then return buy, nil, "The price Flow last saw." end
        local where = learned and T.Where(nil, learned, env)
        if where then return "in " .. tostring(where.zone), where end
        return T.UNKNOWN .. " to get it, and has seen none for sale"
    end
    local list, n = {}, 0
    if type(od) == "table" then
        if od.Type == "monster" then list, n = things(env, { od.Id })
        elseif od.Type == "killcredit" then list, n = things(env, ns.quests.ActedOn(od))
        elseif od.Type == "object" then list, n = things(env, nil, { od.Id })
        elseif od.Type == "event" and type(od.Coordinates) == "table" then list, n = { { spawns = od.Coordinates } }, 1 end
    end
    local where = T.Where(list, #list == 0 and learned or nil, env)
    return at(names(list, n), where) or T.UNKNOWN, where
end
-- An objective's own words where the game gave none.
local function nameOf(env, raw, i)
    local od = raw.ObjectiveData[i]
    if text(od.Text) then return od.Text end
    if od.Type == "item" and od.Id then
        local item = env.data("GetItem", od.Id)
        return item and item.name or ns.itemName.InStep(od.Id, true)
    end
    local list, n = things(env, od.Type == "monster" and { od.Id } or od.Type == "killcredit" and ns.quests.ActedOn(od) or nil, od.Type == "object" and { od.Id } or nil)
    return names(list, n) or "Objective " .. i
end

-- A step's own words where it isn't an objective: "Get Witherbark Skull", "Take 1 Nimboya's Pike out of your bank".
local function stepName(g)
    local s = ns.stepTip.Do(g)
    if g.key:find(":bank$") then return s:match("^(.-): ") or s end
    return g.target and s == g.target and "Get " .. s or s
end

-- Everything about a quest, a row a step. o: { giver (who offers it now) }
-- -> { inLog, done, rows = { { kind = "start"|"need"|"do"|"end", i (its objective), name, say, where, done, held, step, next, more } }, why, whole }
function T.Of(id, o, env)
    env, o = env or T.env, o or {}
    local raw = env.data("GetQuest", id)
    local entry = env.entry(id)
    local v = { id = id, inLog = entry ~= nil, rows = {}, level = entry and entry.level or raw and raw.level }
    v.done = not entry and env.done(id)
    if not raw and env.reading() then v.reading = true end
    local function add(r) v.rows[#v.rows + 1] = r return r end
    -- Who gives it.
    local starts = raw and type(raw.Starts) == "table" and raw.Starts or {}
    local givers, nG = things(env, starts.NPC, starts.GameObject)
    local first = add({ kind = "start", name = "Start", done = entry ~= nil or v.done })
    local giver = o.giver or names(givers, nG)
    if o.giver then first.say = "here, from " .. o.giver
    elseif giver then
        first.where = T.Where(givers, nil, env)
        first.say = at(giver, first.where)
    elseif starts.Item and starts.Item[1] then
        local item = env.data("GetItem", starts.Item[1])
        first.say = "from " .. (item and item.name or "an item you find")
    elseif not first.done then first.say = T.UNKNOWN end
    if not first.done then first.step = env.step(id, "pickup") end
    -- What it asks.
    local objs = entry and entry.objectives or env.objectives(id)
    local held = entry and env.held(entry) or {}
    local ready = entry and entry.complete or false
    local banked = false   -- (an objective's own thing is in the bank: its row has that step)
    for _, how in pairs(held) do banked = banked or how == "bank" end
    for _, g in ipairs(entry and not ready and env.needs and env.needs(id) or {}) do
        if not (banked and g.key:find(":bank$")) then
            local where = T.Where(nil, g.points, env)
            add({ kind = "need", name = stepName(g), where = where, say = where and where.zone, step = env.step(id, g.key:match("^%d+:(.+)$")) })
        end
    end
    for i = 1, math.max(#objs, not entry and raw and type(raw.ObjectiveData) == "table" and #raw.ObjectiveData or 0) do
        local ob = objs[i]
        local said = ob and text(ob.text)
        local r = add({ kind = "do", i = i, name = said or raw and raw.ObjectiveData and raw.ObjectiveData[i] and nameOf(env, raw, i) or "Objective " .. i, counted = said ~= nil })
        r.done = v.done or ready or ob ~= nil and entry ~= nil and safe(ob.finished) == true
        if held[i] then r.held, r.say = true, "you have it, " .. ns.questHeld.WORDS[held[i]]
            if held[i] == "bank" then r.step = env.step(id, ns.questSteps.Which(i, held[i])) end   -- (26.53.142)
        elseif not r.done then
            local have, need = 0, nil
            if ob then have, need = ns.quests.Counts(ob) end
            r.say, r.where, r.more = doing(env, raw, id, i, math.max(1, (tonumber(need) or 1) - (entry and tonumber(have) or 0)))
            if entry then r.step = env.step(id, i) end
        end
    end
    -- Who takes it.
    local fin = raw and ns.quests.FinisherOf(raw) or {}
    local takers, nT = things(env, fin.NPC, fin.GameObject)
    local last = add({ kind = "end", name = "Hand in", done = v.done })
    local learned = #takers == 0 and env.learned(id, "done") or nil
    last.where = T.Where(takers, learned, env)
    local who = names(takers, nT)
    last.say = who and who == giver and "back to " .. at(who, last.where) or at(who, last.where) or T.UNKNOWN
    if learned and last.where then last.more = "Where it was handed in before." end
    if entry then last.step = env.step(id, "done") end
    -- The next one: the lowest of the route's numbers, else the first that's left.
    local nxt
    if not v.done then
        for _, r in ipairs(v.rows) do
            -- (What's in your bank comes before the hand-in only when the step that takes it out is on the route.)
            if not r.done and not (r.held and not (r.step and r.step.on)) and (r.kind ~= "end" or not nxt) then
                local n, m = r.step and r.step.on and tonumber(r.step.words:match("%d+")), nxt and nxt.step and nxt.step.on and tonumber(nxt.step.words:match("%d+"))
                if not nxt or (nxt.kind ~= "start" and n and (not m or n < m)) then nxt = r end
            end
        end
        if nxt then nxt.next = true end
    end
    if not entry and not v.done and not (first.step and first.step.on) then v.why, v.whole = env.why(id) end
    v.last = last
    return v
end

-------------------------------------------------------------------------------
-- In words
-------------------------------------------------------------------------------
local function hex(name) return ns.theme[name].hex end
-- "2100 yd", or "on Kalimdor" from the other continent
function T.Far(where)
    if not where then return nil end
    if where.away then return "on " .. tostring(ns.dungeons.CONTINENTS[where.cont] or "another continent") end
    return where.yards and string.format("%d yd", where.yards) or nil
end

-- Is this row the step you point at? here: the route's step.
local function isHere(r, here)
    if not here then return false end
    if r.here then return true end
    if r.step and r.step.key and r.step.key == here.key then return true end
    for _, i in ipairs(r.kind == "do" and here.forObjectives or {}) do if i == r.i then return true end end
    return false
end
local function waitsFor(step, here)
    for _, key in ipairs(here and step.deps or {}) do if key == here.key then return true end end
    return false
end
-- Pure: the few words of the route at the end of a row. (26.53.258: "next, not on your route" stood beside each other, and the
-- step you pointed at wasn't there at all.)
function T.Tail(r, here)
    if isHere(r, here) then return "this step" end
    local s = r.step and (r.step.on or r.step.key) and r.step or nil
    local out = {}
    if r.next and (not s or s.on) then out[1] = "next" end
    if s then out[#out + 1] = not s.on and waitsFor(s, here) and (s.words == ns.questSteps.OFF.after or s.words == ns.questSteps.NONE) and "after this one" or s.words end
    return table.concat(out, ", ")
end

-- Pure but for the theme: one step's line. bare: the game's own tooltip above it has the counts already. here: the step you
-- point at, or nil. wide: letters that fit beside each other: then { left, right }, its distance and the route at the right edge.
function T.Row(r, more, bare, here, wide)
    local name = r.name:gsub("([^%.])%.%s*$", "%1")   -- ("Place the grim message.: The Hinterlands")
    if r.kind == "do" and bare then name = name:gsub("^%d+%s*/%s*%d+%s+", ""):gsub("%s*:?%s*%d+%s*/%s*%d+%s*$", "") end
    local far = not r.done and (r.kind == "end" or r.next or here and r.where and r.where.yards and not isHere(r, here)) and T.Far(r.where) or nil
    local line = name .. (r.say and not (r.done and r.kind == "do") and (": " .. r.say) or "")
    local tail = r.done and "done" or T.Tail(r, here)
    local colour = r.done and "|cff" .. hex("good") or (here and isHere(r, here) or not here and r.next) and "|cffffffff" or "|cffcccccc"
    local words = tail ~= "" and ("|cff" .. hex(r.done and "good" or "arrow") .. tail .. "|r") or nil
    if wide and (far or words) and #line + #(far or "") + #tail + 4 <= wide then
        return { colour .. line .. "|r", (far and (colour .. far .. "|r") or "") .. (far and words and "  " or "") .. (words or "") }
    end
    if far then line = line .. ", " .. far end
    if not more then line = ns.stepTip.Cut(line, T.LINE) end
    if r.done then return colour .. line .. "  done|r" end
    return colour .. line .. "|r" .. (words and ("  " .. words) or "")
end
-- Pure: the rows with the step you point at among them, always: one that's none of the quest's objectives stands before what's
-- still to do. brief: only what's left besides it, T.BRIEF at most.
function T.Rows(v, here, brief)
    local out, found = v.rows, here == nil or v.done
    for _, r in ipairs(v.rows) do found = found or isHere(r, here) end
    if not found and v.inLog and tostring(here.key):find("^" .. v.id .. ":") then
        out = {}
        for _, r in ipairs(v.rows) do
            if not found and not r.done then found = true; out[#out + 1] = { kind = "need", name = stepName(here), here = true } end
            out[#out + 1] = r
        end
    end
    if not brief then return out end
    local left = {}
    for _, r in ipairs(out) do
        local lost = type(r.say) == "string" and r.say:find(T.UNKNOWN, 1, true) and not (r.step and r.step.on)   -- (nothing to go by: Ctrl says so)
        if r.kind ~= "start" and not r.done and not lost and not isHere(r, here) and not (r.held and not r.step) then left[#left + 1] = r end
    end
    -- (The hand-in is the one to keep: it says where all of it ends.)
    while #left > T.BRIEF do table.remove(left, #left - 1) end
    return left
end
-- What Ctrl adds under a step.
local function under(r, env)
    local out, w = {}, r.where
    if r.done then return out end
    if w and w.x then
        out[1] = string.format("at %.1f, %.1f in %s", w.x * 100, w.y * 100, tostring(w.zone))
            .. (w.yards and string.format(", %d yd%s", w.yards, env.walk(w.yards)) or "")
        if #w.others > 0 then out[1] = out[1] .. "; also in " .. table.concat(w.others, ", ", 1, math.min(3, #w.others)) .. (#w.others > 3 and " and more" or "") end
        if w.away then
            local hint = ns.dungeons.TravelHint(w.cont, UnitFactionGroup and UnitFactionGroup("player"))
            if hint then out[#out + 1] = hint end
        end
    end
    if r.more then out[#out + 1] = r.more end
    if r.step and not r.step.on then
        for i, l in ipairs(r.step.tip or {}) do if i > 1 and not l:find("^Click") then out[#out + 1] = l end end
    end
    return out
end

-- All of it, as lines with their colours. o: { more (Ctrl), bare, giver, hint = false (no "Hold Ctrl" line), max (objectives),
-- here (the route's step you point at), brief (what's left besides it), pairs (letters side by side: T.Row) }
function T.Say(v, o, env)
    env, o = env or T.env, o or {}
    if v.reading and #v.rows <= 2 then return { "|cff999999" .. T.READING .. "|r" } end
    if v.done then return { "|cff999999You've done this quest.|r" } end
    if o.brief then
        local few = {}
        for i, r in ipairs(T.Rows(v, o.here, true)) do few[i] = T.Row(r, false, false, o.here, o.pairs) end
        return few
    end
    local out, left, most = {}, 0, o.max or (o.more and T.MOST or T.OBJECTIVES)
    local todo, n = 0, 0
    local rows = T.Rows(v, o.here)
    for _, r in ipairs(rows) do if r.kind == "do" then n = n + 1; if not r.done then todo = todo + 1 end end end
    local shown = 0
    for _, r in ipairs(rows) do
        -- (Too many: those done give way, then the last ones; never the one you point at.)
        if r.kind == "do" and n > most and (r.done and todo > 0 or shown >= most) and not isHere(r, o.here) then left = left + 1
        else
            if r.kind == "do" then shown = shown + 1 end
            if r.kind == "end" and left > 0 then out[#out + 1] = "|cff999999" .. left .. " more objective" .. (left == 1 and "" or "s") .. "|r" end
            out[#out + 1] = T.Row(r, o.more, o.bare, o.here, o.pairs)
            if o.more then for _, l in ipairs(under(r, env)) do out[#out + 1] = "|cff999999    " .. l .. "|r" end end
        end
    end
    if v.why then out[#out + 1] = "|cff999999Not on your route: " .. (o.more and v.whole or v.why) .. ".|r" end
    if o.more then
        local xp, exact, money = env.pays(v.id, v.level, v.inLog)
        local pays = {}
        if xp and xp > 0 then pays[1] = (exact and "" or "about ") .. xp .. " XP" end
        if money and money > 0 then pays[#pays + 1] = ns.Money(money) end
        if #pays > 0 then out[#out + 1] = "|cff999999It gives " .. table.concat(pays, " and ") .. ".|r" end
    elseif o.hint ~= false then out[#out + 1] = "|cff808080" .. ns.tipRows.HINT .. "|r" end
    return out
end

local kept = {}
-- The one call: a quest's lines, made now (or a second ago). Never an error: {} and a line in Flow's problems.
function T.Lines(id, o)
    o = o or {}
    if type(id) ~= "number" then return {} end
    local now = GetTime()
    local v = kept.v
    if not (v and kept.id == id and kept.env == T.env and kept.giver == o.giver and kept.plan == ns.nav.plan and now - kept.at < T.KEEP) then
        local ok, got = pcall(T.Of, id, o)
        if not ok then
            ns:Log("quests", "a quest's steps: " .. tostring(got))
            ns.problems.Note("route", "a quest's steps", tostring(got))
            return {}
        end
        v = got
        kept.v, kept.id, kept.env, kept.giver, kept.plan, kept.at = v, id, T.env, o.giver, ns.nav.plan, now
    end
    local ok, lines = pcall(T.Say, v, o)
    if ok then return lines end
    ns.problems.Note("route", "a quest's steps", tostring(lines))
    return {}
end

-------------------------------------------------------------------------------
-- The quest on the game's quest window, before you take it (AcceptBar.lua's line over it)
-------------------------------------------------------------------------------
T.POINT = "Point here for all its steps."
function T.OfferLine()
    local id, npc = T.env.offered()
    if not id then return nil end
    local ok, v = pcall(T.Of, id, { giver = npc })
    if not ok or v.reading or not v.last then return nil end
    local far = T.Far(v.last.where)
    return "Hand in: " .. v.last.say .. (far and (", " .. far) or "") .. ". " .. T.POINT
end
-- Its tooltip: the steps under a title.
function T.OfferTip()
    local id, npc = T.env.offered()
    if not id then return {} end
    local out = { T.HEAD }
    for _, l in ipairs(T.Lines(id, { giver = npc, more = ns.nav.MoreHeld() })) do out[#out + 1] = l end
    return out
end

-------------------------------------------------------------------------------
-- Beside the game's own tooltip
-------------------------------------------------------------------------------
local tip, on   -- on: { owner, id, theirs (the game's tooltip is up for it), title }
T._Tip = function() return tip, on end   -- (tests)

function T.Hide()
    on = nil
    if tip then tip:Hide() end
end
-- Is what you pointed at still under the mouse, and its tooltip still the game's?
local function still()
    local f = on.owner
    if not (f:IsVisible() and (on.stand or (f.HeaderButton or f):IsMouseOver())) then return false end
    local up = safe(GameTooltip:IsShown()) == true
    if on.theirs then return up and safe(GameTooltip:IsOwned(f)) == true end
    return not up   -- (another tooltip came up: this one steps aside)
end
local function fill()
    tip:SetOwner(on.owner, "ANCHOR_NONE")
    ns.TipOwn(tip, on.owner)
    tip:ClearLines()
    tip:AddLine(on.title or T.HEAD, 1, 0.82, 0.25, true)
    on.lines = T.Lines(on.id, { more = ns.nav.MoreHeld(), bare = on.theirs })
    for _, l in ipairs(on.lines) do tip:AddLine(l, 1, 1, 1, true) end
    tip:Show()
    tip:ClearAllPoints()
    if on.theirs then
        local bottom, s = safe(GameTooltip:GetBottom()), tip:GetEffectiveScale() / GameTooltip:GetEffectiveScale()
        local point, rel, y = ns.areaTip.Beside(bottom, (tip:GetHeight() or 0) * s)
        tip:SetPoint(point:gsub("RIGHT", "LEFT"), GameTooltip, (rel:gsub("RIGHT", "LEFT")), 0, y)
    else
        tip:SetPoint("TOPRIGHT", on.owner, "TOPLEFT", -4, 0)
    end
end
-- owner: the game's frame you point at (only read); theirs: is the game's tooltip up for it?; title: said when it isn't
function T.Show(owner, id, theirs, title, stand)
    id = tonumber(safe(id))
    if not (owner and id and id > 0) then return false end
    if not tip then
        tip = CreateFrame("GameTooltip", "FlowQuestTip", UIParent, "GameTooltipTemplate")
        tip:SetFrameStrata("TOOLTIP")
        tip:SetClampedToScreen(true)
        ns.perf.SetOnUpdate(tip, function() if not (on and still()) then T.Hide() end end, 0.1)
    end
    on = { owner = owner, id = id, theirs = theirs and true or false, title = title, stand = stand }
    fill()
    return true
end
ns.nav.OnCtrl(function() if on and tip and tip:IsShown() then fill() end end)

-- The game's quest list beside the map: its own tooltip has the title and the objectives' counts.
function T.OnList(row, id) return T.Show(row, id, true) end
-- Its tracker: a tooltip of the game's own only in a group.
function T.OnTracker(block, id, group)
    local e = not group and T.env.entry(tonumber(safe(id))) or nil
    return T.Show(block, id, group, e and e.title or nil)
end
T.EVENTS = { ["QuestMapLogTitleButton.OnEnter"] = T.OnList, ["OnQuestBlockHeader.OnEnter"] = T.OnTracker }
T.heard = {}   -- how often each was heard this session (the diagnostics)
function T.Listen()
    local ER = EventRegistry
    if T.listening or not (ER and ER.RegisterCallback) then return false end
    for name, fn in pairs(T.EVENTS) do
        local ok, err = pcall(ER.RegisterCallback, ER, name, function(_, ...)
            T.heard[name] = (T.heard[name] or 0) + 1
            local okF, errF = pcall(fn, ...)
            if not okF then ns.problems.Note("route", "a quest's steps", tostring(errF)) end
        end, T)
        if not ok then ns:Log("quests", name .. ": " .. tostring(err)) return false end
    end
    T.listening = true
    return true
end
ns:OnLoad(function() T.Listen() end)

-- For the diagnostics ("quest text").
function T.DumpLine()
    local n = {}
    for name in pairs(T.EVENTS) do n[#n + 1] = name .. " " .. (T.heard[name] or 0) end
    table.sort(n)
    return "a quest's steps when you point at it: " .. (T.listening and "listening, heard " .. table.concat(n, ", ") or "this client has nothing to listen to")
end
