-- Hearthstone, as part of the levelling route (no pop-ups). When you're in a
-- zone with a known inn and your hearthstone is set somewhere else, the route
-- gets a step: "Set hearthstone: Innkeeper Farley (Goldshire)". Hide it like
-- any step (right-click it on the map) if you don't want it.
-- Innkeepers are data (registry kind "innkeeper"); more zones can be added
-- without touching this file. The NPC ID is checked against the name.
--
-- Which inn (0.35.178, "should you have told me to set my hearthstone ...
-- right when I got into Thunder Bluff? ... hearth set to Bloodhoof Village"):
--   * a city beats a village: in Thunder Bluff with your home in Bloodhoof
--     Village, the step is offered (H.Offer);
--   * a village near your city home isn't offered back (no flip-flop);
--   * a step a travel spell away (Teleport: Moonglade) waits for the "Set
--     hearthstone" step where you are (H.BeforeTrips): home first, then go.
-- Until 0.35.178 only Alliance inns were listed, so a Horde character never
-- got the step at all.

local _, ns = ...
local H = {}
ns.hearth = H

-- Levelling towns and cities (classic names and IDs). city: a capital.
-- also: other names the game may give for the same home (a city's district).
-- A wrong name here only means no step is offered: Flow also learns the
-- game's own wording when you set your home at an innkeeper it knows.
for key, inn in pairs({
    -- Alliance
    goldshire  = { name = "Innkeeper Farley", id = 295, town = "Goldshire", inn = "Lion's Pride Inn", zone = "Elwynn Forest" },
    sentinel   = { name = "Innkeeper Heather", id = 8931, town = "Sentinel Hill", inn = "Sentinel Hill Inn", zone = "Westfall" },
    thelsamar  = { name = "Innkeeper Hearthstove", id = 6734, town = "Thelsamar", inn = "Stoutlager Inn", zone = "Loch Modan" },
    lakeshire  = { name = "Innkeeper Brianna", id = 6727, town = "Lakeshire", inn = "Lakeshire Inn", zone = "Redridge Mountains" },
    darkshire  = { name = "Innkeeper Trelayne", id = 6790, town = "Darkshire", inn = "Scarlet Raven Tavern", zone = "Duskwood" },
    stormwind  = { name = "Innkeeper Allison", id = 6740, town = "Stormwind City", inn = "The Gilded Rose", zone = "Stormwind City",
                   city = true, also = { "Trade District" } },
    kharanos   = { name = "Innkeeper Belm", id = 1247, town = "Kharanos", inn = "Thunderbrew Distillery", zone = "Dun Morogh" },
    ironforge  = { name = "Innkeeper Firebrew", id = 5111, town = "Ironforge", inn = "The Stonefire Tavern", zone = "Ironforge",
                   city = true, also = { "The Commons" } },
    menethil   = { name = "Innkeeper Helbrek", id = 1464, town = "Menethil Harbor", inn = "Deepwater Tavern", zone = "Wetlands" },
    dolanaar   = { name = "Innkeeper Keldamyr", id = 6736, town = "Dolanaar", zone = "Teldrassil" },
    darnassus  = { name = "Innkeeper Saelienne", id = 6735, town = "Darnassus", zone = "Darnassus",
                   city = true, also = { "Craftsmen's Terrace" } },
    auberdine  = { name = "Innkeeper Shaussiy", id = 6737, town = "Auberdine", zone = "Darkshore" },
    astranaar  = { name = "Innkeeper Kimlya", id = 6738, town = "Astranaar", zone = "Ashenvale" },
    southshore = { name = "Innkeeper Anderson", id = 2352, town = "Southshore", zone = "Hillsbrad Foothills" },
    aeriepeak  = { name = "Innkeeper Thulfram", id = 7744, town = "Aerie Peak", zone = "The Hinterlands" },
    theramore  = { name = "Innkeeper Janene", id = 6272, town = "Theramore Isle", zone = "Dustwallow Marsh", hub = true },
    nijelspoint = { name = "Innkeeper Lyshaerya", id = 11103, town = "Nijel's Point", zone = "Desolace" },
    feathermoon = { name = "Innkeeper Shyria", id = 7736, town = "Feathermoon Stronghold", zone = "Feralas" },
    -- Either faction (hub: a bank, a flight master and a boat or the desert's crossroads, as good as a city to come back to)
    ratchet    = { name = "Innkeeper Wiley", id = 6791, town = "Ratchet", zone = "The Barrens", hub = true },
    bootybay   = { name = "Innkeeper Skindle", id = 6807, town = "Booty Bay", zone = "Stranglethorn Vale", hub = true },
    gadgetzan  = { name = "Innkeeper Fizzgrimble", id = 7733, town = "Gadgetzan", zone = "Tanaris", hub = true },
    everlook   = { name = "Innkeeper Vizzie", id = 11118, town = "Everlook", zone = "Winterspring", hub = true },
    -- Horde
    bloodhoof    = { name = "Innkeeper Kauth", id = 6747, town = "Bloodhoof Village", zone = "Mulgore" },
    thunderbluff = { name = "Innkeeper Pala", id = 6746, town = "Thunder Bluff", zone = "Thunder Bluff", city = true },
    razorhill    = { name = "Innkeeper Grosk", id = 6928, town = "Razor Hill", zone = "Durotar" },
    orgrimmar    = { name = "Innkeeper Gryshka", id = 6929, town = "Orgrimmar", zone = "Orgrimmar",
                     city = true, also = { "Valley of Strength" } },
    crossroads   = { name = "Innkeeper Boorand Plainswind", id = 3934, town = "The Crossroads", zone = "The Barrens" },
    taurajo      = { name = "Innkeeper Byula", id = 7714, town = "Camp Taurajo", zone = "The Barrens" },
    brill        = { name = "Innkeeper Renee", id = 5688, town = "Brill", inn = "Gallows' End Tavern", zone = "Tirisfal Glades" },
    undercity    = { name = "Innkeeper Norman", id = 6741, town = "Undercity", zone = "Undercity",
                     city = true, also = { "The Trade Quarter" } },
    sepulcher    = { name = "Innkeeper Bates", id = 6739, town = "The Sepulcher", zone = "Silverpine Forest" },
    sunrock      = { name = "Innkeeper Jayka", id = 7731, town = "Sun Rock Retreat", zone = "Stonetalon Mountains" },
    splintertree = { name = "Innkeeper Kaylisk", id = 12196, town = "Splintertree Post", zone = "Ashenvale" },
    freewind     = { name = "Innkeeper Abeqwa", id = 11116, town = "Freewind Post", zone = "Thousand Needles" },
    shadowprey   = { name = "Innkeeper Sikewa", id = 11106, town = "Shadowprey Village", zone = "Desolace" },
    mojache      = { name = "Innkeeper Greul", id = 7737, town = "Camp Mojache", zone = "Feralas" },
    tarrenmill   = { name = "Innkeeper Shay", id = 2388, town = "Tarren Mill", zone = "Hillsbrad Foothills" },
    hammerfall   = { name = "Innkeeper Adegwa", id = 9501, town = "Hammerfall", zone = "Arathi Highlands" },
    gromgol      = { name = "Innkeeper Thulbek", id = 5814, town = "Grom'gol Base Camp", zone = "Stranglethorn Vale" },
    kargath      = { name = "Innkeeper Shul'kar", id = 9356, town = "Kargath", zone = "Badlands" },
    stonard      = { name = "Innkeeper Karakul", id = 6930, town = "Stonard", zone = "Swamp of Sorrows" },
    revantusk    = { name = "Innkeeper Lard", id = 14731, town = "Revantusk Village", zone = "The Hinterlands" },
}) do ns:Register("innkeeper", key, inn) end

do
    local ids = {}
    for _, inn in ns:Each("innkeeper") do if inn.id then ids[inn.name] = inn.id end end
    ns:Register("npcIds", "innkeepers", ids)
end

-- Is the hearthstone already set at this inn? The game may report the town
-- ("Goldshire"), the inn ("Lion's Pride Inn") or a city's district ("Valley
-- of Strength"); any counts, and so does the wording Flow saw the game use
-- when you set your home at this innkeeper (H.Learn).
function H:BoundTo(inn, bind)
    if not bind then return false end
    local b = bind:lower()
    local learned = ns.db and ns.db.hearth and ns.db.hearth.binds
    if learned and learned[b] then return learned[b] == inn.name end
    local names = {}
    if inn.town then names[#names + 1] = inn.town end
    if inn.inn then names[#names + 1] = inn.inn end
    for _, a in ipairs(inn.also or {}) do names[#names + 1] = a end
    for _, name in ipairs(names) do
        local n = name:lower()
        if b == n or b:find(n, 1, true) or n:find(b, 1, true) then return true end
    end
    return false
end

-- The inn your hearthstone is set at, when it's one Flow knows: key, inn.
function H:Home(bind)
    bind = bind or (GetBindLocation and GetBindLocation())
    if not bind then return nil end
    for key, inn in ns:Each("innkeeper") do
        if H:BoundTo(inn, bind) then return key, inn end
    end
    return nil
end

-- You set your home while talking to an innkeeper Flow knows: remember what
-- the game calls that home (it may name a district, or the inn).
function H.Learn(bind, npcName)
    if not (bind and npcName and ns.db and ns.db.hearth) then return false end
    for _, inn in ns:Each("innkeeper") do
        if inn.name == npcName then
            ns.db.hearth.binds = ns.db.hearth.binds or {}
            ns.db.hearth.binds[bind:lower()] = inn.name
            return true
        end
    end
    return false
end

-- Pure: offer "Set hearthstone" at the inn `here`? home: the inn you're
-- bound to (nil: not one Flow knows); yards: between the two (nil: unknown).
H.CITY_REACH = 1500   -- a city home this close to a village's inn: keep the city
-- work: { here = n, home = n }: how many of your quests' steps (objectives
-- and turn-ins in your log) are nearer this inn, and nearer your home. With
-- more of them round your home, it stays: "I'm questing in the Crossroads
-- and just came to Orgrimmar for a dungeon; it tells me to set my hearth
-- here and I don't think I should" (0.35.212). A city doesn't beat that.
-- picked (0.35.379): is this inn's zone one of your questing zones (the
-- Flow Router's Zones)? false: you're passing through, so no step. "Undercity
-- is turned off in my zones ... I'm just coming through for Trial of the Sea
-- Lion, and one of my shortcuts is to hearth back to the Crossroads."
-- accepted (0.35.392): have you accepted a quest by this inn? false: no step
-- (you're not questing from here). true also lets a second inn of your
-- home's zone be offered, when more of your quests are round it.
-- (0.35.425) "It says, you're questing up in this area, so you should set your
-- Hearthstone here. But we're just turning in quests ... I'm heading back to
-- Camp Taurajo ... hearthing back there would be ideal. So setting my hearth
-- in Crossroads is not ideal." At the Crossroads for a hand-in, with the home
-- at Camp Taurajo: one more of the log's steps lay nearer the Crossroads, and
-- that was enough. Hand-ins counted, and so did steps that weren't on the
-- route at all (locked, too high, in a zone that's off).
-- Moving your home from one inn to another now takes a clear lead: at least
-- H.LEAD_MIN steps round this inn, and H.LEAD_TIMES as many as round your home.
H.LEAD_MIN, H.LEAD_TIMES = 3, 2
function H.Lead(work)
    local here, home = work and work.here or 0, work and work.home or 0
    return here >= H.LEAD_MIN and here >= home * H.LEAD_TIMES
end
-- Pure: does a step say where you're questing? One of your log's quests'
-- objectives that's on your route now and can be done: not a hand-in (you go
-- there once and leave), not a locked step.
--   onRoute: { [key] = true } the plan's steps, or nil when there's no plan to go by
function H.Counts(g, onRoute)
    if type(g) ~= "table" or type(g.key) ~= "string" then return false end
    if not g.key:find("^%d+:") or g.key:find(":done$") then return false end
    if g.blockedBy then return false end
    if onRoute and not onRoute[g.key] then return false end
    return true
end
function H.Offer(here, home, yards, work, picked, accepted)
    if not here then return false end
    if picked == false or accepted == false then return false end
    if not home then return true end                       -- as before: your home isn't a known inn
    if home == here then return false end
    if work and (work.here or 0) + (work.home or 0) > 0 and not H.Lead(work) then return false end
    if home.zone == here.zone then                         -- bound in this zone already
        return accepted == true and work ~= nil and (work.here or 0) > (work.home or 0)
    end
    if work and (work.home or 0) > (work.here or 0) then return false end   -- your quests are round your home
    if here.city and not home.city then return true end    -- a city beats a village
    if home.city and not here.city and (not yards or yards <= H.CITY_REACH) then return false end
    return true                                            -- another zone's inn, your home far away
end

-- Pure: of these steps, how many are nearer each inn. dist(inn, point) ->
-- yards or nil (on another continent from that inn: the other inn has it).
-- (0.35.520: "I'm in Undercity ... and now it's telling me to set my
-- hearthstone." Every step of yours in Stonetalon was on another continent
-- from Undercity, so none was counted for either inn, and with nothing
-- counted "a city beats a village" offered Undercity over Sun Rock Retreat.)
-- (0.35.776) near: a step counts for this inn only within this many yards of it ("we're just turning in
-- these quests and we're out of here": at the Undercity, with your home in Kalimdor, every objective in the
-- Eastern Kingdoms was "nearer this inn", Alterac's and Tarren Mill's too). Questing from an inn is round it.
H.WORK_NEAR = 1500
function H.Nearer(goals, here, home, dist, near)
    local out = { here = 0, home = 0 }
    for _, g in ipairs(goals or {}) do
        local pt = type(g.key) == "string" and g.key:find("^%d+:") and g.points and g.points[1]
        if pt then
            local a, b = dist(here, pt), dist(home, pt)
            if a and a > (near or H.WORK_NEAR) then a = nil end
            if a and b then
                if a < b then out.here = out.here + 1 elseif b < a then out.home = out.home + 1 end
            elseif a then out.here = out.here + 1
            elseif b then out.home = out.home + 1
            end
        end
    end
    return out
end
-- A step that's a travel spell away waits for the "Set hearthstone" step,
-- when the route has one: set your home before you're cast far from it.
--   isTrip(point) -> true when the spot is a cast away from where you are
-- -> how many steps now wait for it
function H.BeforeTrips(goals, isTrip)
    local key
    for _, g in ipairs(goals) do
        if type(g.key) == "string" and g.key:find("^hearth:") then key = g.key end
    end
    if not key then return 0 end
    local n = 0
    for _, g in ipairs(goals) do
        local pt = g.points and g.points[1]
        if g.key ~= key and pt and isTrip(pt) then
            local has = false
            for _, d in ipairs(g.deps or {}) do if d == key then has = true end end
            if not has then
                -- (a list of its own: a goal's deps may be shared with others)
                local deps = {}
                for _, d in ipairs(g.deps or {}) do deps[#deps + 1] = d end
                deps[#deps + 1] = key
                g.deps = deps
            end
            n = n + 1
        end
    end
    return n
end

-- Would the hearthstone get you there sooner? An estimate, never an action:
-- Flow does not use the hearthstone for you.
--   straight: the distance at your speed
--   hearthstone: what's left of its cooldown + the cast + the loading screen
--                + the run from your inn to the same place
-- Anything unknown (which inn, where it is, the cooldown) means no estimate.
H.ITEM = 6948
H.CAST, H.LOAD = 10, 10          -- seconds: the cast, and a guess at the loading screen
H.MIN_SAVE, H.MIN_SHARE = 120, 0.25   -- say it only when it saves 2 minutes and a quarter of the trip

function H.Compare(directYd, bindYd, cooldownLeft, speed)
    if not (type(directYd) == "number" and type(bindYd) == "number" and type(cooldownLeft) == "number"
        and type(speed) == "number" and speed > 0) then return nil end
    local direct = directYd / speed
    local hearth = cooldownLeft + H.CAST + H.LOAD + bindYd / speed
    local saving = direct - hearth
    return { direct = direct, hearth = hearth, saving = saving, wait = cooldownLeft,
             better = saving >= H.MIN_SAVE and saving >= direct * H.MIN_SHARE }
end

local function span(s)
    if s >= 90 then return string.format("%d min", math.floor(s / 60 + 0.5)) end
    return string.format("%d s", math.floor(s + 0.5))
end

-- The line to show, or nil when the hearthstone isn't clearly quicker.
function H.AdviceText(c, bind)
    if not (c and c.better) then return nil end
    return string.format("Estimate: hearthstone to %s, then run, is about %s quicker (%s against %s%s). Your call: Flow never uses it for you.",
        bind or "your inn", span(c.saving), span(c.hearth), span(c.direct),
        c.wait > 0 and (", counting " .. span(c.wait) .. " left on its cooldown") or "")
end

-- Where your hearthstone goes, as a point: only when it's an inn Flow knows.
function H:BindPoint()
    local bind = GetBindLocation and GetBindLocation()
    if not bind then return nil end
    for _, inn in ns:Each("innkeeper") do
        if H:BoundTo(inn, bind) then
            local p = ns.places and ns.places:Points(inn.name)[1]
            if p and p.map then return p, bind end
        end
    end
    return nil
end

-- Seconds left on the hearthstone's cooldown; nil when you carry none or the game won't say.
function H:CooldownLeft()
    -- (ns.api.Count: GetItemCount is gone as a global on Forever, so the bare
    -- call made every estimate "no hearthstone".)
    if ns.api.Count(H.ITEM) <= 0 then return nil end
    local get = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if not get then return nil end
    local ok, start, duration = pcall(get, H.ITEM)
    local A = ns.api
    start, duration = ok and A.Safe(start) or nil, ok and A.Safe(duration) or nil
    if type(start) ~= "number" or type(duration) ~= "number" then return nil end
    if start == 0 or duration == 0 then return 0 end
    return math.max(0, start + duration - GetTime())
end

-- (26.51.25) Both walks by the ways between maps (Gates.lua G.Walk), as the arrow and the walk-or-fly
-- choice count them: yours to the spot (never less than directYd) and the one on from the inn. From
-- Desolace to Thunder Bluff the straight line runs over the mountains (1,208 yd); the way on foot Flow
-- knows goes by Stonetalon and the Barrens. -> directYd, the walk from the inn
local function weighWalks(nav, bindMap, c1, ax, ay, map, c2, bx, by, directYd)
    local bindYd = math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
    local G = ns.gates
    if not (G and G.Walk) then return directYd, bindYd end
    local spot = { cont = c2, wx = bx, wy = by, map = map }
    bindYd = G.Walk({ cont = c1, wx = ax, wy = ay, map = bindMap }, spot) or bindYd
    local here = nav.PlayerPos and nav:PlayerPos()
    local mine = here and G.Walk(here, spot)
    if mine and (not directYd or mine > directYd) then directYd = mine end
    return directYd, bindYd
end

-- The estimate line for a place directYd away, or nil.
function H:Advice(map, x, y, directYd)
    local ok, text = pcall(function()
        local nav = ns.nav
        local p, bind = H:BindPoint()
        if not (nav and p) then return nil end
        local c1, ax, ay = nav:ToWorld(p.map, p.x, p.y)
        local c2, bx, by = nav:ToWorld(map, x, y)
        if not (c1 and c2 and c1 == c2 and ax and bx) then return nil end
        local walk, bindYd = weighWalks(nav, p.map, c1, ax, ay, map, c2, bx, by, directYd)
        return H.AdviceText(H.Compare(walk, bindYd, H:CooldownLeft(), H.Speed(nav)), bind)
    end)
    return ok and text or nil
end

-- For the arrow itself (0.35.198): how many seconds the hearthstone saves on
-- the way to a spot, when it's clearly the quicker way (H.Compare), and
-- where it's set; nil otherwise. tools\route-check.ps1 found a 2,100 yd walk
-- back to Thunder Bluff with the stone set there and ready: the estimate was
-- only in the arrow's panel, which you have to open to see.
-- (0.35.738) Your own speed, as the travel estimate in the diagnostics has it (Transit.lua): (26.53.26) your long walks',
-- not the last step's, so the stone isn't offered and taken back as you change form (TripSpeed.lua); else a run.
function H.Speed(nav)
    local s = nav and nav.TripSpeed and nav.TripSpeed()
    if type(s) == "number" and s > 0 then return s end
    return (nav and nav.RUN_SPEED) or 7
end
function H:Saves(map, x, y, directYd)
    local ok, saving, bind = pcall(function()
        local nav = ns.nav
        local p, where = H:BindPoint()
        if not (nav and p) then return nil end
        local c1, ax, ay = nav:ToWorld(p.map, p.x, p.y)
        local c2, bx, by = nav:ToWorld(map, x, y)
        if not (c1 and c2 and c1 == c2 and ax and bx) then return nil end
        local walk, bindYd = weighWalks(nav, p.map, c1, ax, ay, map, c2, bx, by, directYd)
        local c = H.Compare(walk, bindYd, H:CooldownLeft(), H.Speed(nav))
        if c and c.better then return c.saving, where end
        return nil
    end)
    if not ok then return nil end
    return saving, bind
end
-- Pure: the few words beside the arrow.
function H.Cue(saving, bind)
    if not saving then return nil end
    return string.format("Hearthstone (%s) is about %s quicker", bind or "your inn", span(saving))
end

-- A city's inn (0.35.777): "I don't know if we should be suggesting major cities ... it's kind of weird to quest in a
-- city ... if it makes sense to set the Hearthstone there, but that's not where I'm questing right now, it doesn't
-- make sense." So a capital needs at least this many of your steps ahead round it, not counting the ones inside a
-- city (HearthWhere.lua W.Better).
-- (Until Hearthstone suggestions that was the route's next ten steps, and any quest open in a ticked zone across the
-- sea refused the inn outright: "you'll go back there, and the hearthstone is how". Both stood in for weighing the
-- two homes, which is what's done now: with more left to do back home than here, your home still wins.)
H.CITY_STEPS = 5

-------------------------------------------------------------------------------
-- Once a visit (0.35.777): an inn offered and passed up (you left its zone without setting your home there)
-- isn't offered again until the zones you ticked change, or a lot more of your steps are round it.
-------------------------------------------------------------------------------
-- Pure: the zones you ticked, as one word ("1411,1413,...").
function H.ZonesSig(sel)
    local list = {}
    for z, on in pairs(sel or {}) do if on then list[#list + 1] = tostring(z) end end
    table.sort(list)
    return table.concat(list, ",")
end
-- Pure: passed up already? passed: { [innKey] = sig, or { sig, round = the steps round it then } }; round: now.
function H.PassedUp(passed, key, sig, round)
    local p = type(passed) == "table" and key ~= nil and passed[key] or nil
    if type(p) == "table" then
        if p.round and round and round >= p.round * H.LEAD_TIMES and round >= p.round + H.LEAD_MIN then return false end
        p = p.sig
    end
    return p ~= nil and p == sig
end
local function zonesSig() return H.ZonesSig(ns.db and ns.db.nav and ns.db.nav.zonesOn) end
ns:On("ZONE_CHANGED_NEW_AREA", function()
    local o = H.offered
    if not (o and ns.db and ns.db.hearth) then return end
    local zone = GetZoneText and GetZoneText()
    if not zone then return end
    if zone == o.zone then o.been = true return end   -- (offered from next door, and now you're there)
    if not o.been then return end
    ns.db.hearth.passed = ns.db.hearth.passed or {}
    ns.db.hearth.passed[o.key] = { sig = o.sig, round = o.round }
    H.offered = nil
    ns:Log("hearth", string.format("passed up %s: not offered again until your zones or your steps round it change", tostring(o.key)))
end)

-- One setting for the route menu's tick, Flow Settings' and /flow hearth on|off.
function H.On() return not (ns.db and ns.db.hearth and ns.db.hearth.off) end
function H.SetOn(on)
    ns.db.hearth.off = not on
    if not on then H.offered, H.why = nil, nil end
    if ns.nav and ns.nav.Ticked then ns.nav.Ticked("hearthstone suggestions") end
end
H.LABEL = "Hearthstone suggestions"
H.TIP = "Suggests the inn your hearthstone saves you the most travelling at, for the steps ahead of you: a line on the crossing's step when it's across the sea, "
    .. "and a \"Set hearthstone\" step once you're near an inn that's clearly better than your home. Off: neither."
ns:Register("routeKind", "hearth", { order = 60.5, default = true, label = H.LABEL, short = "hearthstone suggestions", tip = H.TIP,
    get = H.On, set = function(on) H.SetOn(on) end,
    match = function(g) return g.provider == "hearth" end })
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck{ group = "route", topic = "travel.route", label = H.LABEL, tip = H.TIP, note = "(also in the route menu)",
        general = "it's about your route, wherever you see it",
        synonyms = { "hearth", "inn", "innkeeper", "home", "set hearthstone" },
        get = H.On, set = function(on) H.SetOn(on) end }
end

-- The inn to offer where you are, by the answer kept (HearthWhere.lua). Its zone is the one you're in, or it's
-- right beside you; or a crossing's card named it and you've landed near it. -> the inn's key and lines, or nil and why
function H.Choose(zone, now, sig)
    local W, N = ns.hearthWhere, ns.nav
    local why
    local best
    for _, e in ipairs(now.ranked) do
        local inn = ns:Get("innkeeper", e.key)
        local promised = W.Promised(e.key)
        local reach = e.inn.spot.cont == now.me.cont and e.reach or math.huge
        if inn and e.key ~= now.home and not H:BoundTo(inn, now.bind)
            and (inn.zone == zone or reach <= W.BESIDE or (promised and reach <= W.ON_WAY)) then
            local _, home, ok, no = W.Judge(e.key, now.ranked, promised)
            local homeInn = home and ns:Get("innkeeper", home.key) or nil
            local zoneId = N.ZoneOf and N.ZoneOf(e.inn.spot.map) or nil
            local picked = promised or not (zoneId and N.ZoneOn) or (N.ZoneOn(zoneId) and true or false)
            local work = W.Work(now.steps, e, home)
            -- (0.35.622) An inn Flow learned from you (H.LearnedInns): your quests there were taken before it
            -- knew the inn, so more of your route's steps near it than near your home counts as taken here.
            -- (0.35.776) Only a quest taken here with an objective round this inn says you're questing from it.
            -- And so do enough steps ahead round it, wherever you took them.
            local accepted = promised or work.here >= W.MANY or (inn.learned and work.here > work.home)
                or H.AcceptedAt(e.key, function(id) return H.QuestingNear(N:Goals() or {}, id, inn, H.Between) end) or false
            if ok and not picked then ok, no = false, string.format("%s isn't one of your zones (Flow Router, Zones)", tostring(inn.zone)) end
            if ok and not accepted then ok, no = false, "no quest you took by it has objectives round it (a dungeon's, a hand-in, or elsewhere: you're passing through)" end
            if ok and not H.Offer(inn, homeInn, W.Apart(e, home), work, picked, accepted) then
                ok, no = false, string.format("your home keeps its place: %d steps to quest at are nearer this inn, %d nearer your home", work.here, work.home)
            end
            local passed = ok and H.PassedUp(ns.db.hearth.passed, e.key, sig, e.round)
            if passed then
                ok, no = false, "you passed it up last time (offered again when your zones or your steps round it change)"
            end
            -- (The one offered already stays, while it's still right: the list's order moves as you do.)
            if ok and (not best or (H.offered and H.offered.key == e.key)) then best = { e = e, home = home, inn = inn } end
            if not ok then why = why or string.format("no step at %s: %s", inn.name, tostring(no)) end
            if passed and not best then return nil, why end   -- (the best one passed up: not a lesser one next door instead)
        end
    end
    return best, why
end

local function hearthStep(now)
    H.why = nil
    local zone = GetZoneText and GetZoneText()
    if not (now and zone and now.bind) then
        H.why = "no step: your steps can't be weighed here (no place on the map, or no home)"
        return nil
    end
    local sig = zonesSig()
    local best, why = H.Choose(zone, now, sig)
    if not best then
        H.why = why
        if H.offered and H.offered.zone ~= zone then H.offered = nil end
        return nil
    end
    local W, N = ns.hearthWhere, ns.nav
    local e, inn = best.e, best.inn
    local been = inn.zone == zone or (H.offered and H.offered.key == e.key and H.offered.been) or nil
    H.offered = { key = e.key, zone = inn.zone, sig = sig, round = e.round, been = been }
    local details = W.CardLines(e, best.home, now.bind, N.RUN_SPEED, N.FormatSeconds)
    -- (26.52.82) "I don't think that there's a trainer for druids in Undercity": said before you choose it.
    local okC, city = pcall(function() return ns.trainTrip.InnLine(inn, e.inn.spot.map) end)
    if okC and city then details[#details + 1] = city end
    details[#details + 1] = "To set it: talk to the innkeeper and choose \"Make this inn your home\"."
    details[#details + 1] = "Leave without setting it and it isn't suggested again for now. \"" .. H.LABEL .. "\" in the route menu turns these off."
    local points = ns.places:Points(inn.name)
    for _, pt in ipairs(points) do pt.npc = inn.name end   -- (who stands there: StepSay.lua)
    return { {
        key = "hearth:" .. e.key, weight = 1.1, points = points,
        title = "Set hearthstone",
        text = string.format("Set hearthstone: %s (%s)", inn.name, inn.town),
        because = "For the steps ahead of you, this inn saves more travelling than the one your hearthstone is set to.",
        details = details,
    } }
end
ns:Register("navGoal", "hearth", {
    collect = function()
        if not (H.On() and ns.hearthWhere) then return nil end
        local ok, now = pcall(ns.hearthWhere.Look)
        return hearthStep(ok and now or nil)
    end,
    -- The route's own refresh weighs the inns a piece a frame, with the same answer.
    slices = function()
        if not (H.On() and ns.hearthWhere) then return nil end
        return ns.nav.Sliced(function(pause) return hearthStep(ns.hearthWhere.Look(pause)) end, ns.hearthWhere.SLICE_MS)
    end,
})

-- Yards from you to a map spot, and between an inn and a map spot; nil when
-- they can't be measured (another continent, no position).
local function worldOf(pt)
    local nav = ns.nav
    if not (nav and nav.ToWorld and pt and pt.map) then return nil end
    local ok, cont, wx, wy = pcall(nav.ToWorld, nav, pt.map, pt.x, pt.y)
    if ok and cont and wx then return cont, wx, wy end
    return nil
end
function H.YardsFromYou(pt)
    local p = ns.nav and ns.nav.PlayerPos and ns.nav:PlayerPos()
    local cont, wx, wy = worldOf(pt)
    if not (p and p.wx and cont and p.cont == cont) then return nil end
    return math.sqrt((p.wx - wx) ^ 2 + (p.wy - wy) ^ 2)
end
function H.Between(inn, pt)
    local a = ns.places and ns.places:Points(inn.name)[1]
    local c1, ax, ay = worldOf(a)
    local c2, bx, by = worldOf(pt)
    if not (c1 and c2 and c1 == c2) then return nil end
    return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

-- One line for /flow nav why and the diagnostics: where your home is and
-- whether the stone is ready.
function H.Line()
    local bind = GetBindLocation and GetBindLocation()
    local _, home = H:Home(bind)
    local left = H:CooldownLeft()
    return string.format("hearthstone: set to %s (%s); %s%s", tostring(bind),
        home and (home.name .. (home.city and ", a city" or "")) or "not an inn Flow knows",
        left == nil and "cooldown unknown" or (left <= 0 and "ready" or string.format("ready in %d min", math.ceil(left / 60))),
        H.why and ("; " .. H.why) or "")
end

-- The step was under "Repair, selling, hearthstone" until it had a tick of its own: unticked there, it stays off.
-- Pure: once per saved data.
function H.OwnTick(saved)
    local h = saved.hearth
    if h.ownTick then return end
    h.ownTick = true
    if h.off == nil and saved.nav and saved.nav.kinds and saved.nav.kinds.town == false then h.off = true end
end
ns:OnLoad(function(saved)
    saved.hearth = saved.hearth or {}
    saved.hearth.accepted = saved.hearth.accepted or {}
    H.OwnTick(saved)
end)

-------------------------------------------------------------------------------
-- Accepting quests by an inn is what asks for the step (0.35.392)
--
-- "I started doing quests in Camp Taurajo, and it didn't tell me to make my
-- hearthstone there ... when a user starts accepting quests in a new area,
-- that becomes the central point, and that's our trigger. Otherwise it can
-- be really annoying, telling them to set their hearthstone in all these
-- random locations."
--   * The step is only offered at an inn you've accepted a quest near
--     (within H.NEAR yards), remembered for this character.
--   * That also lets it be offered at a second inn of the zone your home is
--     in (Camp Taurajo with your home at the Crossroads), when more of your
--     quests' steps are round it than round your home.
-------------------------------------------------------------------------------
H.NEAR = 500
-- Pure: the inn a quest was accepted by: the nearest within reach, or nil.
--   inns: { { key, yards } } (yards: from you to it, nil: can't tell)
function H.NearestInn(inns, reach)
    local best
    for _, i in ipairs(inns or {}) do
        if i.yards and i.yards <= (reach or H.NEAR) and (not best or i.yards < best.yards) then best = i end
    end
    return best and best.key or nil
end
-- (0.35.776) "Even if we accept a quest or two ... is it part of a chain? Are we doing a dungeon set? How do
-- we differentiate that?" Going, Going, Guano!, taken in the Undercity, made it an inn you were "questing
-- from", though its objectives are inside Razorfen Downs. Now the quests taken by an inn are kept by
-- number, and only one with an objective round the inn (on your route, not a hand-in, not locked: H.Counts;
-- within H.WORK_NEAR yards) says you're questing from there. A dungeon's, a chain's next part elsewhere, a
-- quest to hand in: passing through. questing(id) -> true for such a quest (nil: any counts).
function H.AcceptedAt(key, questing)
    local a = key ~= nil and ns.db and ns.db.hearth and ns.db.hearth.accepted and ns.db.hearth.accepted[key]
    if type(a) ~= "table" then return false end   -- (a bare count, from before 0.35.776: can't tell which quests)
    for id in pairs(a) do if not questing or questing(id) then return true end end
    return false
end
-- Pure: has quest `id` an objective within `near` yards of the inn? goals: the route's steps; innPt: the inn (as dist takes it);
-- dist(innPt, pt) -> yards or nil.
function H.QuestingNear(goals, id, innPt, dist, near)
    local prefix = tostring(id) .. ":"
    for _, g in ipairs(goals or {}) do
        if type(g.key) == "string" and g.key:sub(1, #prefix) == prefix and H.Counts(g, nil) then
            for _, pt in ipairs(g.points or {}) do
                local d = dist(innPt, pt)
                if d and d <= (near or H.WORK_NEAR) then return true end
            end
        end
    end
    return false
end
-- The quest a QUEST_ACCEPTED is about: its number (the event gives the log line and the number, or one of them).
function H.AcceptedId(a, b)
    if tonumber(b) then return tonumber(b) end
    local n = tonumber(a)
    if not n then return nil end
    if n > 100 then return n end
    local ok, _, _, _, _, _, _, _, id = pcall(GetQuestLogTitle or function() end, n)
    return ok and tonumber(id) or nil
end
-- You accepted a quest: noted for the inn you're by. -> its key, or nil
function H.NoteAccept(questId)
    if not (ns.db and ns.db.hearth and ns.places) then return nil end
    local inns = {}
    for key, inn in ns:Each("innkeeper") do
        local pts = ns.places:Points(inn.name)
        if pts and pts[1] then inns[#inns + 1] = { key = key, yards = H.YardsFromYou(pts[1]) } end
    end
    local key = H.NearestInn(inns)
    if not key then return nil end
    ns.db.hearth.accepted = ns.db.hearth.accepted or {}
    if type(ns.db.hearth.accepted[key]) ~= "table" then ns.db.hearth.accepted[key] = {} end   -- (0.35.776: by quest)
    if questId then ns.db.hearth.accepted[key][questId] = true end
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a quest accepted by an inn") end
    return key
end
ns:On("QUEST_ACCEPTED", function(a, b)
    local id = H.AcceptedId(a, b)
    if C_Timer and C_Timer.After then C_Timer.After(0.5, function() pcall(H.NoteAccept, id) end) end
end)
ns:PerCharacter("hearth.accepted")
ns:PerCharacter("hearth.passed")   -- (0.35.777: inns you passed up, H.PassedUp)

-- Setting it removes the step. (The innkeeper you're talking to tells Flow
-- what the game calls this home.)
ns:On("HEARTHSTONE_BOUND", function()
    local bind = GetBindLocation and GetBindLocation()
    ns:Debug("hearthstone set to " .. tostring(bind))
    -- (0.35.425: "accepted a quest by this inn" counts from when you last set
    -- your home. It never ran out: quests taken at the Crossroads days ago
    -- still made its inn one you were "questing from".)
    if ns.db and ns.db.hearth then ns.db.hearth.accepted = {} end
    H.offered = nil   -- (0.35.777: set, not passed up)
    local who = UnitName and (UnitName("npc") or UnitName("target"))
    if type(who) == "string" then pcall(H.Learn, bind, who) end
    if ns.nav then ns.nav.Ticked("your hearthstone was set") end
end)

ns.commands.hearth = function(arg)
    arg = (arg or ""):lower()
    if arg == "on" or arg == "off" then
        H.SetOn(arg == "on")
        ns:Print("hearthstone suggestions " .. arg)
    else
        ns:Print("hearthstone: " .. tostring(GetBindLocation()) .. ". Suggestions "
            .. (H.On() and "on" or "off") .. ". /flow hearth on|off")
    end
end

-- (0.35.622) Every innkeeper you've talked to is an inn the hearthstone step knows. "I also still have not
-- set my Hearthstone to Ashenvale ... should we be doing that now?" Splintertree Post's innkeeper wasn't
-- in the list above, so Ashenvale never offered the step; Flow had learned her (Places.lua) all along.
-- Registered at login from what you've learned (and what Flow players shared), named for the zone the
-- game gives her map; the name the game gives your home there is learned when you set it (H.Learn).
-- Pure: the inns to add: places { [name] = { map, roles... } }, hasRole(spot, "inn"), known { [name] = true },
-- zoneOf(map) -> zone name. -> { [key] = def }
function H.LearnedInns(places, hasRole, known, zoneOf)
    local out = {}
    for name, spot in pairs(places or {}) do
        if type(spot) == "table" and spot.map and hasRole(spot, "inn") and not known[name] then
            local zone = zoneOf(spot.map)
            if zone then out["learned:" .. name] = { name = name, id = spot.id, zone = zone, town = zone, learned = true } end
        end
    end
    return out
end
ns:OnLoad(function()
    if not (ns.places and ns.places.HasRole and C_Map and C_Map.GetMapInfo) then return end
    local known = {}
    for _, inn in ns:Each("innkeeper") do known[inn.name] = true end
    local zoneOf = function(map)
        local ok, info = pcall(C_Map.GetMapInfo, map)
        return ok and info and info.name or nil
    end
    local okA, adds = pcall(H.LearnedInns, ns.db.places, ns.places.HasRole, known, zoneOf)
    for key, def in pairs(okA and adds or {}) do pcall(ns.Register, ns, "innkeeper", key, def) end
end)
