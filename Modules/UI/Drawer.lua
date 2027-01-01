-------------------------------------------------------------------------------
-- Flow - UI/Drawer.lua
-- (26.53.167) A heading that opens like a drawer: a bar you click, and under it a light panel that holds what belongs to it.
--
-- "It just looks like the bottom, the regular steps that we're following as part of our route bleeds right into the on your
-- way parts ... made that look like it was a container that opened under the on your way, and then it was just like a drawer
-- under it."
--
--   ns.ui.FoldSign(texture, folded)               the + or - of a heading that folds, in every Flow window the same one
--   local d = ns.ui.Drawer(parent, { left = 4, right = 4, edge = true, faint = 0.6 })
--   d:Put(top, lid, bottom)                       the bar's top and height, and where the panel under it ends, from the
--                                                 parent's top (down is minus); no bottom: folded, the bar alone
--   d:Hide()
--
-- Flat: two tints of one colour over the window's own ground (ns.theme.DRAWER), and with `edge` a thin line where the panel
-- ends; `faint`: only that much of them, for a window the world shows through. They're pictures on the parent itself, so its rows, buttons and what lights up under the mouse stand over them, and
-- nothing under the mouse changes. Written again only when it stands somewhere else (UI/Same.lua).
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

U.FOLD_SIGN = { shut = "Interface\\Buttons\\UI-PlusButton-Up", open = "Interface\\Buttons\\UI-MinusButton-Up" }
function U.FoldSign(tex, folded)
    folded = folded and true or false
    if not U.New(tex, "fold", folded) then return false end
    tex:SetTexture(folded and U.FOLD_SIGN.shut or U.FOLD_SIGN.open)
    return true
end

function U.Drawer(parent, opts)
    opts = opts or {}
    local left, right = opts.left or 4, opts.right or 4
    local d, look = {}, ns.theme.DRAWER
    local function part(c, layer)
        local t = parent:CreateTexture(nil, layer)
        t:SetColorTexture(c[1], c[2], c[3], c[4] * (opts.faint or 1))
        t:Hide()
        return t
    end
    d.lid, d.panel = part(look.lid, "BORDER"), part(look.panel, "BORDER")
    d.edge = opts.edge and part(look.edge, "ARTWORK") or nil
    local function put(t, top, height)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", left, top)
        t:SetPoint("TOPRIGHT", -right, top)
        t:SetHeight(height)
    end
    function d:Put(top, lid, bottom)
        local open = bottom ~= nil and top - lid > bottom
        if U.New(self, "at", top, lid, open and bottom or nil) then
            put(self.lid, top, lid)
            if open then
                put(self.panel, top - lid, top - lid - bottom)
                if self.edge then put(self.edge, bottom + 1, 1) end
            end
        end
        self.lid:Show()
        self.panel:SetShown(open)
        if self.edge then self.edge:SetShown(open) end
    end
    function d:Hide()
        self.lid:Hide(); self.panel:Hide()
        if self.edge then self.edge:Hide() end
    end
    return d
end
