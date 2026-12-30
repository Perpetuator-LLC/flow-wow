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
--   All at once  (26.53.59) one eye on the tracker's title bar for every mob to kill or loot of the steps here (RT.AreaGoals): on, and
--                off again once all are on. "I think we were looking at having a button that I could just use and it would ... set up my
--                look for all of the things that are currently in my flow tracker ... in this area". A macro holds about four names:
--                the nearest steps' go in, others as you walk (E.Order); the rest are found by their nameplate.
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
E.MAX_NAMES = 4       -- mobs one step sets at most (a macro holds 255 characters)
E.GONE_SECS = 6       -- a quest out of the log this long has left it (the log is empty for a moment at login)
E.LOGIN_SECS = 30     -- and an empty log is only believed this long after loading
E.ROOM = 18           -- room for the eye at a row's right end
E.SIZE = 16
E.KEEP_EVENTS = 12
E.WALKED = 25         -- yards you go before the nearest steps are worked out again
E.KEEP_EYED = 80      -- names an eye set, remembered as such

local function db() return ns.db and ns.db.look end
function E.On() local d = db(); return d ~= nil and d.noEyes ~= true end

-------------------------------------------------------------------------------
-- Pure: which step, which mobs
-------------------------------------------------------------------------------
-- What a step stands for, from its key: { quest, what = "objective" | "done" | "pickup" | "item" | "giver", n }, or nil
-- (not a quest's step of your own: nothing would say when it's done).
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
-- The mobs or people a step is about. goal: the route's step; o.need: how many it asks for; o.npc(id) -> { rank, spawns }
-- (Nav/MobSpots.lua's); o.byRate(mobs) -> the likeliest first.
-- -> { key, step, names, common (true: ordinary mobs, watched without a sound), friendly (people: targeted and
-- marked, nothing cast) }, or nil (nobody to look for)
function E.Spec(goal, o)
    if type(goal) ~= "table" or goal.helping or goal.blockedBy then return nil end
    local step = E.StepOf(goal.key)
    if not step then return nil end
    o = o or {}
    local names, seen = {}, {}
    local function add(name)
        if type(name) ~= "string" or name == "" or name:find("\n", 1, true) or seen[name] then return end
        seen[name] = true
        names[#names + 1] = name
    end
    if step.what == "pickup" or step.what == "done" or step.what == "giver" then
        for _, n in ipairs(goal.npcs or {}) do add(n) end
        if #names == 0 or #names > E.MAX_NAMES then return nil end
        return { key = goal.key, step = step, names = names, friendly = true }
    end
    local mobs = type(goal.droppers) == "table" and goal.droppers or {}
    if o.byRate then mobs = o.byRate(mobs) end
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
    local common = not named or #names > E.MAX_NAMES
    while #names > E.MAX_NAMES do table.remove(names) end
    return { key = goal.key, step = step, names = names, common = common or nil, friendly = friendly }
end
-- Pure: is a mob in view no news? Yes when only steps for common mobs look for it, not a named one's or your own name.
-- track: E.Track()'s.
function E.Quiet(track, name)
    if not track then return false end
    if track.keepOwn and L.Match(name, (track.own or {}).names or {}, (track.own or {}).exact) then return false end
    local common = false
    for _, e in ipairs(track.list or {}) do
        if L.Match(name, e.names or {}, true) then
            if not e.common then return false end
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
-- -> "eye" (an eye set it), "own" (you typed it), "step" (the mob your step names, its own setting), nil (no)
function E.State(specs, names, exact, fromStep, track)
    local mine = E.NamesOf(specs)
    if #mine == 0 or #(names or {}) == 0 then return nil end
    for _, n in ipairs(mine) do if not L.Match(n, names, exact) then return nil end end
    if fromStep then return "step" end
    if track then
        for _, n in ipairs(mine) do if L.Match(n, E.Union(track.list), true) then return "eye" end end
    end
    return "own"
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
    if state == "eye" then return E.Without(list, specs), keepOwn, "stop" end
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
-- has(item). -> "done", "gone" (its quest isn't in your log), or nil (still to do: a wait for it to come back too)
function E.Ended(step, g)
    if type(step) ~= "table" then return "gone" end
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
            return E.Spec(goal, { need = need, npc = npcOf, byRate = ns.quests and ns.quests.ByRate })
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
        d.exact = exact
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
        for _, n in ipairs(e.names) do
            if E.EyedOf(d.eyed, n) and L.Match(n, names, true) then left[#left + 1] = n end
        end
        if #left > 0 then
            local c = {}
            for k, v in pairs(e) do c[k] = v end
            c.names = left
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
-- What it looks for, from the eyes' steps and yours.
function E.Write(d, list, own, keepOwn)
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
    local tr = E.Track()
    local names, exact, fromStep = L.Names()
    local state = E.State(rowSpecs, names, exact, fromStep, tr)
    local list, keepOwn, did = E.Next(tr and tr.list, rowSpecs, state, only, tr and tr.keepOwn)
    local who = E.Join(E.NamesOf(rowSpecs))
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
    -- (No key yet: said once a session, and nothing opens by itself.)
    if did ~= "stop" and not E.saidKey and not E.HasKey() then
        E.saidKey = true
        ns:Print("Flow Look: watching for " .. L.Few(E.NamesOf(rowSpecs), 4) .. ". No key targets it yet: /flow look sets one up.")
    end
    return did
end
-- The list as it's saved: only what's needed of each step.
function E.Kept(list)
    local out = {}
    for _, e in ipairs(list) do
        out[#out + 1] = { key = e.key, step = e.step, names = e.names, text = e.text, common = e.common, friendly = e.friendly,
            at = e.at or date("%H:%M:%S") }
    end
    return out
end
-- Several steps at once (every mob of a quest, or of the steps here): the ones still off go on; all on already: all off.
-- list: E.OfQuest's, E.AreaSpecs'. -> what it did
function E.ClickAll(list)
    local off, eyes, own = {}, {}, {}
    local names, exact, fromStep = L.Names()
    local tr = E.Track()
    for _, s in ipairs(list) do
        local how = E.State({ s }, names, exact, fromStep, tr)
        local to = how == "eye" and eyes or how == "own" and own or off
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
-- How many of these steps are on, by an eye or a name of yours.
function E.CountOn(list)
    local names, exact, fromStep = L.Names()
    local tr, n = E.Track(), 0
    for _, s in ipairs(list) do
        local how = E.State({ s }, names, exact, fromStep, tr)
        if how == "eye" or how == "own" then n = n + 1 end
    end
    return n
end

-------------------------------------------------------------------------------
-- The nearest first (26.53.59): the macro has room for about four names
-------------------------------------------------------------------------------
-- Pure: the macro's names, the nearest step's first. entries: L.MacroEntries'; yards: { [name, lower case] = yards }; mine:
-- { [name, lower case] = true }, the names an eye set. Yours stay first, as you typed them; one with no place known comes last.
function E.Order(entries, yards, mine)
    local rank, out = {}, {}
    for i, e in ipairs(entries) do
        local low = e.name:lower()
        rank[e] = { mine[low] and (yards[low] or math.huge) or -1, i }
        out[i] = e
    end
    table.sort(out, function(a, b)
        local x, y = rank[a], rank[b]
        if x[1] ~= y[1] then return x[1] < y[1] end
        return x[2] < y[2]
    end)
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
            mine[low] = true
            if best and best < (yards[low] or math.huge) then yards[low] = best end
        end
    end
    return yards, mine
end
E.near = nil   -- { wrote, p, yards, mine }: worked out for these names, standing there
-- Pure: is it still good? wrote: the eyes' names now; p: where you are (nil: not known)
function E.NearGood(near, wrote, p)
    if not near or near.wrote ~= wrote then return false end
    if not p then return true end
    return near.p ~= nil and near.p.cont == p.cont and A.Dist(near.p.wx, near.p.wy, p.wx, p.wy) < E.WALKED
end
-- The macro's names in the order they go in. (Worked out again only once you've gone E.WALKED yards: never to and fro.)
function E.NearFirst(entries)
    local tr = #entries > 1 and E.Track()
    if not tr then return entries end
    local p = ns.nav:PlayerPos()
    if not E.NearGood(E.near, tr.wrote, p) then
        local goalOf = {}
        for _, list in ipairs({ ns.nav:Goals() or {}, ns.nav.alongGoals or {} }) do
            for _, g in ipairs(list) do if g.key then goalOf[g.key] = g end end
        end
        local yards, mine = E.YardsOf(tr.list, goalOf, p)
        E.near = { wrote = tr.wrote, p = p, yards = yards, mine = mine }
    end
    return E.Order(entries, E.near.yards, E.near.mine)
end
-- You've gone on, and not all of them fit: others may be the nearest now. fight: the tests say it. -> true: asked for the macro
function E.WalkTick(fight)
    if fight == nil then fight = InCombatLockdown() end
    if fight or #(L.macroDropped or {}) == 0 then return false end
    local tr = E.Track()
    if not tr or E.NearGood(E.near, tr.wrote, ns.nav:PlayerPos()) then return false end
    L.Ask()
    return true
end

-- Is a step's eye on, by an eye or a name of yours?
function E.IsOn(s)
    local names, exact, fromStep = L.Names()
    local how = E.State({ s }, names, exact, fromStep, E.Track())
    return how == "eye" or how == "own"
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

local game = {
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
        E.Note((x.how == "done" and "done: " or "its quest left your log: ") .. E.Join(x.e.names) .. " (" .. x.e.key .. ")")
    end
    E.Set(left, tr.keepOwn)
    return #ended
end
local loadedAt
function E.Tick()
    local d = db()
    if not d or (d.eyedSince and not d.track and #(d.eyed or {}) == 0) then return end
    local now = GetTime()
    loadedAt = loadedAt or now
    local any = ns.quests and next(ns.quests:LogIds()) ~= nil
    if any and not d.eyedSince then E.FindOld(d, ns.questMarks.KillOf, E.All()) end
    E.Check(game, now, any or now - loadedAt > E.LOGIN_SECS)
end

-------------------------------------------------------------------------------
-- The eye on a row
-------------------------------------------------------------------------------
-- Pure: the tooltip. v: { who, state, on = { every name looked for now }, own = { names } (put aside), key, keyNote, fight,
-- platesOff, friendly, common (ordinary mobs: no sound), noRoom = { names of this row the macro can't hold now } }
function E.TipLines(v)
    local out = { "Flow Look: " .. v.who }
    local on = v.on or {}
    if v.state == "eye" or v.state == "own" then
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
    out[#out + 1] = "A click leaves the other eyes as they are. Ctrl + click: only this one."
    if #on > 0 then out[#out + 1] = "On now: " .. L.Few(on, 8) .. "." end
    if #on > 1 then
        out[#out + 1] = "One press, one mob: one nobody has tagged, the nearest as far as the game tells Flow. In a fight: in the order it had as the fight began."
    end
    if #(v.noRoom or {}) > 0 then
        out[#out + 1] = "No room in the key's macro for " .. E.Join(v.noRoom) .. " with so many on: it goes in once one is in sight, out of a fight."
    end
    if v.state == "eye" and #(v.own or {}) > 0 then out[#out + 1] = "With the last eye off it looks for your own again: " .. E.Join(v.own) .. "." end
    if v.key then out[#out + 1] = v.key .. (v.common and " targets one" or " targets it") .. " (the macro \"" .. L.MACRO .. "\")."
    else out[#out + 1] = "No key targets it yet. Right-click: set one." end
    if v.keyNote then out[#out + 1] = v.keyNote end
    if v.platesOff then
        out[#out + 1] = v.friendly and "Friendly nameplates are off (Shift + V): Flow sees them come only with those on."
            or "Enemy nameplates are off (V): Flow sees it come back only with those on."
    end
    if v.fight then out[#out + 1] = "In a fight: the watching changes now, the key's macro as the fight ends." end
    out[#out + 1] = "Right-click: every mob of its quest, and Flow Look's menu."
    return out
end
function E.Tip(rowSpecs)
    local names, exact, fromStep = L.Names()
    local tr = E.Track()
    local key = L.AnyKey()
    local friendly, common = rowSpecs[1].friendly, true
    for _, s in ipairs(rowSpecs) do common = common and s.common == true end
    local cvar = GetCVar and A.Safe(GetCVar(friendly and "nameplateShowFriends" or "nameplateShowEnemies"))
    local mine, state = E.NamesOf(rowSpecs), E.State(rowSpecs, names, exact, fromStep, tr)
    return E.TipLines({ who = E.Join(mine), state = state, on = names, noRoom = state and L.NoRoom(mine, L.macroDropped) or nil,
        own = tr and not tr.keepOwn and tr.own and tr.own.names or nil, key = key and L.KeyText(key) or nil, keyNote = L.KeyNote(),
        fight = InCombatLockdown() and true or false, platesOff = cvar == "0", friendly = friendly, common = common })
end
-- The eye's button of a row (RouteTracker.lua's plain button), its tooltip said again after a click.
local function click(rowSpecs)
    return function(button, mb)
        if mb == "RightButton" then L.Menu(E.QuestItems(rowSpecs)) return end
        E.Click(rowSpecs, IsControlKeyDown() and true or false)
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
-- Pure: the tooltip of the title bar's eye. v: { names (the mobs of the steps here), steps, on (how many are on), key, noRoom
-- (names the macro hasn't got now), fight, platesOff }
function E.AreaTip(v)
    local out = { "Flow Look: every mob to kill or loot here" }
    out[2] = string.format("%d steps in this area: %s.", v.steps, L.Few(v.names, 12))
    out[3] = v.on >= v.steps and "All on. Click: all off."
        or v.on > 0 and string.format("%d of %d on. Click: the rest too.", v.on, v.steps)
        or "Click: all on. Each goes off by itself when its step is done."
    if v.on > 0 and #(v.noRoom or {}) > 0 then
        out[#out + 1] = "Found only once you see their nameplate, out of a fight: " .. L.Few(v.noRoom, 12)
            .. ". The key's macro has room for about four names; the nearest are in it, and they change as you walk."
    elseif v.on < v.steps and #v.names > 4 then
        out[#out + 1] = "The key's macro has room for about four names: the nearest are in it, and they change as you walk. "
            .. "The others are found only once you see their nameplate, out of a fight."
    end
    out[#out + 1] = v.key and (v.key .. " targets one nobody has tagged, the nearest as far as the game tells Flow.")
        or "No key targets them yet. Right-click: set one."
    if v.platesOff then out[#out + 1] = "Enemy nameplates are off (V): Flow sees them only with those on." end
    if v.fight then out[#out + 1] = "In a fight: the watching changes now, the key's macro as the fight ends." end
    out[#out + 1] = "Ctrl + click: only these. Right-click: Flow Look's menu."
    return out
end
-- The eye on the Flow Tracker's title bar. b: its button (RT.MakeButton); list: E.AreaSpecs', or nil. With one step only
-- there's none: its row has its own. -> is it there?
function E.LayoutAll(b, list)
    local RT = ns.routeTracker
    if not (list and #list > 1 and E.On()) then return RT.SetButton(b, nil) end
    RT.SetButton(b, { icon = L.EYE_OPEN,
        tip = function()
            local names, on, key = E.NamesOf(list), E.CountOn(list), L.AnyKey()
            return E.AreaTip({ names = names, steps = #list, on = on, key = key and L.KeyText(key) or nil,
                noRoom = on > 0 and L.NoRoom(names, L.macroDropped) or nil, fight = InCombatLockdown() and true or false,
                platesOff = GetCVar ~= nil and A.Safe(GetCVar("nameplateShowEnemies")) == "0" })
        end,
        click = function(button, mb)
            if mb == "RightButton" then L.Menu() return end
            if IsControlKeyDown() then E.Click(list, true) else E.ClickAll(list) end
            local enter = button:GetScript("OnEnter")
            if enter and button:IsVisible() and button:IsMouseOver() then enter(button) end
        end })
    b.lit = E.CountOn(list) == #list
    b.icon:SetDesaturated(not b.lit)
    b.icon:SetAlpha(b.lit and 1 or 0.4)
    return true
end
-- Every mob of a quest, on or off with one click: a menu's row for each quest of a row with more than one step for mobs.
-- all: E.All()'s (the tests pass their own). -> menu entries
function E.QuestItems(rowSpecs, all)
    local out, had = {}, {}
    all = all or E.All()
    for _, r in ipairs(rowSpecs or {}) do
        local id = r.step.quest
        if not had[id] then
            had[id] = true
            local list = E.OfQuest(all, id)
            if #list > 1 then
                local on = 0
                for _, s in ipairs(list) do if E.IsOn(s) then on = on + 1 end end
                out[#out + 1] = { text = string.format("Every mob of %s (%d of %d on)", tostring(list[1].title or "its quest"), on, #list), checked = on == #list,
                    tip = "Flow Look: turns on the eye of each of them: " .. E.Join(E.NamesOf(list)) .. ". All on already: all off. Other eyes stay as they are.",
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
    local out = { { text = "Watch for " .. E.Join(s[1].names) .. " (Flow Look)", checked = E.IsOn(s[1]),
        tip = "Flow Look: its key targets it, until this step is done, with a sound when a named one shows. Ctrl: only this one.",
        func = function() E.Click(s, IsControlKeyDown() and true or false) end } }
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
        out[1] = string.format("  set from the Flow Tracker's eyes: %s; your own names put aside: %s%s%s", tr.wrote,
            #((tr.own or {}).names or {}) > 0 and E.Join(tr.own.names) or "none", tr.keepOwn and " (watched too)" or "",
            E.waits and "; the macro waits for the fight's end" or "")
        for _, e in ipairs(tr.list) do
            out[#out + 1] = string.format("    %s for [%s] %s, since %s: %s", E.Join(e.names), tostring(e.key), tostring(e.text or "?"),
                tostring(e.at or "?"), E.Ended(e.step, game) or "still to do")
        end
    end
    local eyed = {}
    for i, e in ipairs((db() or {}).eyed or {}) do eyed[i] = e.name .. " (" .. tostring(e.key) .. ")" end
    out[#out + 1] = "  names an eye set, never kept as yours: " .. (#eyed > 0 and E.Join(eyed) or "none")
    local g = GetCVar
    out[#out + 1] = string.format("  nameplates: enemies %s, friends %s, always %s", tostring(g and A.Safe(g("nameplateShowEnemies"))),
        tostring(g and A.Safe(g("nameplateShowFriends"))), tostring(g and A.Safe(g("nameplateShowAll"))))
    for i = #E.events, 1, -1 do out[#out + 1] = "    " .. E.events[i] end
    return out
end

ns:OnLoad(function() ns.perf.NewTicker(1, function() pcall(E.Tick); pcall(E.WalkTick) end) end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "route", topic = "combat", window = "tracker",
        label = "An eye beside mobs on the Flow Tracker",
        note = "(a click: Flow Look looks for them)",
        tip = "On a step for a mob, or someone who walks about: click the eye and Flow Look looks for it: its key targets it, "
            .. "and a sound says when a named one shows. Click again: off. Several can be on at once; Ctrl + click: only that one. "
            .. "The eye on its title bar does every mob to kill or loot in your area at once. "
            .. "Off: no eyes; the step's right-click menu still has it.",
        get = function() return E.On() end,
        set = function(on)
            local d = db()
            if d then d.noEyes = (not on) or nil end
            if ns.routeTracker and ns.routeTracker.Refresh then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
        end,
    })
end
