-- Self-tests: what's saved per character comes back after a /reload, a section and a field inside it too (Core.lua, 26.53.155).
local _, ns = ...

-- Flow with only these declared, in this order: { { path, def }, ... }.
local function declares(list)
    return { Each = function()
        local i = 0
        return function() i = i + 1; if list[i] then return list[i][1], list[i][2] or {} end end
    end }
end
-- A logout and a login, `times` over, on tables of the test's own.
local function reload(flow, account, char, times)
    for _ = 1, times or 1 do
        ns.StoreCharacterData(flow, account, char)
        ns.SplitCharacterData(flow, account, char, {})
        ns.AdoptLaterCharacterData(flow, account, char, {})
    end
end

ns:Register("test", "core: a section and a field of it, both kept per character, come back in either order", function(t)
    local later = { later = true, adopt = function() return false end }   -- (crafting, before the game knows your professions)
    for name, list in pairs({
        ["section first"] = { { "crafting" }, { "crafting.aim" } }, ["field first"] = { { "crafting.aim" }, { "crafting" } },
        ["section first, sorted at login"] = { { "crafting", later }, { "crafting.aim" } },
        ["field first, section sorted at login"] = { { "crafting.aim" }, { "crafting", later } },
        ["three deep"] = { { "crafting.aim" }, { "crafting" }, { "crafting.aim.Cooking" } },
    }) do
        local flow, account, char = declares(list), { shared = 1 }, {}
        ns.SplitCharacterData(flow, account, char, {})
        account.crafting = { Cooking = { rank = 40 }, aim = { Cooking = "pace" } }
        reload(flow, account, char, 2)
        local c = account.crafting or {}
        t:eq(c.aim and c.aim.Cooking, "pace", name .. ": the aim after two reloads")
        t:eq(c.Cooking and c.Cooking.rank, 40, name .. ": and the rest of its section")
        t:eq(account.shared, 1, name .. ": what's shared, untouched")
        -- Cleared, it stays cleared.
        if c.aim then c.aim = nil end
        reload(flow, account, char)
        t:eq(account.crafting and account.crafting.aim, nil, name .. ": taken away, it doesn't come back")
        -- Saved by a Flow from before: only inside its section.
        char = { data = { crafting = { aim = { Cooking = "cap" } } }, adopted = { crafting = true, ["crafting.aim"] = true } }
        account = { charSplit = { crafting = true, ["crafting.aim"] = true } }
        ns.SplitCharacterData(flow, account, char, {})
        t:eq(account.crafting.aim and account.crafting.aim.Cooking, "cap", name .. ": one still inside its section is taken from there")
        -- Another character finds none of it.
        ns.StoreCharacterData(flow, account, char)
        ns.SplitCharacterData(flow, account, {}, {})
        t:eq(account.crafting, nil, name .. ": nothing of it for another character")
    end
end)

ns:Register("test", "core: a field keeps its own when its section is sorted from the old shared data", function(t)
    local copy = function(old) return old end
    for name, list in pairs({ ["section first"] = { { "a", { later = true, adopt = copy } }, { "a.b" } }, ["field first"] = { { "a.b" }, { "a", { later = true, adopt = copy } } } }) do
        local flow, account, char = declares(list), { a = { b = "old", c = "old" } }, { data = { ["a.b"] = "mine" } }
        ns.SplitCharacterData(flow, account, char, {})
        t:eq(account.a and account.a.b, "mine", name .. ": this character's own")
        ns.AdoptLaterCharacterData(flow, account, char, {})
        t:ok(account.a.b == "mine" and account.a.c == "old", name .. ": still, with the rest of the section taken from before")
    end
    -- Each parked whole, whichever is first: both can still sort it.
    for name, list in pairs({ ["section first"] = { { "a" }, { "a.b", { adopt = copy } } }, ["field first"] = { { "a.b", { adopt = copy } }, { "a" } } }) do
        local account = { a = { b = "old", c = "old" } }
        ns.SplitCharacterData(declares(list), account, {}, {})
        t:ok(account.a and account.a.b == "old" and account.a.c == nil, name .. ": only what the field's own rule keeps")
    end
end)

ns:Register("test", "core: everything Flow declares per character survives two reloads", function(t)
    local account, char, paths, lost = {}, { adopted = {} }, {}, {}
    for path in ns:Each("charData") do
        paths[#paths + 1] = path
        char.adopted[path] = true   -- (nothing to sort from before)
    end
    ns:SplitCharacterData(account, char, {})
    -- A mark in each: in a section beside its fields.
    for _, path in ipairs(paths) do
        local at = ns._getPath(account, path)
        if type(at) ~= "table" then at = {}; ns._setPath(account, path, at) end
        at.mark = path
    end
    reload(ns, account, char, 2)
    for _, path in ipairs(paths) do
        local at = ns._getPath(account, path)
        if type(at) ~= "table" or at.mark ~= path then lost[#lost + 1] = path end
    end
    t:ok(#paths > 100, "all of them looked at (" .. #paths .. ")")
    t:eq(table.concat(lost, ", "), "", "lost at a reload")
end)

ns:Register("test", "core: the aim chosen for a profession is there after a /reload", function(t)
    local CA = ns.craftAim
    local char = { adopted = {} }
    for path in ns:Each("charData") do char.adopted[path] = true end
    -- As it was saved until 26.53.154: bought for (kept in another section), and its aim only inside "crafting".
    char.data = { prof = { choice = { ["First Aid"] = "fast" }, aimed = true }, crafting = { aim = { ["First Aid"] = "pace" } } }
    local account = {}
    ns:SplitCharacterData(account, char, {})
    for i = 1, 3 do
        t:eq(CA.Of(account.prof.choice["First Aid"], account.crafting.aim and account.crafting.aim["First Aid"]), "pace", "keep pace with my level, load " .. i)
        reload(ns, account, char)
    end
end)

ns:Register("test", "crafting aim: the diagnostics say when it was set, and a lost one is a problem, once", function(t)
    local CA, PB = ns.craftAim, ns.problems
    local load, note, said = CA.load, PB.Note, {}
    PB.Note = function(_, _, text) said[#said + 1] = text end
    local ok, err = pcall(function()
        CA.Store("Cooking", "pace")
        local e = ns.db.prof.aimAt.Cooking
        t:ok(e.key == "pace" and math.abs(e.at - time()) <= 1, "set: what to and when")
        t:eq(#CA.Loaded({ Cooking = "pace" }, { Cooking = e }, e.at + 60), 0, "there at a load: nothing lost")
        t:ok(CA.SinceWords("Cooking", e, CA.load):find("there at the last load", 1, true), "and said so")
        t:eq(#said, 0, "no problem")
        t:eq(table.concat(CA.Loaded({}, { Cooking = e }, e.at + 60), ","), "Cooking", "gone at a load")
        t:ok(CA.SinceWords("Cooking", e, CA.load):find("GONE", 1, true), "said so")
        CA.Loaded({}, { Cooking = e }, e.at + 90)
        t:ok(#said == 1 and said[1]:find("Cooking", 1, true), "on the problems list, once")
        t:ok(CA.SinceWords("Cooking", { key = "cap", at = e.at + 200 }, CA.load):find("after the last load", 1, true), "set since")
        t:ok(CA.SinceWords("Cooking", nil, CA.load):find("never set", 1, true), "none set")
        t:ok(table.concat(ns.profChoice.DiagLines(), "\n") ~= "", "the lines are drawn")
    end)
    CA.load, PB.Note = load, note
    t:ok(ok, "no error: " .. tostring(err))
end)
