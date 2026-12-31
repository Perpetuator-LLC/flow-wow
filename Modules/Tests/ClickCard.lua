-------------------------------------------------------------------------------
-- Flow - Tests/ClickCard.lua
-- The card beside the cursor that says what your clicks cast (Modules/ClickHint.lua): as big as its words, the same
-- room on the left and the right, and above and below (26.53.113).
-------------------------------------------------------------------------------

local _, ns = ...
local with = ns.tests.With

ns:Register("test", "click hint: the card's size comes from where its rows stand, for one to five of them", function(t)
    local CH = ns.clickHint
    for n = 1, 5 do
        for _, name in ipairs({ 12, 71.3, 190 }) do
            local keys, names = {}, {}
            for i = 1, n do keys[i], names[i] = 24, 12 end
            names[n] = name
            local width, height, iconAt, middle = CH.Layout(keys, names)
            local what = n .. " rows, a name of " .. name .. ": "
            t:near(width - (iconAt + CH.ICON + CH.GAP + name), CH.PAD, 1, what .. "right of the longest name, as much as left of the buttons")
            t:near(middle[1] - CH.ICON / 2, CH.PAD, 0.01, what .. "above the first icon")
            t:near(height - (middle[n] + CH.ICON / 2), CH.PAD, 0.01, what .. "below the last one, the same")
        end
    end
    local _, _, usual = CH.Layout({ 24 }, { 50 })
    local _, _, moved = CH.Layout({ 24, 33 }, { 50, 50 })
    t:eq(moved - usual, 33 - CH.KEY, "a wide button (MB10): the icons move over for it")
end)

-- The card itself, painted by the cursor and hidden again.
ns:Register("test", "click hint: the card is as wide as its longest spell, the first time and when a longer one comes", function(t)
    local CH = ns.clickHint
    local BUTTONS = { "LMB", "MMB", "RMB", "MB4", "MB5" }
    local function rows(...)
        local out = {}
        for i, name in ipairs({ ... }) do out[i] = { button = BUTTONS[i], text = name, icon = 136081 } end
        return out
    end
    local ok, err = pcall(function()
        local function check(what, ...)
            CH.Paint(rows(...))
            local card, n, longest = _G.FlowClickHint, select("#", ...), 0
            for i = 1, n do longest = math.max(longest, CH.Wide(card.rows[i].text) or 0) end
            t:ok(longest > 0, what .. ": the names have a width")
            t:near(card:GetWidth(), 2 * CH.PAD + CH.KEY + 2 * CH.GAP + CH.ICON + longest, 1.5, what .. ": as wide as its longest name")
            t:near(card:GetHeight(), 2 * CH.PAD + n * CH.ICON + (n - 1) * CH.BETWEEN, 0.5, what .. ": as tall as its rows")
            local right = 0
            for i = 1, n do right = math.max(right, card.rows[i].text:GetRight() or 0) end
            if right > 0 and card:GetRight() then   -- (where things really stand: the game only)
                t:near(card:GetRight() - right, CH.PAD, 2, what .. ": on the screen, the room on the right")
                t:near(card.rows[1].key:GetLeft() - card:GetLeft(), CH.PAD, 1, what .. ": and on the left")
                t:near(card:GetTop() - card.rows[1].icon:GetTop(), CH.PAD, 1, what .. ": above")
                t:near(card.rows[n].icon:GetBottom() - card:GetBottom(), CH.PAD, 1, what .. ": and below")
            end
            return card
        end
        check("one short name", "Rend")
        check("the player's three", "Rejuvenation", "Rebirth", "Regrowth")
        check("a longer one in a row used before", "Rend", "Greater Blessing of Sanctuary")
        check("five", "Rend", "Regrowth", "Rebirth", "Healing Touch", "Mark of the Wild")
        local card = check("back to one", "Rend")
        t:ok(not card.rows[2].text:IsShown(), "the rows left over are hidden")

        -- The first look finds no width yet: the next one, a moment later with the same words, puts it right.
        local wide = CH.Wide
        with(CH, "Wide", function() return nil end, function() CH.Paint(rows("Greater Blessing of Sanctuary")) end)
        local early = card:GetWidth()
        CH.Paint(rows("Greater Blessing of Sanctuary"))
        t:ok(card:GetWidth() > early + 1, "a name not measured the first time: the card grows at the next look")
        t:near(card:GetWidth(), 2 * CH.PAD + CH.KEY + 2 * CH.GAP + CH.ICON + (wide(card.rows[1].text) or 0), 1.5, "to all of it")
    end)
    CH.Paint(nil)
    t:ok(ok, "painted without an error: " .. tostring(err))
    t:ok(not (_G.FlowClickHint and _G.FlowClickHint:IsShown()), "and hidden again")
end)
