-------------------------------------------------------------------------------
-- Flow - Nav/WaysOut.lua (26.53.33)
-- Out of a dungeon: which way gets you to your next step soonest.
--
-- "After I finish a dungeon, I need to know if I should hearth, because then I don't need to run out. ... Am I going to use
-- my Moonglade portal, or I can see a mage ... if they're going to port somewhere. And I can decide if I'm going to hearth or
-- run out because maybe I need to go do a quest turn in."
--
-- The ways: running out and going on from the door; your hearthstone (or Astral Recall), its cooldown counted when it isn't
-- ready; the travel spells you know (TravelSpells.lua); and with a mage in the group, a portal to a city a mage of that level
-- can have. Flow can't see whether they know it or carry the rune, so it's worded as something to ask for.
--
-- Each is priced as every other trip: from where it lands to the step, by the ways between zones, the flights you can take,
-- the rides (Crossings.lua C.Onward) and the zeppelins and boats (HearthWhere.lua W.CostFn), at the speed your long walks go
-- (N.TripSpeed). The way on has none of your own casts in it: each cast is a way of its own here.
--
-- Not counted: the run back through the dungeon. The game says nothing of where you stand in there, so it says so.
--
-- WA.Order, WA.Portals, WA.Near and WA.Rows are pure. WA.Look asks the game, a piece a frame. Who asks, and where the answer
-- shows: InsideView.lua.
-------------------------------------------------------------------------------

local _, ns = ...
local WA = {}
ns.waysOut = WA

WA.MAX = 5           -- ways shown
WA.PORTALS = 2       -- of them portals to ask for
WA.HANDS = 3         -- quests named under a way
WA.NEAR = 1000       -- yards of travel from where a way lands you: a hand-in that close is named under it
WA.SLOWER, WA.SHARE = 120, 0.25   -- a spell or a portal this much slower than running out (seconds; share of it) is left out
WA.RANK = { run = 1, recall = 2, spell = 3, hearth = 4, portal = 5 }   -- as quick as another: the one that costs you least

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- Pure: a time as you'd say it: "1 min", "12 min", "1 h 5 min".
function WA.Span(sec)
    local m = math.max(1, math.floor((sec or 0) / 60 + 0.5))
    if m < 60 then return m .. " min" end
    return m % 60 == 0 and string.format("%d h", m / 60) or string.format("%d h %d min", math.floor(m / 60), m % 60)
end

-- Pure: the portals to ask for. mages: the level of each mage with you; spells: TS.All's; mine: { [map] = true }, where a
-- spell of your own goes already. -> { { name = "Portal: Orgrimmar", city, map } }, by name
function WA.Portals(mages, faction, spells, mine)
    local top
    for _, level in ipairs(mages or {}) do if type(level) == "number" and (not top or level > top) then top = level end end
    local out = {}
    for _, s in ipairs(top and spells or {}) do
        local p = s.portal
        if p and p.faction == faction and top >= p.level and not (mine and mine[s.map]) then
            local city = tostring(s.name):match(":%s*(.+)$") or s.name
            out[#out + 1] = { name = "Portal: " .. city, city = city, map = s.map }
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Pure: the finished quests handed in near a spot, the nearest first. hands: { { key, title, points = { { cont, wx, wy } } } };
-- cost(a, b) -> yards of travel or nil; but: the key of the step you're going to. -> { titles }
function WA.Near(land, hands, cost, reach, but)
    reach = reach or WA.NEAR
    local found, seen = {}, {}
    for _, h in ipairs(hands or {}) do
        local best
        for _, pt in ipairs(h.key ~= but and h.points or {}) do
            if pt.wx and pt.cont == land.cont then
                local d = math.sqrt((pt.wx - land.wx) ^ 2 + (pt.wy - land.wy) ^ 2)
                if d <= reach then
                    d = cost(land, pt) or d
                    if d <= reach and (not best or d < best) then best = d end
                end
            end
        end
        if best and not seen[h.title] then
            seen[h.title] = true
            found[#found + 1] = { title = h.title, d = best }
        end
    end
    table.sort(found, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.title < b.title end)
    local out = {}
    for i, f in ipairs(found) do out[i] = f.title end
    return out
end

-- Pure: the ways worth showing, soonest first. ways: { { kind = "run" | "hearth" | "recall" | "spell" | "portal", name, sec =
-- to your next step, all counted (nil: not known), wait = seconds of it for a cooldown, hands = { titles }, home = true for the
-- two that go to your inn } }. aim: there is a next step to weigh them by.
-- Left out: of two ways home, the later one; a spell or a portal no way leads on from, or much slower than running out, unless
-- a quest can be handed in where it lands. The hearthstone stays whatever it costs: it's what you're asking about.
-- -> the list, the quickest marked best = true
function WA.Order(ways, aim)
    local run, home, first
    for _, w in ipairs(ways) do
        if w.kind == "run" then run = w.sec end
        if w.sec and (not first or w.sec < first) then first = w.sec end
        if w.home and (not home or WA.Sooner(w, home)) then home = w end
    end
    run = run or first   -- (the door isn't known: against the quickest there is)
    local kept = {}
    for _, w in ipairs(ways) do
        local ok = not w.home or w == home
        if w.kind == "spell" or w.kind == "portal" then
            local slow = aim and (not w.sec or (run and w.sec > run + math.max(WA.SLOWER, run * WA.SHARE)))
            ok = (aim and not slow) or #(w.hands or {}) > 0
        end
        if ok then kept[#kept + 1] = w end
    end
    table.sort(kept, WA.Sooner)
    local out, portals = {}, 0
    for _, w in ipairs(kept) do
        local portal = w.kind == "portal"
        if #out < WA.MAX and not (portal and portals >= WA.PORTALS) then
            out[#out + 1] = w
            if portal then portals = portals + 1 end
        end
    end
    for i, w in ipairs(out) do w.best = (i == 1 and aim and w.sec ~= nil) or nil end
    return out
end
-- Pure: does way a come before way b? By the time; then more hand-ins where it lands; then what costs you least.
function WA.Sooner(a, b)
    local x, y = a.sec or math.huge, b.sec or math.huge
    if x ~= y then return x < y end
    local p, q = #(a.hands or {}), #(b.hands or {})
    if p ~= q then return p > q end
    if (a.wait or 0) ~= (b.wait or 0) then return (a.wait or 0) < (b.wait or 0) end
    local r, s = WA.RANK[a.kind] or 9, WA.RANK[b.kind] or 9
    if r ~= s then return r < s end
    return tostring(a.name) < tostring(b.name)
end

-- Pure: what a way is called.
function WA.Title(w)
    if w.kind == "run" then return "Run out" end
    if w.kind == "hearth" then return "Hearthstone to " .. tostring(w.name or "your inn") end
    if w.kind == "recall" then return "Astral Recall to " .. tostring(w.name or "your inn") end
    if w.kind == "portal" then return "Ask the mage: portal to " .. tostring(w.city or w.name) end
    return tostring(w.name)
end
-- Pure: "A, B and 2 more".
function WA.Names(list, max)
    max = max or WA.HANDS
    local out = {}
    for i = 1, math.min(#list, max) do out[i] = list[i] end
    local s = table.concat(out, ", ")
    return #list > max and string.format("%s and %d more", s, #list - max) or s
end

-- Pure: an answer in lines. ans: { step = { text, over = the step across the sea it's for }, noDoor, from = where it was
-- planned from instead of the door, ways = WA.Order's }; now: time(); clock(t) -> "21:40".
-- -> { { text, sub = a second line or nil, tip = { lines }, way } }, what comes first of all in words
function WA.Rows(ans, now, clock)
    local rows = {}
    for i, w in ipairs(ans.ways or {}) do
        local sub, tip = {}, { WA.Title(w) }
        local text = WA.Title(w)
        if w.sec then text = text .. ", about " .. WA.Span(w.sec) end
        if w.best then text = "|cffff9040Quickest:|r " .. text end
        if w.kind == "run" then
            sub[#sub + 1] = w.on and ("then " .. w.on) or nil
            sub[#sub + 1] = "the run inside not counted"
            tip[#tip + 1] = "The time is from the dungeon's door. The game doesn't say where you are in here, so the run back to it isn't in it."
        end
        if w.readyAt then
            sub[#sub + 1] = w.readyAt <= now and "ready now" or ("ready at " .. clock(w.readyAt) .. (w.sec and ", the wait counted" or ""))
        end
        if w.kind ~= "run" and w.on then sub[#sub + 1] = "then " .. w.on end
        if ans.step and not w.sec and w.kind ~= "run" then sub[#sub + 1] = w.why or "no way on from there that Flow knows" end
        if #(w.hands or {}) > 0 then
            sub[#sub + 1] = "hand in there: " .. WA.Names(w.hands)
            tip[#tip + 1] = "Finished quests of yours handed in close to where it brings you: " .. table.concat(w.hands, ", ") .. "."
        end
        if w.kind == "portal" then
            tip[#tip + 1] = "A mage of that level can have it. Flow can't see whether yours knows it or has a Rune of Portals: ask."
        elseif w.kind == "hearth" or w.kind == "recall" or w.kind == "spell" then
            tip[#tip + 1] = "Click: where it is. Flow never casts it for you."
        end
        rows[i] = { text = text, sub = #sub > 0 and table.concat(sub, "; ") or nil, tip = tip, way = w }
    end
    local head
    if not ans.step then head = "No step of yours outside that Flow knows."
    else
        head = "|cffffd200Next:|r " .. tostring(ans.step.text)
        if ans.step.over then head = head .. ", then " .. tostring(ans.step.over) end
    end
    if ans.noDoor then
        head = head .. "\n|cffbbbbbbFlow doesn't know where this dungeon's door is, so running out isn't weighed"
            .. (ans.from and ("; planned from " .. ans.from) or "") .. ".|r"
    end
    return rows, head
end

-------------------------------------------------------------------------------
-- From the game
-------------------------------------------------------------------------------

-- A map spot in world yards, or nil.
function WA.World(map, x, y)
    local ok, cont, wx, wy = pcall(ns.nav.ToWorld, ns.nav, map, x, y)
    if not (ok and cont ~= nil and wx) then return nil end
    return { cont = cont, wx = wx, wy = wy, map = map, x = x, y = y }
end

-- The levels of the mages with you (not you).
function WA.Mages()
    local Safe = ns.api.Safe
    local raid = IsInRaid and Safe(IsInRaid()) and true or false
    local out = {}
    for i = 1, raid and 40 or 4 do
        local unit = (raid and "raid" or "party") .. i
        if Safe(UnitExists(unit)) and not Safe(UnitIsUnit(unit, "player")) and Safe(UnitIsConnected(unit)) ~= false then
            local _, class = UnitClass(unit)
            if Safe(class) == "MAGE" then out[#out + 1] = tonumber(Safe(UnitLevel(unit))) end
        end
    end
    return out
end

-- Your way home: the hearthstone, and a shaman's Astral Recall. -> { { kind, name = the inn's town, wait, land = its spot or nil } }
function WA.Homes()
    local H, IB = ns.hearth, ns.infoBar
    local okB, p, bind = pcall(H.BindPoint, H)
    if not okB then p = nil end
    bind = bind or (GetBindLocation and ns.api.Safe(GetBindLocation())) or nil
    local land = p and WA.World(p.map, p.x, p.y) or nil
    local out = {}
    local left = H:CooldownLeft()
    if left then out[1] = { kind = "hearth", name = bind, wait = left, land = land } end
    for _, key in ipairs(IB.HearthOwned()) do
        if key == "spell:556" then out[#out + 1] = { kind = "recall", name = bind, wait = ns.api.Cooldown(556), land = land } end
    end
    return out
end
-- Your own travel spells and the portals to ask for, each with where it lands.
function WA.Casts()
    local TS = ns.travelSpells
    local out, mine = {}, {}
    for _, s in ipairs(TS.Mine()) do
        mine[s.map] = true
        out[#out + 1] = { kind = "spell", name = s.name, wait = ns.api.Cooldown(s.name), land = WA.World(s.map, 0.5, 0.5) }
    end
    for _, p in ipairs(WA.Portals(WA.Mages(), UnitFactionGroup("player"), TS.All(), mine)) do
        out[#out + 1] = { kind = "portal", name = p.name, city = p.city, wait = 0, land = WA.World(p.map, 0.5, 0.5) }
    end
    return out
end

-- The step to weigh the ways by: the first of the plan with a place of its own. What you do where you stand is done anywhere;
-- a crossing stands for the first step it leads to, or a cast that lands over there would be weighed by the way to the boat.
-- choice, plan: N.NextFrom's; find(key) -> a step. -> { text, over, key }, its spot; nil when there's none
function WA.Aim(choice, plan, find)
    if not (choice and choice.goal) then return nil end
    local function words(g) return tostring(g.text or g.title or g.key) end
    local step = { text = words(choice.goal), key = choice.goal.key }
    local at = choice
    if choice.goal.anywhere then
        at = nil
        for _, s in ipairs(plan or {}) do if s.goal and s.point and not s.goal.anywhere then at = s break end end
        if not at then return step, nil end
        step.over, step.key = words(at.goal), at.goal.key
    end
    local g = at.goal
    if g.toCont ~= nil then
        local far = g.whyFor and find(g.whyFor)
        for _, pt in ipairs(far and far.points or {}) do
            if pt.wx and pt.cont == g.toCont then
                step.over, step.key = words(far), far.key
                return step, pt
            end
        end
        if g.cast then return step, nil end   -- (a cast "where you stand": no place to weigh by)
    end
    return step, at.point
end

-- The ways, weighed. door: the dungeon's, or nil; choice, plan: N.NextFrom's; pause: N.Sliced's. -> { step, ways }
function WA.Look(door, choice, plan, pause)
    local N, C, T, HW = ns.nav, ns.crossings, ns.transit, ns.hearthWhere
    local speed = N.TripSpeed()
    local on = C.OnwardFn(true)
    pause()
    local cost = HW.CostFn(on, C.List(), nil, HW.RIDE * speed, 0)
    pause()
    local byKey, hands = {}, {}
    for _, list in ipairs({ N.blockedGoals or {}, N.allSteps or {}, N:Goals() or {} }) do
        for _, g in ipairs(list) do byKey[g.key] = g end
    end
    for _, g in ipairs(N:Goals() or {}) do
        if g.key:find("^%d+:done$") and HW.Ready(g) then hands[#hands + 1] = { key = g.key, title = tostring(g.title or g.text), points = g.points } end
    end
    local step, aim = WA.Aim(choice, plan, function(key) return byKey[key] end)
    -- Seconds from a landing to the step, and the way there in words.
    local function trip(land)
        if not (land and aim) then return nil end
        if land.cont == aim.cont then
            local way = on(land, aim)
            return way.yards / speed, C.ThenWords(way, T.OnwardWords)
        end
        local yards, by = cost(land, aim)
        if not yards then return nil end
        return yards / speed, by and by.cr and string.format("%s to %s", tostring(by.cr.how or "zeppelin"), tostring(by.to and by.to.name)) or nil
    end
    local ways = {}
    local function add(w, cast)
        local sec, words = trip(w.land)
        pause()
        w.sec, w.on = sec and (sec + cast + (w.wait or 0)) or nil, words
        w.hands = w.land and WA.Near(w.land, hands, cost, nil, step and step.key) or {}
        if (w.wait or 0) > 0 then w.readyAt = time() + math.ceil(w.wait) end
        if not w.land then w.why = "Flow doesn't know where that inn is" end
        w.land = nil   -- (told: only its words are kept)
        ways[#ways + 1] = w
        pause()
    end
    if door then add({ kind = "run", land = door }, 0) end
    for _, w in ipairs(WA.Homes()) do w.home = true; add(w, T.CAST + T.LOAD) end
    for _, w in ipairs(WA.Casts()) do if w.land then add(w, T.CAST + T.LOAD) end end
    return { step = step, noDoor = door == nil or nil, ways = WA.Order(ways, aim ~= nil) }
end

-- Where a way is, for a click: a line in chat, nothing cast and nothing opened.
function WA.Where(w)
    local key = w.name and ns.newSpell.KeyFor(w.kind == "recall" and "Astral Recall" or w.name)
    if w.kind == "hearth" then
        local CC, id = C_Container, ns.hearth.ITEM
        for bag = 0, 4 do
            for slot = 1, CC and CC.GetContainerNumSlots and tonumber(ns.api.Safe(CC.GetContainerNumSlots(bag))) or 0 do
                if ns.api.Safe(CC.GetContainerItemID(bag, slot)) == id then
                    return string.format("your hearthstone is in %s, slot %d%s", bag == 0 and "your backpack" or ("bag " .. bag), slot,
                        ns.infoBar.Shown() and ns.infoBar.HearthButton() and ns.infoBar.HearthButton():IsShown() and "; its icon on Flow Top Bar uses it too" or "")
                end
            end
        end
        return "your hearthstone is in your bags"
    elseif w.kind == "recall" or w.kind == "spell" then
        local name = w.kind == "recall" and "Astral Recall" or w.name
        return key and string.format("%s is on your %s key", name, ns.keyNames.Short(key)) or (name .. " is in your spellbook")
    elseif w.kind == "portal" then return string.format("ask your mage for a portal to %s: Flow can't see whether they have it", tostring(w.city))
    end
    return "run back to the door: the arrow is there again as you come out"
end
