-------------------------------------------------------------------------------
-- Flow - Quests/SkinLog.lua
-- What skinning a mob asks for and gives you, and your own record of it.
--
-- "It would also be nice if some of the control tooltip information showed like skinning levels, like when
-- will you get a level from skinning this mob."
--
-- Holding Ctrl over a mob, MobTip.lua shows S.Line's words:
--     Skinning: needs 185, you have 201: probably a point nearly every time (orange); less often from
--     about 210, none from about 285
-- The same for a corpse Herbalism, Mining or Engineering gathers from, once the game has said so of one.
--
-- Where each part comes from:
--   * the skill it needs: the known rule by the mob's level (S.Need). A corpse's own line settles whether
--     you can: "Skinnable", red when your skill is too low;
--   * whether it can be skinned: the game's line on its corpse, or that you skinned one; only then its kind
--     (S.KINDS), and then the words say "if it can be skinned". S.NO_AFTER emptied corpses with no such line
--     and it isn't said again;
--   * how often it gives a point: your own skinning, kept by how far your skill was above what the mob
--     needed (ns.db.skins[profession].d[over] = { tries, points }), for all your characters. Until there are
--     S.ENOUGH tries within S.NEAR of where you are, S.STEPS: an assumption (25, 50 and 100 over), moved by
--     what the game shows (its line's colour on a corpse, a point where none was expected). While it's an
--     assumption the words say "probably" and "about".
-- Gear or a knife with +skill helps you skin it; the point is taken to go by your own skill without it
-- (assumed too: the bonus is kept with each corpse read, so the record can show otherwise).
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local S = {}
ns.skinLog = S

S.STEPS = { yellow = 25, green = 50, grey = 100 }   -- over what it needs, where each colour starts (assumed)
S.BANDS = { "orange", "yellow", "green", "grey" }
S.COLOR = { orange = { 1, 0.5, 0.25 }, yellow = { 1, 1, 0 }, green = { 0.25, 0.75, 0.25 }, grey = { 0.6, 0.6, 0.6 }, red = { 1, 0.3, 0.3 } }
S.ENOUGH = 10     -- tries near your skill before your own record is what's said
S.NEAR = 5        -- skill points either side that count as near
S.CLOSE = 5       -- two colours seen this close together: the step between them is known
S.TOP = 300       -- skill goes no higher
S.NO_AFTER = 3    -- emptied corpses with no line before a kind of mob is taken for one you can't skin
S.SEEN_MAX = 6    -- corpses whose own lines are kept for the diagnostics
S.KINDS = ns.lootFilter.SKINNED   -- kinds that usually have a hide (LootFilter.lua)
S.WORDS = { orange = "a point nearly every time", yellow = "often a point", green = "a point now and then", grey = "no more points" }

local function store() ns.db.skins = ns.db.skins or {}; return ns.db.skins end
ns:OnLoad(function(saved) saved.skins = saved.skins or {} end)

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- The skill a mob of this level needs: level 10 and under anyone's, then 10 a level to 100 at level 20,
-- then five times its level.
function S.Need(level)
    if type(level) ~= "number" or level < 1 then return nil end
    if level <= 10 then return 1 end
    if level <= 20 then return (level - 10) * 10 end
    return level * 5
end

-- Which difficulty colour a line is written in, or nil (white, gold, anything else).
function S.ColorOf(r, g, b)
    if not (type(r) == "number" and type(g) == "number" and type(b) == "number") then return nil end
    if r > 0.9 and g < 0.25 and b < 0.25 then return "red" end
    if r > 0.9 and g >= 0.3 and g <= 0.7 and b < 0.5 then return "orange" end
    if r > 0.9 and g > 0.9 and b < 0.3 then return "yellow" end
    if r < 0.5 and g > 0.6 and b < 0.5 then return "green" end
    if r < 0.75 and math.abs(r - g) < 0.05 and math.abs(g - b) < 0.05 then return "grey" end
    return nil
end

-- One profession's part of the store.
function S.Rec(db, prof)
    db[prof] = db[prof] or { d = {}, c = {} }
    return db[prof]
end
-- One skinning: over = your skill less what it needed; point: it gave one; bonus: +skill from gear.
function S.Note(rec, over, point, bonus)
    local e = rec.d[over] or { 0, 0 }
    e[1], e[2] = e[1] + 1, e[2] + (point and 1 or 0)
    rec.d[over] = e
    -- The least you managed it with, gear counted: below 0, the rule asks for more than the game does.
    local least = over + (bonus or 0)
    if not rec.least or least < rec.least then rec.least = least end
end
-- The game's colour for a mob, seen with this much skill over (or under) what it needs.
function S.NoteColor(rec, band, over)
    if not S.WORDS[band] then return end
    local c = rec.c[band]
    if not c then rec.c[band] = { over, over } return end
    c[1], c[2] = math.min(c[1], over), math.max(c[2], over)
end

-- The colours the game has shown, once there are two: one alone may be the colour it writes that line in always.
function S.Shown(rec)
    local n = 0
    for _ in pairs(rec and rec.c or {}) do n = n + 1 end
    return n >= 2 and rec.c or {}
end
-- Has the game shown this colour this far over (or further, for the two at the ends)?
function S.Told(rec, band, over)
    local seen = S.Shown(rec)[band]
    if not seen then return false end
    return (band == "orange" or over >= seen[1]) and (band == "grey" or over <= seen[2])
end
-- Where each colour starts, over what's needed, and which of them the game has shown. -> steps, known
function S.Steps(rec)
    local steps, known, c = {}, {}, S.Shown(rec)
    for i = 2, #S.BANDS do
        local band, below, from = S.BANDS[i], nil, nil
        for j = 1, #S.BANDS do
            local seen = c[S.BANDS[j]]
            if seen and j < i then below = math.max(below or seen[2], seen[2]) end
            if seen and j >= i then from = math.min(from or seen[1], seen[1]) end
        end
        local at = S.STEPS[band]
        if from and at > from then at = from end
        if below and at <= below then at = below + 1 end
        steps[band], known[band] = at, below ~= nil and from ~= nil and from - below <= S.CLOSE
    end
    -- (A point where it should give none any more: "none" starts later than that.)
    for over, e in pairs(rec and rec.d or {}) do
        if e[2] > 0 and over >= steps.grey then steps.grey = over + 1 end
    end
    return steps, known
end
function S.Band(steps, over)
    if over >= steps.grey then return "grey" elseif over >= steps.green then return "green" elseif over >= steps.yellow then return "yellow" end
    return "orange"
end
-- Your own tries near this much over. -> tries, points
function S.Near(rec, over)
    local n, p = 0, 0
    for at, e in pairs(rec and rec.d or {}) do
        if math.abs(at - over) <= S.NEAR then n, p = n + e[1], p + e[2] end
    end
    return n, p
end
-- The colour a share of points reads as.
function S.BandOfShare(share)
    if share >= 0.9 then return "orange" elseif share >= 0.45 then return "yellow" elseif share > 0 then return "green" end
    return "grey"
end

-- Can it be gathered from, and with what? entry: its place in the loot log (DropLog.lua: g = the profession
-- the game named, no = emptied corpses without the line); kind: the game's creature type.
-- -> profession, sure; nil: no
function S.CanBe(entry, kind)
    if entry and entry.g then return entry.g, true end
    if entry and (entry.no or 0) >= S.NO_AFTER then return nil end
    if kind and S.KINDS[kind] then return "Skinning", false end
    return nil
end

-- The line. o: prof, sure; level (the mob's; -1: the game hides it, it's 10 or more above you or a boss; nil:
-- not known); myLevel; rank, max, unsure (your skill; unsure: you have it and the game won't say how much);
-- bonus (+skill from gear); rec (S.Rec's); red / can (what the game's own line on this corpse says).
-- -> text, the colour's name (nil: plain); nil without the profession
function S.Line(o)
    if not (o and o.prof and o.rank) then return nil end
    local head = o.prof .. (o.sure and ": " or ", if it can be skinned: ")
    local hidden = type(o.level) == "number" and o.level < 1
    local need = S.Need(o.level) or (hidden and type(o.myLevel) == "number" and S.Need(o.myLevel + 10)) or nil
    if not need then return head .. "what it needs isn't known, the game hides its level" end
    local needs = hidden and string.format("its level is hidden, so it needs at least %d", need) or string.format("needs %d", need)
    if o.unsure then return head .. needs .. " (Flow can't read your skill)" end
    local rank, bonus = o.rank, o.bonus or 0
    local have = string.format("you have %d%s", rank, bonus > 0 and string.format(" +%d from gear", bonus) or "")
    local capped = (o.max or 0) > 0 and rank >= o.max
    local train = capped and rank < S.TOP
    local least = math.min(0, o.rec and o.rec.least or 0)
    if o.red and rank + bonus >= need then
        return head .. string.format("the game says your skill is too low (%s; by the rule it %s)", have, needs), "red"
    end
    if o.red or (not o.can and rank + bonus - need < least) then
        return head .. needs .. ", " .. have .. (train and ", your cap: train first" or ""), "red"
    end
    if hidden then return head .. needs .. ", " .. have end
    if capped then
        return head .. needs .. ", " .. have .. (train and ", your cap: no points until you train" or ", as high as it goes: no more points"), "grey"
    end
    local over = rank - need
    local steps, known = S.Steps(o.rec)
    local band = S.Band(steps, over)
    local tries, points = S.Near(o.rec, over)
    local now, mine
    if tries >= S.ENOUGH then
        mine = S.BandOfShare(points / tries)
        now = string.format("you got a point %d of %d times around this skill", points, tries)
    else
        now = string.format("%s%s (%s)", S.Told(o.rec, band, over) and "" or "probably ", S.WORDS[band], band)
    end
    -- What comes next: the next colour that still gives points, and where they end.
    local next_ = {}
    local function from(word, step)
        local at = need + steps[step]
        if at <= S.TOP and steps[step] > over then next_[#next_ + 1] = string.format("%s from %s%d", word, known[step] and "" or "about ", at) end
    end
    if band == "orange" then from("less often", "yellow") elseif band == "yellow" then from("less often", "green") end
    from("none", "grey")
    return head .. needs .. ", " .. have .. ": " .. now .. (#next_ > 0 and ("; " .. table.concat(next_, ", ")) or ""), mine or band
end

-- What a corpse's tooltip says of gathering from it. lines, colors: X.UnitLines'; kinds: X.CORPSE_LINES.
-- -> profession, colour's name or nil, the line's place; nil: no such line
function S.CorpseLine(lines, colors, kinds)
    for i, text in ipairs(lines or {}) do
        for _, k in ipairs(kinds or {}) do
            if text == k.text then
                local c = colors and colors[i]
                return k.prof, c and S.ColorOf(c[1], c[2], c[3]) or nil, i
            end
        end
    end
    return nil
end
-- A corpse's lines worth keeping for a report: about its level or gathering from it. (Never the rest: a
-- quest's progress lines name the people in your group.)
S.KEEP_WORDS = { "level", "skin", "require", "herb", "mining", "engineer" }
function S.Keep(lines, colors)
    local out = {}
    for i, text in ipairs(lines or {}) do
        local low = i > 1 and text:lower() or ""
        for _, w in ipairs(S.KEEP_WORDS) do
            if low:find(w, 1, true) then
                local c = colors and colors[i]
                local okC, rgb = pcall(string.format, " (%.2f %.2f %.2f)", c and c[1], c and c[2], c and c[3])
                out[#out + 1] = text:sub(1, 60) .. (okC and rgb or "")
                break
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Reading the game
-------------------------------------------------------------------------------
-- Your skill in a profession, with what gear adds. -> rank, max, unsure, bonus; nil: you don't have it
function S.Skill(prof)
    local rank, max, unsure = A.Skill(prof)
    if not rank then return nil end
    local bonus = 0
    if GetProfessions and GetProfessionInfo then
        local ok, list = pcall(function() return { GetProfessions() } end)
        for i = 1, 6 do
            local idx = ok and list[i]
            if idx then
                local okI, name, _, _, _, _, _, _, more = pcall(GetProfessionInfo, idx)
                more = okI and A.Safe(name) == prof and tonumber(A.Safe(more)) or nil
                if more and more > 0 and more <= 75 then bonus = more end
            end
        end
    end
    return rank, max, unsure, bonus
end

-- A dead creature under one of these, or nil. guid: the one wanted (nil: any). -> { unit, guid, name, level, kind }
S.UNITS = { "target", "mouseover", "softinteract" }
function S.Corpse(guid, units)
    for _, unit in ipairs(units or S.UNITS) do
        local ok, is = pcall(UnitExists, unit)
        if ok and A.Safe(is) and A.Safe(UnitIsDead(unit)) then
            local g, name = A.Safe(UnitGUID(unit)), A.Safe(UnitName(unit))
            if type(name) == "string" and ns.dropTip.NpcId(g) and (guid == nil or g == guid) then
                return { unit = unit, guid = g, name = name, level = A.Safe(UnitLevel(unit)),
                         kind = A.Safe(UnitCreatureType and UnitCreatureType(unit)) }
            end
        end
    end
    return nil
end

-- A corpse's own word is kept: which profession, its colour with your skill, or that there's no such line.
-- c: S.Corpse's; lines, colors: X.UnitLines'; o: { rank, max, unsure, bonus } of a profession (S.Skill, in order
-- of its results), emptied (nothing on it is left for you), alone. -> the profession or nil
local skinned, skinnedN = {}, 0     -- corpses you skinned this session (their line is gone)
local judged, judgedN = {}, 0       -- corpses with no line counted this session
function S.SeeCorpse(c, lines, colors, o, db, entry)
    local prof, band, at = S.CorpseLine(lines, colors, o.kinds)
    local need = S.Need(c.level)
    local rank, _, unsure, bonus = o.skill(prof or "Skinning")
    if prof then
        if entry then entry.g, entry.no = prof, nil end
        if need and rank and not unsure and (bonus or 0) == 0 and band then S.NoteColor(S.Rec(db, prof), band, rank - need) end
    elseif not (o.emptied and o.alone and rank and entry and not entry.g and c.kind and S.KINDS[c.kind])
        or skinned[c.guid] or judged[c.guid] then
        return nil
    else
        if judgedN > 200 then wipe(judged); judgedN = 0 end
        judged[c.guid], judgedN = true, judgedN + 1
        entry.no = (entry.no or 0) + 1
    end
    -- (For the diagnostics: the last few, one a kind of mob.)
    db.seen = db.seen or {}
    for i = #db.seen, 1, -1 do if db.seen[i].name == c.name then table.remove(db.seen, i) end end
    table.insert(db.seen, 1, { name = c.name, level = c.level, need = need, rank = rank, bonus = bonus, line = prof and lines[at] or nil,
        color = band, said = S.Keep(lines, colors), n = #lines })
    while #db.seen > S.SEEN_MAX do table.remove(db.seen) end
    return prof
end
-- The game's: the corpse under `unit`, read now. -> profession, colour; nil: no line (or it can't be read)
function S.ReadCorpse(c)
    local X = ns.actions
    if not (c and X and X.UnitLines) then return nil end
    local lines, _, colors = X.UnitLines(c.unit)
    if not lines then return nil end
    local emptied = false
    if CanLootUnit then
        local ok, has = pcall(CanLootUnit, c.guid)
        emptied = ok and A.Safe(has) == false
    end
    local entry = ns.dropLog and ns.db.dropLog and ns.db.dropLog[c.name] or nil
    S.SeeCorpse(c, lines, colors, { kinds = X.CORPSE_LINES, skill = S.Skill, emptied = emptied,
        alone = not (IsInGroup and IsInGroup()) }, store(), entry)
    local prof, band = S.CorpseLine(lines, colors, X.CORPSE_LINES)
    return prof, band
end

-------------------------------------------------------------------------------
-- Your own skinning
-------------------------------------------------------------------------------
-- The one going on: { guid, name, prof, rank, max, need, bonus, at, done }
local now_
-- Is a loot window on this corpse, just opened, its skin (and not its loot)?
S.WINDOW = 6     -- seconds from the cast
function S.Skinning(guid, at)
    return now_ ~= nil and at - now_.at <= S.WINDOW and (now_.guid == guid or (now_.guid == nil and now_.done == true)) and now_.prof or nil
end
function S.MarkSkinned(guid)
    if not guid then return end
    if skinnedN > 200 then wipe(skinned); skinnedN = 0 end
    skinned[guid], skinnedN = true, skinnedN + 1
end
-- Did it give a point? rank: your skill now. Not kept at your cap (it can't), nor when the mob's level or your
-- skill is hidden. -> true when it was
function S.Settle(cast, rank, db)
    if not (cast and cast.done and not cast.settled and cast.need and cast.rank and rank) then return false end
    cast.settled = true
    if cast.unsure or ((cast.max or 0) > 0 and cast.rank >= cast.max) then return false end
    S.Note(S.Rec(db, cast.prof), cast.rank - cast.need, rank > cast.rank, cast.bonus)
    return true
end
local function settle(cast)
    if not cast or cast.settled or not cast.done then return end
    A.ForgetProfessions()
    S.Settle(cast, (A.Skill(cast.prof)), store())
end
local function begin(prof)
    settle(now_)
    local c = S.Corpse()
    if not c then now_ = nil return end   -- (a herb or a vein: not a corpse)
    A.ForgetProfessions()
    local rank, max, unsure, bonus = S.Skill(prof)
    now_ = { guid = c.guid, name = c.name, prof = prof, rank = rank, max = max, unsure = unsure, bonus = bonus,
             need = S.Need(c.level), at = GetTime() }
end
local function gatherOf(spellID)
    local F = ns.farmLog
    if InCombatLockdown() or not (F and F.GatherCast) then return nil end
    local ok, prof = pcall(F.GatherCast, spellID)
    return ok and prof or nil
end
ns:On("UNIT_SPELLCAST_START", function(unit, _, spellID)
    if unit ~= "player" then return end
    local prof = gatherOf(spellID)
    if prof then begin(prof) end
end)
ns:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" then return end
    local prof = gatherOf(spellID)
    if not prof then return end
    if not (now_ and now_.prof == prof and not now_.done and GetTime() - now_.at <= 10) then begin(prof) end
    if not now_ then return end
    now_.done, now_.at = true, GetTime()
    S.MarkSkinned(now_.guid)
    local cast = now_
    C_Timer.After(2, function() settle(cast) end)   -- (the point comes with the skin, a moment later)
end)
-- A corpse just emptied: what the game says of it now. (Once, out of a fight.)
ns:On("LOOT_CLOSED", function()
    C_Timer.After(0.7, function()
        if InCombatLockdown() then return end
        local c = S.Corpse(nil, { "target" }) or S.Corpse(nil, { "mouseover" })
        if c and not skinned[c.guid] then pcall(S.ReadCorpse, c) end
    end)
end)

-------------------------------------------------------------------------------
-- The diagnostics
-------------------------------------------------------------------------------
function S.Lines(db, skill)
    db, skill = db or store(), skill or S.Skill
    local out = { "Flow: skinning and gathering from corpses (points of tries, by your skill over what the mob needed)" }
    for _, k in ipairs(ns.actions and ns.actions.CORPSE_LINES or {}) do
        local rec = db[k.prof]
        local rank, max, unsure, bonus = skill(k.prof)
        if rec or (rank and k.prof == "Skinning") then
            local steps, known = S.Steps(rec)
            local at, tries, points = {}, 0, 0
            for over, e in pairs(rec and rec.d or {}) do at[#at + 1] = over; tries, points = tries + e[1], points + e[2] end
            table.sort(at)
            out[#out + 1] = string.format("  %s: you have %s/%s%s (+%s from gear); %d points of %d tries; least it was done with: %s over",
                k.prof, tostring(rank), tostring(max), unsure and " (unsure)" or "", tostring(bonus), points, tries, tostring(rec and rec.least))
            local s = {}
            for i = 2, #S.BANDS do s[#s + 1] = string.format("%s from %+d (%s)", S.BANDS[i], steps[S.BANDS[i]], known[S.BANDS[i]] and "seen" or "assumed") end
            out[#out + 1] = "    colours: " .. table.concat(s, ", ")
            local bits = {}
            for _, over in ipairs(at) do bits[#bits + 1] = string.format("%+d: %d of %d", over, rec.d[over][2], rec.d[over][1]) end
            if #bits > 0 then out[#out + 1] = "    over: " .. table.concat(bits, ", ") end
            for _, band in ipairs(S.BANDS) do
                local c = rec and rec.c[band]
                if c then out[#out + 1] = string.format("    the game wrote it in %s from %+d to %+d", band, c[1], c[2]) end
            end
        end
    end
    out[#out + 1] = string.format("  the last corpses' own words (%d):", #(db.seen or {}))
    for _, e in ipairs(db.seen or {}) do
        out[#out + 1] = string.format("    %s (level %s, needs %s by the rule, you had %s +%s): %s; %d line(s), of them: %s", tostring(e.name), tostring(e.level),
            tostring(e.need), tostring(e.rank), tostring(e.bonus), e.line and ("\"" .. e.line .. "\", " .. (e.color or "no difficulty colour")) or "no line about gathering from it",
            e.n or 0, #(e.said or {}) > 0 and table.concat(e.said, " | ") or "nothing of use")
    end
    return out
end
