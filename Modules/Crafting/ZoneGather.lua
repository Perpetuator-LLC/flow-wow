-------------------------------------------------------------------------------
-- Flow - Crafting/ZoneGather.lua
-- What each of your gathering professions offers in the zone you're in (26.52.108).
--
-- "If I could show like ranges of where mobs are for certain levels or for types of loot, like what am I going to get
-- if I skin in this area? ... Because right now it just shows my herbalism, and that's not really a complete picture
-- of what all I can do in the zone."
--
-- ZG.Of(prof) is that list, a line a kind. Nav/ProfDrawer.lua shows it at the top of the Flow Router. A kind:
--   key     its place's key on the map ("gather:Skinning:Highland Strider")
--   name    what the line says; right: the words at its right
--   up      does it still raise your skill (nil: Flow can't say)
--   order   the higher, the better for your skill: the list's order (it doesn't change as you walk)
--   points  where it is ({ cont, wx, wy, map, spot, fill }); near, d: the nearest of them, and its yards
--   lines   its tooltip under the name: { { text, colour } }, or a function giving them
--   apart   true: not one of the profession's own (the beasts not tried yet): the profession's line doesn't light it
--   first   true: before all the others (what makes the water here fishable: FishSkill.lua)
--
-- Where each comes from:
--   Herbalism, Mining  Nearby.lua: Questie's spots and the ones you gathered at; only what your skill can gather.
--   Skinning  the beasts you've skinned (DropLog.lua: what each gave you), and the beasts you've met and not tried.
--             No data Flow reads says what can be skinned, nor what it gives: Questie has where a mob lives and its
--             level, not its kind. So Flow keeps each beast the game shows you (ns.db.beasts, by its number, for all
--             your characters) and asks Questie where that one lives. What it needs is the first game's rule by level
--             (SkinLog.lua).
--   Fishing   the zone's own numbers and catches (MapZoneLevels.lua, MapZoneFish.lua: the first game's records), and
--             the places where you've caught something.
-- Another profession: ns:Register("zoneGather", "<profession>", { order = n, kinds = fn(ctx) -> kinds, more to look up, note, about,
-- none = why there's nothing, nowhere = why a kind that's here has no place (the line on the cleared map: M.NoneText) }).
-- about: { brief = the note for the drawer's one line, on = a bonus on you, tip(ctrl) -> more lines for the tab's tooltip }.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local ZG = {}
ns.zoneGather = ZG

ZG.EVERY = 2        -- seconds a list is kept
ZG.APART = 40       -- yards: spots nearer each other than this are one on the map
ZG.MAX = 120        -- spots a kind (or a whole profession) puts on the map
ZG.RESOLVE = 12     -- beasts looked up in Questie at a time

ns:OnLoad(function(saved) saved.beasts = saved.beasts or {} end)
local function beasts() return ns.db.beasts or {} end

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- Points far enough apart to tell on the map, at most `max`, spread over all of them.
function ZG.Thin(points, apart, max)
    apart, max = apart or ZG.APART, max or ZG.MAX
    local seen, out = {}, {}
    for _, p in ipairs(points or {}) do
        local key = string.format("%s:%d:%d", tostring(p.cont), math.floor(p.wx / apart), math.floor(p.wy / apart))
        if not seen[key] then seen[key] = true; out[#out + 1] = p end
    end
    if #out <= max then return out end
    local some = {}
    for i = 1, max do some[i] = out[math.floor((i - 1) * #out / max) + 1] end
    return some
end
-- The nearest of these points to you. -> point, yards
function ZG.Nearest(points, me)
    local best, at
    for _, p in ipairs(points or {}) do
        if me and p.cont == me.cont then
            local d = (p.wx - me.wx) ^ 2 + (p.wy - me.wy) ^ 2
            if not best or d < best then best, at = d, p end
        end
    end
    return at, best and math.sqrt(best) or nil
end
-- The kinds in the order they're shown: what raises your skill, then the rest; the best for it first.
function ZG.Sort(kinds)
    table.sort(kinds, function(a, b)
        if (a.first or false) ~= (b.first or false) then return a.first == true end
        if (a.apart or false) ~= (b.apart or false) then return not a.apart end
        if (a.up ~= false) ~= (b.up ~= false) then return a.up ~= false end
        if (a.order or 0) ~= (b.order or 0) then return (a.order or 0) > (b.order or 0) end
        return a.name < b.name
    end)
    return kinds
end

-- "30-31", "30"; nil: not known.
function ZG.Levels(lo, hi)
    if not lo then return nil end
    return (hi and hi ~= lo) and string.format("%d-%d", lo, hi) or tostring(lo)
end
-- What skinning one kind has given you, the commonest first. e: its place in the loot log; nameOf(id) -> name or nil.
-- -> { { id, n, name } }
function ZG.Skins(e, nameOf)
    local out = {}
    for id, n in pairs(e and e.k or {}) do out[#out + 1] = { id = id, n = n, name = nameOf(id) or ns.itemName.Say(id) } end
    table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.id < b.id end)
    return out
end
-- In words: "Medium Leather 9, Heavy Leather 2" of 11 skinned; a share once there are enough to call it one.
function ZG.SkinLines(e, nameOf)
    local skins, s = ZG.Skins(e, nameOf), e and e.s or 0
    if s == 0 or #skins == 0 then return { "The game lets you skin it. Flow has no skin of yours from it to count yet." } end
    local enough = s >= ns.dropLog.ENOUGH
    local out = { string.format("You've skinned %d%s:", s, enough and "" or ", too few to call it a share") }
    for _, k in ipairs(skins) do
        out[#out + 1] = string.format("  %s from %d%s", k.name, k.n, enough and (" (" .. ns.dropLog.Share(k.n, s) .. ")") or "")
    end
    return out
end

-- What Flow keeps of a beast the game shows you, or nil: not one worth asking about.
--   o: { id, name, kind (the game's creature type), attack (you can attack it), owned (someone's pet) }
function ZG.Keep(store, o)
    if not (o and o.id and type(o.name) == "string" and o.name ~= "") then return false end
    if not (o.kind and ns.skinLog.KINDS[o.kind]) or o.owned or o.attack ~= true then return false end
    if store[o.id] == o.name then return false end
    store[o.id] = o.name
    return true
end

-- The beasts here, one kind a name. here: { { name, lo, hi, elite, points } } (one an NPC number); log: ns.db.dropLog
-- -> known (skinned, or the game says you can), untried ({ name, lo, hi, points })
function ZG.Beasts(here, log)
    local by, known, untried = {}, {}, {}
    for _, b in ipairs(here or {}) do
        local e = log and log[b.name]
        local yes = e ~= nil and e.g == "Skinning"
        local no = e ~= nil and ((e.g ~= nil and not yes) or (not yes and (e.no or 0) >= ns.skinLog.NO_AFTER))
        if not no then
            local k = by[b.name]
            if not k then
                k = { name = b.name, entry = e, points = {} }
                by[b.name] = k
                local list = yes and known or untried
                list[#list + 1] = k
            end
            if b.lo then k.lo, k.hi = math.min(k.lo or b.lo, b.lo), math.max(k.hi or b.hi or b.lo, b.hi or b.lo) end
            k.elite = k.elite or b.elite
            for _, p in ipairs(b.points or {}) do k.points[#k.points + 1] = p end
        end
    end
    return known, untried
end

-------------------------------------------------------------------------------
-- Beasts: met, and where they live
-------------------------------------------------------------------------------
function ZG.See(unit)
    local id = ns.dropTip.NpcId(A.Safe(UnitGUID(unit)))
    if not id or beasts()[id] then return false end
    local kind = A.Safe(UnitCreatureType and UnitCreatureType(unit))
    if not (kind and ns.skinLog.KINDS[kind]) then return false end
    local new = ZG.Keep(beasts(), { id = id, name = A.Safe(UnitName(unit)), kind = kind,
        attack = A.Safe(UnitCanAttack and UnitCanAttack("player", unit)),
        owned = UnitPlayerControlled and A.Safe(UnitPlayerControlled(unit)) and true or false })
    if new then ZG.Forget() end
    return new
end
ns:On("PLAYER_TARGET_CHANGED", function() pcall(ZG.See, "target") end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() pcall(ZG.See, "mouseover") end)
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) pcall(ZG.See, unit) end)

-- The beasts skinned before Flow kept their numbers: only their names are known. Services.lua's one pass over
-- Questie's people offers each it reads (S:Scan), and the ones with such a name are kept.
local function wanted(name)
    local e = ns.db.dropLog and ns.db.dropLog[name]
    return e ~= nil and e.g == "Skinning"
end
function ZG.Offer(id, name)
    if type(name) ~= "string" or not wanted(name) or beasts()[id] then return false end
    beasts()[id] = name
    ZG.Forget()
    return true
end
-- Is there one skinned with no number yet? (Then that pass is worth making, once a session.)
function ZG.Missing(store, log)
    local have = {}
    for _, name in pairs(store or {}) do have[name] = true end
    for name, e in pairs(log or {}) do
        if e.g == "Skinning" and not have[name] then return true end
    end
    return false
end
local asked = false
local function askOnce()
    if asked then return end
    asked = true
    if ZG.Missing(beasts(), ns.db.dropLog) and ns.services and ns.services.Scan then
        ns.perf.After(1, function() pcall(ns.services.Scan, ns.services) end)
    end
end

-- One beast from Questie: { name, lo, hi, elite, spawns = { [zone's map] = { { x, y } } } }; false: it hasn't it.
local looked = {}     -- [npc number] = that, this session
local function look(id)
    local npc = ns.quests:QuestieGet("GetNPC", id)
    if type(npc) ~= "table" or type(npc.spawns) ~= "table" then return false end
    local b = { name = npc.name or beasts()[id], lo = tonumber(npc.minLevel), hi = tonumber(npc.maxLevel),
                elite = (tonumber(npc.rank) or 0) >= 1 and tonumber(npc.rank) ~= 4, spawns = {} }
    for area, list in pairs(npc.spawns) do
        local map = ns.quests:UiMapForArea(area)
        if map then
            b.spawns[map] = b.spawns[map] or {}
            for _, c in ipairs(list) do
                if c[1] and c[1] >= 0 then table.insert(b.spawns[map], { c[1] / 100, c[2] / 100 }) end
            end
        end
    end
    return b
end
-- (26.53.16) The zone a beast you've met lives in most: its map, how many places it has there and the places, or nil.
function ZG.HomeOf(name)
    local map, most, places
    for id, n in pairs(beasts()) do
        if n == name then
            if looked[id] == nil then
                local ok, got = pcall(look, id)
                looked[id] = ok and got or false
            end
            for m, list in pairs(looked[id] and looked[id].spawns or {}) do
                if #list > (most or 0) then map, most, places = m, #list, list end
            end
        end
    end
    return map, most, places
end
-- The beasts Flow knows of that live in this zone. -> { { name, lo, hi, elite, points } }, and how many are still to be
-- looked up (a few at a time: the rest come with the next look)
function ZG.Here(zone)
    local out, left, n = {}, 0, 0
    for id, name in pairs(beasts()) do
        local b = looked[id]
        if b == nil then
            if n < ZG.RESOLVE then
                n = n + 1
                local ok, got = pcall(look, id)
                b = ok and got or false
                looked[id] = b
            else left = left + 1 end
        end
        local list = b and b.spawns[zone]
        if list and #list > 0 then
            local pts = {}
            for _, c in ipairs(list) do
                local cont, wx, wy = ns.nav:ToWorld(zone, c[1], c[2])
                if wx then pts[#pts + 1] = { cont = cont, wx = wx, wy = wy, map = zone } end
            end
            -- (The game's own name for it: what the loot log goes by.)
            out[#out + 1] = { name = name, lo = b.lo, hi = b.hi, elite = b.elite, points = pts }
        end
    end
    return out, left
end

-------------------------------------------------------------------------------
-- The professions
-------------------------------------------------------------------------------
local function nameOf(id) return A.ItemInfo and (A.ItemInfo(id)) or nil end

-- Herbs and ore. ctx: { prof, rank, max, unsure, me, map, zone }
function ZG.Nodes(ctx)
    local NB = ns.nearby
    local by, out = {}, {}
    for _, s in ipairs(NB.Spots(ctx.map)) do
        if s.prof == ctx.prof then
            local k = by[s.name]
            if not k then
                local need = s.skill or 1
                local up = NB.SkillUp(need, ctx.rank)
                k = { name = s.name, up = up, order = need, points = {}, node = true }
                k.lines = function(kind)
                    return {
                        { string.format("It needs %s %d, you have %d.", ctx.prof, need, ctx.rank) },
                        { up and string.format("It still raises your skill, until about %d.", need + 100)
                            or string.format("It stopped raising your skill at about %d.", need + 100) },
                        { string.format("%d place%s in this zone where one can grow or appear%s.", kind.count, kind.count == 1 and "" or "s",
                            kind.learned and string.format(", %d of them learned from your own gathering", kind.learned) or "") },
                    }
                end
                by[s.name] = k
                out[#out + 1] = k
            end
            k.points[#k.points + 1] = { cont = s.cont, wx = s.wx, wy = s.wy, map = s.map, spot = s }
            if s.learned then k.learned = (k.learned or 0) + 1 end
        end
    end
    return out
end

-- Beasts to skin.
function ZG.Hides(ctx)
    askOnce()
    local S = ns.skinLog
    local here, left = ZG.Here(ctx.zone)
    local known, untried = ZG.Beasts(here, ns.db.dropLog)
    local rank, max, unsure, bonus = S.Skill(ctx.prof)
    local out = {}
    for _, b in ipairs(known) do
        local skins = ZG.Skins(b.entry, nameOf)
        local text, band = S.Line({ prof = ctx.prof, sure = true, level = b.hi, myLevel = ctx.level, rank = rank or ctx.rank, max = max, unsure = unsure,
            bonus = bonus, rec = ns.db.skins and ns.db.skins[ctx.prof] })
        local levels = ZG.Levels(b.lo, b.hi)
        out[#out + 1] = {
            id = b.name, name = b.name .. (levels and (" " .. levels) or "") .. (b.elite and " (elite)" or ""),
            right = skins[1] and skins[1].name or nil, order = b.hi, points = b.points,
            up = band and band ~= "grey" and band ~= "red" or (band and false) or nil,
            lines = function(kind)
                local l = {}
                for _, w in ipairs(ZG.SkinLines(b.entry, nameOf)) do l[#l + 1] = { w } end
                if text then l[#l + 1] = { (b.lo ~= b.hi and ("At level " .. b.hi .. ": ") or "") .. text, band and S.COLOR[band] } end
                l[#l + 1] = { "What it needs is the first game's rule by its level, not something the game has said.", ns.theme.muted }
                l[#l + 1] = { string.format("%d place%s in this zone where they live.", kind.count, kind.count == 1 and "" or "s") }
                return l
            end,
        }
    end
    if #out == 0 and #untried == 0 and not (ns.quests.QuestieDB and ns.quests.QuestieDB()) then
        return out, nil, "Flow needs Questie to know where beasts live"
    end
    if #untried > 0 then
        table.sort(untried, function(a, b) return a.name < b.name end)
        local pts = {}
        for _, b in ipairs(untried) do for _, p in ipairs(b.points) do pts[#pts + 1] = p end end
        out[#out + 1] = {
            id = "?", apart = true, points = pts, right = "",
            name = string.format("Not tried yet: %d kind%s of beast", #untried, #untried == 1 and "" or "s"),
            lines = function()
                local l = { { "You've met these here and never skinned one, so Flow can't say if you can or what they give. Skin one and it gets a line of its own." } }
                for i, b in ipairs(untried) do
                    if i > 12 then l[#l + 1] = { string.format("and %d more", #untried - 12) } break end
                    local levels = ZG.Levels(b.lo, b.hi)
                    l[#l + 1] = { b.name .. (levels and (" " .. levels) or "") .. (b.elite and " (elite)" or "") }
                end
                return l
            end,
        }
    end
    return out, left > 0
end

-- (26.53.96) With Fishing in focus: where to level and where the catch is best, wherever you are; a click goes there.
local function places()
    local FP, out = ns.fishPlan, {}
    local a = ns.profFocus.Picked("Fishing") and FP.Now()
    for i, r in ipairs(a and a.lead and FP.Rows(a) or {}) do
        local goes = r.p.zone == a.zone
        out[i] = { id = "place" .. r.p.zone, first = true, apart = true, order = 10 - i, name = FP.HEAD[r.what] .. ": " .. r.p.name,
            right = r.p.here and "here" or FP.Mins(r.p.sec), points = { r.p.pt }, goesThere = goes, picked = a.why == "pick" and goes or nil,
            pick = function() FP.Pick(r.p.zone) end, lines = function()
                local l = { { r.words }, { FP.SpotWords(r.p) } }
                if r.also then l[#l + 1] = { "Best catch there too: " .. r.also } end
                if goes then l[#l + 1] = { "Your Fishing step goes there.", ns.skinLog.COLOR.green } end
                return l
            end }
    end
    return out
end
-- Fish. (The needs and the catches are the first game's.)
function ZG.Fish(ctx)
    local ZL = ns.mapZoneLevels
    local z = ZL and ZL.ZONES[ctx.zone]
    local need = z and z[4]
    if not need then return places() end
    local pts = {}
    for _, s in ipairs(ns.db.fishSpots or {}) do
        if ns.nav.ZoneOf(s.map) == ctx.zone then
            local cont, wx, wy = ns.nav:ToWorld(s.map, s.x, s.y)
            if wx then pts[#pts + 1] = { cont = cont, wx = wx, wy = wy, map = s.map } end
        end
    end
    -- (26.53.61) By your own skill and what's on you now; too low: what you can put on to fish here (FishSkill.lua).
    local FK = ns.fishSkill
    local k = FK.Here(ctx.rank, ctx.zone)
    local able, on = k.way == nil, k.bonus
    local have = on > 0 and string.format("%d +%d on you", ctx.rank, on) or tostring(ctx.rank)
    local rows, few = ZL.FishList(ctx.zone)
    local out = {}
    if k.way and k.way.use then
        local FP, z4 = ns.fishPlan, { need = need, clean = ZL.CleanOf(z) }
        local words = FK.Do(k.way.use[1])
        for i = 2, #k.way.use do words = words .. ", " .. FK.Do(k.way.use[i]) end
        words = words:sub(1, 1):upper() .. words:sub(2)
        out[1] = { id = "way", first = true, apart = true, name = words:gsub(" %(.*", ""), right = #k.way.use == 1 and FK.Gain(k.way.use[1]) or string.format("%d things", #k.way.use), points = pts, lines = function()
            local l = { { string.format("The water here needs Fishing %d, you have %s.", need, have), ns.skinLog.COLOR.red }, { words .. " and fish here." } }
            for _, x in ipairs(FK.Lines(k, ns.nav.CtrlHeld())) do l[#l + 1] = x end
            local more = 0
            for _, b in ipairs(k.way.use) do more = more + b.amount end
            l[#l + 1] = { "But " .. FP.MissWords(z4, math.max(need, ctx.rank + on + more)) .. " even so." }
            return l
        end }
    end
    for _, p in ipairs(places()) do out[#out + 1] = p end
    for _, f in ipairs(rows or {}) do
        out[#out + 1] = { name = f.name, right = f.pct .. "%", up = able, order = f.pct, points = pts, lines = function()
            return {
                { string.format("%d of 100 catches here in the first game's records%s.", f.pct, few and " (only a few were kept)" or "") },
                { able and string.format("The water here needs Fishing %d, you have %s.", need, have)
                    or string.format("The water here needs Fishing %d, you have %s. %s.", need, have, FK.Words(k.way)), not able and ns.skinLog.COLOR.red or nil },
                { #pts > 0 and string.format("You've caught something at %d place%s in this zone: the map shows them.", #pts, #pts == 1 and "" or "s")
                    or "Flow knows no place to fish in this zone yet: it keeps each one where you catch something." },
            }
        end }
    end
    return out, nil, not able and string.format("the water here needs %d. %s", need, FK.Words(k.way)) or nil,
        { brief = not able and string.format("the water here needs %d", need) or nil, on = on > 0 and on or nil,
          tip = not able and function(ctrl) return FK.Lines(k, ctrl) end or nil }
end

ns:Register("zoneGather", "Herbalism", { order = 1, kinds = ZG.Nodes, none = "no herb your skill can pick in this zone" })
ns:Register("zoneGather", "Mining", { order = 2, kinds = ZG.Nodes, none = "no ore your skill can mine in this zone" })
ns:Register("zoneGather", "Skinning", { order = 3, kinds = ZG.Hides, none = "no beast you've met lives in this zone" })
ns:Register("zoneGather", "Fishing", { order = 4, kinds = ZG.Fish, none = "no water to fish in this zone",
    nowhere = "any water in this zone; Flow keeps each place you catch something" })

-------------------------------------------------------------------------------
-- Now
-------------------------------------------------------------------------------
-- The gathering professions you have, in order: { { prof, rank, max, unsure } }.
function ZG.Mine(skill)
    skill = skill or A.Skill
    local out = {}
    for prof, def in ns:Each("zoneGather") do
        local rank, max, unsure = skill(prof)
        if rank then out[#out + 1] = { prof = prof, rank = rank, max = max or 0, unsure = unsure, order = def.order or 99 } end
    end
    table.sort(out, function(a, b) if a.order ~= b.order then return a.order < b.order end return a.prof < b.prof end)
    return out
end

local kept, keptAt, keptFor = nil, -100, nil
function ZG.Forget() kept = nil end
ns:Register("nameDraw", "what to gather here", ZG.Forget)
ns:On("SKILL_LINES_CHANGED", function() ZG.Forget() end)

-- Each kind made ready to show: its key, its nearest place, how many there are.
function ZG.Finish(prof, kinds, me)
    for _, k in ipairs(kinds) do
        k.prof = prof
        k.key = "gather:" .. prof .. ":" .. tostring(k.id or k.name)
        k.count = #(k.points or {})
        k.near, k.d = ZG.Nearest(k.points, me)
        k.points = ZG.Thin(k.points)
    end
    return ZG.Sort(kinds)
end

-- Everything here: { { prof, rank, max, unsure, kinds, note } }, one a gathering profession of yours. {}: your place
-- isn't known, or profession steps are off.
function ZG.Now()
    local N = ns.nav
    local me = N and N.PlayerPos and N:PlayerPos()
    if not (me and me.map and ns.nearby.ProfsOn()) then return {} end
    if kept and keptFor == me.map and GetTime() - keptAt < ZG.EVERY then return kept end
    local out = {}
    for _, m in ipairs(ZG.Mine()) do
        local def = ns:Get("zoneGather", m.prof)
        local ctx = { prof = m.prof, rank = m.rank, max = m.max, unsure = m.unsure, me = me, map = me.map, zone = N.ZoneOf(me.map) or me.map,
                      level = A.Safe(UnitLevel("player")) }
        local ok, kinds, more, note, about = pcall(def.kinds, ctx)
        if not ok then
            if ns.problems and ns.problems.Note then ns.problems.Note("data", "what " .. m.prof .. " offers here", tostring(kinds)) end
            kinds, more, note, about = {}, nil, nil, nil
        end
        m.kinds = ZG.Finish(m.prof, kinds, me)
        if #kinds == 0 then note = m.unsure and "Flow can't read your skill" or note or (more and "still looking") or def.none end
        m.more, m.note, m.about = more, note, about
        out[#out + 1] = m
    end
    kept, keptAt, keptFor = out, GetTime(), me.map
    return out
end
function ZG.Of(prof)
    for _, m in ipairs(ZG.Now()) do if m.prof == prof then return m end end
    return nil
end

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function ZG.Lines()
    local n = 0
    for _ in pairs(beasts()) do n = n + 1 end
    local out = { string.format("Flow: what your gathering professions offer here (ZoneGather.lua); %d kinds of beast met so far, %s", n,
        ZG.Missing(beasts(), ns.db.dropLog) and "some you've skinned have no number yet" or "every one you've skinned has its number") }
    for _, m in ipairs(ZG.Now()) do
        out[#out + 1] = string.format("  %s %d/%d%s: %d kinds%s%s", m.prof, m.rank, m.max, m.unsure and " (unsure)" or "", #m.kinds,
            m.more and ", more to look up" or "", m.note and (" (" .. m.note .. ")") or "")
        for _, k in ipairs(m.kinds) do
            out[#out + 1] = string.format("    %s [%s] raises: %s, %d places, nearest %s yd", k.name, tostring(k.right), tostring(k.up), k.count, k.d and math.floor(k.d) or "?")
        end
    end
    return out
end
