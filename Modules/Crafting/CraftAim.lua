-------------------------------------------------------------------------------
-- Flow - Crafting/CraftAim.lua
-- Past your goal: what more crafting would give, and what you aim for (0.35.720).
--
-- "When I'm leveling a skill it shows estimated, once we hit the goal it disappears but I keep making
-- stuff ... instead of it just disappearing can it explain if it makes sense to continue after the goal
-- ... or if we have the mats should it just run through our mats or let the user choose in some way?
-- Today we are maximizing what?"
--
-- Flow keeps a crafting profession at the skill that fits your level (SkillPlan.lua SP.Pace), the
-- cheapest way, and stopped there with "more would be wasted". It isn't wasted: points made now are
-- points not needed later. More only costs you when the recipe has gone grey, at your training cap,
-- or when the materials are worth more elsewhere (sold, or needed by the plan's next step).
--
-- Now each crafting profession has an aim, yours to pick (in the profession window's goal box):
--   pace   Keep pace with my level: stop at your level's skill (what Flow did before)
--   carry  Use what I carry (the default): past your level's skill, keep making from your bags while
--          a recipe still gives points, up to your training cap; never buy more for it
--   cap    Push to the cap: aim for your training cap, gathering planned for it (and buying, with its tick on)
-- (26.53.98) And one place short of an aim, "Not now: keep nothing for it" (CA.NOT). "I love this concept ... these should
-- be showing up in that menu that we were looking at earlier": the aim is the one answer to "what do I want with Cooking",
-- in this box, in every profession menu and in Flow Professions. What's saved is still two things, the aim here and
-- ProfChoice.lua's choice (asgo, fast, notnow); CA.Of says which aim the two make, CA.Set writes both.
-- (26.53.172) "Why does fishing not have the option to keep pace with my level? ... I would like fishing to do that." Fishing has
-- an aim too, from its guide's list (`aims`, the first is the default), beside its tick for the fish:
--   water  Enough for the zone I'm in (26.53.206, FishZone.lua: what its water asks; short of it, a line in Flow Improvements and an
--          optional step to fish first elsewhere; else nothing). It was "Keep up with the water", by a number for your level that had nothing to do with the zone.
--   pace   the crafts' skill for your level; cap: your training cap; notnow: no steps (the fish go by their tick still)
-- A gathering profession without a list (Herbalism, Mining, Skinning) has none.
-- Past the goal the box stays and says where you stand, what your bags still make and for how many
-- points, what that costs a point, and what else wants those materials.
-------------------------------------------------------------------------------

local _, ns = ...
local CA = {}
ns.craftAim = CA

-- fish: the tooltip for a profession that gathers and has an aim, where the craft's wouldn't be true (or what makes it).
CA.AIMS = {
    { key = "water", text = "Enough for the zone I'm in", fish = function() return ns.fishZone.Tip() end },
    { key = "pace", text = "Keep pace with my level",
      tip = "Stop at the skill that fits your level. Cheapest: more waits until your level asks for it.",
      fish = function()
          local level = ns.api.Safe(UnitLevel("player")) or 1
          return string.format("The same skill as your crafts: %d at level %d. When you're more than 10 behind, there's fishing to do on your way, never before your quests.",
              ns.api.ProfessionTarget(level), level)
      end },
    { key = "carry", text = "Use what I carry",
      tip = "Past your level's skill, keep making from what's in your bags while a recipe still gives points, up to your training cap. Nothing is bought for it." },
    { key = "cap", text = "Push to the cap",
      tip = "Aim for your training cap (Journeyman 150, Expert 225 ...): the route plans gathering for it.",
      fish = "Aim for your training cap (Journeyman 150, Expert 225 ...). There's fishing to do on your way, never before your quests." },
}
-- (Each profession's default is the first of its list: CA.List.)
CA.NOT = { key = "notnow", text = "Not now: keep nothing for it", state = "Not now",
    tip = "Its materials are sold, and it has no steps on your route, until you choose another aim.",
    fishText = "Not now: no steps for it", fish = "It has no steps on your route until you choose another aim. Your fish are kept or sold by the tick below." }
-- The aims a profession has, the default first; nil: it has none (what it gathers is kept or sold, and that's all).
CA.CRAFT = { "carry", "pace", "cap", "notnow" }
function CA.List(prof)
    if not ns.profChoice.GATHER[prof] then return CA.CRAFT end
    local g = ns:Get("profGuide", prof)
    return g and g.aims or nil
end
function CA.Has(prof, key)
    for _, k in ipairs(CA.List(prof) or {}) do if key == nil or k == key then return true end end
    return false
end

ns:OnLoad(function(db)
    db.crafting = db.crafting or {}
    db.crafting.aim = db.crafting.aim or {}
    CA.Loaded(db.crafting.aim, db.prof and db.prof.aimAt)
end)
-- (The character's own, with the rest of "crafting": Recipes.lua. A declaration of its own beside that one is what lost it
-- at every reload until 26.53.155.)

local function aims() return ns.db and ns.db.crafting and ns.db.crafting.aim or {} end
-- (26.53.155) When each aim was last set, and to what: prof.aimAt[prof] = { key, at }, saved apart from the aims. So a load
-- can tell an aim that was lost from one never chosen: the diagnostics say which, and a lost one is on the problems list, once.
-- -> the professions whose aim was gone, by name
function CA.Loaded(saved, aimAt, now)
    local lost, was = {}, {}
    for prof, key in pairs(saved or {}) do was[prof] = key end
    for prof, e in pairs(aimAt or {}) do if was[prof] ~= e.key then lost[#lost + 1] = prof end end
    table.sort(lost)
    CA.load = { was = was, at = now or time() }
    for _, prof in ipairs(lost) do
        if not aimAt[prof].lost then
            aimAt[prof].lost = true
            ns.problems.Note("saved", "crafting.aim", string.format("the aim chosen for %s wasn't there any more at a load", prof))
        end
    end
    return lost
end
-- Pure: the same, for the diagnostics. e: aimAt's; load: { was = { [prof] = key }, at }
function CA.SinceWords(prof, e, load)
    local was = load and load.was[prof]
    if not e then return "never set since 26.53.155, at the last load " .. tostring(was) end
    return string.format("set to %s %s, %s", e.key, date("%m-%d %H:%M", e.at), not load and "no load seen"
        or e.at >= load.at and "after the last load" or was == e.key and "there at the last load" or "GONE at the last load (" .. tostring(was) .. ")")
end
local function row(key)
    if key == CA.NOT.key then return CA.NOT end
    for _, x in ipairs(CA.AIMS) do if x.key == key then return x end end
end
-- Pure: the aim two saved things make. choice: asgo, fast or notnow (ProfChoice.lua); saved: pace, carry, cap or nil.
-- "Use what I carry" buys nothing, so a profession that's bought for can't be on it: that was "Level it fast", whose
-- target was as high as it goes. prof: whose (nil: a craft's).
function CA.Of(choice, saved, prof)
    if choice == "notnow" then return CA.NOT.key end
    local a = CA.Has(prof, saved or "") and saved ~= CA.NOT.key and saved or (CA.List(prof) or CA.CRAFT)[1]
    return choice == "fast" and a == "carry" and "cap" or a
end
-- The aim in use (professions mode has its own while it's on, and leaves this alone).
function CA.Get(prof) return CA.Of(ns.profChoice.Mine(prof), prof and aims()[prof], prof) end
function CA.Text(key, prof) local x = row(key); return x and (ns.profChoice.GATHER[prof or ""] and x.fishText or x.text) or key end
function CA.State(key) local x = row(key); return x and (x.state or x.text) or key end   -- (shorter, for the box)
-- Its tooltip, for this profession: with nothing to gather for it, a new aim past your bags buys.
function CA.Tip(prof, key)
    local tip = (row(key) or {}).tip
    if ns.profChoice.GATHER[prof] then
        local fish = (row(key) or {}).fish
        return type(fish) == "function" and fish() or fish
    end
    local words = (key == "pace" or key == "cap") and key ~= CA.Get(prof) and ns.profChoice.CantGather(prof)
    if words then return tip .. string.format(" You don't gather %s, so its materials are bought at the auction house.", words) end
    if key == "cap" then tip = tip .. string.format(" It buys only with \"%s\" ticked.", ns.profChoice.BUY) end
    return tip
end
-- Only the aim itself (ProfChoice.lua keeps its choice in step).
function CA.Store(prof, key)
    if not (ns.db and ns.db.crafting) then return end
    ns.db.crafting.aim = ns.db.crafting.aim or {}
    ns.db.crafting.aim[prof] = key
    local pr = ns.db.prof
    if pr then
        pr.aimAt = pr.aimAt or {}
        pr.aimAt[prof] = { key = key, at = time() }
    end
end
function CA.Set(prof, key)
    if not (prof and key and CA.Has(prof, key) and ns.db and ns.db.crafting) then return false end
    if key == CA.Get(prof) then return true end   -- (what it is already: a click on it changes nothing)
    ns.profChoice.Aimed(prof, key)
    -- The plan follows (a cap to reach adds steps; back to pace drops them).
    if ns.nav then
        ns.nav.planDirty = true
        if ns.nav.RequestCollect then pcall(ns.nav.RequestCollect, "crafting aim") elseif ns.nav.Collect then pcall(ns.nav.Collect, ns.nav) end
    end
    ns:Log("crafting", string.format("%s: aim now %s", prof, CA.Text(key, prof)))
    return true
end

-- The aim's menu rows (the goal box's button opens them): one ticked.
function CA.MenuItems(prof, after)
    local now = CA.Get(prof)
    local items = { { title = true, text = (prof or "This profession") .. ": what to aim for" } }
    for _, key in ipairs(CA.List(prof) or {}) do
        local x = row(key)
        if x ~= CA.NOT then items[#items + 1] = { text = x.text, checked = (x.key == now), tipLines = { x.text, CA.Tip(prof, x.key) },
            func = function() CA.Set(prof, x.key); if after then pcall(after) end end } end
    end
    return items
end

-- Pure: how many of the best recipe your bags make stop at the training cap.
-- n: how many the bags make; chance: a point per craft (0..1); rank, cap: the skill and its cap.
function CA.ToCap(n, chance, rank, cap)
    if not (n and n > 0 and chance and chance > 0) then return 0 end
    if not (rank and cap) or cap <= rank then return (cap and rank and cap <= rank) and 0 or n end
    return math.min(n, math.ceil((cap - rank) / chance))
end

-- Pure: what else wants this recipe's materials: { [itemID] = the other recipe } from the plan's steps.
function CA.WantedElsewhere(reagents, stops, recipe)
    local out = {}
    for _, s in ipairs(stops or {}) do
        if s.recipe and s.recipe ~= recipe and type(s.reagents) == "table" then
            for id in pairs(s.reagents) do
                if reagents and reagents[id] and not out[id] then out[id] = s.recipe end
            end
        end
    end
    return out
end

-- Pure: the goal box past (or short of) your level's skill.
--   v: { prof, rank, cap, pace, aim, best = { recipe, count, chance, diff, reagents } or nil,
--        perPoint (copper a point, nil: unpriced), elsewhere = { [itemID] = recipe }, nameOf(itemID), next = the next tier's words }
-- -> { title, sub, recipe, count, lines } (recipe nil: nothing to make)
local DIFF = { optimal = "orange", medium = "yellow", easy = "green" }
function CA.Past(v)
    local prof, rank, cap, pace = v.prof or "?", v.rank or 0, v.cap, v.pace or 0
    local out = { lines = {} }
    local ahead = rank - pace
    if ahead > 0 then out.title = string.format("%s %d: %d ahead of your level (%d)", prof, rank, ahead, pace)
    elseif ahead == 0 then out.title = string.format("%s %d: right for your level", prof, rank)
    else out.title = string.format("%s %d: your level's skill is %d", prof, rank, pace) end
    if cap and rank >= cap then
        -- (26.53.185: what to train next, and where: CraftCap.lua)
        -- (26.53.196: that on a line of its own, the whole width of the box, with "Take me there" over it)
        out.sub = string.format("At your training cap (%d): more gives no points.", cap) .. (v.next and "" or " Train for more before it can climb.")
        if v.next then out.lines[1] = string.format("Next: %s.", v.next) end
        return out
    end
    local b = v.best
    if not b then
        out.sub = "Nothing in your bags gives a point now."
        if v.aim == "cap" and cap then out.sub = out.sub .. string.format(" Flow plans the materials to reach %d.", cap) end
        return out
    end
    local n = CA.ToCap(b.count, b.chance, rank, cap)
    local pts = math.floor(n * (b.chance or 0) + 1e-9)
    out.recipe, out.count = b.recipe, n
    local what = string.format("Your bags make %d more %s: about %d point%s (%s)", n, b.recipe, pts, pts == 1 and "" or "s", DIFF[b.diff] or b.diff or "?")
    if v.aim == "pace" then
        out.sub = what .. ". Optional: your level doesn't ask for more yet."
    elseif v.aim == "cap" then
        out.sub = what .. string.format(". Aiming for %d, your training cap.", cap or 0)
    else
        out.sub = what .. ". Points made now aren't needed later."
    end
    if cap and n < b.count then
        out.lines[#out.lines + 1] = string.format("%d is your training cap: %d would pass it, so %d.", cap, b.count, n)
    end
    if v.perPoint and v.perPoint > 0 and ns.Money then
        out.lines[#out.lines + 1] = string.format("Their materials cost about %s a point (auction prices Flow has seen).", ns.Money(math.ceil(v.perPoint)))
    end
    for id, other in pairs(v.elsewhere or {}) do
        local name = v.nameOf and v.nameOf(id) or ns.itemName.Say(id)
        out.lines[#out.lines + 1] = string.format("%s also goes into %s, a step of your plan.", name, other)
    end
    out.lines[#out.lines + 1] = "Points come less often as the recipe turns yellow, then green; grey gives none."
    return out
end

-- The view for an open profession window (CraftHint.lua): nil for a profession Flow doesn't plan.
function CA.View(prof, known, nameOf)
    local SP = ns.skillPlan
    local g = prof and ns:Get("profGuide", prof)
    if not (SP and g and g.kind == "craft") then return nil end
    local rank, cap = ns.api.Skill(prof)
    if type(rank) ~= "number" then return nil end
    local level = UnitLevel and ns.api.Safe(UnitLevel("player")) or 1
    local pace = SP.Pace(prof, level or 1)
    local best = SP.MakeNowSkillUps and SP.MakeNowSkillUps(known or {}, nil, ns.betterRecipe.Skipper(prof))[1] or nil
    local perPoint
    if best and SP.CheapSkillUps then
        for _, c in ipairs(SP.CheapSkillUps({ [best.recipe] = (known or {})[best.recipe] })) do
            if c.recipe == best.recipe and not c.unpriced then perPoint = c.perPoint end
        end
    end
    local elsewhere = best and CA.WantedElsewhere(best.reagents, SP.lastStops, best.recipe) or {}
    return CA.Past({ prof = prof, rank = rank, cap = (type(cap) == "number" and cap > 0) and cap or nil, pace = pace,
        next = type(cap) == "number" and cap > 0 and rank >= cap and ns.craftCap.Next(prof) or nil,
        aim = CA.Get(prof), best = best, perPoint = perPoint, elsewhere = elsewhere, nameOf = nameOf })
end

-- When the skill reaches its target while you craft: the words, by aim. carryMore: what the bags still
-- make for points (0: nothing); act: what happens to the run you made it with (CraftCap.lua CC.Act).
function CA.ReachedWords(prof, rank, aim, carryMore, act)
    if act == "stop" then return string.format("Flow: %s is %d. That's enough for now: Flow stops the crafting.", prof, rank) end
    if act == "more" then return string.format("Flow: %s is %d. That's enough for now, but the rest is wanted, so it goes on.", prof, rank) end
    if aim == "carry" and (carryMore or 0) > 0 then
        return string.format("Flow: %s is %d, right for your level. Your bags make %d more for skill: carry on, or stop (the box under the window says what it gives).",
            prof, rank, carryMore)
    end
    if aim == "cap" then return string.format("Flow: %s is %d, your training cap. Train for more.", prof, rank) end
    return string.format("Flow: %s is %d. That's enough for now, stop crafting.", prof, rank)
end
