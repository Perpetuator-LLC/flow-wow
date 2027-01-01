-- Self-tests for 26.53.179: the roles in one place, and the fourth, a class's second kind of damage (Modules/Roles.lua).
-- Nothing of the game's is stood in for: your class, your role and your ticks are Flow's own.
local _, ns = ...
local with = ns.tests.With
local R, G, K = ns.roles, ns.gear, ns.keepSets

-- As a druid (or another class), playing this role, with these ticks.
local function as(class, role, keepSet, fn)
    local d = ns:Get("class", class)
    with(ns, "ClassData", function() return d end, function() with(ns, "LevelingRole", function() return role end, function()
        with(ns.db.gear, "keepSet", keepSet or {}, function() with(ns.db.gear, "setRoles", {}, function() with(ns.db.gear, "mySets", {}, function()
            with(ns.db.gear, "keepOffspec", true, function() fn(d) end)
        end) end) end)
    end) end)
end
local function list(t) return table.concat(t, " ") end

ns:Register("test", "roles: only druid and shaman have a second kind of damage, each with weights and a name", function(t)
    local have = {}
    for class, d in ns:Each("class") do
        if d.specs and d.specs.caster then
            have[#have + 1] = class
            local w = d.weights and d.weights.caster
            t:ok(type(w) == "table", class .. ": weights of its own")
            local top = 0
            for _, v in pairs(w or {}) do top = math.max(top, v) end
            t:eq(w and w.ITEM_MOD_INTELLECT_SHORT, 1, class .. ": its main stat counts 1, as for every role")
            t:eq(w and w.ITEM_MOD_SPELL_DAMAGE_DONE_SHORT, w and w.ITEM_MOD_SPELL_POWER_SHORT, class .. ": spell damage alone counts as spell power does")
            t:eq(w and w.ITEM_MOD_SPELL_HEALING_DONE_SHORT, nil, class .. ": healing alone counts for nothing")
            t:ok(ns.SpecUntestedNote(d, "caster") ~= "", class .. ": said to be untested")
        end
    end
    table.sort(have)
    t:eq(list(have), "DRUID SHAMAN", "those two")
    t:eq(ns.SpecUntestedNote(ns:Get("class", "DRUID"), "dps"), "", "the druid's other specs are tested")
    t:eq(list(R.For(ns:Get("class", "MAGE").specs)), "dps heal tank", "a mage chooses from the three")
    t:eq(list(R.For(ns:Get("class", "DRUID").specs)), "dps heal tank caster", "a druid from four")
    t:eq(list(R.InDungeon(ns:Get("class", "DRUID").specs)), "dps caster tank heal", "on the dungeon pages both kinds of damage first")
    t:eq(list(R.InDungeon(nil)), "dps tank heal", "no class data: the three")
    t:ok(R.IsDamage("dps") and R.IsDamage("caster") and not R.IsDamage("heal") and not R.IsDamage("tank") and not R.IsDamage(nil), "two are damage")
    t:ok(R.Fight("caster") == "dps" and R.Fight("tank") == "tank" and R.Fight(nil) == nil, "a fight goes by damage")
    local s = ns:Get("class", "DRUID").specs
    t:ok(R.Word("Balance", s) == "caster" and R.Word("caster", s) == "caster" and R.Word("dps", s) == "dps" and R.Word("", s) == nil and R.Word("moon", s) == nil, "what you type")
    t:eq(R.Word("caster", ns:Get("class", "ROGUE").specs), nil, "a rogue has none")
end)

ns:Register("test", "roles: a druid who never touched Balance sees, keeps and pays for nothing of it", function(t)
    local cloth = { equipLoc = "INVTYPE_WAIST", slots = { 6 }, stats = { ITEM_MOD_SPELL_POWER_SHORT = 10 }, minLevel = 1, classID = 4, subclassID = 1 }
    for _, role in ipairs({ "dps", "tank", "heal" }) do
        as("DRUID", role, {}, function()
            t:eq(list(R.Now()), "dps heal tank", role .. ": gear is scored for three")
            t:eq(G:Score(cloth).caster, nil, role .. ": no score")
            t:ok(not K.Keeps("caster") and K.Keeps("dps") and K.Keeps("heal"), role .. ": nothing kept for it, the others as before")
            t:ok(not list(K.CountRoles()):find("caster", 1, true), role .. ": no upgrade for it")
            t:ok(R.Specs().caster == nil and R.Specs().dps ~= nil, role .. ": no row on the dungeon pages")
            t:ok(not list((G.TipRoles(K.CountRoles(), R.Now(), ns:ClassData().specs))):find("caster", 1, true), role .. ": no word in a tooltip")
        end)
    end
    -- Unticked after a time: as if never ticked, though its set is still in the game.
    as("DRUID", "dps", { caster = false }, function()
        t:ok(not R.Judged("caster") and not R.Shown("caster"), "unticked: gone")
        ns.db.gear.setRoles.caster = "Balance"
        t:ok(R.Judged("caster") and not R.Shown("caster") and not K.Keeps("caster"), "a set named for it is known, and still shown nowhere")
    end)
    as("MAGE", "dps", { caster = true }, function() t:eq(list(R.Now()), "dps heal tank", "a class without one: never") end)
end)

ns:Register("test", "roles: Balance played, or ticked under your bags, is scored, kept and shown", function(t)
    -- Robust Helm of the Physician as the game gives it: healing and a smaller spell damage apart.
    local helm = { equipLoc = "INVTYPE_HEAD", slots = { 1 }, minLevel = 1, classID = 4, subclassID = 2, stats = { ITEM_MOD_INTELLECT_SHORT = 5,
        ITEM_MOD_SPELL_HEALING_DONE_SHORT = 8, ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = 3, ITEM_MOD_STAMINA_SHORT = 9, RESISTANCE0_NAME = 77 } }
    as("DRUID", "dps", { caster = true, heal = false }, function(d)
        t:eq(list(R.Now()), "dps heal tank caster", "ticked: scored")
        t:near(G:Score(helm).caster, 5 + 3 + 9 * 0.35 + 77 * 0.05, 0.01, "intellect, the spell damage, a little for stamina and armor; not the healing")
        t:ok(K.Keeps("caster") and R.Shown("caster"), "kept and shown")
        t:eq(list(K.CountRoles()), "dps tank caster", "and an upgrade counts for it, after your own")
        local shown, rest = G.TipRoles(K.CountRoles(), R.Now(), d.specs)
        t:eq(list(shown) .. " / " .. list(rest), "dps tank caster / heal", "a tooltip speaks of the ticked ones; the other is for Ctrl")
    end)
    as("DRUID", "caster", {}, function()
        t:ok(K.Keeps("caster") and R.Shown("caster") and K.CountRoles()[1] == "caster", "played: yours, and first")
        t:eq(ns:FightRole(), "dps", "in a fight it's damage")
        local key = ns.profiler:PrimaryMetric(ns:FightRole())
        t:eq(key, (ns.profiler:PrimaryMetric("dps")), "and judged by damage")
        local _, caster = ns.buffItems.FoodUses("DRUID", ns:LevelingRole())
        t:eq(caster, true, "its food is a caster's")
    end)
    t:eq(ns.ResolveRole("caster", "dps", "dps"), "caster", "\"Your role\" takes it")
    t:eq(K.Kept("caster", nil, true, "dps"), false, "never ticked or unticked: no")
    t:eq(K.Kept("heal", nil, true, "dps"), true, "where the others are kept")
    t:eq(K.RoleChanged("caster", "dps", false), "caster", "going back to Cat: its gear is kept until you untick it")
end)

ns:Register("test", "roles: hit and critical strikes with spells count for a caster alone", function(t)
    local hit, crit = "Equip: Improves your chance to hit with spells by 1%.", "Equip: Improves your chance to get a critical strike with spells by 2%."
    local function of(text) local what, n = G.SpellOf(text) return tostring(what) .. tostring(n) end
    t:eq(of(hit), "hit1", "hit"); t:eq(of(crit), "crit2", "critical strikes")
    t:eq(of("Equip: Improves your chance to hit by 1%."), "nilnil", "plain hit is the weapon's")
    t:eq(of("Equip: Increases damage and healing done by magical spells and effects by up to 9."), "nilnil", "spell power is a stat")
    local lines = { { left = hit }, { left = crit } }
    t:eq(G.SpellBonus(lines, {}), G.SPELL_PERCENT.hit + 2 * G.SPELL_PERCENT.crit, "points a percent")
    t:eq(G.SpellBonus(lines, { ITEM_MOD_HIT_SPELL_RATING_SHORT = 8 }), 2 * G.SPELL_PERCENT.crit, "one the game hands over as a stat isn't counted twice")
    t:eq((G.HitBonus(lines, {})), nil, "nothing for the other roles, as before")
    as("DRUID", "caster", {}, function() t:eq(G.StatLine(hit, {}), true, "for a caster the score has it: no effect left to weigh") end)
    as("DRUID", "dps", {}, function() t:eq(G.StatLine(hit, {}), false, "for a cat it's as it was") end)
end)

ns:Register("test", "roles: Flow's own druid build is never taken for Balance", function(t)
    local build, least = ns:Get("talentBuild", "DRUID"), ns.TREE_LEAST.DRUID.Balance
    local n = 0
    for _, e in ipairs(build.order) do if e[1] == "Starlight Wrath" then n = e[2] end end
    t:ok(n > 0 and n < least, string.format("it puts %d points in Balance, under the %d that make you one", n, least))
end)

ns:Register("test", "click: the badge has a fourth icon once Balance is yours, in the room of three, and none before", function(t)
    local b = ns:SpecBadge(UIParent, 10)
    local diffs = { dps = -2, heal = 1, tank = 0, caster = 6 }
    as("DRUID", "dps", {}, function()
        b:Set(diffs)
        t:ok(b.slots.caster == nil and b:IsShown(), "not yours: it isn't even made")
        t:near(b:GetWidth(), 34, 0.5, "three icons")
    end)
    as("DRUID", "dps", { caster = true }, function()
        b:Set(diffs)
        t:ok(b.slots.caster and b.slots.caster:IsShown(), "ticked: it's there")
        t:near(b:GetWidth(), 35, 0.5, "and a bag slot still holds them all")
        b:Set({ dps = 1, heal = 1, tank = 1 })
        t:ok(not b.slots.caster:IsShown(), "nothing known for it: not shown")
    end)
    b:Hide()
    local px, gap = ns.BadgeFit(10, 4)
    t:ok(px == 8 and gap == 1, "four of 8 with a pixel between")
end)

ns:Register("test", "click: \"Keep set for\" has a tick for Balance that a druid turns on and off", function(t)
    as("DRUID", "dps", {}, function()
        with(K, "autoBuild", false, function()
            K:Tick("caster", true, true)
            t:ok(ns.db.gear.keepSet.caster == true and R.Shown("caster"), "ticked")
            K:Tick("caster", false)
            t:ok(ns.db.gear.keepSet.caster == false and not R.Shown("caster"), "unticked")
        end)
    end)
    ns.keepSets:Refresh()
    G.sets:Refresh()
end)
