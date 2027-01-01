-------------------------------------------------------------------------------
-- Flow - UI/Drop.lua
-- (26.53.252) A dropdown: one line with what's picked now, and a click opens the list of them all, each row with a picture of itself. For a
-- choice of many that is made by eye (the bars' fills): "a dropdown of all the different ones".
--
--   local d = ns.ui.Drop(parent)
--   d:Put(def, 190, up)          def: what it picks; 190: how wide; up: the list opens upward, when what shows the choice lies under it
--   def = { words = fn -> what's picked, swatch = fn(texture) (paints the strip beside the words; or none), tip = fn -> { lines },
--           items = fn -> menu rows (ns.menu; a row's own `swatch`, and `try` = fn(true or false): pointed at, and no longer) }
--
-- The list is Flow's menu: a click outside or Escape closes it and nothing has changed. In ns.ui.ChoiceLines it's a row with `drop = def`.
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.DROP_W, U.DROP_H = 196, 16
U.DROP_SWATCH = 84
local ARROW = "Interface\\ChatFrame\\ChatFrameExpandArrow"

function U.Drop(parent)
    local d = CreateFrame("Button", nil, parent)
    d:SetSize(U.DROP_W, U.DROP_H)
    d.bg = d:CreateTexture(nil, "BACKGROUND")
    d.bg:SetAllPoints()
    d.bg:SetColorTexture(0, 0, 0, 0.45)
    d.light = d:CreateTexture(nil, "HIGHLIGHT")
    d.light:SetAllPoints()
    d.light:SetColorTexture(1, 1, 1, 0.10)
    d.swatch = d:CreateTexture(nil, "ARTWORK")
    d.swatch:SetPoint("LEFT", 3, 0)
    d.swatch:SetSize(U.DROP_SWATCH, U.DROP_H - 6)
    d.arrow = d:CreateTexture(nil, "OVERLAY")
    d.arrow:SetSize(10, 10)
    d.arrow:SetPoint("RIGHT", -4, 0)
    d.arrow:SetTexture(ARROW)
    d.label = d:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    d.label:SetPoint("RIGHT", d.arrow, "LEFT", -4, 0)
    d.label:SetJustifyH("LEFT")
    d.label:SetWordWrap(false)
    -- What's picked now, written again.
    function d:Again()
        local def = self.drop
        if not def then return end
        local strip = def.swatch ~= nil
        self.swatch:SetShown(strip)
        if strip then
            local ok, err = pcall(def.swatch, self.swatch)
            if not ok then self.swatch:Hide(); ns:Log("drop", "its picture: " .. tostring(err)) end
        end
        self.label:SetPoint("LEFT", strip and U.DROP_SWATCH + 9 or 6, 0)
        self.label:SetText(def.words())
    end
    function d:Put(def, width, up)
        self.drop, self.up = def, up
        self:SetWidth(width or U.DROP_W)
        if self.arrow.SetRotation then self.arrow:SetRotation(up and math.pi / 2 or -math.pi / 2) end
        self:Again()
    end
    d:SetScript("OnClick", function(self)
        GameTooltip:Hide()
        ns.menu:Open(self.drop.items(), { under = self, up = self.up })
    end)
    ns.TipOnHover(d, function() return d.drop and d.drop.tip and d.drop.tip() or {} end)
    return d
end
