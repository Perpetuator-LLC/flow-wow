-------------------------------------------------------------------------------
-- Flow - PlateApart.lua
-- Nameplates that stand together don't lie over each other: "Can they be set up to repel each other so they don't overlap?"
--
-- THE GAME MOVES THEM, never Flow: an add-on can't place a nameplate. It has a setting for it, which Flow switches, and two calls
-- by which Flow says how much room one of its nameplates needs. Read in the client's own code (1.60.1, 22 Dec 2026), not yet seen at work:
--
--   nameplateStackingTypes        which nameplates push each other away: one bit for enemies, one for friends (the game's options,
--                                 "Stacking Nameplates"). Flow only ever touches the enemies' bit. An older client has nameplateMotion instead
--   plate:SetStackingBoundsFrame  a frame whose size is the room this one wants: AP.Room's, as large as Flow's drawing ever gets (the line
--                                 of words, a cast, all the bars), whether it casts now or not, so that nothing jumps when it does
--   plate:SetHitTestPoints        where a click counts: the same, without your target's picture. In a fight the game takes it only in the
--                                 moment a nameplate comes up, so it's said then
--
-- NOTHING IS MEASURED. Asking a nameplate for its hit test points (GetHitTestPoints) is refused as measuring is, and took all of Flow's
-- nameplates down in 26.53.238. What it had is never read: the game says it again itself (UpdateHitTestArea). And all of this is an extra
-- (O.EXTRAS, PlateOwn.lua): an error here switches off keeping apart, or the click's area, never the nameplates.
--
-- C_NamePlate.SetNamePlateSize isn't used: it's one size for every nameplate, the game's own too.
--
-- YOUR SETTING STAYS YOURS. Flow switches it only while its own nameplates are on, says so once in the chat, never in a fight, and keeps
-- what it was (cfg().stack). It goes back when you untick "Keep nameplates apart", when Flow's nameplates go off and when they break
-- (PlateOwn.lua calls AP.Again each time). Changed by you in the game's options meanwhile: then that's your choice, and the tick shows it.
-- Everything asks here (tools\lint.ps1 refuses the settings' names elsewhere). A self-test never sees or changes yours: AP.stand.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local S, O = ns.plateSlim, ns.plateOwn
local AP = {}
ns.plateApart = AP

AP.CVAR, AP.OLD = "nameplateStackingTypes", "nameplateMotion"
AP.BETWEEN = 2                -- units left free under each, so that two that touch are still two
AP.SIDE = 1                   -- and at each side
AP.LABEL = "Keep nameplates apart"
AP.TIP = "Enemies that stand together push each other's nameplates away, so each can be read and clicked. It's the game's own setting: Flow switches it on with its nameplates and back when you untick this or switch them off."
AP.NONE = "This client has no such setting."
AP.SAID = "Nameplates of enemies that stand together now keep apart. Flow switched on the game's own setting for it (Options, Nameplates, Stacking). To have it back: untick \"" .. AP.LABEL .. "\" in Flow HUD, Nameplates."

ns:PerCharacter("plateOwn.stackMine")      -- (what it was, on a client that keeps the setting for each character)
local function cfg() return ns.db and ns.db.plateOwn or {} end

-------------------------------------------------------------------------------
-- The game's setting
-------------------------------------------------------------------------------
-- (Self-tests: { on, default, each = true: kept for each character, no = true: it won't be changed } in the game's place. Empty: it has none.)
AP.stand = nil
local function bit1() local e = _G.Enum; e = e and e.NamePlateStackType; return e and e.Enemy or 1 end
-- Pure: one bit of such a setting as the game writes it down: a first letter, then six bits a letter.
function AP.Bit(raw, index)
    local c = type(raw) == "string" and raw:byte(2 + math.floor((index - 1) / 6)) or nil
    if not c then if type(raw) == "string" and raw ~= "" then return false end return nil end       -- (bits that are all off at the end aren't written: "\2" alone is none of them)
    return math.floor(c / 2 ^ ((index - 1) % 6)) % 2 == 1
end
-- A setting as the game has it, or nil: none by that name. -> value, default, kept for the account, for the character, secure, read only
function AP.Info(cvar)
    local C = _G.C_CVar
    if C and C.GetCVarInfo then
        local ok, v, d, acc, char, _, secure, ro = pcall(C.GetCVarInfo, cvar)
        if ok then return A.Safe(v), A.Safe(d), acc, char, secure, ro end
        return nil
    end
    return GetCVar and A.Safe(GetCVar(cvar)) or nil
end
function AP.Name()
    if AP.Info(AP.CVAR) ~= nil and C_CVar and C_CVar.GetCVarBitfield and C_CVar.SetCVarBitfield then return AP.CVAR end
    return AP.Info(AP.OLD) ~= nil and AP.OLD or nil
end
-- Do enemies' push each other away now? nil: this client doesn't say.
function AP.Now()
    if AP.stand then return AP.stand.on end
    local cvar = AP.Name()
    if cvar == AP.CVAR then return A.Safe((C_CVar.GetCVarBitfield(cvar, bit1()))) end
    if cvar then return AP.Info(cvar) == "1" end
end
-- As the game comes.
function AP.Default()
    if AP.stand then return AP.stand.default end
    local cvar = AP.Name()
    local d = cvar and select(2, AP.Info(cvar))
    if cvar == AP.CVAR then return AP.Bit(d, bit1()) end
    return d == "1"
end
function AP.Put(on)
    if AP.stand then if not AP.stand.no then AP.stand.on = on end return end
    local cvar = AP.Name()
    if cvar == AP.CVAR then C_CVar.SetCVarBitfield(cvar, bit1(), on)
    elseif cvar then SetCVar(cvar, on and "1" or "0") end
end
-- Where what it was is kept: with the character when the game keeps the setting so.
local function note()
    local each
    if AP.stand then each = AP.stand.each else each = select(4, AP.Info(AP.Name() or AP.CVAR)) end
    return each and "stackMine" or "stack"
end

-------------------------------------------------------------------------------
-- What to do with it (pure)
-------------------------------------------------------------------------------
-- now, default: the setting, as above; choice: your tick (nil: never touched); on: Flow's nameplates are; was: { was, set }, what Flow changed
-- (nil: nothing); live: you're playing, so what isn't as Flow left it was changed by you. (At a login it may be the game that has
-- forgotten: then it's only done again.) -> what to set (nil: nothing), what Flow changed, your choice
function AP.Plan(now, default, choice, on, was, live)
    if now == nil then return nil, was, choice end
    if was and now ~= was.set then
        was = nil
        if live then choice = now end
    end
    if not on then
        if was then return was.was, nil, choice end
        return nil, nil, choice
    end
    local want = choice
    if want == nil then want = not (now == false and default == true) end        -- (off, though the game comes with it on: you did that)
    if now == want then return nil, was, choice end
    if was and want == was.was then return want, nil, choice end
    return want, { was = now, set = want }, choice
end
-- Flow's nameplates are on, and this hasn't failed.
local function on() return O.On() and not O.Down("room") end
-- Does it again what has to be done now: after a login, a choice, Flow's nameplates on or off, a change in the game's options.
-- live: as for AP.Plan. -> true: it waits for the end of this fight
function AP.Again(live)
    local db, key = cfg(), note()
    if not ns.db then return end
    local set, was, choice = AP.Plan(AP.Now(), AP.Default(), db.apart, on(), db[key], live)
    db.apart = choice
    if set == nil then
        db[key] = was
        AP.All()
        return
    end
    local fight
    if AP.stand then fight = AP.stand.fight or false end
    return ns.AfterCombat("nameplates apart", function()
        local d = cfg()
        -- (Asked again: a fight may have gone by.)
        local to, left = AP.Plan(AP.Now(), AP.Default(), d.apart, on(), d[key])
        if to ~= nil then
            local before = d[key]
            d[key] = left
            AP.Put(to)
            if AP.Now() ~= to then d[key], AP.stats.no = before, AP.stats.no + 1
            elseif to and left and not d.apartSaid then
                d.apartSaid = true
                ns:Print(AP.SAID)
            end
        end
        AP.All()
    end, fight)
end
function AP.Set(on)
    ns.db.plateOwn.apart = on and true or false
    AP.Again()
end
-- What the tick shows: what you see, or what it will be when this fight is over.
function AP.On()
    local now = AP.Now()
    if now == nil then return false end
    local to = AP.Plan(now, AP.Default(), cfg().apart, on(), cfg()[note()])
    if to ~= nil then return to end
    return now
end

-------------------------------------------------------------------------------
-- The room of one
-------------------------------------------------------------------------------
-- Pure: how far what's drawn reaches from the top of its health bar, in whole units. L: its lay (S.Lay); o: { left, right (what stands at its
-- sides), over (its picture's signs: how far above and below it they stand), threat (it may get that line), points (it may get combo points) }. The cast's room is always in it, and the threat's, so that it's the
-- same from the first second to the last. -> up, down, left, right
function AP.Room(L, o)
    local up = L.above - L.castY
    local down = L.health + (o.threat and L.gap + L.threat or 0) + L.edge
    if o.points then down = math.max(down, L.foot) end
    up, down = up + (o.over or 0), math.max(down, o.over and L.foot + o.over or 0)
    return math.ceil(up), math.ceil(down), math.ceil(math.max(o.left, L.edge)) + AP.SIDE, math.ceil(math.max(o.right, L.edge)) + AP.SIDE
end
local o = {}
-- click: without the picture, and nothing of what comes and goes.
local function room(rec, click)
    local f = rec.f
    local pic = not click and f.target and f.picture and f.picture.shows
    -- (26.53.253) All that stands there now, not only what's always kept: side by side one's signs lay on the other's. So it changes when a sign
    -- comes or goes (f.spread), which is seldom.
    o.left, o.over = click and f.room or f.reach, pic and ns.plateSquare.OUT or nil
    o.right = click and 0 or f.past
    o.threat, o.points = not f.ally and ns.plateThreat.On(), f.target and ns.plateCombo.On()
    return AP.Room(f.lay, o)
end
AP.stats = { bounds = 0, clicks = 0, clickLate = 0, locked = 0, no = 0 }
AP.refused = {}                 -- [call] = why the game wouldn't have it: not asked again until a /reload
-- One call of the game's: one that errors is noted, and left alone from then on. (The nameplate is none the worse: it has the game's own room.)
local function ask(what, fn, ...)
    if AP.refused[what] then return false end
    local ok, err = pcall(fn, ...)
    if not ok then
        AP.refused[what] = tostring(err)
        ns:Log("plates", what .. " refused: " .. tostring(err))
    end
    return ok
end
-- (Should the game protect the frame once it uses it, it can't be moved in a fight.)
local function free(box) return not (box.IsProtected and box:IsProtected() and ns.afterCombat.Locked()) end

-- Is Flow to say how large they are? Only while they push each other away, and for those you fight.
function AP.Kept(rec) return (rec.kind == "mob" or rec.kind == "foe") and AP.Now() == true and cfg().apart ~= false and not O.Down("room") end

-- Its room, said to the game once; then only its size changes, and only when what stands beside it does.
function AP.Fit(rec)
    if not rec.roomy then return end
    local up, down, left, right = room(rec)
    local hung = rec.hung or 0
    local b = rec.box
    if b.up == up and b.down == down and b.left == left and b.right == right and b.hung == hung and b.on == rec.uf and b.wide == rec.f.wide then return end
    if not free(b) then AP.stats.locked = AP.stats.locked + 1 return end
    b.up, b.down, b.left, b.right, b.hung, b.on, b.wide = up, down, left, right, hung, rec.uf, rec.f.wide
    local half, on = rec.f.wide / 2, rec.uf.HealthBarsContainer
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", on, "TOP", -half - left, hung + up)
    b:SetPoint("BOTTOMRIGHT", on, "TOP", half + right, hung - down - AP.BETWEEN)
end
-- Where a click on it counts. The game says this anew for each mob that gets the nameplate, just before Flow hears of it. (What it was is
-- never asked: see the top.)
function AP.Click(rec)
    local plate = rec.plate
    if not plate.SetHitTestPoints or AP.refused.click then return end
    if plate.CanChangeHitTestPoints and not plate:CanChangeHitTestPoints() then AP.stats.clickLate = AP.stats.clickLate + 1 return end
    local up, down, left, right = room(rec, true)
    local half, on, hung = rec.f.wide / 2, rec.uf.HealthBarsContainer, rec.hung or 0
    if ask("click", plate.SetHitTestPoints, plate, {
        { point = "TOPLEFT", relativeTo = on, relativePoint = "TOP", offsetX = -half - left, offsetY = hung + up },
        { point = "BOTTOMRIGHT", relativeTo = on, relativePoint = "TOP", offsetX = half + right, offsetY = hung - down - AP.BETWEEN },
    }) then
        rec.clicked = true
        AP.stats.clicks = AP.stats.clicks + 1
    end
end
function AP.Hold(rec)
    if not AP.Kept(rec) then return AP.LetGo(rec) end
    local plate = rec.plate
    AP.owed[plate] = nil
    if plate.SetStackingBoundsFrame and not AP.refused.room then
        local new = not rec.box
        if new then rec.box = CreateFrame("Frame", nil, plate) end
        rec.roomy = true
        AP.Fit(rec)
        if new then
            if ask("room", plate.SetStackingBoundsFrame, plate, rec.box) then AP.stats.bounds = AP.stats.bounds + 1 else rec.roomy = nil end
        end
    end
    O.Extra("click", AP.Click, rec)
end
-- As the game has it: the room is the nameplate's own again, and so is where a click counts (after the fight, if it's locked now).
AP.owed = {}                    -- [plate] = its frame then: still to be given back
local function giveClicks()
    for plate, uf in pairs(AP.owed) do
        if plate.UnitFrame ~= uf or not uf.UpdateHitTestArea then AP.owed[plate] = nil               -- (the next mob has it: said anew by the game)
        elseif not plate.CanChangeHitTestPoints or plate:CanChangeHitTestPoints() then
            AP.owed[plate] = nil
            ask("click back", uf.UpdateHitTestArea, uf, _G.NamePlateSetupOptions)        -- (the game's own way of saying it)
        end
    end
end
function AP.LetGo(rec)
    local b, clicked = rec.box, rec.clicked
    rec.roomy, rec.clicked = nil, nil
    if b and b.on then
        if free(b) then b.on = nil; b:ClearAllPoints(); b:SetAllPoints(rec.plate)
        else AP.stats.locked = AP.stats.locked + 1 end
    end
    if not clicked then return end
    AP.owed[rec.plate] = rec.wasUf or rec.uf
    giveClicks()
    if next(AP.owed) then ns.AfterCombat("nameplates' clicks", giveClicks) end
end
-- Every nameplate on the screen, after anything of it changed.
function AP.All() for _, rec in pairs(O._mine) do O.Extra("room", AP.Hold, rec) end end

S.OnChange(AP.All)
-- The setting as it should be now, and never an error for whoever asks.
function AP.Safely(live) ns.fallBack.Try(O.EXTRAS.room.key, AP.Again, live == true) end
ns:On("PLAYER_ENTERING_WORLD", function(isLogin, isReload)
    if isLogin or isReload then ns.startUp.Queue("nameplates apart", "see", AP.Safely, 4) end
end)
ns:On("CVAR_UPDATE", function(cvar) if (cvar == AP.CVAR or cvar == AP.OLD) and not AP.stand then AP.Safely(true) end end)
ns:Register("testAside", "nameplates apart", {
    of = function() return AP end, keep = { "stand", "stats", "refused", "owed" },
    start = function(t) t.stand, t.refused, t.owed, t.stats = {}, {}, {}, { bounds = 0, clicks = 0, clickLate = 0, locked = 0, no = 0 } end,
})

-------------------------------------------------------------------------------
-- What this client has, for the diagnostics: get it to say, never guess
-------------------------------------------------------------------------------
AP.SETTINGS = { AP.CVAR, AP.OLD, "nameplateOverlapV", "nameplateOverlapH", "nameplateMotionSpeed", "nameplateSelectedScale", "nameplateNotSelectedAlpha", "nameplateMinAlpha",
    "nameplateOccludedAlphaMult", "nameplateSize", "nameplateStyle", "nameplateAuraScale", "nameplateDebuffPadding", "nameplateSimplifiedTypes", "nameplateCastBarDisplay" }
AP.CALLS = { "SetStackingBoundsFrame", "SetHitTestPoints", "GetHitTestPoints", "CanChangeHitTestPoints" }
-- Pure: one setting in words. (A setting of several bits has letters no file should hold: said as numbers.)
function AP.Say(cvar, v, d, secure, ro)
    if v == nil then return cvar .. ": none" end
    local function plain(s) s = tostring(s); return s:find("[^%w%.%-]") and (s:gsub(".", function(c) return c:byte() .. "." end)) or s end
    return string.format("%s: %s (comes as %s%s%s)", cvar, plain(v), plain(d), secure and ", locked in a fight" or "", ro and ", read only" or "")
end
function AP.Lines()
    local function yes(v) if v == nil then return "not said" end return v and "yes" or "no" end
    local out, n, st = {}, 0, AP.stats
    for _, rec in pairs(O._mine) do if rec.roomy then n = n + 1 end end
    local was = cfg()[note()]
    out[1] = string.format("  kept apart: enemies %s (as the game comes: %s); your choice %s; switched by Flow: %s; %d of them with room said now",
        yes(AP.Now()), yes(AP.Default()), cfg().apart == nil and "none" or yes(cfg().apart), was and "yes, it was " .. yes(was.was) or "no", n)
    local has = {}
    for _, cvar in ipairs(AP.SETTINGS) do
        local v, d, _, _, secure, ro = AP.Info(cvar)
        has[#has + 1] = AP.Say(cvar, v, d, secure, ro)
    end
    out[2] = "  the game's settings: " .. table.concat(has, "; ")
    local plate
    if C_NamePlate and C_NamePlate.GetNamePlates then local ok, all = pcall(C_NamePlate.GetNamePlates); plate = ok and type(all) == "table" and all[1] or nil end
    local calls = {}
    for _, key in ipairs(AP.CALLS) do calls[#calls + 1] = key .. " " .. (not plate and "?" or plate[key] and "yes" or "no") end
    for _, key in ipairs({ "SetNamePlateSize", "GetNamePlateSize" }) do calls[#calls + 1] = key .. " " .. (C_NamePlate and C_NamePlate[key] and "yes" or "no") end
    local M = _G.C_NamePlateManager
    calls[#calls + 1] = "SetNamePlateHitTestInsets " .. (M and M.SetNamePlateHitTestInsets and "yes" or "no")
    out[3] = "  its calls" .. (plate and "" or " (? : no nameplate up to ask)") .. ": " .. table.concat(calls, ", ")
    out[4] = string.format("  room said %d, clicks said %d, too late for that %d, locked %d; the setting wouldn't change %d", st.bounds, st.clicks, st.clickLate, st.locked, st.no)
    for what, err in pairs(AP.refused) do out[#out + 1] = "  refused, " .. what .. ": " .. err end
    return out
end
