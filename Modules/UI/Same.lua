-------------------------------------------------------------------------------
-- Flow - UI/Same.lua
-- (26.53.72) Only what's new is written on a frame.
--
-- A list that's kept up to date twice a second said the same thing to the game each time: the same words on 26 rows, the
-- same places, the same colours. The game does all of it again whether or not it's new: new words are measured, and
-- a frame put where it stood already has everything fastened to it placed again. The Flow Router's rows took 6 ms
-- each time that way, and 62 ms once.
--
--   ns.ui.Say(fontString, words)        its words. -> true when they were new
--   ns.ui.Across(frame, y, x)           across its parent, `x` in from both sides, `y` from the top
--   ns.ui.New(frame, key, a, b, ...)    pure: is this another look than the last one under that key? (up to eight values)
--
-- Only for frames whose words and places nobody else sets: what was last said is kept on the frame.
-------------------------------------------------------------------------------

local _, ns = ...
local U = ns.ui

function U.Say(fs, words)
    if fs.flowSaid == words then return false end
    fs.flowSaid = words
    fs:SetText(words)
    return true
end
function U.Across(f, y, x)
    x = x or 8
    if f.flowY == y and f.flowX == x then return false end
    f.flowY, f.flowX = y, x
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", x, y)
    f:SetPoint("TOPRIGHT", -x, y)
    return true
end
function U.New(f, key, a, b, c, d, e, g, h, i)
    local looks = f.flowLooks
    if not looks then looks = {}; f.flowLooks = looks end
    local was = looks[key]
    if was and was[1] == a and was[2] == b and was[3] == c and was[4] == d and was[5] == e and was[6] == g and was[7] == h and was[8] == i then
        return false
    end
    if not was then was = {}; looks[key] = was end
    was[1], was[2], was[3], was[4], was[5], was[6], was[7], was[8] = a, b, c, d, e, g, h, i
    return true
end
