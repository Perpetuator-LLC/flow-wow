-------------------------------------------------------------------------------
-- Flow - Nav/LookEye.lua
-- An eye beside the mobs of a step on the Flow Tracker: a click sets Flow Look to them (26.52.93).
--
-- "I'm sitting over here waiting for this Marcel ... it would be really nice if the flow tracker, when it had like
-- kill Marcel, kill Fardel, kill Kenata ... had like a little look icon or something and I could click that, it would
-- automatically set the flow look to that. I like the eyeball when flow is looking ... just like we do with the quest
-- items here, but just on those objectives." (To Steal From Thieves, Arathi Highlands, 27 Dec.)
--
--   Which rows   every step for a mob, killed or looted (the heads were "collect" steps); and (26.52.106) everyone you go to
--                talk to: "when I have it telling me to go accept a quest ... if it had that little look icon ... it would target
--                and mark the character, then I could actually see it". Until then only one who walks about. (26.52.94) Common ones too: "I have to kill plains
--                creepers or the giant creepers, and it would be great if it ... showed the icon with the little
--                eyeball so I could click that and target those mobs". Those are watched without a sound: there's
--                always another one, and a sound for each would be noise. The key is what they're for.
--   Its look     Flow Look's own eye, bright while Flow Look looks for that mob, however that was set; else faded.
--   All at once  (26.53.59) the eye on the tracker's title bar. "I think we were looking at having a button that I could just use and it
--                would ... set up my look for all of the things that are currently in my flow tracker ... in this area". It was one
--                click for the mobs here as they were then; since 26.53.304 it's Auto, which keeps up with them (LookAuto.lua).
--   Every mob    (26.53.63) all that count for the step are watched, however many (it was the first four: "it only adds warriors not
--                scavengers and others that can be killed for the necklaces"). A macro holds 255 characters: one in sight goes in
--                first, then the nearest, then the quickest for you (E.Order), others by the word they share (LookWords.lua).
--                What's left is found by its nameplate, and the tooltip says how many (E.FindLine).
--   Click        a switch (26.52.100): on, or off, the other eyes left alone. "Is there a way that if you click it, it toggles
--                those individual ones on or off, such that I could have 3 on, and it would be targeting all 3 of those
--                mobs at the same time?" Ctrl + click: only this one. A right click has one row for every mob of its quest.
--   Several on   one macro looks for them all, one mob a press: the kind of the free one nearest you goes first
--                (L.PickMob, L.KeyBody); a macro holds 255 characters, and the tooltip names who has no room now.
--   One state    the names go where typed ones go (ns.db.look.names), so the window, Flow Top Bar, /flow look and the
--                eyes always show the same. What you typed yourself is put aside (track.own) and comes back after.
--   Whose name   (26.52.102) a name an eye set is remembered with its step (ns.db.look.eyed), so it never turns into one you typed:
--                not by saving the window, not by an eye clicked after it. It goes for good when its step is done.
--   It ends      when the step is done or its quest leaves your log; the others go on. A wait for it to
--                come back isn't an end. Other names typed elsewhere end it too.
-- The eye is a plain button beside the quest item's icon, never over it: it works in a fight. The macro and the key
-- can't change in one: they follow as it ends.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = ns.look
if not L then return end
local E = {}
ns.lookEye = E

E.FEW_SPOTS = 4       -- a mob seen at no more spots than this is a named one
E.ONE_SPOTS = 12      -- the same for one mob asked for once ("Kill Rok'Alim"), which may move between more
E.NAMED_MOST = 4      -- a step with more mobs than this is never for a named one: no sound
E.HERE = 100          -- yards: two mobs no further apart than this are as near as each other, and the quicker goes first
E.GONE_SECS = 6       -- a quest out of the log this long has left it (the log is empty for a moment at login)
E.LOGIN_SECS = 30     -- and an empty log is only believed this long after loading
E.ROOM = 18           -- room for the eye at a row's right end
E.SIZE = 16
E.KEEP_EVENTS = 20
E.WALKED = 25         -- yards you go before the nearest steps are worked out again
E.KEEP_EYED = 200     -- names an eye set, remembered as such

local function db() return ns.db and ns.db.look end
function E.On() local d = db(); return d ~= nil and d.noEyes ~= true end

-------------------------------------------------------------------------------
-- Pure: which step, which mobs
-------------------------------------------------------------------------------
-- What a step stands for, from its key: { quest, what = "objective" | "done" | "pickup" | "item" | "giver", n }, or nil
-- (not a quest's step of your own; someone to buy from or learn from has one all the same: E.Errand).
function E.StepOf(key)
    if type(key) ~= "string" then return nil end
    local q, n = key:match("^(%d+):(%d+)$")
    if q then return { quest = tonumber(q), what = "objective", n = tonumber(n) } end
    q = key:match("^(%d+):done$")
    if q then return { quest = tonumber(q), what = "done" } end
    q = key:match("^pickup:(%d+)$")
    if q then return { quest = tonumber(q), what = "pickup" } end
    q, n = key:match("^(%d+):item:(%d+)$")
    if q then return { quest = tonumber(q), what = "item", n = tonumber(n) } end
    q, n = key:match("^(%d+):giver:(%d+)$")
    if q then return { quest = tonumber(q), what = "giver", n = tonumber(n) } end
    return nil
end
-- Is this mob a named one? rank: the quest data's (2 rare elite, 3 boss, 4 rare); spots: how many places it's seen
-- (nil or 0: not known); need: how many the step asks for (nil: not known); alone: the step's only mob; inside: a
-- dungeon's step, whose mobs the data puts at one spot, common or not.
function E.Named(rank, spots, need, alone, inside)
    if (tonumber(rank) or 0) >= 2 then return true end
    if inside then return false end
    spots = tonumber(spots) or 0
    if spots >= 1 and spots <= E.FEW_SPOTS then return true end
    return alone == true and need == 1 and spots <= E.ONE_SPOTS
end
-- (26.53.278) The other steps that end at a person: to buy, sell, learn, fly, or a quest taken or handed in under a key of its own.
-- "I want to find that NPC." They're over once the route has no such step any more.
E.PEOPLE = { merchant = true, vendor = true, proftrainer = true, classtrainer = true, train = true, accept = true, turnin = true, talk = true,
    flight = true, bank = true }
E.ERRAND_MOST = 3   -- many sell the same: the nearest few are enough, and the macro has no room for more
-- near(names) -> the same, the nearest first.
function E.Errand(goal, near)
    if not (type(goal.key) == "string" and E.PEOPLE[goal.kind]) then return nil end
    local list, names = type(goal.npcs) == "table" and goal.npcs or {}, {}
    if type(goal.trainer) == "string" then list = { goal.trainer } elseif #list > 1 and near then list = near(list) end
    for _, n in ipairs(list) do
        if type(n) == "string" and n ~= "" and not n:find("\n", 1, true) and #names < E.ERRAND_MOST then names[#names + 1] = n end
    end
    if #names == 0 then return nil end
    return { key = goal.key, step = { what = "errand", key = goal.key }, names = names, friendly = true }
end
-- The mobs or people a step is about. goal: the route's step; o.need: how many it asks for; o.npc(id) -> { rank, spawns }
-- (Nav/MobSpots.lua's); o.near: E.Errand's; o.order(goal) -> its mobs, who to kill first at the front (KillFirst.lua).
-- -> { key, step, names, common (true: ordinary mobs, watched without a sound), friendly (people: targeted and
-- marked, nothing cast) }, or nil (nobody to look for)
function E.Spec(goal, o)
    if type(goal) ~= "table" or goal.helping or goal.blockedBy then return nil end
    local step = E.StepOf(goal.key)
    o = o or {}
    if not step then return E.Errand(goal, o.near) end
    local names, seen = {}, {}
    local function add(name)
        if type(name) ~= "string" or name == "" or name:find("\n", 1, true) or seen[name] then return end
        seen[name] = true
        names[#names + 1] = name
    end
    if step.what == "pickup" or step.what == "done" or step.what == "giver" then
        for _, n in ipairs(goal.npcs or {}) do add(n) end
        if #names == 0 then return nil end
        return { key = goal.key, step = step, names = names, friendly = true }
    end
    local mobs = type(goal.droppers) == "table" and goal.droppers or {}
    for _, m in ipairs(o.order and o.order(goal) or {}) do add(m.name) end
    local named = #mobs > 0
    for _, m in ipairs(mobs) do
        add(m.name)
        local e = (m.rank == nil or m.spots == nil) and m.id and o.npc and o.npc(m.id) or nil
        if not E.Named(m.rank or (e and e.rank), m.spots or (e and e.spawns), o.need, #mobs == 1, goal.dungeonStep) then named = false end
    end
    local friendly
    if #mobs == 0 and (goal.kind == "collect" or goal.kind == "use" or goal.kind == "talk") then
        -- (Nobody drops it: whoever hands it over, by name; or whoever you're to talk to.)
        for _, n in ipairs(goal.npcs or {}) do add(n) end
        named, friendly = #names > 0, true
    end
    if #names == 0 then return nil end
    local common = not named or #names > E.NAMED_MOST
    return { key = goal.key, step = step, names = names, common = common or nil, friendly = friendly }
end
-- Pure: is a mob in view no news? Yes when only steps for common mobs look for it, not a named one's or your own name.
-- (26.53.304) Nor someone Auto looks for to talk to: the route takes you there, and you asked for no sound. track: E.Track()'s.
function E.Quiet(track, name)
    if not track then return false end
    if track.keepOwn and L.Match(name, (track.own or {}).names or {}, (track.own or {}).exact) then return false end
    local common = false
    for _, e in ipairs(track.list or {}) do
        if L.Match(name, e.names or {}, true) then
            if not (e.common or e.auto and e.friendly) then return false end
            common = true
        end
    end
    return common
end

-------------------------------------------------------------------------------
-- Pure: what's watched, and what a click makes of it
-------------------------------------------------------------------------------
function E.Join(names) return table.concat(names or {}, ", ") end
-- The names of a list of steps, each once, after your own (own: only when some of yours are looked for beside them).
function E.Union(list, own)
    local out, seen = {}, {}
    local function add(n)
        local k = tostring(n):lower()
        if not seen[k] then seen[k] = true; out[#out + 1] = n end
    end
    for _, n in ipairs(own or {}) do add(n) end
    for _, e in ipairs(list or {}) do for _, n in ipairs(e.names or {}) do add(n) end end
    return out
end
-- The names a row's steps look for.
function E.NamesOf(specs) return E.Union(specs) end
-- Does Flow Look look for a row's mobs now? specs: its steps; names, exact, fromStep: L.Names(); track: what the eyes set.
-- -> "eye" (an eye set it), "auto" (Auto did, LookAuto.lua), "own" (you typed it), "step" (the mob your step names), nil (no)
function E.State(specs, names, exact, fromStep, track)
    local mine = E.NamesOf(specs)
    if #mine == 0 or #(names or {}) == 0 then return nil end
    local set, parts = {}, {}   -- (whole names: a step may have a dozen, and every row asks)
    for _, n in ipairs(names) do
        local low = n:lower()
        if exact == true or type(exact) == "table" and exact[low] then set[low] = true else parts[#parts + 1] = n end
    end
    for _, n in ipairs(mine) do
        if not set[n:lower()] and not L.Match(n, parts) then return nil end
    end
    if fromStep then return "step" end
    local how
    for _, e in ipairs(track and track.list or {}) do
        for _, n in ipairs(how ~= "eye" and mine or {}) do
            if L.Match(n, e.names, true) then how = not e.auto and "eye" or how or "auto" end
        end
    end
    return how or "own"
end
-- Is that "on", for what a click does? (The mob your step names, for a button's job, is on quietly: a click gives it an eye.)
function E.Lit(state) return state == "eye" or state == "auto" or state == "own" end
-- Pure: which of the names go for a whole one (L.Match's exact): those of a step always do; of yours, "Exact name only" says it.
-- d: the saved settings. -> true, false, nil, or { [lower case] = true }
local wholeOf, wholeIs
function E.Whole(d)
    local tr = d.track
    if d.exact or type(tr) ~= "table" then return d.exact end
    if wholeOf ~= tr then   -- (E.Write makes a new one each time)
        wholeOf, wholeIs = tr, {}
        for _, n in ipairs(E.Union(tr.list)) do wholeIs[n:lower()] = true end
    end
    return wholeIs
end
-- "Exact name only" as it stands for your own names, and set. (With none of them looked for, the eyes' names have it on.)
local function ownTick(d)
    local tr = type(d.track) == "table" and d.track or nil
    return tr and (tr.keepOwn or #E.Autos(d) > 0) and tr.own or nil
end
function E.Exact(d)
    return (ownTick(d) or d).exact
end
function E.SetExact(d, on)
    on = on or nil
    local own = ownTick(d)
    if own then own.exact = on end
    if not own or d.track.keepOwn then d.exact = on end
end
-- The steps left when a row's are taken out: by step, and any other step for the same mobs (its eye is lit too).
function E.Without(list, specs)
    local keys, mine, out = {}, {}, {}
    for _, s in ipairs(specs or {}) do keys[s.key] = true end
    for _, n in ipairs(E.NamesOf(specs)) do mine[n:lower()] = true end
    for _, e in ipairs(list or {}) do
        local same = #(e.names or {}) > 0
        for _, n in ipairs(e.names or {}) do same = same and mine[n:lower()] == true end
        if not (keys[e.key] or same) then out[#out + 1] = e end
    end
    return out
end
-- A click. state: E.State's; only: Ctrl held; keepOwn: names of your own are looked for beside the eyes'.
-- -> the new list, keepOwn, what it did ("only" | "stop" | "add" | "watch" (the first one) | "unown")
function E.Next(list, specs, state, only, keepOwn)
    local out = {}
    if only then
        for _, s in ipairs(specs or {}) do out[#out + 1] = s end
        return out, nil, "only"
    end
    if state == "own" then return list or {}, keepOwn, "unown" end
    if state == "eye" or state == "auto" then return E.Without(list, specs), keepOwn, "stop" end
    for _, e in ipairs(E.Without(list, specs)) do out[#out + 1] = e end
    local more = #out > 0
    for _, s in ipairs(specs or {}) do out[#out + 1] = s end
    return out, keepOwn, more and "add" or "watch"
end
-- The other steps whose eye is lit without an eye having set it (a name you typed, or the mob your step names): they
-- become eyes of their own when a click changes the names, or it would put them out. all: every step; mine: the row
-- clicked; lit(step) -> E.State's; -> list. (The step's own mob stays quiet: its setting is.)
function E.Adopt(all, mine, lit)
    local out, had = {}, {}
    for _, s in ipairs(mine or {}) do had[s.key] = true end
    for _, s in ipairs(all or {}) do
        local how = not had[s.key] and lit(s) or nil
        had[s.key] = true
        if how == "own" then out[#out + 1] = s
        elseif how == "step" then
            local c = {}
            for k, v in pairs(s) do c[k] = v end
            c.common = true
            out[#out + 1] = c
        end
    end
    return out
end
-- Your own names without a row's: the ones typed that match its mobs go. -> the rest
function E.DropOwn(names, exact, specs)
    local out = {}
    for _, n in ipairs(names or {}) do
        local hit = false
        for _, m in ipairs(E.NamesOf(specs)) do hit = hit or L.Match(m, { n }, exact) ~= nil end
        if not hit then out[#out + 1] = n end
    end
    return out
end
-- Has a watched step ended? step: E.StepOf's; g: the game's word: inLog(quest), finished(quest, n), completed(quest),
-- has(item), onRoute(key) (nil: no route yet). -> "done", "gone" (its quest isn't in your log), or nil (still to do: a wait for it to come back too)
function E.Ended(step, g)
    if type(step) ~= "table" then return "gone" end
    if step.what == "errand" then return g.onRoute and g.onRoute(step.key) == false and "gone" or nil end
    if step.what == "pickup" then
        return (g.inLog(step.quest) or g.completed(step.quest)) and "done" or nil
    end
    if step.what == "done" and g.completed(step.quest) and not g.inLog(step.quest) then return "done" end
    if not g.inLog(step.quest) then return "gone" end
    if step.what == "objective" and g.finished(step.quest, step.n) then return "done" end
    if step.what == "item" and g.has(step.n) then return "done" end
    return nil
end

-------------------------------------------------------------------------------
-- The game's side
-------------------------------------------------------------------------------
-- What happened to what the eyes set (the diagnostics).
E.events = {}
function E.Note(text)
    E.events[#E.events + 1] = date("%H:%M:%S") .. " " .. text
    while #E.events > E.KEEP_EVENTS do table.remove(E.events, 1) end
    ns:Log("look", "eye: " .. text)
end

local function npcOf(id) return ns.mobSpots and ns.mobSpots.Npc and ns.mobSpots.Npc(id) or nil end
-- A step's people, worked out once for each step the route makes.
local specs = setmetatable({}, { __mode = "k" })
function E.For(goal)
    if type(goal) ~= "table" then return nil end
    local s = specs[goal]
    if s == nil then
        local ok, r = pcall(function()
            local need = ns.areas and select(2, ns.areas.Count(goal)) or nil
            return E.Spec(goal, { need = need, npc = npcOf, order = ns.killFirst.Of,
                near = function(names) return (ns.places:NearestFirst(names)) end })
        end)
        s = ok and r or false
        if s then s.text, s.title = goal.text or goal.title, goal.title end
        specs[goal] = s
    end
    return s or nil
end
-- (A group of things that drop rarely from everything around has none, 26.53.5: whatever you fight will do, so an eye
-- would help nobody. RareDrops.lua; its key is no quest's step.)
-- A row's: its step's, or each step's of an area's one row (Areas.lua). -> list, or nil
function E.RowSpecs(goal, members)
    local out = {}
    for _, g in ipairs(members or { goal }) do
        local s = E.For(g)
        if s then out[#out + 1] = s end
    end
    return #out > 0 and out or nil
end
-- Every step with someone to look for: the route's, and those done on the way.
function E.All()
    local N, out = ns.nav, {}
    for _, list in ipairs({ N and N.Goals and N:Goals() or {}, N and N.alongGoals or {} }) do
        for _, g in ipairs(list) do
            local s = E.For(g)
            if s then out[#out + 1] = s end
        end
    end
    return out
end
-- Pure: the steps for the mobs of one quest. all: E.All()'s. -> list
function E.OfQuest(all, quest)
    local out, had = {}, {}
    for _, s in ipairs(all or {}) do
        if s.step.quest == quest and not s.friendly and not had[s.key] then had[s.key] = true; out[#out + 1] = s end
    end
    return out
end

-------------------------------------------------------------------------------
-- Whose name is it: an eye's, or yours (26.52.102)
-------------------------------------------------------------------------------
-- "Your own names put aside: Witherbark Axe Thrower": one an eye had set, kept as if you had typed it. It would have come
-- back as yours after the last eye went off, its step long done. Nothing told the two apart once the names were in one list.
-- Pure: the list with a step's names in it (each once, the newest last, E.KEEP_EYED at most). own: names of yours, left out.
function E.WithEyed(eyed, spec, own)
    local mine, out = {}, {}
    for _, n in ipairs(spec.names or {}) do mine[n:lower()] = n end
    for _, n in ipairs(own or {}) do if not E.EyedOf(eyed, n) then mine[tostring(n):lower()] = nil end end
    for _, e in ipairs(eyed or {}) do if not mine[e.name:lower()] then out[#out + 1] = e end end
    for _, n in ipairs(spec.names or {}) do
        if mine[n:lower()] then mine[n:lower()] = nil; out[#out + 1] = { name = n, key = spec.key, step = spec.step } end
    end
    while #out > E.KEEP_EYED do table.remove(out, 1) end
    return out
end
-- Pure: the entry of a name an eye set, or nil.
function E.EyedOf(eyed, name)
    local l = tostring(name):lower()
    for _, e in ipairs(eyed or {}) do if e.name:lower() == l then return e end end
    return nil
end
-- Pure: a list of names without those an eye set. -> yours, how many went
function E.Yours(names, eyed)
    local out = {}
    for _, n in ipairs(names or {}) do if not E.EyedOf(eyed, n) then out[#out + 1] = n end end
    return out, #(names or {}) - #out
end
-- You typed or picked these: yours from now on, whatever set them before.
function E.Typed(names)
    local d = db()
    if not (d and d.eyed) then return end
    local out = {}
    for _, e in ipairs(d.eyed) do
        local hit = false
        for _, n in ipairs(names or {}) do hit = hit or tostring(n):lower() == e.name:lower() end
        if not hit then out[#out + 1] = e end
    end
    d.eyed = out
end
-- The Flow Look window saved. names: what its box holds; exact: its tick; was: what Flow had put in the box. A name that was
-- there and is an eye's stays the eye's (or goes, when that eye is over); every other is yours.
function E.TakeNames(names, exact, was)
    local d = db()
    if not d then return end
    local tr = E.Track()
    if E.Join(names) == E.Join(was) then   -- (left as they were: only its key, spell or tick was changed)
        E.SetExact(d, exact)
        return
    end
    local put, new, typed = {}, {}, {}
    for _, n in ipairs(was or {}) do put[n:lower()] = true end
    for _, n in ipairs(names) do if not put[n:lower()] then new[#new + 1] = n end end
    E.Typed(new)
    for _, n in ipairs(names) do if not E.EyedOf(d.eyed, n) then typed[#typed + 1] = n end end
    local list = {}
    for _, e in ipairs(tr and tr.list or {}) do
        local left = {}
        for _, n in ipairs(e.auto and {} or e.names) do
            if E.EyedOf(d.eyed, n) and L.Match(n, names, true) then left[#left + 1] = n end
        end
        if e.auto then list[#list + 1] = e   -- (Auto's are never in the box)
        elseif #left > 0 then
            local c = {}
            for k, v in pairs(e) do c[k] = v end
            c.names = left
            if #left < #e.names then c.cut = true end   -- (your choice: E.Renewed leaves it)
            list[#list + 1] = c
        end
    end
    if #list == 0 then
        E.Forget("other names in the Flow Look window")
        d.names = typed
    else
        -- (Only an eye's name taken out: yours stay put aside.)
        local own = tr.own
        if #typed > 0 or tr.keepOwn then
            if #typed > 0 and not tr.keepOwn then E.Remember(d, own) end
            own = { names = typed, exact = exact }
        end
        E.Write(d, list, own, #typed > 0)
    end
    d.exact = exact
end
-- (26.52.102) An older version may have kept an eye's name as yours. Once for each character: a whole name of yours that is a
-- mob your quests count, or a step's, is taken for one. kill(name) -> QuestMarks.lua's KillOf; all: E.All()'s.
function E.FindOld(d, kill, all)
    if d.eyedSince then return 0 end
    d.eyedSince = true
    local tr = E.Track()
    local own = tr and tr.own or d
    local n = 0
    for _, name in ipairs(own.names or {}) do
        local k = kill(name)
        local spec = k and { key = k.quest .. ":" .. k.n, step = { quest = k.quest, what = "objective", n = k.n }, names = { name } } or nil
        for _, s in ipairs(not spec and all or {}) do
            if L.Match(name, s.names, true) then spec = { key = s.key, step = s.step, names = { name } } break end
        end
        if spec then d.eyed = E.WithEyed(d.eyed, spec); n = n + 1; E.Note("taken for an eye's, from an older version: " .. name .. " (" .. spec.key .. ")") end
    end
    return n
end

-- What the eyes set now, or nil. Other names set anywhere else end it.
function E.Track()
    local d = db()
    local tr = d and d.track
    if type(tr) ~= "table" then return nil end
    if type(tr.list) == "table" and #tr.list > 0 and E.Join(d.names) == tr.wrote then return tr end
    d.track = nil
    E.Note("ended: other names were set")
    return nil
end
-- Your own names, put aside, stay among those you looked for before (Up in the window's box).
function E.Remember(d, own)
    local names = E.Yours(own and own.names, d.eyed)
    if #names > 0 then d.history = L.AddHistory(d.history, E.Join(names)) end
end
-- What the eyes set is over, and whoever calls sets other names.
function E.Forget(why)
    local d = db()
    if not (d and E.Track()) then return false end
    E.Remember(d, d.track.own)
    E.Note("ended (" .. tostring(why) .. "): " .. d.track.wrote)
    d.track = nil
    return true
end
-- The same, with your own names back. -> true when there was something to end
function E.Drop(why)
    local d = db()
    local tr = E.Track()
    if not tr then return false end
    local own = tr.own or {}
    E.Forget(why)
    d.names, d.exact = own.names or {}, own.exact
    return true
end

-- Every place that shows what Flow Look looks for, at once; the macro and the key as the fight ends.
E.JOB = "look:eye"
-- fight: the tests say it (nil: the game's word).
function E.Apply(fight)
    pcall(L.Rescan)
    E.waits = ns.AfterCombat(E.JOB, function() E.waits = nil; L.SafeApply() end, fight)
    if L.RefillNames then pcall(L.RefillNames) end
    if ns.routeTracker and ns.routeTracker.Refresh then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
    if ns.infoBar and ns.infoBar.Tick then pcall(ns.infoBar.Tick, GetTime()) end
end
-- What it looks for, from the eyes' steps and yours. (Yours first, then the eyes', then Auto's.)
function E.Write(d, list, own, keepOwn)
    local hand, auto = E.Split(list)
    if #auto > 0 then
        for _, e in ipairs(auto) do hand[#hand + 1] = e end
        list = hand
    end
    d.names = E.Union(list, keepOwn and own.names or nil)
    d.track = { list = list, own = own, keepOwn = keepOwn or nil, wrote = E.Join(d.names) }
end
-- Sets the list (empty: your own names come back).
function E.Set(list, keepOwn)
    local d = db()
    if not d then return end
    local tr = E.Track()
    -- (No eye on until now: what it looks for is yours, but for a name an eye set before.)
    local own = tr and tr.own or { names = E.Yours(d.names, d.eyed), exact = d.exact }
    if d.auto then keepOwn = #(own.names or {}) > 0 end   -- (26.53.304: with Auto on yours are never put aside)
    if #list == 0 then
        d.track, d.names, d.exact = nil, own.names or {}, own.exact
    else
        E.Write(d, list, own, keepOwn)
        -- (With your own names among them, as you had it: a part of a name of yours still counts.)
        if keepOwn then d.exact = own.exact else d.exact = true end
    end
    E.Apply()
end
-- An eye (or a menu's row) clicked. only: Ctrl held. -> what it did
function E.Click(rowSpecs, only)
    local d = db()
    if not (d and rowSpecs and #rowSpecs > 0) then return nil end
    if d.auto then return E.AutoClick(rowSpecs, only) end   -- (LookAuto.lua)
    local tr = E.Track()
    local names, exact, fromStep = L.Names()
    local state = E.State(rowSpecs, names, exact, fromStep, tr)
    local list, keepOwn, did = E.Next(tr and tr.list, rowSpecs, state, only, tr and tr.keepOwn)
    local who = L.Few(E.NamesOf(rowSpecs), 4)
    if did == "unown" then
        -- (You typed it yourself: Up in the window's box still has it.)
        local own = tr and tr.own or d
        E.Remember(d, own)
        local rest = E.DropOwn(own.names, own.exact, rowSpecs)
        -- (A part of a name can light more eyes than this one: the others stay.)
        local others = E.Adopt(E.All(), rowSpecs, function(s)
            local one = { s }
            return E.State(one, names, exact, fromStep, tr) == "own" and not E.State(one, rest, own.exact) and "own" or nil
        end)
        own.names = rest
        E.Note("stopped, one you typed: " .. who)
        if tr or #others > 0 then
            for _, s in ipairs(others) do list[#list + 1] = s end
            E.Set(E.Kept(list), keepOwn or (not tr and #rest > 0) or nil)
        else E.Apply() end
        return did
    end
    if not only and not tr and did ~= "stop" then
        -- (The first eye: those lit by your own names, or by your step, stay lit.)
        local others = E.Adopt(E.All(), rowSpecs, function(s) return E.State({ s }, names, exact, fromStep, nil) end)
        for i, s in ipairs(others) do table.insert(list, i, s) end
        if #others > 0 then did = "add" end
    elseif did == "stop" and keepOwn then
        tr.own.names = E.DropOwn(tr.own.names, tr.own.exact, rowSpecs)   -- (yours for the same mob: off is off)
    end
    if did ~= "stop" then
        local own = tr and tr.own or d
        for _, s in ipairs(rowSpecs) do d.eyed = E.WithEyed(d.eyed, s, own.names) end
    end
    E.Note((did == "stop" and "stopped: " or did == "add" and "added: " or did == "only" and "only: " or "set: ") .. who .. " (" .. rowSpecs[1].key .. ")")
    E.Set(E.Kept(list), keepOwn)
    if did ~= "stop" then E.SayKey(E.NamesOf(rowSpecs)) end
    return did
end
-- (No key yet: said once a session, and nothing opens by itself.)
function E.SayKey(names)
    if #names == 0 or E.saidKey or E.HasKey() then return end
    E.saidKey = true
    ns:Print("Flow Look: watching for " .. L.Few(names, 4) .. ". No key targets it yet: /flow look sets one up.")
end
-- The list as it's saved: only what's needed of each step.
function E.Kept(list)
    local out = {}
    for _, e in ipairs(list) do
        out[#out + 1] = { key = e.key, step = e.step, names = e.names, text = e.text, common = e.common, friendly = e.friendly,
            cut = e.cut, auto = e.auto, only = e.only, at = e.at or date("%H:%M:%S") }
    end
    return out
end
-- (26.53.63) A step watched since before may have other mobs now: an older version set the first four only, or the quest data
-- came later. Pure. list: the eyes' steps; specOf(key) -> the step's spec now, or nil. -> the new list, the specs that
-- changed (none: {}). One whose names you took some out of in the window stays; the same names in another order are no change.
function E.Renewed(list, specOf)
    local out, changed = {}, {}
    for i, e in ipairs(list or {}) do
        out[i] = e
        local s = not (e.cut or e.auto) and specOf(e.key) or nil   -- (Auto looks after its own)
        if s and #(s.names or {}) > 0 then
            local had, same = {}, #s.names == #(e.names or {})
            for _, n in ipairs(e.names or {}) do had[n] = true end
            for _, n in ipairs(s.names) do same = same and had[n] == true end
            if not same then
                local c = {}
                for k, v in pairs(e) do c[k] = v end
                c.names, c.common, c.friendly = s.names, s.common or e.common, s.friendly
                out[i] = c
                changed[#changed + 1] = s
            end
        end
    end
    return out, changed
end
-- Looked at when the route's steps were made anew or the eyes changed. goals: the tests' own. -> how many steps changed
function E.Renew(goals)
    local d, tr = db(), E.Track()
    goals = goals or (ns.nav and ns.nav:Goals())
    if not (tr and goals) then return 0 end
    if E.renewedFor == goals and E.renewedAs == tr.wrote then return 0 end
    E.renewedFor, E.renewedAs = goals, tr.wrote
    local by = {}
    for _, list in ipairs({ ns.nav.alongGoals or {}, goals }) do
        for _, g in ipairs(list) do if g.key then by[g.key] = g end end
    end
    local list, changed = E.Renewed(tr.list, function(key) return by[key] and E.For(by[key]) end)
    if #changed == 0 then return 0 end
    for _, s in ipairs(changed) do
        d.eyed = E.WithEyed(d.eyed, s, (tr.own or {}).names)
        E.Note(string.format("its mobs now (%d): %s (%s)", #s.names, L.Few(s.names, 4), s.key))
    end
    E.Set(list, tr.keepOwn)
    E.renewedAs = d.track and d.track.wrote
    return #changed
end
-- Several steps at once (every mob of a quest, or of the steps here): the ones still off go on; all on already: all off.
-- list: E.OfQuest's, E.AreaSpecs'. -> what it did
function E.ClickAll(list)
    local off, eyes, own = {}, {}, {}
    local names, exact, fromStep = L.Names()
    local tr = E.Track()
    for _, s in ipairs(list) do
        local how = E.State({ s }, names, exact, fromStep, tr)
        local to = (how == "eye" or how == "auto") and eyes or how == "own" and own or off
        to[#to + 1] = s
    end
    if #off > 0 then return E.Click(off) end
    -- (An eye may have set some, and you others: each kind is taken out its own way.)
    if #eyes > 0 then E.Click(eyes) end
    for _, s in ipairs(own) do if E.IsOn(s) then E.Click({ s }) end end
    return "stop"
end
-- The mobs to kill or loot of these steps, each step once (nobody you go to talk to). goals: RT.AreaGoals'. -> list
function E.AreaSpecs(goals)
    local out, had = {}, {}
    for _, g in ipairs(goals or {}) do
        local s = E.For(g)
        if s and not s.friendly and not had[s.key] then had[s.key] = true; out[#out + 1] = s end
    end
    return out
end


-------------------------------------------------------------------------------
-- The nearest first (26.53.59): the macro has room for three or four names
-------------------------------------------------------------------------------
-- Pure: the macro's names in the order they go in. entries: L.MacroEntries'; yards: { [name, lower case] = its step's nearest
-- spot }; mine: { [name, lower case] = true }, the names an eye set ("auto": Auto did). Yours stay first, as you typed them; then
-- (26.53.304, with Auto) those of the eyes you clicked; then
-- (26.53.63) those in sight by their nameplate (sight: { [name, lower case] = true }); then the first step's (lead: the same; only
-- with Auto); then by how near the mob's own nearest
-- spot is, in steps of E.HERE yards (own: { [name, lower case] = yards }; not known: its step's), so of all those around you
-- the nearest step's go first, and in a step the quickest for you (quick: { [name, lower case] = place }, KillFirst.lua). One
-- with no place known comes last.
function E.Order(entries, yards, mine, own, quick, sight, lead)
    local rank, out = {}, {}
    own, quick, sight, lead = own or {}, quick or {}, sight or {}, lead or {}
    local auto = false
    for _, how in pairs(mine) do auto = auto or how == "auto" end
    for i, e in ipairs(entries) do
        local low = e.name:lower()
        out[i] = e
        if not mine[low] then rank[e] = { 0, 0, 0, 0, i }
        else
            local at = own[low] or yards[low]
            local band = sight[low] and -2 or lead[low] and -1 or at and math.floor(at / E.HERE) or math.huge
            rank[e] = { (auto and mine[low] ~= "auto") and 1 or 2, band, yards[low] or math.huge, quick[low] or math.huge, i }
        end
    end
    table.sort(out, function(a, b)
        local x, y = rank[a], rank[b]
        for i = 1, 4 do if x[i] ~= y[i] then return x[i] < y[i] end end
        return x[5] < y[5]
    end)
    return out
end
-- Pure: how far the nearest of a mob's places is. spawns: { [zone] = { { x, y } } }, 0 to 100, as the quest data has them (below
-- 0: inside a dungeon); toWorld(zone, x, y) -> cont, wx, wy; p: where you are. -> yards, or nil
function E.NearestSpawn(spawns, toWorld, p)
    local best
    for zone, list in pairs(type(spawns) == "table" and p and spawns or {}) do
        for _, s in ipairs(type(list) == "table" and list or {}) do
            local x, y = tonumber(s[1]), tonumber(s[2])
            if x and y and x >= 0 and y >= 0 then
                local cont, wx, wy = toWorld(zone, x, y)
                if not wx or cont ~= p.cont then break end   -- (a zone has one continent)
                local d = A.Dist(wx, wy, p.wx, p.wy)
                if not best or d < best then best = d end
            end
        end
    end
    return best
end
-- For each mob of the eyes' steps: how far its own nearest spot is, and its place in "quickest first".
local function mobsOf(list, goalOf, p)
    local own, quick = {}, {}
    for _, e in ipairs(list or {}) do
        local g = goalOf[e.key]
        for i, m in ipairs(g and type(g.droppers) == "table" and ns.killFirst.Of(g) or {}) do
            local low = m.name:lower()
            if not quick[low] or i < quick[low] then quick[low] = i end
            if m.id and own[low] == nil then
                local npc = ns.quests:QuestieGet("GetNPC", m.id)
                own[low] = npc and E.NearestSpawn(npc.spawns, ns.mobSpots.ToWorld, p) or false
            end
        end
    end
    for k, v in pairs(own) do if not v then own[k] = nil end end
    return own, quick
end
-- The names in sight by their nameplate, alive and nobody else's.
local function inSight()
    local out = {}
    for unit, name in pairs(L.plates) do if not L.Tapped(unit) then out[name:lower()] = true end end
    return out
end
-- Pure: how far each eye's nearest spot is, by name. list: the eyes' steps; goalOf: { [step's key] = the route's }; p: where you are
function E.YardsOf(list, goalOf, p)
    local yards, mine = {}, {}
    for _, e in ipairs(list or {}) do
        local best
        for _, pt in ipairs((goalOf[e.key] or {}).points or {}) do
            if p and pt.wx and pt.cont == p.cont then
                local d = A.Dist(pt.wx, pt.wy, p.wx, p.wy)
                if not best or d < best then best = d end
            end
        end
        for _, n in ipairs(e.names or {}) do
            local low = n:lower()
            mine[low] = mine[low] ~= true and e.auto and "auto" or true   -- (an eye of yours for the same one: yours)
            if best and best < (yards[low] or math.huge) then yards[low] = best end
        end
    end
    return yards, mine
end
E.near = nil   -- { wrote, lead, p, yards, mine, own, quick }: worked out for these names, standing there
-- Pure: is it still good? wrote: the eyes' names now; p: where you are (nil: not known); lead: the first step's key (Auto: its go first)
function E.NearGood(near, wrote, p, lead)
    if not near or near.wrote ~= wrote or near.lead ~= lead then return false end
    if not p then return true end
    return near.p ~= nil and near.p.cont == p.cont and A.Dist(near.p.wx, near.p.wy, p.wx, p.wy) < E.WALKED
end
-- The macro's names in the order they go in. (Worked out again only once you've gone E.WALKED yards: never to and fro.)
function E.NearFirst(entries)
    local tr = #entries > 1 and E.Track()
    if not tr then return entries end
    local p = ns.nav:PlayerPos()
    local lead = E.AutoLead()
    if not E.NearGood(E.near, tr.wrote, p, lead and lead.key) then
        local goalOf = {}
        for _, list in ipairs({ ns.nav:Goals() or {}, ns.nav.alongGoals or {} }) do
            for _, g in ipairs(list) do if g.key then goalOf[g.key] = g end end
        end
        local yards, mine = E.YardsOf(tr.list, goalOf, p)
        local ok, own, quick = pcall(mobsOf, tr.list, goalOf, p)
        E.near = { wrote = tr.wrote, lead = lead and lead.key, p = p, yards = yards, mine = mine, own = ok and own or nil, quick = ok and quick or nil }
    end
    local near = E.near
    for _, e in ipairs(entries) do e.eye = near.mine[e.name:lower()] end   -- (LookWords.lua: only theirs)
    local first = {}
    for _, n in ipairs(lead and lead.names or {}) do first[n:lower()] = true end
    return E.Order(entries, near.yards, near.mine, near.own, near.quick, inSight(), first)
end
-- You've gone on, and not all of them are in by their whole name: others may be the nearest now; or a word that had to stay out
-- may go in again (LookWords.lua). fight: the tests say it. -> true: asked for the macro
function E.WalkTick(fight)
    if fight == nil then fight = InCombatLockdown() end
    if fight then return false end
    if L.RestOver(GetTime()) then L.Ask() return true end
    if #(L.macroDropped or {}) == 0 and #(L.macroWords or {}) == 0 then return false end
    local tr, lead = E.Track(), E.AutoLead()
    if not tr or E.NearGood(E.near, tr.wrote, ns.nav:PlayerPos(), lead and lead.key) then return false end
    L.Ask()
    return true
end

-- Is a step's eye on, by an eye or a name of yours?
function E.IsOn(s)
    local names, exact, fromStep = L.Names()
    return E.Lit(E.State({ s }, names, exact, fromStep, E.Track()))
end
-- Is there a key that runs Flow Look: its own, or that of the button with the job, or with "Out in the world"?
function E.HasKey()
    return L.AnyKey() ~= nil
end
-- Is this one of the people the eyes look for (targeted and marked, nothing cast)?
function E.IsFriend(name)
    local d = db()
    local tr = d and d.track
    if type(name) ~= "string" or type(tr) ~= "table" then return false end
    for _, e in ipairs(tr.list or {}) do
        if e.friendly then
            for _, n in ipairs(e.names or {}) do if n:lower() == name:lower() then return true end end
        end
    end
    return false
end

-- Is this one of the mobs they look for, or your step's own (26.53.278: LookOnly.lua L.IsPerson)?
function E.IsMob(name)
    local names, _, fromStep = L.Names()
    if fromStep then return L.Match(name, names, true) ~= nil end
    for _, e in ipairs((E.Track() or {}).list or {}) do
        if not e.friendly and L.Match(name, e.names, true) then return true end
    end
    return false
end

-- (E.Ended's word for a step: LookAuto.lua asks it too.)
local game = {
    onRoute = function(key)
        local goals = ns.nav and ns.nav:Goals()
        if not goals or #goals == 0 then return nil end
        for _, list in ipairs({ goals, ns.nav.alongGoals or {} }) do
            for _, g in ipairs(list) do if g.key == key then return true end end
        end
        return false
    end,
    inLog = function(id) return ns.quests ~= nil and ns.quests:InLog(id) end,
    completed = function(id) return ns.quests ~= nil and ns.quests:IsCompleted(id) end,
    has = function(id) return (tonumber(A.Count(id)) or 0) > 0 end,
    finished = function(id, n)
        if not (C_QuestLog and C_QuestLog.GetQuestObjectives) then return false end
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, id)
        local o = ok and type(objs) == "table" and objs[n] or nil
        return type(o) == "table" and A.Safe(o.finished) == true
    end,
}
E.game = game
-- (26.52.102) A name an eye set that still stands among yours goes when its step is over. -> how many went
function E.Weed(g, ready)
    local d = db()
    if not (d and ready and d.eyed and #d.eyed > 0) then return 0 end
    local tr = E.Track()
    local own = tr and tr.own or d
    local out, gone = {}, {}
    for _, n in ipairs(own.names or {}) do
        local e = E.EyedOf(d.eyed, n)
        if e and E.Ended(e.step, g) then gone[#gone + 1] = n else out[#out + 1] = n end
    end
    if #gone == 0 then return 0 end
    E.Note("its step is over, not yours: " .. E.Join(gone))
    own.names = out
    if #out == 0 then own.exact = nil end
    if tr and tr.keepOwn then E.Write(d, tr.list, own, true) end
    E.Apply()
    return #gone
end
-- The steps that ended leave; the ones you added go on; none left: your own names come back. g: the game's word (the
-- tests pass their own); now: GetTime(); ready: the quest log can be believed. -> how many ended
E.goneAt = {}
function E.Check(g, now, ready)
    local weeded = E.Weed(g, ready)
    local tr = E.Track()
    if not tr then return weeded end
    local left, ended = {}, {}
    for _, e in ipairs(tr.list) do
        local how = E.Ended(e.step, g)
        if how == "gone" then
            E.goneAt[e.key] = E.goneAt[e.key] or now
            if not ready or now - E.goneAt[e.key] < E.GONE_SECS then how = nil end
        else
            E.goneAt[e.key] = nil
        end
        if how then ended[#ended + 1] = { e = e, how = how }; E.goneAt[e.key] = nil else left[#left + 1] = e end
    end
    if #ended == 0 then return weeded end
    for _, x in ipairs(ended) do
        E.Note((x.how == "done" and "done: " or x.e.step and x.e.step.what == "errand" and "off your route: " or "its quest left your log: ") .. E.Join(x.e.names) .. " (" .. x.e.key .. ")")
    end
    E.Set(left, tr.keepOwn)
    return #ended
end
local loadedAt
-- Can the quest log be believed? (It's empty for a moment at login.) -> yes?, is there any quest in it?
function E.LogReady(now)
    loadedAt = loadedAt or now
    local any = ns.quests ~= nil and next(ns.quests:LogIds()) ~= nil
    return any or now - loadedAt > E.LOGIN_SECS, any
end
function E.Tick()
    local d = db()
    if not d or (d.eyedSince and not d.track and #(d.eyed or {}) == 0) then return end
    local now = GetTime()
    local ready, any = E.LogReady(now)
    if any and not d.eyedSince then E.FindOld(d, ns.questMarks.KillOf, E.All()) end
    E.Renew()
    E.Check(game, now, ready)
end

-------------------------------------------------------------------------------
-- The eye on a row
-------------------------------------------------------------------------------
-- Pure (26.53.63): what the key finds of these names, in one line, or nil (all of them, by their whole names). names: those
-- watched; o: { noRoom = those it can't find now, words = the beginnings in the macro, whole = the whole names in it }
function E.FindLine(names, o)
    local n, out = #names, L.NoRoom(names, o.noRoom)
    local word
    for _, w in ipairs(o.words or {}) do
        for _, name in ipairs(names) do if not word and L.StartsWith(name, w) and not L.Match(name, o.whole, true) then word = w end end
    end
    if #out == 0 and not word then return nil end
    local s
    if #out == 0 then s = string.format("Watches %d and the key finds them all", n)
    elseif #out == n then s = (n == 1 and "The key can't find it now" or string.format("Watches %d; the key finds none of them now", n)) .. ", only once you see its nameplate, out of a fight"
    else s = string.format("Watches %d; the key finds %d of them, the others once you see their nameplate, out of a fight: %s", n, n - #out, L.Few(out, 4)) end
    return s .. "." .. (word and string.format(" Some by \"%s\" alone, out of a fight: that press only targets, the next one tags.", word) or "")
end
-- Pure: the tooltip. v: { who, state, auto (it's on), off (you turned this one off while it was), on = { every name looked for now },
-- own = { names } (put aside), key, keyNote, fight,
-- platesOff (friendly: ns.friendPlates.Off's words), friendly, common (ordinary mobs: no sound), find = E.FindLine's }
function E.TipLines(v)
    local out = { "Flow Look: " .. v.who }
    local on = v.on or {}
    if v.state == "auto" then
        out[#out + 1] = (v.friendly and "On by Auto, while your route sends you to them next: Flow Look's key targets them and puts a star over their head. Nothing is cast."
            or "On by Auto, while this step is on your list and you're near it." .. (v.common and " No sound." or " A sound when it shows."))
            .. " Click: off, until this step is done."
    elseif v.off and not v.state then
        out[#out + 1] = "Off: you turned it off. Auto leaves it alone until this step is done. Click: on again."
    elseif E.Lit(v.state) then
        out[#out + 1] = v.friendly and "On, until this step is done: Flow Look's key targets them and puts a star over their head. Nothing is cast. Click: off."
            or v.common and "On, until this step is done. No sound: there's always another one. Click: off."
            or "On, until this step is done: a sound when it shows, and it keeps watching while you wait for it to come back. Click: off."
    elseif v.friendly and not v.state then
        out[#out + 1] = "Off. Click: on. Flow Look's key then targets them and puts a star over their head, so you see where they stand. Nothing is cast."
    elseif v.state == "step" then
        out[#out + 1] = "On quietly, as the mob your step names. Click: with the sound too."
    else
        out[#out + 1] = v.common and "Off. Click: on, so Flow Look's key targets one."
            or "Off. Click: on, with a sound when it shows."
    end
    out[#out + 1] = "A click leaves the other eyes as they are. Ctrl + click: only this one"
        .. (v.auto and ", and Auto goes off. The eye on the title bar turns it on again." or ".")
    if #on > 0 then out[#out + 1] = "On now: " .. L.Few(on, 8) .. "." end
    if #on > 1 then
        out[#out + 1] = "One press, one mob: one nobody has tagged, the nearest as far as the game tells Flow. In a fight: in the order it had as the fight began."
    end
    if v.find then out[#out + 1] = v.find end
    if v.state == "eye" and #(v.own or {}) > 0 then out[#out + 1] = "With the last eye off it looks for your own again: " .. E.Join(v.own) .. "." end
    if v.key then out[#out + 1] = v.key .. (v.common and " targets one" or " targets it") .. " (the macro \"" .. L.MACRO .. "\")."
    else out[#out + 1] = "No key targets it yet. Right-click: set one." end
    if v.keyNote then out[#out + 1] = v.keyNote end
    if v.platesOff then
        out[#out + 1] = v.friendly and v.platesOff .. " The key finds them all the same; Flow sees them come only with those on."
            or "Enemy nameplates are off (V): Flow sees it come back only with those on."
    end
    if v.fight then out[#out + 1] = "In a fight: the watching changes now, the key's macro as the fight ends." end
    out[#out + 1] = v.friendly and "Right-click: Flow Look's menu." or "Right-click: every mob of its quest, and Flow Look's menu."
    return out
end
function E.Tip(rowSpecs)
    local names, exact, fromStep = L.Names()
    local tr = E.Track()
    local key = L.AnyKey()
    local friendly, common = rowSpecs[1].friendly, true
    for _, s in ipairs(rowSpecs) do common = common and s.common == true end
    local off
    if friendly then off = ns.friendPlates.Off("people") else off = GetCVar ~= nil and A.Safe(GetCVar("nameplateShowEnemies")) == "0" end
    local mine, state = E.NamesOf(rowSpecs), E.State(rowSpecs, names, exact, fromStep, tr)
    local byHand, d = false, db() or {}
    for _, s in ipairs(rowSpecs) do byHand = byHand or d.auto == true and (d.autoOff or {})[s.key] ~= nil end
    return E.TipLines({ who = L.Few(mine, 12), state = state, on = names, find = state and E.FindLine(mine, L.InMacro()) or nil,
        own = tr and not tr.keepOwn and tr.own and tr.own.names or nil, key = key and L.KeyText(key) or nil, keyNote = L.KeyNote(),
        fight = InCombatLockdown() and true or false, platesOff = off, friendly = friendly, common = common, auto = d.auto, off = byHand })
end
-- The eye's button of a row (RouteTracker.lua's plain button), its tooltip said again after a click.
local function click(rowSpecs)
    return function(button, mb)
        if mb == "RightButton" then L.Menu(E.QuestItems(rowSpecs)) return end
        E.Click(rowSpecs, ns.hands.Ctrl())
        local enter = button:GetScript("OnEnter")
        if enter and button:IsVisible() and button:IsMouseOver() then enter(button) end
    end
end
-- Called by the Flow Tracker each time it fills its rows. visible: its list is open; items: the rows with a quest
-- item's icon, which keeps its place (RT.ITEM_ROOM). -> { [row] = room the eye takes }
function E.Layout(rows, visible, items)
    local RT = ns.routeTracker
    local out = {}
    local on = visible and E.On()
    local names, exact, fromStep, tr
    if on then names, exact, fromStep = L.Names(); tr = E.Track() end
    for i, r in ipairs(rows) do
        local s = on and r:IsShown() and r.goal and not r.blocked and E.RowSpecs(r.goal, r.members) or nil
        if s then
            if not r.eye then r.eye = RT.MakeButton(r, E.SIZE) end
            local b = r.eye
            b:ClearAllPoints()
            b:SetPoint("RIGHT", (items and items[i]) and -RT.ITEM_ROOM or 0, 0)
            RT.SetButton(b, { icon = L.EYE_OPEN, tip = function() return E.Tip(s) end, click = click(s) })
            local lit = E.State(s, names, exact, fromStep, tr) ~= nil
            b.lit = lit
            b.icon:SetDesaturated(not lit)
            b.icon:SetAlpha(lit and 1 or 0.4)
            out[i] = E.ROOM
        elseif r.eye then
            RT.SetButton(r.eye, nil)
        end
    end
    return out
end
-- Every mob of a quest, on or off with one click: a menu's row for each quest of a row with more than one step for mobs.
-- all: E.All()'s (the tests pass their own). -> menu entries
function E.QuestItems(rowSpecs, all)
    local out, had = {}, {}
    all = all or E.All()
    for _, r in ipairs(rowSpecs or {}) do
        local id = r.step.quest
        if id and not had[id] then
            had[id] = true
            local list = E.OfQuest(all, id)
            if #list > 1 then
                local on = 0
                for _, s in ipairs(list) do if E.IsOn(s) then on = on + 1 end end
                out[#out + 1] = { text = string.format("Every mob of %s (%d of %d on)", tostring(list[1].title or "its quest"), on, #list), checked = on == #list,
                    tip = "Flow Look: turns on the eye of each of them: " .. L.Few(E.NamesOf(list), 12) .. ". All on already: all off. Other eyes stay as they are.",
                    func = function() E.ClickAll(list) end }
            end
        end
    end
    return out
end
-- The row's right-click menu has the same, the Flow Router's too, which has no eyes. -> menu entries (none: {})
function E.MenuItems(goal, members)
    local s = E.RowSpecs(goal, members)
    if not s then return {} end
    local quests = E.QuestItems(s)
    if #s > 1 then s = { s[1] } end   -- (an area's one row: its first step's mobs, not a dozen names)
    local out = { { text = "Watch for " .. L.Few(s[1].names, 3) .. " (Flow Look)", checked = E.IsOn(s[1]),
        tip = "Flow Look: its key targets it, until this step is done, with a sound when a named one shows. Ctrl: only this one.",
        func = function() E.Click(s, ns.hands.Ctrl()) end } }
    for _, it in ipairs(quests) do out[#out + 1] = it end
    return out
end

-------------------------------------------------------------------------------
-- The diagnostics, the setting
-------------------------------------------------------------------------------
function E.Lines()
    local tr = E.Track()
    local out = {}
    if not tr then out[1] = "  set from the Flow Tracker's eyes: nothing" .. (E.On() and "" or " (the eyes are off)")
    else
        out[1] = string.format("  set from the Flow Tracker's eyes: %s; your own names%s: %s%s%s", tr.wrote, tr.keepOwn and "" or " put aside",
            #((tr.own or {}).names or {}) > 0 and E.Join(tr.own.names) or "none", tr.keepOwn and " (watched too)" or "",
            E.waits and "; the macro waits for the fight's end" or "")
        for _, e in ipairs(tr.list) do
            out[#out + 1] = string.format("    %s%s for [%s] %s, since %s: %s", e.auto and "Auto's: " or "yours: ", E.Join(e.names), tostring(e.key), tostring(e.text or "?"),
                tostring(e.at or "?"), E.Ended(e.step, game) or "still to do")
        end
    end
    for _, l in ipairs(E.AutoLines()) do out[#out + 1] = l end
    local eyed = {}
    for i, e in ipairs((db() or {}).eyed or {}) do eyed[i] = e.name .. " (" .. tostring(e.key) .. ")" end
    out[#out + 1] = "  names an eye set, never kept as yours: " .. (#eyed > 0 and E.Join(eyed) or "none")
    local g = GetCVar
    out[#out + 1] = string.format("  nameplates: enemies %s, friendly players %s, the people of a town %s, always %s", tostring(g and A.Safe(g("nameplateShowEnemies"))),
        tostring(ns.friendPlates.On("players")), tostring(ns.friendPlates.On("people")), tostring(g and A.Safe(g("nameplateShowAll"))))
    for i = #E.events, 1, -1 do out[#out + 1] = "    " .. E.events[i] end
    return out
end

ns:OnLoad(function() ns.perf.NewTicker(1, function() pcall(E.Tick); pcall(E.WalkTick) end) end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "route", topic = "combat", window = "tracker",
        label = "An eye beside mobs on the Flow Tracker",
        note = "(a click: Flow Look looks for them)",
        tip = "On a step for a mob, or someone you go to: click the eye and Flow Look looks for it: its key targets it, "
            .. "and a sound says when a named one shows. Click again: off. Several can be on at once; Ctrl + click: only that one. "
            .. "The eye on its title bar is Auto: on, the eyes follow your steps by themselves. "
            .. "Off: no eyes; the step's right-click menu still has it.",
        get = function() return E.On() end,
        set = function(on)
            local d = db()
            if d then d.noEyes = (not on) or nil end
            if ns.routeTracker and ns.routeTracker.Refresh then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
        end,
    })
end
