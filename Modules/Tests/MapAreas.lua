-- Self-tests for the areas of your steps on the world map (Modules/Nav/MapAreas.lua, 26.52.109).

local _, ns = ...
local with = ns.tests.With

local function said(list)
    local s = {}
    for _, e in ipairs(list) do s[#s + 1] = e.i .. ":" .. e.level .. (e.all and "+" or "") .. (e.spots and "*" or "") end
    return table.concat(s, " ")
end

ns:Register("test", "map areas: the step you're on and the one you point at show where to go, in both looks", function(t)
    local MA = ns.mapAreas
    local plan = {}
    for i, k in ipairs({ "a", "b", "c", "d" }) do plan[i] = { goal = { key = k } } end
    local function go(o)
        o.plan, o.visible = plan, o.visible or function() return true end
        if o.on == nil then o.on = true end
        return said(MA.Plan(o))
    end
    t:eq(go({ clean = true }), "1:plain+*", "clean trail: the step you're on, every spot of it")
    t:eq(go({ clean = true, pointed = "c", soloAt = 3 }), "3:lit+*", "a row pointed at: that one alone, lit")
    t:eq(go({ clean = true, pointed = "c" }), "1:dim+* 3:lit+*", "its point on the map: lit, on top; yours fainter")
    t:eq(go({ clean = false }), "4:faint 3:faint 2:faint 1:plain+*", "dots and labels: the later ones too, faint")
    t:eq(go({ clean = false, pointed = "b" }), "4:dim 3:dim 1:dim+* 2:lit+*", "and fainter while you point at one")
    t:eq(go({ clean = true, pointed = "elsewhere" }), "1:dim+*", "something that isn't on the route")
    t:eq(go({ clean = true, pointed = "d", visible = function(i) return i == 1 end }), "1:dim+* 4:lit+*", "past the steps shown: still lit when pointed at")
    t:eq(go({ on = false, pointed = "c" }), "", "off: none")
    t:eq(go({ none = true, pointed = "c" }), "", "a continent, or your waypoint alone: none")
    t:eq(go({ clean = true, follows = function(s) return s.goal.key == "a" end }), "", "a step done where you stand has no area")
    -- Several quests' mobs in one area are one row: all of them.
    local function members(g) if g.key == "a" or g.key == "c" then return { plan[1].goal, plan[3].goal } end return { g } end
    t:eq(go({ clean = true, members = members }), "3:plain+* 1:plain+*", "what else is to do there")
    t:eq(go({ clean = true, members = members, pointed = "a", soloAt = 1 }), "3:lit+* 1:lit+*", "and pointed at: the whole row")
end)

ns:Register("test", "map areas: on by default; two players want two things here, so it's a tick, not a flip", function(t)
    local MA = ns.mapAreas
    t:ok(MA.Default(false, true), "on with the clean trail")
    t:ok(MA.Default(false, false) and MA.Default(true, false), "on with dots and labels")
    t:ok(not MA.Default(true, true), "off as it comes only with Z-Flow installed and its look on")
    with(ns.db.nav, "mapAreas", nil, function()
        with(MA, "Installed", function() return false end, function()
            with(ns.db.nav, "cleanTrail", true, function() t:ok(MA.On(), "nothing chosen: on, whatever the look") end)
        end)
        with(MA, "Installed", function() return true end, function()
            with(ns.db.nav, "cleanTrail", true, function()
                t:ok(not MA.On(), "Z-Flow's map: off")
                with(ns.db.nav, "mapAreas", true, function() t:ok(MA.On(), "your own tick wins") end)
            end)
        end)
    end)
end)

ns:Register("test", "click: map areas: the tick in Flow Settings and the one on the map's Flow button", function(t)
    local MA, M = ns.mapAreas, ns.mapOverlay
    local row
    for _, r in ipairs(ns.settings.extraChecks or {}) do if r.label == MA.LABEL then row = r end end
    t:ok(row ~= nil, "in Flow Settings")
    local redraws = 0
    with(ns.db.nav, "mapAreas", true, function()
        with(M, "LookChanged", function() redraws = redraws + 1 end, function()
            if row then t:runs("the settings tick", row.set, false) end
            t:ok(ns.db.nav.mapAreas == false and not MA.On() and redraws == 1, "off, kept, and the map drawn again")
            local it = ns.mapButton.LayerItem("areas", ns:Get("mapLayer", "areas"))
            t:ok(it.checked == false, "the map's tick says so")
            t:runs("the map's tick", it.func)
            t:ok(MA.On(), "on again")
        end)
    end)
end)
