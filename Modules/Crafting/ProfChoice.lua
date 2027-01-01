-- What to do with each profession (0.35.1025; as ticks since 26.53.95).
--
-- (26.53.95) "Herbalism just levels as I go. I mean, I'm just gathering, right? That's why this menu item doesn't make
-- sense ... it's almost like this should just be a check mark ... should we buy the mats or just gather the mats? And if
-- the user doesn't have the gathering thing, then it's not even really an option." So the menus have ticks (PC.Ticks):
--   a gathering profession   one tick a craft that uses what it brings: "Keep herbs for Alchemy". Nothing else.
--   a craft                  its aim, and "Buy what's missing at the auction house"
-- (26.53.172) Fishing has both an aim and its ticks: how high to take it is one thing, what becomes of the fish another.
-- (26.53.98) "I love this concept of use what I carry, keep pace with my level, push to the cap ... these should be showing
-- up in that menu ... what am I aiming at?" A craft's aim (CraftAim.lua, CA.AIMS) and "Not now" stand where "Level it" was:
-- two answers to one question were saved, and only one was shown in each place.
-- They're another way to say the same saved choice, asgo, fast or notnow, below. What's kept always went by the craft's
-- choice, so "Keep herbs for Alchemy" IS Alchemy's choice (PC.Tied); only a craft that lives on something else too has a
-- note of its own (PC.SIDE, ns.db.prof.sellFrom: fish sold while Cooking goes on with meat).
--
-- "I toggled off alchemy and checked 'sell all' in Flow Settings: those shouldn't be two check
-- marks: a user could check both, or none. You either sell everything or keep it for alchemy: it's
-- one choice." And: "a user who took a new profession at 60 with a ton of gold wants exactly that:
-- always be told what to buy ... just get me levelled." A contributor had turned off being told to
-- buy at the auction house; both ways are wanted, so each is a choice:
--
--   Level it as I go    its materials are kept, gathered on the route; nothing is bought at the
--                       auction house for it (the contributor's way).
--   Level it fast       buy what's needed at the auction house: route steps to buy the cheapest
--                       path's materials (and recipes), each with its price so the route waits
--                       until you can pay; Flow Auctions' Buy view lists them. Crafting only.
--   Not now             sell its materials: nothing kept for it, no steps for it, its skill plan
--                       paused. (Its gathering partner's steps stay since 26.53.95: what's gathered is sold.)
--
-- Saved per character in ns.db.prof.choice[profession]. Until you choose, it's read from the old
-- ticks (PC.Migrate): Flow Professions' "sell all" beside a gathering profession and "keep for"
-- beside its crafts, and whether the profession is in your plan.
-- Where you choose: Flow Professions, the button on each profession's row (where you decide which
-- professions you take), and the route's profession menu (right-click the arrow), the same choice.

local _, ns = ...
local PC = {}
ns.profChoice = PC

PC.ASGO, PC.FAST, PC.NOTNOW = "asgo", "fast", "notnow"
PC.GATHER = { Mining = true, Herbalism = true, Skinning = true, Fishing = true }
-- The ticks' words, the same wherever they show (menus, Flow Professions' buttons, professions mode).
PC.AIM = "Aim"
PC.BUY = "Buy what's missing at the auction house"
PC.SOLD = "Not kept: Flow Seller sells it or lists it."
PC.NO_STEPS = "No steps for it: tick it in Flow Professions"
PC.NO_STEPS_TIP = "It has no steps on your route. Click: Flow Professions."
PC.WHAT = { Mining = "ore", Herbalism = "herbs", Skinning = "leather", Fishing = "fish" }
PC.CARRY_TIP = "\"Use what I carry\" buys nothing. Choose \"Keep pace\" or \"Push to the cap\" to have it bought."
PC.MODE_TIP = "Professions mode is raising it to 300 now. This is its aim after that."
PC.BUY_TIP = "On: what you're short of is bought there, as steps with their price (each waits until you can pay). Off: only what you gather or loot."
-- Crafting partners of each gathering profession (Professions.lua's CRAFTS_FOR itself, 26.51.37), and back.
PC.CRAFTS_FOR = ns.professions.CRAFTS_FOR
PC.GATHER_FOR = {}
for g, list in pairs(PC.CRAFTS_FOR) do
    for _, c in ipairs(list) do
        PC.GATHER_FOR[c] = PC.GATHER_FOR[c] or {}
        table.insert(PC.GATHER_FOR[c], g)
    end
end
-- (26.53.95) Crafts that take much of what's gathered and live on something else as well, offered once you have the
-- craft. Counted in Learned/Recipes.lua on 30 Dec 2026: leather is in 87 recipes of Blacksmithing (544 of
-- Leatherworking), fish in 28 of Cooking and 4 of Alchemy (the oils). None of Alchemy's takes anything skinned. Not
-- offered, a handful of recipes each: herbs for Enchanting (13), Blacksmithing (8), Cooking (8) and First Aid (6), ore for
-- Alchemy (6) and Enchanting (5). Those are kept with the craft, as they were.
PC.SIDE = { Skinning = { "Blacksmithing" }, Fishing = { "Cooking", "Alchemy" } }
-- One you can keep for before you have the craft: its first points take it (a craft you don't have keeps only that much).
PC.LATER = { Fishing = { Cooking = true } }
-- Is a gathering profession's tick for a craft the craft's own choice?
function PC.Tied(gatherer, craft)
    for _, c in ipairs(PC.CRAFTS_FOR[gatherer] or {}) do if c == craft then return true end end
    return false
end
-- Every raw fish a recipe takes: their item class is only "cooking", as meat's is.
PC.FISH = {}
for _, id in ipairs({ 4603, 6289, 6291, 6303, 6308, 6317, 6358, 6359, 6361, 6362, 6522, 8365, 13422, 13754, 13755, 13756, 13757,
    13758, 13759, 13760, 13888, 13889, 13890, 13893, 21071, 21153 }) do PC.FISH[id] = true end
local BY_KIND = { [6] = "Skinning", [7] = "Mining", [9] = "Herbalism" }   -- (trade goods' kinds: leather, metal and stone, herbs)
-- Pure: which gathering profession brings an item ({ id, classID, subclassID }), or nil.
function PC.GatheredBy(i)
    if PC.FISH[i.id] then return "Fishing" end
    return i.classID == 7 and BY_KIND[i.subclassID] or nil
end

-- Pure: the choices a profession has. Gathering can't be bought up: two.
function PC.Choices(prof)
    if PC.GATHER[prof] then return { PC.ASGO, PC.NOTNOW } end
    return { PC.ASGO, PC.FAST, PC.NOTNOW }
end

-- Pure: the choice the old ticks meant.
--   old = { has, planned, keepFor, gold = { [gatherer] = true } }
-- Gathering: "sell all" ticked -> Not now. Crafting you don't have and haven't planned: kept for
-- later ("keep for" ticked) -> As I go, else Not now (nothing was kept for it). Crafting you have
-- but left out of your plan, with its gathering partner on "sell all" (the maintainer's Alchemy
-- unticked and Herbalism sell all) -> Not now. Anything else -> As I go. Nothing old meant "Fast":
-- buying for a profession was never a choice of its own (the Crafting Plan's buy steps followed
-- "Profession steps" on the route), so Fast comes only from choosing it.
function PC.Migrate(prof, old)
    old = old or {}
    local gold = old.gold or {}
    if PC.GATHER[prof] then return gold[prof] and PC.NOTNOW or PC.ASGO end
    if not old.has and not old.planned then return old.keepFor and PC.ASGO or PC.NOTNOW end
    if not old.planned and not old.keepFor then
        for _, g in ipairs(PC.GATHER_FOR[prof] or {}) do
            if gold[g] then return PC.NOTNOW end
        end
    end
    return PC.ASGO
end

local function db() return ns.db and ns.db.prof end
local function planned(prof)
    for _, p in ipairs(ns:ProfessionPlan() or {}) do if p.name == prof then return true end end
    return false
end
local function has(prof) return ns.api and ns.api.Skill and ns.api.Skill(prof) ~= nil or false end

-- What the old ticks say, read from the saved data.
function PC.Old(prof)
    local pr = db() or {}
    local keep = pr.keepFor or {}
    return { has = has(prof), planned = planned(prof), keepFor = keep[prof] == true or pr.later == prof, gold = pr.gold or {} }
end

-- The choice in use.
-- (26.52.3) A profession professions mode is raising now (ProfFocus.lua) goes by the mode's own
-- "Buy what it needs", and its materials are kept, whatever you chose here; your choice is back after.
function PC.Of(prof)
    local PF = ns.profFocus
    return PF and PF.Choice(prof) or PC.Mine(prof)
end
-- Your own, professions mode or not.
function PC.Mine(prof)
    local pr = db()
    local saved = pr and pr.choice and pr.choice[prof]
    if saved == PC.ASGO or saved == PC.FAST or saved == PC.NOTNOW then return saved end
    if saved ~= nil then return PC.ASGO end
    local ok, m = pcall(PC.Migrate, prof, PC.Old(prof))
    return ok and m or PC.ASGO
end
function PC.Saved(prof) local pr = db(); return pr and pr.choice and pr.choice[prof] or nil end
-- (26.53.98) Once a character: "Level it fast" went for 300 whatever the aim beside it said, so that's its aim now. From
-- then on "Keep pace" with the buying tick on is a choice of its own: bought up to your level's skill.
-- (26.53.155) A "Keep pace" that's saved stays: until then no aim lived through a reload, so it was picked just before this one.
-- Pure. choices, aims: { [prof] = saved }; the aims are changed.
function PC.CarryAims(choices, aims)
    for prof, m in pairs(choices or {}) do if m == PC.FAST and aims[prof] ~= "pace" then aims[prof] = "cap" end end
end
ns:OnLoad(function(saved)
    if saved.prof.aimed then return end
    PC.CarryAims(saved.prof.choice, saved.crafting.aim)
    saved.prof.aimed = true
end)
function PC.IsFast(prof) return PC.Of(prof) == PC.FAST end
function PC.IsNotNow(prof) return PC.Of(prof) == PC.NOTNOW end
-- Any profession on Fast? (names: a list to look in; nil: every profession of yours)
function PC.AnyFast(names)
    if names then
        for _, n in ipairs(names) do if PC.IsFast(n) then return true end end
        return false
    end
    local PF = ns.profFocus
    if PF and PF.On() then return PF.Buying() end
    local pr = db()
    for _, m in pairs(pr and pr.choice or {}) do if m == PC.FAST then return true end end
    return false
end

-- Pure: who else a choice moves, so the two can't contradict.
--   prof, mode; inPlay(name) -> do you have it, plan it or keep for it; mine(name) -> do you have it
--   -> { [name] = mode } for the partners to change
-- (26.53.95) A craft on Not now no longer takes its gathering profession's steps away ("for herbalism, I'm just leveling
-- as I go no matter what"), and keeping herbs for a craft you don't have doesn't bring back steps you had off.
function PC.Partners(prof, mode, inPlay, current, mine)
    local out = {}
    if PC.GATHER[prof] then
        -- Selling all you gather leaves nothing for its crafts: they're Not now too.
        if mode == PC.NOTNOW then
            for _, c in ipairs(PC.CRAFTS_FOR[prof] or {}) do
                if inPlay(c) and current(c) ~= PC.NOTNOW then out[c] = PC.NOTNOW end
            end
        end
        return out
    end
    if mode ~= PC.NOTNOW and mine(prof) then
        -- A craft you level gathers for itself.
        for _, g in ipairs(PC.GATHER_FOR[prof] or {}) do if current(g) == PC.NOTNOW then out[g] = PC.ASGO end end
    end
    return out
end

-- The last count of what a choice of Not now sold (for its line): { [prof] = { n, worth } }.
PC.sold = {}

-- Materials kept for one profession alone, and what they'd fetch (copper).
function PC.KeptCount(prof)
    local MT = ns.materials
    if not (MT and MT.Holdings) then return 0, 0 end
    local ok, holdings = pcall(MT.Holdings)
    if not ok or type(holdings) ~= "table" then return 0, 0 end
    local n, worth = 0, 0
    for _, m in pairs(holdings) do
        local why = m.why or ""
        local _, uses = why:gsub("for [%a ]+:", "")
        if uses == 1 and why:find("for " .. prof .. ":", 1, true) then
            local hold = (m.bags or 0) + (m.bank or 0)
            local kept = m.keep and math.min(hold, m.keep) or hold
            n = n + kept
            worth = worth + kept * (m.each or 0)
        end
    end
    return n, worth
end

function PC.Set(prof, mode)
    local pr = db()
    if not (pr and prof) then return false end
    local okMode = false
    for _, m in ipairs(PC.Choices(prof)) do if m == mode then okMode = true end end
    if not okMode then return false end
    -- What it kept, counted before it stops keeping it.
    if mode == PC.NOTNOW then
        local okC, n, worth = pcall(PC.KeptCount, prof)
        PC.sold[prof] = okC and { n = n or 0, worth = worth or 0 } or nil
    end
    local function apply(name, m)
        pr.choice = pr.choice or {}
        pr.choice[name] = m
        -- The old fields follow, for what still reads them.
        if PC.CRAFTS_FOR[name] then
            pr.gold = pr.gold or {}
            pr.gold[name] = (m == PC.NOTNOW) or nil
        end
        if not PC.GATHER[name] and not has(name) and not planned(name) then
            pr.keepFor = pr.keepFor or {}
            pr.keepFor[name] = (m ~= PC.NOTNOW) or nil
        end
    end
    local moves = PC.Partners(prof, mode,
        function(n) return has(n) or planned(n) or PC.Of(n) ~= PC.NOTNOW end, PC.Of, has)
    apply(prof, mode)
    if mode == PC.FAST then ns.craftAim.Store(prof, ns.craftAim.Get(prof)) end   -- (never "Use what I carry", which buys nothing)
    if pr.mustBuy then pr.mustBuy[prof] = nil end
    for name, m in pairs(moves) do apply(name, m) end
    -- Fast puts its steps on the route ("I want professions on my route").
    if mode == PC.FAST and ns.nav and ns.nav.Includes and not ns.nav:Includes("professions") then
        pcall(ns.nav.SetKind, ns.nav, "professions", true)
    end
    if ns.professions and ns.professions.Changed then ns.professions.Changed() end
    PC.Shown()
    PC.Refresh()
    return true, moves
end
-- Every place on the screen that says it, at once: Flow Professions' buttons and the goal box.
function PC.Shown()
    if PC.ForgetPlans then PC.ForgetPlans() end
    if ns.professions then ns.professions:FillChoices() end
    local H = ns.craftHint
    if H and H.Refresh then pcall(H.Refresh, H) end
end
-- An aim was picked for a craft (CraftAim.lua, CA.Set): the choice that goes with it.
--   Not now -> notnow. Use what I carry -> nothing bought. The others keep the buying as it is; with no gathering
--   profession for a craft of yours they start it (PC.CantGather: their tooltips and the line under them say so first),
--   and so they do when nothing was chosen for it yet and "Buy what my route needs" is on.
function PC.Aimed(prof, key)
    if key == PC.NOTNOW then return PC.Set(prof, PC.NOTNOW) end
    local was, alone = PC.Mine(prof), PC.CantGather(prof) ~= nil
    -- (26.53.189: nothing chosen about its buying yet: as "Buy what my route needs" is.)
    local follows = not PC.GATHER[prof] and PC.Saved(prof) == nil and ns.questBuy.On()
    ns.craftAim.Store(prof, key)
    local want = key ~= "carry" and (was == PC.FAST or alone or follows) and PC.FAST or PC.ASGO
    if want == was then PC.Shown() return true end
    PC.Set(prof, want)
    if want == PC.FAST then
        db().mustBuy = db().mustBuy or {}
        db().mustBuy[prof] = true
        PC.Shown()
    end
    return true
end
-- The route is worked out again (a test stands in for it).
function PC.Refresh()
    if ns.nav and ns.nav.Ticked then ns.nav.Ticked("a profession chosen") end
end

-- Pure: the line that says what a choice does now.
--   n, worth: materials kept for it alone (Not now: those sold); plan: Fast's { total, buys } (nil: none yet);
--   have: your gold (copper; nil: not known)
-- (0.35.1040) Fast says whether you can pay: "you have 3g: 1g 20s short; the route waits for it".
-- aim: its aim (CraftAim.lua)
function PC.EffectText(prof, mode, n, worth, money, plan, have, aim)
    money = money or ns.Money
    local lead = prof .. ": " .. ns.craftAim.Text(ns.craftAim.Of(mode, aim)):gsub("^%u", string.lower)
    if mode == PC.NOTNOW then
        if (n or 0) > 0 then
            return string.format("%s: not now: %d material%s will be sold%s. No steps for it until you choose another aim.", prof, n, n == 1 and "" or "s",
                (worth or 0) > 0 and (", worth about " .. tostring(money(worth))) or "")
        end
        return string.format("%s: not now: nothing is kept for it, and no steps for it until you choose another aim.", prof)
    elseif mode == PC.FAST then
        if plan and (plan.total or 0) > 0 then
            return string.format("%s, buying what's missing: about %s at the auction house to reach %d (%d thing%s to buy), on your route%s.", lead,
                tostring(money(plan.total)), plan.target or 0, plan.buys or 0, (plan.buys or 0) == 1 and "" or "s",
                PC.GoldNote(plan.total, have, money))
        end
        return lead .. ". What it's missing is bought at the auction house, as steps on your route."
    end
    return lead .. ". Its materials are kept; nothing is bought for it."
end
-- Pure: the same for a gathering profession. kept: the crafts it's kept for; off: it has no steps; aim: its own, if it has any
function PC.GatherText(prof, kept, off, aim)
    local what = PC.WHAT[prof] or "what you gather"
    local lead = aim and (aim == PC.NOTNOW and "not now" or ns.craftAim.Text(aim, prof):gsub("^%u", string.lower)) .. ". " or ""
    if aim then what = what:gsub("^%l", string.upper) end
    return prof .. ": " .. lead .. (#kept > 0 and string.format("%s kept for %s; the rest is sold.", what, table.concat(kept, " and "))
        or string.format("%s not kept: Flow Seller sells it or lists it.", what)) .. (off and (aim and " No steps for it until you choose another aim." or " No steps for it.") or "")
end

-- Pure (0.35.1040): the gold check, after a plan's cost. "" when your gold isn't known.
function PC.GoldNote(total, have, money)
    if type(have) ~= "number" or type(total) ~= "number" then return "" end
    money = money or ns.Money
    if have >= total then return string.format("; you have %s", tostring(money(have))) end
    return string.format("; you have %s: %s short, so each buy waits until you can pay it", tostring(money(have)), tostring(money(total - have)))
end

-- (0.35.1040) What Not now sells, counted now: materials you hold (bags and bank) that the profession's
-- recipes or levelling guide take and that Flow no longer keeps. After a reload the count taken when you
-- chose (PC.sold) is gone; this is what the line says then.
function PC.SellCount(prof)
    local MT, R = ns.materials, ns.reagents
    if not (MT and MT.Holdings) then return 0, 0 end
    local ok, holdings = pcall(MT.Holdings)
    if not ok or type(holdings) ~= "table" then return 0, 0 end
    local guide = ns:Get("profGuide", prof)
    local n, worth = 0, 0
    for id, m in pairs(holdings) do
        local uses = R and R.UsedBy and select(2, pcall(R.UsedBy, R, id))
        local used = type(uses) == "table" and uses[prof] ~= nil
        if not used then
            for _, step in ipairs(guide and guide.steps or {}) do
                if step.mats and step.mats[id] then used = true break end
            end
        end
        if used and m.action ~= nil then
            local hold = (m.bags or 0) + (m.bank or 0)
            n = n + hold
            worth = worth + hold * (m.each or 0)
        end
    end
    return n, worth
end

-- The line for a profession now.
function PC.Effect(prof)
    local mode = PC.Of(prof)
    if PC.GATHER[prof] then return PC.GatherText(prof, PC.KeptFor(prof), mode == PC.NOTNOW, ns.craftAim.Has(prof) and ns.craftAim.Get(prof) or nil) end
    local n, worth = 0, 0
    if mode == PC.NOTNOW then
        local s = PC.sold[prof]
        if s then n, worth = s.n, s.worth
        else
            local okS, sn, sw = pcall(PC.SellCount, prof)
            if okS then n, worth = sn or 0, sw or 0 end
        end
    end
    local plan = mode == PC.FAST and PC.FastPlan and select(2, pcall(PC.FastPlan, prof)) or nil
    return PC.EffectText(prof, mode, n, worth, ns.auction and ns.auction.Money or nil, type(plan) == "table" and plan or nil,
        GetMoney and GetMoney() or nil, ns.craftAim.Get(prof))
end

-- Pure: the plan without professions you chose Not now for.
function PC.Active(plan, of)
    local out = {}
    for _, p in ipairs(plan or {}) do
        if (of or PC.Of)(p.name) ~= PC.NOTNOW then out[#out + 1] = p end
    end
    return out
end

-------------------------------------------------------------------------------
-- The ticks (26.53.95): one maker for every place that asks
-------------------------------------------------------------------------------
-- Is there a way to gather for a craft? Cloth and meat are looted, and dust comes from what you disenchant yourself: always.
--   q.has(name): do you have it
function PC.Gathers(craft, q)
    local list = PC.GATHER_FOR[craft]
    if not list then return true end
    for _, g in ipairs(list) do if q.has(g) then return true end end
    return false
end
-- What the ticks go by, as it is now.
local function picked(prof) local PF = ns.profFocus; return PF ~= nil and PF.Picked(prof) end
local NOW = { of = PC.Of, aim = function(prof) return ns.craftAim.Get(prof) end, has = has, mode = picked, planned = planned,
    sold = function(g, craft) local s = db() and db().sellFrom; return s ~= nil and s[g] ~= nil and s[g][craft] == true end,
    must = function(prof) local m = db() and db().mustBuy; return m ~= nil and m[prof] == true end }

-- Pure: a profession's rows, always the same ones in the same order.
--   q: { of(prof) -> the choice, aim(prof), has(prof), sold(gatherer, craft), must(prof), mode(prof): professions mode is raising it,
--        planned(prof): it's in your plan (nil: taken as so) }
--   -> { { id, text, on (nil: only words), radio, aim, off = greyed, gone = not shown now, tip, craft } }
-- must: choosing the aim itself started the buying, because there's no gathering profession for it. Then buying isn't a tick,
-- only a line. A choice made before keeps its tick, with the line beside it: nobody's gold is spent without them seeing it.
function PC.Ticks(prof, q)
    q = q or NOW
    local out = {}
    local aim, mode = q.aim(prof), q.mode(prof)
    for _, key in ipairs(ns.craftAim.List(prof) or {}) do
        out[#out + 1] = { id = "aim:" .. key, aim = key, radio = true, on = key == aim, off = mode, text = ns.craftAim.Text(key, prof),
            tip = mode and PC.MODE_TIP or ns.craftAim.Tip(prof, key) }
    end
    if PC.GATHER[prof] then
        local what, aims = PC.WHAT[prof], #out > 0
        local function add(craft, side)
            local mine = q.has(craft)
            if side and not mine and not (PC.LATER[prof] and PC.LATER[prof][craft]) then return end
            local kept, own = q.of(craft) ~= PC.NOTNOW, side and mine
            local tip
            if not mine then tip = string.format("You don't have %s yet: only what its first points take is kept, the rest is sold.", craft)
            elseif own then tip = string.format("Off: %s is sold, and %s goes on with the rest of its materials.", what, craft)
            else tip = string.format("Off is \"Not now\" as %s's aim: nothing is kept for it, and it has no steps.", craft) end
            if own and not kept then tip = string.format("%s's aim is \"Not now\", so nothing is kept for it.", craft) end
            if q.mode(craft) then tip = "Professions mode is raising " .. craft .. " now: its materials are kept." end
            out[#out + 1] = { id = "keep:" .. craft, craft = craft, side = own, tip = tip, off = q.mode(craft) or own and not kept or false,
                on = kept and not (own and not q.mode(craft) and q.sold(prof, craft)),
                text = string.format("Keep %s for %s%s", what, craft, mine and "" or " (for later)") }
        end
        for _, craft in ipairs(PC.CRAFTS_FOR[prof] or {}) do add(craft, false) end
        for _, craft in ipairs(PC.SIDE[prof] or {}) do add(craft, true) end
        out[#out + 1] = { id = "sold", text = PC.SOLD }
        -- (One with an aim says "Not now" there. An aim does nothing for a profession that isn't in your plan: that's said.)
        local steps = q.of(prof) ~= PC.NOTNOW
        if aims then steps = not steps or mode or not q.planned or q.planned(prof) end
        out[#out + 1] = { id = "nosteps", text = PC.NO_STEPS, gone = steps and true or false, tip = PC.NO_STEPS_TIP }
        return out
    end
    local buy = q.of(prof) == PC.FAST
    local buys = mode or aim == "pace" or aim == "cap"   -- (the aims that can)
    local words = PC.CantGather(prof, q)
    out[#out + 1] = { id = "buy", text = PC.BUY, on = buy, off = not buys, tip = aim == "carry" and not mode and PC.CARRY_TIP or PC.BUY_TIP,
        gone = words ~= nil and not mode and (not buys or buy and q.must(prof)) }
    out[#out + 1] = { id = "nogather", gone = not words, text = not words and ""
        or not buys and string.format("You don't gather %s: to keep pace or reach the cap, they're bought.", words)
        or not buy and string.format("You don't gather %s: without buying, only what you loot is used.", words)
        or string.format("You don't gather %s, so its materials are bought.", words) }
    return out
end
-- What a craft of yours needs and nothing of yours gathers ("herbs"), or nil.
function PC.CantGather(prof, q)
    q = q or NOW
    return not PC.GATHER[prof] and q.has(prof) and not PC.Gathers(prof, q) and PC.WHAT[PC.GATHER_FOR[prof][1]] or nil
end
local function tick(prof, id)
    for _, r in ipairs(PC.Ticks(prof)) do if r.id == id then return r end end
end
-- The crafts what you gather is kept for now.
function PC.KeptFor(prof)
    local out = {}
    for _, r in ipairs(PC.Ticks(prof)) do if r.craft and r.on then out[#out + 1] = r.craft end end
    return out
end

-- Fish sold while Cooking goes on: which gathering profession's things aren't kept for this craft (Disposition.lua).
-- -> the gathering profession that brings this item and whose tick for the craft is off, or nil
function PC.SoldFrom(craft, i)
    local s = db() and db().sellFrom
    if not s then return nil end
    local g = PC.GatheredBy(i)
    return g and s[g] and s[g][craft] and not picked(craft) and g or nil
end
function PC.SoldWhy(g, craft) return string.format("%s takes it, but \"Keep %s for %s\" is off", craft, PC.WHAT[g], craft) end
function PC.SetSoldFrom(g, craft, on)
    local pr = db()
    if not pr then return end
    pr.sellFrom = pr.sellFrom or {}
    pr.sellFrom[g] = pr.sellFrom[g] or {}
    pr.sellFrom[g][craft] = on and true or nil
    if not next(pr.sellFrom[g]) then pr.sellFrom[g] = nil end
    if not next(pr.sellFrom) then pr.sellFrom = nil end
    if ns.professions and ns.professions.Changed then ns.professions.Changed() end
    PC.Refresh()
end
-- A click on a row.
function PC.Toggle(prof, id)
    local r = tick(prof, id)
    if not r then return end
    if id == "nosteps" then ns.professions:Open() return end
    if r.on == nil or r.off then return end
    if r.side then PC.SetSoldFrom(prof, r.craft, r.on)
    elseif r.aim then ns.craftAim.Set(prof, r.aim)
    elseif r.craft then PC.Set(r.craft, r.on and PC.NOTNOW or PC.ASGO)
    elseif id == "buy" then
        if picked(prof) then ns.profFocus.SetBuy(not r.on) else PC.Set(prof, r.on and PC.ASGO or PC.FAST) end
    end
end

-- A profession's rows for a menu: "Focus on ..." (ProfFocus.lua), then its ticks. after(prof): a row was clicked.
function PC.MenuItems(prof, after)
    local focus = ns.profFocus.OnlyItem(prof)
    focus.indent = true
    local items = { focus }
    for i, first in ipairs(PC.Ticks(prof)) do
        if first.aim and i == 1 then items[#items + 1] = { text = PC.AIM, disabled = true, caption = true, indent = true } end
        local link = first.id == "nosteps"
        -- (26.53.209: an aim is a choice under "Aim", so it stands a step further in than that word and the ticks.)
        local it = { tick = first.id, stay = not link, minor = true, indent = first.aim and ns.menu.INDENT_2 or true, radio = first.radio }
        function it.refresh(row)
            local r = PC.Ticks(prof)[i]
            row.text, row.tip, row.checked, row.gone = r.text, r.tip, r.on, r.gone or false
            row.disabled = r.off or r.on == nil and not link or nil
        end
        function it.func()
            PC.Toggle(prof, first.id)
            if after and not link then after(prof) end
        end
        it.refresh(it)
        items[#items + 1] = it
    end
    return items
end
-- The aim, or what's kept, in a word or two, for a button.
PC.WORD = { water = "Zone", carry = "Carry", pace = "Pace", cap = "Cap", notnow = "Not now" }
function PC.Short(prof)
    if ns.craftAim.Has(prof) then
        return PC.WORD[ns.craftAim.Get(prof)] .. (PC.Mine(prof) == PC.FAST and ", buy" or "")
    end
    local n, on = 0, #PC.KeptFor(prof)
    for _, r in ipairs(PC.Ticks(prof)) do if r.craft then n = n + 1 end end
    return on == 0 and "Sold" or on == n and "Kept" or "Part kept"
end

-- The professions with a choice, for the diagnostics and /flow profchoice: yours and your plan's, then the crafts your
-- gathering feeds. (The menus offer only the ones you have: a craft you don't is a tick on its gathering profession.)
function PC.Names()
    local seen, out = {}, {}
    local function add(n) if n and not seen[n] then seen[n] = true; out[#out + 1] = n end end
    for _, p in ipairs((ns.api and ns.api.Professions and ns.api.Professions()) or {}) do add(p.name) end
    for _, p in ipairs(ns:ProfessionPlan() or {}) do add(p.name) end
    local n = #out
    for i = 1, n do for _, c in ipairs(PC.CRAFTS_FOR[out[i]] or {}) do add(c) end end
    return out
end

-- Each profession you have under its name (but `skip`, the one the menu is about: StepMenu.lua), a line between two of
-- them (26.53.183: one long list, where a section ended wasn't clear at a glance).
function PC.RouteMenuItems(skip)
    local items = {}
    for _, p in ipairs(ns.api.Professions()) do
        if p.name ~= skip then
            if #items > 0 then items[#items + 1] = { rule = true } end
            items[#items + 1] = { text = p.name, disabled = true, caption = true }
            for _, it in ipairs(PC.MenuItems(p.name)) do items[#items + 1] = it end
        end
    end
    return items
end

-- /flow profchoice <name> carry | pace | cap | off | buy | nobuy | plan (and the words of before: asgo, level, fast, notnow)
-- Pure: a line's word -> an aim, and the buying (true, false, nil: leave it). "fast" was the cap, bought for; "asgo"
-- after it is what it was before it: nothing bought, and no aim for the cap.
function PC.Word(a, bought)
    local function says(w) return a:find(w, 1, true) ~= nil end
    if says("nobuy") then return nil, false end
    if says("fast") then return "cap", true end
    if says("buy") then return nil, true end
    if says("not") or says("off") then return PC.NOTNOW end
    for _, k in ipairs({ "carry", "pace", "cap", "water" }) do if says(k) then return k end end
    if says("zone") then return "water" end   -- (26.53.206: what it's called now; "water" is how it's saved)
    if says("asgo") or says("as i go") or says("level") then return bought and "carry" or nil, false end
end
ns.commands.profchoice = function(arg)
    local a = (arg or ""):lower()
    for _, name in ipairs({ "Mining", "Herbalism", "Skinning", "Fishing", "Blacksmithing", "Engineering", "Alchemy",
                            "Leatherworking", "Tailoring", "Enchanting", "First Aid", "Cooking" }) do
        if a:find(name:lower(), 1, true) then
            local aim, buy = PC.Word(a:gsub(name:lower(), "", 1), PC.Mine(name) == PC.FAST)
            if PC.GATHER[name] then
                if ns.craftAim.Has(name) and aim then ns.craftAim.Set(name, aim)
                elseif aim == PC.NOTNOW or buy == false then PC.Set(name, aim == PC.NOTNOW and aim or PC.ASGO) end
            else
                if aim then ns.craftAim.Set(name, aim) end
                if buy ~= nil then PC.Set(name, buy and PC.FAST or PC.ASGO) end
            end
            if a:find("plan", 1, true) then
                local okP, plan = pcall(PC.FastPlan, name)
                local lines = okP and PC.FastLines(plan, nil, GetMoney and GetMoney() or nil) or {}
                if #lines == 0 then ns:Print(name .. ": no plan (no levelling guide, or the game isn't reporting your skill)") end
                for i, l in ipairs(lines) do if i == 1 then ns:Print(l) else print("  " .. l) end end
                return
            end
            ns:Print(PC.Effect(name))
            return
        end
    end
    for _, n in ipairs(PC.Names()) do ns:Print(PC.Effect(n)) end
    ns:Print("/flow profchoice <profession> carry | pace | cap | off | buy | nobuy | plan; fishing zone | pace | cap | off")
end

-------------------------------------------------------------------------------
-- Level it fast: the plan (0.35.1026)
-------------------------------------------------------------------------------
-- "Always be told what to buy, the optimal path, which recipes to get, and Flow guiding them through
-- getting the recipes and the levelling." No second planner: the path is the skill plan's own
-- (SP._simulate, through the Crafting Plan's CP.Plans, which on Fast aims at the cap instead of your
-- level's pace), the shopping is the Crafting Plan's (CP.Shopping, every stage for a Fast profession).
-- This adds it up: each stage in order (learn the recipe, buy what you're short of, make it), what
-- each thing costs at the cheaper of a vendor and the auction house, and the total.

-- Pure: the plan from one profession's stages.
--   p: { prof, rank, target, stages } (CP.Plans's); price(id) -> auction copper each or nil;
--   vendor(id) -> vendor copper each or nil; recipeCost(prof, stage) -> copper, where ("trainer"|"vendor"|"auction") or nil
-- -> { prof, rank, target, total, buys, unpriced, lines = { text }, rows = { { id, n, each, cost, where } } }
function PC.FastPlanOf(p, price, vendor, recipeCost, name, money)
    money = money or ns.Money
    name = name or function(id) return ns.itemName.Say(id, true) end
    local out = { prof = p.prof, rank = p.rank, target = p.target, total = 0, buys = 0, unpriced = 0, lines = {}, rows = {} }
    local by = {}
    local function cheapest(id)
        local a, v = price and price(id), vendor and vendor(id)
        a = (type(a) == "number" and a > 0) and a or nil
        v = (type(v) == "number" and v > 0) and v or nil
        if v and (not a or v <= a) then return v, "vendor" end
        if a then return a, "auction" end
        return nil
    end
    local WHERE = { vendor = "from a vendor", auction = "at the auction house", trainer = "from the trainer" }
    for _, st in ipairs(p.stages or {}) do
        if not st.known then
            local c, where = nil, nil
            if recipeCost then c, where = recipeCost(p.prof, st) end
            if not c and st.recipeItem and not st.held then c, where = cheapest(st.recipeItem) end
            if c then out.total = out.total + c end
            out.lines[#out.lines + 1] = string.format("Learn %s%s%s", tostring(st.recipe),
                where and (" " .. WHERE[where]) or st.held and " (you have the recipe)" or "", c and (" (" .. tostring(money(c)) .. ")") or "")
        end
        local parts = {}
        for _, m in ipairs(st.mats or {}) do
            if (m.short or 0) > 0 then
                local each, where = cheapest(m.id)
                local row = by[m.id]
                if not row then
                    row = { id = m.id, n = 0, each = each, where = where, cost = 0 }
                    by[m.id] = row
                    out.rows[#out.rows + 1] = row
                end
                row.n = row.n + m.short
                if each then
                    local c = math.ceil(each * m.short)
                    row.cost = row.cost + c
                    out.total = out.total + c
                    parts[#parts + 1] = string.format("%d %s %s (%s)", m.short, tostring(name(m.id)), WHERE[where], tostring(money(c)))
                else
                    out.unpriced = out.unpriced + 1
                    parts[#parts + 1] = string.format("%d %s (no price seen yet)", m.short, tostring(name(m.id)))
                end
            end
        end
        if #parts > 0 then out.lines[#out.lines + 1] = "Buy " .. table.concat(parts, ", ") end
        local span = (st.from and st.to) and string.format(" (%d to %d)", st.from, st.to) or ""
        out.lines[#out.lines + 1] = string.format("Make %d %s%s", st.crafts or 0, tostring(st.recipe), span)
    end
    out.buys = #out.rows
    return out
end

-- Pure: its words, a head line and the steps.
-- have (0.35.1040, optional): your gold, for the gold check after the cost.
function PC.FastLines(plan, money, have)
    money = money or ns.Money
    if not plan then return {} end
    local out = { string.format("%s %d to %d: about %s%s", tostring(plan.prof), plan.rank or 0, plan.target or 0,
        tostring(money(plan.total or 0)), (plan.unpriced or 0) > 0 and string.format(" and %d thing%s with no price seen yet",
            plan.unpriced, plan.unpriced == 1 and "" or "s") or "") .. PC.GoldNote(plan.total or 0, have, money) }
    for i, l in ipairs(plan.lines or {}) do out[#out + 1] = string.format("%d. %s", i, l) end
    return out
end

local fastCache = {}
-- The plan now, for a profession of yours (nil: no guide, or Flow can't tell your skill). Kept for 10 s.
function PC.FastPlan(prof)
    local now = GetTime and GetTime() or 0
    local c = fastCache[prof]
    if c and now - c.at < 10 then return c.plan end
    local CP = ns.craftPlan
    if not (CP and CP.Plans) then return nil end
    local plan
    for _, p in ipairs(CP.Plans() or {}) do
        if p.prof == prof and p.stages then
            local AH = ns.auction
            local RS = ns.recipeSources
            plan = PC.FastPlanOf(p, ns.buyWays.Prices(),
                function(id)
                    local src = ns:Get("itemSource", id)
                    return type(src) == "table" and src.vendor and src.price or nil
                end,
                function(pr, st)
                    local row = RS and RS.Row and RS.Row(pr, st.recipe, ns.db and ns.db.recipeSources)
                    if row and row.cost and not st.recipeItem then return row.cost, "trainer" end
                    return nil
                end,
                function(id)
                    local ok, n = pcall(function() return ns.api.ItemInfo and ns.api.ItemInfo(id) end)
                    return ok and type(n) == "string" and n or ns.itemName.Say(id, true)
                end,
                AH and AH.Money or ns.Money)
        end
    end
    fastCache[prof] = { at = now, plan = plan }
    return plan
end
function PC.ForgetPlans() fastCache = {} end
ns:Register("nameDraw", "profession plans", PC.ForgetPlans)

-------------------------------------------------------------------------------
-- A self-test goes by the usual choices, never yours (26.53.115)
-------------------------------------------------------------------------------
-- "Fishing paces with the water, crafting with your level" failed on 31 Dec: First Aid was on "Push to the cap" with the
-- buying ticked, chosen twelve minutes after the test had passed. So nothing is chosen while a test runs: Flow's own plan
-- for your class, "Use what I carry", nothing bought, no professions mode. A test about a choice makes its own.
PC.SAVED = { "choice", "gold", "keepFor", "later", "sellFrom", "mustBuy", "focus", "plan", "chosen", "aimAt" }
ns:Register("testAside", "profession choices", { of = db, none = PC.SAVED })
ns:Register("testAside", "crafting aims", { of = function() return ns.db and ns.db.crafting end, empty = { "aim", "active" } })
ns:Register("testAside", "profession plans", { take = function() PC.ForgetPlans() end, back = function() PC.ForgetPlans() end })

-- (0.35.1040) For the diagnostics ("profession choices"): each profession's choice, whether you chose
-- it or it was read from the old ticks (and from which), what it does now, and Fast's plan head. So a
-- report like "it still keeps my herbs" can be read without asking what was ticked.
function PC.DiagLines()
    local out = {}
    local pr = db() or {}
    for _, prof in ipairs(PC.Names()) do
        local saved = pr.choice and pr.choice[prof]
        local how
        if saved then how = "chosen"
        else
            local o = PC.Old(prof)
            local gold = {}
            for g, on in pairs(o.gold or {}) do if on then gold[#gold + 1] = g end end
            table.sort(gold)
            how = string.format("from the old ticks: has %s, planned %s, keep for %s, sell all %s", tostring(o.has), tostring(o.planned),
                tostring(o.keepFor), #gold > 0 and table.concat(gold, "+") or "none")
        end
        for g, crafts in pairs(pr.sellFrom or {}) do if crafts[prof] then how = how .. ", what " .. g .. " brings sold" end end
        if pr.mustBuy and pr.mustBuy[prof] then how = how .. ", buying came with the aim" end
        if ns.craftAim.Has(prof) then
            local CA = ns.craftAim
            how = how .. ", aim " .. PC.WORD[CA.Get(prof)]:lower() .. " (saved " .. tostring(ns.db.crafting.aim[prof]) .. "; " .. CA.SinceWords(prof, (pr.aimAt or {})[prof], CA.load) .. ")"
        end
        local okE, effect = pcall(PC.Effect, prof)
        out[#out + 1] = string.format("  %s: %s (%s); sold, not kept: %s; %s", prof, PC.Of(prof), how,
            tostring(PC.IsNotNow(prof)), okE and tostring(effect) or ("effect failed: " .. tostring(effect)))
        local okH, held = pcall(function() return ns.betterRecipe.HeldText(ns.betterRecipe.HeldFor(prof)) end)
        if not okH or held then out[#out + 1] = "    " .. tostring(held) end
        if prof == "Fishing" then out[#out + 1] = "    " .. ns.fishZone.Line() end
        if PC.IsFast(prof) then
            local okP, plan = pcall(PC.FastPlan, prof)
            local lines = okP and PC.FastLines(plan, nil, GetMoney and GetMoney() or nil) or {}
            out[#out + 1] = "    fast plan: " .. (lines[1] or (okP and "none (no guide, or no skill reported)" or ("failed: " .. tostring(plan))))
        end
    end
    if #out == 0 then out[1] = "  no professions" end
    return out
end
