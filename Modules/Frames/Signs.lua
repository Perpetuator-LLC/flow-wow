-------------------------------------------------------------------------------
-- Flow - Frames/Signs.lua
-- (Flow Unit Frames, stage b) The buffs you give, on somebody's frame: each there, or marked red while it's missing. "I don't need to
-- see all their buffs ... I can see that they have Mark of the Wild, they have thorns, and if not, then I know I got to fix that."
-- It's an area of buffs (Frames/Auras.lua) whose "which" is "watch". Which buffs: Frames/Acts.lua, from your class's own list.
--
-- HOW IT KNOWS IN A FIGHT. It doesn't: the game tells an add-on nothing of somebody's buffs then. So the red sign is drawn first, and over
-- it lies a place the game itself fills with that buff's icon, which covers the sign whole. No buff, no icon, and the sign is what you see.
-- What can't be known is never "missing": too far away for the game to say, it's a grey question mark; offline or dead, nothing.
--
--   GS.Dress(a)          out of a fight: the signs and the game's places over them, where a.plan says
--   GS.Look(a, facts)    what stands under them now; facts: GS.Facts(unit), or a sample's
-------------------------------------------------------------------------------

local _, ns = ...
local AR, AC = ns.auraArea, ns.frameActs
local GS = {}
ns.groupSigns = GS

GS.RED = { 0.95, 0.1, 0.1 }
GS.GREY = { 0.5, 0.5, 0.5 }

-- Pure: what to draw for one buff. facts: { there, friend, dead, offline, seen (false: too far for the game to say) }; wanted: is it one for
-- them?; better: the game said they have a stronger one; fills: the game's icon covers the sign; has: true, false or nil (not known).
-- -> "missing", "unknown", "there" or nil (nothing)
function GS.Say(facts, wanted, better, fills, has)
    if not facts.there or not facts.friend or facts.dead or facts.offline then return nil end
    if has == true then return not fills and "there" or nil end
    if not wanted or better then return nil end
    if facts.seen == false then return "unknown" end
    if fills or has == false then return "missing" end
    return "unknown"
end

function GS.Facts(unit, out)
    out = out or {}
    local Yes = ns.rotation.Yes
    out.there = unit and Yes(UnitExists(unit), false) or false
    if not out.there then return out end
    out.friend = Yes(UnitIsFriend("player", unit), true) and Yes(UnitIsPlayer(unit), false)
    out.dead, out.offline = Yes(UnitIsDeadOrGhost(unit), false), not Yes(UnitIsConnected(unit), true)
    out.seen = Yes(UnitIsVisible(unit), true)
    return out
end

-- One sign, where the plan has it. The game's icon is laid over all of it, so that one moves with it.
local function sign(a, i, spot)
    local s = a.signs[i]
    if not s then
        s = CreateFrame("Frame", nil, a.f)
        AR.Parts(s)
        s.ask = s.top:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        s.ask:SetPoint("CENTER")
        s.ask:SetText("?")
        s.look = false
        s:Hide()
        a.signs[i] = s
    end
    s:SetFrameLevel(a.f:GetFrameLevel() + AR.LEVEL)
    AR.At(a, s, i)
    s.tex:SetTexture(spot.icon or AR.QUESTION)
    return s
end
local function draw(s, look)
    look = look or false
    if s.look == look then return end
    s.look = look
    s:SetShown(look ~= false)
    if not look then return end
    local c = look == "missing" and GS.RED or look == "unknown" and GS.GREY or nil
    if c then s.edge:SetVertexColor(c[1], c[2], c[3], 1) else s.edge:SetVertexColor(0, 0, 0, 1) end
    if look == "missing" then s.tex:SetVertexColor(1, 0.35, 0.35) elseif look == "unknown" then s.tex:SetVertexColor(0.35, 0.35, 0.35) else s.tex:SetVertexColor(1, 1, 1) end
    s.tex:SetDesaturated(look == "unknown")
    s.ask:SetShown(look == "unknown")
end

-- The game's places. One container for them all, a place for each buff, laid over its sign.
local function slots(a, spots)
    local box = a.slots
    if not box then
        local ok, made = pcall(AR.NewBox, a.f)
        if not (ok and type(made) == "table" and made.AddAuraSlot) then
            GS.can = false
            return
        end
        box = made
        a.slots, box.n = box, 0
        AR.stats.made = AR.stats.made + 1
        box:SetPoint("TOPLEFT", a.f, "TOPLEFT", 0, 0)
    end
    box:SetFrameLevel(a.f:GetFrameLevel() + AR.LEVEL + 4)
    for i, spot in ipairs(spots) do
        local key, others = "buff" .. i, { includeSpellIDs = spot.ids }
        if i > box.n then
            local ok, button = AR.Do(box, "AddAuraSlot", key, "HELPFUL", { initializeFrame = AR.GameIcon(false, a.f, a), candidateFilters = others })
            if not ok then
                GS.can = false
                box:Hide()
                a.slots = nil
                return
            end
            box.n = i
            if button then AR.Try("place", button.SetAllPoints, button, a.signs[i]) end
        else
            AR.Do(box, "SetAuraSlotCandidateFilters", key, others)
            AR.Do(box, "SetAuraSlotEnabled", key, true)
        end
    end
    for i = #spots + 1, box.n do AR.Do(box, "SetAuraSlotEnabled", "buff" .. i, false) end
    GS.can = true
    if a.f.unit then AR.Do(box, "SetUnit", a.f.unit) end
    box:Show()
end
-- Can the game cover a sign here? Found out by the first one made.
function GS.Fills() return GS.can ~= false end

function GS.Dress(a)
    local spots = a.on and AC.Gives() or {}
    a.signs, a.spots = a.signs or {}, spots
    for i, spot in ipairs(spots) do sign(a, i, spot) end
    for i = #spots + 1, #a.signs do draw(a.signs[i], false) end
    if a.made then return end
    if #spots > 0 and GS.Fills() then slots(a, spots)
    elseif a.slots then GS.Away(a) end
end
function GS.Away(a)
    for _, s in ipairs(a.signs or {}) do draw(s, false) end
    a.spots = nil
    if a.slots then
        for i = 1, a.slots.n do AR.Do(a.slots, "SetAuraSlotEnabled", "buff" .. i, false) end
        a.slots:Hide()
    end
end

GS.fight = false         -- (the event comes a moment before the game says so itself)
-- What's under each now. Only what changed is drawn.
local facts = {}
function GS.Look(a)
    if not a.spots or a.spots[1] == nil then return end
    local unit, E = a.f.unit, ns.rotation
    GS.Facts(unit, facts)
    local who = facts.there and facts.friend and AC.Person(unit) or nil
    local now = GetTime()
    -- (Where the game covers the signs itself, reading is only for learning a number: not in a dungeon.)
    local open = who and not GS.fight and not InCombatLockdown() and not (a.slots and ns.inside.Where())
    for i, spot in ipairs(a.spots) do
        local better, has = false, nil
        local covers = a.slots ~= nil and next(spot.ids) ~= nil           -- (none of its numbers known here: nothing would cover it)
        if who then
            for _, r in ipairs(spot.rules) do better = better or E.Bounced(who, r.spell, now) end
            -- (Out of a fight the game may say: then an icon it doesn't know by number is learned, and never called missing.)
            if open and facts.seen then has = GS.Read(a, spot, unit) end
        end
        draw(a.signs[i], GS.Say(facts, who ~= nil and AC.For(spot, who), better, covers, has))
    end
end
-- Has this person got it, as far as an add-on is told? -> true, false or nil. (Called out of a fight only.)
GS.learned = 0
function GS.Read(a, spot, unit)
    local up, _, name = ns.rotation.AuraOn(unit, spot.names)
    if up and a.slots and name then
        for _, got in ipairs(AR.Read(unit, false)) do
            if got.name == name and got.spell and not spot.ids[got.spell] then
                spot.ids[got.spell] = true
                if AC.Learn(name, got.spell) then GS.learned = GS.learned + 1 end
                ns.perf.Soon("unit frames", ns.unitFrames.Apply)          -- (and the game is told)
            end
        end
    end
    return up
end
-- Somebody else is that unit.
function GS.Whose(a)
    if a.slots and a.f.unit then AR.Do(a.slots, "SetUnit", a.f.unit); AR.Do(a.slots, "UpdateAllAuras") end
end
-- A sample: look for every one of them ("there", "missing", "unknown").
function GS.Sample(a, looks)
    for i = 1, #(a.spots or {}) do
        if looks then draw(a.signs[i], looks[(i - 1) % #looks + 1]) else draw(a.signs[i], "there") end
    end
end
function GS.Line()
    local out = {}
    for _, s in ipairs(AC.Gives()) do
        local n = 0
        for _ in pairs(s.ids) do n = n + 1 end
        out[#out + 1] = s.spell .. " (" .. n .. " ranks by number)"
    end
    return string.format("your buffs for others: %s; laid over their signs by the game: %s; numbers learned %d", #out > 0 and table.concat(out, ", ") or "none known",
        GS.can == nil and "not tried yet" or GS.can and "yes" or "no", GS.learned)
end
