-------------------------------------------------------------------------------
-- Flow - NotePlaces.lua
-- (26.53.293) Where the cards stand that come up by themselves: a new spell, a zone you haven't picked, a friend's route, a boss's drops... Each had
-- a fixed place of its own, and most couldn't be moved. docs/proposals/HUD-GAPS.md has the list.
--
--   ns.notePlaces.Add("newspell", { name = "Flow Spells", says = "a spell you've just learned", w = 440, at = { "TOP", 0, -140 },
--       save = fn -> the table its place is kept in (point, scale), tick = the start of its switch's words in Flow Settings (none: no switch),
--       hang = which edge of the card stays where its place is ("TOP", "CENTER", "RIGHT"; nil: as in `at`), high = see NP.Moved,
--       menu = true: a right-click on the card itself opens that menu too (one without clicks of its own there) })
--   ns.notePlaces.Put("newspell", card)          as the card is made: from then on it stands at its place
--
-- A card's place is a slim frame that nobody sees. The card hangs from it, so it goes along while you drag, whatever its height is today. In Flow
-- Edit Mode a strip with the card's name stands there: not the card itself, whose buttons do something, and which would hide what's behind it.
-- Ctrl + drag on the card, and Ctrl + wheel, work too, as on the rest of Flow. Right-click the strip: its switch, and back to its first place.
-------------------------------------------------------------------------------

local _, ns = ...
local NP = { list = {} }
ns.notePlaces = NP

NP.H = 24                -- a strip's height: the first places of the cards at the top are further apart than that
local EDGE = { TOP = 1, CENTER = 0.5, RIGHT = 0.5, LEFT = 0.5, BOTTOM = 0 }
local function edge(point) return EDGE[point] or point:find("TOP") and 1 or point:find("BOTTOM") and 0 or 0.5 end

-- Pure: a place that was kept for the card itself (`high` high) as one for its strip, so that the card stays where it was. -> the place
function NP.Moved(point, hang, high)
    return { point[1], point[2], point[3], point[4] + (edge(hang) - edge(point[1])) * (high - NP.H) }
end
local function hangs(d) return d.hang or d.at[1] end
-- Its switch: the tick in Flow Settings it goes by.
local function switch(d)
    for _, def in ipairs(d.tick and ns.settings.extraChecks or {}) do
        if def.label:sub(1, #d.tick) == d.tick then return def end
    end
end
function NP.On(key)
    local def = switch(NP.list[key])
    return def == nil or def.get() and true or false
end

local function place(d)
    local s, save = d.strip, d.save()
    if save.point and not save.strip and d.high then save.point = NP.Moved(save.point, hangs(d), d.high) end
    save.strip = true
    ns.RestorePlace(s, save)
    if not save.point then
        s:ClearAllPoints()
        s:SetPoint(d.at[1], UIParent, d.at[1], d.at[2], d.at[3])
    end
    if d.card then d.card:SetScale(s:GetScale()) end
end
-- Shown while its card is (so that Ctrl finds it), and in Flow Edit Mode while the card may come.
local function paint(key, d)
    local s = d.strip
    local up = d.card ~= nil and d.card:IsShown()
    local stands = ns.ButtonsEditing() and NP.On(key)
    s.FlowBox = up and d.card or nil
    s.look:SetShown(stands and not up)
    s:SetShown(up or stands)
    -- (Over the card, to take the drag; a strip's is under the other handles: the arrow's stands in the same place at first, and goes first.)
    s.handle:SetFrameStrata(up and "FULLSCREEN" or "HIGH")
    s.handle:Refresh()
end
local function strip(key)
    local d = NP.list[key]
    if d.strip then return d.strip end
    local s = CreateFrame("Frame", "FlowNotePlace_" .. key, UIParent)
    d.strip = s
    s:SetSize(d.w, NP.H)
    s:SetFrameStrata("LOW")
    s:Hide()
    s.look = CreateFrame("Frame", nil, s)
    s.look:SetAllPoints()
    local ground = s.look:CreateTexture(nil, "BACKGROUND")
    ground:SetAllPoints()
    ns.theme:PaintGround(ground, 0.8)
    s.words = s.look:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    s.words:SetPoint("CENTER")
    s.words:SetText("|cffffd200" .. d.name .. "|r  " .. d.says)
    place(d)
    ns.Placed(s, function() place(d) end)
    s.handle = ns:MoveHandle(s, { name = d.name, title = d.name, save = d.save, pane = key, editAlso = function() return ns.ButtonsEditing() end,
        also = function() return { d.card } end, menu = function() return NP.OpenMenu(key) end })
    return s
end

-- The card hangs from its place from now on.
function NP.Put(key, card)
    local d = NP.list[key]
    local s = strip(key)
    d.card, s.FlowCard = card, card
    card:SetClampedToScreen(true)
    card:ClearAllPoints()
    card:SetPoint(hangs(d), s, hangs(d))
    card:SetScale(s:GetScale())
    card:HookScript("OnShow", function() paint(key, d) end)
    card:HookScript("OnHide", function() paint(key, d) end)
    if d.menu then
        card:EnableMouse(true)
        card:SetScript("OnMouseUp", function(_, button) if button == "RightButton" then NP.OpenMenu(key) end end)
    end
    paint(key, d)
end
function NP.Strip(key) return NP.list[key].strip end
-- Flow Edit Mode began or ended, or its switch was clicked.
function NP.Sample(key)
    local d = NP.list[key]
    if not d.strip and not (ns.ButtonsEditing() and NP.On(key)) then return end
    strip(key)
    paint(key, d)
end
-- Back to its first place. (Its size: "Reset size" on its page.)
function NP.Home(key)
    local d = NP.list[key]
    d.save().point = nil
    strip(key)
    place(d)
    paint(key, d)
end

function NP.MenuRows(key)
    local d = NP.list[key]
    return ns.menu.SafeRows({
        function() return { title = true, text = d.name } end,
        function()
            local def = switch(d)
            if not def then return nil end
            return { kind = "note", key = "on", text = ns.settings.Plain(def.label), tip = def.tip, stay = true, checked = def.get(), refresh = function(it) it.checked = def.get() end,
                func = function() def.set(not def.get()); NP.Sample(key) end }
        end,
        function() return { kind = "note", key = "home", text = "Back to its first place", func = function() NP.Home(key) end } end,
    }, "note")
end
function NP.OpenMenu(key) return ns.menu:Open(NP.MenuRows(key), { again = function() return NP.MenuRows(key) end }) end

function NP.Add(key, d)
    NP.list[key] = d
    ns:Register("editFrame", key, { name = d.name, frame = function() return d.strip end, own = true, sample = function() NP.Sample(key) end, home = function() NP.Home(key) end })
end
