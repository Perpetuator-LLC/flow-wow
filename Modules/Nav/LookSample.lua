-------------------------------------------------------------------------------
-- Flow - Nav/LookSample.lua
-- (26.53.294) Flow Look's small button in Flow Edit Mode while it's put away (nothing to look for), so that it can be moved and sized at any
-- time; and back to its first place. docs/proposals/HUD-GAPS.md.
--
-- Flow Look's button is a secure one with a key and a macro. This is a plain picture of it in its place: a click on it targets, casts and marks
-- nothing, and the button itself isn't shown for it, nor its key touched. Where you put the picture is where the button comes up; in a fight, when
-- the game moves no secure button, the button follows at the end of it. With a button of yours that does Flow Look's work there is no picture:
-- the small one doesn't come then.
-------------------------------------------------------------------------------

local _, ns = ...
local L = ns.look
local sample

-- Pure: does it stand? editing: Flow Edit Mode is on; up: the button itself is there; stoodIn: a button of yours does its work.
function L.SampleWanted(editing, up, stoodIn) return (editing and not up and not stoodIn) and true or false end

-- The button itself (nil before it's made). Asked for only here, so that a self-test can have one of its own.
function L.Small() return _G.FlowLookButton end
-- What stands there: the button, or its picture in Flow Edit Mode.
function L.Standing() return sample and sample:IsShown() and sample or L.Small() end

-- The button goes where its picture is: at once, or at the end of the fight. fight: stands in for the game's lockdown (tests).
function L.Follow(fight)
    ns.AfterCombat("Flow Look: its place", function()
        if L.Small() then L.Stand(L.Small()) end
    end, fight)
end

local function build()
    sample = CreateFrame("Frame", "FlowLookSample", UIParent)
    sample:SetFrameStrata("MEDIUM")
    sample:Hide()
    L.DrawFace(sample)
    sample.icon:SetTexture(L.ICON)
    sample.text:SetText("Flow Look")
    L.Stand(sample)
    sample.handle = ns:MoveHandle(sample, L.HandleOpts(L.Follow))
end

-- Flow's panel in a dungeon steps aside for it, as for the button.
local function aside()
    local p = _G.FlowInsideView
    if p and p:IsShown() then ns.insideView.Hang() end
end

-- Flow Edit Mode began or ended (EditFrames.lua), or the button came or went.
function L.Sample()
    local b, editing = L.Small(), ns.ButtonsEditing()
    local want = editing and L.SampleWanted(true, b and b:IsShown(), L.StoodIn(L.Host()))
    local up = sample ~= nil and sample:IsShown()
    if want and not up then
        if not sample then build() end
        L.Stand(sample)
        sample:Show()
    elseif up and not want then sample:Hide()
    else return end
    sample.handle:Refresh()
    if editing then ns.editFrames.Ensure() end         -- (the page's handle is that of the one that stands)
    aside()
end

-- Back to its first place, under the arrow. (Its size: "Reset size" on its page.)
function L.Home(fight)
    ns.db.look.point = nil
    if sample then L.Stand(sample) end
    L.Follow(fight)
    aside()
end
