-- Self-tests for forms your class has no spell list for (Modules/Rotation/FormsNoList.lua, 0.35.881): the
-- pull record had Wrath on button 1's key and caster and cat spells on every press in Aquatic Form. Same
-- harness as Modules/Tests.lua (ns:Register("test", ...)); anything they touch is put back. No game
-- function is stood in for (CLAUDE.md: it would taint the Flow key): only Flow's own (ns.api.Form,
-- E.Knows, E.Definition, FS.Store).

local _, ns = ...

-- A druid-like class: lists for no form and Cat Form, and what Aquatic Form casts (nothing).
local function druidLike()
    local caster = { key = "Wrath", ctrl = { "Moonfire" }, shift = { "Entangling Roots" }, alt = { "Nature's Grasp" },
                     more = { "Starfire", "Hibernate" } }
    local cat = { key = "Claw", ctrl = { "Rake" }, shift = { "Ferocious Bite" }, alt = { "Faerie Fire (Feral)" }, more = { "Rip" } }
    local forms = { none = caster, ["Cat Form"] = cat }
    return {
        heals = { "Regrowth" },
        formCasts = { ["Aquatic Form"] = {}, ["Swift Swim Form"] = { "Barkskin" } },
        formKeys = function() return forms end,
        fightKeys = function()
            local k = forms[ns.api.Form() or "none"] or forms.none
            return { ctrl = k.ctrl, shift = k.shift, alt = k.alt, more = k.more }
        end,
        pullLock = function()
            if ns.api.Form() == "Cat Form" then return "Claw" end
            return "Wrath"
        end,
    }
end

ns:Register("test", "forms: a form with no spell list: what drops it (FS.DropsOf bare), every class's", function(t)
    local FS, FN = ns.formsNoList and ns.formSpells, ns.formsNoList
    t:ok(FS and FN, "loaded")
    if not (FS and FN) then return end
    local def = druidLike()
    -- Which forms have no list.
    t:ok(FN.IsShapeshift("Aquatic Form") and FN.IsShapeshift("Ghost Wolf"), "Aquatic Form and Ghost Wolf are shapeshifts")
    t:ok(not FN.IsShapeshift("Devotion Aura") and not FN.IsShapeshift("Battle Stance") and not FN.IsShapeshift(nil), "an aura, a stance, no form: not")
    local bare, casts = FN.Of(def, "Aquatic Form")
    t:ok(bare == true and type(casts) == "table" and next(casts) == nil, "Aquatic Form: no list, casts nothing")
    t:ok(not FN.Of(def, "Cat Form"), "Cat Form: the class's list")
    t:ok(not FN.Of(def, nil), "no form: the class's list")
    t:ok(FN.Of(def, "Travel Form"), "a form the class doesn't name at all: no list")
    t:ok(FN.Of({}, "Ghost Wolf"), "a class with no forms described (a shaman): Ghost Wolf has no list")
    local _, swim = FN.Of(def, "Swift Swim Form")
    t:ok(swim and swim.Barkskin, "the class's formCasts are read")
    -- The druid's own file says so.
    local druid = ns:Get("rotation", "DRUID")
    t:ok(druid and FN.Of(druid, "Aquatic Form") and FN.Of(druid, "Travel Form"), "the druid: Aquatic and Travel Form have no list")
    t:ok(druid and not FN.Of(druid, "Cat Form") and not FN.Of(druid, "Bear Form") and not FN.Of(druid, "Moonkin Form"), "the druid: Cat, Bear and Moonkin Form have one")
    -- What drops it.
    local function drops(spell, kind, form, rec, ability, role)
        local b, c = FN.Of(def, form)
        return FS.DropsOf({ spell = spell, kind = kind }, form, false, rec, ability, role, b, c)
    end
    t:ok(drops("Wrath", "attack", "Aquatic Form"), "Wrath in Aquatic Form: drops it (an attack isn't its own there)")
    t:ok(drops("Starfire", "damage", "Aquatic Form"), "Starfire too")
    t:ok(drops("Shred", "attack", "Aquatic Form"), "a cat attack too")
    t:ok(drops("Regrowth", "heal", "Aquatic Form"), "a heal too")
    t:ok(not drops("Claw", "attack", "Cat Form"), "Claw in Cat Form: unchanged, its own")
    t:ok(not drops("Wrath", "attack", "Cat Form"), "an attack in a form with a list: as before (refused, not dropped)")
    t:ok(not drops("Barkskin", "other", "Swift Swim Form"), "one the class says the form casts: kept")
    t:ok(not drops("Wrath", "attack", "Aquatic Form", { keep = { ["Aquatic Form"] = true } }), "one seen to keep the form: kept")
    t:ok(not drops("Swim Faster", "attack", "Aquatic Form", nil, "Aquatic Form"), "the form's own ability: kept")
    t:ok(not drops("Bear Form", "other", "Aquatic Form", nil, nil, "form"), "changing form: never counts")
    t:ok(not FS.DropsOf({ item = 929 }, "Aquatic Form", false, nil, nil, nil, true, {}), "a potion: never counts")
    t:ok(drops("Claw", "attack", "Cat Form", { no = { ["Cat Form"] = true } }), "one the game refused in a form with a list: drops it too")
end)

ns:Register("test", "forms: the game's \"You are in shapeshift form\" is kept, and the tooltip says it", function(t)
    local FS, FN = ns.formSpells, ns.formsNoList
    local store = {}
    t:ok(FS.NoteNo(store, "Wrath", "Aquatic Form"), "refused: noted")
    t:ok(not FS.NoteNo(store, "Wrath", "Aquatic Form"), "only once")
    t:ok(FS.Words(store.Wrath):find("won't cast it in Aquatic Form", 1, true) ~= nil, "the tooltip: the game won't cast it there")
    FS.Note(store, "Wrath", "Aquatic Form", true)
    t:ok(not (store.Wrath.no and store.Wrath.no["Aquatic Form"]), "seen cast there after all: no longer refused")
    t:ok(not FS.NoteNo(nil, "Wrath", "Aquatic Form") and not FS.NoteNo(store, nil, "Aquatic Form"), "nothing to note: no")
    t:ok(type(FN.Words()) == "table", "the game's words")
    -- Paired with the failed cast, as NoFight.lua pairs "You are in combat".
    local NF = ns.noFight
    local st = {}
    t:eq(NF.Pair(st, "spell", "Wrath", 10), nil, "a failed cast alone: nothing yet")
    t:eq(NF.Pair(st, "error", true, 10.2), "Wrath", "with the words: that spell")
    t:ok(not FN.Refused("Wrath", "Battle Stance"), "a stance isn't a shapeshift: nothing learned")
    t:ok(not FN.Refused(nil, "Aquatic Form"), "no spell: nothing learned")
end)

ns:Register("test", "forms: in Aquatic Form no press holds a spell that drops it, the key's lock neither; your heal button still heals", function(t)
    local BP, E, FS, FN, A = ns.buttonPlan, ns.rotation, ns.formSpells, ns.formsNoList, ns.api
    local def = druidLike()
    local known = { Wrath = true, Moonfire = true, ["Entangling Roots"] = true, ["Nature's Grasp"] = true, Starfire = true,
        Hibernate = true, Regrowth = true, Claw = true, Rake = true }
    local oldKnows, oldDef, oldForm, oldStore, oldGone = E.Knows, E.Definition, A.Form, FS.Store, FN.lockGone
    -- (Your heal button's quick heal is the player's own choice, Cast.lua C:HealSpell: the druid's here.)
    local C = ns.cast
    local oldHeal, oldEmerg = C.HealSpell, C.EmergencyItem
    local form = "Aquatic Form"
    local res = {}
    local ok, err = pcall(function()
        C.HealSpell = function() return "Regrowth" end
        C.EmergencyItem = function() return nil end
        E.Knows = function(_, spell) return known[spell] == true end
        E.Definition = function() return def end
        A.Form = function() return form end
        FS.Store = function() return {} end
        BP.ForgetDrops()
        local slots = { "ctrl", "shift", "alt", "more" }
        res.class = BP.ClassPresses(def, slots, true)
        res.cands = BP.Candidates(true)
        local buttons = {
            { b = 1, kinds = BP.KindsOf({ "fight" }), fights = true, keyHeld = true, keyRepeat = true },
            { b = 2, kinds = BP.KindsOf({ "fight" }), fights = true },
            { b = 3, kinds = BP.KindsOf({ "heal" }) },
        }
        res.plan = BP.Allocate(res.cands, buttons, {}, nil)
        res.lock, res.gone = FN.LockOf("Wrath")
        res.pull = FN.PullLock("Wrath")
        local byId = {}
        for _, c in ipairs(res.cands) do byId[BP.Id(c.step)] = c end
        res.record = FN.Record(byId)
        -- Cat Form: as before.
        form = "Cat Form"
        BP.ForgetDrops()
        res.catLock = FN.LockOf("Claw")
        res.catCands = BP.Candidates(true)
    end)
    E.Knows, E.Definition, A.Form, FS.Store, FN.lockGone = oldKnows, oldDef, oldForm, oldStore, oldGone
    C.HealSpell, C.EmergencyItem = oldHeal, oldEmerg
    BP.ForgetDrops()
    if BP.Invalidate then BP.Invalidate() end
    t:ok(ok, "ran: " .. tostring(err))
    if not ok then return end
    t:eq(res.class, nil, "button 1's class presses: none (every spell of the caster's list would drop it)")
    local byId = {}
    for _, c in ipairs(res.cands or {}) do byId[BP.Id(c.step)] = byId[BP.Id(c.step)] or c end
    local wrath = byId["spell:Wrath"]
    t:ok(wrath and wrath.drops, "Wrath (the lock's candidate) counts as dropping Aquatic Form")
    local bad = {}
    for b, row in pairs(res.plan or {}) do
        for slot, s in pairs(row) do
            local c = byId[BP.Id(s)]
            -- (Only a button's own job that isn't fighting may: button 3's heal.)
            if c and c.drops and not (b == 3 and c.kind == "heal") then bad[#bad + 1] = string.format("b%d %s %s", b, slot, tostring(s.spell)) end
        end
    end
    t:eq(table.concat(bad, ", "), "", "no press on any button holds a spell that drops Aquatic Form")
    t:eq(res.plan[3] and res.plan[3].key and res.plan[3].key.spell, "Regrowth", "button 3's key: your heal, as you chose (its own job)")
    t:eq(res.lock, nil, "the key's lock: nothing")
    t:eq(res.gone, "Wrath", "and what was left out: Wrath")
    t:eq(res.pull, nil, "at the pull: nothing either")
    t:ok(res.record and res.record.form == "Aquatic Form" and res.record.spells[1] == "Wrath", "the pull record: the form, the lock first")
    local text = FN.Text(res.record) or ""
    t:ok(text:find("no list: Aquatic Form, kept off Wrath", 1, true) ~= nil, "its words: " .. text)
    t:eq(res.catLock, "Claw", "Cat Form: the lock stays Claw")
    local catDrops = false
    for _, c in ipairs(res.catCands or {}) do if c.step.spell == "Claw" and c.drops then catDrops = true end end
    t:ok(not catDrops, "Cat Form: Claw isn't counted as dropping it")
end)

ns:Register("test", "forms: the pull record's line and the snapshot's say which form had no list", function(t)
    local FN, PR = ns.formsNoList, ns.pullRecord
    t:eq(FN.Text(nil), nil, "not in a form with no list: no words")
    local r = { form = "Travel Form", spells = { "Wrath", "Moonfire" }, more = 3 }
    t:eq(FN.Text(r), "no list: Travel Form, kept off Wrath, Moonfire (and 3 more)", "the words")
    t:eq(FN.Text({ form = "Ghost Wolf", spells = {} }), "no list: Ghost Wolf, kept off nothing", "nothing kept off")
    local d = FN.Dropped({ a = { step = { spell = "Starfire" }, drops = true }, b = { step = { spell = "Claw" } },
        c = { step = { spell = "Moonfire" }, drops = true }, i = { step = { item = 929 }, drops = true } }, "Wrath")
    t:eq(table.concat(d, ","), "Wrath,Moonfire,Starfire", "the lock first, then the rest by name; not what keeps it")
    local rec = { id = 4, at = "12:00:00", sit = { form = "Aquatic Form", target = { kind = "none" }, group = "solo" },
        buttons = { [1] = { shown = true, presses = {} } }, noList = r }
    local line = PR.Line(rec)
    t:ok(line:find("|| no list: Travel Form, kept off Wrath", 1, true) ~= nil, "the [pull] line ends with it")
    local printed = table.concat(PR.PrintLines(rec), "\n")
    t:ok(printed:find("no list: Travel Form", 1, true) ~= nil, "/flow buttons pull says it")
    rec.noList = nil
    t:ok(not PR.Line(rec):find("no list", 1, true), "without one: not")
    local lines = FN.Lines()
    t:ok(type(lines[1]) == "string" and type(lines[3]) == "string", "the snapshot's lines")
end)
