-------------------------------------------------------------------------------
-- Flow - Nav/DungeonLeft.lua (26.52.120)
-- What a dungeon still has of yours, said while you can still do it.
--
-- "I still have 2 quests left in there ... I believe one of those books is just sitting in the library and I didn't get
-- it. ... Just make sure I don't leave here and miss them. And then we should also see if we can find a way to get Flow
-- to tell the user to get these done before you leave. Make it clear."
--
-- What it goes by: your quest log, one objective at a time. Each is done in this wing, in another wing of the dungeon
-- (named), or outside; and each is something to kill or loot off a kill, or something that lies there to pick up (what
-- gets missed). A finished quest, and one whose things Flow Banker keeps in the bank for its hand-in (the game counts
-- those as unfinished again), has nothing left.
--
-- When it speaks (each only with something of yours left in this wing):
--   * going in: once, in chat, what there is to do here, the things to pick up first (DL.EnterLines);
--   * the last boss of the wing is dead, every boss of it is, or every boss your quests ask for;
--   * your hearthstone, a teleport or a portal begins; a summons is offered;
--   * you leave the group, most of it has left, or the game says it'll put you out;
--   * you came out alive.
-- Then Flow Dungeon Reminder comes up (DungeonNotice.lua) and stays until it's done or you close it. Never over a fight:
-- it waits for the end. Closed is closed for that visit; the Flow Tracker's rows stay marked (DungeonTracker.lua), and
-- the route keeps the wing (Dungeons.lua).
--
-- A visit is one wing of one copy of a dungeon. Its own list of beaten bosses is kept here: the tracker's was the whole
-- dungeon's for hours, so a second Library run began with the first one's bosses beaten. Which copy it is comes from the
-- creatures' own numbers (the game writes the copy in each), or from the game saying the dungeon was reset. A death and
-- the walk back is the same visit. The last three are kept for the diagnostics (ns.db.dungeonLeft, this character's).
-------------------------------------------------------------------------------

local _, ns = ...
local DL = {}
ns.dungeonLeft = DL

DL.KEEP = 3               -- visits kept
DL.NOTES = 12             -- notes kept for each
DL.OUT_GAP = 30 * 60      -- back inside within this long: the same visit, and the time the message says "go back in"
DL.IN_GAP = 3 * 3600      -- logged out inside: the same visit for this long
DL.OUT_SECS = 5 * 60      -- how long the reminder stays up once you're out (the route keeps it)
DL.ENTER_MAX = 6          -- lines said going in
DL.ENTER_SECS = 90        -- "going in" is over after this

-- Ways out that have a cast: by number (classic's), so by name in any language; and every spell Flow knows that takes you
-- somewhere far (the travelSpell registry, TravelSpells.lua).
DL.WAYS_OUT = { 8690, 556, 18960, 3561, 3562, 3563, 3565, 3566, 3567, 10059, 11416, 11417, 11418, 11419, 11420 }

ns:OnLoad(function(saved) saved.dungeonLeft = saved.dungeonLeft or {} end)
ns:PerCharacter("dungeonLeft")

local plain = ns.dungeons.Plain

function DL.On() return not (ns.db and ns.db.tracker and ns.db.tracker.dungeonLeft == false) end

-------------------------------------------------------------------------------
-- Pure parts: what's left
-------------------------------------------------------------------------------

-- Pure: which of a quest's needs (Questie's, in its order) each objective of your log is. needs: { { i, type, what, from =
-- { { id, name, inside, wing, zone } } } }; objectives: the log's. By name, else by place. -> { [objective] = need }
function DL.Match(needs, objectives)
    local out, used = {}, {}
    for j, o in ipairs(objectives or {}) do
        for k, n in ipairs(needs or {}) do
            local hit = not used[k] and type(o.text) == "string" and type(n.what) == "string" and o.text:find(n.what, 1, true)
            for _, p in ipairs(not used[k] and not hit and n.from or {}) do
                if type(o.text) == "string" and type(p.name) == "string" and o.text:find(p.name, 1, true) then hit = true end
            end
            if hit then out[j] = n; used[k] = true break end
        end
    end
    for j in ipairs(objectives or {}) do
        for k, n in ipairs(needs or {}) do
            if not out[j] and not used[k] and n.i == j then out[j] = n; used[k] = true end
        end
    end
    return out
end

-- Pure: one need, read. questWings: the wings the quest has something in.
-- -> { pick = it lies there, wings = { [name] = true } or nil (anywhere in the quest's wings), outside = a zone, source =
--   who drops it or what it lies in, npcs = { creatures } }
function DL.ReadNeed(n, questWings)
    local out = { npcs = {} }
    local creatures, inside, names = 0, false, {}
    for _, p in ipairs(n.from or {}) do
        if p.id then creatures = creatures + 1; out.npcs[#out.npcs + 1] = p.id end
        if p.inside then inside = true end
        if p.wing then out.wings = out.wings or {}; out.wings[p.wing] = true end
        if p.name then names[#names + 1] = p.name end
    end
    out.pick = (n.type == "object" or n.type == "item") and creatures == 0 or nil
    if #(n.from or {}) > 0 and not inside then
        for _, p in ipairs(n.from) do out.outside = out.outside or p.zone end
    end
    if not out.wings and #(questWings or {}) > 0 then
        out.wings = {}
        for _, w in ipairs(questWings) do out.wings[w] = true end
    end
    -- (One or two names help; a list of every mob that drops it doesn't.)
    if #names > 0 and #names <= 2 and n.what then out.source = table.concat(names, " or ") end
    return out
end

-- Pure: the words of an objective that isn't done. o: one of DL.Adjust's.
-- "pick up Beginnings of the Undead Threat (0/1)"; anything else as the tracker has it.
function DL.Words(o)
    local what, count = tostring(o and o.text or "?"):match("^(.-):%s*(%d+%s*/%s*%d+)%s*$")
    if o and o.pick and o.type ~= "object" then
        if what and what ~= "" then return string.format("pick up %s (%s)", what, (count:gsub("%s", ""))) end
        return "pick up " .. tostring(o.text)
    end
    return ns.dungeonTracker.Short(o and o.text)
end

-- Pure: your log with this dungeon's quests read for the wing you're in; the others as they are. opts:
--   name, dungeonOf(id): the dungeon, as DungeonTracker.lua's; wing: the wing, or nil (none, or not known);
--   held(quest) -> QuestHeld.lua's QH.Of: what of it is in your bank or mail. That's a thing you have;
--   needsOf(id) -> { needs, wings } (Dungeons.lua D.NeedsOf) or nil; wingWords(names) -> "the Armory and Cathedral";
--   where(quest, objective) -> where a thing lies, in words.
-- Each objective not done gets: pick, where, source, and elsewhere (words) when it isn't done in this wing.
function DL.Adjust(log, opts)
    local out = {}
    for i, q in ipairs(log or {}) do
        out[i] = q
        if ns.dungeonTracker.Belongs(q, opts.name, opts.dungeonOf) then
            local c = {}
            for k, v in pairs(q) do c[k] = v end
            out[i] = c
            local r = opts.needsOf and q.id and opts.needsOf(q.id) or nil
            local match = r and DL.Match(r.needs, q.objectives) or {}
            c.objectives, c.npcs = {}, {}
            local had, at = {}, nil
            if opts.held then had, at = opts.held(q) end
            if at then c.complete, c.had = true, at end   -- (all that's left of it: finished, whatever the game counts)
            for j, o in ipairs(q.objectives or {}) do
                local e = {}
                for k, v in pairs(o) do e[k] = v end
                c.objectives[j] = e
                local n = match[j] and DL.ReadNeed(match[j], r.wings) or nil
                for _, npc in ipairs(n and n.npcs or {}) do c.npcs[#c.npcs + 1] = npc end
                if not o.finished and had[j] then
                    e.finished, e.had = true, had[j]
                elseif not o.finished then
                    e.pick = n and n.pick or nil
                    if e.pick then e.where = opts.where and opts.where(q.id, j) or nil end
                    e.source = n and n.source or nil
                    if n and n.outside then e.elsewhere = n.outside
                    elseif n and opts.wing and n.wings and not n.wings[opts.wing] then
                        local names = {}
                        for w in pairs(n.wings) do names[#names + 1] = w end
                        table.sort(names)
                        e.elsewhere, e.elseWings = opts.wingWords and opts.wingWords(names) or table.concat(names, ", "), names
                    end
                end
            end
        end
    end
    return out
end

-- Pure: what's left here, one line for each thing, what lies there first (it's what gets missed).
-- -> { { quest, title, i, text, where, pick } }
function DL.Left(log, name, dungeonOf)
    local picks, rest = {}, {}
    for _, q in ipairs(log or {}) do
        if ns.dungeonTracker.Belongs(q, name, dungeonOf) and ns.dungeonTracker.State(q) == "todo" then
            for i, o in ipairs(q.objectives or {}) do
                if not o.finished and not o.elsewhere then
                    local where = o.where or (o.source and (o.pick and "It lies in there: " or "From ") .. o.source) or nil
                    local list = o.pick and picks or rest
                    list[#list + 1] = { quest = q.id, title = tostring(q.title or q.id), i = i, text = DL.Words(o), where = where, pick = o.pick }
                end
            end
        end
    end
    for _, l in ipairs(rest) do picks[#picks + 1] = l end
    return picks
end

-- Pure: where the rest of a quest is, in words ("the Armory and Cathedral"), or nil. q: one of DL.Adjust's.
function DL.Rest(q)
    local seen, wings, out = {}, {}, {}
    for _, o in ipairs(q and q.objectives or {}) do
        for _, w in ipairs(o.elseWings or {}) do if not seen[w] then seen[w] = true; wings[#wings + 1] = w end end
        if o.elsewhere and not o.elseWings and not seen[o.elsewhere] then seen[o.elsewhere] = true; out[#out + 1] = o.elsewhere end
    end
    table.sort(wings)
    if #wings > 0 then table.insert(out, 1, ns.dungeonWings.Words(wings)) end
    return #out > 0 and table.concat(out, " and in ") or nil
end

-------------------------------------------------------------------------------
-- Pure parts: the visit and its moments
-------------------------------------------------------------------------------

-- Pure: is this visit kept (v) the one you're in now? at: { name, wing, copy }.
function DL.Same(v, at, now)
    if v.name ~= at.name or v.reset then return false end
    if v.wing ~= nil and v.wing ~= at.wing then return false end
    if v.copy and at.copy then return v.copy == at.copy end
    local gap = v.out and now - v.out or now - (v.seen or now)
    return gap <= (v.out and DL.OUT_GAP or DL.IN_GAP)
end

-- Pure: the visit now, first in the list (visits: the newest first; at most DL.KEEP stay). fresh: a new run for sure.
-- -> the visit, true when it's new
function DL.Step(visits, at, now, fresh)
    local newer = false   -- (a later visit to this wing was another run: an older one only by its copy's number)
    for i, v in ipairs(visits) do
        local known = v.copy ~= nil and v.copy == at.copy
        if not fresh and DL.Same(v, at, now) and (known or not newer) then
            table.remove(visits, i)
            table.insert(visits, 1, v)
            v.wing, v.copy, v.key, v.seen, v.out = v.wing or at.wing, v.copy or at.copy, v.key or at.key, now, nil
            return v, false
        end
        if v.name == at.name and v.wing == at.wing then newer = true end
    end
    local v = { name = at.name, key = at.key, wing = at.wing, copy = at.copy, start = now, seen = now, kills = {}, npcs = {}, notes = {} }
    table.insert(visits, 1, v)
    while #visits > DL.KEEP do table.remove(visits) end
    return v, true
end

-- Pure: which copy of the dungeon a creature is in, from its number ("Creature-0-1465-189-43-4542-0000" -> "189-43"), or nil.
function DL.Copy(guid)
    if type(guid) ~= "string" then return nil end
    local map, zone = guid:match("^Creature%-%d+%-%d+%-(%d+)%-(%d+)%-%d+%-")
    return map and (map .. "-" .. zone) or nil
end

-- Pure: is the wing's run over? bosses: { { npcs, names = plain name, rare, place } } in the list's order (rare: not always
-- there); dead(b) -> beaten this visit; needed: { [npc] = true }, the creatures your quests here ask for, done or not.
-- -> "last" (its last boss, as listed or in the order you beat them), "all", "yours" (every boss your quests ask for), or nil
function DL.Over(bosses, dead, needed)
    local listed, met, all, any = nil, nil, true, false
    local yours, yoursLeft = 0, 0
    for _, b in ipairs(bosses or {}) do
        local isDead = dead(b)
        if not b.rare then
            any, listed = true, b
            if b.place and (not met or b.place >= met.place) then met = b end
            if not isDead then all = false end
        end
        for _, npc in ipairs(b.npcs or {}) do
            if needed and needed[npc] then
                yours = yours + 1
                if not isDead then yoursLeft = yoursLeft + 1 end
                break
            end
        end
    end
    if any and all then return "all" end
    if listed and dead(listed) or met and met.place > 1 and dead(met) then return "last" end
    if yours > 0 and yoursLeft == 0 then return "yours" end
    return nil
end

-- Pure: may the reminder come up? s: { on, left (how many), closed, fight }. -> true, or false and why not
function DL.MayShow(s)
    if not s.on then return false, "its setting is off" end
    if s.left == 0 then return false, "nothing of yours left here" end
    if s.closed then return false, "you closed it this visit" end
    if s.fight then return false, "in a fight: it waits for the end" end
    return true
end

-- Pure: is your group breaking up? peak: the most it had this visit; now: how many are in it (you too; 0: none).
function DL.GroupGoing(peak, now)
    return (peak or 0) >= 2 and (now or 0) * 2 <= peak
end

-- Pure: can you still go back into the same run?
function DL.CanGoBack(v, now)
    return v ~= nil and v.out ~= nil and not v.reset and now - v.out <= DL.OUT_GAP
end

-- Pure: what's said going in. place: "the Library"; left: DL.Left's.
function DL.EnterLines(place, left, max)
    if #left == 0 then return {} end
    max = max or DL.ENTER_MAX
    local out = { string.format("in %s, yours to do:", place) }
    for i, l in ipairs(left) do
        if i > max then out[#out + 1] = string.format("and %d more (the Flow Tracker lists them)", #left - max) break end
        if l.pick then out[#out + 1] = string.format("|cffffd200Don't miss:|r %s, for %s.%s", l.text, l.title, l.where and (" " .. l.where .. ".") or "")
        else out[#out + 1] = string.format("%s, for %s.", l.text, l.title) end
    end
    return out
end

-- Pure: a note on a visit, for the diagnostics; the same one again only moves its time.
function DL.Note(v, at, what)
    v.notes = v.notes or {}
    local last = v.notes[#v.notes]
    if last and last.what == what then last.at = at return end
    v.notes[#v.notes + 1] = { at = at, what = what }
    while #v.notes > DL.NOTES do table.remove(v.notes, 1) end
end

-------------------------------------------------------------------------------
-- In the game: what's left
-------------------------------------------------------------------------------

local function store()
    ns.db.dungeonLeft = ns.db.dungeonLeft or {}
    ns.db.dungeonLeft.visits = ns.db.dungeonLeft.visits or {}
    return ns.db.dungeonLeft
end
DL.Store = store

function DL.Ghost() return ns.api.Safe(UnitIsDeadOrGhost("player")) == true end
-- The dungeon you're in: its name and Flow's number for it, or nil.
function DL.Inside()
    local name = ns.dungeonTracker.Inside()
    if not name then return nil end
    return name, ns.dungeons.Current()
end

local needs = {}   -- [quest] = D.NeedsOf's: the same all session
function DL.NeedsOf(id)
    if needs[id] == nil then
        local ok, n = pcall(ns.dungeons.NeedsOf, id)
        if not ok then ns:Log("dungeon", "left: quest " .. tostring(id) .. ": " .. tostring(n)) n = nil end
        if n == nil then return nil end
        needs[id] = n
    end
    return needs[id]
end

-- Your log read for a dungeon and the wing of it you're in (or were in last). log: ns.quests.Log's.
function DL.Log(name, log, wing)
    if not name then return log end
    if wing == nil and DL.cur and DL.cur.name == name then wing = DL.cur.wing end
    local ok, out = pcall(DL.Adjust, log, {
        name = name, wing = wing, dungeonOf = ns.dungeons.DoneIn, needsOf = DL.NeedsOf,
        held = ns.questHeld.Of,
        wingWords = ns.dungeonWings.Words, where = ns.dungeonPickups.Where,
    })
    if ok then return out end
    ns:Log("dungeon", "left: " .. tostring(out))
    return log
end
local function questLog()
    local ok, log = pcall(ns.quests.Log)
    return ok and type(log) == "table" and log or {}
end
-- What's left of yours in a visit's wing. -> DL.Left's, and the log it was read from
-- (26.53.81) Of the visit going on: as of the last moment (DungeonMoments.lua), not read again at each asking.
function DL.LeftIn(v)
    local f = v == DL.cur and not v.out and ns.dungeonMoments.Facts(v.name) or nil
    if f and f.visit == v and f.wing == v.wing then return f.left, f.log end
    local log = DL.Log(v.name, questLog(), v.wing)
    return DL.Left(log, v.name, ns.dungeons.DoneIn), log
end
-- "the Library", or the dungeon's name when it has no wings or Flow can't tell which.
function DL.Place(v)
    return v.wing and ns.dungeonWings.Words({ v.wing }) or tostring(v.name)
end

-- The visit going on in a dungeon, by its name, or nil.
function DL.VisitFor(name)
    local v = DL.cur
    return v and not v.out and v.name == name and v or nil
end
-- Its beaten bosses the way the tracker asks: { [creature] = true }, { [plain name] = true }.
function DL.KillsOf(v)
    local names = {}
    for _, k in ipairs(v.kills or {}) do names[plain(k)] = true end
    return v.npcs or {}, names
end
-- Pure: were you in this dungeon (and wing) since a time? No visit of it kept: yes (Flow wasn't looking).
function DL.WasIn(key, wing, since, visits)
    local any = false
    for _, v in ipairs(visits or store().visits) do
        if v.key == key then
            any = true
            if (not wing or not v.wing or v.wing == wing) and (v.out or v.seen or 0) >= (since or 0) then return true end
        end
    end
    return not any
end
-- Is a run of this dungeon on your route?
function DL.OnRoute(key)
    for _, k in ipairs(key and ns.dungeons:PreparedKeys() or {}) do if tostring(k):match("^[^:]*") == tostring(key) then return true end end
    return false
end
-- Is there something of yours for the wing you came into? (Then it's said a line for each thing, Dungeons.lua onEnter.)
function DL.Says(key)
    if not DL.On() then return false end
    local name = DL.Inside()
    local ok, wing = pcall(ns.dungeonWings.Now)
    if not (name and key) then return false end
    return #DL.Left(DL.Log(name, questLog(), ok and wing or nil), name, ns.dungeons.DoneIn) > 0
end
-- For the route's step to a wing you've been in: what's still in there.
function DL.RouteLines(key, wing)
    local out = {}
    for _, v in ipairs(store().visits) do
        if v.key == key and v.wing == wing and v.out and #out == 0 then
            for i, l in ipairs((DL.LeftIn(v))) do
                if i > 4 then out[#out + 1] = "And more: the Flow Tracker lists them inside." break end
                out[#out + 1] = string.format("Still in there: %s: %s.%s", l.title, l.text, l.where and (" " .. l.where .. ".") or "")
            end
            if #out > 0 and DL.CanGoBack(v, time()) then out[#out + 1] = "Go back in while the run you came out of is still there." end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- In the game: the visit, its moments
-------------------------------------------------------------------------------

DL.cur = nil       -- the visit going on, or the one you came out of last
DL.copy = nil      -- which copy you're in, once a creature told
DL.pending = nil   -- a moment that came in a fight

-- The reminder is what the visit says: up while v.open, and gone for a fight, with nothing left, or a while after you came out.
function DL.Refresh()
    local v = DL.cur
    local N = ns.dungeonNotice
    if not v or not v.open then N.Hide(); ns.insideView.Again() return end
    if ns.InFight() then N.Hide(); ns.dungeonMoments.Redraw() return end   -- (nothing is read in one: it's back after it)
    local left = DL.LeftIn(v)
    if #left == 0 or v.closed or not DL.On() or (v.out and time() - math.max(v.out, v.asked or 0) > DL.OUT_SECS) then
        if #left == 0 then DL.Note(v, time(), "the reminder went: all done") end
        v.open = nil
        N.Hide()
    else N.Show(DL.Place(v), left, { out = v.out ~= nil, back = DL.CanGoBack(v, time()), name = v.name }) end
    ns.insideView.Again()
end

DL.MOMENTS = { last = "its last boss is dead", all = "every boss of it is dead", yours = "every boss your quests ask for is dead",
    cast = "a way out begun", summon = "a summons offered", group = "you left the group", going = "most of your group left",
    boot = "the game is about to put you out", out = "you came out", asked = "you asked (/flow dungeonleft)" }

-- One of the moments you may be leaving. -> true: the reminder is up
function DL.Moment(why, extra)
    local v = DL.cur
    if not v or (v.out and why ~= "out" and why ~= "asked") then return false end
    ns.dungeonMoments.Now()   -- (a line finished a moment ago is counted first)
    if why == "asked" then
        v.closed, v.asked = nil, time()
        ns.perf.After(DL.OUT_SECS + 2, function() DL.Refresh() end)
    end
    local left = DL.LeftIn(v)
    local ok, no = DL.MayShow({ on = DL.On(), left = #left, closed = v.closed, fight = ns.InFight() })
    DL.Note(v, time(), (DL.MOMENTS[why] or why) .. (extra and (" (" .. extra .. ")") or "") .. ": " .. (ok and "shown" or ("not shown, " .. no)))
    ns:Log("dungeon", string.format("left: %s, %s: %s, %d left", DL.Place(v), DL.MOMENTS[why] or why, ok and "shown" or no, #left))
    if not ok and no:find("^in a fight") then
        DL.pending = why
        ns.dungeonMoments.Redraw()
        -- (A cast can't be told after it's done: one line at once, in a fight too.)
        if why == "cast" and UIErrorsFrame then
            pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, string.format("Before you leave %s: %s: %s", DL.Place(v), left[1].title, left[1].text), 1, 0.82, 0)
        end
    end
    if ok then v.open = why; DL.Refresh() end
    return ok
end

-- You closed it: that's it for this visit.
function DL.Close()
    local v = DL.cur
    if v then v.closed, v.open = true, nil; DL.Note(v, time(), "you closed the reminder") end
    ns.dungeonNotice.Hide()
    ns.insideView.Again()   -- (an answer read in it goes on in the arrow's panel)
end

-- Bosses of the visit's wing as DL.Over wants them, and who your quests here ask for.
local function bossesOf(v)
    local f = ns.dungeonMoments.Facts(v.name)
    local built = f and f.built
    local out = {}
    for _, b in ipairs(built and built.bosses or {}) do
        if not v.wing or b.wing == v.wing then
            local npcs = b.boss and b.boss.npcs or {}
            local rare = #npcs > 0
            for _, npc in ipairs(npcs) do if not ns.dungeons.IsRare(npc) then rare = false end end
            out[#out + 1] = { npcs = npcs, name = b.name, rare = rare, place = b.place, entry = b }
        end
    end
    return out
end
-- After a boss: is the run of this wing over? Asked out of the fight, when its loot has had a moment.
function DL.CheckOver()
    local v = DL.cur
    if not v or v.out or v.over then return end
    local needed = {}
    local _, log = DL.LeftIn(v)
    for _, q in ipairs(log) do for _, npc in ipairs(q.npcs or {}) do needed[npc] = true end end
    local killed, names = DL.KillsOf(v)
    local why = DL.Over(bossesOf(v), function(b) return ns.dungeonTracker.Beaten(b.entry, killed, names) end, needed)
    if not why then return end
    v.over = why
    DL.Moment(why)
end
-- After a fight, and at the end of each moment (DungeonMoments.lua).
function DL.Settle()
    if ns.InFight() then return end
    if DL.check then DL.check = nil; DL.CheckOver() end
    if DL.pending then local p = DL.pending; DL.pending = nil; DL.Moment(p) end
    DL.Refresh()
end
local function safely(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        ns:Log("dungeon", "left: " .. tostring(err))
        if ns.problems then ns.problems.Note("error", "DungeonLeft.lua", tostring(err)) end
    end
end

-- A boss of this dungeon is dead: npc (seen dead, or looted) or name (the game's own end of the encounter).
function DL.Killed(npc, name)
    local at, key = DL.Inside()
    local v = at and DL.VisitFor(at)
    if not v then return end
    if name then
        for _, k in ipairs(v.kills) do
            if k == name then   -- the same boss again: another run, though nothing else said so
                v = DL.Step(store().visits, { name = at, key = key, wing = v.wing, copy = DL.copy }, time(), true)
                DL.cur = v
                break
            end
        end
        v.kills[#v.kills + 1] = name
        DL.Note(v, time(), name .. " beaten")
    elseif v.npcs[npc] then return end
    -- (lastName: a creature told after the encounter's end is the same boss, and has the better name in the list.)
    if npc then v.npcs[npc], v.last, v.lastName = true, npc, nil else v.lastName = name end
    DL.check = true
    ns.dungeonMoments.Tell("boss", ns.dungeonMoments.AFTER_FIGHT)
end

local function leave(v)
    v.out = time()
    DL.pending, DL.check = nil, nil
    DL.Moment("out")
    ns.perf.After(DL.OUT_SECS + 2, function() safely(DL.Refresh) end)
end

-- One of the dungeon's moments (DungeonMoments.lua): your visit, what's left, and whether the run of this wing is over.
-- name: the dungeon you're in, nil once you're out.
function DL.At(whys, name)
    local visits = store().visits
    if not name then
        DL.cur = DL.cur or visits[1]
        if DL.cur and not DL.cur.out and not DL.Ghost() then leave(DL.cur) else DL.Refresh() end
        return
    end
    local v, new = DL.cur, false
    if whys.came or whys.wing or not DL.VisitFor(name) then
        local MO = ns.dungeonMoments
        v, new = DL.Step(visits, { name = name, key = MO.key, wing = MO.wing, copy = DL.copy }, time())
    end
    v.seen = time()
    DL.cur = v
    if new then DL.Note(v, v.start, "came in"); ns:Log("dungeon", "left: a new visit to " .. DL.Place(v)) end
    local left, log = DL.LeftIn(v)
    v.left = {}
    for i, l in ipairs(left) do if i <= 8 then v.left[i] = l.title .. ": " .. l.text end end
    v.peak = math.max(v.peak or 0, ns.api.Safe(GetNumGroupMembers()) or 0)
    if not v.said and time() - v.start <= DL.ENTER_SECS and #left > 0 and DL.On() then
        v.said = true
        DL.Note(v, time(), string.format("going in: said, %d thing(s)", #left))
        for i, l in ipairs(DL.EnterLines(DL.Place(v), left)) do if i == 1 then ns:Print(l) else print("  " .. l) end end
    end
    local mine = {}
    for _, q in ipairs(log) do if ns.dungeonTracker.Belongs(q, name, ns.dungeons.DoneIn) then mine[#mine + 1] = q end end
    ns.dungeonPickups.Look(mine, v.last)
    DL.Settle()
end
ns:Register("dungeonMoment", "left", { order = 10, at = DL.At, count = function(name)
    local f, v = ns.dungeonMoments.Facts(name), DL.cur
    if not (f and v) then return end
    ns.dungeonPickups.Look(f.mine, v.last)   -- (where a thing was picked up is told as its count moves)
    DL.Refresh()
end })

-- A creature near you says which copy of the dungeon this is.
local function seen(unit)
    if DL.copy or not DL.cur or DL.cur.out then return end
    local copy = DL.Copy(ns.api.Safe(UnitGUID(unit)))
    if not copy or not DL.Inside() then return end
    DL.copy = copy
    if DL.cur.copy == nil then DL.cur.copy = copy
    elseif DL.cur.copy ~= copy then ns.dungeonMoments.Tell("came", 0.5) end   -- (another copy: another run)
end
ns:On("PLAYER_TARGET_CHANGED", function() safely(seen, "target") end)
ns:On("UPDATE_MOUSEOVER_UNIT", function() safely(seen, "mouseover") end)
ns:On("NAME_PLATE_UNIT_ADDED", function(unit) safely(seen, unit) end)

ns:On("PLAYER_ENTERING_WORLD", function()
    DL.copy = nil
    ns.dungeonPickups.Forget()
end)
-- (Out of it with the reminder still up: a quest handed in goes from it. Inside: DungeonMoments.lua.)
ns:On("QUEST_LOG_UPDATE", function()
    if DL.cur and DL.cur.out and DL.cur.open then ns.dungeonMoments.Redraw(); ns.dungeonMoments.Ask(1) end
end)
ns:On("ENCOUNTER_END", function(_, name, _, _, success)
    name, success = ns.api.Safe(name), ns.api.Safe(success)
    if (success == 1 or success == true) and type(name) == "string" and name ~= "" then safely(DL.Killed, nil, name) end
end)
ns:On("PLAYER_REGEN_DISABLED", function()
    if DL.cur and DL.cur.open then ns.dungeonNotice.Hide(); ns.dungeonMoments.Redraw() end
end)

-- Pure: does this cast take you out? id, name: the spell's; nameOf(id) -> a spell's name; travel: { [name] = true }.
function DL.IsWayOut(id, name, nameOf, travel)
    if name and travel and travel[name] then return true end
    for _, w in ipairs(DL.WAYS_OUT) do
        if w == id or (name ~= nil and nameOf(w) == name) then return true end
    end
    return name == "Hearthstone"
end
local travel
ns:On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit ~= "player" or not DL.cur or DL.cur.out then return end
    if not travel then travel = {}; for name in ns:Each("travelSpell") do travel[name] = true end end
    local id = ns.api.Safe(spellID)
    local name = id and ns.api.SpellInfo(id)
    if id and DL.IsWayOut(id, name, ns.api.SpellInfo, travel) then safely(DL.Moment, "cast", tostring(name)) end
end)
ns:On("CONFIRM_SUMMON", function() safely(DL.Moment, "summon") end)
ns:On("INSTANCE_BOOT_START", function() safely(DL.Moment, "boot") end)
ns:On("GROUP_LEFT", function() safely(DL.Moment, "group") end)
ns:On("GROUP_ROSTER_UPDATE", function()
    -- (Asked again two seconds on: coming through a loading screen the game says 0 for a moment.)
    if not DL.cur or DL.cur.out then return end
    ns.perf.After(2, function()
        safely(function()
            local v = DL.cur
            if not v or v.out then return end
            local n = ns.api.Safe(GetNumGroupMembers()) or 0
            v.peak = math.max(v.peak or 0, n)
            if n > 0 and not v.going and DL.GroupGoing(v.peak, n) then v.going = true; DL.Moment("going") end
        end)
    end)
end)
-- "Scarlet Monastery has been reset.": the next time in is another run.
ns:On("CHAT_MSG_SYSTEM", function(msg)
    msg = ns.api.Safe(msg)
    local form = INSTANCE_RESET_SUCCESS
    if type(msg) ~= "string" or type(form) ~= "string" or not DL.cur or not DL.cur.out then return end
    for _, v in ipairs(store().visits) do
        if v.out and msg == form:gsub("%%s", function() return v.name end) then
            v.reset, v.open = true, nil
            DL.Note(v, time(), "the game reset it")
        end
    end
    safely(DL.Refresh)
end)

-------------------------------------------------------------------------------
-- The setting, the command, the diagnostics
-------------------------------------------------------------------------------

-- The last three visits: what was left, and when the reminder came up or why it didn't.
function DL.Lines()
    local out = { string.format("What's left in a dungeon (DungeonLeft.lua): the reminder is %s; %d visit(s) kept", DL.On() and "on" or "off", #store().visits) }
    local function at(t) return t and date("%d %b %H:%M:%S", t) or "?" end
    for _, v in ipairs(store().visits) do
        out[#out + 1] = string.format("  %s%s: in %s, out %s%s; wing %s, copy %s; group of %d at most; the wing's run over: %s%s", tostring(v.name),
            v.wing and (" " .. v.wing) or "", at(v.start), v.out and at(v.out) or "not yet", v.reset and " (reset since)" or "", tostring(v.wing),
            tostring(v.copy), v.peak or 0, tostring(v.over or "no"), v.closed and "; you closed the reminder" or "")
        out[#out + 1] = "    left when last looked: " .. (#(v.left or {}) > 0 and table.concat(v.left, "; ") or "nothing")
        for _, n in ipairs(v.notes or {}) do out[#out + 1] = "    " .. at(n.at) .. " " .. tostring(n.what) end
    end
    for _, l in ipairs(ns.dungeonMoments.Lines()) do out[#out + 1] = l end
    for _, l in ipairs(ns.dungeonPickups.Lines()) do out[#out + 1] = l end
    for _, l in ipairs(ns.insideView.Lines()) do out[#out + 1] = l end
    return out
end

ns.commands.dungeonleft = function()
    if not DL.cur then ns:Print("you haven't been in a dungeon this session, so there's nothing left behind to show") return end
    if DL.Moment("asked") then return end
    local v = DL.cur
    if #DL.LeftIn(v) == 0 then ns:Print("nothing of yours is left in " .. DL.Place(v)) return end
    ns:Print("something of yours is left in " .. DL.Place(v) .. ":")
    for _, l in ipairs((DL.LeftIn(v))) do print("  " .. l.title .. ": " .. l.text) end
end

ns.settings:AddCheck({
    group = "group", topic = "party", window = "tracker",
    label = "Say what's left before you leave a dungeon",
    note = "(your quests in this wing, things to pick up first)",
    tip = "Going in, Flow says in chat what your quests want in this wing. When its last boss is dead, when you begin your hearthstone or "
        .. "a teleport, when your group breaks up or when you come out, and something of yours is still in there, Flow Dungeon Reminder "
        .. "says what and, when it's known, where. It waits for the end of a fight, and closing it is closing it for that visit. "
        .. "/flow dungeonleft shows it again. Off: only the Flow Tracker and a line in chat as you come out.",
    get = function() return DL.On() end,
    set = function(on)
        ns.db.tracker = ns.db.tracker or {}
        if on then ns.db.tracker.dungeonLeft = nil else ns.db.tracker.dungeonLeft = false end
        DL.Refresh()
    end,
})

ns:Register("help", "dungeonleft", { order = 42, title = "What's left in a dungeon", lines = {
    "Before you leave a dungeon with a quest of yours not done in that wing, Flow Dungeon Reminder says what's left. "
        .. "/flow dungeonleft shows it again after you closed it.",
} })
