-------------------------------------------------------------------------------
-- Flow - PlateQuestie.lua
-- (26.53.286) Questie's icon on a nameplate: "there is an extra sword in there ... we've got to get rid of that somehow". Questie hangs a quest icon of its own at
-- the left of a nameplate. Where Flow draws that nameplate with its own sign for the same, Questie's isn't seen, unless you want both (Flow HUD, Nameplates,
-- "Questie's icon too"). Nothing of Questie's settings or files is ever written: only the alpha of that one frame, and it's given back.
--
-- WHICH FRAME. Questie's has no name, but it notes on it which picture it has (frame.lastIcon), and that's always one of its own list (Questie.icons). A child of the
-- nameplate with both is Questie's for sure; anything else is left alone. (Read in Questie's QuestieNameplate.lua on this client, January 2027.)
--
-- WHEN. Questie puts it there as the nameplate comes, before Flow or after it. So Flow looks when it has put its own sign there, and once more a frame later if
-- Questie says this one has an icon and there's none yet. Questie uses its frames again on other nameplates: each one Flow has seen tells by itself when it comes and
-- goes (OnShow, OnHide). Never a search while nothing changes.
--
-- BACK. As it goes (so it's never invisible on a nameplate that isn't Flow's), when Flow's nameplate goes, with Flow's quest signs off, and on an error: the
-- extra "questie" (O.EXTRAS) alone is off then, and the level makes way for the icon as it did (O.Questies).
-------------------------------------------------------------------------------

local _, ns = ...
local A, O = ns.api, ns.plateOwn
local PQ = {}
ns.plateQuestie = PQ

PQ.LABEL = "Questie's icon too"
PQ.TIP = "Questie has a quest icon of its own on nameplates, at the left. Off: it isn't shown where Flow's own sign says the same, at the right with your count. On: you see both, and the level makes way for it. Questie's own settings stay as they are."
function PQ.Too() return ns.db.plateOwn.questie == true end
function PQ.NewStats() return { hidden = 0, later = 0, none = 0, back = 0 } end
PQ.stats = PQ.NewStats()
ns:Register("testAside", "nameplates, Questie's", { of = function() return PQ end, keep = { "stats" }, start = function(t) t.stats = t.NewStats() end })

-- Is there one of Questie's that Flow's own says too?
function PQ.Doubled()
    local p = ns.questieIcon.Profile()
    return p ~= nil and p.nameplateEnabled == true and ns.questieIcon.Doubled()
end
function PQ.Pictures() return Questie and Questie.icons or nil end
-- Is this frame Questie's icon? pictures: its list
function PQ.Is(frame, pictures)
    if type(frame) ~= "table" or type(pictures) ~= "table" then return false end
    if frame.IsForbidden and frame:IsForbidden() then return false end
    local last = frame.lastIcon
    if type(last) ~= "string" or type(frame.Icon) ~= "table" then return false end
    for _, file in pairs(pictures) do if file == last then return true end end
    return false
end
local function first(pictures, ...)
    for i = 1, select("#", ...) do
        local child = select(i, ...)
        if PQ.Is(child, pictures) and child:IsShown() then return child end
    end
end
function PQ.Find(plate) return first(PQ.Pictures(), plate:GetChildren()) end

-------------------------------------------------------------------------------
-- Out of sight, and back
-------------------------------------------------------------------------------
local was = setmetatable({}, { __mode = "k" })       -- [Questie's frame] = its alpha, while it's out of sight
local known = setmetatable({}, { __mode = "k" })     -- those that tell when they come and go
local function back(frame)
    if not was[frame] then return end
    frame:SetAlpha(was[frame])
    was[frame] = nil
    PQ.stats.back = PQ.stats.back + 1
end
local function came(frame)
    local rec = O._mine[frame:GetParent()]
    if rec and PQ.Wants(rec) then PQ.Hide(rec, frame) end
end
function PQ.Hide(rec, frame)
    if not known[frame] then
        known[frame] = true
        frame:HookScript("OnHide", function() O.Extra("questie", back, frame) end)
        frame:HookScript("OnShow", function() O.Extra("questie", came, frame) end)
    end
    if was[frame] == nil then
        was[frame] = tonumber(A.Safe(frame:GetAlpha())) or 1
        PQ.stats.hidden = PQ.stats.hidden + 1
    end
    frame:SetAlpha(0)
    rec.questie = frame
end

-- Is Questie's to be out of sight on this one? Once Flow's sign was there it stays so till the nameplate goes: the two don't drop a quest at the same moment.
function PQ.Wants(rec) return rec.signed and not O.Down("questie") and not PQ.Too() and PQ.Doubled() or false end
local late = {}
local function again()
    for rec in pairs(late) do
        late[rec] = nil
        if O._mine[rec.plate] == rec and PQ.Wants(rec) then
            local frame = PQ.Find(rec.plate)
            if frame then PQ.Hide(rec, frame); PQ.stats.later = PQ.stats.later + 1 else PQ.stats.none = PQ.stats.none + 1 end
        end
    end
end
function PQ.Again() O.Extra("questie", again) end      -- (a frame later)
-- After Flow's signs are put on one. -> true: whether Questie's is out of sight has changed, so the level stands elsewhere
function PQ.Look(rec)
    if rec.kind ~= "mob" and rec.kind ~= "calm" then return false end
    if rec.f.todo then rec.signed = true end
    local before, want = rec.aside or false, PQ.Wants(rec)
    rec.aside = want
    if not want then
        if rec.questie then back(rec.questie) end
        rec.questie, rec.sought = nil, nil
        return before
    end
    if rec.sought then return not before end
    rec.sought = true
    local frame = PQ.Find(rec.plate)
    if frame then PQ.Hide(rec, frame)
    elseif O.Questies(rec.unit) then
        late[rec] = true
        ns.perf.Soon("nameplates: Questie's icon", PQ.Again)
    end
    return not before
end
-- Flow's nameplate goes, or an error.
function PQ.Away(rec)
    late[rec], rec.signed, rec.sought, rec.aside = nil, nil, nil, nil
    local frame = rec.questie
    rec.questie = nil
    if frame then back(frame) end
    if frame and O._mine[rec.plate] == rec then O.Square(rec) end         -- (Flow's stays: the level makes way for it again)
end
function PQ.SetToo(on)
    ns.db.plateOwn.questie = on and true or nil
    for _, rec in pairs(O._mine) do rec.sought = nil; rec.f.marked(rec.f); O.Square(rec) end
end

function PQ.Line()
    local st, p = PQ.stats, ns.questieIcon.Profile()
    return string.format("  Questie's icon: %s; out of sight %d time(s), %d of them found a frame later, %d not there at all; given back %d",
        not p and "no Questie" or not p.nameplateEnabled and "off in Questie" or PQ.Too() and "shown too, as you chose" or "not shown where Flow's sign is", st.hidden, st.later, st.none, st.back)
end
