-- Self-tests for an errand's place in the route (26.53.194, Nav/Errands.lua). Same harness as Modules/Tests.lua.

local _, ns = ...

local function stand(list, fn)
    local was = {}
    for i = 1, #list, 3 do was[i] = rawget(list[i], list[i + 1]) list[i][list[i + 1]] = list[i + 2] end
    local ok, err = pcall(fn)
    for i = #list - 2, 1, -3 do list[i][list[i + 1]] = was[i] end
    if not ok then error(err, 0) end
end
local MAP = 990190
local function at(x, y, more)
    local pt = { cont = 1, map = MAP, x = 0.5, y = 0.5, wx = x, wy = y or 0 }
    for k, v in pairs(more or {}) do pt[k] = v end
    return pt
end
-- A town at 0 with a bank at 90 and a flight master at 10; the other town at 12000, its bank 41 yards before the cook at 12300.
local function bank(more)
    local g = { key = "bank", kind = "merchant", provider = "banker", optional = true, errand = true, points = { at(90), at(12260) } }
    for k, v in pairs(more or {}) do g[k] = v end
    return g
end
local function cook() return { key = "train:Cooking", kind = "accept", provider = "errands", points = { at(12300) } } end
local function fly() return { key = "fly:A>B", kind = "flight", before = "train:Cooking", flightFor = "train:Cooking", points = { at(10, 0, { lands = at(12200), flown = 600 }) } } end
local function step(key, x) return { key = key, provider = "questie", points = { at(x) } } end
local function planned(goals, me, opts)
    opts = opts or {}
    opts.areaFirst = false
    local plan, keys = ns.planner:Plan(at(me), goals, opts), {}
    for i, e in ipairs(plan or {}) do keys[i] = e.goal.key end
    return table.concat(keys, " "), plan
end

ns:Register("test", "errand: in a town you're leaving the bank comes before the flight, from the start", function(t)
    local order, plan = planned({ cook(), fly(), bank() }, 0, { main = true })
    t:eq(order, "bank fly:A>B train:Cooking", "bank, fly, cook")
    t:eq(ns.flightStep.Target(plan).goal.key, "train:Cooking", "the flight is for the cook")
    t:ok(ns.routeWatch.WayTo({ bank() }, "bank", "fly:A>B"), "an errand before you leave breaks no promise")
    t:eq(planned({ cook(), fly(), bank() }, 60, { main = true, keep = "bank", first = "fly:A>B" }), "bank fly:A>B train:Cooking", "and it stays while you walk to the banker")
    t:eq(planned({ cook(), bank() }, 0), "bank train:Cooking", "no flight step yet, or a long walk: the same")
end)

ns:Register("test", "errand: it never takes the lead from a flight you were sent to already", function(t)
    planned({ cook(), fly() }, 0, { main = true })
    local order, plan = planned({ cook(), fly(), bank() }, 5, { keep = "fly:A>B" })
    t:eq(plan[1].goal.key, "fly:A>B", "four stacks to put away turned up while you stood there: fly")
    t:eq(order, "fly:A>B train:Cooking bank", "the bank over there, after the cook")
end)

ns:Register("test", "errand: landed beside who you came for, he's first and the bank after him", function(t)
    t:eq(planned({ cook(), bank() }, 12240), "train:Cooking bank", "the bank is 20 yards away, he's 60: him first")
    t:eq(planned({ cook(), bank(), step("field", 16000) }, 12240), "train:Cooking bank field", "then the bank before you leave")
    t:eq(planned({ cook(), bank() }, 12240, { keep = "bank" }), "train:Cooking bank", "even if it was first until now")
    t:eq(planned({ cook(), bank({ pressing = true }) }, 12240), "bank train:Cooking", "with your bags full it goes first")
    t:eq(planned({ cook(), bank() }, 12240, { first = "bank", picks = { bank = true } }), "bank train:Cooking", "and when you picked it")
end)

ns:Register("test", "errand: off the route when no bank is near it, and a step that waits for it keeps its own order", function(t)
    local order, plan = planned({ step("field", 5000), bank({ points = { at(2500, 3000) } }) }, 2000)
    t:ok(order == "field" and plan.left.bank and plan.left.bank.code == "detour", "too far out of the way: " .. order)
    local craft = step("craft", 200)
    craft.deps = { "bank" }
    t:eq(planned({ craft, bank({ points = { at(150) } }) }, 190), "bank craft", "a craft that waits for the bank visit: bank first")
end)

ns:Register("test", "errand: an error in it leaves the route without the errand", function(t)
    stand({ ns.errands, "Place", function() error("on purpose", 0) end, ns.problems, "Note", function() end }, function()
        ns.fallBack.OnPurpose(function() t:eq(planned({ cook(), fly(), bank() }, 0), "fly:A>B train:Cooking", "the rest is as planned") end)
    end)
end)
