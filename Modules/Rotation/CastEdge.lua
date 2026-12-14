-- Your cast, as a thin bar along the bottom edge of Flow's icon and of the
-- self button.
--
-- "Can both easy and buff show the cast timer on an edge of it too?"
-- (0.35.233) While you cast or channel, a bar fills (a channel empties)
-- along the bottom edge of each button, so you needn't look away to the
-- cast bar to know when the next press will go.

local _, ns = ...
local A = ns.api
local CE = {}
ns.castEdge = CE

CE.HEIGHT = 3

-- Pure: how full the bar is, 0..1, or nil when nothing is being cast.
--   startMs, endMs: the cast's times (milliseconds); nowMs: now;
--   channel: it empties as it goes.
function CE.Progress(startMs, endMs, nowMs, channel)
    if not (startMs and endMs and nowMs) or endMs <= startMs then return nil end
    local p = (nowMs - startMs) / (endMs - startMs)
    if p < 0 or p > 1.05 then return nil end
    p = math.max(0, math.min(1, p))
    return channel and (1 - p) or p
end

-- What you're casting now: start, end (ms), channel?; nil for nothing (or
-- when the game hides the times).
function CE.Now()
    if UnitCastingInfo then
        local name, _, _, s, e = UnitCastingInfo("player")
        s, e = A.Safe(s), A.Safe(e)
        if type(s) == "number" and type(e) == "number" then return s, e, false, A.Safe(name) end
    end
    if UnitChannelInfo then
        local name, _, _, s, e = UnitChannelInfo("player")
        s, e = A.Safe(s), A.Safe(e)
        if type(s) == "number" and type(e) == "number" then return s, e, true, A.Safe(name) end
    end
    return nil
end

local bars = {}
local function barFor(parent)
    local b = bars[parent]
    if b then return b end
    b = CreateFrame("StatusBar", nil, parent)
    b:SetPoint("BOTTOMLEFT", parent, "BOTTOMLEFT", 0, 0)
    b:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 0)
    b:SetHeight(CE.HEIGHT)
    b:SetFrameLevel(parent:GetFrameLevel() + 6)
    b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    b:SetStatusBarColor(1, 0.82, 0.1, 1)
    b:SetMinMaxValues(0, 1)
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetAllPoints()
    b.back:SetColorTexture(0, 0, 0, 0.7)
    b:Hide()
    bars[parent] = b
    return b
end
CE._bars = bars   -- (tests)
CE.BarFor = barFor   -- (PressFace.lua makes every face's ahead of a fight)

-- (0.35.992) Pure: the faces the bar is drawn on, as the game does on its own action buttons: the ones that
-- hold the spell being cast. all: { [id] = frame } (frame.faceSpell: what it shows, PressFace.lua);
-- name: the spell being cast (nil: the game hid it); visible(frame); fallback: the frame that takes it when
-- no face holds the spell (button 1's picture: a cast from your own bars still shows).
function CE.FacesFor(all, name, visible, fallback)
    local out = {}
    if type(name) == "string" then
        for _, f in pairs(all or {}) do
            if f.faceSpell == name and (not visible or visible(f)) then out[#out + 1] = f end
        end
    end
    if #out == 0 and fallback and (not visible or visible(fallback)) then out[1] = fallback end
    return out
end
local function isVisible(f) return f.IsVisible and f:IsVisible() and true or false end

local driver = CreateFrame("Frame")
local up = {}   -- { [bar] = true } the bars showing
ns.perf.SetOnUpdate(driver, function()
    local s, e, channel, name = CE.Now()
    local p = CE.Progress(s, e, GetTime() * 1000, channel)
    if not p then
        for b in pairs(up) do b:Hide(); up[b] = nil end
        return
    end
    local PF = ns.pressFace
    local want = {}
    for _, parent in ipairs(CE.FacesFor(PF and PF.Faces and PF.Faces() or nil, name, isVisible, _G.FlowRotationIcon)) do
        local b = barFor(parent)
        b:SetValue(p)
        if not b:IsShown() then b:Show() end
        want[b] = true
    end
    for b in pairs(up) do if not want[b] then b:Hide() end end
    up = want
end)
