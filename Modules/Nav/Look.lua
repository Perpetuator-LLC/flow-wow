-------------------------------------------------------------------------------
-- Flow - Nav/Look.lua
-- Flow Look: watch for a rare, a boss or a quest NPC by name; one press targets it (0.35.741).
--
-- "I used to have a macro and I'd just smash a button and it would try to target a mob ... a rare
-- spawn ... a boss to spawn ... a quest guy to spawn, where we can type in the name and then we smash
-- that button and it will auto target, mark, and tag that mob."
--
--   /flow look Name[, Other Name]   watch for them (a part of the name is enough)
--   /flow look off                  stop
--   /flow look key <KEY>            the key that presses Flow Look's button (none until you set one)
--
-- While watching:
--   * Flow looks at every nameplate that appears and at the game's own rare marks on the minimap
--     (vignettes). A match: a raid-warning sound, the game's icon flashes in your taskbar, a line in
--     chat, and the arrow points at it when the game says where (your own waypoint, as "Point the
--     arrow here" sets);
--   * its key runs a macro Flow keeps ("Flow Look": the game lets a macro target by name, not an add-on's button): it
--     targets the name and casts your tag spell on it, in a fight too. What the macro says for what's in sight, looking
--     again as you move, and why a press cast nothing: LookKey.lua. The small button under the arrow counts the presses
--     and says how they go;
--   * when it becomes your target, Flow puts a skull on it if it has no mark (if the game lets an
--     add-on do it: the diagnostics say).
-- It stops when you type /flow look off. Per character; only names you typed, nothing about anyone.
-------------------------------------------------------------------------------

local _, ns = ...
local A = ns.api
local L = {}
ns.look = L

L.ALERT_AGAIN = 30   -- seconds before the same name is announced again
L.ICON = "Interface\\Icons\\Ability_Hunter_SniperShot"
L.SKULL = 8
L.SIZE = 36

ns:OnLoad(function(saved) saved.look = saved.look or { names = {} } end)
ns:PerCharacter("look")
local function db() return ns.db and ns.db.look end

-- What the game has shown so far (the diagnostics).
L.seen = { plates = 0, vignettes = 0, presses = 0, targeted = 0, marked = 0, markFailed = 0 }

-------------------------------------------------------------------------------
-- Pure parts
-------------------------------------------------------------------------------
-- The names from what you typed ("Rak'shiri, Echeyakee" -> two), trimmed, empties dropped.
function L.Parse(text)
    local out = {}
    for part in tostring(text or ""):gmatch("[^,;]+") do
        local name = part:gsub("^%s+", ""):gsub("%s+$", "")
        if name ~= "" then out[#out + 1] = name end
    end
    return out
end
-- The watched name a unit's name matches (a part of it, ignoring case), or nil.
-- (0.35.746) exact: the whole name only (any case), as the right-click menu's tick asks. (26.53.304) Or the names it goes for,
-- as { [lower case] = true }: the eyes' and Auto's are whole names, beside a part of one you typed (LookEye.lua E.Whole).
function L.Match(unitName, names, exact)
    if type(unitName) ~= "string" or unitName == "" then return nil end
    local low = unitName:lower()
    local some = type(exact) == "table" and exact or nil
    for _, n in ipairs(names or {}) do
        local want = n:lower()
        local whole = exact
        if some then whole = some[want] end
        if (whole and low == want) or (not whole and low:find(want, 1, true)) then return n end
    end
    return nil
end
-- Pure: a list in a few words: "A, B, C and 9 more". most: how many are named.
function L.Few(names, most)
    names = names or {}
    if #names <= most + 1 then return table.concat(names, ", ") end   -- ("and 1 more" is no shorter)
    return string.format("%s and %d more", table.concat(names, ", ", 1, most), #names - most)
end
-- Announce it now? Not more than once in L.ALERT_AGAIN seconds for the same name.
function L.ShouldAlert(last, now)
    return not last or (now - last) >= L.ALERT_AGAIN
end
-- What the button does: "pull" (that mob is your target and can be attacked, out of a fight), else
-- "target" (the first watched name).
function L.Mode(targetName, names, canAttack, inCombat, exact)
    if not inCombat and canAttack and L.Match(targetName, names, exact) then return "pull" end
    return "target"
end

-------------------------------------------------------------------------------
-- The one mob your step names (0.35.854, from YourBIMpossible's pull request 48)
-------------------------------------------------------------------------------
-- "When the step you're heading to is killing one named mob, a button targets it." Pull request 48 built
-- that as a second button (Rotation/TargetButton.lua) aimed at the mob's nameplate; Flow Look learned in
-- 0.35.748 that the game ignores an add-on's button aimed that way (166 presses, none targeted), and it
-- targets through a macro of yours instead. So the two are one now: Flow Look looks for that mob, by its whole name, whenever
-- you've typed no name of your own (yours always come first), and its key targets and tags it as it does any name.
-- (26.53.304) Auto (LookAuto.lua) is that and more: every mob of the steps you're shown, beside your own names. So the tick "the mob
-- your step names" is Auto now. What's left here is for one case only, a button 3 or 4 with the job "Flow Look's key" while Auto
-- is off: its tip says the key targets the mob your step names, and Auto is off until you turn it on.
-- The reading is the pull request's: a kill step of your own route whose objective names exactly ONE npc
-- in the quest data and asks for exactly one, none killed yet. A kill-count step never qualifies, and a
-- step with no count in the data isn't guessed.

-- A number or a list of them -> the whole ids above 0, as a list.
local function idList(v)
    local out = {}
    if type(v) == "number" then v = { v } end
    if type(v) ~= "table" then return out end
    for _, n in ipairs(v) do
        if type(n) == "number" and n > 0 and n == math.floor(n) then out[#out + 1] = n end
    end
    return out
end
-- A function of a Questie module, called both ways Questie writes them (db.Fn(id), db:Fn(id)).
local function questieCall(qdb, fname, id)
    if type(qdb) ~= "table" or type(qdb[fname]) ~= "function" then return nil end
    local ok, r = pcall(qdb[fname], id)
    if ok and type(r) == "table" then return r end
    ok, r = pcall(qdb[fname], qdb, id)
    if ok and type(r) == "table" then return r end
    return nil
end
-- An objective's have and need: the game's numbers where it gives them, else read from its words.
local function countsOf(obj)
    local have = tonumber(obj.numFulfilled)
    if have == nil then have = tonumber(obj.have) end
    local need = tonumber(obj.numRequired)
    if need == nil then need = tonumber(obj.need) end
    if need == nil and ns.quests and ns.quests.Counts then
        local h, n = ns.quests.Counts({ have = have, need = need, text = obj.text })
        if have == nil then have = h end
        need = n
    end
    return have, need
end
-- Pure: the quest id and objective a route goal stands for: a kill of your own ("quest:objective"), or nil.
function L.StepKey(goal)
    if type(goal) ~= "table" or goal.kind ~= "kill" or goal.helping or type(goal.key) ~= "string" then return nil end
    local qid, oi = goal.key:match("^(%d+):(%d+)$")
    if qid == nil then qid, oi = goal.key:match(":(%d+):(%d+)$") end
    if qid == nil then return nil end
    return tonumber(qid), tonumber(oi)
end
-- Pure: is this goal a single named kill, and which mob? goal: the route's step; quest: its Questie row;
-- objectives: the log's (C_QuestLog.GetQuestObjectives); qdb: QuestieDB, for GetNPC. -> { name, npc,
-- quest, objective } or nil.
function L.StepSpec(goal, quest, objectives, qdb)
    local qid, oi = L.StepKey(goal)
    if qid == nil then return nil end
    if type(quest) ~= "table" or type(quest.ObjectiveData) ~= "table" then return nil end
    local od = quest.ObjectiveData[oi]
    if type(od) ~= "table" or od.Type ~= "monster" then return nil end
    local ids = idList(od.Id)
    if #ids ~= 1 then return nil end
    local obj = type(objectives) == "table" and objectives[oi] or nil
    if type(obj) ~= "table" or obj.finished then return nil end
    local have, need = countsOf(obj)
    if need ~= 1 or have == nil or have >= need then return nil end
    local npc = questieCall(qdb, "GetNPC", ids[1])
    if type(npc) ~= "table" or type(npc.name) ~= "string" or npc.name == "" or npc.name:find("\n", 1, true) then return nil end
    return { name = npc.name, npc = ids[1], quest = qid, objective = oi }
end
-- (The quest you picked) The quest selected in the game or in Questie's tracker: the game's tracked quest
-- (what a click on the map or the quest list sets), else Questie's focus. A number, or nil.
-- Pure: which of the two is the picked quest (the game's first; 0 or anything not a number is none).
function L.SelectedFrom(tracked, focus)
    if type(tracked) == "number" and tracked > 0 then return tracked end
    if type(focus) == "number" and focus > 0 then return focus end
    return nil
end
-- (0.35.981, review of pull request 76: the reads apart from the choice, so a test passes the two numbers
-- in and never stands in for the game's C_SuperTrack, which would taint it for the session.)
function L.SelectedQuest()
    local tracked
    local ST = C_SuperTrack
    if ST and ST.GetSuperTrackedQuestID then
        local ok, id = pcall(ST.GetSuperTrackedQuestID)
        tracked = ok and A.Safe(id) or nil
    end
    local Q = _G.Questie
    local focus = type(Q) == "table" and type(Q.db) == "table" and type(Q.db.char) == "table" and Q.db.char.TrackerFocus or nil
    return L.SelectedFrom(tracked, focus)
end
-- Pure: the mob a quest you picked asks for: its first objective still open that names exactly one npc.
-- Any count: you chose the quest, so "kill 8 gnolls" targets a gnoll (a route step stays one-kill only).
-- -> { name, npc, quest, objective, picked = true } or nil. Needs the game's numbers: no count, no guess.
function L.SelectedSpec(qid, quest, objectives, qdb)
    if type(qid) ~= "number" or type(quest) ~= "table" or type(quest.ObjectiveData) ~= "table" or type(objectives) ~= "table" then return nil end
    for oi, od in ipairs(quest.ObjectiveData) do
        local obj = objectives[oi]
        if type(od) == "table" and od.Type == "monster" and type(obj) == "table" and not obj.finished then
            local ids = idList(od.Id)
            local have, need = countsOf(obj)
            if #ids == 1 and need ~= nil and need >= 1 and have ~= nil and have < need then
                local npc = questieCall(qdb, "GetNPC", ids[1])
                if type(npc) == "table" and type(npc.name) == "string" and npc.name ~= "" and not npc.name:find("\n", 1, true)
                    and not ns.learnQuest.Is(obj, od, npc)   -- (26.53.17: a trainer to learn from, not a mob)
                    and ns.questGivers.DeedOf(od, obj.text, quest, { npc.name }) == "kill" then   -- (26.53.20: not someone to speak to, or a beast to tame)
                    return { name = npc.name, npc = ids[1], quest = qid, objective = oi, picked = true }
                end
            end
        end
    end
    return nil
end
-- Questie's row for a quest, and the game's objectives for it: qdb, quest, objectives (nil: not readable).
local function readQuest(qid)
    local qdb = ns.quests and ns.quests.QuestieDB and ns.quests.QuestieDB()
    local quest = qdb and questieCall(qdb, "GetQuest", qid)
    if not quest then return nil end
    local objectives
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local ok, objs = pcall(C_QuestLog.GetQuestObjectives, qid)
        if ok then objectives = objs end
    end
    return qdb, quest, objectives
end
-- The spec: the quest you picked first (when it has a mob to kill), else the step you're heading to, or nil.
local function stepSpecNow()
    local sel = L.SelectedQuest()
    if sel then
        local qdb, quest, objectives = readQuest(sel)
        local spec = quest and L.SelectedSpec(sel, quest, objectives, qdb)
        if spec then return spec end
    end
    local N = ns.nav
    local step = N and N.plan and N.plan[1]
    local goal = step and step.goal
    local qid = L.StepKey(goal)
    if qid == nil then return nil end
    local qdb, quest, objectives = readQuest(qid)
    if not quest then return nil end
    return L.StepSpec(goal, quest, objectives, qdb)
end
-- The spec, read again when the step changes, when your quest log does (L.StepDirty), or once a second.
L.STEP_SECS = 1
local stepFor, stepAt, stepKept
function L.StepDirty() stepAt = nil end
function L.StepNow()
    local N = ns.nav
    local step = N and N.plan and N.plan[1]
    local key = (L.SelectedQuest() or 0) .. "/" .. tostring(step and step.goal and step.goal.key)
    local now = GetTime()
    if key ~= stepFor or not stepAt or now - stepAt >= L.STEP_SECS then
        stepFor, stepAt = key, now
        local ok, spec = pcall(stepSpecNow)
        stepKept = ok and spec or nil
    end
    return stepKept
end

-- (The job "Flow Look's key", Rotation/Buttons.lua) The button 3 or 4 with that job ticked and a key of its
-- own, or nil. Its key runs this macro and it stands in for the small button. One place decides which
-- button that is (J.LookHost): until the button has a key nothing changes here.
function L.Host()
    local J = ns.buttons
    if not (J and J.LookHost) then return nil end
    local ok, b = pcall(J.LookHost)
    return ok and b or nil
end
-- Does Flow Look watch for the step's one mob by itself? A button having the job does (you chose it there), but for one whose
-- eye you turned off.
function L.StepWatched()
    if L.Host() == nil then return false end
    local off = (db() or {}).autoOff
    local spec = type(off) == "table" and next(off) ~= nil and L.StepNow() or nil
    return not (spec and spec.quest and off[spec.quest .. ":" .. tostring(spec.objective)])
end
-- The keys of the host button that run the macro (its two plain keys; its Shift/Ctrl/Alt presses stay
-- the button's own). Pure when host and keyOf are given. -> { key }
function L.HostKeys(host, keyOf)
    local out = {}
    if not host or not keyOf then return out end
    for n = 1, 2 do
        local k = keyOf(host, n)
        if k and k ~= "" then out[#out + 1] = k end
    end
    return out
end
-- Pure: what each key is bound to. own: Flow Look's own key; hostKeys: the host button's plain keys;
-- hasNames: there's something to look for; macroOk: the macro is there to run.
--   "macro": the key runs the macro; "click": it clicks Flow Look's button (the macro couldn't be made:
--   the press is counted, as before); "idle": a host's key with nothing to look for, kept on the host
--   button itself, whose plain key casts nothing, so it never falls through to whatever the game has on
--   that key (your own bar's spell on a press you meant for Flow).
-- Flow Look's own key with nothing to look for is free, as it always was. Each key once, its own first.
-- lent (26.53.4): the host's keys cast what's due on its button (a buff that's off): a click on it, as when idle.
-- -> { { key, how } }, and the same as one string (nil: no key)
function L.KeyPlan(own, hostKeys, hasNames, macroOk, lent)
    local out, seen, parts = {}, {}, {}
    local function add(k, how)
        if type(k) ~= "string" or k == "" or seen[k] or not how then return end
        seen[k] = true
        out[#out + 1] = { key = k, how = how }
        parts[#parts + 1] = k .. "=" .. how
    end
    local live = hasNames and (macroOk and "macro" or "click") or nil
    for _, k in ipairs(lent and hostKeys or {}) do add(k, "idle") end
    add(own, live)
    for _, k in ipairs(hostKeys or {}) do add(k, live or "idle") end
    return out, #parts > 0 and table.concat(parts, ",") or nil
end
-- Pure: what Flow Look watches. d: its saved data; stepName: the step's one mob (nil: none, or off).
-- -> names, exact (L.Match's), fromStep. What you typed always comes first; the step's mob is matched whole.
function L.Watching(d, stepName)
    d = d or {}
    if #(d.names or {}) > 0 then return d.names, ns.lookEye.Whole(d), false end
    if type(stepName) == "string" and stepName ~= "" then return { stepName }, true, true end
    return {}, d.exact, false
end
-- What it watches now.
function L.Names()
    local spec = L.StepWatched() and L.StepNow() or nil
    return L.Watching(db(), spec and spec.name)
end

-------------------------------------------------------------------------------
-- Alerts
-------------------------------------------------------------------------------
local lastAlert = {}   -- [name] = { at, guid, how = "here" | "taken", dead }
-- Pure (26.52.93): what a match in view is worth saying. last: the last alert of that name; guid, dead, tapped: this
-- one. -> "here", "taken" (someone else tagged it) or nil. Once in L.ALERT_AGAIN seconds, but not when that one has
-- died since (the next one is what you're waiting for), nor when it was someone else's and this one is free.
function L.AlertHow(last, now, guid, dead, tapped)
    if dead then return nil end   -- (a corpse isn't news)
    local how = tapped and "taken" or "here"
    if not last or L.ShouldAlert(last.at, now) then return how end
    if how == "here" and last.how == "taken" then return how end
    if last.dead and guid ~= nil and last.guid ~= guid then return how end
    return nil
end
-- The game's word on a unit: its GUID (nil: hidden), dead, someone else's.
local function unitFacts(unit)
    if not unit then return nil, false, false end
    local okG, guid = pcall(UnitGUID, unit)
    local okD, dead = pcall(UnitIsDead, unit)
    local okT, tapped = pcall(UnitIsTapDenied, unit)
    return okG and A.Safe(guid) or nil, okD and A.Safe(dead) == true, okT and A.Safe(tapped) == true
end
-- One you were told of died: the next of that name is told at once.
function L.NoteDead(unit)
    local name = unit and L.plates[unit]
    local last = name and lastAlert[name]
    if not last or last.dead then return end
    local guid, dead = unitFacts(unit)
    if dead and guid ~= nil and guid == last.guid then last.dead = true end
end
-- (0.35.854) quiet: the mob your step names. The route already takes you there: no sound, no flash,
-- no line in chat and no waypoint, only the button saying it's in sight.
-- unit: the one seen (nil: the minimap's mark).
-- (26.52.94) Nor for a common mob an eye on the Flow Tracker set (LookEye.lua).
local function alert(name, where, map, x, y, quiet, unit)
    L.lastSeenAt = GetTime()   -- (presses while it's in view: the diagnostics)
    local now = GetTime()
    if quiet or (ns.lookEye and ns.lookEye.Quiet(ns.lookEye.Track(), name)) then return false end
    local guid, dead, tapped = unitFacts(unit)
    local how = L.AlertHow(lastAlert[name], now, guid, dead, tapped)
    if not how then return false end
    lastAlert[name] = { at = now, guid = guid, how = how }
    if how == "taken" then
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT.IG_QUEST_FAILED) or 847)
        ns:Print(string.format("Flow Look: %s is here, but someone else has tagged it.", name))
        ns:Log("look", "seen: " .. tostring(name) .. " by " .. tostring(where) .. ", someone else's")
        return true
    end
    pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959)
    if FlashClientIcon then pcall(FlashClientIcon) end
    ns:Print(string.format("Flow Look: %s is here%s. Press Flow Look's button to target it.", name, where and (" (" .. where .. ")") or ""))
    ns:Log("look", "seen: " .. tostring(name) .. " by " .. tostring(where))
    if map and x and ns.waypoint and ns.waypoint.Set then pcall(ns.waypoint.Set, ns.waypoint, map, x, y, name) end
    return true
end

-- A nameplate came into view.
-- (0.35.748) The matching nameplates in view: [unit] = name. The button targets one of them by its
-- nameplate (the game's own unit, as a click on the nameplate would): targeting by the typed name did
-- nothing on Forever (166 presses, none targeted).
L.plates = {}
-- (0.35.755) Someone else's mob (tagged by another player) or a dead one: never tagged or pulled.
function L.Tapped(unit)
    if not unit then return false end
    local okT, tapped = pcall(UnitIsTapDenied, unit)
    local okD, dead = pcall(UnitIsDead, unit)
    return (okT and A.Safe(tapped) == true) or (okD and A.Safe(dead) == true) or false
end
-- Pure: the first nameplate (by number) that isn't someone else's (isTapped(unit) -> true), or nil.
function L.FreePlate(plates, isTapped)
    local best, bestN
    for unit in pairs(plates or {}) do
        if not (isTapped and isTapped(unit)) then
            local n = tonumber(unit:match("(%d+)$")) or 0
            if not best or n < bestN then best, bestN = unit, n end
        end
    end
    return best
end
-- Pure: the nameplate to target: the first by its unit's name (nameplate1 before nameplate12), or nil.
function L.FirstPlate(plates)
    local best
    for unit in pairs(plates or {}) do
        local n, b = tonumber(unit:match("(%d+)$")) or 0, best and (tonumber(best:match("(%d+)$")) or 0)
        if not best or n < b then best = unit end
    end
    return best
end
-- A nameplate (unit), seen: one of the names? (0.35.753: also for the nameplates already on screen when
-- you set a name, and your target: "If I target it, it still doesn't flash or let me know.")
function L.SeePlate(unit, where)
    local names, exact, fromStep = L.Names()
    if not (#names > 0 and unit) then return end
    local okN, name = pcall(UnitName, unit)
    name = okN and A.Safe(name) or nil
    -- (Whether the game lets Flow read nameplates' names at all: the diagnostics.)
    L.seen.platesAll = (L.seen.platesAll or 0) + 1
    if name then L.seen.platesNamed = (L.seen.platesNamed or 0) + 1 end
    local hit = L.Match(name, names, exact)
    if hit then
        L.seen.plates = L.seen.plates + 1
        if unit:find("^nameplate") then L.plates[unit] = name; L.NoteOther(unit, nil) end
        -- (26.51.11) A part of a name ("shadowstalker"): the whole name seen goes into the macro (LookSetup.lua).
        if L.Learn then pcall(L.Learn, hit, name) end
        pcall(L.NotePerson, unit, name)   -- (26.53.278: someone to talk to?)
        alert(name, where or "its nameplate", nil, nil, nil, fromStep, unit)
        L.Ask()
    elseif name and unit:find("^nameplate") and L.NoteOther(unit, name) then
        L.Ask()   -- (26.53.63: a word in the macro would find this one: LookWords.lua)
    end
    return name ~= nil and name ~= UNKNOWNOBJECT   -- (false: the game hasn't its name yet)
end
-- (26.52.93) A mob that comes back beside you gets its nameplate in the same moment, sometimes before the game has
-- its name: looked at once more half a second later, and when the game says it has the name.
ns:On("NAME_PLATE_UNIT_ADDED", function(unit)
    if L.SeePlate(unit) == false and C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() if not L.plates[unit] then pcall(L.SeePlate, unit) end end)
    end
end)
ns:On("UNIT_NAME_UPDATE", function(unit)
    if type(unit) == "string" and unit:find("^nameplate") and not L.plates[unit] then L.SeePlate(unit) end
end)
-- Every nameplate on screen now (a name just set; the ones already there never "appear").
function L.ScanPlates()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return 0 end
    local ok, list = pcall(C_NamePlate.GetNamePlates)
    local n = 0
    for _, plate in ipairs(ok and list or {}) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if type(unit) == "string" then n = n + 1; L.SeePlate(unit) end
    end
    return n
end
ns:On("NAME_PLATE_UNIT_REMOVED", function(unit)
    if unit and L.NoteOther(unit, nil) then L.Ask() end
    if unit and L.plates[unit] then
        pcall(L.NoteDead, unit)
        L.plates[unit] = nil
        L.Ask()
    end
end)

-- The game's own marks on the minimap (rares, treasures): their names and where they are.
local function vignettes()
    local names, exact, fromStep = L.Names()
    L.markSeen = nil   -- (the one marked there now: LookNear.lua)
    if not (#names > 0 and C_VignetteInfo and C_VignetteInfo.GetVignettes) then return end
    local okL, list = pcall(C_VignetteInfo.GetVignettes)
    if not (okL and type(list) == "table") then return end
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    for _, guid in ipairs(list) do
        local okI, info = pcall(C_VignetteInfo.GetVignetteInfo, guid)
        local name = okI and type(info) == "table" and A.Safe(info.name) or nil
        local hit = L.Match(name, names, exact)
        if hit then
            L.seen.vignettes = L.seen.vignettes + 1
            L.markSeen = name
            if L.Learn then pcall(L.Learn, hit, name) end
            local x, y
            if map and C_VignetteInfo.GetVignettePosition then
                local okP, pos = pcall(C_VignetteInfo.GetVignettePosition, guid, map)
                if okP and pos and pos.GetXY then x, y = pos:GetXY() end
            end
            alert(name, "on your minimap", x and map or nil, x, y, fromStep)
        end
    end
end
L._Vignettes = vignettes
-- Other names to look for: the nameplates kept were the old names' ones; what's in sight now is looked at again.
function L.Rescan()
    wipe(L.plates); wipe(L.others)
    pcall(L._Vignettes); pcall(L.ScanPlates)
end
ns:On("VIGNETTE_MINIMAP_UPDATED", function() pcall(vignettes) end)
ns:On("VIGNETTES_UPDATED", function() pcall(vignettes) end)

-------------------------------------------------------------------------------
-- The button: targets the name, then pulls it
-------------------------------------------------------------------------------
local btn, build   -- (build: below; declared here, L.Apply calls it)
-- Pure: the key as the buttons show one ("F12", "S-F12"), or "" for none.
function L.KeyText(key) return ns.keyNames.Short(key) end
-- Pure: the tooltip's rows. names; key; mode ("target" | "pull"); full: Ctrl held; presses: what each press does (L.KeyLines; none:
-- said here). -> { text }
function L.TipRows(names, key, mode, full, presses)
    local rows = { "Flow Look" .. ((key and key ~= "") and (" · " .. key) or "") }
    for _, l in ipairs(presses or {}) do rows[#rows + 1] = l end
    if #rows == 1 then rows[2] = (mode == "pull" or mode == "tag") and "Its key: the tag spell on your target." or ("Its key: target " .. L.Who(names) .. " (a macro of yours, \"Flow Look\", does it: the game lets a macro target, not an add-on).") end
    if not full then
        rows[#rows + 1] = "Hold Ctrl for more"
        return rows
    end
    rows[#rows + 1] = "Watching for: " .. L.Few(names, 8)
    rows[#rows + 1] = "Spam it: it targets it and casts your tag spell on it, never on anyone else. Someone else's is left alone too, but in a fight the key can't tell."
    rows[#rows + 1] = "A press that cast nothing: the words under the button say why."
    rows[#rows + 1] = "Flow can't put a skull on it (the game keeps raid marks to its own UI): /tm 8 in a macro of yours does."
    rows[#rows + 1] = "/flow look key <KEY> for a key; /flow look off to stop."
    return rows
end
-- Pure (26.52.93): what else the key does, or nil. key: Flow Look's; action: what the game's key bindings have on it;
-- words: that in words; rests: it's given back in here (L.Rests). Flow only ever lays its key over the game's, while it
-- looks for something (26.52.103): "flow look will take over when it's active, and then when it's not active, it'll go back".
function L.KeyTaken(key, action, words, rests)
    if type(key) ~= "string" or key == "" or action == "MACRO " .. L.MACRO then return nil end
    key = L.KeyWords(key)
    local own = type(action) == "string" and action ~= "" and (words or action) or nil
    if rests then
        return string.format("In here %s %s until one shows: what Flow Look looks for was set before you came in.", key, own and ("does " .. own) or "is left alone")
    end
    return own and string.format("%s is Flow Look's while it looks for something. The rest of the time: %s.", key, own) or nil
end
-- The same for the key it has now.
function L.KeyNote()
    local d = db()
    if not (d and d.key and L.KeyAction) then return nil end
    local action = L.KeyAction(d.key)
    return L.KeyTaken(d.key, action, L.ActionNow(action), L.keyRests)
end
-- The tooltip (again when Ctrl goes down or up over it).
function L.Tip(owner)
    ns.Tip(owner, "ANCHOR_BOTTOM")
    local mode = (btn and btn.sig and btn.sig:find("^pull:")) and "pull" or "target"
    local names, _, fromStep = L.Names()
    local presses = #names > 0 and L.KeyLinesNow() or {}
    if fromStep then GameTooltip:AddLine("Your step names it: " .. tostring(names[1]), 1, 1, 1) end
    for i, r in ipairs(L.TipRows(names, L.KeyNow(), mode, ns.hands.Ctrl(), presses)) do
        local c = i <= math.max(2, 1 + #presses) and 1 or 0.75
        if i == 1 then GameTooltip:AddLine(r, 1, 0.82, 0) else GameTooltip:AddLine(r, c, c, c, true) end
    end
    local taken = L.KeyNote()
    if taken then GameTooltip:AddLine(taken, 1, 0.6, 0.3, true) end
    GameTooltip:Show()
end
ns:On("MODIFIER_STATE_CHANGED", function(key)
    if (key == "LCTRL" or key == "RCTRL") and btn and GameTooltip:IsShown() and GameTooltip:IsOwned(btn) then pcall(L.Tip, btn) end
    L.ShowOnly(btn)   -- (26.53.278: "mark only" while it's held, LookOnly.lua)
end)
ns:On("UPDATE_STEALTH", function() L.ShowOnly(btn) end)
-- Where the button goes, in UIParent's own units from its bottom left: under the arrow's middle, or
-- near the top middle of the screen when there's no arrow. -> x, y (the button's top)
function L.Below(arrow, parent)
    local pw, ph = parent:GetWidth(), parent:GetHeight()
    local ok, cx, bottom = false, nil, nil
    if arrow and arrow.GetCenter then
        ok = pcall(function()
            cx = arrow:GetCenter()
            bottom = arrow:GetBottom()
            local s = (arrow:GetEffectiveScale() or 1) / (parent:GetEffectiveScale() or 1)
            cx, bottom = cx and cx * s, bottom and bottom * s
        end)
    end
    if ok and cx and bottom then return cx, bottom - 24 end
    return pw / 2, ph - 140
end
-- To its place: where you put it, at your size, or under the arrow. (The button's only out of a fight; its sample's: LookSample.lua.)
function L.Stand(f)
    local d = db() or {}
    ns.RestorePlace(f, d)
    if d.point then return end
    local x, y = L.Below(_G.FlowNavArrow, UIParent)
    local s = f:GetScale()
    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "BOTTOMLEFT", x / s, y / s)
end
-- Its picture with the edge, and the line under it: f.icon, f.text.
function L.DrawFace(f)
    f:SetSize(L.SIZE, L.SIZE)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local edge = f:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -2, 2); edge:SetPoint("BOTTOMRIGHT", 2, -2)
    local c = ns.theme.arrow
    edge:SetColorTexture(c[1], c[2], c[3], 1)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.text:SetPoint("TOP", f, "BOTTOM", 0, -3)
end
-- A button of yours does its work: this small one never comes up. (26.52.106: the button with "Out in the world" does it and Flow Look
-- has no key of its own: that one shows it.)
function L.StoodIn(host) return host ~= nil or (L.WorldButton() ~= nil and not L.KeyNow()) end
-- (0.35.753) What tags it: a ranged, instant spell, from as far as it reaches. "I want it to be a ranged
-- attack ... Faerie Fire will tag the mob for me, and that's 30-yard distance instant cast ... Moonfire
-- ... much better than Shred, which I have to be within melee range." The first you know and can cast
-- in the shape you're in, every class's (a hit or a debuff tags a mob alike); your pull spell if none.
L.TAG = { "Faerie Fire (Feral)", "Faerie Fire", "Moonfire", "Shadow Word: Pain", "Corruption", "Arcane Shot",
    "Serpent Sting", "Earth Shock", "Frost Shock", "Fire Blast", "Exorcism", "Judgement", "Throw", "Shoot" }
-- Pure: the first of the list known and usable now. knows(spell), usable(spell) -> true/false. (26.52.99) reach(spell):
-- true or false in or out of range, nil when the game says it can't go on that mob (or won't say): one that can comes first.
function L.PickTag(knows, usable, reach)
    local first
    for _, spell in ipairs(L.TAG) do
        if knows(spell) and usable(spell) then
            if not reach or reach(spell) ~= nil then return spell end
            first = first or spell
        end
    end
    return first
end
ns:On("UPDATE_SHAPESHIFT_FORM", function() L.Ask() end)   -- (a form changes what tags)
-- Your class's pull spell, for one with no tag spell to cast. (What the key casts: L.TagNow, LookKey.lua.)
function L.PullSpell()
    local E = ns.rotation
    local def = E and E.Definition and E:Definition()
    if not (def and def.pullLock) then return nil end
    local ok, spell = pcall(def.pullLock, nil, E)
    return ok and spell or nil
end
-- (0.35.749) One press, counted once: a key held down and let go can click on the way down, on the way
-- up, or both (the game's "cast on key down" setting decides). 0.35.748 counted only the down half, and
-- a press that clicks only on the way up wasn't counted at all. -> true for the click to count.
L.lastDown = nil
function L.OnePress(button, down, now)
    if button == "RightButton" then return false end
    if down == false and L.lastDown and now - L.lastDown < 1 then return false end   -- (its down half was counted)
    if down then L.lastDown = now end
    return true
end

-- (0.35.749) What each press was set to do and what the game made of it: "I pushed a button and nothing
-- happens." Its action and unit at the press, a fight or not, your target before and after, a cast the
-- game sent, and any error it showed (out of range, no target...). The last few go in the diagnostics.
L.KEEP_PRESSES = 8
L.presses = {}
-- only: the key that only marks (LookOnly.lua).
function L.StartPress(b, only)
    -- (26.52.99) Pressed again before the last one was read: that one is finished first, or it was lost.
    if L.current then L.FinishPress() end
    local get = SecureButton_GetModifiedAttribute
    local function attr(name) if get then return get(b, name, "LeftButton") end return b:GetAttribute(name) end
    local okT, tname = pcall(UnitName, "target")
    L.current = { at = date("%H:%M:%S"), t = GetTime(), combat = InCombatLockdown() and true or false,
                  type = attr("type"), unit = attr("unit"), spell = attr("spell"), before = okT and A.Safe(tname) or nil,
                  pick = L.lastPick and L.PickLine(L.lastPick) or nil,
                  closer = L.lastPick and L.lastPick.closer and (L.lastPick.unit or L.lastPick.first or L.lastPick.try) or nil,
                  how = L.lastPick and L.lastPick.how or nil, skipped = L.lastPick and L.lastPick.skipped or nil,
                  only = only or nil }
    if only then L.current.closer = nil end   -- (that one is the tagging key's)
    if only then L.current.lines = L.onlyUse == "mark" and L.onlyBody or nil else L.current.lines = L.macroBody end
    local names, exact = L.Names()
    L.current.match = L.Match(L.current.before, names, exact) ~= nil
    L.current.another0, L.current.beforeSafe = L.OtherEnemy(names, exact), L.SafeName("target")
    -- (26.51.11) Whether the macro the key ran had the lines Flow wants, and which mob your target was (its
    -- GUID): tells whether /targetexact with one of that name already targeted keeps it or goes to another.
    local okG, g = pcall(UnitGUID, "target")
    L.current.bguid = okG and A.Safe(g) or nil
    if L.MacroWord then
        local okW, w = pcall(L.MacroWord)
        L.current.macro = okW and w or nil
    end
    L.current.words, L.current.whole = L.macroWords, L.macroWhole   -- (26.53.63: what its macro asks for)
    if not only then L.NoteAsk(L.current) end   -- (26.53.59: this press marks one that's too far)
    L.NoteTm(L.current)
end
function L.FinishPress()
    local c = L.current
    if not c then return end
    L.current = nil
    local okT, tname = pcall(UnitName, "target")
    c.after = okT and A.Safe(tname) or nil
    -- (0.35.1035) Whether the press left a dead one or someone else's targeted: tells if the game's search
    -- by name (the setting off, or none in sight) lands on corpses or others' mobs on Forever.
    local okD, dead = pcall(UnitIsDead, "target")
    local okP, tapped = pcall(UnitIsTapDenied, "target")
    c.afterState = L.AfterState(c.after ~= nil, okD and A.Safe(dead) == true, okP and A.Safe(tapped) == true)
    local okG, g = pcall(UnitGUID, "target")
    g = okG and A.Safe(g) or nil
    c.another = (c.bguid ~= nil and g ~= nil and c.bguid ~= g and c.before == c.after) or nil
    -- (26.52.105) It was to switch to a closer one: did it?
    if c.closer and not c.combat then
        local okU, same = pcall(UnitIsUnit, "target", c.closer)
        c.switched = okU and A.Safe(same) == true
        L.SwitchDone(c.switched, GetTime())
    end
    local names, exact = L.Names()
    pcall(L.CheckWord, c, names, exact)
    -- (26.53.282) Did it cast on one nobody looked for? And what it was, kept over a reload (LookKey.lua).
    c.afterSafe = L.SafeName("target")
    pcall(L.ReadPress, c, c.after, function(n) return L.Match(n, names, exact) ~= nil end)
    pcall(L.KeepPress, c)
    -- (26.52.99) It cast nothing: why, kept over a reload (LookKey.lua).
    if c.cast and not c.failed then L.lastCastAt = c.t end
    -- (26.53.278) The one that only marks casts nothing on purpose: whether it did mark is what's kept.
    if c.only then
        local okC, can = pcall(UnitCanAttack, "player", "target")
        L.NoteOnly(c, not c.afterState and L.Match(c.after, names, exact) ~= nil and okC and A.Safe(can) ~= false)
    end
    local why, words, facts
    if not c.only then why, words, facts = L.PressWhy(c) end
    c.why = words
    local okM, miss = pcall(L.NoteMiss, c, why, words, facts)
    if c.mark and okM and miss then
        c.miss = miss
        L.MissMark(miss)
        if c.markHad ~= nil then L.MissMark(miss, c.markHad) end
    end
    if facts then pcall(L.CheckFar, facts) end   -- (sent at first, refused after)
    L.presses[#L.presses + 1] = c
    while #L.presses > L.KEEP_PRESSES do table.remove(L.presses, 1) end
end
-- Pure (0.35.1035): your target after a press, if it's one Flow Look should never have left you on. -> text or nil
function L.AfterState(has, dead, tapped)
    if not has then return nil end
    if dead then return "dead" end
    if tapped then return "someone else's" end
    return nil
end
-- Pure: a press in words.
function L.PressLine(c)
    return (c.only and "(mark only) " or "") .. string.format("%s: set to %s %s%s (%s); target %s -> %s; cast %s; the game said %s", tostring(c.at),
        tostring(c.type or "nothing"), tostring(c.spell or c.unit or "-"), (c.spell and c.unit) and (" on " .. tostring(c.unit)) or "",
        c.combat and "in a fight" or "out of a fight", tostring(c.before or "none"), tostring(c.after or "none"),
        tostring(c.cast or "nothing"), c.err and ("\"" .. tostring(c.err) .. "\"") or "nothing") .. (c.pick and ("; picked " .. c.pick) or "")
        .. (c.afterState and ("; your target after: " .. c.afterState) or "")
        .. (c.another and "; another one of that name" or "")
        .. (c.byWord and ("; found by \"" .. c.byWord .. "\"" .. (c.wrong and ", NOT one looked for" or "")) or "")
        .. (c.switched ~= nil and (c.switched and "; switched to the closer one" or "; NOT the closer one") or "")
        .. (c.why and ("; cast nothing: " .. c.why) or "")
        .. (c.mark and ("; a mark asked for " .. (c.mark.target and "on your target" or "by its nameplate") .. ": "
            .. (c.markHad and "it had it after" or c.markHad == false and "NOT there after" or "not known")) or "")
        .. (c.only and ("; " .. (not c.tm and "no mark asked for" or "a mark asked for: " .. (c.markHad and "it had one after" or c.markHad == false and "NOT there after" or "nobody found"))) or "")
        .. (c.macro and ("; macro " .. tostring(c.macro)) or "")
end
ns:On("UI_ERROR_MESSAGE", function(_, message)
    local c = L.current
    if c and GetTime() - c.t < 0.6 then c.err = A.Safe(message) or c.err end
end)
ns:On("UNIT_SPELLCAST_SENT", function(unit, on, guid, spellID)
    local c = L.current
    if unit == "player" and c and GetTime() - c.t < 0.6 then
        c.cast, c.castGuid, c.failed = A.Safe(A.SpellInfo(A.Safe(spellID) or 0)), A.Safe(guid), nil
        on = A.Safe(on)
        c.on = type(on) == "string" and on ~= "" and on or nil
        c.castIn = GetTime() - c.t
        -- (Kept by name only when it's the one you had, or one looked for: it could be another player.)
        c.onSafe = c.on and (c.on == c.before and c.beforeSafe or L.Match(c.on, (L.Names()), false) and c.on or "someone else") or nil
    end
end)
-- A unit's name to keep; another player is only that.
function L.SafeName(unit)
    local okN, name = pcall(UnitName, unit)
    name = okN and A.Safe(name) or nil
    if not name then return nil end
    local okP, player = pcall(UnitIsPlayer, unit)
    return okP and A.Safe(player) == false and name or "a player"
end
-- Is your target a live enemy that isn't one you look for? (Hidden whether you can attack it: counted as one.)
function L.OtherEnemy(names, exact)
    local okN, name = pcall(UnitName, "target")
    name = okN and A.Safe(name) or nil
    if not name or L.Match(name, names, exact) then return false end
    local okC, can = pcall(UnitCanAttack, "player", "target")
    local okD, dead = pcall(UnitIsDead, "target")
    return not (okC and A.Safe(can) == false) and not (okD and A.Safe(dead) == true)
end
-- (26.52.99) Sent, and then refused (behind a wall, too far after all): that press cast nothing.
ns:On("UNIT_SPELLCAST_FAILED", function(unit, guid)
    local c = L.current
    guid = A.Safe(guid)
    if unit == "player" and c and c.cast and guid ~= nil and guid == c.castGuid then c.failed = true end
end)

-- (0.35.757) The macro the key runs (this character's). Its lines: L.KeyBody (LookKey.lua).
L.MACRO = "Flow Look"
-- (0.35.999) "Every time I hit the button, it would take who I had targeted and detarget, then retarget
-- them, then detarget them ... If one was killed, it would target it even though it was dead ... other
-- people got the tags." Silithid Invaders, 13 Dec. The macro's looking lines began with /cleartarget and
-- ended with /targetlasttarget [noexists], so a press with a dead or someone else's Invader targeted
-- cleared it and put it back, and the game's /target by name doesn't skip the dead or the tapped. Now
-- Flow picks, out of a fight, among the matching mobs it can see (your target and their nameplates), and
-- the macro does only what the pick says:
--   keep:  your target is a live one nobody else has: never cleared or flipped, the tag spell on it, unless a free one is
--          closer (26.52.105, below);
--   plate: the first live free one in sight (in your tag spell's range when the game says): targeted by
--          its nameplate, tagged in the same press only if it was found, your old target back if not;
--   none:  the ones in sight are all dead, someone else's or out of range: the press changes nothing;
--   look:  none in sight, or only free ones still too far: the game's own search by name, tagged only if alive.
-- A macro can ask "dead" ([nodead]) but not "someone else's": that's why Flow picks between presses.
-- (26.52.99) careful: one in sight is someone else's, so a search by name could find that one; leave: your target isn't
-- one to tag (someone else's, or other: another live enemy as a fight begins). What each pick puts in the macro, in and
-- out of a fight: L.KeyBody (LookKey.lua).
-- kind (26.52.100): the name of the one picked, the first the macro looks for when you look for several. The nearest free one:
-- the game says only "within 10 yards", "within 28" and "in your spell's range" of a mob, so between two as near as that
-- the one picked before stays (prev, its unit), or the first nameplate.
-- closer (26.52.105): "I was passing another one. It was really close to me, and I should have switched targets to the closest
-- one ... But it kept the focus on the farther away mob." Your own target gives way to a free one the game says is closer:
-- within 10 yards against further, within 28 against further, or in your spell's range against out of it. Two in the same of
-- those steps: yours stays (the game tells no more), so it never flips to and fro. stay: the last such press ended on
-- another mob than the closer one (L.SwitchDone), so yours is kept a few seconds.
-- friend, marked (26.52.106): someone to talk to, with a mark already. Such a one is done with, so any mob or other person in
-- sight comes before it.
-- Pure. cands: { { unit, name, isTarget, friend, marked, dead, tapped, near (1, 2; nil: further or not known), inRange (false: out of range, nil: unknown) }, stay, blind = true (only your
-- target: Flow sees no nameplates, so there may be a free one it doesn't know of) }; into: a pick to fill again
-- -> { how = "keep"|"plate"|"none"|"look", unit = chosen, kind, closer, skipped = { dead, tapped, range }, careful, leave }
local NOBODY = {}
L.FAR = 3
-- Pure: how far one is, as far as the game says: 1, 2 (L.NearOf), 3 in the spell's range, 4 out of it, nil not said.
function L.Band(c)
    if c.friend and c.marked then return L.FAR + 2 end
    return c.near or (c.inRange == true and L.FAR) or (c.inRange == false and L.FAR + 1) or nil
end
function L.PickMob(cands, other, into, prev)
    local p = into or { skipped = {} }
    local s = p.skipped
    s.dead, s.tapped, s.range, s.unknown = 0, 0, 0, nil
    p.how, p.unit, p.careful, p.leave, p.blind = "look", nil, nil, other and true or nil, nil
    p.kind, p.closer, p.friend, p.marked = nil, nil, nil, nil
    local best, bestN, far, mine
    cands = cands or NOBODY
    for _, c in ipairs(cands) do
        if c.dead then s.dead = s.dead + 1
        elseif c.tapped then
            s.tapped = s.tapped + 1
            if c.isTarget then p.leave = true end
        elseif c.isTarget then mine = c
        elseif c.inRange == false then
            s.range = s.range + 1
            far = far or c.name
        else
            -- (0.35.1035) The game didn't say (no tag spell, or nameplates' range hidden): counted, so the
            -- diagnostics tell whether "out of range" can ever be skipped on Forever.
            if c.inRange == nil then s.unknown = (s.unknown or 0) + 1 end
            local n = (c.friend and c.marked and L.FAR + 2 or c.near or L.FAR) * 1000 + (c.unit == prev and 0 or tonumber(tostring(c.unit):match("(%d+)$")) or 0)
            if not best or n < bestN then best, bestN = c, n end
        end
    end
    if mine then
        -- (Your target, live and free, wins over any nameplate that isn't surely closer, wherever it stands in the list.)
        local at = best and not cands.stay and L.Band(best)
        if not (at and at < (L.Band(mine) or L.FAR)) then
            p.how, p.unit, p.leave, p.kind = "keep", mine.unit, nil, mine.name
            p.friend, p.marked = mine.friend or nil, mine.friend and mine.marked or nil
            return p
        end
        p.closer, p.leave = true, nil
    end
    p.careful = s.tapped > 0 or nil
    p.kind = best and best.name or far
    if best then
        p.how, p.unit, p.friend, p.marked = "plate", best.unit, best.friend or nil, best.friend and best.marked or nil
    -- (26.52.99) Only free ones, all too far: targeted all the same, and each press as you run up tries the tag.
    elseif cands[1] and cands.blind then p.blind = true
    elseif cands[1] and not (s.range > 0 and s.tapped == 0 and s.dead == 0) then p.how = "none" end
    return p
end
-- A press that should have gone to a closer one is over. there: you have that one now. Not: the game went by the name to
-- another (or takes no nameplate in a macro), so yours is kept a while, or every press would let go of it and take it back.
L.STAY_SECS = 3
function L.SwitchDone(there, now)
    L.stayUntil = (not there) and now + L.STAY_SECS or nil
end
-- Pure: the names in a few words, the first one meant and how many more: "Witherbark Headhunter +2". first: that one.
function L.Who(names, first)
    first = first or (names and names[1])
    return tostring(first or "?") .. (#(names or {}) > 1 and (" +" .. (#names - 1)) or "")
end
-- Pure: the button's line for a pick. name: the first name looked for; plateName: the picked one's.
function L.PickWords(pick, name, plateName, tag)
    local how = pick and pick.how or "look"
    if how == "keep" then return tag and ("Tag " .. tostring(plateName or name) .. ": " .. tag) or ("Got " .. tostring(plateName or name)) end
    if pick and pick.closer then return "Closer: " .. tostring(pick.kind or name) end
    if how == "plate" then return (tag and "Target and tag " or "Target ") .. tostring(plateName or name) .. " (in sight)" end
    if how == "none" and pick and pick.skipped and (pick.skipped.range or 0) > 0 then return tostring(name) .. ": out of range" end
    if how == "none" then return "No live " .. tostring(name) .. " in range" end
    return "Look for " .. tostring(name)
end
-- Pure: a pick in words, for the diagnostics.
function L.PickLine(pick)
    if not pick then return "no pick" end
    local s = pick.skipped or {}
    return string.format("%s%s; skipped %d dead, %d someone else's, %d out of range", tostring(pick.how),
        pick.unit and (" " .. tostring(pick.unit)) or "", s.dead or 0, s.tapped or 0, s.range or 0)
        .. ((s.unknown or 0) > 0 and string.format("; range not known for %d", s.unknown) or "")
        .. (pick.careful and pick.how == "look" and "; careful: no tag before it's your target" or "")
        .. (pick.kind and "; first looked for: " .. tostring(pick.kind) or "")
        .. (pick.closer and "; closer than your target" or "")
        .. (pick.leave and "; your target isn't one to tag" or "")
end
-- (26.53.278) Someone you could talk to can be attacked now, or the other way round.
ns:On("UNIT_FACTION", function(unit)
    local name = unit and L.plates[unit]
    if name and L.NotePerson(unit, name) then L.Ask() end
end)
-- The matching mobs Flow can see now: your target and the nameplates it has seen with one of the names.
-- pool ({ spare = {} }): filled again instead of new tables, for the look four times a second (L.Watch).
-- -> the list, and whether your target is another live enemy
local function addCand(out, n, unit, isTarget, tag, name)
    local okE, e = pcall(UnitExists, unit)
    if not (okE and A.Safe(e)) then return n end
    local okD, dead = pcall(UnitIsDead, unit)
    local okT, tapped = pcall(UnitIsTapDenied, unit)
    n = n + 1
    local c = out.spare and out.spare[n] or {}
    if out.spare then out.spare[n] = c end
    c.unit, c.isTarget, c.dead, c.tapped = unit, isTarget, okD and A.Safe(dead) == true, okT and A.Safe(tapped) == true
    c.name, c.near, c.inRange = name, L.NearOf(unit), L.RangeOf(tag, unit)
    c.friend, c.marked = L.IsPerson(name) or nil, nil
    if c.friend then
        c.inRange = nil   -- (nothing is cast on them)
        c.marked = L.HasMark(unit) or nil   -- (26.53.278: the game hides which mark it is; that was read as none)
    end
    -- (26.53.59: which one, and is it too far: LookFar.lua.)
    c.guid, c.mark = L.GuidOf(unit), L.MarkOf(unit)
    c.beyond = c.near == nil and not L.IsSpell(tag) and L.Beyond(unit) or nil
    out[n] = c
    return n
end
function L.Candidates(names, exact, tag, pool)
    local out, n, other = pool or {}, 0, false
    local okN, tname = pcall(UnitName, "target")
    tname = okN and A.Safe(tname) or nil
    if tname then
        -- (Whether you can attack it hidden: counted as one you can, or the key would look past your own target.)
        local okC, canAttack = pcall(UnitCanAttack, "player", "target")
        if not okC or A.Safe(canAttack) ~= false or L.IsPerson(tname) then
            if L.Match(tname, names, exact) then n = addCand(out, n, "target", true, tag, tname)
            else
                local okD, dead = pcall(UnitIsDead, "target")
                other = not (okD and A.Safe(dead) == true)
            end
        end
    end
    for unit, name in pairs(L.plates) do
        local okS, same = pcall(UnitIsUnit, unit, "target")
        if not (okS and A.Safe(same)) then n = addCand(out, n, unit, false, tag, name) end
    end
    for i = #out, n + 1, -1 do out[i] = nil end
    out.blind = n == 1 and next(L.plates) == nil or nil
    out.stay = L.stayUntil ~= nil and GetTime() < L.stayUntil or nil
    return out, other
end
-- Makes the macro, or rewrites it when its lines change (out of a fight: the game allows it only then).
-- -> true while there is one to run. Its last error is kept for the diagnostics.
function L.EnsureMacro(body)
    if InCombatLockdown() then return L.macroOk == true end
    if not (CreateMacro and EditMacro and GetMacroIndexByName) then L.macroOk, L.macroError = false, "this client can't make macros"; return false end
    -- (26.51.11) Kept only while the macro still has those lines: one you edited or deleted is written again.
    if body == L.macroBody and L.macroOk then
        local same = true
        if L.MacroNow then
            local okN, _, have = pcall(L.MacroNow)
            same = not okN or (have ~= nil and (L.SameBody(have, body) or L.macroOdd == body))
        end
        if same then return true end
    end
    local okI, idx = pcall(GetMacroIndexByName, L.MACRO)
    idx = okI and tonumber(idx) or 0
    local ok, err
    local before
    if idx > 0 and L.MacroNow then
        local okN, _, have = pcall(L.MacroNow)
        before = okN and have or nil
    end
    if idx > 0 then ok, err = pcall(EditMacro, idx, L.MACRO, "INV_Misc_QuestionMark", body)
    else
        ok, err = pcall(CreateMacro, L.MACRO, "INV_Misc_QuestionMark", body, true)
        if ok and not err then ok, err = false, "your character's macros are full" end
    end
    L.macroOk = ok and true or false
    L.macroError = (not ok) and tostring(err) or nil
    if ok then L.macroBody = body end
    -- (26.51.11) Read back: if the game keeps the lines a little differently, it isn't written again at every
    -- change of target (the diagnostics show what it kept).
    if ok and L.MacroNow then
        local okB, _, back = pcall(L.MacroNow)
        if okB and back and before and L.SameBody(back, before) and not L.SameBody(back, body) then
            -- (26.52.99) Still the old lines: the game took nothing. Taken for "kept differently" before, and the
            -- key went on with them. Written again in a moment (L.Watch).
            L.macroBody, L.macroMissed = nil, GetTime()
            L.macroRefused = (L.macroRefused or 0) + 1
            if L.macroRefused <= 3 then ns:Log("look", "the game kept the macro's old lines") end
        elseif okB and back and not L.SameBody(back, body) then
            L.macroOdd, L.macroBack = body, back
            ns:Log("look", "the game kept the macro's lines differently: " .. tostring(back):gsub("\n", " | "))
        end
    end
    if not ok then ns:Log("look", "the Flow Look macro: " .. tostring(L.macroError)) end
    return L.macroOk
end

-- (0.35.749) Every call of L.Apply goes through here: an error used to vanish in a pcall, and the button
-- kept doing what it did before without a word. Now it's kept for the diagnostics and Flow's problems.
function L.SafeApply()
    local ok, err = ns.fallBack.Run("Flow Look", L.Apply)
    if err and not ok then
        L.applyError = tostring(err)
        ns:Log("look", "setting the button: " .. L.applyError)
    end
    return ok
end
-- Pure (26.52.100): the key that presses Flow Look, for every place that shows one. d: its saved data; other: a key the game
-- has on the macro, set in its own Key Bindings (it works with none set here).
function L.KeyShown(d, other)
    local key = type(d) == "table" and d.key or nil
    if type(key) == "string" and key ~= "" then return key end
    return type(other) == "string" and other ~= "" and other or nil
end
-- d: its saved data (nil: read).
function L.KeyNow(d)
    local other
    if GetBindingKey then
        local ok, k = pcall(GetBindingKey, "MACRO " .. L.MACRO)
        other = ok and A.Safe(k) or nil
    end
    return L.KeyShown(d or db(), other)
end
-- The key's text beside the button: grey while the key is your own (nothing to look for, or L.Rests). b: the button (the
-- tests' own); live: it's Flow Look's now (nil: as last told).
function L.PaintKey(b, live)
    b = b or btn
    if not (b and b.keyText) then return end
    if live ~= nil then b.keyLive = live end
    local text = L.KeyText(L.KeyNow())
    if L.tail and b.keyLive and text ~= "" then text = text .. " " .. L.tail end   -- ("(mark only)": LookOnly.lua)
    b.keyText:SetText((b.keyLive or text == "") and text or ("|cff808080" .. text .. "|r"))
end
ns:On("UPDATE_BINDINGS", function() L.PaintKey() end)
-- Pure (26.52.103): is the key left to you though it looks for something? "Let's say I'm in a dungeon, that could be a really nice
-- hotkey for me to pop a pot or something like that, or an interrupt": in a dungeon, a battleground or a raid (place: which;
-- "" outside), when what it looks for was set somewhere else (begun) and no live one is in sight.
function L.Rests(begun, place, inSight)
    return place ~= nil and place ~= "" and begun ~= place and not inSight
end
-- Pure: where what it looks for was set. was: the names before (a list as text, nil: none); begun: where those were; names: now;
-- fromStep: your step names them, not you. Only a name of yours that's new counts as set here: the step's own mob changes by
-- itself, and one done with and gone from the list sets nothing.
function L.BegunAt(was, begun, names, fromStep, place)
    if fromStep then return "" end
    if was == nil or begun == nil then return place end
    for _, n in ipairs(names) do
        if not ("," .. was .. ","):find("," .. n .. ",", 1, true) then return place end
    end
    return begun
end
-- Which dungeon, battleground or raid you're in; "" outside.
function L.Place()
    local inside, kind = ns.inside.Where()
    if not inside or kind == "none" then return "" end
    return tostring(select(3, ns.inside.Info()) or "inside")
end
-- Is a live one in sight? cands: L.Candidates'.
function L.InSight(cands)
    for _, c in ipairs(cands or {}) do if not c.dead then return true end end
    return false
end
-- (Through a dungeon's door the key changes hands: a moment later, once the game knows where you are.)
-- (After a login or a /reload FirstUp.lua asks, once your macros are there.)
ns:On("PLAYER_ENTERING_WORLD", function() if C_Timer and C_Timer.After and not ns.firstUp.loading then C_Timer.After(1, function() L.Ask() end) end end)
-- Binds the keys (L.KeyPlan) on the button b, when what they should do changed. game: the game's binding functions
-- { clear, macro, click } (the tests pass their own). -> true when it bound anything anew
local keys = ns.binds.Owner("Flow Look", { state = function() return btn and btn.key end, back = function(was) if btn then btn.key = was end end, feature = "Flow Look" })
-- (26.53.171) As the buttons' (Cast.lua): its key is yours again.
ns:Register("fallBack", "Flow Look", {
    words = "Flow Look had an error, so its key does what it did before Flow. /reload tries Flow's again.",
    back = { { "your own key", function() ns.binds.LetGo("Flow Look") end } },
})
local GAME = {
    clear = function() ns.binds.Clear(keys) end,
    macro = function(_, key) ns.binds.Macro(keys, true, key, L.MACRO) end,
    click = function(_, key, name, button) ns.binds.Click(keys, true, key, name, button) end,
    only = function(_, key, use)
        if use == "still" then ns.binds.Click(keys, true, key, "FlowLookButton", L.ONLY_BUTTON)
        else ns.binds.Macro(keys, true, key, use == "mark" and L.ONLY_MACRO or L.MACRO) end
    end,
}
-- (26.53.278: and the key that only marks, LookOnly.lua: game.only.)
function L.BindKeys(b, host, hasNames, macroOk, game)
    game = game or GAME
    local d = db()
    -- (Said each time, before anything below can leave: with nothing to look for, another key changes nothing here, and the
    -- old one stayed on the screen until a reload.)
    L.PaintKey(b, hasNames and not L.keyRests)
    local J, X = ns.buttons, ns.extraButtons
    -- (26.52.103) Its own key is laid over the game's while it looks for something, never written into the game's key
    -- bindings (from 26.51.11 the window did that, and what the key did before was gone for good). A key of another Flow
    -- button stays that button's.
    local own = d and not L.keyRests and d.key or nil
    if own and L.KeyOwner and L.KeyOwner(own) then own = nil end
    local plan, sig = L.KeyPlan(own, L.HostKeys(host, J and J.KeyOf), hasNames, macroOk, X and X.LentKey and X.LentKey(host))
    -- (An idle key is kept on the host button's own frame, once it's built; until then on this one.)
    local hostName = host and X and X.FrameName and X.FrameName(host) or nil
    if sig then sig = sig .. (host and ("@" .. tostring(hostName or host)) or "") end
    local only = game.only and hasNames and macroOk and not L.keyRests and L.onlyUse and L.OnlyFor(d) or nil
    if only and (only.taken or not only.key) then only = nil end
    if only then sig = (sig or "") .. "," .. only.key .. "=" .. L.onlyUse end
    if sig == b.key then return false end
    b.key = sig
    game.clear(b)
    if only then game.only(b, only.key, L.onlyUse) end
    for _, e in ipairs(plan) do
        if e.how == "macro" then game.macro(b, e.key)
        elseif e.how == "idle" and hostName then game.click(b, e.key, hostName, ns.emptyPress.ClickFor(e.key))
        else game.click(b, e.key, b:GetName(), "LeftButton") end
    end
    if game == GAME then ns.emptyPress.BindRest() end
    return true
end
-- Out of a fight only: L.Apply's guard.
local function setKeys(host, hasNames, macroOk)
    if InCombatLockdown() or not btn then return end
    L.BindKeys(btn, host, hasNames, macroOk and SetOverrideBindingMacro ~= nil)
end
-- (FirstUp.lua) Loaded into a fight: the macro is as the last pull left it (the game keeps it), so only its keys are
-- bound again. Nothing here is worked out before the game has your macros: Flow would make a second one.
function L.Keep()
    return btn and { looking = L.watch ~= nil or nil, rests = L.keyRests, macro = L.macroOk ~= false or nil, only = L.onlyUse, shown = btn:IsShown() or nil } or nil
end
ns:Register("firstUp", "Flow Look", { order = 55, keep = L.Keep, run = function(k)
    if k and k.looking then
        if not btn then build() end
        L.keyRests, L.onlyUse = k.rests, k.only
        setKeys(L.Host(), true, k.macro == true)
        if k.shown then btn:Show() end
    end
    return true
end, live = function() L.Ask() end })
-- Sets what the button does (out of a fight only: it's a secure button).
function L.Apply()
    if InCombatLockdown() or ns.firstUp.loading or ns.firstUp.Holds() then return end
    if not btn then build() end
    if not btn then return end
    local d = db()
    local names, exact, fromStep = L.Names()
    L.watched = table.concat(names, ",") .. (fromStep and ":step" or "")
    -- (The job "Flow Look's key") With a button 3 or 4 that has it and a key, that button stands in: this
    -- small one is put away (its key and the macro stay), and the host's own keys run the macro too.
    local host = L.Host()
    if #names == 0 then
        L.watch, L.keyRests = nil, nil
        L.NoOnly()
        L.macroWords, L.macroWhole, L.macroDropped, L.wordsOut = nil, nil, nil, nil
        if d then d.lookedFor, d.begun = nil, nil end
        -- (0.35.746) "/flow look should open it": shown with nothing to look for yet, it does nothing
        -- when pressed and says to right-click it; "/flow look off" puts it away.
        if not (d and d.shown) or host then
            if btn:IsShown() then btn:Hide() end
            -- (Flow Look's own key is free; a host's key stays Flow's, doing nothing: L.KeyPlan.)
            setKeys(host, false, false)
            L.ShowOnly(btn)
            return
        end
        if btn.sig ~= "none" then
            btn.sig = "none"
            for _, a in ipairs({ "type", "spell", "unit" }) do btn:SetAttribute(a, nil) end
            btn.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            btn.text:SetText("Right-click: look for a name")
        end
        setKeys(nil, false, false)   -- (nothing to look for: the key is free)
        L.ShowOnly(btn)
        if not btn:IsShown() then btn:Show() end
        return
    end
    local okT, tname = pcall(UnitName, "target")
    tname = okT and A.Safe(tname) or nil
    -- (0.35.757) A macro does the work. "I can build a macro and put it on my bar today that works. So why
    -- can't we just do that in mod?" The game refuses an add-on's own button every way of reaching a mob it
    -- doesn't have targeted: by the typed name, by its nameplate, and a spell cast at the nameplate (each
    -- press recorded, out of a fight: nothing happened, and the game said nothing). A macro of yours is run
    -- by the game itself. So Flow keeps one ("Flow Look", this character's), and the key runs it:
    --   * looking: it targets the name (or puts your old target back when there's none in reach);
    --   * your target is it, and nobody else's: the next press casts the tag spell on it.
    -- Its first line clicks this button (Flow counts the press and says how it went); the button itself
    -- does nothing else.
    -- (0.35.999) Flow picks among the matching mobs it sees (L.PickMob): your live free target is kept,
    -- else a live free one in sight by its nameplate, none when all in sight are dead, someone else's or
    -- out of range, and the game's search by name only when none is in sight. The tag spell (your quick
    -- tag, else the pull) goes with it in the same press.
    local taken = tname ~= nil and L.Match(tname, names, exact) ~= nil
    local unit = taken and "target" or L.FirstPlate(L.plates)
    local tag, tagHow = L.TagNow(unit)
    local setup = L.SetupOn()
    local spell = setup and L.SpellFor(d, tag) or tag
    local cands, other = L.Candidates(names, exact, spell)
    local raw = L.PickMob(cands, L.fightBegins and other, nil, L.lastPick and (L.lastPick.unit or L.lastPick.first or L.lastPick.try))
    local pick = L.PlateOff(raw, L.PlatesOn())
    -- (26.52.103) Where what it looks for was set (kept over a reload), and whether the key is yours in here.
    -- (26.53.304) Auto's come by themselves, as the step's own mob does: they set nothing.
    local place = L.Place()
    if d then
        local mine = fromStep and names or ns.lookEye.NotAuto(names)
        d.begun = L.BegunAt(d.lookedFor, d.begun, mine, fromStep or #mine == 0, place)
        d.lookedFor = (not fromStep) and table.concat(mine, ",") or L.watched
    end
    L.keyRests = L.Rests(d and d.begun, place, L.InSight(cands)) or nil
    L.lastPick = pick
    local far = L.MarkNow(raw, cands)   -- (26.53.59: one that's too far, to mark with the next press)
    L.watch = { names = names, exact = exact, unit = unit, target = taken, tag = tag, tagHow = tagHow, spell = spell, pick = raw, mark = L.MarkKey(far) }
    local onlyPick, onlyMark, star
    onlyPick, onlyMark, star, L.watch.only = L.OnlyNow(cands, raw, names, exact, L.fightBegins and other)
    -- (26.53.282) Another enemy targeted: while it isn't known that a target let go of stays so, this press casts and marks nothing.
    local wrong = other and (d or {}).clears ~= true or nil
    if wrong then onlyMark = nil end
    -- (26.51.11) "shadowstalker" typed, "Hatefury Shadowstalker" in sight: the game's /target found nothing in
    -- 21 presses with it in view. The macro gets the whole names Flow has seen (L.MacroEntries, LookSetup.lua).
    -- (26.52.99) Set up in the Flow Look window or not, the lines are the same ones (L.KeyBody): the set-up's were one
    -- text for every state, and tagged someone else's.
    local entries = L.MacroEntries(names, exact, fromStep, d and d.full)
    for _, e in ipairs(entries) do e.friend = L.IsPerson(e.name) or nil end
    local okN, near = pcall(ns.lookEye.NearFirst, entries)   -- (26.53.59: they seldom all fit)
    if okN then entries = near end
    local info = spell == tag and L.TagInfo(tag, L.KnowsTag, A.StanceSpells()) or { spell = spell }
    L.wordsOut = nil
    local body, dropped, _, marks, words, whole = L.KeyBody(pick, entries, info, { exact = L.HasTargetExact(), show = setup, far = far, star = star,
        words = not L.fightBegins and L.WordsNow or nil, wrong = wrong, fight = L.FightHow((d or {}).clears, L.HasStop(), pick.how == "keep" and L.JustTagged()) })
    if not body then return end
    local macroOk = L.EnsureMacro(body)
    L.macroMark = macroOk and marks and L.macroBody == body and far or nil
    if macroOk and L.macroBody then L.macroNames, L.macroSpell, L.macroDropped = L.EntriesKey(entries), spell, dropped
        L.macroWords, L.macroWhole = words, whole end
    L.ApplyOnly({ entries = entries, only = onlyPick, mark = onlyMark, star = star, words = not L.fightBegins and L.WordsNow or nil })
    tag = (not pick.friend and not L.peopleOnly) and spell or nil
    local mode = (pick.how == "keep" and tag) and "tag" or pick.how
    local sig = mode .. ":" .. tostring(tag) .. ":" .. L.Who(names) .. ":" .. (fromStep and "step:" or "") .. tostring(pick.unit) .. (pick.closer and (":closer:" .. tostring(pick.kind)) or "")
        .. ((pick.how == "none" and pick.skipped.range > 0) and ":far" or "")
    if sig ~= btn.sig then
        btn.sig = sig
        for _, a in ipairs({ "type", "spell", "unit" }) do btn:SetAttribute(a, nil) end
        btn.icon:SetTexture((tag and pick.how ~= "none" and select(2, A.SpellInfo(tag))) or L.ICON)
        local who = (pick.how == "keep" and tname) or (pick.unit and L.plates[pick.unit]) or nil
        local line = L.PickWords(pick, L.Who(names), who, tag)
        if pick.how == "look" and fromStep then line = "Your step: " .. names[1] end
        btn.line = line
        btn.text:SetText(line)
        L.ShowOnly(btn, true)
    else L.ShowOnly(btn) end
    -- The key runs the macro (while it can be made; else it clicks the button, as before).
    setKeys(host, true, macroOk)
    -- (26.52.106: the button with "Out in the world" does it and Flow Look has no key of its own: that one shows it.)
    -- (26.53.296: or none it looks for is near, until you get there: LookNear.lua. Its key does the same all the while.)
    local up = L.SmallUp(L.StoodIn(host), (L.Near()), d ~= nil and d.shown == true)
    if up ~= btn:IsShown() then btn:SetShown(up) end
end
-- What it would do at the next press, as its small button shows it. -> picture, words
function L.Face()
    return (btn and btn.icon and btn.icon.GetTexture and btn.icon:GetTexture()) or L.ICON, btn and btn.line or "Flow Look"
end
-- (The job "Flow Look's key") What the host button paints: this button's picture and, in words, what its
-- key does. -> texture, line
function L.HostView()
    local names, _, fromStep = L.Names()
    local pic = (btn and btn.icon and btn.icon.GetTexture and btn.icon:GetTexture()) or L.ICON
    if #names == 0 then
        return L.ICON, "Key: targets the mob your step names, or a name from /flow look. Nothing to look for now, so the key does nothing. A buff that's off or food you need takes it while it's due."
    end
    local why = L.whyAt and GetTime() - L.whyAt < 30 and L.whyText or nil   -- (the last press cast nothing)
    return pic, "Key: target " .. L.Few(names, 6) .. (fromStep and " (the mob your step names)." or ".") .. (why and (" Last press: " .. why .. ".") or "") .. L.NearTip()
end
-- (The job "Flow Look's key") Does it have something to look for now? (The host button wears its picture while it has; whether it is up: LookNear.lua.)
function L.HasName() local names = L.Names(); return #names > 0 end
-- Pure: what the job's tip adds about now. active: the button has the job and a key; macroError: why the
-- macro couldn't be made (L.macroError); macroOk: it was made. -> text, or nil (nothing to add)
function L.JobNote(active, macroError, macroOk)
    if macroError and not macroOk then
        return string.format("Flow couldn't make its \"%s\" macro (%s): until it can, the key targets nothing. Free one of this character's macros, then /reload.",
            L.MACRO, tostring(macroError))
    end
    if not active then return "Give the button a key first: until then this does nothing, and Flow Look's small button stays." end
    return nil
end
-- The host button's menu row that opens Flow Look's own menu (what it looks for, Exact name only, its key):
-- the small button, where that menu was, is put away while a button stands in for it.
function L.HostMenuItem()
    return { text = "Flow Look...", tip = "What Flow Look looks for (a name of yours comes before your step's mob), Exact name only, and Flow Look's own key.",
        func = function() L.Menu() end }
end

-- Its handle's, and its sample's.
function L.HandleOpts(onDone)
    return { name = "Flow Look", save = function() return db() end, onDone = onDone,
        pane = "look", editAlso = ns.ButtonsEditing,   -- (0.35.1037: Flow Edit Mode too)
        tip = function(tt)
            local dd = db() or {}
            for i, r in ipairs(L.TipRows(dd.names, L.KeyNow(), "target", true)) do tt:AddLine(r, i == 1 and 1 or 0.8, i == 1 and 0.82 or 0.8, i == 1 and 0 or 0.8, i > 1) end
        end }
end
build = function()
    if btn then return btn end
    -- (A secure button is placed and sized once, out of a fight: never in one.)
    if InCombatLockdown() then return nil end
    btn = CreateFrame("Button", "FlowLookButton", UIParent, "SecureActionButtonTemplate")
    btn:SetFrameStrata("MEDIUM")
    btn:RegisterForClicks("AnyUp", "AnyDown")
    -- (0.35.746) Right-click never targets: it opens Flow Look's menu (as Flow's other buttons do).
    btn:SetAttribute("*type2", "macro")
    -- (0.35.743) Placed on the screen under where the arrow is, never anchored to it: a secure button
    -- anchored to the arrow makes the arrow protected too, and in a fight the game blocked its Show()
    -- ("An action was blocked in combat because of taint from Flow - FlowNavArrow:Show()").
    -- (0.35.746) Where you Ctrl-dragged it, once you have.
    L.DrawFace(btn)
    L.Stand(btn)
    -- Ctrl + drag moves it, Ctrl + mouse wheel resizes it (MoveHandle.lua), as every Flow button.
    btn.handle = ns:MoveHandle(btn, L.HandleOpts())
    -- (0.35.743) Its key beside it, as Flow's other buttons show theirs: "I bound F12 to my look key,
    -- but it doesn't show it."
    btn.keyText = btn:CreateFontString(nil, "OVERLAY")
    btn.keyText:SetFont(STANDARD_TEXT_FONT, (ns.cast and ns.cast.KEY_FONT) or 11, "OUTLINE")
    btn.keyText:SetPoint("LEFT", btn, "RIGHT", 6, 0)
    L.PaintKey(btn)
    btn:SetScript("OnEnter", function(self) L.Tip(self) end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (Before the click: the target changes during it, and PLAYER_TARGET_CHANGED comes before PostClick.)
    btn:HookScript("PreClick", function(_, button, down)
        L.counted = L.OnePress(button, down, GetTime())
        if not L.counted then return end
        L.seen.presses = L.seen.presses + 1
        L.pressedAt = GetTime()
        L.PressBegins()   -- (the macro isn't written while it runs)
        if L.lastSeenAt and GetTime() - L.lastSeenAt < L.ALERT_AGAIN then L.seen.inView = (L.seen.inView or 0) + 1 end
        pcall(L.StartPress, btn, button == L.ONLY_BUTTON)
    end)
    btn:HookScript("PostClick", function(self, button, down)
        if button == "RightButton" then
            if not down then pcall(L.Menu) end
            return
        end
        if not L.counted then return end
        -- (0.35.748) "There's no indicator that it actually triggered ... I don't want it spamming ... after
        -- every 10 or so, still no target found." A moment after the press: found, or another try, said
        -- quietly on the button and, the first time and every 10th, in the middle of the screen.
        if C_Timer and C_Timer.After then
            local c = L.current
            C_Timer.After(0.2, function() pcall(L.AfterPress) end)
            C_Timer.After(0.6, function() if L.current == c then pcall(L.FinishPress) end end)
        end
    end)
    -- (Its sample in Flow Edit Mode stands only while it doesn't.)
    btn:HookScript("OnShow", function() L.Sample() end)
    btn:HookScript("OnHide", function() L.Sample() end)
    btn:Hide()
    return btn
end

-------------------------------------------------------------------------------
-- Right-click: the menu, and the Flow Look window to type a name in (0.35.746)
-------------------------------------------------------------------------------
-- "If the user runs /flow look, it should open it. And then they can right click and like set a target
-- and type in a substring ... maybe there's a check mark for exact matches, but I think we just default
-- to non-exact substring matching. And then it shows the keybind."
-- Pure but for the saved data: the menu's entries.
-- more: rows of the thing clicked, first (the Flow Tracker's eye).
function L.MenuItems(d, more)
    d = d or {}
    local names = d.names or {}
    local items = { { title = true, text = "Flow Look" } }
    for _, it in ipairs(more or {}) do items[#items + 1] = it end
    -- (0.35.753) "When I right click, it says look for Sparkle. It's not clear that clicking that is going to
    -- let me edit it." It says what it does, and what it looks for now.
    items[#items + 1] = { text = #names > 0 and ("Change what to look for (now: " .. L.Few(names, 3) .. ")...") or "Set what to look for...", func = function() L.OpenAsk() end }
    items[#items + 1] = ns.lookEye.AutoRow()
    items[#items + 1] = { text = "Exact name only", checked = ns.lookEye.Exact(d) == true, func = function()
        local dd = db()
        if dd then ns.lookEye.SetExact(dd, not ns.lookEye.Exact(dd) or nil) end
        L.SafeApply()
    end }
    local key = L.KeyText(L.KeyNow(d))
    items[#items + 1] = { text = "Key: " .. (key ~= "" and key or "none") .. " (set it...)", func = function() L.OpenAsk(true) end }
    items[#items + 1] = { text = "Set up its macro and key (Flow Look)...", func = function() L.OpenAsk() end }
    if #names > 0 then items[#items + 1] = { text = "Stop looking", func = function() ns.commands.look("stop") end } end
    items[#items + 1] = { text = "Put Flow Look away", func = function() ns.commands.look("off") end }

    for _, it in ipairs(ns.lookEye.ListRows(d)) do items[#items + 1] = it end   -- (26.53.304: who set each, and out with a click; a pop-out too)
    for _, it in ipairs(L.MarkRows()) do items[#items + 1] = it end   -- (its title makes it a pop-out)
    return items
end
function L.Menu(more)
    if ns.menu and ns.menu.Open then ns.menu:Open(ns.settings:WindowItems("look", "Flow Look", L.MenuItems(db(), more))) end
end

-- Pure: a pressed key with the modifiers held, as a binding ("CTRL-SHIFT-F12"); nil for a modifier
-- alone. Escape: "" (no key).
L.MOD_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true }
function L.KeyFrom(key, ctrl, shift, alt)
    if type(key) ~= "string" or L.MOD_KEYS[key] then return nil end
    if key == "ESCAPE" then return "" end
    return (alt and "ALT-" or "") .. (ctrl and "CTRL-" or "") .. (shift and "SHIFT-" or "") .. key
end

-- Pure (26.52.97): a mouse button as a binding: "BUTTON4"; nil for the left and right ones, which stay the game's.
function L.MouseKey(button)
    if button == "MiddleButton" then return "BUTTON3" end
    local n = type(button) == "string" and tonumber(button:match("^Button(%d+)$"))
    return n and n >= 3 and ("BUTTON" .. n) or nil
end
-- Pure: a binding in words: "CTRL-BUTTON4" -> "Ctrl + mouse button 4".
function L.KeyWords(key) return (ns.keyNames.Words(key)) end
-- Pure: the names you looked for before, newest last, at most L.HISTORY_MAX (one moved to the end when used again).
L.HISTORY_MAX = 10
function L.AddHistory(list, entry)
    local out = {}
    for _, e in ipairs(list or {}) do if e ~= entry then out[#out + 1] = e end end
    out[#out + 1] = entry
    while #out > L.HISTORY_MAX do table.remove(out, 1) end
    return out
end
-- Pure: the next of them holding `from` (any case; "" holds all), from position `at` (nil: start),
-- dir -1 older (Up), 1 newer (Down). -> text, its position; nil when there's none further.
function L.History(list, from, at, dir)
    list = list or {}
    local want = tostring(from or ""):lower()
    local i = at or (dir < 0 and #list + 1 or 0)
    while true do
        i = i + dir
        if i < 1 or i > #list then return nil end
        if list[i]:lower():find(want, 1, true) then return list[i], i end
    end
end

-- (26.51.11) The Flow Look window (L.OpenAsk) is in Nav/LookSetup.lua: the mob, the spell, the key, and its
-- macro and key set up in steps, each shown done or not.

-- Pure: what a press came to. tries: presses since the last find; found: the name, if your target
-- is one. -> the button's line, and the screen's line (the first try and every L.SAY_EVERY; nil otherwise)
L.SAY_EVERY = 10
function L.PressWords(tries, found, looking, mode)
    if found then
        local next = mode == "pull" and "press again to pull it" or "got it"
        return "Got " .. found .. ": " .. next, "Flow Look: " .. found .. " is your target."
    end
    local line = string.format("Looking for %s... (%d)", tostring(looking or "?"), tries)
    local say = (tries == 1 or tries % L.SAY_EVERY == 0)
        and string.format("Flow Look: no %s in reach yet (%d %s)", tostring(looking or "?"), tries, tries == 1 and "try" or "tries") or nil
    return line, say
end
L.tries = 0
L.WHY_SECS = 3   -- how long the button says why a press cast nothing
L.PAUSE = 5   -- seconds without a press: the count starts again
-- Pure: the try count after a press. found: it's your target now; last: the time of the press before.
function L.NextTries(tries, found, last, now)
    if found then return 0 end
    if not last or now - last > L.PAUSE then return 1 end
    return (tries or 0) + 1
end
function L.AfterPress()
    local names, exact = L.Names()
    if not (btn and #names > 0) then return end
    local okT, tname = pcall(UnitName, "target")
    tname = okT and A.Safe(tname) or nil
    local found = L.Match(tname, names, exact) and tname or nil
    -- (0.35.755) "It should reset that count after a few seconds of no action. It just keeps counting up."
    L.tries = L.NextTries(L.tries, found, L.lastTryAt, GetTime())
    L.lastTryAt = GetTime()
    local mode = (btn.sig and btn.sig:find("^pull:")) and "pull" or "target"
    local line, say = L.PressWords(L.tries, found, L.Who(names), mode)
    -- (0.35.999) A dead one or someone else's targeted isn't "got it"; all in sight are: the button says so
    -- instead of counting tries ("No live Silithid Invader in range"), and the arrow keeps to the step's spots.
    local live = found and not L.Tapped("target")
    if found and not live then line, say = L.PickWords({ how = "none" }, L.Who(names)), nil
    elseif not found and L.lastPick and L.lastPick.how == "none" then line = L.PickWords(L.lastPick, L.Who(names)) end
    if live then L.NoteMarked(L.current, found) end   -- (26.53.278: a second /tm would take it off)
    if live and L.IsPerson(found) then
        line = "Got " .. found .. (L.HasMark("target") and ": marked" or "")
    elseif live and L.current and L.current.only then
        line = L.OnlyGot(found, L.HasMark("target"), L.current.tm, L.MayMark())
    end
    if L.current and L.current.only and L.onlyUse == "still" then line, say = "No room for the macro that only marks", nil end
    if found and L.lastFound == found then say = nil end   -- (said once, not at every press)
    L.lastFound = found
    -- (0.35.755) The tag cast on its nameplate: it isn't your target, but it's tagged.
    local c = L.current
    if not found and c and c.cast and btn.sig and btn.sig:find("^tag:") then
        local who = btn.sig:match("@(.+)$")
        line = string.format("Tagged %s: %s", tostring(who and L.plates[who] or names[1]), c.cast)
        say = (L.lastTagged ~= who) and ("Flow Look: " .. c.cast .. " on " .. tostring(who and L.plates[who] or names[1])) or nil
        L.lastTagged, L.tries = who, 0
    end
    if c then
        -- (26.53.63) Found by the beginning of its name: one that counts, or another (LookWords.lua).
        pcall(L.CheckWord, c, names, exact)
        if c.wrong then found, say = c.wrong, string.format("Flow Look: %s isn't one you need, not tagged.", c.wrong) end
        -- (26.52.99) It cast nothing: why, in a few words, for a moment. (None in reach: the count above says so.)
        local why, words, f
        if not c.only then why, words, f = L.PressWhy(c) end
        local okF, far = f ~= nil, nil
        if f then okF, far = pcall(L.CheckFar, f) end
        if okF and far then say = nil end   -- (26.53.59: said larger, LookFar.lua)
        if why and why ~= "nobody" then
            line = string.format("%s: %s", tostring(found or L.Who(names)), words)
            L.whyText, L.whyAt = words, GetTime()
            C_Timer.After(L.WHY_SECS, function()
                if L.whyAt and GetTime() - L.whyAt >= L.WHY_SECS - 0.1 and btn.line and btn.text:GetText() == line then btn.text:SetText(btn.line) end
            end)
        end
    end
    btn.text:SetText(line)
    if say and UIErrorsFrame and UIErrorsFrame.AddMessage then pcall(UIErrorsFrame.AddMessage, UIErrorsFrame, say, 1, 0.82, 0) end
end

-- Your target changed: is it the name? Then the skull, and the button turns to the pull.
ns:On("PLAYER_TARGET_CHANGED", function()
    if L.current then L.current.moved = true end
    local names, exact, fromStep = L.Names()
    if #names == 0 then return end
    local okT, tname = pcall(UnitName, "target")
    tname = okT and A.Safe(tname) or nil
    if L.Match(tname, names, exact) then
        alert(tname, "your target", nil, nil, nil, fromStep, "target")   -- (0.35.753: targeting it yourself says so too, once in 30 s)
        if L.Learn then pcall(L.Learn, L.Match(tname, names, exact), tname) end   -- (26.51.11: the whole name, for the macro)
        pcall(L.NotePerson, "target", tname)
        if L.pressedAt and GetTime() - L.pressedAt < 1 then L.seen.targeted = L.seen.targeted + 1 end
        -- (0.35.743) No skull from Flow: on Forever a raid mark set from add-on code is blocked ("has been
        -- blocked from an action only available to the Blizzard UI": the player's own /run SetRaidTarget
        -- macro got it), and a blocked call brings up the game's warning even inside a pcall. The game's
        -- own /tm 8 in a macro of yours is the way; Flow only counts whether it's marked.
        local okI, idx = pcall(GetRaidTargetIndex, "target")
        if okI and A.Safe(idx) == L.SKULL then L.seen.marked = L.seen.marked + 1 end
    end
    L.Ask()
end)
ns:On("PLAYER_REGEN_ENABLED", function() L.SafeApply() end)

-------------------------------------------------------------------------------
-- /flow look
-------------------------------------------------------------------------------
-- Pure: what a /flow look line asks for. -> "off" | "key", key | "list" | "watch", names
function L.Command(arg)
    local a = tostring(arg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local low = a:lower()
    if low == "" then return "list" end
    if low == "off" then return "off" end
    if low == "stop" then return "stop" end
    local key = a:match("^[Kk][Ee][Yy]%s+(%S+)$")
    if key then return "key", key:upper() end
    return "watch", L.Parse(a)
end
ns.commands.look = function(arg)
    local d = db()
    if not d then return end
    local what, v = L.Command(arg)
    -- (26.52.93) What the Flow Tracker's eye set (LookEye.lua) ends with any of these; "stop" puts your own names back.
    local eye = ns.lookEye
    local wasEye = eye and what ~= "key" and what ~= "list" and eye.Drop("/flow look " .. what) or false
    -- (26.53.304) Both stop Auto too, or it would be looking again a moment later.
    local wasAuto = d.auto and (what == "off" or what == "stop") or false
    if wasAuto then d.auto = nil; eye.Note("Auto off: /flow look " .. what) end
    if what == "off" then
        d.names, d.shown = {}, nil
        ns:Print("Flow Look: put away" .. (wasAuto and ", and Auto is off" or "") .. ". /flow look brings it back.")
    elseif what == "stop" and wasEye and #(d.names or {}) > 0 then
        ns:Print("Flow Look: " .. (wasAuto and "Auto is off. " or "") .. "Looking for your own names again: " .. table.concat(d.names, ", ") .. ".")
        L.Rescan()
    elseif what == "stop" then
        d.names = {}
        ns:Print("Flow Look: " .. (wasAuto and "Auto is off, and it's " or "") .. "looking for nothing now. Right-click it to look for a name.")
    elseif what == "key" then
        L.SetKey(v)
        local note = L.KeyNote()
        ns:Print("Flow Look: " .. (note or (L.KeyWords(v) .. " is its key while it looks for something.")))
    elseif what == "watch" then
        if eye then eye.Typed(v) end
        d.names, d.shown = v, true
        if eye then eye.AutoSoon(0) end   -- (Auto's come beside them again)
        ns:Print("Flow Look: looking for " .. table.concat(v, ", ") .. ". A sound when one shows; its button targets it" .. (L.KeyNow() and (", or press " .. L.KeyNow()) or "") .. ".")
        L.Rescan()
    else
        -- (0.35.746) "/flow look" on its own opens it: the button, and the Flow Look window.
        -- (26.51.11) "/flow look opens a set-up window": always, whatever it looks for (Nav/LookSetup.lua).
        d.shown = true
        pcall(L.OpenAsk)
    end
    if InCombatLockdown() then ns:Print("Flow Look: its button changes after this fight.") end
    build()
    L.SafeApply()
end

function L.Lines()
    local d = db() or { names = {} }
    local s = L.seen
    local out = { string.format("Flow Look: %s; watching for %s%s; key %s", d.shown and "shown" or "put away", #(d.names or {}) > 0 and table.concat(d.names, ", ") or "nothing", d.exact and " (exact)" or "", tostring(L.KeyNow() or "none")) }
    out[#out + 1] = string.format("  seen this session: %d by nameplate (of %d nameplates looked at, %d with a name the game let Flow read), %d on the minimap; the game's rare marks readable: %s; in sight now: %s",
        s.plates, s.platesAll or 0, s.platesNamed or 0, s.vignettes, tostring(C_VignetteInfo ~= nil and C_VignetteInfo.GetVignettes ~= nil), tostring(L.FirstPlate(L.plates) or "none"))
    -- (0.35.746) Presses while it was in view tell "the game won't target by name" from "it wasn't there".
    out[#out + 1] = string.format("  button presses %d, %d of them while it was in view (seen in the last %d s); targeted by name after a press %d; had a skull (yours: Flow can't set one) %d",
        s.presses, s.inView or 0, L.ALERT_AGAIN, s.targeted, s.marked)
    local spec = L.StepNow()
    out[#out + 1] = string.format("  the mob your step names (a button's job, while Auto is off): %s; this step names %s%s", L.StepWatched() and "watched" or "not watched",
        (spec and spec.name or "none") .. (spec and spec.picked and " (from the quest you selected)" or ""), (spec and #(d.names or {}) > 0) and " (your own names come first)" or "")
    local where = L.NearLine()
    if where then out[#out + 1] = "  how near: " .. where end
    if L.applyError then out[#out + 1] = "  setting its button failed: " .. L.applyError end
    out[#out + 1] = string.format("  its macro (\"%s\", the key runs it): %s%s", L.MACRO, L.macroOk and "made" or "not made", L.macroError and (" (" .. L.macroError .. ")") or "")
    if L.macroBody then out[#out + 1] = "  its lines: " .. (L.macroBody:gsub("\n", " | ")) end
    if L.SetupLines then
        local okS, more = pcall(L.SetupLines)
        if okS and type(more) == "table" then for _, l in ipairs(more) do out[#out + 1] = l end end
    end
    if ns.lookEye then
        local okE, more = pcall(ns.lookEye.Lines)
        if okE and type(more) == "table" then for _, l in ipairs(more) do out[#out + 1] = l end end
    end
    if L.macroRefused then out[#out + 1] = string.format("  the game kept the macro's old lines %d time(s): written again", L.macroRefused) end
    if L.macroDropped and #L.macroDropped > 0 then out[#out + 1] = "  too long for one macro, left out: " .. table.concat(L.macroDropped, ", ") end
    for _, l in ipairs(L.WordLines()) do out[#out + 1] = l end
    for _, l in ipairs(L.FarLines()) do out[#out + 1] = l end
    for _, l in ipairs(L.OnlyLines()) do out[#out + 1] = l end
    for _, l in ipairs(L.LastLines()) do out[#out + 1] = l end
    for i = #L.presses, 1, -1 do out[#out + 1] = "  press " .. L.PressLine(L.presses[i]) end
    for _, l in ipairs(L.MissLines()) do out[#out + 1] = l end
    return out
end

ns:Register("help", "look", { order = 58, title = "Flow Look (watch for a name)", lines = {
    "/flow look: opens the Flow Look window: the mob (a part of its name is enough, or Pick: your step's, your target, ones seen), the spell, the key, and two steps: make its macro, put the key on it.",
    "Right-click its button: look for a name (Exact name only; Up brings back names you looked for), its key, the set-up, stop.",
    "When it shows (its nameplate, or the game's rare mark): a sound, a line in chat, and the arrow points at it.",
    "The eye beside a step's mobs on the Flow Tracker sets it with a click; a click again stops; several can be on at once, Ctrl + click is only that one.",
    "The eye on its title bar is Auto: it looks for the mobs of the steps you're shown, beside your own names, and keeps that up to date. An eye you turn off stays off until its step is done.",
    "One that's too far away: it says so on the screen, and out of a fight the key puts a mark over its head (right-click Flow Look's button: which mark, or none).",
    "Spam its key: it targets the name and casts your tag spell on it, and never on anyone else; in a fight it leaves the enemy you have alone. When a press cast nothing, the words under its button say why. Ctrl + drag moves it. /flow look off puts it away.",
    "Ctrl + its key only targets and marks, and casts nothing: for when you're in stealth. (Shift, when the key has Ctrl in it. The window says when something else has that key.)",
} })


-- (0.35.854) A new step, or its mob killed: Flow Look changes what it watches, out of a fight (a fight's
-- end picks it up: PLAYER_REGEN_ENABLED). Looked at once a second, only while it's on.
function L.StepTick()
    if L.onlyUse or L.tail then L.ShowOnly(btn) end   -- (Ctrl let go while another window had the keyboard; hidden a moment after the game said so)
    if not L.StepWatched() or InCombatLockdown() then return end
    local names, _, fromStep = L.Names()
    local now = table.concat(names, ",") .. (fromStep and ":step" or "")
    if now == L.watched then return end
    wipe(L.plates); wipe(L.others)   -- (the old name's nameplates in sight: not this one's)
    L.SafeApply()
    if fromStep then pcall(vignettes); pcall(L.ScanPlates) end
end
ns:On("QUEST_LOG_UPDATE", function() L.StepDirty() end)
ns:On("SUPER_TRACKING_CHANGED", function() L.StepDirty() end)   -- (you picked another quest in the game or the tracker)

-- Pure: an older version's tick for the step's mob becomes Auto, once.
function L.StepToAuto(d)
    if not d or d.step == nil then return end
    if d.step == true then d.auto = true end
    d.step = nil
end
ns:OnLoad(function()
    -- (0.35.854) Pull request 48's own tick, "Target button for a named kill" (0.35.850), before the two
    -- became one: carried over to this character.
    local old, d = ns.db and ns.db.targetButton, db()
    if type(old) == "table" then
        if old.enabled == true and d then d.step = true end
        ns.db.targetButton = nil
    end
    -- (26.53.304) "The mob your step names" is part of Auto now: whoever had it ticked has Auto on.
    L.StepToAuto(d)
    build()
    if C_Timer and C_Timer.After then C_Timer.After(2, function() L.SafeApply() end) end
    ns.perf.NewTicker(1, function() pcall(L.StepTick) end)
    ns.perf.NewTicker(L.WATCH_SECS, function() pcall(L.Watch) end)
end)

if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "route", topic = "combat",
        label = "Flow Look follows my steps (Auto)",
        note = "(its key targets and tags their mobs)",
        tip = "Flow Look looks for the mobs to kill or loot of the steps the Flow Tracker shows where you are, and for whoever your next step "
            .. "sends you to. They come and go with your steps. Names you typed or picked, and eyes you clicked on, stay, and come first. "
            .. "An eye you turn off stays off until its step is done. A sound only for a named mob. None in a dungeon or a battleground. "
            .. "The eye on the Flow Tracker's title bar is the same switch. This character's. "
            .. "(Off, a button 3 or 4 with the job \"Flow Look's key\" still targets the one mob your step names.)",
        get = function() return (db() or {}).auto == true end,
        set = function(on) ns.lookEye.SetAuto(on) end,
    })
end

-- (0.35.761) A mob in sight became someone else's (or dead): one press stops tagging until it's gone.
ns:On("UNIT_FLAGS", function(unit)
    if unit and L.plates[unit] then
        pcall(L.NoteDead, unit)
        L.Ask()
    end
end)

-- The Flow menu, Windows (0.35.987: Modules/MenuWindows.lua).
ns:Register("menuWindow", "look", { label = "Look", title = "Flow Look", order = 70,
    tip = ns.menu.WINDOW_TIPS.Look, open = function() ns.commands.look("") end })

-- (0.35.1000) Targeting by nameplate from the macro (/target nameplateN) is not checked on Forever yet, so it
-- is opt-in: off, a live free one in sight is looked for by name as before (L.PlateOff). Keeping your target
-- and doing nothing when all in sight are taken don't depend on it.
function L.PlatesOn() local d = db(); return d ~= nil and d.plates == true end
-- Pure: the pick as the setting allows. plates: the setting.
function L.PlateOff(pick, plates)
    -- (26.52.99: that nameplate is still asked for where the name comes to nothing: L.KeyBody's first and try.)
    if pick and pick.how == "plate" and not plates then
        return { how = "look", skipped = pick.skipped, careful = pick.careful, leave = pick.leave, kind = pick.kind,
            -- (A closer one than your target: its nameplate first too, as the name could find yours again.)
            closer = pick.closer, friend = pick.friend, marked = pick.marked, first = (pick.careful or pick.closer) and pick.unit or nil,
            try = not (pick.careful or pick.closer) and pick.unit or nil }
    end
    return pick
end
if ns.settings and ns.settings.AddCheck then
    ns.settings:AddCheck({
        group = "route", topic = "combat",
        label = "Flow Look targets the mob it picked by its nameplate",
        note = "(not tested)",
        tip = "Not tested in the game yet. On: Flow Look's key targets the live mob nobody else has that Flow picked "
            .. "among those in sight, by its nameplate. Off: it looks for it by name, and by its nameplate only "
            .. "where the name would find a dead one, someone else's, nobody, or one further than another. Either way nothing is cast on a dead one.",
        get = function() return L.PlatesOn() end,
        set = function(on) local d = db(); if d then d.plates = on and true or nil end; if not InCombatLockdown() then L.SafeApply() end end,
    })
end
