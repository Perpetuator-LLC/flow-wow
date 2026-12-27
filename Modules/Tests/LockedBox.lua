-- Self-tests for locked boxes (Modules/Items/LockedBox.lua, BagRoom.lua, 26.52.79).
-- "The game was also telling me to ... hotkey push to open it, but it won't open because it's locked."
-- Same harness as Modules/Tests.lua. The boxes are made up; only Flow's own functions stand in.

local _, ns = ...
local with = ns.tests.With
local LB, BR = ns.lockedBox, ns.bagRoom

local IRON = { { left = "Iron Lockbox" }, { left = "Locked" }, { left = "Requires Pick Lock (70)" } }

ns:Register("test", "locked box: the lock is read from its words, in the game's own word for it", function(t)
    local lock = LB.Lock(IRON, "Locked")
    t:ok(lock and lock.skill == 70 and lock.what == "Pick Lock", "Requires Pick Lock (70)")
    t:ok(LB.Lock({ { left = "Eisen" }, { left = "|cffff2020Verschlossen|r" }, { left = "Benötigt Schlossknacken (70)" } }, "Verschlossen").skill == 70, "another language: its word, the number")
    t:eq(LB.Lock({ { left = "Iron Lockbox" }, { left = "<Right Click to Open>" } }, "Locked"), nil, "a rogue picked it: no lock left")
    t:eq(LB.Lock({ { left = "Locked Diary" }, { left = "Use: Reads the Locked page" } }, "Locked"), nil, "the word in a name isn't a lock")
    t:eq(LB.Lock(nil, "Locked"), nil, "no tooltip: can't say")
    local keyed = LB.Lock({ { left = "Locked" }, { left = "Requires Jade Key" } })
    t:ok(keyed.what == "Jade Key" and keyed.skill == nil, "one that asks for a key names it")
end)

ns:Register("test", "locked box: your own Pick Lock or key when you have it, else who opens it", function(t)
    local lock = LB.Lock(IRON, "Locked")
    local function say(o) return LB.Words(lock, LB.Opener(lock, o)) end
    t:eq(say({}), "a rogue with lockpicking 70 opens it", "nothing of yours")
    t:eq(say({ picks = true, skill = 100 }), "your Pick Lock opens it", "a rogue with the skill")
    t:eq(say({ picks = true }), "your Pick Lock opens it", "a rogue whose skill can't be read")
    t:eq(say({ picks = true, skill = 40 }), "your lockpicking is 40, it needs 70", "a rogue without it yet")
    t:eq(say({ keys = { { name = "Golden Skeleton Key", opens = 125 } } }), "your Golden Skeleton Key opens it", "a key that reaches it")
    t:eq(say({ keys = { { name = "Silver Skeleton Key", opens = 25 } } }), "a rogue with lockpicking 70 opens it", "a key that doesn't")
    t:eq(say({ keys = { { name = "Some Key" } } }), "a rogue with lockpicking 70 opens it", "a key that says nothing of locks isn't named")
    t:ok(type(LB.Yours()) == "table", "yours are read")
end)

ns:Register("test", "locked box: kept with what it needs and fetches; the auction house when that clearly pays", function(t)
    local coin = function(c) return c .. "c" end
    local v = LB.Verdict("a rogue opens it", false, { action = "sell", price = {} }, LB.Worth(nil, 87, coin))
    t:ok(v.action == "keep" and v.reason == "locked: a rogue opens it; a vendor gives 87c as it is", tostring(v.reason))
    t:eq(LB.Verdict("x", false, { action = "ah", price = { worth = true } }, nil).action, "ah", "an auction price that pays: there")
    t:eq(LB.Verdict("x", false, { action = "ah", price = { held = true } }, nil).action, "keep", "no price known: kept")
    v = LB.Verdict("your Pick Lock opens it", true, { action = "ah", price = { worth = true } }, "a vendor gives 87c as it is")
    t:ok(v.action == "keep" and v.mine and v.reason == "locked: your Pick Lock opens it", "yours to open: kept, no price talk")
end)

-- One row of the bags as Flow reads them, made up.
local function bags(slots, fn)
    with(BR, "Slots", function() return slots end, function()
        BR.Forget()
        fn()
    end)
    BR.Forget()
end
local function rows()
    local out = {}
    for _, a in ipairs(ns:Get("advisor", "bagRoom").check() or {}) do out[#out + 1] = a.text end
    return table.concat(out, "\n")
end

ns:Register("test", "locked box: no press and no \"Open\" line for it; said once, low", function(t)
    local slot = { id = 999804, name = "Test Lockbox", count = 1, open = false, locked = LB.Lock(IRON, "Locked"), link = "x", bag = 0, slot = 1 }
    local again = { id = 999804, name = "Test Lockbox", count = 1, open = false, locked = slot.locked, link = "x", bag = 0, slot = 2 }
    with(ns.disposition, "Decide", function() return { action = "keep", rule = "lockedBox", reason = "locked: a rogue with lockpicking 70 opens it" } end, function()
        bags({ slot, again }, function()
            t:eq(#BR.OpensNow(), 0, "nothing for the key")
            local text = rows()
            local _, n = text:gsub("Test Lockbox is locked: a rogue", "")
            t:eq(n, 1, "one line for two of them: " .. text)
            t:ok(not text:find("Open 1 x", 1, true), "no Open line")
            for _, a in ipairs(ns:Get("advisor", "bagRoom").check()) do
                if a.text:find("Test Lockbox", 1, true) then t:ok(a.importance < 30 and a.hideAs ~= nil, "low, and it can be hidden for good") end
            end
        end)
    end)
end)

ns:Register("test", "locked box: click: a press that does nothing isn't offered again until the bags change", function(t)
    t:ok(LB.Nothing({ moves = 3, count = 1 }, { moves = 3, count = 1 }), "nothing moved, still there: nothing happened")
    t:ok(not LB.Nothing({ moves = 3, count = 1 }, { moves = 4, count = 1 }), "loot came up: it opened")
    t:ok(not LB.Nothing({ moves = 3, count = 2 }, { moves = 3, count = 1 }), "one fewer: it opened")
    t:ok(not LB.Nothing({ moves = 3, count = 1 }, { moves = 3, count = 1 }, true), "still opening it: wait")
    -- The step's own click hook, as the Flow key runs it just before the press.
    local asked
    with(LB, "Pressed", function(id) asked = id end, function()
        bags({ { id = 999805, name = "Test Clam", count = 2, open = true, bag = 0, slot = 1 } }, function()
            local step
            with(BR, "On", function() return true end, function() step = ns:Get("action", "bag:open").get({}) end)
            if step then   -- (nil with full bags, or while you're dead)
                t:ok(pcall(step.before), "pressing it runs")
                t:eq(asked, 999805, "and the press is watched")
            end
        end)
    end)
end)
