-------------------------------------------------------------------------------
-- Flow - BuffsFight.lua
-- (26.53.207) Flow Buffs' debuffs in a fight. The game tells an add-on nothing of what lands on you while a fight goes on, so until now a
-- debuff you got in one wasn't in Flow Buffs before the fight was over. With the game's own debuffs out of sight (Frames/Hide.lua) it
-- would have been nowhere. The game has a list for add-ons that it fills by itself (as on Flow's unit frames: Frames/Auras.lua), and it
-- takes a name, a time and a bar: so these rows are drawn as Flow Buffs draws its own, and look the same.
--
-- It stands where the debuffs start, after your buffs or beside them (26.53.247: in the size and look of their own), from the moment the game won't say till it says again. Flow never learns what's in
-- it. It's made and placed out of a fight only, and hangs from the screen, not from Flow Buffs: whatever the game locks about it in a
-- fight, Flow Buffs goes on moving and drawing.
--
--   ns.buffsFight.Follow(strip, lay, o)  out of a fight: where and how big (lay: B.Layout's answer for the debuffs) and how (o: B.LayoutOpts)
--   ns.buffsFight.See(on)                in sight or not
--   ns.buffsFight.Ready()                can it stand in, as Flow Buffs is set now?
-------------------------------------------------------------------------------

local _, ns = ...
local B = ns.buffStrip
local BF = {}
ns.buffsFight = BF

BF.ALL = 16              -- rows at most, where you chose "all"
BF.RED = { 0.85, 0.15, 0.15 }
BF.boxes = {}            -- look -> the game's list for it (one's size is fixed once it's made)
-- (A self-test has none of the game's lists made, unless it's about them: `refused` nil and ns.auraArea.NewBox stood in.)
ns:Register("testAside", "Flow Buffs in a fight", { of = function() return BF end, empty = { "boxes" }, none = { "now", "host", "seen", "where" }, keep = { "refused" },
    start = function(t) t.refused = "a test" end })

function BF.Fight() return InCombatLockdown() and true or false end
function BF.Ready() return BF.now ~= nil and BF.refused == nil end

-- One row, filled by the game. (It calls this as it makes each, in a fight too.)
function BF.Row(b, o)
    local AR, list = ns.auraArea, o.style == "list"
    local bar = list and ns.ui.Bar(b, { area = "buffs" }) or nil
    if bar then ns.bars._bars[bar] = nil end    -- (the game's from here on: another bar style is another list, BF.Follow)
    B.Parts(b, bar)
    B.Shape(b, o.style, o.size, o.width)
    if list then b.bar:SetStatusBarColor(BF.RED[1], BF.RED[2], BF.RED[3], 0.9) end
    AR.Do(b, "SetMouseClickEnabled", false)
    local ok = AR.Do(b, "SetIcon", b.icon)
    if list then
        ok = AR.Do(b, "SetSpellName", b.name) and ok
        ok = AR.Do(b, "SetDurationText", b.right) and ok
        local way = Enum and Enum.StatusBarTimerDirection
        AR.Do(b, "SetDurationBar", b.bar, way and { direction = way.RemainingTime } or nil)
    else ok = AR.Do(b, "SetDurationText", b.under) and ok end
    return ok
end
-- The game's list can't be had, or one of its rows went wrong: the game's own debuffs are in sight again, in a fight too.
function BF.Broke(err)
    if BF.refused then return end
    BF.refused = tostring(err)
    ns.fallBack.Note("Flow Buffs in a fight", BF.refused)
    BF.See(false)
    ns.frameHide.Buffs()
end

-- o: { style, size, width, order }
local function make(o)
    local AR = ns.auraArea
    if not BF.host then
        BF.host = CreateFrame("Frame", nil, UIParent)
        BF.host:SetSize(1, 1)
        BF.host:SetFrameStrata("LOW")
        BF.host:Hide()
    end
    local ok, box = pcall(AR.NewBox, BF.host)
    if not (ok and type(box) == "table" and box.AddAuraGroup) then return nil, "no list for add-ons: " .. tostring(ok and "not one" or box) end
    local look = { style = o.style, size = o.size, width = o.width }
    local w, h, gx, gy = B.Cell(o.style, o.size, o.width)
    local put = { elementSpacing = gx, lineSpacing = gy, elementWidth = w, elementHeight = h }
    -- (The game can't order them by how long they last; in its own order what's new comes last, so the others stay.)
    local sort = type(AuraContainerSortMethod) == "table" and AuraContainerSortMethod[o.order == "soonest" and "Expiration" or "Default"] or nil
    local did, err = AR.Do(box, "AddAuraGroup", "all", "HARMFUL", { maxFrameCount = BF.Most(), sortMethod = sort, layout = put,
        initializeFrame = function(b)
            local fine, why = pcall(BF.Row, b, look)
            if not fine or not why then BF.Broke(fine and ns.auraArea.stats.why or why) end
        end })
    if not did then box:Hide() return nil, err end
    AR.Do(box, "SetUnit", "player")
    return box
end
function BF.Most()
    local n = B.DebuffCount()
    return n > 0 and n < BF.ALL and n or BF.ALL
end

-- As Flow Buffs is now.
function BF.Follow(strip, lay, o)
    if BF.refused or BF.Fight() then return end
    local order = o.order == "soonest" and "soonest" or "game"
    local key = table.concat({ lay.style, lay.size, lay.width, ns.bars.Style("buffs"), order }, ":")
    local box = BF.boxes[key]
    if not box then
        local err
        box, err = make({ style = lay.style, size = lay.size, width = lay.width, order = order })
        if BF.refused then return end
        if not box then BF.Broke(err) return end
        BF.boxes[key] = box
    end
    if BF.now and BF.now ~= box then BF.now:Hide() end
    local AR, point = ns.auraArea, lay.point
    local up, left = point:find("BOTTOM", 1, true) ~= nil, point:find("RIGHT", 1, true) ~= nil
    local x, y = left and strip:GetRight() or strip:GetLeft(), up and strip:GetBottom() or strip:GetTop()
    if not (x and y) then return end
    x, y = x + lay.x, y + lay.y
    local where = string.format("%s %s %d %d %.1f %.1f %.3f", key, point, lay.cols, BF.Most(), x, y, strip:GetScale())
    if BF.now == box and BF.where == where then return end
    BF.now, BF.where = box, where
    BF.host:SetScale(strip:GetScale())
    BF.host:ClearAllPoints()
    BF.host:SetPoint(point, UIParent, "BOTTOMLEFT", x, y)
    box:ClearAllPoints()
    box:SetPoint(point, BF.host, point, 0, 0)
    AR.Do(box, "SetAuraGroupMaxFrameCount", "all", BF.Most())
    local way = AnchorUtil and AnchorUtil.FlowDirection
    if way then
        AR.Do(box, "SetFlowLayoutAnchorPoint", point)
        AR.Do(box, "SetFlowLayoutGrowthDirection", left and way.Left or way.Right, up and way.Up or way.Down)
    end
    AR.Do(box, "SetFlowLayoutMaximumLineSize", lay.lineW + 0.5)
    box:Show()
end

-- (If the game locks it in a fight only its alpha may change then: it's up, unseen, before the fight begins.)
local function locked() return ns.api.Safe(BF.host:IsProtected()) == true end
function BF.See(on)
    if not BF.host then return end
    on = on and BF.Ready()
    if BF.seen == on then return end
    BF.seen = on
    BF.host:SetAlpha(on and 1 or 0)
    if not (BF.Fight() and locked()) then BF.host:SetShown(on) end
    if on and BF.now then ns.auraArea.Do(BF.now, "UpdateAllAuras") end
end
ns:On("PLAYER_REGEN_DISABLED", function()
    if BF.host and BF.Ready() and not BF.seen and locked() then BF.host:SetAlpha(0); BF.host:Show() end
end)

function BF.Line()
    return string.format("Flow Buffs in a fight: debuffs %s%s", not BF.now and "not asked for" or BF.refused and "not filled" or "filled by the game",
        BF.refused and " (" .. BF.refused .. ")" or "")
end
