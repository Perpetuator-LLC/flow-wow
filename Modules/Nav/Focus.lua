-------------------------------------------------------------------------------
-- Flow - Nav/Focus.lua
-- A custom route is the quest lines you picked, and nothing else (0.35.358).
--
-- "Once the user clicks an objective and says go here next, it would be cool
-- if it would pick the quest line that I am now watching and show me how to
-- complete that entire quest line ... when that thing is picked, that's all
-- you see. If you open up the Flow Router, it's just the route to complete
-- that quest line, not the 100 things they still need to do. [From Flow
-- Improvements] if the user clicks that button it should make that the
-- route; clicks it on another one, that also gets added: two quest lines,
-- optimal path between them. [And] remove this step, and then everything
-- after it in that quest line goes away; clear the whole quest line and
-- everything goes."
--
-- A line is what a pick stands for:
--   a quest        that quest and the quests that must be done before it (alone = true; 26.53.214: "they're in the
--                  mindset of quests". A pick was its whole quest line until then)
--   a quest line   the same, and the quests the quest data chains after it. When it's part of a class quest that
--                  teaches a spell (Curing the Sick, for Cure Poison), the line runs to the quest that teaches it
--                  and is named after the spell.
--   a dungeon      the run's quests and its entrance
--   anything else  that one step (a trainer, a profession step).
-- While you have lines, the route is their steps, ordered as always
-- (shortest, the picked step first), and the errands worth doing on the way
-- (0.35.377, below: "Route includes on a custom route"). The next quest of a line is added as a
-- step to pick up as soon as it can be, even where Flow wouldn't have offered
-- it. A line leaves by itself when its quests are done.
--
-- Picking: "Only this quest" in a quest's or a step's menu, or Ctrl + click on anything that adds (Nav.lua N.CustomAdd):
-- it's your route and nothing else is; what was waits behind it and comes back (OnlyQuest.lua). From then on "Add to my
-- custom route" adds lines. (26.52.101) "Do this first" on your usual route makes the other kind of custom route: the
-- step goes to the top and everything else stays (Picks.lua). F.State says which it is.
-- Removing: right-click a step: "Take it off my custom route", or "Remove this quest and what follows it" (the line
-- now ends before that quest).
-- Clearing: the bar under the Flow Tracker ("Custom route: ... x back"), the entry at the top of the Flow menu, or
-- choosing Auto or Shortest.
-------------------------------------------------------------------------------

local _, ns = ...
local F = {}
ns.focus = F

F.MAX_BACK, F.MAX_AFTER = 12, 20

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------

-- The quest a step belongs to ("875:1", "875:done", "pickup:875" -> 875).
function F.QuestOf(key)
    if type(key) ~= "string" then return nil end
    return tonumber(key:match("^pickup:(%d+)$") or key:match("^(%d+):"))
end

-- The quests to do before `id` that aren't done, the earliest first.
--   get(id) -> { id, name, raw = { preQuestGroup, preQuestSingle, nextQuestInChain } } or nil
function F.Before(id, get, isDone, out, seen, depth)
    out, seen, depth = out or {}, seen or {}, depth or 0
    local q = get(id)
    if not q or depth >= F.MAX_BACK then return out end
    local raw = q.raw or {}
    local pres = {}
    for _, p in ipairs(type(raw.preQuestGroup) == "table" and raw.preQuestGroup or {}) do
        if not isDone(p) then pres[#pres + 1] = p end                 -- all of these
    end
    local single = type(raw.preQuestSingle) == "table" and raw.preQuestSingle or {}
    local any = false
    for _, p in ipairs(single) do if isDone(p) then any = true end end
    if not any and #single > 0 then pres[#pres + 1] = single[1] end   -- and one of these
    for _, p in ipairs(pres) do
        if not seen[p] and get(p) then
            seen[p] = true
            F.Before(p, get, isDone, out, seen, depth + 1)
            out[#out + 1] = p
        end
    end
    return out
end

-- The quests the quest data chains after `id`, in order.
function F.After(id, get)
    local out, seen, cur = {}, { [id] = true }, get(id)
    for _ = 1, F.MAX_AFTER do
        local nextId = cur and cur.raw and tonumber(cur.raw.nextQuestInChain)
        if not nextId or nextId == 0 or seen[nextId] then break end
        cur = get(nextId)
        if not cur then break end
        seen[nextId] = true
        out[#out + 1] = nextId
    end
    return out
end

-- A pick's line: the quests in the order you do them, and its name.
--   teach: { { spell, id } } the quests that teach your class a spell you lack
function F.Line(id, get, isDone, teach)
    local ids, seen = {}, {}
    local function add(x) if not seen[x] then seen[x] = true; ids[#ids + 1] = x end end
    for _, p in ipairs(F.Before(id, get, isDone)) do add(p) end
    add(id)
    for _, n in ipairs(F.After(id, get)) do add(n) end
    local title
    -- Part of a class quest's chain: the line runs to the quest that teaches the spell.
    for _, t in ipairs(teach or {}) do
        local chain = F.Before(t.id, get, isDone)
        chain[#chain + 1] = t.id
        local mine = false
        for _, x in ipairs(chain) do if seen[x] then mine = true end end
        if mine then
            for _, x in ipairs(chain) do add(x) end
            title = title or t.spell
        end
    end
    if not title then
        local last = get(ids[#ids]) or get(id)
        title = last and last.name or ("quest " .. tostring(id))
    end
    return ids, title
end

-- A line cut short: the quests before `stop` (nil: all of them).
function F.Cut(ids, stop)
    if not stop then return ids end
    local out = {}
    for _, x in ipairs(ids) do
        if x == stop then break end
        out[#out + 1] = x
    end
    return out
end

-- Does a step belong to your lines? quests: { [questID] = true }; keys: { [step key] = true }
--   also(goal): another reason to keep it (an errand ticked for custom routes)
function F.Keeps(goal, quests, keys, also)
    if type(goal) ~= "table" or type(goal.key) ~= "string" then return false end
    if keys and (keys[goal.key] or (goal.inGroup and keys[goal.inGroup])) then return true end   -- (inGroup: RareDrops.lua)
    if also and also(goal) then return true end
    local id = ns.takeStep.About(goal)
    if id ~= nil and quests ~= nil and quests[id] == true then return true end
    -- The crossing a line needs to go on (Crossings.lua): its zeppelin or boat.
    for q in pairs(type(goal.forQuests) == "table" and quests and goal.forQuests or {}) do
        if quests[q] then return true end
    end
    return false
end
function F.FilterBy(list, quests, keys, also)
    local out = {}
    for _, g in ipairs(list or {}) do
        if F.Keeps(g, quests, keys, also) then out[#out + 1] = g end
    end
    return out
end

-------------------------------------------------------------------------------
-- Route includes on a custom route (0.35.377)
--
-- "I just land in the Undercity and I can get a class trainer, a weapon
-- skill or riding: those should take me there on my way to do my own custom
-- path ... really custom routes are just turning [the quest kinds] off."
--
-- So a custom route is: your lines in place of the quest kinds (current, new,
-- low-level, battleground quests: a routeKind with custom = "lines"), plus
-- every other kind that's ticked. Those other kinds have ticks of their own
-- while you're on a custom route (ns.db.nav.focusKinds), so what you tick
-- here doesn't change your usual route. They start on, except a kind
-- registered with custom = false (professions). A kind added later needs
-- nothing: it's an errand, on by default.
-------------------------------------------------------------------------------
-- Pure: does a custom route stand in for this kind? / does this kind start ticked on one?
function F.ReplacesDef(def) return type(def) == "table" and def.custom == "lines" end
function F.KindDefault(def) return not (type(def) == "table" and def.custom == false) end
function F.Replaces(kind) return F.ReplacesDef(ns:Get("routeKind", kind)) end
function F.KindOn(kind)
    local def = ns:Get("routeKind", kind)
    if def and def.get then return def.get() and true or false end   -- (a setting of its own: Nav.lua N:Includes)
    local saved = ns.db.nav.focusKinds and ns.db.nav.focusKinds[kind]
    if saved ~= nil then return saved end
    return F.KindDefault(def)
end
function F.SetKind(kind, on)
    local def = ns:Get("routeKind", kind)
    if def and def.set then return def.set(on and true or false) end
    ns.db.nav.focusKinds = ns.db.nav.focusKinds or {}
    ns.db.nav.focusKinds[kind] = on and true or false
end
-- Pure: an errand step that rides along (its kind passed the custom route's
-- ticks already, Nav.lua). Not a crossing: that goes by the line that needs it.
function F.Errand(goal, replaces)
    if type(goal) ~= "table" or goal.routeKind == nil or goal.forQuests then return false end
    return not replaces(goal.routeKind)
end
-- (0.35.907) On a custom route of dungeon runs alone (Ctrl + "Add this dungeon to my custom route"), only the
-- errands that get you ready for the trip ride along: training, selling, repairs, the bank, flights. A kind
-- registered with withDungeon = false (professions, repeatable hand-ins) is an activity of its own and
-- stays off, whatever its tick: the player chose Razorfen Kraul and the route's first steps were "Pick
-- Bruiseweed: Herbalism 192 -> 225" and Mangletooth's Blood Shard blessing.
-- Pure: def: the kind's registration; dungeonsOnly: every line is a dungeon run.
function F.WithDungeonDef(def, dungeonsOnly)
    if not dungeonsOnly then return true end
    return not (type(def) == "table" and def.withDungeon == false)
end
-- A flight path to learn only rides along when you're all but standing at it
-- (0.35.386: "I walked a little too close to the bat handler in Silverpine
-- and it tried to route me there instead of letting me do my quest; my quest
-- was closer than the flight path"). On your usual route a flight master
-- within 800 yd is a step that comes first; on a custom route that pulled you
-- off your line.
-- Pure: yards: from you to it (nil: can't tell).
F.FLIGHT_NEAR = 150
function F.FlightFits(goal, yards, near)
    if type(goal) ~= "table" or goal.routeKind ~= "flightpaths" then return true end
    return yards ~= nil and yards <= (near or F.FLIGHT_NEAR)
end
local function yardsTo(goal)
    local pt = goal.points and goal.points[1]
    local H = ns.hearth
    if not (pt and H and H.YardsFromYou) then return nil end
    local ok, d = pcall(H.YardsFromYou, pt)
    return ok and d or nil
end

F.YardsTo = yardsTo

-- Pure: why nothing of your custom route can be done now, from its steps (nil: can't tell).
--   money: your copper (nil: not known); coin(copper) -> words; away(goal) -> why it can't be walked to (optional: across
--   the sea); none: why there isn't a step at all (optional: F.DungeonWhy's)
function F.IdleWhy(goals, money, coin, away, none)
    if #(goals or {}) == 0 then return none end
    for _, g in ipairs(goals or {}) do
        local what = tostring(g.text or g.title or "your step")
        if g.blockedBy then return what .. ": " .. tostring(g.blockedBy) end
        if g.cost and money and g.cost > money then
            return string.format("%s costs %s and you have %s", what, tostring(coin(g.cost)), tostring(coin(money)))
        end
        if type(g.points) ~= "table" or #g.points == 0 then return what .. " has no place Flow knows" end
        local over = away and away(g)
        if over then return what .. ": " .. over end
    end
    return nil
end
-- Pure (26.53.9): why a dungeon run gives no step now. name: the run's; o: { run (known), ticked, inside (you're in it),
-- been (you just came out), door (Flow knows its entrance), done (its quests in your log are all finished) }
function F.DungeonNone(name, o)
    name = tostring(name or "the dungeon")
    if not o.run then return "Flow hasn't worked out " .. name .. "'s quests yet" end
    if not o.ticked then return name .. " isn't ticked under Dungeons any more" end
    if o.inside then return "you're in a dungeon now" end
    if o.been then return "you've just been in " .. name end
    if not o.door then return "Flow doesn't know where " .. name .. "'s entrance is" end
    if o.done then return "your quests for " .. name .. " are finished, and Flow has no place to hand them in" end
    return "Flow has no step for " .. name .. " now"
end
-- The same for a run now. line: { dungeon, title }
function F.DungeonWhy(line)
    local D = ns.dungeons
    local ok, run = pcall(D.Run, D, line.dungeon)
    run = ok and run or nil
    local been, inside = ns.db.nav.dungeonIn, (ns.inside.Where())
    return F.DungeonNone(run and run.name or line.title, { run = run ~= nil, ticked = D:IsPrepared(line.dungeon), inside = inside,
        been = run ~= nil and been ~= nil and been.key == run.dungeon, door = run ~= nil and run.entrance ~= nil,
        done = run ~= nil and #(run.ready or {}) > 0 })
end
-- (26.53.9) What each dungeon run in your route gave, for the log and the diagnostics: "it doesn't change my route", and
-- nothing kept said what the click had come to. list: the steps kept. Logged when it changes.
F.GAVE_MOST = 12
-- Pure: the words. keys: its steps' keys; why: why there are none.
function F.GaveText(keys, why)
    if #keys == 0 then return "no step: " .. tostring(why or "not known") end
    local shown = {}
    for i = 1, math.min(#keys, F.GAVE_MOST) do shown[i] = tostring(keys[i]) end
    return string.format("%d step%s: %s%s", #keys, #keys == 1 and "" or "s", table.concat(shown, ", "),
        #keys > #shown and string.format(", and %d more", #keys - #shown) or "")
end
F.gave = {}   -- [run key] = its words
function F.NoteDungeons(entries, list, quiet)
    local was = F.gave
    F.gave = {}
    for _, e in ipairs(entries or {}) do
        if e.dungeon then
            local keys = {}
            for key in pairs(ns.picks.StepsOf(e, list)) do keys[#keys + 1] = key end
            table.sort(keys)
            local text = F.GaveText(keys, #keys == 0 and F.DungeonWhy(e) or nil)
            F.gave[e.dungeon] = text
            if was[e.dungeon] ~= text and not quiet then ns:Log("nav", "your route's dungeon " .. tostring(e.title or e.dungeon) .. ": " .. text) end
        end
    end
end
-- Pure (26.53.9): with a dungeon run across the sea, the zeppelin or boat to it is one of its steps. A crossing goes by the
-- quests that need it (forQuests), and an entrance is no quest's. kept: the lines' steps; list: every step; awayOf(goal) ->
-- its continent when it isn't yours; keys: { [step key] = true }, steps picked on their own. -> the crossings to add
function F.CrossingsFor(kept, list, awayOf, keys)
    local to, has, out = {}, {}, {}
    for _, g in ipairs(kept or {}) do
        has[g.key] = true
        local own = g.provider == "dungeon" and not g.optional or keys ~= nil and keys[g.key] == true
        local cont = own and awayOf(g) or nil
        if cont ~= nil then to[cont] = true end
    end
    if next(to) then
        for _, g in ipairs(list or {}) do
            if type(g.key) == "string" and g.key:find("^cross:") and g.toCont ~= nil and to[g.toCont] and not has[g.key] then out[#out + 1] = g end
        end
    end
    return out
end
local function awayNow()
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    if not (p and p.cont ~= nil and N.AwayCont) then return function() return nil end end
    return function(g)
        local ok, cont = pcall(N.AwayCont, g, p.cont)
        return ok and cont or nil
    end
end
local function awayWords()
    local off = awayNow()
    return function(g) return off(g) ~= nil and (ns.nav.AwayWords(g):gsub("%.$", "")) or nil end
end
-- (26.53.9) Your custom route waits, and why, in a line for where you look: the Flow Router's title, the bar under the
-- tracker, Flow Dungeon Map. It was said once in chat only. key: about this dungeon run alone. nil: nothing waits.
function F.WaitText(key)
    if F.State() == "lines" then
        if not F.idle or (key and not F.HasDungeon(key)) then return nil end
        return "Your custom route waits: " .. (F.idleWhy or "nothing in it can be done from here now") .. ". Your usual route shows until then."
    end
    for _, e in ipairs(ns.picks.List()) do
        if e.dungeon and e.waits and (key == nil or e.dungeon == key) then
            return tostring(e.title or "The dungeon") .. " waits: " .. F.DungeonWhy(e) .. ". The rest of your route goes on until then."
        end
    end
    return nil
end
-- Pure (0.35.803): the log's words for a custom route that starts or stops waiting.
function F.IdleLog(idle, why, n)
    if idle then return string.format("waiting, your usual route shows (%d of its own step(s)): %s", n or 0, tostring(why or "nothing here can be done")) end
    return string.format("can be done here: %d of its own step(s), with the errands ticked for it", n or 0)
end
-- Pure: the steps you can pay for (money nil: not known, all of them).
function F.Payable(goals, money)
    local out = {}
    for _, g in ipairs(goals or {}) do
        if not (money and g.cost and g.cost > money) then out[#out + 1] = g end
    end
    return out
end
-- Pure: the chat line when your custom route waits.
function F.IdleText(why)
    if why then
        return "Custom route: " .. why .. ". It stays your custom route and comes onto the route when it can be done; your usual route shows until then. Click the bar under the Flow Tracker to clear it."
    end
    return "Custom route: nothing in it can be done from here right now, so your usual route is showing. Click the bar under the Flow Tracker to clear it."
end
-- Can the route take you to a step now? (It has a place and nothing holds it.)
function F.Routable(goal)
    return type(goal) == "table" and type(goal.points) == "table" and #goal.points > 0 and not goal.blockedBy
end
-- Pure: is there anything in these steps the arrow could point at?
function F.AnyRoutable(list)
    for _, g in ipairs(list or {}) do if F.Routable(g) then return true end end
    return false
end

-- Is there a step the arrow could point at on the continent you're on? (A
-- step across the sea has a place, but not one you can walk to: its
-- crossing, Crossings.lua, is the step that counts then.)
function F.AnyHere(list)
    local N = ns.nav
    local p = N and N.PlayerPos and N:PlayerPos()
    local cont = p and p.cont
    for _, g in ipairs(list or {}) do
        if F.Routable(g) then
            if cont == nil or not N.AwayCont then return true end
            local ok, away = pcall(N.AwayCont, g, cont)
            if not ok or away == nil then return true end
        end
    end
    return false
end

-- The bar's words: "Custom route: only Cure Poison + Aquatic Form". (Your picks with the rest after them: ns.picks.Words.)
function F.Text(titles)
    if #titles == 0 then return "Custom route" end
    local shown = {}
    for i = 1, math.min(3, #titles) do shown[i] = tostring(titles[i]) end
    return "Custom route: only " .. table.concat(shown, " + ") .. (#titles > 3 and string.format(" + %d more", #titles - 3) or "")
end

-------------------------------------------------------------------------------
-- Your lines
-------------------------------------------------------------------------------
local function lines()
    ns.db.nav.focus = ns.db.nav.focus or {}
    return ns.db.nav.focus
end
F.Lines = lines   -- (the one answer to "what's on your custom route": never nav.focus from elsewhere)
local function source()
    local Q = ns.quests
    local src = Q and Q.Source and Q:Source()
    if not (src and src.get) then return nil end
    return src.get, function(id) return Q.IsCompleted and Q:IsCompleted(id) and true or false end
end
-- A quest's name: from the quest data, else your quest log.
function F.NameOf(id)
    local get = source()
    local ok, q = pcall(get or function() end, id)
    if ok and q and q.name then return q.name end
    for _, e in ipairs(ns.quests.LogEntries() or {}) do if e.id == id and e.title then return e.title end end
    return "quest " .. tostring(id)
end
local function teaching()
    local out = {}
    local _, token = UnitClass("player")
    local known = ns.replaced.Have()
    for _, s in ipairs(ns:Get("classSpells", token or "") or {}) do
        if type(s.quest) == "table" and not known[s.spell] then
            for _, id in ipairs(s.quest) do out[#out + 1] = { spell = s.spell, id = id } end
        end
    end
    return out
end

-- One line's quests now ({ ids }, title), or nil for a single step.
function F.IdsOf(line)
    if line.dungeon then
        -- (A dungeon run: every quest it needs. Not worked out yet: nothing, and the line waits.)
        local D = ns.dungeons
        local run = D and D.Run and D:Run(line.dungeon)
        if not run then return nil, line.title end
        local ids = {}
        for id in pairs(D.RunIds(run)) do ids[#ids + 1] = id end
        table.sort(ids)
        return ids, line.title
    end
    if not line.quest then return nil, line.title end
    local get, isDone = source()
    if not get then return { line.quest }, line.title end
    -- (26.53.125) A quest alone, with what must be done before it: "Only this quest" (OnlyQuest.lua), "Add to my custom route"
    -- in Flow Quest Log's menu. Titled by itself, not by the end of its chain ("Special Deliveries").
    if line.alone then
        local alone = F.Before(line.quest, get, isDone)
        alone[#alone + 1] = line.quest
        return alone, line.title or (get(line.quest) or {}).name
    end
    local ids, title = F.Line(line.quest, get, isDone, teaching())
    return F.Cut(ids, line.stop), title
end

-- (Of picked lines: the order that's saved. What you put first leaves it as it was, Picks.lua.)
function F.Custom()
    local m = ns.db and ns.db.nav and ns.db.nav.sorter
    return m == "custom" or m == "selected"
end
-- (26.52.3: in professions mode, ProfFocus.lua, it waits: its lines are kept and back when you stop.)
-- (26.52.51: and while a route mode is on, RouteMode.lua: Flow Planner.)
-- (26.53.214: one that's "only" something, with your own waiting behind it, is a custom route like any: OnlyQuest.lua.)
function F.Active()
    if #lines() == 0 or not F.Custom() or ns.profFocus and ns.profFocus.On() then return false end
    local mode = ns.routeMode.On()
    return mode == nil or mode.custom == true
end
-- Have you changed the route by hand, and how (26.52.101)? The one place that answers it:
--   "lines"  only the lines you picked are on it (this file; F.Active): your usual kinds of quests, zones and
--            dungeon runs are cut
--   "first"  you put something at the top, and the rest is there after it (Picks.lua): kinds, zones and errands as ever
--   nil      it's exactly what the order gives (Shortest), or the mode that leads (Auto,
--            professions mode)
-- In a mode the lines wait, and what you put first goes before the mode's own steps.
function F.State()
    if F.Active() then return "lines" end
    return ns.picks.Any() and "first" or nil
end
-- (0.35.950) Every step as it was before your custom route's cut, while the custom route is in force
-- (not waiting), and the route's words ("Gnomeregan + Cure Poison"); nil otherwise. Flow Quest Log and
-- the tidy list (Quests/Tidy.lua) say from it where a quest the custom route leaves out stands: with
-- one dungeon run as the whole route, 27 quests read "not on your route now (outside your zones?)".
-- (26.52.3: professions mode, ProfFocus.lua, sets quests aside the same way. F.AsideBy: which one it was, in
-- words, and what brings them back.)
F.PROFS = "professions mode"
function F.AsideBy(words)
    if words == F.PROFS then return F.PROFS, "stop it" end
    local who, how = ns.routeMode.Ask("asideBy", words)
    if who then return who, how end
    return "your custom route (" .. tostring(words) .. ")", "clear it"
end
function F.SetAside()
    local PF = ns.profFocus
    if PF and PF.On() and type(PF.all) == "table" then return PF.all, F.PROFS end
    if ns.routeMode.On() then return ns.routeMode.Ask("aside") end
    if not (F.Active() and not F.idle and type(F.all) == "table") then return nil end
    local titles = {}
    for _, l in ipairs(lines()) do titles[#titles + 1] = tostring(l.title or "a step") end
    return F.all, table.concat(titles, " + ")
end
-- Are the custom route's own ticks in force? (kindsPaused: the self-tests of the usual ticks.) (26.52.51: a route
-- mode's too: which quests are on the route isn't up to the usual ticks there either. 26.52.85: but in Auto it is.)
function F.KindsOn()
    if F.kindsPaused or not (ns.db and ns.db.nav) then return false end
    return F.Active() or (ns.routeMode.On() ~= nil and not ns.routeMode.Ask("yourTicks"))
end

-- (26.53.108) A step on its own is called what it says now: a pick kept "take out 12 item 3685" from before the game had
-- the name. nil: it isn't among the steps.
function F.SaysNow(key)
    for _, g in ipairs(ns.nav:Goals() or {}) do if g.key == key then return ns.craftFirst.Text(g) end end
end
-- What the route keeps: the quests and the steps of every line; each line's titles.
function F.Sets()
    local quests, keys, titles = {}, {}, {}
    for _, line in ipairs(lines()) do
        local ids, title = F.IdsOf(line)
        line.title = title or (not ids and line.key and F.SaysNow(line.key)) or line.title
        titles[#titles + 1] = line.title or "a step"
        if ids then for _, id in ipairs(ids) do quests[id] = true end
        elseif line.key then keys[line.key] = true end
    end
    return quests, keys, titles
end

-- The steps picked on their own (a line that's one step, not a quest line): { [key] = true }.
-- (0.35.822: those stay on the main route whatever way profession steps show, Nav.lua N.PickedKeep.)
function F.LineKeys()
    local out = {}
    for _, line in ipairs(lines()) do
        if type(line.key) == "string" and not line.quest and not line.dungeon then out[line.key] = true end
    end
    return out
end

-- The second net: your lines have steps with places, but the route still
-- came out empty (a step held for money, a step on another continent). After
-- a few looks with no plan, the lines wait and the usual route shows.
-- Pure: looks so far with no plan -> the count now, and whether to give up.
function F.EmptyLooks(count, active, idle, planSteps, limit)
    if not active or idle or (planSteps or 0) > 0 then return 0, false end
    count = (count or 0) + 1
    return count, count >= (limit or 3)
end
function F.Watch()
    if ns.onlyQuest.On() then return end   -- (with nothing to do it says so itself: your usual route comes back only at your press)
    local plan = ns.nav and ns.nav.plan
    local stuck
    F.empty, stuck = F.EmptyLooks(F.empty, F.Active(), F.idle, plan and #plan or 0)
    if stuck then
        F.stuck, F.empty = true, 0
        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("custom route: nothing to plan") end
    end
end

-- What happened to your lines, and when (0.35.378): the last few are kept
-- across reloads and shown by /flow focus and the diagnostics, so "my custom
-- route was gone" can be answered from what happened, not guessed.
F.NOTES = 8
-- Pure: the list with one more note, the oldest dropped past `max`.
function F.Noted(list, note, max)
    list = type(list) == "table" and list or {}
    list[#list + 1] = note
    while #list > (max or F.NOTES) do table.remove(list, 1) end
    return list
end
function F.Note(what)
    if not (ns.db and ns.db.nav) then return end
    local n = #lines()
    ns.db.nav.focusLog = F.Noted(ns.db.nav.focusLog, string.format("%s %s (%d line(s) now)", date("%m-%d %H:%M:%S"), tostring(what), n))
    ns:Log("nav", "custom route: " .. tostring(what) .. string.format(" (%d line(s) now)", n))
end

local function changed(why)
    local OQ = ns.onlyQuest
    OQ.gen = OQ.gen + 1   -- (its quests and steps are read again)
    F.Note(why)
    -- (Its last one taken out by hand, with your own route waiting behind it: that one is back.)
    if not lines()[1] and OQ.On() then OQ.Stop("back") return end
    F.stuck, F.empty = nil, 0
    if ns.theme and ns.theme.UpdateRoute then ns.theme:UpdateRoute() end
    if ns.nav then
        ns.nav.planDirty = true
        if ns.nav.RequestCollect then ns.nav.RequestCollect(why) end
    end
    F.UpdateBar()
end

-- A step picked: it joins your custom route, or its quest does (alone: F.AddQuest). -> its name, or nil when it was there already
-- (26.52.101) During a click that leaves your route under it (Nav.lua N.CustomAdd sets N.addFirst) this, F.AddLine and
-- F.AddDungeon put it at the top instead (Picks.lua).
function F.AddKey(key, text)
    if type(key) ~= "string" then return nil end
    if ns.nav.addFirst then return ns.picks.Lead({ key = key, title = text or key }) end
    local qid = F.QuestOf(key)
    if qid then return F.AddQuest(qid) end
    if select(2, F.Sets())[key] then return nil end
    local line = { key = key, title = text or key }
    table.insert(lines(), line)
    ns.picks.Tell(line)
    ns.db.nav.sorter = "custom"
    changed("added " .. tostring(line.title) .. " from " .. key)
    return line.title
end

-------------------------------------------------------------------------------
-- What an entry puts on your custom route
--
-- (26.53.214) A quest's step or a quest: that quest, with what must be done before it ("Only this quest", "Add to my
-- custom route"); its whole quest line has an entry of its own. Anything else: that one step.
-- "If the user clicks on the dot, that should go into the custom route ... If they just click that thing, that's where
-- they go. It's focused. There's nothing else on the map." (0.35.786: the (o) on the Flow Router's top row, "Only this quest" too.)
-------------------------------------------------------------------------------
-- Pure: looks in a row the step was missing -> the count now, and whether it's done.
F.GONE_LOOKS = 2
function F.Gone(missing, present)
    if present then return 0, false end
    missing = (missing or 0) + 1
    return missing, missing >= F.GONE_LOOKS
end

-- A quest alone (26.53.125): to the top of your route, or beside the lines of a custom route.
-- -> its title, or nil when it was in already
function F.AddQuest(id, title)
    local entry = { quest = id, alone = true, title = title or F.NameOf(id) }
    if ns.nav.addFirst then return ns.picks.Lead(entry) end
    if F.Sets()[id] then return nil end
    table.insert(lines(), entry)
    ns.picks.Tell(entry)
    ns.db.nav.sorter = "custom"
    changed("added the quest " .. tostring(entry.title))
    return entry.title
end
-- What a step stands for: its quest alone, or the step.
function F.AddStep(goal)
    local id = ns.takeStep.About(goal)
    if id then return F.AddQuest(id) end
    return F.AddKey(goal.key, goal.text or goal.title)
end

-- "Add its quest line" (0.35.786: "right click and say add quest line ... it'll
-- add the entire quest line, whatever remains, to the custom route"): the
-- step's quest line joins your custom route without becoming your next step.
-- A quest of it that was there alone is taken up into its line.
-- -> the line's name, or nil when it was in already (or isn't a quest's step)
function F.AddLine(key, text)
    local qid = F.QuestOf(key)
    if not qid then return F.AddKey(key, text) end
    local entry = { quest = qid }
    entry.title = select(2, F.IdsOf(entry)) or text or key
    if ns.nav.addFirst then return ns.picks.Lead(entry) end
    if F.LineIn(key) then return nil end
    local mine = lines()
    for i = #mine, 1, -1 do
        if mine[i].quest == qid or mine[i].key and F.QuestOf(mine[i].key) == qid then table.remove(mine, i) end
    end
    table.insert(mine, entry)
    ns.picks.Tell(entry)
    ns.db.nav.sorter = "custom"
    changed("added " .. tostring(entry.title) .. " from " .. key)
    return entry.title
end
-- Is a step's quest in one of your custom route's quest lines, or dungeons, already? (On its own doesn't count: its line can still be added.)
function F.LineIn(key)
    local qid = F.QuestOf(key)
    for _, line in ipairs(qid and F.Active() and lines() or {}) do
        for _, id in ipairs(not line.alone and F.IdsOf(line) or {}) do if id == qid then return true end end
    end
    return false
end
-- Is there more to a quest's line than the quest? (A quest on its own needs no second entry for its line.)
function F.HasLine(id)
    local ids = F.IdsOf({ quest = id })
    return ids ~= nil and #ids > 1
end
-- The menu entry for its quest line, under the step's own (StepMenu.lua), or nil: not a quest's, no line, or on your custom route already.
function F.AddLineItem(goal)
    local id = goal and ns.takeStep.About(goal)
    local key = id and (F.QuestOf(goal.key) and goal.key or "pickup:" .. id)
    if not id or F.LineIn(key) or not F.HasLine(id) then return nil end
    return ns.nav.CustomAddItem({ kind = "line", beside = true, why = goal.text or goal.title or goal.key, says = "Every quest left in its quest line.",
        add = function(only)
            local title = F.AddLine(key, goal.text or goal.title)
            if title and not only then ns:Print(ns.nav.AddedWords(title)) end
            return title
        end })
end

-- The line a step is in (its index), or nil.
function F.LineOf(key)
    local qid = F.QuestOf(key)
    for i, line in ipairs(lines()) do
        if line.key and line.key == key or line.dungeon and key == "dungeon:" .. tostring(line.dungeon) then return i end
        if qid and (line.quest or line.dungeon) then
            for _, id in ipairs(F.IdsOf(line) or {}) do if id == qid then return i end end
        end
    end
end
-- Line i out. (A dungeon that was ticked only for it is unticked again: OnlyQuest.lua.)
function F.DropLine(i)
    local line = table.remove(lines(), i)
    if line and line.dungeon then ns.onlyQuest.RunsBack({ line }) end
    return line
end
-- "Remove this quest and what follows it": the line ends before that quest
-- (a single step, a quest alone, or the line's first quest: the line goes).
function F.RemoveFrom(key)
    local i = F.LineOf(key)
    if not i then return false end
    local line = lines()[i]
    local qid = F.QuestOf(key)
    local ids = F.IdsOf(line)
    if not (line.quest and qid and ids) or line.alone or ids[1] == qid then
        F.DropLine(i)
    else
        line.stop = qid
    end
    changed("a step removed: " .. tostring(key))
    return true
end
function F.RemoveLine(key)
    local i = F.LineOf(key)
    if not i then return false end
    F.DropLine(i)
    changed("a line removed: " .. tostring(key))
    return true
end
function F.Clear(why)
    if ns.onlyQuest.On() then return ns.onlyQuest.Stop("back") end
    F.idle, F.stuck, F.empty = nil, nil, 0
    if #lines() == 0 then return false end
    -- (26.52.101: none of its steps is held first afterwards.)
    local quests, keys = F.Sets()
    for _, g in ipairs(ns.nav:Goals() or {}) do
        local id = F.QuestOf(g.key)
        if id and quests[id] then keys[g.key] = true end
    end
    wipe(lines())
    ns.picks.LetGo(keys)
    F.Note("cleared: " .. tostring(why or "asked to"))
    F.UpdateBar()
    return true
end


-------------------------------------------------------------------------------
-- A dungeon run as a line of your custom route (0.35.383)
--
-- "Here you have an opportunity to extend it by adding the dungeon into the
-- custom route ... anywhere we can get to these objectives, whether they're
-- for dungeons or other quests, add them into our custom queue." A line can
-- be a dungeon run ({ dungeon = the run's key }): it stands for every quest
-- the run needs (Dungeons.lua D.RunIds) and the run's own steps (its
-- pickups and the entrance). Adding one turns the run on, since the entrance
-- and the quests to pick up are only on the route for the run that's on.
-------------------------------------------------------------------------------
-- Dungeons wait while you're on a custom route (0.35.384: "when we're in
-- custom route mode, the user's normally on a mission ... dungeons can wait").
-- A run's steps (its pickups, its entrance) are on a custom route only when
-- the run is one of its lines, and the key above the Flow Tracker doesn't
-- suggest one (Dungeons.lua).
-- Pure: is this a dungeon run's step that waits? hasLine: a run is among your lines.
function F.DungeonWaits(goal, hasLine)
    return type(goal) == "table" and goal.provider == "dungeon" and not hasLine
end
function F.AnyDungeon()
    for _, line in ipairs(lines()) do if line.dungeon then return true end end
    return false
end
-- Are your lines dungeon runs and nothing else? (F.WithDungeonDef)
function F.DungeonsOnly()
    local mine = lines()
    if #mine == 0 then return false end
    for _, line in ipairs(mine) do if not line.dungeon then return false end end
    return true
end
-- Pure: does the dungeon key show now? suggest: the setting; custom: you're on
-- a custom route; inCustom: the run it would show is one of its lines.
function F.KeyShows(suggest, custom, inCustom)
    if not suggest then return false end
    return not custom or inCustom == true
end
function F.HasDungeon(key)
    for _, line in ipairs(lines()) do if line.dungeon and line.dungeon == key then return true end end
    return key ~= nil and ns.picks.Has({ dungeon = key }) ~= nil   -- (26.52.101: or put first, on the route you're on)
end
-- Is the custom route just this dungeon run?
function F.OnlyDungeon(key)
    local mine = lines()
    return key ~= nil and #mine == 1 and mine[1].dungeon == key
end
-- -> the run's name, or nil when it was there already
-- Pure but for D: does a dungeon line with nQuests quests stay though none is left? Only an empty
-- run's (no quest for you: it's there for its entrance), while that run is on your route. (26.53.9: and one whose quests
-- were all done when you set it, D.GoIn. It was "done" at the first look, and your usual order came back.)
function F.EmptyRunStays(line, nQuests, D)
    if not (type(line) == "table" and line.dungeon and nQuests == 0 and D) then return false end
    local run = D.Run and D:Run(line.dungeon)
    if not run or not (run.empty or (D.GoingIn and D.GoingIn(line.dungeon))) then return false end
    return D.IsPrepared ~= nil and D:IsPrepared(line.dungeon) == true
end
function F.AddDungeon(run)
    if not (type(run) == "table" and run.key) then return nil end
    if ns.nav.addFirst then return ns.picks.Lead({ dungeon = run.key, title = run.name or "a dungeon run" }) end
    if F.HasDungeon(run.key) then return nil end
    local D, line = ns.dungeons, { dungeon = run.key, title = run.name or "a dungeon run" }
    table.insert(lines(), line)
    ns.picks.Tell(line)
    ns.db.nav.sorter = "custom"
    -- (0.35.476: beside any other run on your route, not in its place.)
    if D and D.Prepare and not (D.IsPrepared and D:IsPrepared(run.key)) then
        line.ran = ns.onlyQuest.State() ~= nil or nil   -- (your own route waits: unticked again when it's back)
        pcall(D.Prepare, D, run.key)
    end
    if D and D.Asked then D:Asked(run.key) end   -- (one that's ticked already, with nothing left to do: its entrance)
    changed("added the dungeon run " .. tostring(run.name))
    return run.name or "a dungeon run"
end
function F.RemoveDungeon(key)
    local mine = lines()
    for i = #mine, 1, -1 do
        if mine[i].dungeon and mine[i].dungeon == key then
            F.DropLine(i)
            changed("the dungeon run removed: " .. tostring(key))
            return true
        end
    end
    local i = ns.picks.Has({ dungeon = key })
    return i ~= nil and ns.picks.Remove(i) or false
end

-- Pure: the custom route's steps `out`, with the step `key` from all of them (`list`) when it isn't
-- among them: the step put first (26.51.8). The same list when there's none or it's there already.
function F.WithPick(out, list, key)
    if type(key) ~= "string" then return out end
    for _, g in ipairs(out or {}) do if g.key == key then return out end end
    for _, g in ipairs(list or {}) do
        if g.key == key then out[#out + 1] = g; return out end
    end
    return out
end

-- One entry that takes a step off your custom route, whichever kind it is, or nil: it isn't on it. (26.53.91: what the
-- professions' drawer and the step card say in place of "Add to my custom route", Nav.lua N.CustomLink.)
F.OFF = "Take it off my custom route"
F.OFF_LINE = "Take its quest line off my custom route"
function F.OffItem(goal)
    if not (goal and goal.key) then return nil end
    local at = F.State() == "first" and ns.picks.At(goal.key) or nil
    if at then
        local e = ns.picks.List()[at]
        return { text = (e.key or e.alone) and F.OFF or F.OFF_LINE, tip = e.free and "You added it to your route. Click: out again." or "It's on your custom route. Click: back to its place on your route.",
            func = function() ns.picks.Remove(at) end }
    end
    local i = F.Active() and F.LineOf(goal.key)
    if not i then return nil end
    local line = lines()[i]
    if line.dungeon then return nil end   -- (a dungeon run goes as a run: its own menu)
    return { text = line.quest and not line.alone and F.OFF_LINE or F.OFF, tip = "It's on your custom route. Click: off it.",
        func = function()
            local only = ns.onlyQuest.On()
            F.RemoveLine(goal.key)
            if only and not ns.onlyQuest.On() then return end   -- (the last of it: your own route is back, with what you had put first)
            local first = ns.picks.At(goal.key)   -- (picked, it's put first too: that goes with it)
            if first then ns.picks.Remove(first) end
        end }
end

-- What else a step of your custom route has in its menu (right-click it), after the entry that takes it off (F.OffItem).
function F.MenuItems(goal)
    local i = goal and F.Active() and F.LineOf(goal.key)
    if not i then return {} end
    local line = lines()[i]
    if line.dungeon then
        return { { text = string.format("Take %s off my custom route", tostring(line.title or "the dungeon")), func = function() F.RemoveDungeon(line.dungeon) end } }
    end
    if line.quest and not line.alone then
        return { { text = "Remove this quest and what follows it (custom route)", func = function() F.RemoveFrom(goal.key) end } }
    end
    return {}
end

-- The route's steps, cut down to your lines (Nav.lua calls this as it
-- gathers them). Lines whose quests are all done leave; with none left the
-- route goes back to what it was planned by before.
-- No line left: your usual order again, unless something you put first is still to do (Picks.lua says when that's done).
local function finished()
    if #lines() > 0 or not F.Custom() or ns.routeMode.On() then return end
    if ns.picks.Any() then
        ns.db.nav.sorter = ns.xpValue:Base()
        ns.theme:UpdateRoute()
        ns.nav.RequestCollect("the last line of your custom route is done")
    else
        ns.xpValue:SetMode(ns.xpValue:Base())
        ns:Print("Back to " .. ns.nav.OrderName() .. ".")
    end
    F.UpdateBar()
end
-- The next quest of each line, where the route wasn't offering it. quests: { [id] = true }, the lines' quests.
-- (A dungeon run's pickups are its own steps, Dungeons.lua.)
function F.AddNext(out, mine, quests)
    local get, isDone = source()
    local Q = ns.quests
    if not (get and Q and Q.ChainNow and Q.AddClassQuests and Q.SpawnPoints) then return end
    local inLog = Q.LogIds and Q:LogIds() or {}
    local has = {}
    for _, g in ipairs(out) do has[g.key] = true end
    for _, g in ipairs(out) do if g.takesQuest then has["pickup:" .. g.takesQuest] = true end end   -- (TakeStep.lua)
    for _, line in ipairs(mine) do
        local ids = not line.dungeon and F.IdsOf(line) or nil
        for _, id in ipairs(ids or {}) do
            if not isDone(id) and not inLog[id] then
                local okC, state, q = pcall(Q.ChainNow, Q, id)
                if okC and state == "accept" and q and q.id and quests[q.id] and not has["pickup:" .. q.id] then
                    pcall(Q.AddClassQuests, out, { { state = "accept", quest = q, spell = line.title or "your custom route" } }, Q.SpawnPoints)
                    has["pickup:" .. q.id] = true
                end
                break   -- (only the first quest of the line that's still to pick up)
            end
        end
    end
end
-- What else your lines need on the route, added to `out`: a dungeon run's own steps, its pickups and entrance (only the
-- runs that are lines give steps here, Dungeons.lua D.OnRouteNow), and the zeppelin or boat to it, or to a step picked on its own.
-- 0.35.900: these are the line's own steps, so they count before "can any of it be done?". Setting Razorfen
-- Kraul as the custom route gave a custom route whose quests were all inside the dungeon and
-- whose hand-ins waited for them: with the entrance not counted, nothing of it could be done, the
-- custom route waited and the usual route showed, every step of it. "It did not clear the route."
-- The boats and zeppelins to the dungeon runs' own steps among `kept` that aren't in it. (DungeonFirst.lua)
function F.WaysOver(kept, list) return F.CrossingsFor(kept, list, awayNow(), nil) end
function F.AddWays(out, list, mine, quiet)
    if F.AnyDungeon() then
        local has = {}
        for _, g in ipairs(out) do has[g.key] = true end
        for _, g in ipairs(list) do
            if g.provider == "dungeon" and not has[g.key] then out[#out + 1] = g; has[g.key] = true end
        end
        F.NoteDungeons(mine, out, quiet)
    end
    for _, g in ipairs(F.CrossingsFor(out, list, awayNow(), F.LineKeys())) do out[#out + 1] = g end
end
-- The errands ticked for a custom route, added to `out`. -> { [key] = true }, those added
function F.AddErrands(out, list)
    local has, added, dungeonsOnly = {}, {}, F.DungeonsOnly()
    for _, g in ipairs(out) do has[g.key] = true end
    F.errands = 0
    for _, g in ipairs(list) do
        if not has[g.key] and F.Errand(g, F.Replaces) and F.WithDungeonDef(ns:Get("routeKind", g.routeKind), dungeonsOnly)
            and F.FlightFits(g, g.routeKind == "flightpaths" and yardsTo(g) or nil) then
            out[#out + 1] = g; added[g.key] = true; F.errands = F.errands + 1
        end
    end
    return added
end
function F.Filter(list, quiet)   -- (quiet: no chat line, for the self-tests)
    local mine = lines()
    if #mine == 0 then
        if F.Custom() and not quiet then C_Timer.After(0, finished) end   -- (its last line was taken out by hand)
        return list
    end
    if not F.Custom() then          -- you chose Auto or Shortest: the lines go
        wipe(mine)
        F.Note("cleared: the order is no longer Custom")
        F.UpdateBar()
        return list
    end
    local get, isDone = source()
    local inLog = ns.quests and ns.quests.LogIds and ns.quests:LogIds() or {}
    for i = #mine, 1, -1 do
        local ids = F.IdsOf(mine[i])
        -- (0.35.929) A dungeon run with no quest for you is its entrance alone: it stays while the run is
        -- on your route (until you've been in and out, Dungeons.lua finishRun), not "done" at once.
        if ids and get and not F.EmptyRunStays(mine[i], #ids, ns.dungeons) then
            local left = false
            for _, id in ipairs(ids) do if inLog[id] or not isDone(id) then left = true end end
            if not left then
                ns:Print("Custom route: " .. tostring(mine[i].title or "a quest line") .. " is done.")
                local doneTitle = tostring(mine[i].title or "a quest line")
                table.remove(mine, i)
                F.Note("a line left, its quests are done: " .. doneTitle)
            end
        end
    end
    -- (26.52.101) A line that's one step and no quest (a trainer set as your custom route) is done once it was there
    -- and is gone: it stood there for good, and the route with it.
    local here = {}
    for _, g in ipairs(list) do here[g.key] = true; if g.inGroup then here[g.inGroup] = true end end
    for i = #mine, 1, -1 do
        local l = mine[i]
        if l.key then
            local gone
            l.seen = l.seen or here[l.key]
            l.missing, gone = F.Gone(l.missing, here[l.key] == true)
            if gone and l.seen and GetTime() - (ns.nav.loadedAt or 0) > ns.picks.LOAD_WAIT then
                if not quiet then ns:Print("Custom route: " .. tostring(l.title or "your step") .. " is done.") end
                table.remove(mine, i)
                F.Note("a step is done: " .. tostring(l.title or l.key))
            end
        end
    end
    if #mine == 0 then
        -- (After this gathering: changing the order gathers again.)
        C_Timer.After(0, finished)
        return list
    end
    local quests, keys = F.Sets()
    F.all = list   -- (every step, before the cut: Flow Improvements still links to them)
    local first = ns.nav and ns.nav.selection and ns.nav.selection.first
    -- (26.53.91) A step picked on its own brings what it waits for: the bank and the spices before the cooking (Picks.lua).
    local picked = first and { [first] = true } or {}
    for key in pairs(keys) do picked[key] = true end
    local out = F.FilterBy(list, quests, ns.picks.WithDeps(picked, list))
    -- (26.51.8) A step you put first is on the route until it's done, in your lines or not.
    out = F.WithPick(out, list, first)
    -- The next quest of a line, where the route wasn't offering it.
    F.AddNext(out, mine, quests)
    F.AddWays(out, list, mine, quiet)
    local linesOnly = out
    -- Nothing of your lines can be done from here (0.35.367: "I feel like I
    -- lost my arrow ... I clicked on First Aid 141 of 150 in Flow
    -- Improvements"): a custom route of one step that has no place left the
    -- route empty and the arrow gone. Then the usual route stays, and the bar
    -- says the lines are waiting.
    -- (A step you can't pay for yet is held off the route right after this,
    -- Nav.lua: it can't be done now either.)
    local idle = F.stuck or not F.AnyHere(F.Payable(linesOnly, GetMoney and GetMoney() or nil))
    -- (0.35.482: and why, when Flow can tell: "needs 1g (you have 37s)".)
    local none
    for _, l in ipairs(idle and #linesOnly == 0 and mine or {}) do none = none or (l.dungeon and F.DungeonWhy(l)) or nil end
    local why = idle and F.IdleWhy(linesOnly, GetMoney and GetMoney() or nil, ns.nav and function(c) return ns.nav:Coin(c) end or tostring, awayWords(), none) or nil
    local changedWhy = why ~= F.idleWhy
    F.idleWhy = why
    if idle ~= F.idle then
        F.idle = idle
        if idle and not quiet then ns:Print(F.IdleText(F.idleWhy)) end
        -- (0.35.803) Logged too: a Custom route made from a held quest (Encrusted Tail Fins, elite) gave a
        -- route of one Herbalism step for 9 s, and the record couldn't say whether it was waiting.
        ns:Log("nav", "custom route: " .. F.IdleLog(idle, F.idleWhy, #linesOnly))
        F.UpdateBar()
    elseif changedWhy then F.UpdateBar() end
    if idle then
        -- Your usual route: the quest kinds by your usual ticks again. (Still no
        -- dungeon run's steps unless you added the run: F.DungeonWaits.)
        local usual = {}
        for _, g in ipairs(list) do
            if not (g.routeKind and F.Replaces(g.routeKind) and ns.nav and not ns.nav:Includes(g.routeKind))
                and not F.DungeonWaits(g, F.AnyDungeon()) then usual[#usual + 1] = g end
        end
        return usual
    end
    -- The errands ticked for custom routes ride along (a trainer, a flight path to learn, the bank...).
    F.AddErrands(out, list)
    F.kept, F.of = #out, #list
    return out
end

-------------------------------------------------------------------------------
-- The bar under the Flow Tracker: what you're on, and one click to leave it
-------------------------------------------------------------------------------
F.BACK = "x back"   -- (one press on the bar, whichever kind of custom route it is)
function F.UpdateBar()
    ns.orderRow.Paint()   -- (the three in the Flow Router say the same as this bar, in the same frame)
    local tracker = _G.FlowTracker
    if not tracker then return end
    local bar = F.bar
    if not bar then
        bar = CreateFrame("Button", "FlowCustomRouteBar", tracker)
        bar:SetHeight(16)   -- (placed by ns.routeTracker.Hang below: first under the tracker, other bars under it)
        bar.bg = bar:CreateTexture(nil, "BACKGROUND")
        bar.bg:SetAllPoints()
        local c = ns.theme.BAR
        bar.bg:SetColorTexture(c[1], c[2], c[3], c[4])
        bar.hl = bar:CreateTexture(nil, "HIGHLIGHT")
        bar.hl:SetAllPoints(); bar.hl:SetColorTexture(1, 1, 1, 0.1)
        bar.x = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        bar.x:SetPoint("RIGHT", -5, 0)
        bar.x:SetText("|cffff8080" .. F.BACK .. "|r")
        bar.text = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        bar.text:SetPoint("LEFT", 6, 0); bar.text:SetPoint("RIGHT", bar.x, "LEFT", -6, 0)
        bar.text:SetJustifyH("LEFT"); bar.text:SetWordWrap(false)
        bar.text:SetTextColor(1, 0.6, 0.2)
        bar:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        bar:SetScript("OnClick", function(_, button) if button == "RightButton" then ns.menu:Open(F.RouteItems()) else F.ClearClick() end end)
        bar:SetScript("OnEnter", function(self)
            ns.Tip(self, "ANCHOR_BOTTOMLEFT")
            GameTooltip:AddLine("Custom route", 1, 0.6, 0.2)
            if F.State() == "first" then
                local first, added, off = ns.picks.Titles()
                for i, tl in ipairs(first) do GameTooltip:AddLine(i .. ". " .. tl, 1, 1, 1, true) end
                for _, tl in ipairs(added) do GameTooltip:AddLine("Added: " .. tl, 1, 1, 1, true) end
                for _, tl in ipairs(off) do GameTooltip:AddLine("Taken off: " .. tl, 1, 1, 1, true) end
                GameTooltip:AddLine((first[1] and "What you put first, then everything else on your route, planned from there" or "Your route with what you changed")
                    .. ". Once nothing of yours is left in it you're back on " .. ns.nav.OrderName() .. ".", 0.8, 0.8, 0.8, true)
                GameTooltip:AddLine("Click: back to " .. ns.nav.OrderName() .. " now. Right-click: more.", 1, 0.82, 0, true)
                GameTooltip:Show()
                return
            end
            local _, _, titles = F.Sets()
            for _, tl in ipairs(titles) do GameTooltip:AddLine("- " .. tostring(tl), 1, 1, 1, true) end
            local waits = F.WaitText()
            if waits then GameTooltip:AddLine(waits, 1, 0.6, 0.2, true) end
            local now = ns.onlyQuest.Now()
            if now then GameTooltip:AddLine(now, 0.8, 0.8, 0.8, true)
            else GameTooltip:AddLine("Your route is these and the errands ticked under Route includes in the Flow menu (trainers, repair, the bank, flight paths...). Add to my custom route, in any quest's or step's menu, adds another.", 0.8, 0.8, 0.8, true) end
            GameTooltip:AddLine("Click: your usual route is back" .. (ns.onlyQuest.On() and " as it was" or "") .. ". Right-click: more.", 1, 0.82, 0, true)
            GameTooltip:Show()
        end)
        bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
        F.bar = bar
        if ns.routeTracker and ns.routeTracker.Hang then ns.routeTracker.Hang(bar, 10) end
    end
    local on = F.State()
    if on then
        bar.text:SetText(F.StateText() .. (on == "lines" and F.idle and ("  |cff999999(waiting: " .. (F.idleWhy or "nothing to do for it here") .. ")|r") or ""))
    end
    bar:SetShown(on ~= nil)
    if F.UpdateArrowLine then pcall(F.UpdateArrowLine) end   -- (and the line under the arrow, 0.35.546)
end

-- Your custom route in words, either kind: "Custom route: only A + B", "Custom route: A first, then the rest"
-- (in a mode: "... first, then your plan").
function F.StateText()
    if F.State() == "first" then
        local mode = ns.routeMode.On() ~= nil or (ns.profFocus and ns.profFocus.On())
        return ns.picks.StateWords(mode and ns.nav.OrderName() or nil)
    end
    return F.Text(select(3, F.Sets()))
end

-- The bar (or the menu's line) was clicked: the custom route goes.
function F.ClearClick()
    if ns.onlyQuest.On() then ns.onlyQuest.Stop("back") return end   -- (your own waits behind it: that's back)
    if F.State() == "first" then ns.picks.Undo("you clicked clear") return end   -- (in a mode your lines wait: they stay)
    F.Clear("you clicked clear (the bar, the menu or /flow focus clear)")
    if ns.nav and ns.nav.ClearSelection then ns.nav:ClearSelection() end
    if ns.xpValue and F.Custom() then ns.xpValue:SetMode(ns.xpValue:Base()) end
    F.UpdateBar()
end

-------------------------------------------------------------------------------
-- A line under the arrow while you're on a custom route (0.35.546)
--
-- "I'd expect to see that [the dungeon run's line and its choices] if I was
-- just focused on only that run or I had a custom route. So maybe we should
-- show something like that for a custom route cleanup." The same kind of line
-- as the dungeon route's: what your custom route is, and a click for its
-- choices: take out one of its lines, or clear it all.
-------------------------------------------------------------------------------
-- Pure: the line's words.
function F.ArrowText(titles, idle, words)
    return (words or F.Text(titles)) .. (idle and "  |cff999999(waiting)|r" or "") .. "  |cff888888(click: change)|r"
end
-- Takes out your custom route's line number i. -> true when there was one
function F.RemoveAt(i)
    local line = lines()[i]
    if not line then return false end
    local only = ns.onlyQuest.On()
    F.DropLine(i)
    changed("a line removed: " .. tostring(line.title or line.key or line.quest or line.dungeon))
    if not only and #lines() == 0 then F.ClearClick() end   -- (only: the last one out gave your own route back, above)
    return true
end
-- The menu. mine: your lines ({ title }); dungeon(line): the dungeon route's entry for a run's line (or nil).
function F.ArrowItems(mine, dungeon)
    local one = ns.onlyQuest.One()
    local items = { { title = true, text = one and F.Text({ one.title or "a step" }) or "Custom route" } }
    for i, line in ipairs(one and {} or mine) do
        items[#items + 1] = { text = "Take out: " .. tostring(line.title or "a step"), func = function() F.RemoveAt(i) end }
        local d = line.dungeon and dungeon and dungeon(line)
        if d then items[#items + 1] = d end
    end
    if one and one.quest then items[#items + 1] = { text = "Its quest line (Flow Quest Line)", func = function() ns.questLine:Show(one.quest) end } end
    items[#items + 1] = { sep = true }
    items[#items + 1] = { text = ns.onlyQuest.On() and ns.onlyQuest.BACK or "Clear your custom route (back to your usual route)", func = function() F.ClearClick() end }
    return items
end
-- The same menu for what you put first.
function F.FirstItems()
    local items = { { title = true, text = "Custom route" } }
    local first, added, off = ns.picks.Titles()
    local n = { first = 0, added = 0, off = 0 }
    for _, e in ipairs(ns.picks.List()) do
        if e.skip then
            n.off = n.off + 1
            items[#items + 1] = { text = "Bring back: " .. off[n.off], func = function() ns.nav:Unhide(e.skip) end }
        elseif e.free then
            n.added = n.added + 1
            items[#items + 1] = { text = "Take out: " .. added[n.added], func = function() ns.picks.Remove(ns.picks.Has(e)) end }
        else
            n.first = n.first + 1
            items[#items + 1] = { text = "Take off the top: " .. first[n.first], func = function() ns.picks.Remove(ns.picks.Has(e)) end }
        end
    end
    items[#items + 1] = { sep = true }
    items[#items + 1] = { text = "Clear your custom route (back to " .. ns.nav.OrderName() .. ")", func = function() F.ClearClick() end }
    return items
end
local function dungeonEntry(line)
    local D = ns.dungeons
    if ns.onlyQuest.On() or not (D and D.RunOnly and D.Prepared and D:Prepared() == line.dungeon) then return nil end
    local on = D:RunOnly()
    return { text = on and "  Leave the dungeon route (the rest of your custom route too)" or "  Only this dungeon run's steps",
        func = function() D:SetRunOnly(not on and line.dungeon or false); if D.RefreshToggle then D:RefreshToggle() end end }
end
-- The menu of the custom route you're on, either kind: under the arrow, and the right button of the bar.
function F.RouteItems() return F.State() == "first" and F.FirstItems() or F.ArrowItems(lines(), dungeonEntry) end
function F.UpdateArrowLine()
    local arrow = _G.FlowNavArrow
    if not arrow then return end
    local on = F.State()
    if not on then
        if F.toggle then F.toggle:Hide() end
        return
    end
    if not F.toggle then
        local t = CreateFrame("Button", nil, arrow)
        t:SetSize(260, 16)
        t.text = t:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t.text:SetAllPoints()
        t:SetScript("OnClick", function() ns.menu:Open(F.RouteItems()) end)
        F.toggle = t
    end
    -- (Where it sits: with the arrow's other lines, by length. Nav.lua N.LayoutLines.)
    if F.toggle:GetNumPoints() == 0 then F.toggle:SetPoint("TOP", arrow, "BOTTOM", 0, -66) end
    F.toggle.text:SetText(ns.theme:ModeText("custom", F.ArrowText(nil, on == "lines" and F.idle, F.StateText())))   -- (the custom route's colour, as in the Flow menu)
    F.toggle:Show()
end

-- N:Select adds the step's line; clearing your pick clears the lines.
ns:OnLoad(function(saved)
    saved.nav = saved.nav or {}
    saved.nav.focus = saved.nav.focus or {}
    saved.nav.focusKinds = saved.nav.focusKinds or {}   -- (Route includes on a custom route)
    if #saved.nav.focus == 0 and F.Custom() then saved.nav.sorter = ns.xpValue:Base() end   -- (Custom with no lines: your usual order)
    local N = ns.nav
    if N and N.Select and not F.hooked then
        F.hooked = true
        local select = N.Select
        function N:Select(key)
            local following = ns.party and ns.party.Following and ns.party:Following()
            local kept = select(self, key)
            if following or kept then return kept end   -- (kept: put first, or a mode took the pick)
            if key and (key:find("^cross:") or key:find("^tour:")) then
                -- (A crossing is picked for the line that needs it: Crossings.lua adds that line.)
                F.UpdateBar()
            elseif key then
                local text
                for _, g in ipairs(self:Goals() or {}) do if g.key == key then text = g.text or g.title end end
                local title = F.AddKey(key, text)
                if title and ns.profFocus and ns.profFocus.On() then
                    ns:Print("Custom route: " .. tostring(title) .. ". It waits until you stop professions mode (x stop, under the Flow Tracker).")
                end
            else
                F.Clear("your pick was cleared")
            end
        end
    end
    -- (0.35.796: timed in /flow perf; waits out fights.)
    ns.perf.Every(2, "custom route watch (every 2 s)", function() pcall(F.Watch); pcall(F.UpdateBar); pcall(F.UpdateArrowLine) end, { calm = true, outside = "last" })
end)
ns:PerCharacter("nav.focus")
ns:PerCharacter("nav.focusLog")

function F.DumpLines()
    local mine = lines()
    local out = { "changed by you: " .. (F.State() == "first" and F.StateText() or F.State() == "lines" and "only your lines" or "no, it's " .. ns.nav.OrderName()) }
    for i, e in ipairs(ns.picks.List()) do
        out[#out + 1] = string.format("  %s %d: %s (%s)%s", e.skip and "taken off" or e.free and "added" or "put first", i, tostring(e.title or "?"), ns.picks.Id(e), e.waits and not e.skip and ", waiting" or "")
    end
    out[#out + 1] = string.format("custom route lines: %d%s", #mine, F.Active() and "" or (#mine > 0 and " (not in force: the order isn't Custom, or a mode leads)" or ""))
    for i, line in ipairs(mine) do
        local ids = F.IdsOf(line)
        out[#out + 1] = string.format("  %d. %s: %s%s", i, tostring(line.title or "?"),
            ids and ("quests " .. table.concat(ids, ", ")) or (line.dungeon and ("the dungeon run " .. tostring(line.dungeon) .. " (not worked out yet)") or ("step " .. tostring(line.key))), line.stop and (" (ends before " .. line.stop .. ")") or "")
    end
    if F.of then out[#out + 1] = string.format("  the last gathering kept %d of %d step(s), %d of them errands", F.kept or 0, F.of, F.errands or 0) end
    -- (0.35.900) Whether it's in force now or waiting with your usual route showing: "it didn't clear the
    -- route" was a custom route that waited, and only the log said so.
    if #mine > 0 then
        out[#out + 1] = F.idle and ("  now: waiting, your usual route shows: " .. tostring(F.idleWhy or "nothing of it can be done here"))
            or "  now: in force (the route is its steps and the errands ticked for it)"
    end
    for key, text in pairs(F.gave) do out[#out + 1] = string.format("  the dungeon run %s gave %s", tostring(key), text) end
    local ticks = {}
    local dungeonsOnly = F.DungeonsOnly()
    for kind, def in ns:Each("routeKind") do
        if not F.Replaces(kind) then
            ticks[#ticks + 1] = kind .. (F.KindOn(kind) and " on" or " off")
                .. (F.WithDungeonDef(def, dungeonsOnly) and "" or " (kept off: dungeon runs alone)")
        end
    end
    table.sort(ticks)
    out[#out + 1] = "  errands on a custom route: " .. table.concat(ticks, ", ")
    out[#out + 1] = string.format("  the order: %s; your pick: %s", tostring(ns.db.nav.sorter), tostring(ns.db.nav.selectedKey))
    local notes = ns.db.nav.focusLog or {}
    out[#out + 1] = "  what happened to it last:" .. (#notes == 0 and " nothing noted yet" or "")
    for _, n in ipairs(notes) do out[#out + 1] = "    " .. n end
    return out
end
ns.commands.focus = function(arg)
    if (arg or ""):lower() == "clear" then F.ClearClick() ns:Print("custom route cleared") return end
    for i, l in ipairs(F.DumpLines()) do if i == 1 then ns:Print(l) else print(l) end end
    print("  /flow focus clear")
end
