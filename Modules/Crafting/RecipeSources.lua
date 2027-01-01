-- Where to learn a recipe you don't know yet (ported from Z-Flow's ProfRecipes).
--
-- Flow's crafting plan says "Learn first: 5 x Copper Bar (from skill 1)" and
-- stops there. A profession trainer's window already lists what it teaches,
-- what each lesson costs and whether it is yours to learn now. This keeps
-- that list the first time you open the trainer, and the plan then says
-- where the recipe comes from:
--   "Learn first: 5 x Copper Bar (from skill 1): Brock Stoneknuckle teaches it, 10c"
--
-- Only what this client showed is kept. No recipe or trainer table is shipped
-- and nothing is guessed: no trainer seen, no hint.
--   ns.db.recipeSources[<profession>] = { npc, rows = { { name, skill, cost, state } } }
--   state: "available" (learn it now), "unavailable" (not yet), "known"
--
-- Recipes in your bags or bank, tier books and the route to the trainer are
-- already the skill plan's (SkillPlan.lua); this adds the trainer line, and (0.35.952) is
-- what HeldMats.lua asks about a recipe you hold the materials for and haven't learned.
--   ns.db.recipeSources[<profession>] also has: at (when read), total (lessons the window
--   listed), partial (the window hid what you can't learn yet)
-- The trainer's skill-line and skill-requirement reads are guarded; RS.last (diagnostics,
-- "held materials") says what the last window gave. Not checked in game yet.

local _, ns = ...
local RS = {}
ns.recipeSources = RS

-- (0.35.898, review of pull request 59) Per character: a lesson's state ("known", "learn it now")
-- is this character's, so another character's list would say the wrong thing.
ns:OnLoad(function(saved) saved.recipeSources = saved.recipeSources or {} end)
ns:PerCharacter("recipeSources")

local STATE = { available = "available", unavailable = "unavailable", used = "known" }

local function whole(n)
    return type(n) == "number" and n >= 0 and n < 1e9 and n % 1 == 0
end

-- Pure: a trainer's services as lists per profession.
--   services: { { name, category, profession, skill, cost } }
-- -> { [profession] = { rows = { { name, skill, cost, state } } } }
-- Headers and anything with no name or no known profession are left out.
function RS.Lists(services)
    local out = {}
    for _, s in ipairs(type(services) == "table" and services or {}) do
        local state = type(s) == "table" and STATE[s.category]
        if state and type(s.name) == "string" and s.name ~= ""
            and type(s.profession) == "string" and s.profession ~= "" then
            local l = out[s.profession]
            if not l then l = { rows = {} }; out[s.profession] = l end
            l.rows[#l.rows + 1] = {
                name = s.name, state = state,
                skill = whole(s.skill) and s.skill or nil,
                cost = whole(s.cost) and s.cost or nil,
            }
        end
    end
    return out
end

-- Pure: what the saved lists say about one recipe.
--   lists: ns.db.recipeSources; money(copper) -> text (optional)
-- -> a short phrase ("Brock teaches it, 10c; your Mining must be 50"), or nil
-- when the recipe is already yours or no trainer seen teaches it.
function RS.Hint(prof, recipe, lists, money)
    local l = type(lists) == "table" and lists[prof]
    if type(l) ~= "table" or type(l.rows) ~= "table" or type(recipe) ~= "string" then return nil end
    local best
    for _, r in ipairs(l.rows) do
        if type(r) == "table" and r.name == recipe then
            if r.state == "known" then return nil end
            if not best or (best.state ~= "available" and r.state == "available") then best = r end
        end
    end
    if not best then return nil end
    local who = type(l.npc) == "string" and l.npc ~= "" and l.npc or ("your " .. prof .. " trainer")
    local text = who .. " teaches it"
    if best.cost and best.cost > 0 and money then text = text .. ", " .. tostring(money(best.cost)) end
    if best.state == "unavailable" and best.skill and best.skill > 0 then
        text = text .. string.format("; your %s must be %d", prof, best.skill)
    end
    return text
end

-- What the plan calls: the hint from what this character has seen.
function RS.LearnHint(prof, recipe)
    local lists = ns.db and ns.db.recipeSources
    if not lists then return nil end
    return RS.Hint(prof, recipe, lists, ns.Money)
end

-- (0.35.952) Pure: one of a trainer's services, from the game's answers as they come.
--   line: GetTrainerServiceSkillLine's answer; reqA, reqB: GetTrainerServiceSkillReq's first two.
-- That call answers (the skill's name, the rank it asks for): the tier reader (Trainer.lua
-- TR.ReadTier) has read "Journeyman: 50" that way on Forever since 0.35.176. This file took its
-- first answer for the rank, so a name stood where a number belongs and no rank was ever kept;
-- and a client without the skill-line call gave no profession, so no row was kept at all (this
-- character's saved lists were empty on 13 Dec 2026). Now the name is the profession when the
-- skill line says nothing, then the trainer's own profession (fallback: Places' TrainerProfession).
function RS.Service(name, category, line, reqA, reqB, cost, fallback)
    local prof = (type(line) == "string" and line ~= "" and line) or nil
    local skill
    if type(reqA) == "string" then
        if not prof and reqA ~= "" then prof = reqA end
        if type(reqB) == "number" then skill = reqB end
    elseif type(reqA) == "number" then
        skill = reqA
    end
    if not prof and type(fallback) == "string" and fallback ~= "" then prof = fallback end
    return { name = name, category = category, profession = prof, skill = skill, cost = cost }
end

-- Pure: how far a saved list can be trusted. "read": every lesson it offers, the ones you
-- can't learn yet too; "partial": the window hid the ones you can't learn yet, so a recipe
-- missing from it may still be taught; "failed": the trainer listed lessons and Flow could
-- file none; nil: no trainer of that profession seen.
-- (0.35.1049) A window that listed nothing at all (total 0) is a read too: "nothing here for
-- you" is the trainer's answer. Before, an empty window was never kept, so "see what you can
-- learn" stayed on the route after you'd stood at the trainer and seen nothing.
function RS.ListState(entry)
    if type(entry) ~= "table" then return nil end
    if (type(entry.rows) ~= "table" or #entry.rows == 0) and entry.total ~= 0 then return "failed" end
    if entry.partial then return "partial" end
    return "read"
end

-- (0.35.1049) A trainer's list is asked for again only when something changed since it was
-- read: your skill rose RS.RECHECK points past where it was read, or the profession's cap rose
-- (a new tier). Pure: true when the saved list is out of date. A list saved before 0.35.1049
-- has no skill or cap kept with it: it stands.
RS.RECHECK = 25
function RS.Stale(entry, rank, max)
    if type(entry) ~= "table" then return false end
    if type(entry.max) == "number" and type(max) == "number" and max > entry.max then return true end
    if type(entry.rank) == "number" and type(rank) == "number" and rank >= entry.rank + RS.RECHECK then return true end
    return false
end

-- Pure: the saved row for one recipe (the one you can learn now first), or nil.
function RS.Row(prof, recipe, lists)
    local l = type(lists) == "table" and lists[prof]
    if type(l) ~= "table" or type(l.rows) ~= "table" then return nil end
    local best
    for _, r in ipairs(l.rows) do
        if type(r) == "table" and r.name == recipe then
            if r.state == "known" then return r end
            if not best or (best.state ~= "available" and r.state == "available") then best = r end
        end
    end
    return best
end

-- The diagnostics' line per profession: what was read, from whom, when.
function RS.Lines(lists, now)
    local out, profs = {}, {}
    for prof in pairs(type(lists) == "table" and lists or {}) do profs[#profs + 1] = prof end
    table.sort(profs)
    for _, prof in ipairs(profs) do
        local l = lists[prof]
        local n = { available = 0, unavailable = 0, known = 0 }
        for _, r in ipairs(type(l.rows) == "table" and l.rows or {}) do n[r.state] = (n[r.state] or 0) + 1 end
        out[#out + 1] = string.format("%s: %s, %s (%s): %d to learn now, %d not yet, %d known%s", prof,
            tostring(l.npc or "a trainer"), tostring(RS.ListState(l)),
            l.at and now and string.format("%d d ago", math.floor((now - l.at) / 86400)) or "before 0.35.952",
            n.available, n.unavailable, n.known,
            (l.total and string.format("; the window listed %d", l.total) or "")
            .. (l.rank and string.format("; read at skill %d%s, asked again at %d", l.rank,
                l.max and ("/" .. l.max) or "", l.rank + RS.RECHECK) or ""))
    end
    if RS.last then out[#out + 1] = "last trainer window this session: " .. RS.last end
    return out
end

-- (0.35.1049) Pure, with the game's answers passed in: file what an open profession trainer's
-- window shows. Replaces that profession's saved list: the trainer's own window is the latest word.
--   w = { trade (a profession trainer), total (lessons listed), services (RS.Service each),
--         partial (the window hides some lessons), fallback (the trainer's profession by its
--         title), npc, skills = { [profession] = { rank, max } } (yours, where the game says) }
-- A window that lists nothing is filed under the trainer's profession with no rows: "nothing
-- here for you" is an answer, and the route stops sending you to ask.
-- -> filed { [profession] = entry }, names (what was filed, for the log)
function RS.Take(w, now)
    if type(w) ~= "table" or not w.trade then return nil, {} end
    local lists = RS.Lists(w.services)
    local total = tonumber(w.total) or 0
    local saved = ns.db.recipeSources or {}
    ns.db.recipeSources = saved
    local filed, names = {}, {}
    local function skillOf(prof)
        local s = type(w.skills) == "table" and w.skills[prof]
        if type(s) == "table" then return s.rank, s.max end
    end
    for prof, l in pairs(lists) do
        local rank, max = skillOf(prof)
        filed[prof] = { npc = w.npc, rows = l.rows, at = now, partial = w.partial, total = total, rank = rank, max = max }
        names[#names + 1] = string.format("%s %d", prof, #l.rows)
    end
    local fallback = type(w.fallback) == "string" and w.fallback ~= "" and w.fallback or nil
    if next(lists) == nil and fallback then
        local rank, max = skillOf(fallback)
        if total == 0 then
            filed[fallback] = { npc = w.npc, rows = {}, at = now, partial = w.partial, total = 0, rank = rank, max = max }
            names[#names + 1] = fallback .. " 0 (the window listed nothing)"
        elseif not saved[fallback] then
            -- Lessons listed and none filed: said, so the route doesn't send you back to ask again.
            filed[fallback] = { npc = w.npc, rows = {}, at = now, total = total, rank = rank, max = max }
            names[#names + 1] = fallback .. " (none could be filed)"
        end
    end
    for prof, e in pairs(filed) do saved[prof] = e end
    table.sort(names)
    return filed, names
end

-- Pure: the route's "see what you can learn" steps (key "trainerlist:<profession>") that a
-- filed window answers. stops: SkillPlan's last plan.
function RS.AskSteps(stops, filed)
    local out = {}
    for _, g in ipairs(type(stops) == "table" and stops or {}) do
        local prof = type(g) == "table" and type(g.key) == "string" and g.key:match("^trainerlist:(.+)$")
        if prof and filed and filed[prof] then out[#out + 1] = g.key end
    end
    table.sort(out)
    return out
end

-- (26.53.204) Run guarded: an error is on Flow's problems list, never thrown away, and the rest goes on. -> what it gave, or nil
local function run(fn, ...)
    local ok, got = ns.perf.Guard(fn, ...)
    if ok then return got end
    ns.problems.Job("a trainer's window", got)
    return nil, true
end
RS.Run = run

-- After a profession trainer's window was filed: the game's facts kept (Facts.lua: the recipes a
-- whole list didn't have, shared with /flow places share), the keep rule and the route told at
-- once, and one line in the log: "[trainer] opened First Aid trainer Pand Stonebinder: 0 lesson(s)
-- listed, filed First Aid 0 (the window listed nothing); step trainerlist:First Aid cleared".
-- -> the log line
function RS.Filed(filed, names, w)
    if not filed or next(filed) == nil then return nil end
    local F, H = ns.facts, ns.heldMats
    local lacks = 0
    for prof, e in pairs(filed) do
        if RS.ListState(e) == "read" and e.rank and F and F.ProfTrainerRead and H and H.RecipesOf then
            local n = run(F.ProfTrainerRead, prof, e.rows, e.rank, H.RecipesOf(prof), run(ns.recipes.Known, ns.recipes, prof))
            if type(n) == "number" then lacks = lacks + n end
        end
    end
    local asked = RS.AskSteps(ns.skillPlan and ns.skillPlan.lastStops, filed)
    local v = w and w.visit   -- (26.53.204: the step went as the window opened)
    if v and v.asked and #asked == 0 then asked[1] = "trainerlist:" .. v.asked end
    local line = string.format("opened %s trainer %s: %d lesson(s) listed, filed %s%s%s",
        tostring(w and w.fallback or "a profession"), tostring(w and w.npc or "?"), tonumber(w and w.total) or 0,
        #(names or {}) > 0 and table.concat(names, ", ") or "none",
        lacks > 0 and string.format("; %d recipe(s) it doesn't teach kept as game facts", lacks) or "",
        (#asked > 0 and ("; step " .. table.concat(asked, ", ") .. " cleared") or "")
        .. (w and w.how and ("; a profession's: " .. w.how) or "") .. (v and v.err and "; an error after that (Flow's problems list has it)" or ""))
    if not (v and v.line == line) then ns:Log("trainer", line) end   -- (each lesson learned reads it again)
    if v then v.line = line end
    RS.last = line
    if H and H.Forget then H.Forget() end
    if ns.disposition and ns.disposition.Invalidate then run(ns.disposition.Invalidate, ns.disposition) end
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a profession trainer's list read") end
    return line
end

-------------------------------------------------------------------------------
-- A visit to a trainer (26.53.204)
--
-- "Cooking trainer: see what you can learn" stayed first after the trainer had been talked to and a recipe learned: the window had
-- opened, and nothing was filed or said. It was read once, 0.3 s after it opened, only when the game called it a tradeskill
-- trainer's, and an error there was thrown away. So now:
--   * whose window it is, is told by more than that call (RS.Judge);
--   * the visit is the answer, not the read: from the moment the window is open the route asks no more (RS.Mark), closed at once,
--     unreadable or broken by an error alike, until your skill or cap rises (RS.Stale);
--   * it's read as it opens, a moment later and at each change; closed before that, what was seen by then is kept as a part of it;
--   * every window is a line in the log, one that wasn't filed with the reason, and an error is on Flow's problems list.
--   ns.db.trainerVisits[<profession>] = { npc, at, rank, max }
-------------------------------------------------------------------------------
ns:OnLoad(function(saved) saved.trainerVisits = saved.trainerVisits or {} end)
ns:PerCharacter("trainerVisits")

local PROFS = {}
for _, n in ipairs(ns.api.PROFESSION_NAMES) do PROFS[n] = true end

-- Pure: is an open trainer window a profession's, and how is that known? Changes w: `trade`, `how`, `fallback`.
--   w: { game (the game calls it a tradeskill trainer's: true, false; nil: no such call), fallback (Places' TrainerProfession: its
--        title, else its first lesson's skill), class (it teaches your class's spells), services, known = { professions Flow
--        knows this trainer for } }
-- A class trainer and a riding trainer are never one.
function RS.Judge(w)
    local title = w.fallback
    local function is(trade, how) w.trade, w.how = trade, how; return trade end
    if type(title) == "string" and title:find("^class:") then return is(false, "a class trainer by its title") end
    if w.game then return is(true, "the game says so") end
    if w.class then return is(false, "it teaches your class's spells") end
    -- (The game doesn't say so: only professions Flow knows by name count, nothing else a lesson is filed under.)
    local lesson
    for _, s in ipairs(w.services or {}) do
        if not PROFS[s.profession] then s.profession = nil end
        lesson = lesson or s.profession
    end
    local how = PROFS[title] and "by its title or first lesson" or lesson and "by its lessons"
    if not PROFS[title] then
        title = lesson
        if not title and #(w.known or {}) == 1 then title, how = w.known[1], "Flow knows this trainer" end
    end
    if not title then return is(false, "nothing says it's a profession's") end
    w.fallback = title
    for _, s in ipairs(w.services or {}) do s.profession = s.profession or title end
    return is(true, how)
end

-- Pure: the professions a trainer is known for before its window is read: those you've seen it teach (trains: Places'), and those
-- whose step on the route names it. steps: the skill plan's.
function RS.KnownFor(npc, trains, steps)
    local has, out = {}, {}
    local function add(prof) if PROFS[prof] and not has[prof] then has[prof] = true; out[#out + 1] = prof end end
    for prof in pairs(trains or {}) do add(prof) end
    for _, g in ipairs(npc and steps or {}) do
        local prof = type(g.key) == "string" and g.key:match("^trainerlist:(.+)$")
        for _, n in ipairs(prof and g.npcs or {}) do if n == npc then add(prof) end end
    end
    table.sort(out)
    return out
end

-- You've been to a trainer of this profession: nothing to ask until your skill or cap rises.
function RS.Mark(prof, npc, rank, max, now)
    ns.db.trainerVisits[prof] = { npc = npc, at = now, rank = rank, max = max }
end
-- Have you been to one, at a skill and cap that still stand?
function RS.Visited(prof, rank, max)
    local e = ns.db.trainerVisits and ns.db.trainerVisits[prof]
    return type(e) == "table" and not RS.Stale(e, rank, max)
end

-- Pure: a window that wasn't filed, in one line for the log (RS.Filed has the others). v: the visit; w: what was read of it (nil: nothing)
function RS.VisitLine(v, w)
    local game = "the game wasn't asked"
    if w then game = w.game == nil and "this client can't say if it's a profession's" or w.game and "the game says a profession's" or "the game doesn't call it a profession's" end
    local profs = {}
    for prof in pairs(v.profs) do profs[#profs + 1] = prof end
    table.sort(profs)
    return string.format("window of %s: %s; title or first lesson: %s; %s lesson(s) listed; %s%s", tostring(v.npc or "?"), game,
        tostring(w and w.title or "nothing"), w and tostring(w.total) or "no",
        "not filed: " .. (v.err and "an error (Flow's problems list has it)" or not w and "it was never read"
                or not w.trade and tostring(w.how) or w.total == 0 and "nothing was listed yet when it closed" or "no lesson could be put under a profession"),
        #profs > 0 and ("; no more to ask: " .. table.concat(profs, ", ")) or "")
end
-- Pure: what you're told when a trainer you were sent to couldn't be read.
function RS.UnreadWords(npc, prof, rank)
    return string.format("Flow couldn't read what %s teaches. It won't send you to ask again until your %s is %s or its cap rises. Open the window again and Flow reads it.",
        tostring(npc or "the trainer"), prof, type(rank) == "number" and tostring(rank + RS.RECHECK) or (RS.RECHECK .. " higher"))
end

local function rankOf(prof)
    local rank, max, unsure = ns.api.Skill(prof)
    if type(rank) == "number" and not unsure then return rank, max end
end
-- The visit answers these professions' steps, each once a visit.
local function answer(v, profs)
    local new = false
    for _, prof in ipairs(profs) do
        if not v.profs[prof] then
            v.profs[prof], new = true, true
            local rank, max = rankOf(prof)
            RS.Mark(prof, v.npc, rank, max, time())
            if #RS.AskSteps(ns.skillPlan.lastStops, { [prof] = true }) > 0 then v.asked = v.asked or prof end
        end
    end
    if new and ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("you've been to the trainer") end
end
local function say(v, w)
    if v.filed then return end   -- (RS.Filed said it)
    local line = RS.VisitLine(v, w)
    RS.last = line
    if line ~= v.line then v.line = line; ns:Log("trainer", line) end
end
-- File what was read. part: the window closed before it was whole.
local function file(v, w, part)
    if part then w.partial = true end
    local filed, names = RS.Take(w, time())
    if not filed or next(filed) == nil then return end
    v.filed, w.visit = table.concat(names, ", "), v
    RS.Filed(filed, names, w)
end

-- One of the window's events. ev: "show", "settled" (a moment after it), "update", "close"; who: the trainer's name and the
-- professions Flow knows it for; read: RS.ReadWindow (the tests pass their own, so nothing of the game's is stood in for).
function RS.Visit(ev, who, read)
    if ev == "show" or not RS.visit then
        if ev == "close" then return nil end
        who = who or {}
        RS.visit = { npc = who.npc, known = who.known or {}, profs = {} }
        answer(RS.visit, RS.visit.known)
    end
    local v = RS.visit
    local w = v.w
    if ev ~= "close" then
        local got, failed = run(read or RS.ReadWindow, v)
        v.err = failed
        -- (One that went bare as it closed doesn't take the place of what was read.)
        if got and (got.total > 0 or not (w and w.total > 0)) then w = got; v.w = w end
    end
    -- (Known for a profession and then seen to be a class trainer's: nothing more is filed; the visit stands.)
    if w and w.trade and w.fallback then answer(v, { w.fallback }) end
    if w and w.trade then
        local profs = {}
        for prof in pairs(RS.Lists(w.services)) do profs[#profs + 1] = prof end
        answer(v, profs)
        -- (As it opens the list may still be filling, and an empty one says nothing before it has settled.)
        if ev == "settled" or ev == "update" and w.total > 0 then v.err = select(2, run(file, v, w)) or v.err
        elseif ev == "close" and not v.filed and w.total > 0 then v.err = select(2, run(file, v, w, true)) or v.err end
    end
    if ev == "settled" or ev == "close" then say(v, w) end
    if ev == "close" then
        if v.asked and not v.filed then ns:Print(RS.UnreadWords(v.npc, v.asked, (rankOf(v.asked)))) end
        RS.visit = nil
    end
    return v
end

-- The profession of the trainer window that's open, or nil: no window, or not a profession's.
function RS.Open()
    local w = RS.visit and RS.visit.w
    return w and w.trade and w.fallback or nil
end

-- The game's answers about the open trainer window (the only part here that asks the game). v: the visit, for who it is.
function RS.ReadWindow(v)
    local Safe = ns.api.Safe
    local function ask(fn, ...)   -- (nil: no such call here, or it answers nothing that can be read)
        if not fn then return nil end
        local ok, a, b = pcall(fn, ...)
        if ok then return Safe(a), Safe(b) end
    end
    local game = nil
    if IsTradeskillTrainer then game = ask(IsTradeskillTrainer) and true or false end
    local title = ns.places.TrainerProfession()
    local services, total, names = {}, 0, {}
    for i = 1, tonumber(ask(GetNumTrainerServices)) or 0 do
        local name, a, b = GetTrainerServiceInfo(i)
        name, a, b = Safe(name), Safe(a), Safe(b)
        -- Classic returns (name, rank text, category); Forever (name, category, icon).
        local category = a and STATE[a] and a or b
        if name and category and STATE[category] then
            total = total + 1
            names[total] = name
            local reqA, reqB = ask(GetTrainerServiceSkillReq, i)
            services[total] = RS.Service(name, category, (ask(GetTrainerServiceSkillLine, i)), reqA, reqB, (ask(GetTrainerServiceCost, i)), title)
        end
    end
    -- The window's own filter: with "unavailable" unticked, what you can't learn yet isn't listed;
    -- with "available" unticked, not even what you can learn now. Either way it isn't the whole list.
    local partial = ns.trainer.Hides() or nil
    local npc = v and v.npc
    local _, class = UnitClass("player")
    local w = { game = game, title = title, fallback = title, total = total, services = services, partial = partial, npc = npc, known = v and v.known,
                class = ns.trainer.IsClassTrainer(npc, names, ns:ClassSpellSet(class), ns.places:TrainersFor("class:" .. tostring(class)), false),
                skills = {} }
    RS.Judge(w)
    local profs = {}
    if type(w.fallback) == "string" then profs[w.fallback] = true end
    for _, s in ipairs(services) do if s.profession then profs[s.profession] = true end end
    for prof in pairs(profs) do
        local rank, max = rankOf(prof)
        if rank then w.skills[prof] = { rank = rank, max = max } end
    end
    return w
end

local function who()
    local npc = ns.api.Safe(UnitName("npc"))
    npc = type(npc) == "string" and npc or nil
    local spot = npc and ns.db.places and ns.db.places[npc]
    return { npc = npc, known = RS.KnownFor(npc, spot and spot.trains, ns.skillPlan.lastStops) }
end
ns:On("TRAINER_SHOW", function()
    RS.Visit("show", who())
    local v = RS.visit
    ns.perf.Later(0.3, function() if RS.visit == v then RS.Visit("settled") end end)
end)
ns:On("TRAINER_UPDATE", function() RS.Visit("update", not RS.visit and who() or nil) end)
ns:On("TRAINER_CLOSED", function() RS.Visit("close") end)

-------------------------------------------------------------------------------
-- The step's words
-------------------------------------------------------------------------------
RS.ASK_LONG = 76   -- letters the recipes' names may take in the step; the tooltip has the rest
-- Pure: "ask about Breakfast Omelette, Skywall Souffle, Venomous Smoothie", as many as fit, then "and 2 more".
function RS.AskWords(names, long)
    long = long or RS.ASK_LONG
    local text, n = "", 0
    for i, name in ipairs(names) do
        local next_ = i == 1 and name or text .. ", " .. name
        if i > 1 and #next_ > long then break end
        text, n = next_, i
    end
    return "ask about " .. text .. (#names > n and string.format(" and %d more", #names - n) or "")
end
