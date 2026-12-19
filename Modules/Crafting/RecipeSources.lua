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
            local okK, known = pcall(function() return ns.recipes and ns.recipes:Known(prof) end)
            local ok, n = pcall(F.ProfTrainerRead, prof, e.rows, e.rank, H.RecipesOf(prof), okK and known or nil)
            if ok and type(n) == "number" then lacks = lacks + n end
        end
    end
    local asked = RS.AskSteps(ns.skillPlan and ns.skillPlan.lastStops, filed)
    local line = string.format("opened %s trainer %s: %d lesson(s) listed, filed %s%s%s",
        tostring(w and w.fallback or "a profession"), tostring(w and w.npc or "?"), tonumber(w and w.total) or 0,
        #(names or {}) > 0 and table.concat(names, ", ") or "none",
        lacks > 0 and string.format("; %d recipe(s) it doesn't teach kept as game facts", lacks) or "",
        #asked > 0 and ("; step " .. table.concat(asked, ", ") .. " cleared") or "")
    ns:Log("trainer", line)
    if H and H.Forget then H.Forget() end
    if ns.disposition and ns.disposition.Invalidate then pcall(ns.disposition.Invalidate, ns.disposition) end
    if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a profession trainer's list read") end
    return line
end

-- The game's answers about the open trainer window (the only part here that asks the game).
function RS.ReadWindow()
    if not (GetNumTrainerServices and GetTrainerServiceInfo and IsTradeskillTrainer and IsTradeskillTrainer()) then return nil end
    local okP, fallback = pcall(function() return ns.places and ns.places.TrainerProfession and ns.places.TrainerProfession() end)
    if not okP then fallback = nil end
    local services, total = {}, 0
    for i = 1, GetNumTrainerServices() do
        local name, a, b = GetTrainerServiceInfo(i)
        -- Classic returns (name, rank text, category); Forever (name, category, icon).
        local category = STATE[a] and a or b
        if name and STATE[category] then
            total = total + 1
            local okL, line = pcall(function() return GetTrainerServiceSkillLine and GetTrainerServiceSkillLine(i) end)
            local okS, reqA, reqB = pcall(function() if GetTrainerServiceSkillReq then return GetTrainerServiceSkillReq(i) end end)
            local okC, cost = pcall(function() return GetTrainerServiceCost and GetTrainerServiceCost(i) end)
            services[#services + 1] = RS.Service(name, category, okL and line or nil, okS and reqA or nil, okS and reqB or nil,
                okC and cost or nil, fallback)
        end
    end
    -- The window's own filter: with "unavailable" unticked, what you can't learn yet isn't listed;
    -- with "available" unticked, not even what you can learn now. Either way it isn't the whole list.
    local partial, filter
    if GetTrainerServiceTypeFilter then
        for _, kind in ipairs({ "unavailable", "available" }) do
            local okF, shown = pcall(GetTrainerServiceTypeFilter, kind)
            if okF and shown == false then partial = true end
        end
        filter = partial and "hides some lessons" or "shows all"
    end
    local npc = ns.api and ns.api.Safe and ns.api.Safe(UnitName("npc")) or nil
    npc = type(npc) == "string" and npc or nil
    local w = { trade = true, total = total, services = services, partial = partial, fallback = fallback, npc = npc,
                skills = {}, filter = filter }
    local profs = {}
    if type(fallback) == "string" then profs[fallback] = true end
    for _, s in ipairs(services) do if s.profession then profs[s.profession] = true end end
    for prof in pairs(profs) do
        if ns.api and ns.api.Skill then
            local rank, max, unsure = ns.api.Skill(prof)
            if type(rank) == "number" and not unsure then w.skills[prof] = { rank = rank, max = max } end
        end
    end
    return w
end

-- Keep what an open profession trainer teaches.
--   settled: the read a moment after the window opened (TRAINER_SHOW). A TRAINER_UPDATE can come
--   while the list is still filling, so an empty window is filed only from the settled read.
local function record(settled)
    local w = RS.ReadWindow()
    if not w then return end
    if w.total == 0 and not settled then return end
    local filed, names = RS.Take(w, time())
    RS.last = string.format("%s: %d lesson(s) listed, filed %s; calls: skill line %s, skill asked %s, filter %s; the trainer's profession by its title: %s",
        tostring(w.npc or "?"), w.total, #names > 0 and table.concat(names, ", ") or "none",
        GetTrainerServiceSkillLine and "yes" or "no", GetTrainerServiceSkillReq and "yes" or "no",
        tostring(w.filter or "no call"), tostring(w.fallback))
    if ns.problems and ns.problems.Note then
        if w.total > 0 and next(RS.Lists(w.services)) == nil then
            pcall(ns.problems.Note, "trainerList", "RecipeSources.lua",
                string.format("a profession trainer listed %d lesson(s) and Flow could file none under a profession", w.total))
        elseif w.total == 0 and not w.fallback then
            -- (Nothing to file it under: the step stays until the title can be read.)
            pcall(ns.problems.Note, "trainerList", "RecipeSources.lua",
                "a profession trainer's window listed nothing and Flow couldn't tell its profession from its title")
        end
    end
    RS.Filed(filed, names, w)
end

ns:On("TRAINER_SHOW", function()
    C_Timer.After(0.3, function() pcall(record, true) end)
end)
ns:On("TRAINER_UPDATE", function() pcall(record, false) end)
