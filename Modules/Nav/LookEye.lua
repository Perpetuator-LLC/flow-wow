-------------------------------------------------------------------------------
-- Flow - Nav/LookEye.lua
-- An eye beside the mobs of a step on the Flow Tracker: a click sets Flow Look to them (26.52.93).
--
-- "I'm sitting over here waiting for this Marcel ... it would be really nice if the flow tracker, when it had like
-- kill Marcel, kill Fardel, kill Kenata ... had like a little look icon or something and I could click that, it would
-- automatically set the flow look to that. I like the eyeball when flow is looking ... just like we do with the quest
-- items here, but just on those objectives." (To Steal From Thieves, Arathi Highlands, 27 Dec.)
--
--   Which rows   every step for a mob, killed or looted (the heads were "collect" steps); and a quest giver, or
--                whoever a quest is handed in to, who walks about. (26.52.94) Common ones too: "I have to kill plains
--                creepers or the giant creepers, and it would be great if it ... showed the icon with the little
--                eyeball so I could click that and target those mobs". Those are watched without a sound: there's
--                always another one, and a sound for each would be noise. The key is what they're for.
--   Its look     Flow Look's own eye, bright while Flow Look looks for that mob, however that was set; else faded.
--   Click        watch for it; again: stop; another row's eye: that one instead. Ctrl or Shift + click adds it.
--   One state    the names go where typed ones go (ns.db.look.names), so the window, Flow Top Bar, /flow look and the
--                eyes always show the same. What you typed yourself is put aside (track.own) and comes back after.
--   It ends      when the step is done or its quest leaves your log; the others you added go on. A wait for it to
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
E.WALK_YARDS = 60     -- a path at least this long is walking about, not pacing in front of a door
E.GONE_SECS = 6       -- a quest out of the log this long has left it (the log is empty for a moment at login)
E.LOGIN_SECS = 30     -- and an empty log is only believed this long after loading
E.ROOM = 18           -- room for the eye at a row's right end
E.SIZE = 16
E.KEEP_EVENTS = 12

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
-- (Nav/MobSpots.lua's); o.byRate(mobs) -> the likeliest first; o.walks(step) -> does its giver walk about.
-- -> { key, step, names, common (true: ordinary mobs, watched without a sound), friendly }, or nil (nobody to look for)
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
        if not (o.walks and o.walks(step)) then return nil end   -- (stands where the arrow takes you)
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
    if #mobs == 0 and goal.kind == "collect" then
        -- (Nobody drops it: whoever hands it over, by name.)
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
-- Pure: how far a mob's paths reach (yards): the longest of them, corner to corner. paths: MobSpots.lua's MS.Paths.
function E.Reach(paths)
    local most = 0
    for _, path in ipairs(paths or {}) do
        local x1, x2, y1, y2
        for _, p in ipairs(path) do
            if p.wx and p.wy then
                x1, x2 = math.min(x1 or p.wx, p.wx), math.max(x2 or p.wx, p.wx)
                y1, y2 = math.min(y1 or p.wy, p.wy), math.max(y2 or p.wy, p.wy)
            end
        end
        if x1 then most = math.max(most, math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)) end
    end
    return most
end

-------------------------------------------------------------------------------
-- Pure: what's watched, and what a click makes of it
-------------------------------------------------------------------------------
function E.Join(names) return table.concat(names or {}, ", ") end
-- The names of a list of steps, each once, after your own (own: only when a Ctrl + click added to them).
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
-- A click. state: E.State's; add: Ctrl or Shift held; hasOwn: names of your own are being looked for.
-- -> the new list, keepOwn (your own names stay among them), what it did ("stop" | "add" | "watch" | "unown")
function E.Next(list, specs, state, add, hasOwn, keepOwn)
    if state == "own" then return list or {}, keepOwn, "unown" end
    if state == "eye" then return E.Without(list, specs), keepOwn, "stop" end
    local out = {}
    if add then for _, e in ipairs(E.Without(list, specs)) do out[#out + 1] = e end end
    for _, s in ipairs(specs or {}) do out[#out + 1] = s end
    if add then
        local own = keepOwn or (hasOwn and #(list or {}) == 0) or nil
        return out, own, (own or #out > #(specs or {})) and "add" or "watch"
    end
    return out, nil, "watch"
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
-- Does whoever gives a quest, takes it in, or hands something over for it, walk about?
local function walks(step)
    local Q = ns.quests
    local id = step.what == "giver" and step.n or nil
    if not id and Q and Q.QuestieGet then
        local quest = Q:QuestieGet("GetQuest", step.quest)
        local list
        if step.what == "pickup" then list = type(quest) == "table" and type(quest.Starts) == "table" and quest.Starts.NPC
        else list = Q.FinisherOf(quest).NPC end
        id = type(list) == "table" and list[1] or nil
    end
    local e = npcOf(id)
    return e ~= nil and E.Reach(e.paths) >= E.WALK_YARDS
end
-- A step's people, worked out once for each step the route makes.
local specs = setmetatable({}, { __mode = "k" })
function E.For(goal)
    if type(goal) ~= "table" then return nil end
    local s = specs[goal]
    if s == nil then
        local ok, r = pcall(function()
            local need = ns.areas and select(2, ns.areas.Count(goal)) or nil
            return E.Spec(goal, { need = need, npc = npcOf, byRate = ns.quests and ns.quests.ByRate, walks = walks })
        end)
        s = ok and r or false
        if s then s.text = goal.text or goal.title end
        specs[goal] = s
    end
    return s or nil
end
-- A row's: its step's, or each step's of an area's one row (Areas.lua). -> list, or nil
function E.RowSpecs(goal, members)
    local out = {}
    for _, g in ipairs(members or { goal }) do
        local s = E.For(g)
        if s then out[#out + 1] = s end
    end
    return #out > 0 and out or nil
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
-- The names a window would save: still the eyes' own?
function E.Keeps(names)
    local tr = E.Track()
    return tr ~= nil and E.Join(names) == tr.wrote
end
-- Your own names, put aside, stay among those you looked for before (Up in the window's box).
local function remember(d, own)
    if own and #(own.names or {}) > 0 then d.history = L.AddHistory(d.history, E.Join(own.names)) end
end
-- What the eyes set is over, and whoever calls sets other names.
function E.Forget(why)
    local d = db()
    if not (d and E.Track()) then return false end
    remember(d, d.track.own)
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
-- Sets the list (empty: your own names come back).
function E.Set(list, keepOwn)
    local d = db()
    if not d then return end
    local tr = E.Track()
    local own = tr and tr.own or { names = d.names or {}, exact = d.exact }
    if #list == 0 then
        d.track, d.names, d.exact = nil, own.names or {}, own.exact
    else
        d.names = E.Union(list, keepOwn and own.names or nil)
        -- (With your own names among them, as you had it: a part of a name of yours still counts.)
        if keepOwn then d.exact = own.exact else d.exact = true end
        d.track = { list = list, own = own, keepOwn = keepOwn or nil, wrote = E.Join(d.names) }
    end
    E.Apply()
end
-- An eye (or the menu's row) clicked. add: Ctrl or Shift. -> what it did
function E.Click(rowSpecs, add)
    local d = db()
    if not (d and rowSpecs) then return nil end
    local tr = E.Track()
    local names, exact, fromStep = L.Names()
    local state = E.State(rowSpecs, names, exact, fromStep, tr)
    local list, keepOwn, did = E.Next(tr and tr.list, rowSpecs, state, add, #(d.names or {}) > 0, tr and tr.keepOwn)
    local who = E.Join(E.NamesOf(rowSpecs))
    if did == "unown" then
        -- (You typed it yourself: Up in the window's box still has it.)
        remember(d, tr and tr.own or d)
        if tr then
            tr.own.names = E.DropOwn(tr.own.names, tr.own.exact, rowSpecs)
            E.Set(list, keepOwn)
        else
            d.names = E.DropOwn(d.names, d.exact, rowSpecs)
            E.Apply()
        end
        E.Note("stopped, one you typed: " .. who)
        return did
    end
    local kept = {}
    for _, e in ipairs(list) do
        kept[#kept + 1] = { key = e.key, step = e.step, names = e.names, text = e.text, common = e.common, friendly = e.friendly,
            at = e.at or date("%H:%M:%S") }
    end
    E.Note((did == "stop" and "stopped: " or did == "add" and "added: " or "set: ") .. who .. " (" .. rowSpecs[1].key .. ")")
    E.Set(kept, keepOwn)
    -- (No key yet: said once a session, and nothing opens by itself.)
    if did ~= "stop" and not E.saidKey and not E.HasKey() then
        E.saidKey = true
        ns:Print("Flow Look: watching for " .. who .. ". No key targets it yet: /flow look sets one up.")
    end
    return did
end
-- Is there a key that runs Flow Look: its own, or that of the button with the job?
function E.HasKey()
    local d = db()
    if d and type(d.key) == "string" and d.key ~= "" then return true end
    return L.Host() ~= nil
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
-- The steps that ended leave; the ones you added go on; none left: your own names come back. g: the game's word (the
-- tests pass their own); now: GetTime(); ready: the quest log can be believed. -> how many ended
E.goneAt = {}
function E.Check(g, now, ready)
    local tr = E.Track()
    if not tr then return 0 end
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
    if #ended == 0 then return 0 end
    for _, x in ipairs(ended) do
        E.Note((x.how == "done" and "done: " or "its quest left your log: ") .. E.Join(x.e.names) .. " (" .. x.e.key .. ")")
    end
    E.Set(left, tr.keepOwn)
    return #ended
end
local loadedAt
function E.Tick()
    local d = db()
    if not (d and d.track) then return end
    local now = GetTime()
    loadedAt = loadedAt or now
    local any = ns.quests and next(ns.quests:LogIds()) ~= nil
    E.Check(game, now, any or now - loadedAt > E.LOGIN_SECS)
end

-------------------------------------------------------------------------------
-- The eye on a row
-------------------------------------------------------------------------------
-- Pure: the tooltip. v: { who, state, others = { names }, own = { names } (put aside), key, keyNote, fight, platesOff,
-- friendly, common (ordinary mobs: no sound) }
function E.TipLines(v)
    local out = { "Flow Look: " .. v.who }
    if v.state == "eye" or v.state == "own" then
        out[#out + 1] = v.common and "Looking for these, until this step is done. No sound: there's always another one. Click: stop."
            or "Watching for it: a sound when it shows, and it keeps watching while you wait for it to come back. Click: stop."
        if v.state == "eye" and #(v.own or {}) > 0 then out[#out + 1] = "After that it looks for your own again: " .. E.Join(v.own) .. "." end
    else
        if v.state == "step" then
            out[#out + 1] = "Flow Look watches for it quietly, as the mob your step names. Click: with the sound too."
        else
            out[#out + 1] = v.common and "Click: look for these, so Flow Look's key targets one, until this step is done."
                or "Click: watch for it. A sound when it shows, until this step is done."
        end
        if #(v.others or {}) > 0 and v.state ~= "step" then
            out[#out + 1] = "Watching now: " .. E.Join(v.others) .. ". Ctrl or Shift + click: this one too."
        else
            out[#out + 1] = "Ctrl or Shift + click: more than one."
        end
    end
    if v.key then out[#out + 1] = v.key .. (v.common and " targets one" or " targets it") .. " (the macro \"" .. L.MACRO .. "\")."
    else out[#out + 1] = "No key targets it yet. Right-click: set one." end
    if v.keyNote then out[#out + 1] = v.keyNote end
    if v.platesOff then
        out[#out + 1] = v.friendly and "Friendly nameplates are off (Shift + V): Flow sees them come only with those on."
            or "Enemy nameplates are off (V): Flow sees it come back only with those on."
    end
    if v.fight then out[#out + 1] = "In a fight: the watching changes now, the key's macro as the fight ends." end
    out[#out + 1] = "Right-click: Flow Look's menu."
    return out
end
function E.Tip(rowSpecs)
    local d = db() or {}
    local names, exact, fromStep = L.Names()
    local tr = E.Track()
    local key = d.key
    if not key or key == "" then
        local J = ns.buttons
        key = L.HostKeys(L.Host(), J and J.KeyOf)[1]
    end
    local friendly, common = rowSpecs[1].friendly, true
    for _, s in ipairs(rowSpecs) do common = common and s.common == true end
    local cvar = GetCVar and A.Safe(GetCVar(friendly and "nameplateShowFriends" or "nameplateShowEnemies"))
    return E.TipLines({ who = E.Join(E.NamesOf(rowSpecs)), state = E.State(rowSpecs, names, exact, fromStep, tr), others = names,
        own = tr and not tr.keepOwn and tr.own and tr.own.names or nil, key = key and L.KeyText(key) or nil, keyNote = L.KeyNote(),
        fight = InCombatLockdown() and true or false, platesOff = cvar == "0", friendly = friendly, common = common })
end
-- The eye's button of a row (RouteTracker.lua's plain button), its tooltip said again after a click.
local function click(rowSpecs)
    return function(button, mb)
        if mb == "RightButton" then L.Menu() return end
        E.Click(rowSpecs, (IsControlKeyDown() or IsShiftKeyDown()) and true or false)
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
-- The row's right-click menu has the same, the Flow Router's too, which has no eyes. -> a menu entry, or nil
function E.MenuItem(goal, members)
    local s = E.RowSpecs(goal, members)
    if not s then return nil end
    if #s > 1 then s = { s[1] } end   -- (an area's one row: its first step's mobs, not a dozen names)
    local names, exact, fromStep = L.Names()
    local state = E.State(s, names, exact, fromStep, E.Track())
    return { text = "Watch for " .. E.Join(s[1].names) .. " (Flow Look)", checked = state == "eye" or state == "own",
        tip = "Flow Look: its key targets it, until this step is done, with a sound when a named one shows. Ctrl: add it to what it looks for now.",
        func = function() E.Click(s, IsControlKeyDown() and true or false) end }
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
    local g = GetCVar
    out[#out + 1] = string.format("  nameplates: enemies %s, friends %s, always %s", tostring(g and A.Safe(g("nameplateShowEnemies"))),
        tostring(g and A.Safe(g("nameplateShowFriends"))), tostring(g and A.Safe(g("nameplateShowAll"))))
    for i = #E.events, 1, -1 do out[#out + 1] = "    " .. E.events[i] end
    return out
end

ns:OnLoad(function() ns.perf.NewTicker(1, function() pcall(E.Tick) end) end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "route", topic = "combat", window = "tracker",
        label = "An eye beside mobs on the Flow Tracker",
        note = "(a click: Flow Look looks for them)",
        tip = "On a step for a mob, or someone who walks about: click the eye and Flow Look looks for it: its key targets it, "
            .. "and a sound says when a named one shows. Click again to stop; Ctrl or Shift + click for more than one. "
            .. "Off: no eyes; the step's right-click menu still has it.",
        get = function() return E.On() end,
        set = function(on)
            local d = db()
            if d then d.noEyes = (not on) or nil end
            if ns.routeTracker and ns.routeTracker.Refresh then pcall(ns.routeTracker.Refresh, ns.routeTracker) end
        end,
    })
end
