-- Levelling spec advice. /flow spec shows the recommendation and why.
-- It reminds you when you have unspent talent points.

local _, ns = ...

-- (The roles, their names and colours: Roles.lua.)

-- Spec icon for a role, e.g. Retribution for dps: the game's own, else the class data's, else a built-in
-- one, else the role's (Modules/SpecIcons.lua, 0.35.982: never nil once that file has loaded).
function ns:RoleIconPath(role)
    if ns.specIcons then return (ns.specIcons.Path(role)) end
    local d = self:ClassData()
    local s = d and d.specs and d.specs[role]
    return s and s.icon
end

-- Inline icon for text ("|T...|t"), or the coloured role name if the class
-- has no icon for it.
function ns:RoleIcon(role, size)
    local path = self:RoleIconPath(role)
    if path then return string.format("|T%s:%d:%d:0:0:64:64:5:59:5:59|t", path, size or 14, size or 14) end
    return string.format("|cff%s%s|r", ns.ROLE_COLOR[role] or "ffffff", ns.ROLE_LABEL[role] or role)
end

-- Spec name for a role, e.g. "Retribution" (falls back to DPS/Heal/Tank).
function ns:RoleName(role)
    local d = self:ClassData()
    local s = d and d.specs and d.specs[role]
    return s and s.name or ns.ROLE_LABEL[role]
end

function ns:ClassData()
    local _, class = UnitClass("player")
    return ns:Get("class", class)
end

-- Every spell name a class trains or its rotation casts: { [name] = true }.
-- Used to tell which character old shared data came from (per-character
-- data, Core.lua): a fight with Moonfire in it was a druid's.
function ns:ClassSpellSet(class)
    local set = {}
    for _, s in ipairs(ns:Get("classSpells", class or "") or {}) do
        if s.spell then set[s.spell] = true end
    end
    local rot = ns:Get("rotation", class or "")
    for _, field in ipairs({ "heals", "buffs", "spells" }) do
        for _, s in ipairs(type(rot) == "table" and type(rot[field]) == "table" and rot[field] or {}) do
            if type(s) == "string" then set[s] = true end
        end
    end
    return set
end

-- Pure: the talent tree with the most points: its place (1 = leftmost) and
-- the tree. nil when no points are spent yet or two trees share the most
-- (a tie is no answer: never the leftmost by accident).
function ns.DominantTree(trees)
    local best, at, most, tie = nil, nil, 0, false
    for i, t in ipairs(trees or {}) do
        local p = tonumber(t.points) or 0
        if p > most then
            best, at, most, tie = t, i, p, false
        elseif p == most and p > 0 then
            tie = true
        end
    end
    if not best or tie then return nil end
    return at, best
end

-- Pure: the role whose spec is your talent tree with the most points.
-- specs: class data's { dps = { name = "Retribution" }, ... }; trees:
-- { { name = "Holy", points = 5 }, ... }; treeRoles (optional): the role of
-- a tree no spec is named after (ns.TREE_ROLES); least (optional): the points
-- a tree needs before it says anything (ns.TREE_LEAST). nil: no points yet,
-- a tie, too few points, or a tree with no role.
function ns.RoleFromTrees(specs, trees, treeRoles, least)
    local _, best = ns.DominantTree(trees)
    if not best then return nil end
    if least and least[best.name] and best.points < least[best.name] then return nil end
    if treeRoles and treeRoles[best.name] then return treeRoles[best.name] end
    for role, s in pairs(specs or {}) do
        if s.name == best.name then return role end
    end
    return nil
end

-- The trees on a class's talent sheet, left to right. WoW: Forever's
-- talents are one sheet (C_Traits) with no tree names, so a tree is named by
-- where it sits.
ns.TALENT_TREES = {
    PALADIN = { "Holy", "Protection", "Retribution" },
    DRUID   = { "Balance", "Feral Combat", "Restoration" },
    -- (26.53.179: from general knowledge, as the shaman's build in Classes/TalentBuilds.lua; not read from the game yet.)
    SHAMAN  = { "Elemental", "Enhancement", "Restoration" },
}

-- Trees no role's spec is named after, and the role each plays. A druid's
-- Feral Combat is cat (melee dps) and bear (tank), and talents can't tell
-- which: dps. Tanking is your own choice (/flow spec tank, "Your role"),
-- which beats your talents anyway. (Balance and Elemental are specs of their
-- own, the `caster` role: Roles.lua.)
ns.TREE_ROLES = {
    DRUID = { ["Feral Combat"] = "dps" },
}
-- Points a tree needs before it's the spec you play. Flow's own druid build
-- begins with five in Balance (a quicker Wrath, until Cat Form at 20), and
-- that's no Balance druid: a sixth is.
ns.TREE_LEAST = {
    DRUID = { Balance = 6 },
}

-- Pure: talents from one sheet ({ x, y, rank }, as ns.talents.Read gives
-- them) into { { name, points } } per tree, left to right. nil when the
-- sheet doesn't split into as many trees as `names`.
function ns.TreesFromNodes(nodes, names)
    if not (ns.talents and ns.talents.Arrange) or #(nodes or {}) == 0 then return nil end
    local arranged = ns.talents.Arrange(nodes)
    if #arranged ~= #(names or {}) then return nil end
    local out = {}
    for i, tr in ipairs(arranged) do
        local points = 0
        for _, n in ipairs(tr.nodes) do points = points + (tonumber(n.rank) or 0) end
        out[i] = { name = names[i], points = points }
    end
    return out
end

-- A remembered talent read. A good read (the trees, even with no points
-- spent) is kept until your talents change (Forget). A read that found
-- nothing (at login the game often has no talent loadout yet) is tried
-- again `retry` seconds later instead of being kept for the session: Flow
-- once kept "no talents" until the next /reload.
-- read: () -> trees or nil (nil = the game couldn't say); clock: () -> seconds.
-- Its own functions are passed in, so the tests can run it.
-- Pure: how long to wait after the n-th miss in a row.
function ns.TalentRetry(base, n) return math.min(60, base * 2 ^ math.max(0, (n or 1) - 1)) end
function ns.TalentCache(read, clock, retry)
    local cache = { trees = nil, retryAt = nil, tries = 0 }
    function cache:Get()
        if self.trees then return self.trees end
        local now = clock()
        if self.retryAt and now < self.retryAt then return {} end
        local ok, trees = pcall(read)
        if ok and type(trees) == "table" and #trees > 0 then
            self.trees, self.retryAt, self.tries = trees, nil, 0
            return trees
        end
        -- (Each miss waits twice as long as the last, up to a minute: a client
        -- whose sheet never reads isn't walked every five seconds for good. 0.35.408.)
        self.tries = self.tries + 1
        self.retryAt = now + ns.TalentRetry(retry or 5, self.tries)
        return {}
    end
    function cache:Forget() self.trees, self.retryAt, self.tries = nil, nil, 0 end
    return cache
end

-- Your talent trees, read through Flow Talents' reader (ns.talents.Read: the
-- client's talent sheet, C_ClassTalents / C_Traits, or the classic talent
-- API where that's all there is). "Still not suggesting Righteous Fury":
-- Forever has no classic talent API, so Flow saw no talents at all.
local function readTrees()
    local class = UnitClass and select(2, UnitClass("player"))
    local names = ns.TALENT_TREES[class or ""]
    if not (names and ns.talents and ns.talents.Read) then return nil end
    return ns.TreesFromNodes((ns.talents.Read()), names)
end
local talents = ns.TalentCache(readTrees, function() return GetTime() end, 5)
for _, event in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "PLAYER_ENTERING_WORLD",
                         "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED" }) do
    ns:On(event, function() talents:Forget(); ns.roles.Forget() end)
end

-- Your talent trees, { { name, points } } (empty when Flow can't read them yet).
function ns:TalentTrees() return talents:Get() end

-- The talent tree you've put the most points in ("Protection"), or nil (none
-- yet, a tie, unreadable). Your talents as they are, whatever role you chose:
-- for a mechanic that only a talent gives. What Flow plays you as is
-- ns:LevelingRole().
function ns:TalentTree()
    local _, best = ns.DominantTree(self:TalentTrees())
    return best and best.name or nil
end

-- The role your talents say (Roles.lua), or nil. (Worked out once for each reading of them: gear asks for every thing in your bags.)
local roleOf = {}
function ns:TalentRole()
    local d, trees = self:ClassData(), self:TalentTrees()
    if trees[1] == nil then return nil end
    if roleOf.trees ~= trees or roleOf.d ~= d then
        local class = UnitClass and select(2, UnitClass("player"))
        roleOf.trees, roleOf.d = trees, d
        roleOf.role = ns.RoleFromTrees(d and d.specs, trees, ns.TREE_ROLES[class or ""], ns.TREE_LEAST[class or ""])
    end
    local role = roleOf.role
    if ns.roles.aside and ns.roles.Second(role) then return nil end   -- (a self-test is running)
    return role
end

-- Pure: the role Flow plays you as, and why. chosen: your own choice (or
-- nil for Auto); talent: the role your talents say (or nil); default: your
-- class's recommended levelling role. Returns role, "chosen" | "talents" |
-- "class".
function ns.ResolveRole(chosen, talent, default)
    if ns.roles.DEF[chosen or ""] then return chosen, "chosen" end
    if talent then return talent, "talents" end
    return default or "dps", "class"
end

-- THE role Flow plays you as: gear, food, fight records, a paladin's seal,
-- blessing and Righteous Fury, a druid's Bear Form. Everything that depends
-- on your role asks this (one answer everywhere): your own choice
-- (Settings, Easy keys, "Your role"; /flow spec dps|heal|tank|caster) beats your
-- talents (the tree with the most points), which beat your class's
-- recommended levelling role. One value: callers pass it straight on.
-- "Why don't we have an option to set your spec?"
-- (A fight and a group go by ns:FightRole(): damage is damage there.)
local function resolveMine()
    local d = ns:ClassData()
    return ns.ResolveRole(ns.db and ns.db.spec and ns.db.spec.role, ns:TalentRole(),
        d and d.leveling and d.leveling.role)
end
function ns:LevelingRole()
    return (resolveMine())
end

-- The role your fights go by: "dps" for either kind of damage (Roles.lua).
function ns:FightRole() return ns.roles.Fight(ns:LevelingRole()) end

-- Where ns:LevelingRole() came from: "chosen", "talents" or "class".
function ns:RoleSource()
    local _, source = resolveMine()
    return source
end

local function unspentPoints()
    -- (Flow Talents reads the game's own count, whichever talent system the client has.)
    if ns.talents and ns.talents.Unspent then return ns.talents.Unspent() end
    if UnitCharacterPoints then return UnitCharacterPoints("player") or 0 end
    return 0
end

-- (0.35.897, review of pull request 58) Class data written from general knowledge
-- (Classes/ClassData.lua: untested) says so after the spec; the druid's and paladin's don't.
-- role (26.53.179): one spec can be untested where the class isn't (its `untested`).
function ns.SpecUntestedNote(d, role)
    local s = type(d) == "table" and d.specs and d.specs[role or ""]
    return (type(d) == "table" and (d.untested or (s and s.untested))) and "  |cffff8080(not checked in game yet: written from general knowledge)|r" or ""
end

-- Pure: what /flow spec says, as lines (the first one goes out under Flow's name, the rest indented).
--   d: the class's data; mine, source: the role Flow plays you as and where it came from
--   (ns.ResolveRole); hasBuild: the class has a point-by-point talent build.
-- Both cases end with the line about /flow talents (pull request 62's "your spec" case had lost it).
function ns.SpecLines(d, mine, source, hasBuild)
    if type(d) ~= "table" or type(d.leveling) ~= "table" or type(d.specs) ~= "table" then
        return { "no spec advice for your class yet." }
    end
    local rec = d.leveling.role
    local recSpec = d.specs[rec] or {}
    local out = {}
    if mine ~= rec and d.specs[mine] then
        -- Your own spec leads: a Protection paladin is played as a tank,
        -- so Flow says so first and the levelling pick is only a note.
        out[1] = string.format("your spec: |cff%s%s|r (%s, %s); Flow plays you as this.",
            ns.ROLE_COLOR[mine] or "ffffff", tostring(d.specs[mine].name), ns.ROLE_LABEL[mine] or tostring(mine),
            source == "chosen" and "your choice" or "your talents") .. ns.SpecUntestedNote(d, mine)
        out[2] = string.format("  Fastest solo levelling would be %s (%s); keep yours if you like it.",
            tostring(recSpec.name), ns.ROLE_LABEL[rec] or tostring(rec))
    else
        out[1] = string.format("recommended levelling spec: |cff%s%s|r (%s)%s",
            ns.ROLE_COLOR[rec] or "ffffff", tostring(recSpec.name), ns.ROLE_LABEL[rec] or tostring(rec), ns.SpecUntestedNote(d))
        for _, line in ipairs(d.leveling.why or {}) do out[#out + 1] = "  - " .. line end
    end
    out[#out + 1] = hasBuild
        and "  Point by point: /flow talents (Flow Talents: what to take now and at each level)."
        or "  /flow talents shows your trees; there's no point-by-point build for your class yet."
    return out
end

local function describe()
    local d = ns:ClassData()
    local _, class = UnitClass("player")
    local lines = ns.SpecLines(d, ns:LevelingRole(), ns:RoleSource(), ns:Get("talentBuild", class or "") ~= nil)
    ns:Print(lines[1])
    for i = 2, #lines do print(lines[i]) end
end

ns:OnLoad(function(saved) saved.spec = saved.spec or {} end)
ns:PerCharacter("spec")   -- your role choice; nothing kept from before (it was shared)

ns:On("PLAYER_LOGIN", function()
    if UnitLevel("player") >= 10 and unspentPoints() > 0 then
        ns:Print(string.format("you have %d unspent talent point(s). /flow talents shows what to take.", unspentPoints()))
    end
end)

ns:On("PLAYER_LEVEL_UP", function(level)
    if level == 10 then
        ns:Print("talents unlocked!")
        describe()
    end
end)

ns.commands.spec = function(arg)
    arg = (arg or ""):lower()
    local role = ns.roles.FromWord(arg)
    if role then
        ns.db.spec.role = role
        ns.roles.Forget()
        ns:Print("role: " .. ns.ROLE_LABEL[role] .. " (" .. ns:RoleName(role) .. "), whatever your talents: gear, food, seals...")
    elseif arg == "auto" then
        ns.db.spec.role = nil
        ns.roles.Forget()
        ns:Print("role: automatic (your talents; before talents, the recommended levelling spec)")
    else
        describe()
        print("  Your role: /flow spec " .. ns.roles.Names(", ", ", ") .. " or auto; or Settings, Easy keys, \"Your role\"")
    end
end

-- /flow talents: this client's talent trees (tab, tier, column, ranks), so
-- the talent plan can be written for Forever's real trees. Also in the
-- diagnostics snapshot.
ns.commands.talents = function()
    if not (GetNumTalentTabs and GetNumTalents and GetTalentInfo) then
        ns:Print("this client has no classic talent API" .. (C_ClassTalents and " (it has C_ClassTalents)" or ""))
        return
    end
    local tabs = GetNumTalentTabs() or 0
    ns:Print(string.format("talents: %d tab(s), %d point(s) to spend", tabs,
        UnitCharacterPoints and UnitCharacterPoints("player") or 0))
    for tab = 1, tabs do
        local name = GetTalentTabInfo and GetTalentTabInfo(tab)
        if type(name) == "number" then name = select(2, GetTalentTabInfo(tab)) end
        print(string.format("  tab %d: %s", tab, tostring(name)))
        for i = 1, GetNumTalents(tab) or 0 do
            local tname, _, tier, column, rank, maxRank = GetTalentInfo(tab, i)
            print(string.format("    %d.%d %s  tier %s col %s  %s/%s", tab, i, tostring(tname),
                tostring(tier), tostring(column), tostring(rank), tostring(maxRank)))
        end
    end
end

-- Modern talents (C_ClassTalents / C_Traits): each node with its position,
-- ranks and spell names. Used by /flow talents when the classic API is gone.
local function dumpTraits()
    local cfg = C_ClassTalents.GetActiveConfigID and C_ClassTalents.GetActiveConfigID()
    if not cfg then ns:Print("talents: no active talent loadout yet (talents may unlock at a later level)") return end
    local info = C_Traits.GetConfigInfo(cfg)
    local unspent = 0
    for _, treeID in ipairs(info and info.treeIDs or {}) do
        local ok, currencies = pcall(C_Traits.GetTreeCurrencyInfo, cfg, treeID, false)
        for _, c in ipairs(ok and currencies or {}) do unspent = unspent + (c.quantity or 0) end
    end
    ns:Print(string.format("talents (modern): config %s, unspent %d", tostring(cfg), unspent))
    local n = 0
    for _, treeID in ipairs(info and info.treeIDs or {}) do
        for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
            local node = C_Traits.GetNodeInfo(cfg, nodeID)
            if node and node.ID ~= 0 and (node.maxRanks or 0) > 0 then
                -- What it does (the game's own text, cut short) and which
                -- talents it leads to: for writing a class's talentBuild.
                local names, what = {}, nil
                for _, entryID in ipairs(node.entryIDs or {}) do
                    local e = C_Traits.GetEntryInfo(cfg, entryID)
                    local def = e and e.definitionID and C_Traits.GetDefinitionInfo(e.definitionID)
                    local spell = def and (def.overrideName or (def.spellID and ns.api.SpellInfo(def.spellID)))
                    names[#names + 1] = tostring(spell or ("entry " .. entryID))
                    if not what and def and def.spellID and ns.api.Description then
                        local okD, text = pcall(ns.api.Description, def.spellID)
                        if okD and type(text) == "string" and text ~= "" then what = text:gsub("%s+", " "):sub(1, 150) end
                    end
                end
                local leads = {}
                for _, edge in ipairs(node.visibleEdges or {}) do leads[#leads + 1] = tostring(edge.targetNode) end
                n = n + 1
                if n <= 120 then
                    print(string.format("    node %d at %d,%d  %d/%d  %s%s%s", nodeID, node.posX or 0, node.posY or 0,
                        node.currentRank or 0, node.maxRanks or 0, table.concat(names, " | "),
                        #leads > 0 and ("  -> " .. table.concat(leads, ",")) or "",
                        what and ("  :: " .. what) or ""))
                end
            end
        end
    end
    if n > 120 then print(string.format("    ...and %d more nodes", n - 120)) end
end

local classicTalents = ns.commands.talents
ns.commands.talents = function()
    if not (GetNumTalentTabs and GetTalentInfo) and C_ClassTalents and C_Traits then
        local ok, err = pcall(dumpTraits)
        if not ok then ns:Print("talents: " .. tostring(err)) end
        return
    end
    classicTalents()
end
