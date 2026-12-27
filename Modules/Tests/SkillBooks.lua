-- Self-tests for 26.52.89: a skill book is something you use up, never something you wear (Items/SkillBoosters.lua).
local _, ns = ...

local function tip(...)
    local out = {}
    for i = 1, select("#", ...) do out[i] = { left = (select(i, ...)), right = "" } end
    return out
end
local function link(id, name) return "|cffffffff|Hitem:" .. id .. "::::::::38:::::|h[" .. name .. "]|h|r" end
-- (Item numbers no real thing has: nothing of yours is read or kept.)
local GLOVES, BOOK = link(99000001, "Test Gloves"), link(99000002, "Test Book")
local GLOVES_TIP = tip("Apothecary Gloves", "Hands", "Equip: Increased Herbalism +2.")
local BOOK_TIP = tip("Mining for Beginners", "Use: Increases your Mining skill by 2, up to a maximum of 15.")
local function forget()
    local fn = ns:Get("tipReadAgain", "skillBoosters")
    fn(99000001); fn(99000002)
end

ns:Register("test", "skill books: only what's used up is one, never what you wear", function(t)
    local SB = ns.skillBooks
    t:ok(SB.IsWorn("INVTYPE_HAND") and SB.IsWorn("INVTYPE_2HWEAPON"), "gloves and a pole are worn")
    t:ok(not SB.IsWorn("") and not SB.IsWorn(nil) and not SB.IsWorn("INVTYPE_NON_EQUIP_IGNORE"), "a book isn't")
    t:eq(SB.Book(GLOVES_TIP, true), nil, "Apothecary Gloves")
    t:eq(SB.Book(GLOVES_TIP, false), nil, "and by their Equip line alone, when the slot isn't known")
    t:eq(SB.Book(tip("Big Iron Fishing Pole", "Two-Hand", "+5 Fishing"), true), nil, "a +5 Fishing pole")
    t:eq(SB.Book(tip("Gloves", "Hands", "Mining +2"), true), nil, "enchanted gloves")
    t:eq(SB.Book(tip("Trinket", "Use: Increases your Mining skill by 2, up to a maximum of 15."), true), nil, "worn, with a book's own words")
    local b = SB.Book(BOOK_TIP, false)
    t:ok(b and b.skill == "Mining" and b.amount == 2 and b.cap == 15, "a book, in the game's sentence")
    b = SB.Book(tip("A book", "+2 Mining (up to 15)"), false)
    t:ok(b and b.skill == "Mining" and b.amount == 2 and b.cap == 15, "a book, in short")
    b = SB.Book(tip("A book", "Use: Increases your First Aid skill by 5."), false)
    t:ok(b and b.skill == "First Aid" and b.amount == 5 and b.cap == nil, "a book that names no most")
    t:eq(SB.Book(tip("A stone", "+2 Mining"), false), nil, "a bare +2 Mining: not said to be used up")
    t:eq(SB.Book(tip("A lure", "Use: Increases your Fishing skill by 25 for 10 min."), false), nil, "a lure wears off")
    t:eq(SB.Book(tip("Formula", "Use: Teaches you how to permanently enchant gloves to increase Mining skill by 2."), false), nil, "a recipe")
    t:eq(SB.Book(nil, false), nil, "nothing read")
end)

ns:Register("test", "skill books: advice and tooltip line for a book, none for gear", function(t)
    local SB, G, With = ns.skillBooks, ns.gear, ns.tests.With
    local rank = 10
    local tips, whole = { [GLOVES] = GLOVES_TIP, [BOOK] = BOOK_TIP }, true
    local function rows() return ns:Get("advisor", "skillBoosters").check() end
    local function said(l)
        local n = 0
        ns:Get("itemTip", "skillBoosters")({ AddLine = function() n = n + 1 end, Show = function() end }, l)
        return n
    end
    forget()
    With(G, "TooltipLines", function(_, l) return tips[l] or {}, whole end, function()
    With(SB, "SlotOf", function(id) return id == 99000001 and "INVTYPE_HAND" or "" end, function()
    With(SB, "BagLinks", function() return { GLOVES, BOOK } end, function()
    With(ns.api, "Skill", function() return rank, 75, false end, function()
        for _, c in ipairs({ { 10, "Hold" }, { 13, "best moment" }, { 14, "wastes more" }, { 15, "does nothing now" }, { 40, "does nothing now" } }) do
            rank = c[1]
            local r = rows()
            t:ok(#r == 1 and r[1].text:find(c[2], 1, true) and r[1].text:find("Test Book", 1, true), "at " .. c[1] .. ", the book alone: " .. tostring(r[1] and r[1].text))
            t:eq(said(GLOVES), 0, "no line on the gloves at " .. c[1])
        end
        t:eq(said(BOOK), 1, "a line on the book")
        -- A tooltip still half: its answer isn't kept.
        forget()
        tips[BOOK], whole = tip("Mining for Beginners"), false
        t:eq(#rows(), 0, "half read: nothing said")
        tips[BOOK], whole = BOOK_TIP, true
        t:eq(#rows(), 1, "whole: the book is seen without being told again")
    end) end) end) end)
    forget()
end)

ns:Register("test", "gear: the tooltip keeps gear for a profession you have, at its cap too", function(t)
    local G, With = ns.gear, ns.tests.With
    local rank
    With(G, "TooltipLines", function(_, l) return l == GLOVES and GLOVES_TIP or tip("Gloves", "Hands"), true end, function()
        With(ns.api, "Skill", function() return rank, rank and 225 end, function()
            for _, r in ipairs({ 201, 223, 225 }) do
                rank = r
                local text = G.NoBetterText(GLOVES)
                t:ok(text:find("Keep", 1, true) and text:find("+2 Herbalism", 1, true) and not text:find("Sell", 1, true), "Herbalism " .. r .. ": " .. text)
            end
            t:ok(G.NoBetterText(BOOK):find("Sell", 1, true) ~= nil, "ordinary gear that's no better: sell")
            rank = nil
            t:ok(G.NoBetterText(GLOVES):find("Sell", 1, true) ~= nil, "a profession you don't have: sell")
        end)
    end)
end)
