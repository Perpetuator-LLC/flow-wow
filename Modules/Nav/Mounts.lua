-- Mount milestone. A mount speeds up every trip after it, so it's the
-- biggest milestone there is:
--   * 5 levels before riding level: the advice list tells you to start saving
--     (how much, what you have, what's left, and which zone of yours has paid
--     best this week).
--   * At riding level: "Learn riding" goes on the route as a milestone (always
--     planned, weighted as a short detour), blocked with the price until you
--     can pay the whole of it.
--   * If you can ride and still have no mount: "Get your first mount", at the
--     vendor beside the trainer.
--   * Done once you know riding / own a mount.
--
-- The price (26.52.65). On WoW: Forever riding costs 100g at level 40 and your
-- first mount is in it; more mounts of your race are 20g each. (It was classic's
-- here: 20g to learn and 80g for the mount, the right total but a step that sent
-- you to the trainer with 20g.) Two players' guides say so and Blizzard has
-- published no list, so it's called "about" and "players' guides" in what you
-- see, until a riding trainer's window has been open: then the trainer's own
-- price and level are used (MT.ReadTrainer).
--
-- Paladins and warlocks get their mount from a class quest at that level, and
-- by the same guides riding comes with it (one says outright that they keep the
-- 100g, the other that the quest gives the riding skill). So they're told not to
-- save, and get "Learn riding" only if they have the mount and still can't ride.
--
--   ns:Register("mount", "<Race token>", { trainer = "NPC", vendor = "NPC", what = "a horse" })
--   ns:Register("mountRule", "default", { level, ridingCost, extraMount, saveFrom, classMount = { CLASS = "spell" } })

local _, ns = ...
local A = ns.api
local MT = {}
ns.mounts = MT

MT.WORTH_HOUR = 10000   -- copper an hour from which a zone is worth naming while you save

-- What your riding trainer said (riding) and all it listed (offered, for the diagnostics). Per character, not
-- shared: the price has this character's standing with its home faction taken off already.
ns:OnLoad(function(saved) saved.mount = saved.mount or {} end)
ns:PerCharacter("mount")

ns:Register("mountRule", "default", {
    level = 40,                  -- riding level
    ridingCost = 100 * 10000,    -- copper, players' guides: learning to ride, your first mount included
    extraMount = 20 * 10000,     -- copper, players' guides: each mount of your race after the first
    saveFrom = 5,                -- start the savings reminder this many levels before
    classMount = { PALADIN = "Summon Warhorse", WARLOCK = "Summon Felsteed" },  -- from a class quest, riding with it
})

ns:Register("mount", "Human",    { trainer = "Randal Hunter",       vendor = "Katie Hunter",        what = "a horse" })
ns:Register("mount", "Dwarf",    { trainer = "Ultham Ironhorn",     vendor = "Veron Amberstill",    what = "a ram" })
ns:Register("mount", "NightElf", { trainer = "Jartsam",             vendor = "Lelanai",             what = "a nightsaber" })
ns:Register("mount", "Gnome",    { trainer = "Binjy Featherwhistle", vendor = "Milli Featherwhistle", what = "a mechanostrider" })
ns:Register("mount", "Orc",      { trainer = "Kildar",              vendor = "Ogunaro Wolfrunner",  what = "a wolf" })
ns:Register("mount", "Troll",    { trainer = "Xar'Ti",              vendor = "Zjolnir",             what = "a raptor" })
ns:Register("mount", "Tauren",   { trainer = "Kar Stormsinger",     vendor = "Harb Clawhoof",       what = "a kodo" })
ns:Register("mount", "Scourge",  { trainer = "Velma Warnam",        vendor = "Zachariah Post",      what = "a skeletal horse" })

local RIDING_SPELLS = { 33388, 33391, 34090, 34091, 90265 }   -- riding ranks (newer clients)

local function rule() return ns:Get("mountRule", "default") end

-- Riding known: a riding spell, or a "Riding" skill line (classic-style clients).
function MT:HasRiding()
    for _, id in ipairs(RIDING_SPELLS) do
        if IsPlayerSpell and IsPlayerSpell(id) then return true end
    end
    if GetNumSkillLines and GetSkillLineInfo then
        for i = 1, GetNumSkillLines() do
            local name, header = GetSkillLineInfo(i)
            if name and not header and name:find("Riding") then return true end
        end
    end
    return false
end

-- Any mount you can summon: the mount journal, or a class mount spell.
function MT:HasMount()
    if C_MountJournal and C_MountJournal.GetNumDisplayedMounts and C_MountJournal.GetMountIDs then
        for _, id in ipairs(C_MountJournal.GetMountIDs() or {}) do
            local ok, _, _, _, _, _, _, _, _, _, _, collected = pcall(C_MountJournal.GetMountInfoByID, id)
            if ok and collected then return true end
        end
    end
    local _, class = UnitClass("player")
    local spell = rule().classMount[class]
    if spell and GetSpellInfo and GetSpellInfo(spell) and IsSpellKnown then
        local _, _, _, _, _, _, id = GetSpellInfo(spell)
        if id and IsSpellKnown(id) then return true end
    end
    return false
end

-- Pure: what learning to ride asks. seen: what your trainer said (ns.db.mount.riding), or nil.
-- -> copper, level, true when it's the trainer's own price (your discount already in it: never take it off again)
function MT.Price(seen)
    local r = rule()
    local cost = type(seen) == "table" and tonumber(seen.cost) or 0
    if cost <= 0 then return r.ridingCost, r.level, false end
    local level = tonumber(seen.level) or 0
    return cost, level > 0 and level or r.level, true
end

-- What's left to do: "save", "class" (your class quest brings it), "riding", "mount", or nil (done / too early).
-- Pure on its inputs, so it can be tested: { level, hasRiding, hasMount, classMount }, and seen as in MT.Price.
function MT.Next(s, seen)
    if s.hasMount and s.hasRiding then return nil end
    local _, at = MT.Price(seen)
    if s.level < at - rule().saveFrom then return nil end
    if s.classMount and not s.hasMount then return not s.hasRiding and "class" or nil end
    if s.level < at then return not s.hasRiding and "save" or nil end
    if not s.hasRiding then return "riding" end
    return "mount"
end

-- Pure: copper to have before riding level. The first mount is in riding's price.
function MT.Total(s, seen)
    if s.hasRiding or (s.classMount and not s.hasMount) then return 0 end
    return (MT.Price(seen))
end

function MT:State()
    local _, class = UnitClass("player")
    return {
        level = UnitLevel("player"),
        hasRiding = self:HasRiding(),
        hasMount = self:HasMount(),
        classMount = rule().classMount[class],
    }
end

local coin = ns.Money

local function npcPoints(name)
    if not name then return {} end
    if ns.quests.NPCsByName then ns.quests:NPCsByName({ name }) end
    return ns.places:Points(name)
end

-------------------------------------------------------------------------------
-- The trainer's own price. Any riding trainer's window will do, before you can learn it too.
-------------------------------------------------------------------------------
local HIGHER = { "journeyman", "expert", "artisan", "master" }

-- Pure: the first riding lesson among a trainer's services ({ name, sub, category, level, cost }), or nil. By its
-- whole name, "Apprentice Riding" or "Riding": never the level 60 lesson (ten times the price), nor a spell or
-- recipe that only has the word in it.
function MT.RidingLine(services)
    for _, s in ipairs(services or {}) do
        local name, sub = tostring(s.name or ""):lower(), tostring(s.sub or ""):lower()
        local is = name == "apprentice riding" or name == "riding" or name == "riding (apprentice)"
        for _, w in ipairs(HIGHER) do if sub:find(w, 1, true) then is = false end end
        if is and s.category ~= "used" and s.category ~= "header" then return s end
    end
    return nil
end

-- Pure: is this a riding trainer? One Flow knows by name, or a lesson with riding in its name.
function MT.IsRidingTrainer(npc, services)
    for _, m in ns:Each("mount") do if npc and m.trainer == npc then return true end end
    for _, s in ipairs(services or {}) do
        if tostring(s.name or ""):lower():find("%f[%a]riding%f[%A]") then return true end
    end
    return false
end

-- Pure but for `store` (ns.db.mount): keeps what a riding trainer listed, and the first lesson's price when it's
-- there. at: when. -> true when the price is new
function MT.Take(store, npc, services, at)
    if not MT.IsRidingTrainer(npc, services) then return false end
    if #services > 0 or not store.offered then
        local lines = {}
        for i = 1, math.min(#services, 12) do
            local s = services[i]
            lines[i] = string.format("%s%s: %s, level %s, %s copper", tostring(s.name), (s.sub or "") ~= "" and (" (" .. s.sub .. ")") or "",
                tostring(s.category), tostring(s.level), tostring(s.cost))
        end
        store.offered = { npc = npc, at = at, n = #services, lines = lines }
    end
    local line = MT.RidingLine(services)
    if not line or (tonumber(line.cost) or 0) <= 0 then return false end
    local was = store.riding
    store.riding = { cost = line.cost, level = line.level, npc = npc, at = at }
    return not was or was.cost ~= line.cost or was.level ~= line.level
end

function MT.ReadTrainer()
    local services = ns.trainer and ns.trainer.Services and ns.trainer.Services()
    if not services then return end
    if MT.Take(ns.db.mount, A.Safe(UnitName("npc")), services, time()) then
        local seen = ns.db.mount.riding
        ns:Log("trainer", string.format("riding at %s: %s copper at level %s; used instead of Flow's estimate", tostring(seen.npc),
            tostring(seen.cost), tostring(seen.level)))
        if ns.nav and ns.nav.RequestCollect then ns.nav.RequestCollect("a riding trainer read") end
    end
end
-- (The list fills in a moment after the window opens, as in Trainer.lua.)
ns:On("TRAINER_SHOW", function() C_Timer.After(0.2, function() pcall(MT.ReadTrainer) end) end)
ns:On("TRAINER_UPDATE", function() pcall(MT.ReadTrainer) end)

-------------------------------------------------------------------------------
-- The step and the advice
-------------------------------------------------------------------------------
-- Pure: the step's words, cost and details. step: "riding" or "mount"; data: your race's "mount" entry.
function MT.Step(step, s, data, seen)
    local r = rule()
    local what = data.what or "a mount"
    local out = { details = { "Your mount makes every trip after it faster: the biggest milestone there is." } }
    local function add(line) out.details[#out.details + 1] = line end
    if step == "riding" then
        local cost, _, read = MT.Price(seen)
        out.text, out.cost, out.who = "Learn riding", cost, data.trainer
        out.because = "Your level lets you learn riding."
        if read then
            add(string.format("%s, the price your riding trainer showed you.", coin(cost)))
        else
            add(string.format("About %s, by players' guides: Flow hasn't seen a riding trainer's price yet. Honored with your home faction takes about 10%% off, they say.", coin(cost)))
        end
        if s.classMount then
            add("Your class quest's mount should have taught you riding: look there before you pay.")
        elseif not s.hasMount then
            add(string.format("Your first mount (%s) is included, the guides say.", what))
        end
    else
        out.text, out.who = string.format("Get your first mount (%s)", what), data.vendor
        out.because = "You can ride and have no mount yet."
        add("It's included in what you paid for riding, the guides say: a quest from the mount vendor hands it over.")
        add(string.format("A mount after the first is about %s.", coin(r.extraMount)))
    end
    if out.who then add("From " .. out.who .. ".") end
    return out
end

-- Pure: "Learn riding"'s last line while its price is Flow's guess: a look at the trainer's window is free and reads the
-- real one (MT.ReadTrainer), and the step's right-click menu points the arrow there. nil once a price was read, with no
-- place to go to, or when you can pay the guess: then the route takes you there by itself.
-- step: MT.Step's; seen: as in MT.Price; placed: it has a place; have: copper
function MT.GuessLine(step, seen, placed, have)
    local cost, _, read = MT.Price(seen)
    if step.cost ~= cost or read or not placed or have >= cost then return nil end
    return string.format("The %s is a guess. Right-click to set your waypoint there: looking at the trainer's price is free.", coin(cost))
end

function MT.Have() return GetMoney and tonumber(A.Safe(GetMoney())) or 0 end

ns:Register("navGoal", "mount", {
    collect = function()
        local s, seen = MT:State(), ns.db.mount.riding
        local step = MT.Next(s, seen)
        if step ~= "riding" and step ~= "mount" then return nil end
        local _, race = UnitRace("player")
        local g = MT.Step(step, s, ns:Get("mount", race) or {}, seen)
        local points = npcPoints(g.who)
        g.details[#g.details + 1] = MT.GuessLine(g, seen, #points > 0, MT.Have())
        return { {
            key = "mount:" .. step, kind = "classtrainer", milestone = true, weight = 0.3,
            points = points, npcs = g.who and { g.who } or nil,
            title = "Mount", text = g.text, cost = g.cost, because = g.because, details = g.details,
            blockedBy = #points == 0 and ("Flow doesn't know where " .. (g.who or "the riding trainer") .. " is yet") or nil,
        } }
    end,
})

-- Pure: the advice's one line, and whether you have enough. need, have: copper; read: the trainer's own price;
-- zone: { zone, perHour } (FarmLog's F.BestZone), or nil. What's left comes before the zone: the ! button's
-- tooltip cuts a long line at its end.
function MT.SaveText(level, need, have, read, zone)
    local price = (read and "" or "about ") .. coin(need)
    if have >= need then
        return string.format("You have the gold for your mount at level %d: it costs %s (you have %s)", level, price, coin(have)), true
    end
    local text = string.format("Save for your mount at level %d: %s (you have %s), %s to go", level, price, coin(have), coin(need - have))
    if zone and (zone.perHour or 0) >= MT.WORTH_HOUR then
        text = text .. string.format("; your best zone this week, %s, made %s an hour", zone.zone, coin(zone.perHour))
    end
    return text, false
end

-- (26.53.53) What Flow Auctions' Gold view plans for (Items/GoldPlan.lua). Pure on its inputs: s: MT:State's; seen: as in
-- MT.Price. -> { what, need, level, from } or nil (you can ride, a class quest brings it, or it's far off yet)
function MT.Goal(s, seen)
    local step = MT.Next(s, seen)
    if step ~= "save" and step ~= "riding" then return nil end
    local need, level, read = MT.Price(seen)
    return { what = "Learn riding", need = need, level = level,
        from = read and string.format("%s, the price your riding trainer showed you.", coin(need)) or string.format("About %s, by players' guides: Flow hasn't seen a riding trainer's price yet.", coin(need)) }
end
ns:Register("goldGoal", "riding", { order = 10, check = function() return MT.Goal(MT:State(), ns.db.mount.riding) end })
MT.PLAN = "Flow Auctions, Gold: a plan for it"

ns:Register("advisor", "mount", {
    check = function()
        local s, seen = MT:State(), ns.db.mount.riding
        local step = MT.Next(s, seen)
        local need, level, read = MT.Price(seen)
        if step == "class" then
            return { { importance = 40, hideAs = "class",
                text = string.format("Your class quest at level %d gives your mount and riding with it, players' guides say: no need to save %s", level, coin(need)),
                improves = { "Every trip after it is much faster" } } }
        end
        local have = MT.Have()
        -- (26.53.53) At riding level the step waits for its price, so what's left to find is said here too, till you have it.
        if step == "riding" and have < need then
            return { { importance = 70, hideAs = "riding", open = function() ns.goldPlan.Show() end, openLabel = MT.PLAN,
                text = string.format("Learn riding: %s%s (you have %s), %s to go", read and "" or "about ", coin(need), coin(have), coin(need - have)),
                improves = { "Every trip after it is much faster" } } }
        end
        if step ~= "save" then return {} end
        -- (The zones are only looked at while you're short, and seldom: F.BestZone keeps its answer.)
        local zone = have < need and ns.farmLog and ns.farmLog.BestZone() or nil
        local text, enough = MT.SaveText(level, need, have, read, zone)
        return { { importance = enough and 40 or 70, text = text, hideAs = enough and "enough" or "save",
            open = not enough and function() ns.goldPlan.Show() end or nil, openLabel = not enough and MT.PLAN or nil,
            improves = { "Every trip after it is much faster" } } }
    end,
})

-- For the diagnostics: which price is used and why, and what the trainer listed (if its riding line wasn't
-- recognised, its real name is here).
function MT.Lines()
    local s, store = MT:State(), ns.db.mount
    local cost, level, read = MT.Price(store.riding)
    local out = { string.format("Flow: mount: next: %s; riding known: %s; a mount: %s; riding costs %s at level %d (%s)", tostring(MT.Next(s, store.riding) or "nothing"),
        tostring(s.hasRiding), tostring(s.hasMount), coin(cost), level, read and ("read at " .. tostring(store.riding.npc)) or "players' guides, no trainer read yet") }
    local o = store.offered
    if o then
        out[#out + 1] = string.format("  %s listed %d lesson(s) on %s%s", tostring(o.npc), o.n or 0, date("%Y-%m-%d", o.at),
            store.riding and "" or ": none of them read as the first riding lesson with a price")
        for _, l in ipairs(o.lines or {}) do out[#out + 1] = "    " .. l end
    end
    local z = ns.farmLog and ns.farmLog.BestZone()
    out[#out + 1] = z and string.format("  best zone this week without lucky drops: %s, %s an hour over %.1f h", z.zone, coin(z.perHour), z.secs / 3600)
        or "  no zone with enough time this week to call it your best"
    return out
end
