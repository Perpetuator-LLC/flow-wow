-------------------------------------------------------------------------------
-- Flow - UI/BarFills.lua
-- (26.53.252) The fills a bar of Flow's can have, over the flat one and the game's (Bar.lua): "it'd be nice if the user could pick those
-- instead of this-or-that selection: a dropdown of all the different ones, with different textures to fill".
--
-- Another one is three lines here, and its picture: Modules/UI/Art/Fill<Name>.tga, in greys (the bar's colour tints it), and Fill<Name>Thin.tga
-- for bars of up to BS.THIN pixels. Flow's own are all drawn by tools\make-bar-fills.ps1, a formula each; never another add-on's or the game's.
--   order: where it stands in the list. thin: its picture on a thin bar ("flat": it's the flat one there; none: the same picture).
-------------------------------------------------------------------------------

local _, ns = ...
local ART = "Interface\\AddOns\\Flow\\Modules\\UI\\Art\\"

ns:Register("barStyle", "soft", { order = 2, label = "Soft edge", texture = ART .. "FillSoft", thin = ART .. "FillSoftThin",
    tip = "Flat, with a shadow along its upper and lower edge, as if they curved away." })
ns:Register("barStyle", "round", { order = 3, label = "Rounded", texture = ART .. "FillRound", thin = ART .. "FillRoundThin",
    tip = "Round like a pipe, lit from above." })
ns:Register("barStyle", "middle", { order = 4, label = "Bright middle", texture = ART .. "FillMiddle", thin = ART .. "FillMiddleThin",
    tip = "Brightest along the middle, darker to both edges." })
ns:Register("barStyle", "polished", { order = 5, label = "Polished", texture = ART .. "FillPolished", thin = ART .. "FillPolishedThin",
    tip = "A bright upper half and a darker lower one, like glass." })
ns:Register("barStyle", "down", { order = 6, label = "Fade down", texture = ART .. "FillDown", thin = ART .. "FillDownThin",
    tip = "Bright at the top, darker toward the bottom." })
ns:Register("barStyle", "pressed", { order = 7, label = "Pressed in", texture = ART .. "FillPressed", thin = ART .. "FillPressedThin",
    tip = "A shadow from the top edge, as if the bar lay a little deeper." })
ns:Register("barStyle", "lit", { order = 8, label = "Lit edge", texture = ART .. "FillLit", thin = ART .. "FillLitThin",
    tip = "Flat, with a thin bright line along the top." })
