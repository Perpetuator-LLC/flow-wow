-- Self-tests for what sharing records at a vendor (Modules/Share.lua, 26.53.58). Same harness as Modules/Tests.lua.
-- The vendor is made up, through Flow's own functions; your shared data is put aside and back.

local _, ns = ...

local with = ns.tests.With

local NPC = "Creature-0-4372-1-30-3080-0000A1B2C3"   -- seven parts: the sixth is the NPC, the last its spawn

-- Runs fn with sharing on, `guid`'s window open and these things for sale. fn gets the share data.
local function atVendor(guid, items, fn)
    local db = { optIn = true, install = "8f2c4b1a9d3e7f60" }
    with(ns.db, "share", db, function()
        with(ns.share, "NpcGuid", function() return guid end, function()
            with(ns.api, "MerchantCount", function() return #items end, function()
                with(ns.api, "MerchantItem", function(i) return items[i] end, function() fn(db) end)
            end)
        end)
    end)
end

ns:Register("test", "share: a vendor's things are recorded with the NPC and the price", function(t)
    local S, X, id = ns.share, ns.export, ns.whoGives.NpcIdOfGuid
    t:eq(id(NPC), 3080, "the NPC's number from a seven-part GUID")
    t:eq(id("Creature-0-4372-1-30-3080-0000123456"), 3080, "also when the last part is all digits")
    t:eq(id("Player-4372-0ABCDEF"), nil, "a player: none")
    t:eq(id(nil), nil, "nobody: none")

    local items = { { id = 2692, price = 40, stack = 1, available = -1 }, { id = 4364, price = 48, stack = 5, available = 2 },
                    { id = 9999, price = 0, stack = 1 } }
    atVendor(NPC, items, function(db)
        local ran, n = t:runs("an NPC's window open", S.ReadVendor)
        t:eq(ran and n, 2, "two things with a price; the one without is left out")
        local vendors = db.vendors or {}
        local a, b = X.Parse(vendors["2692:3080"]), X.Parse(vendors["4364:3080"])
        t:ok(a and b, "each is kept by thing and NPC")
        if not (a and b) then return end
        t:ok(a.kind == "vendor" and tonumber(a.item) == 2692 and tonumber(a.npc) == 3080 and tonumber(a.price) == 40, "the thing, the NPC, the price")
        t:ok(tonumber(a.stack) == 1 and a.limited == nil, "no limited stock: not said")
        t:ok(tonumber(b.stack) == 5 and tonumber(b.limited) == 2, "five at a time, two left")
        -- It goes to everyone who shares: nothing about you is in it.
        local may = { kind = true, item = true, npc = true, price = true, stack = true, limited = true, map = true, x = true, y = true }
        for _, r in ipairs({ a, b }) do
            for k, v in pairs(r) do
                t:ok(may[k], "a field that may be shared: " .. tostring(k))
                t:ok(k == "kind" or tonumber(v) ~= nil, "a number, never a name: " .. tostring(k))
            end
        end
    end)
    atVendor(nil, {}, function(db)
        local ran, n = t:runs("no window open", S.ReadVendor)
        t:ok(ran and n == 0 and next(db.vendors or {}) == nil, "nothing recorded")
    end)
    atVendor(NPC, items, function(db)
        db.optIn = false
        local ran, n = t:runs("not sharing", S.ReadVendor)
        t:ok(ran and n == 0 and db.vendors == nil, "not sharing: nothing recorded")
    end)
end)

ns:Register("test", "share: a vendor that can't be read is on the problems list", function(t)
    local S = ns.share
    local function opened(err)
        local noted = {}
        with(ns.problems, "Note", function(kind, where, text) noted[#noted + 1] = { kind = kind, where = where, text = text } return noted[#noted] end, function()
            with(S, "ReadVendor", function() if err then error(err, 0) end return 0 end, function() S.VendorOpened() end)
        end)
        return noted
    end
    t:eq(#opened(nil), 0, "it ran: nothing noted")
    local n = opened("Interface/AddOns/Flow/Modules/Share.lua:308: bad argument #2 to 'tonumber'")
    t:ok(#n == 1 and n[1].kind == "lua error" and n[1].where == "Modules/Share.lua:308", "a Lua error: its file and line")
    n = opened("something else")
    t:ok(#n == 1 and n[1].kind == "share" and not n[1].text:find("something else", 1, true), "anything else: said without its words")
end)
