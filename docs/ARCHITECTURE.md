# Flow (WoW addon) architecture

Flow for WoW, not Flow Engine. The design rule is **open for extension, closed for modification**:
new classes, specs, fight types, metrics, advisors and gear considerations are added by
*registering* them from new files. The core and feature modules don't change.

What Flow does, feature by feature (every view, command and setting, with where to click and the
version it came in), is [FEATURES.md](FEATURES.md): a new feature gets its line there in the same
change. This file is how it is built.

## Words

Three words, each with one meaning, in the code's comments and in everything a player reads:

| Word | Means | Example |
|---|---|---|
| **step** | One thing your route has you do, usually at one place (it was "stop" until 0.35.251; code names such as `StopKind` still say so). Flow's own word, and the one to use for anything Flow plans, lists, counts or draws. | `Sergra Darkthorn: turn in "Plainstrider Menace"`, "Learn the flight path: Devrak", "Train 5 spells" |
| **objective** | The game's word: one line of a quest. Only ever said of a quest. An unfinished objective becomes a step; so do turn-ins, pickups, trainers and vendors, which are not objectives. | "0/7 Plainstrider Beak" |
| **waypoint** | A spot you set yourself. The arrow goes there first, and it isn't part of the planned route. | Ctrl + click on the map, `/flow way 52 30` |

So: "Steps", "Next step and its area", "30 steps"; never "objectives"
for those. In code a step is a *goal* (`navGoal` providers return goals; the planner puts them in
order): "goal" stays out of player-facing text.

## Registries

`Core.lua` provides three calls:

```lua
ns:Register(kind, key, value)   -- add an extension (keys are unique per kind)
ns:Get(kind, key)               -- look one up
for key, value in ns:Each(kind) do ... end   -- all of a kind, in load order
```

| Kind | Key | Value | Used by |
|---|---|---|---|
| `class` | class token, e.g. `PALADIN` | `{ specs, leveling, weights, weaponSpeed, proficiency }` | Spec advice, gear scoring. `specs` and `weights` by role (`dps`, `heal`, `tank`, and `caster` for a second kind of damage: "Roles", below); a spec's `untested = true` makes `/flow spec` say so |
| `classSpells` | class token | list of `{ level, spell, improves, note, needs, quest, questName, replacedBy }` | Advisor: "go train X"; `needs` = a spell it waits for (not counted as "to train" until you know it); `quest` = the class quest that teaches it; `replacedBy` = the spells that take its place (26.53.50, Dire Bear Form for Bear Form), only where the game removes the old one or the new one does all it did. "Can you press it?" is `ns.rotation:Knows(spell)`; "do you have it already?" (training, class quests, what waits) is `ns.replaced.Have()[spell]` (`Modules/Rotation/Replaced.lua`, which also moves button choices to the new spell and has `RP.FormIs(meant, form)`) |
| `rotation` | class token | `{ heals, priority, priorities = { [fightType] = list }, pullLock = fn(s, engine) -> spell, fightKeys = fn(engine) -> { ctrl = { spells }, alt = { spells } }, nextSwing = { spells }, shapeshifts = bool, tankForms = { [form] = true }, formKeys = fn() -> { [form] = keys }, formCasts = { [form] = { spells } } }` | Rotation engine. `nextSwing`: spells that wait for your next swing (Maul): the target button blinks red while one does (`E.UpdateQueued`, Display.lua). `shapeshifts`: Flow learns which spells take you out of a form and says so in their tooltips (`Modules/Rotation/FormSpells.lua`). `tankForms` (26.53.30): the only forms this class holds enemies in (none: any); while you tank with a healer of your group near, `ctx.healer` is set and the engine suggests no heal of yours that ends your form or has a cast time (`Modules/Rotation/TankHeal.lua`, `ns.tankHeal`; a rule of `kind = "heal"` is held back by itself). `pullLock`: the spell the key holds for a fight. `fightKeys`: what Ctrl + key and Alt + key cast in a fight (the first you know, never the key's own; without it Ctrl takes the next attack in `priority`). They feed the target button's queue (`Modules/Rotation/Queue.lua`: `Q.Slots` decides the four slots, `Cast.lua` sets them on the secure button's "ctrl" / "heal" / "emerg" buttons with the `*` attribute prefix, `Display.lua` draws them) |
| `fightType` | e.g. `boss`, `aoe`, `elite`, `normal` | `{ order, label, match = fn(info) }` | Rotation (per-type lists), profiler |
| `metric` | e.g. `dps`, `hps`, `tps`, `dtps` | `{ label, role, higherBetter, value = fn(fight) }` | Profiler: what a "good fight" means per role |
| `fightProbe` | any | `{ start, tick, finish, events = { EVENT = fn(fight, ...) } }` | Profiler: what gets recorded per fight. `choices` (`Modules/Fight/Choices.lua`) sets each cast beside the target button's advice at that moment (`advice` / `key` / `own`), with the situation as tags (`C.Tags`) and the choice kept on its fight (`fight.own`), so `/flow choices` (and the diagnostics) show what you do differently, when, and what it did to kill speed (`C.Outcome`). Rotation rules are changed from that report, reason first |
| `advisor` | any | `{ check = fn(rest) -> { {importance, text, improves}, ... } }` (26.53.180: `arrow = role`, the one upgrade arrow before its words; 26.53.55: `rest()` between the pieces of a long check, never inside a `pcall`, a sort or a `gsub`; nil when it must be done in one go. 26.52.76: `menu = fn` for a right-click on its row, `tips = { lines }` for its tooltip; 26.53.71: `act = fn, actLabel = "put Rank 7 there"`: a click does it at once, instead of `onClick`, which opens something; 26.52.82: `rows = fn(list, hidden)` turns the advice into the rows shown, `sub = { advice }` on a row opens under it) | Advice button, `/flow advice` |
| `gearAnalyzer` | any | `fn(item) -> bonus{dps,heal,tank}, notes` | Gear scores, quest reward badges |
| `profGuide` | profession name | `{ kind = "craft"|"gather", aims (26.53.172: a gathering profession's aims, the default first; none: it has no aim), tool, steps = { {recipe, item, learn, yellow, green, grey, mats, station} }, nodes }` | Skill planner (`Modules/Crafting/SkillPlan.lua`) |
| `itemSource` | item ID | `{ name, gather, objects, node, skill, yield }` or `{ smelt = {from, n, skill} }` or `{ drops = {npc names} }` or `{ vendor = true, price, limited }` (`limited`, 26.53.129: the vendor has only a few, so it may be sold out) | Skill planner: where materials come from |
| (fights) | `ns.AfterCombat(key, fn)`, `ns.afterCombat.Held(key, fn)`, `ns.MovableNow(frame)` | the one "after this fight" queue (26.51.47, `Modules/AfterCombat.lua`): every Flow window opens, moves and works in a fight; only what the game locks then (a secure button's attributes, show, hide or move; a key binding; a macro; a game setting) waits here, keyed, last ask wins, run as the fight ends. `Held` stops the caller in a fight (its function asks again after); `MovableNow` is false only for a protected frame in a fight. Never refuse a window in a fight: queue the secure part and say `ns.afterCombat.NOTE`. `ns.afterCombat.Put(key, fn, ready)` (26.53.40) for what waits for more than the fight: `ready()` gives why not yet, asked as the fight ends and every `AC.AGAIN` s after it. Gear goes through `ns.gearWait`, below | diagnostics "after this fight" |
| (perf) | `ns.perf.Wrap(name, fn)` | timed function | `/flow perf`, diagnostics snapshot |
| (perf) | `ns.perf.Every(secs, name, fn, { calm = true, outside = true })` | a repeating background job, timed; `calm` waits out fights (`ns.InFight()`); `outside` (26.53.32) waits inside a dungeon or a raid, `"last"` after one more run in there, for a job with something to put away | `/flow perf` |
| (perf) | `ns.perf.Marker(name)` | `mark()` then `mark("part")`: a timed function's parts, time and memory | `/flow perf` "most in:" |
| (perf) | `ns.perf.SetOnUpdate(frame, fn, every)` (26.53.32: `every`, seconds or a function giving them, in place of counting inside `fn`; returns a function that has it run at the next frame), `ns.perf.NewTicker(secs, fn)` | use these, not `frame:SetScript("OnUpdate", fn)` or `C_Timer.NewTicker`: timed by file and line while `/flow perf deep` is on (a developer install: always); game events (`ns:On`) are timed the same way | `/flow perf`, problems list (a run of 50 ms or more) |
| (perf) | `ns.perf.After(secs, fn)` | `C_Timer.After`, timed as "after <file:line>": for what Flow puts off until after login (26.52.104) | `/flow perf`, "--- reload" |
| (perf) | `ns.perf.Once(name, why)` | a row whose one long run is a single call into the game, once a session (the price history's file): said in `/flow perf` with the reason, not noted as a problem (0.35.949) | `/flow perf` "once took" |
| (perf) | `ns.perf.Idle(name, changed)` | a job that ran three times in a row without changing anything goes on the problems list | `/flow problems` |
| (perf) | `ns.perf.Unfelt()` | why a run now is none you'd feel: `"a self-test"`, `"loading"`, `"leaving"`; nil: you'd feel it (26.53.127). A row and each part of it keeps `max` for what you'd feel and `hid`, `hidWhy` for the rest (`P.Ran`); `P.Longest(st)` is the longer. (26.53.131) `P.WorstPart(st)`: the part that took most of the longest run you'd feel, its pieces together (`st.most`). Only `max` makes a hitch. (26.53.143) `P.CleanWords(st.hitch, ...)`: whether memory began to fall within `P.CLEAN_SECS` of it, the sign that Lua's clean-up ran in the middle of it | `/flow problems` (with how many), `/flow perf` "longer, but not while you played" |
| `weaponMaster` | NPC name | `{ skills = { [itemSubclassID] = true } }` | Weapon master steps when an upgrade needs a weapon skill (`Modules/Gear/WeaponSkills.lua`) |
| `routeObjective` | e.g. `auto`, `distance` | `{ label, tip, color, weigh = fn(goal, ctx) -> multiplier, keep = fn(goal, ctx) -> bool, led }` | What the route optimises (`Modules/Nav/XpValue.lua`); `/flow nav sort <key>`. `led = true` (26.53.228): only a route mode with that `objective` uses it, never a saved order |
| `selfCheck` | "area.rule" | `{ title = "what must hold", check = fn() -> { "what is wrong", ... } }` | A rule that must hold for the character as it stands (cheap, no side effects). `/flow report` (`Modules/Report.lua`) runs them all and lists them in a report the player can copy out; nothing is sent |
| `test` | "area: what it checks" | `fn(t)` with `t:ok`, `t:eq`, `t:near` | `/flow test`, diagnostics snapshot |
| `charData` | a path in `ns.db`: `"trainer"` or `"quests.notOffered"` | `{ adopt = fn(old, ctx) -> value, later = bool }`; register with `ns:PerCharacter(path, def)` | Per-character saved data (`Core.lua`): kept in `FlowCharDB`, at its usual place in `ns.db` while you play. `adopt` sorts data saved before the split (shared by all characters); `later` runs it at login as `adopt(old, ctx, current)`, `false` = try next login. (26.53.155) A section and a field inside it may both be declared, in either order: the field is stored apart, and one found only inside its stored section stays. The test "core: everything Flow declares per character survives two reloads" looks at every path. One declaration is still enough: a field of a declared section needs none |
| `mount` | race token, e.g. `Human` | `{ trainer, vendor, what }` NPC names | Mount milestone (`Modules/Nav/Mounts.lua`) |
| `sharedRecipes` | `community` | `{ [profession] = { [recipe] = { item, r = { [itemID] = n } } } }` | Recipes and their materials Flow players saw whole and shared (`Learned/Recipes.lua`, written by `tools/share-recipes.ps1`; docs/SHARE-PLACES.md): fills your recipes whose materials weren't read (`R.Shared`, `R.FillFromBook`) |
| `sharedPlaces` | `community` | `{ npcs = { [name] = { id, map, x, y, roles = "vendor,repair", f = "H" | "A" | "AH" } }, mailboxes = { {map, x, y} } }` | NPC spots Flow players shared (`Learned/Places.lua`, written by `tools/share-places.ps1`; docs/SHARE-PLACES.md): route points and "Nearest ..." where you haven't been yourself. A bank and an auction house seen on one spot (yours or shared) is a "sometimes bank" (`Modules/Nav/ServiceSwap.lua`, `ns.places.CanUse`, 0.35.1012): planned only when a bank opened there lately; "Not here: use another" on a step marks an NPC away for the session |
| `mountRule` | `default` | `{ level, ridingCost, extraMount, saveFrom, classMount = { CLASS = spell } }` | Mount milestone: when to save and learn. `ridingCost` has the first mount in it, `extraMount` is one after it (both players' guides' until a riding trainer's window is read: `MT.ReadTrainer` keeps its price in `ns.db.mount.riding`, per character, the reputation discount already in it). `classMount`: the class quest brings riding too. The savings line's zone is `F.BestZone` (`Modules/Items/FarmLog.lua`): the last 7 days, half an hour there or more, single lucky drops left out |
| `action` | any | `{ order, job, get = fn(ctx) -> { type = "spell" or "item" or "interact" or "sit" or "wait" or "clear" or "target" or "click" or "equip", spell, item, targetSlot, unit, button, icon, label, urgent, before } }` | Flow Actions: what a key does out of combat (`Modules/Rotation/Actions.lua`, `BuffItems.lua`). (26.52.54) `job`: the button job it goes by (nil: `world`); `Modules/Rotation/StepPress.lua`, `ns.stepPress`: `SP.Owner(job, step)` says which button, `SP.Attrs`, `SP.Command` and `SP.Bind` what its secure button and key are set to, for buttons 1 to 4 alike. `urgent` shows ahead of the rotation's own suggestion. An item that starts a quest you have taken or done is never offered (`Modules/Quests/StarterItems.lua`, `SI.Offer`, 0.35.864); a step that uses its item for a quest of your log sets `questUse` |
| `buttonJob` | `fight`, `heal`, `cures`, `buffs`, `rest`, `world` | `{ order, name, tip, kinds = { [plan kind] = true } }` | (0.35.977: `single = true`, a job that can only be on one button; `note(b)`, more for its tip; 26.52.57: `short`, its name on Flow Buttons; `options = fn(b) -> rows`, menu rows opening under its tick there: a tick or `radio`, `value` + `items = fn` a pick from a list, `func` alone a button; `mine = true` on a row that's this button's alone, the job's own `mine` the words over those. One job may be on several buttons, its spells dealt across them, unless the tick "A job is on one button only" is on: `J.OneButton()`, `J.Tidy` at a save.) A job Flow's buttons do (`Modules/Rotation/Buttons.lua`, `ns.buttons`, 0.35.843): `kinds` are the `ButtonPlan.lua` candidates it takes. The map `{ v = 3, count, btn = { [b] = { jobs = { [job] = true }, only = true } }, hover, layout, byCount }` is per character (`ns.db.buttons`) or shared (`ns.db.buttonsAll` while `ns.db.buttonsShare`); a map saved before 0.35.843, or before 26.52.56 (`v = 2`: two heal jobs), is brought over by `J.Upgrade` (old names: `J.ALIAS`, `J.Job`). One Heal job (26.52.56): `hover[b]` says that button's heals go on whoever the mouse is over (`J.HoverOf`, `J.WithHover`), else a friendly target, else you; `J.KindsOf(b)` is what a button takes of the plan, and with a Heal button of each sort the potion goes with the first and bringing back with the second. Flow's own beside yours: `J.Suggested`, `J.AsFlow`; one button put back: `J.WithReset`. Any job on any button, one job on several; `J.Has(b, job)`, `J.ButtonsOf(job)`, `J.Where(job)` (first), `J.Only(b)`. Fight stays on button 1 (the Flow key). Pure editors `J.WithJobOn`, `J.WithOnly`, `J.WithSwap`, `J.WithCountKept` (each count keeps its set-up), `J.WithDefault` (Flow's own: `J.DEFAULTS[role][count]`); the buttons read the settings `J.Mirror` writes from it (`buffButton.enabled`, `.care`, `actions.fishOnSelf`, `rotation.groupBuffs`). Everything is set in Flow Buttons (`Modules/ButtonsView.lua`, 26.52.57), a tab a button; a button's right-click is short (`J.MenuItems(b)`, `J.OpenMenu(b)`: its jobs, `J.ResetItem(b)`, the way to its tab, edit mode); set-up mode (`ns.buttonPreview.SetSetup`) shows every button with its jobs. `/flow jobs`. Buttons 3 and 4 (`FlowButton3/4`, `Modules/Rotation/ExtraButton.lua`): their keys and free places in `ns.db.extraButtons[b]`; the target button's `E:GroupBuff` / `E:FriendTarget` answer nothing while button 1 hasn't Buffs. |
| `infoBarItem` | `gold`, `bags`, `durability`, `xp`, `clock`, ... | `{ name, short, icon, side, edge, beside, class, order, alias, events, timed, ask, askEvery, read, value, aside, detail, tip, hover, extra, click, clickTip, arm, menu, iconOf, parts, title, unitEvents, lines }` | (26.53.208: `edge`, how strongly it's drawn to the right end while it stands on the right (clock 3, zone 2, coordinates 1, the rest none), read by the pure `IB.Layout`, which also drops the strongest last; `beside`, the item whose side it takes while none is chosen for it; `arm(button)`, called as the mouse comes onto it, to lay a secure button over it; `clickTip` may be a function; a tip's line loses a title said twice, `IB.NotTwice`, `detail` keeps it. 26.53.75: `parts(v, ctx)`, a list of `{ key, icon, text, aside, dot, label }` (`dot`, 26.53.203: a colour of `ns.theme`, a small dot on the icon's corner): a tile for each, `ctx.part` the one pointed at, `click(button, part)`; `title(v, ctx)` heads the tip; `unitEvents`: yours only; `tip(v, ctx)`, 26.53.199: the whole tip in the item's own words, in place of title, detail and extra; `lines()`: its own diagnostics lines. pull request 67, 0.35.979; `aside(v, ctx)`, 26.53.60: a second value after the first, smaller and muted; `hover(ctx)`: called as its tip opens, and again when Ctrl changes, to put in `ctx` what only the tip needs; `IB.Again(id)` reads an item again when no event tells; `menu`, 26.51.5: the item's own right-click rows, a list of functions each returning one row, built one by one so a failing one is left out; `iconOf(v, ctx)`, 26.51.11: the picture from the value, as Flow Look's eye, shut when it looks for nothing) One item of Flow Top Bar (`Modules/InfoBar.lua`, `IB.Items()` sorts by `order`; each function runs in a `pcall`, so one failing item is skipped). Reads what Flow already knows (`R.Worst`, `R.Free(true)`, `PJ.XP()`, `ns.api.Latency`). |
| `pressDeck` | a button's name (`target button`, `self button`, `buttons 3 and 4`) | `fn() -> { { slot = "shift" / "ctrl" / "alt" / "more", frame, label }, ... }` | (0.35.864) A Flow button's small icons, for the ring round the press you'd cast now (`Modules/Rotation/HeldRing.lua`, `ns.heldRing`): one path for every button. `HR.Mod()` reads what's held, `HR.State(slot, mod, advised)` decides ("held" green, "advised" gold), `HR.Paint` draws it (textures only, so it works in a fight), `HR.Refresh` repaints every deck at `MODIFIER_STATE_CHANGED`; each button also paints its own when its spells change. `HR.BigMod(mod)`: the modifier the big icons follow, nil unless "Show the modifier's spell on the big button" (`ns.db.buttonsModSwap`, off by default) is ticked |
| `fightKind` | a spell's name | `"opener"` / `"builder"` / `"finisher"` / `"debuff"` / `"filler"` / `"cooldown"` / `"control"` / `"interrupt"` / `"gapcloser"` / `"escape"` / `"defensive"` / `"stealth"` | What a fight spell is for, which decides its press (`Modules/Rotation/FightKinds.lua`, `ns.fightKinds`: `FK.Of`, `FK.Layout`, `FK.Keep`). Add a spell with one line (0.35.988) |
| `spellRole` | a spell's name | `{ role = "stealth" / "hide" / "opener" / "interrupt" / "defensive" / "cooldown" / "form", needs = { forms or stances } (nil: any) }` | What a spell is for, every class (`Modules/Rotation/SpellRoles.lua`, `ns.spellRoles`: `SR.Of`, `SR.FormOK`, `SR.All`). Button 2's standby (`stealth`) and the spells-coming-back faces (`SR.FACES`) read it. Add a spell with one line |
| `emergencyHeal` | the spell's name | `{ order, forms = { "Bear Form", ... } }` | (26.52.117) A spell of yours that saves you, for the Heal job (`Modules/Rotation/EmergencyHeals.lua`, `ns.emergencyHeals`). With `forms` it's the Heal button's key while you're in one of them, without a press of its own. `EH.Place(o)` (pure) lays them and what you carry (`EH.Carried`) over the steady homes, `EH.RowIn(b, row, form)` is that button's row in another form, `EH.Lacks(spell)` says a reagent is missing, `EH.PressOf(item)` the press an item is on. What the game lets each form use is kept in `FlowDB.itemForms`. When what you carry comes before other advice, and what a death says you still had: `Modules/Rotation/PotionNow.lua` (26.53.104, `ns.potionNow`). |
| (plan) | | | `Modules/Rotation/ButtonPlan.lua`, `ns.buttonPlan` (0.35.843: no themes; the `buttonTheme` registry is gone). Each tick `BP.Candidates(fight)` gathers every step worth a key, `{ step, kind, score, rare, due }` (with `BP.WorldStep()`, your route's next step of any type, when Out in the world is another button's than 1: StepPress.lua); `BP.Allocate(cands, buttons, seen)` deals them to every button (`BP.Buttons`: its kinds from its jobs, `only`, `fights`, button 1's key held for Flow's pick): rare ones of its jobs on Alt and Ctrl + Shift, then each job's own press by press across the buttons in `BP.SPLIT` order (key, Shift, Ctrl, Ctrl + Shift, Alt; what a Fight button fights with goes by `FO.SPLIT` and `FO.RARE` instead, Alt before Ctrl: 26.53.313), then fillers of other jobs on buttons without Only (never a fight kind on a button without Fight), then an empty key takes its first press; nothing twice. `BP.WithUnits` puts each button's heals on its own unit (`J.HealUnit`). `BP.Plan(fight, keyStep)`, `BP.Row(b)`, `BP.RowDue(b)`, `BP.TargetQueue` (button 1's presses, Cast.lua). `BP.Cures`: one cure for each kind. (0.35.878) Steady presses: button 1's presses are pinned to the class's own for your form (`BP.ClassPresses`: `def.fightKeys` through `C.FormPlan`, the same as the form handler, which now swaps all four unless button 1 heals: `BP.ClassSlots`, `C.FormSlots`; "Button 1's Shift, Ctrl, Alt are your class's own", `ns.db.buttonsClassPresses`), and `BP.Allocate(cands, buttons, seen, homes)` puts each spell back on the press it first had in this form (`BP.homes`, per form via `BP.FormKey`, forgotten when `BP.Sig` of the jobs and pins changes; a press belongs to the first spell homed there; route steps get none). Passes: pin/class/yours, home, rare, deal, fill, up. (0.35.879) The player's own pins: `Modules/Rotation/ButtonPins.lua`, `ns.buttonPins`, per character; any press but button 1's key (`P.Pinnable`). (0.35.910) Kept per condition: `ns.db.buttonPins[b][slot] = { [cond] = { spell | item } }`, `cond` = `"<form>|<situation>"` (`P.Key`: the form's name from the game's shapeshift bar or `none`, the situation `fight` or `calm`, either `*`: `P.ALWAYS = "*|*"`, where every older pin is moved by `P.Migrate` on first read); `P.Resolve(conds, form, sit, usable)` takes the most specific that can be cast (`P.Order`: form and situation, form, situation, always). `P.Set(b, slot, pin, cond)` (out of a fight; the same spell leaves any other press for that condition), `P.ClearPress`, `P.Clear`, `BP.PinsNow(cands, fight)` turns them into steps for your form now (`P.Usable`: known, not another form's, items you carry; else the next condition, else Flow's choice), `P.Overlay` puts button 1's into the form handler's states for a change of form in a fight (spells only, with the unit per press: `<slot>u-<state>`; `C.SetFormKeys` sets the handler up for any class with a form pin), `P.CondMenu(b, slot, now)` the conditions (`P.CondList(P.Forms(b, slot))`; each opens `P.MenuItems(b, slot, now, cond)`, the spells by section, `P.SECTIONS`; a right-click on one clears it: the menu's `right` field, `Menu.RightClick`). Flow Buttons' Casts column (`V.FillCells`: what holds for your form now, `+n` when other conditions have pins; `V.CellTip` lists them; `V.CellClick`: click chooses, right-click clears the one in use) shows them; `/flow buttons pins` and the snapshot's `--- button pins`. (0.35.866) Each candidate says where it came from (`from`: lock, list, interrupt, quick, hot, heal, potion, utility, rez, cure, rest, camp, buff, buffitem, friend, groupbuff, other, route), `BP.Allocate` returns a second table saying which pass placed each press (pin, rare, deal, fill, up), and `BP.Explain(fight, keyStep)` gives the cached plan with both. **Which modifier keys are bound** (0.35.942, `Cast.lua`): a modifier press of button 1 is bound when it holds something now or any state the form handler can switch to in a fight has a spell for it (`C.BoundSlots(slotText, C.formPlan)`: every form's table and the stealth state; a press empty in all of them stays unbound, so your own binding on that key works); `C:ApplyKey` runs again whenever that set differs from the one the bindings were made for (`C.KeysStale`, asked by `C:SetQueue` twice a second and at the pull, and by `C.SetFormKeys`). Before that a pull in a form with nothing on a press (Travel Form) left the key unbound for the fight, and the change to Cat Form filled a press no key pressed. `C.CheckKeys(when)` compares what the game has each wanted key bound to (`GetBindingAction(key, true)`) with Flow's click (`C.KeyFaults`) at each pull and in `/flow key test`, and notes a problem of kind `key` naming the key and the forms; the `[pull]` line ends with `b1 keys: S bound, C bound, A bound, CS -` (`C.KeyWords`). Buttons 2 to 4 bind their key and all four presses whenever they're on (`X.ApplyKeys`), and the second key's presses (`CareKeys.lua`) have no form handler, so neither had it. **The pull record** (`Modules/Rotation/PullRecord.lua`, `ns.pullRecord`): at each `PLAYER_REGEN_DISABLED`, after every button has locked in, it reads every Flow button's key and four presses back from the secure buttons' attributes (never setting one) and names the rule behind each (`PR.Rule`: lock, stealth, pick, helper, pin, deal, rare, fill, up, form, held, pole, empty, ?), with score, source, form, stealth, target and group. The last 20 per character (`ns.db.pulls`), a `[pull]` log line each, the snapshot's "--- pull" (with the situation now), the last pull on a death's `[death]` lines, `/flow buttons pull`. (0.35.880) `Modules/Rotation/NoFight.lua`, `ns.noFight`: spells the game won't cast in a fight stay off the fight's presses (`NF.No`: Prowl and Stealth built in, and any spell that failed in a fight as the game said "You are in combat", `NF.Pair`, kept for the account in `FlowDB.noFight`); asked by `BP.Candidates(true)` and `BP.ClassPresses(def, slots, fight)`; the snapshot's "--- no fight". (0.35.881) `Modules/Rotation/FormsNoList.lua`, `ns.formsNoList`: a shapeshift (a "... Form", Ghost Wolf) the class's `formKeys` don't describe has no list (`FN.For(form)` -> bare, casts): `FS.DropsOf(..., bare, casts)` counts every spell as dropping it, attacks too, unless Flow saw it keep the form, it's the form's own ability, or the class's `formCasts = { [form] = { spells } }` names it; so the plan keeps it off every press but a button's own non-fight job and your pins, and `FN.PullLock` empties button 1's key at the pull. A spell the game refused in a form ("You are in shapeshift form", `FS.NoteNo`, `rec.no[form]`) drops it too. The pull record's `noList` ("no list: Aquatic Form, kept off Wrath, ...") and the snapshot's "--- forms without a list". |
| `editPane` | any | `{ name, short, icon, order, page = fn(parent) -> frame, fill = fn, high = fn, at = fn(at), home = fn, follow = true }` | (26.53.219; panes of Flow Edit Mode's window since 0.35.1020) A tab of **Flow HUD** (`Modules/EditPanes.lua`, `ns.editPanes`): Buttons, Cooldowns, Buffs, Cast bar, Unit frames, Nameplates. A tab that is a sample over a menu's own rows is one call, `ns.rowPages.Page(key, def)` (`Modules/RowPages.lua`). `page` is made once, when first looked at, `P.W` by `P.PAGE_H` (or its `high()`: only Buttons); `fill` draws what's true now; `at(v)` turns it to what was clicked (`opts.paneAt` of a handle); `follow`: drawn again when the bars, plates, samples or style change. The same window without Flow Edit Mode (`P.Show(key, at)`, `P.Toggle`) and with it (`P.Open`, what right-click menus use; its OnHide ends it). `home`: back to its first place, for the one button `P.HomeButton(page)` (26.53.294; an `editFrame`'s `home` on the plain page). `P.Again(key)` after a change elsewhere, `P.MoveRow(key)` the menu row that goes there. Its lines of choices are `ns.ui.ChoiceLines`; a right-click menu's rows become them by `P.PaneRows` (`Modules/RowPages.lua`: the pages Cooldowns and Buffs, each with a sample drawn by the row's own code: `CD.NewFace`, `B.Stand`). An element with a handle but no tab (`editFrame`) shows a plain page with its size. `P.Outside(f)` names what sticks out of the window: a self-test asks it for every tab, and in play it goes on the problems list. |
| `editFrame` | any | `{ name, frame (global name or function), wanted, noSize, moving, own, sample, home }` | (0.35.1018) A frame that moves with its own Ctrl + drag gets a handle in Flow Edit Mode (`Modules/EditFrames.lua`, `ns.editFrames`). `home`: back to its first place (26.53.293). A card that comes up by itself uses `ns.notePlaces.Add` and `Put` (`Modules/NotePlaces.lua`), which registers it here (`tick` its switch, `menu = true` its menu on the card's own right-click: the two about a party's route, one tick for both, `P.Asks` in `Modules/Nav/Party.lua`); every frame on the screen has a line in `Modules/Tests/ScreenPieces.lua`: the drag calls the frame's own `OnDragStop`, so its place is saved where it always was; Ctrl + wheel sizes it, kept in `ns.db.editScale[key]` and put back after login (or, with `wheel = fn(delta)`, 26.53.33, the frame's own sizing). Flow Tracker, the arrow, Flow Meters. (0.35.1037) `wanted`: a handle only while it returns true (Flow Top Bar: free, unlocked); `noSize`: no wheel, no size row; `moving`: sets `frame.moving` before its OnDragStop (the bar saves only a drag it began); `own`: the frame keeps its own handle (`frame.handle`, Flow Look, `editAlso`). (26.53.290) `sample = fn()`: called as Flow Edit Mode begins and as it ends (`EF.Samples`; `ns.ButtonsEditing()` says which), for what's seldom on the screen: it puts a made-up one there to move, and takes it away. (26.53.294) The arrow's is a made-up step on its own frame (`Modules/Nav/ArrowSample.lua`, `frame.sample`): the arrow's look asks `AS.Look(frame, choice)` wherever it has none to show, and no step is made for it. Flow Look's is a plain picture, never its secure button (`Modules/Nav/LookSample.lua`): where it's put the button follows out of a fight, and `frame` names the one that stands. `EF.Lines` is the diagnostics' "flow edit mode" (`EF.Clash`). |
| `editEntry` | any | `{ label, tip, place (one of E.PLACES), frame (global name or function), get, set, sample }` | (0.35.941) Something listed in Flow Edit Mode that isn't a tick of Flow Settings (`E.Build`). `sample = true`: a stand-in Flow shows only so the player can see and move something of the game's; it is hidden however edit mode ends (`E.HideSamples`). The roll window's (`Modules/Gear/RollWindow.lua`, `ns.rollWindow`): `FlowRollWindowSample` stands where the game's roll windows come up (`W.SampleAt`: your spot, the game's place last seen, its frame now, a guess); dropping it saves `ns.db.rollWindow.spot` (shared; the middle of the first roll window's bottom edge, `W.Save`). With no spot nothing of the game's is touched or hooked (`W.Plan` "none"); with one, at `START_LOOT_ROLL` `W.Apply` sets the anchor of `GroupLootContainer` (else `GroupLootFrame1`, `W.Anchor`), a `hooksecurefunc` on that frame's `SetPoint` puts it back when the game places it again (`W.MAX_AGAIN` a roll), a protected frame in a fight waits for `PLAYER_REGEN_ENABLED`, and `W.Check` compares where it is with where Flow asked (a problem note beyond `W.TOL`). `W.PutBack` forgets the spot and sets the game's own anchors again. No global assigned, no field written on the game's frames. Diagnostics "roll window" (`W.Lines`: parent, protected, anchors, layout / Edit Mode fields). `/flow roll window [back|why]`. Not checked in game yet |
| `commandWords` | a `/flow` command's name | `{ { "word", "what it does", next = { ... } }, ..., list = fn() -> words, free = "<a number>", after = { ... }, again = true }`; `{}` when nothing follows | (26.53.163) What can follow the command, for Tab in the chat line (`Modules/TabComplete.lua`, its top says each field). Those of the commands there were are in `Modules/CommandWords.lua`; a new command registers its own beside itself. A self-test fails for a command without |
| `help` | a topic | `{ order, title, lines = { ... } }` | A topic of `/flow help` (`Modules/Help.lua`): any module adds its own commands' lines |
| `status` | any | `{ order, get = fn() -> { icon, text, color, tip } or nil }` | Status icons in a row above the Flow key, between fights (`Modules/Rotation/Display.lua`): things to sort out, instead of chat lines. Turned off from the key's right-click menu |
| `navGoal` | any | `{ collect = fn() -> { {key, points, text, kind, weight, optional, detour, helps, serves, cost, blockedBy, anywhere, milestone, along, area, npcs, deps, needs, provides}, ... } }` | Route: `cost` (copper) or `blockedBy` (text) keeps a step off the route but listed with its reason. `deps` (keys) must come first. An `optional` step stays only while it adds less than 250 yd, or its own `detour` (yards, 26.51.28); `helps` = another step's key: weighed with that step, both stay or both go (Planner.lua `prune`). **A step that buys something says so in `buys`** (26.52.30, `{ item, name, need, price, from = "ah" / "vendor", bank, same, words }`, see "What a step buys"). `needs` / `provides` (tokens like `"spell:Bear Form"`, see `need`) are turned into `deps`, `after` or `blockedBy` before each plan (`Modules/Nav/Needs.lua`) |
| `routeKind` | any | `{ order, label, short, tip, autoTip, default, match = fn(goal, yourLevel) -> bool }` | A kind of step you can tick in the route menu's "Route" section (`Modules/Nav/Goals.lua` registers `quests`, `newQuests`, `lowQuests`, `training`, `professions`, `town`). A step takes the first kind that matches (lowest `order`); one no kind claims is always on the route. `N:Includes(key)`, `N:SetKind(key, on)`, `N.KindOf(goal)` in `Modules/Nav/Nav.lua`; a new `navGoal` source registers its own kind to get a tick. Optional `group = <routeKindGroup key>`: the kind's tick sits under that group's. Optional `get`, `set(on)` (26.52.40): the tick is a setting of its own, the same on every route and wherever else it's shown (`hearth`) |
| `profSpots` | profession name | `fn(rank, optional) -> { points, where, details, anywhere, blockedBy, zone, buy, buyN, lure, train, passing } or nil` | (26.52.3) Where a gathering profession's step goes, in place of the spots Flow ships with (`SkillPlan.lua` asks it). `Modules/Crafting/FishSpots.lua` registers Fishing with `FishPlan.lua`'s choice. (26.53.96) `buy`, `buyN` and `lure`: a lure to buy first, how many and what it saves (`SP:LureGoal(prof, place)`); `train`: the key of the training step that comes first; `zone`: the zone it goes to (`goal.fishZone`). (26.53.172) `optional`: the step is for its aim alone, not a trip; `passing`: then it's where you are, and the step is `inPassing` (`OW.Settle`). |
| `routeKindGroup` | any | `{ label, short, tip, default }` | (0.35.807) One tick over several kinds of step, with theirs indented under it in the route menu and in Flow Settings (`Menu.GroupItems`, `Menu.SettingsSections`). Off: none of its kinds is on the route, whatever their own ticks say (kept for later); ticking one of them ticks the group. `N:GroupOn(key)`, `N:SetGroup(key, on)`, saved in `ns.db.nav.kindGroups`; Select all / Clear all set them too. `Modules/Nav/FlightStep.lua` registers `flights` ("Flight paths": `flightpaths`, the ones to learn, and `flights`, flights on the route) |
| `talentBuild` | class token (`DRUID`) | `{ name, role, trees = { names, left to right }, order = { { "Talent name", points, why = "..." }, ... } }` | Flow Talents (`Modules/Talents.lua`, `/flow talents`): the levelling build laid over the trees the game shows (`T.Read`), one point a level from 10. Talents go by their name in the game; `T.Check(build, nodes)` says what doesn't fit (a self-test runs it against the druid trees). Write a class's build from `/flow talents dump` (in the diagnostics: each talent's place, ranks, text and what it leads to) |
| `gameButton` | any | `{ order, frames = { "PlayerSpellsFrame.TalentsFrame", ... }, label = "Flow Talents", icon = T.ICON, tip, click = fn, isOpen = fn, arm = fn(tab), needsWindow, x, beside, above, when }` | A Flow tab standing on the top edge of one of the game's own windows that opens the Flow view that goes with it. Every Flow tab on a game window (these, the gear set icons on your bags, the accept ticks on the quest window) is placed by `GB.PlaceTab(tab, window, opt)`: its bottom on the window frame's own top edge, touching it like a folder tab (0.35.849: not on art standing out of the frame, whose texture rectangles are mostly clear; `GB.ArtAbove` only reports that art, `GB.Measure` the gap, in `/flow buttons`), so nothing overlaps and no stacking order is needed; with no room above the window on the screen it drops just inside (`GB.TabY`), a strata up when `above` (the world map) (`Modules/GameButtons.lua`: talents, spellbook, professions, character; `Modules/Crafting/Batch.lua`: Flow Batch on the profession window). `frames`: the first that exists; dots walk into a window's parts, so a button can sit on one tab only. `icon` (26.51.16): its view's own title-bar icon, kept in one constant both use (`P.ICON`, `T.ICON`); every tab must have one (a tab without gets Flow's logo and the "game tabs: every Flow tab has its view's icon" self-test fails). `beside` (26.51.16): another tab's key on the same window to stand left of (Flow Batch beside Flow Professions), so a tab that grows never runs into it; `x` when that tab isn't there. `needsWindow` (0.35.925): the view lists what that window shows and stays shut without it (Flow Batch; Only this quest, with no quest's text open); the tab self-test doesn't expect it to open then. The button is a child of that frame (the game shows and hides it); Flow never touches the window itself. `/flow buttons` lists them and the windows they found; "Flow buttons on WoW's windows" in Flow Settings turns them off |
| `mapLayer` | any | `{ order, label, tip, get = fn() -> bool, set = fn(on), under = "<mapLayer key>", refresh = fn(), state = fn() -> string or nil }` | (0.35.810) Something Flow draws on the world map, as a tick in the right-click menu of the one Flow button in the map's top left corner (`Modules/Nav/MapButton.lua`, `ns.mapButton`), and in the Flow menu's Map (26.53.312). `state`: what it's busy with, said after its name ("working, 40%"). A click on that button turns everything Flow draws there on or off (`MB.AllOn()`, saved as `ns.db.nav.mapRoute`, also `/flow map on|off`); a layer checks `ns.mapButton.AllOn()` (or `MB.Shows(key)`) before drawing, and `refresh` shows or hides what it drew when the switch flips. `under`: a choice indented under another tick, greyed while it's off. Ticking one while everything is hidden turns the switch back on. Registered: `route`, `overview`, `cleanTrail` (MapOverlay, MapTrail), `flights`, `paths`, `pathsClean`, `zones`, `zonesHere` |
| `trackerGroup` | any | `{ order, rows = fn(max) -> rows, title, button, still }` (`still()`, 26.53.81: true while it says by itself when its rows change, so the tracker doesn't look twice a second) | (0.35.916) A group that takes the Flow Tracker's place while `rows` returns any (nil gives it back to the route): `RT.Group` asks each in order (`Modules/Nav/RouteTracker.lua`). A row: `{ text, tip = { lines }, key = "<quest>:1" (its quest item sits on it), click = fn(row, button) }`; clicks are plain, so they work in a fight. `dungeon` (`Modules/Nav/DungeonTracker.lua`, `ns.dungeonTracker`): inside a dungeon, your quests done there (`ns.quests.Log`, `ns.dungeons.Of` or the log's heading), the next boss and drops for you (`DB.Build`), and a word when you leave with one not done. (0.35.928) `button = { icon, words, tip = lines or fn, click = fn(button, mouseButton) }` on the group puts a button on the tracker's title bar while it shows; on a row, beside its text (`RT.MakeButton` / `RT.SetButton`). The dungeon's: Flow Dungeon Map (`Modules/Nav/DungeonFocus.lua`) |
| `bindKey` | any | `{ order, cmd, label, tip }` (cmd: a binding's name, such as CLICK FlowDungeonMapKey:LeftButton) | (0.35.928) A key of Flow's with no button on your bars: a button on the Flow Key Bindings panel (`/flow bind`, `Modules/BindMode.lua` `B.Keys`) to hover and press a key for, like a bar's. Add its `<Binding>` to `Bindings.xml` and its `BINDING_NAME_` too (the game's Key Bindings, under Flow). `dungeonMap` (`Modules/Nav/DungeonFocus.lua`) |
| `mapView` | any | `{ order, label = "Flow <Name>", tip, open = fn() }` | A Flow view that goes with the world map: "Open <label>" in the same menu (`dungeonMap`, `dungeonList`, `questLog`, `router`). A tab on top of the map is a `gameButton`: Flow Quest Log's and Flow Dungeon Map's (26.52.81) |
| `noAutoAttack` | an enemy's name | `{ why }` | (None is registered yet.) An enemy the pull's "Start attacking" press is left out for (`E:EngageStep`, `Modules/Rotation/Engine.lua`): a boss whose shield hurts whoever hits it, one you mustn't wake. Everyone else: the first press at a new enemy, before the fight, turns auto attack on (the game's Start Attack), unless "Start auto attack at the pull" is off |
| `bossNote` | a boss's creature number | `{ name = "Ghamoo-ra", text = "at most three sentences" }` | (0.35.874) Flow's own note under a boss on Flow Dungeon Map (`Modules/Nav/BossNotes.lua`, data in `BossNotesData.lua`): in Flow's words, never copied; shown only when `name` matches what the game calls that boss. A player's edit (right-click > Edit) is kept for the account and shown instead |
| `walledMap` | uiMapID | `{ why, lift = true, zone = uiMapID }` | (`zone`: the zone it stands in; the world map's zone card names the city by it, `MapZoneLevels.lua` `ZL.CityOf`.) A map you can't walk into in a straight line: a city on a mesa or behind walls (`Modules/Nav/Gates.lua` registers the six capitals). A spot on it is its own region; into or out of it the arrow, the planner and the map's path go by a gate. A gate into one is learned only on the way in; with `lift = true` (Thunder Bluff) only when a lift carried you (you stood still as the map changed), not when the map flipped as you walked its rim |
| `navGate` | any | `{ cont, wx, wy, a = uiMapID, b = uiMapID }` | (None is shipped yet: every gate so far was learned.) A way between two regions (a lift, a city gate, a pass between zones) shipped with Flow. The ones you walk through yourself are learned and saved (`ns.db.nav.gates`); `G.Via(a, b)` answers with the gates between two spots, the planner's `walk` option and `N.LegVia` use it. `/flow gates` |
| `travelSpell` | spell name | `{ map = uiMapID, class = "DRUID", from = "where you learn it", portal = { level, faction } }` (`portal`, 26.53.33: a mage can open one there for a group) | A spell that takes you to a far zone (`Modules/Nav/TravelSpells.lua`: a druid's Teleport: Moonglade). A step on that map, while you're elsewhere and know the spell, is one cast away: the planner's `port` option counts it so, the arrow says "cast ...". One way only |
| `ride` | NPC name | `{ from = uiMapID, to = uiMapID, land = { x, y }, toName, class, faction, how = "he flies druids to Thunder Bluff, free", say = "the druids' flight to Thunder Bluff" }` | Someone who carries you out of a far zone (`Modules/Nav/Rides.lua`: the druids' flight masters in Moonglade). While you're in `from` and the step is outside it, the leg costs: to the NPC, the flight, on from `land` (the planner's `ride` option; on from `land` by the flights you can take from there when that beats the run, 0.35.943: `R.Way`'s `onward`, `T.Cost`), and the arrow leads to the NPC and names them. `say` is its words in a step's text. Where the NPC stands is looked up like any NPC's (`ns.places:Points`). `/flow rides`. |
| `innkeeper` | any | `{ name, id, town, inn, zone = GetZoneText(), city = true, hub = true, also = { "a city's district" } }` | An inn Hearthstone suggestions may name (`Modules/Nav/HearthWhere.lua`, `Modules/Hearth.lua`; see "Where your hearthstone is worth most"). `hub`: not a city, but as good to come back to (Booty Bay, Ratchet). `H.BeforeTrips` makes a step that's a travel spell away wait for it. The game's own name for a home is learned when you set it at a listed innkeeper. |
| `itemTipPart` | any | `{ order, write = fn(tooltip, link, itemID), brief = fn(lines) -> { indexes }, anyTooltip = bool }` | A part of Flow's lines on an item tooltip (`Modules/Items/ItemTip.lua`, `ns.itemTip`): one hook asks each part, writing to a stand-in (`tooltip.flowReal` is the real one), and lays them out. Short by default: a thin rule, each part's brief lines (default its first), "Hold Ctrl for details"; holding Ctrl (or the setting off): every line, a rule between parts. Ctrl redraws the tooltip at once. `top = true`: its first line stands over the rule, right under the game's own lines, the rest only under Ctrl; `write` may set `tooltip.flowTop` to how many of its lines do this time (the auction price at two houses, 26.53.111), and `tooltip.flowFull` says whether everything shows. Parts: gear (20), have (30), source (40), auction (50); the older `itemTip` registrations (`fn(tooltip, link)`) are parts too (`IT.ORDER`). |
| `bagMark` | any | `{ group = "action" or "kind", order, build = fn(parent) -> region, wants = fn(ctx) -> bool, paint = fn(region, ctx), x, y }` | A mark on a bag slot (`Modules/Items/BagIcons.lua`). The group decides the corner (`B.CORNER`): `action`, what Flow will do with the item (read or use it now, `ctx.focus`, `UseNow.lua`; bank, sell, auction house, disenchant), top left; `kind`, why it's kept, top right: one reason only, the strongest by `ns.keepCorner.ORDER` (profession tool or gear, material, quest, gear set, spec, BoE; `Modules/Items/KeepCorner.lua`, 0.35.1028), with up to three pictures of that kind side by side (`B.KindRow`, `B.PaintKind`; 26.53.229), so a `kind` mark asks `ns.keepCorner.Wants(ctx, key)`. In each corner the first mark (lowest `order`) whose `wants` is true shows. `ctx = { v = D:Decide's answer, id, focus, bank, bag, slot }` (`bag` and `slot`: which stack, nil in the bank; 26.53.82). A third group, `drop`, stands beside the top left mark: the amber x of `Modules/Items/BagRoom.lua`, which never joins the red one |
| `auctionRead` | any | `{ start = fn(), listing = fn(itemID, count, buyout, owner), done = fn(time, breathe), search = fn(itemID, rows, complete), answer = fn(itemID, unit, kind), partDone = fn(part) }` | Follows each whole read of the auction house (`Modules/Items/Auction.lua`): every listing, then the end of the read (`time`: when the list came; call `breathe()` between steps, outside any `pcall`, and the work is spread over frames, 26.53.36); and (`search`, 0.35.919) every search's whole answer, Flow's or the player's, as `{ { price, q, ours } }` cheapest first; (26.52.9) `answer`: one of Flow's own look-ups is over (`unit` nil: nothing listed; `kind` who asked), `partDone`: a part of the read is all read ("bags": what in your bags you'd post; "market": the other look-ups; the whole list says its own end with `done`). `Modules/Items/Posting.lua` (`postList`) repaints Flow Auctions' Sell list from them (`P.OnAnswer`, `P.RefreshNow`). `Modules/Items/Experiments.lua` keeps the listings of watched items by price (how many, how many auctions, how many sellers: a count, never a name); `Modules/Items/AuctionBook.lua` keeps a summary of each read (units, cheapest, the 5/10/25/50% prices, mean, deep price) for items in your bags, posted or watched, per auction house, and the book of each search for the session; it compares each look at an item with the one before at that house (`B.Observe`, 0.35.923: units gone, sellers at the cheapest, kept in `ns.db.ah.mkt` for `Modules/Items/Market.lua`, `/flow market`, and Flow Auctions' Market view since 0.35.940: `M.Page`, a page of `AuctionHub.lua`'s window like Sell and Buy) and tells the post log (`PL.Seen`: how soon a post was undercut). Flow Trader is still called directly |
| `mailRead` | any | `fn(letters)` | (26.53.94) Called after each of Flow's own readings of the mailbox (`Modules/Items/Ledger.lua` `L.ReadMailbox`) with its letters: `{ sender, subject, money, cod, days, returned, reply, house, bid, items }`. Who wants to know what's in the mail asks here and reads nothing itself (`L.MAIL_SETTLE`) |
| `ledgerEntry` | any | `{ add = fn(entry) }` | Follows every entry the trade ledger keeps (`Modules/Items/Ledger.lua` `L.Add`): posts (`src` "flow" or "game"), sale, expired and cancelled letters, Flow Trader's buys. `Modules/Items/PostLog.lua` keeps each post with its book, the age of Flow's price, its auction house, when the game said it sold and what the letters brought (`/flow posts`; 0.35.1011: where its price came from, `how`, and the auction house's own notices logged, `PL.Notice`). Flow Price Experiments (`Modules/Items/PriceExperiments.lua`, `/flow priceexp`, developer mode only) reads it all back: whether Flow varies prices, the experiments, each item's price and its data. Two more follow the ledger or the house: Flow Price Ladder (`Modules/Items/PriceLadder.lua`, 0.35.1027, `/flow ladder`, `ns.db.ladders` per character) matches each rung to posts and letters and turns the highest rung sold into the item's price; `Modules/Items/OwnedAuctions.lua` (0.35.1038) reads your own auctions at each visit (`OWNED_AUCTIONS_UPDATED`, `ns.db.owned` per character) and marks posts and rungs `upAt` / `soldSeen`. Bind-on-equip gear worth listing is its own disposition rule, `boeList` (order 49, `Modules/Items/BoeList.lua`, 0.35.1015), with the `boe` bag mark. The other half of the picture, what comes in, is `Modules/Items/FarmLog.lua` (0.35.932, `/flow farming`): loot counts by source and seconds out, per day and zone, per character (`ns.db.farm`), priced when shown |
| `classReagent` | item name | `{ MAGE = true, PRIEST = true }` | A spell reagent and the classes whose spells use it (`Modules/Items/Disposition.lua`). In the bags of any other class it's sold (rule `otherClassReagent`, after the profession rules, so a reagent one of your recipes uses stays) |
| `handFirst` | your quest's ID | `{ hand = quest ID, objective = 1, calls = "Mokk the Savage", mob = npc ID, takes = { [item ID] = 10 }, about = { ... }, waves = { mobs = { npc ID }, text = "..." }, note }` | (26.53.166) A repeatable hand-in that calls up the quest's mob (`Modules/Quests/HandFirst.lua`), where the quest data can't tell: `objective`, `calls` and `mob` only then. `takes`: how many, as seen in the game; `about`: the same where nobody has seen it, shown as "about"; `waves` (26.53.169): who comes before the mob, which keeps it called up while in sight; `note`: a line on its step |
| `repeatBuff` | quest ID | `{ gives = "Strength", roles = { "tank", "dps" } }` | What a repeatable hand-in gives and which roles it's for, best first (`Modules/Quests/Repeatables.lua`). An NPC's repeatable quests are one optional step, naming the one for the player's role |
| `boon` | any | `{ name, item = itemID, quest = the quest that gives it, aura = its buff's name, says = "what guides claim" }` | (0.35.940) A lasting bonus worth a detour (`Modules/Boons.lua`: the Cozy Sleeping Bag, Well Fed). For now Flow only gathers what the game says about each (`/flow boons`, the diagnostics' "xp bonuses": the buff's text and time, the item, its quest chain from Questie, what kills paid with and without the buff); (0.35.1030) The route choice "Get my XP bonuses" (`Modules/Nav/XpBonuses.lua`, routeKind `xpBonuses`, off as it comes) plans from it: a boon's `quest` chain is let past the low-level filter (`XB.Allows`, asked by Goals.lua's pickups and QuestData's scan), Well Fed food is cooked or bought (`BN.FoodChoice`, navGoal `xpbonus`; 0.35.1036 buys from Questie's vendors of food seen at a merchant, `ns.db.prices`, or the auction house, `AH.LatestPrices`), the bag kept up by a status icon (`BN.BagMoment`). What a buff gives is `BN.Effect`: the game's text when read (shared as `X|boon|pct|on|secs`, Learned/Facts.lua `xpBuffs`), else `BN.GUIDE`, said as "about" |
| `trackFor` | any | `{ words = { "banker" }, match = fn(goal) -> bool }` | The kind of the game's minimap tracking a step needs (`Modules/Nav/Tracking.lua`): `words` are parts of the game's name for the kind, lower case. While the arrow's step matches, Flow ticks the kind (`T.Plan`: never one that's already on, and it only unticks what it ticked) |
| `need` | a token kind: `spell`, `level`, `quest`, `item` | `{ met = fn(arg) -> bool, label = fn(arg) -> text }` | Whether you meet a need like `"spell:Bear Form"` or `"level:20"`, and how to name it (`Modules/Nav/Needs.lua`). A step's unmet need goes after a step that `provides` it, or blocks it (hard) / only orders it (`{ token, soft = true }`) when nothing does |
| `needProvider` | any | `{ provides = fn(goal) -> { tokens } }` | What a step provides without saying so itself: `classQuest` says a class quest's turn-in teaches its spell (classSpells `quest = { ids }`, `questName`: Bear Form from "Body and Heart") |
| `questNeed` | quest ID | `{ where = "deep in Palemane Rock", note, tool = "Fishing", item = id }` | What's worth knowing before walking to a quest's giver, which Questie doesn't say (`Modules/Quests/QuestNeeds.lua`): `where` and `note` go on its pickup step; `tool`/`item` (what the giver wants you to carry first) keep the pickup waiting, with that reason, until you have it. Escort quests get their own note from Questie's data, no entry needed |
| `stepNote` | any | `{ order, lines = fn(goal, more) -> { lines } or nil, hidden, now = fn(goal) -> line or nil, rank }` | More lines for a step's card and its tooltip with Ctrl (`N.StepNotes`, Nav.lua), after "Blocked" and "Inside". **The tooltip without Ctrl is an overview of eight rows (`Modules/Nav/StepTip.lua`, 26.53.52) and has none of `lines`**: a note gets in only with `now`, a line that changes what the player does at once, and only the lowest `rank` with something to say is shown (10 blocked, 20 `logRoom`, 30 `howTo`, 32 `fishing`, 35 `timed`, 40 `elites`, 50 `helping`). A note may have `now` alone. `more`: Ctrl is held; `hidden`: the note has more with Ctrl (the tooltip adds "Hold Ctrl for details"). `whyHere` (`Modules/Nav/WhyHere.lua`, 26.52.63): why the step is on the route. `dungeon` (`Modules/Nav/Dungeons.lua`): the dungeon a (D) step is for, and which of its quests are in your log, not picked up yet, lead-ins, for later or done. `repKill` (`Modules/Quests/RepKill.lua`, 0.35.841): with Ctrl, what each of the step's creatures gives and costs in reputation a kill, whether they all give the same, and kills to your next standing |
| `nameDraw` | any | `fn(ids)` | (26.53.128) Something that says items' names and may have said "an item" for one: called once for all the names that came (`ids`: `{ [itemID] = true }`). A window fills itself again when it's open; a list kept for some seconds is dropped (`Modules/Items/ItemName.lua`, "An item's name") |
| `finisher` | a spell's name | `{ share = 0.20 }` | (26.53.153) A spell that works only on a target with less than that share of its health: a thin line on your target's nameplate there, if you know it (`S.NotchShare`) |
| `fallBack` | the feature (`button 1`, `loot`, `top bar`, ...) | `{ name or words, back = { { what, fn, fight = true }, ... }, stands = fn() -> bool, many, soon, goesOn }` | (26.53.171) How the game's own part comes back when this feature errors (`Modules/FallBack.lua`, "Falling back to the game" below) |
| `testAside` | any (`nav`, `picks`, `round trip`, ...) | `{ of = fn() -> table, none = { names }, empty = { names }, keep = { names }, start = fn(table) }` | (26.53.12) What the player is in the middle of, put aside while each self-test runs and back after it (`Modules/TestAside.lua`, `ns.testAside`): `none` is nil during a test, `empty` a table of its own, `keep` as it is but put back when the test left another. Or `{ take = fn() -> what's there, back = fn(that) -> words or nil }` for what isn't a value in a table (26.53.48: the keys Flow has bound, `Modules/Rotation/Binds.lua`) |
| `dungeonMoment` | any (`left`, `tracker`) | `{ order, at = fn(whys, name), count = fn(name) }` | (26.53.81) What says something of the dungeon you're in: `at` at one of its few moments (`whys`: `came`, `wing`, `boss`, `quest`, `drops`, `out`; `name` nil once you're out), `count` when only a number of a quest's line went up. Never in a fight. It draws from `ns.dungeonMoments.Facts(name)`, and has no ticker, timer or event of its own (`Modules/Nav/DungeonMoments.lua`; "When a dungeon is worked out") |
| `insidePause` | any (`route`, `promise`, `bags`, ...) | `{ came = fn(now), went = fn(now, secs) }` | (26.53.32) What has to happen when the player goes into a dungeon or a raid and comes out (`Modules/InsidePause.lua`): in there `ns.Paused()` says why the outside's work waits (nil: it doesn't). `secs`: how long they were in; `went` also runs at a reload or logout in there |
| `firstUp` | any (`button 2`, `threat bars`, ...) | `{ order, keep = fn() -> plain values, run = fn(kept, fight, last) -> true when done, free, paint, live, words }` | (26.53.54) What works from the first frame after a load, in a fight too: put back from what was kept (`Modules/FirstUp.lua`; "What starts when") |
| `routeMode` | any (`only`, `focus`) | `{ order, on, zones, runs, filter, title, menu, custom, ... }`: see `Modules/Nav/RouteMode.lua` | (26.52.51) What decides what's on the route for a while, laid over your own choices: its zones, runs and cut, and `why` a step is on it (26.52.63). It gets a line under the Flow Tracker and the arrow; `everyday = true` (26.53.297; an order says it too, `routeObjective`): an ordinary way to play, so the arrow's line comes up only while the mouse is there |
| `goldGoal` | any (`riding`) | `{ order, check = fn() -> { what, need, level, from } or nil }` | (26.53.53) Something you save gold for: the target of the plan in Flow Auctions' Gold view (`Modules/Items/GoldPlan.lua`; riding: `Modules/Nav/Mounts.lua`). `need` in copper, `from` whose price it is, a sentence. The lowest `order` that has one is shown. |
| `menuWindow` | any (`settings`, `buffs`, `infobar`, ...) | `{ label, tip, order, title, noCombat, open = fn, arm = fn(row) }` (a window) or `{ kind = "bar", part, order, same, get = fn, set = fn }` (a tick in Show) or the same with `items = fn` (rows of its own, the meters) | (0.35.987) One row of the Flow menu's Windows section (`Modules/MenuWindows.lua`, `MW.Items()`), by `order`; it only opens windows, and a self-test refuses a tick there. A bar's tick is in Show (26.53.297, below), in its `part`; `same`: its tick in Flow Settings, when that one has other words. A bar's `get`/`set` are the same ones Flow Settings and its own right-click use (one saved state; on shows it at once). `noCombat`: greyed in a fight. `title`: its title bar's words; a view with a title bar must be registered or named in `MW.SKIP` (self-test "menu windows: every view with a title bar ..."). |
| `barStyle` | any (`flat`, `soft`, `round`, ..., `shaded`) | `{ order, label, texture, thin, tip }` | (26.53.93, 26.53.252) A fill every bar of Flow's can have, picked once (`Modules/UI/Bar.lua`, `ns.bars`; "UI helpers" below). `order`: its place in the list; `thin`: its picture on bars of up to 6 pixels (`"flat"`: flat there; none: the same). Another one: a picture in greys, 32 rows high and alike from left to right (a formula in `tools/make-bar-fills.ps1`, which writes both files), and three lines in `Modules/UI/BarFills.lua` |
| `barFont` | any (`game`, `narrow`, `round`) | `{ label, order, file = fn() -> path, tip }` | (26.53.174) The letters on nameplates and unit frames, picked once (`Modules/UI/Style.lua`, `ns.style`: with the colours; `ns.style.Letters(text, size)` sets them) |
| `settingsSection` | any (`bars`, ...) | `{ group, topic, title, build = fn -> menu rows }` | (26.52.2) Menu rows that also stand on Flow's page in the game's Options, for what touches many things (`Menu.SettingsSections`, drawn by `Settings.lua` `drawSection`): a tick row is a tick, an action a button, a run of radio rows with the same `choice` one row of buttons (`S.ChoiceRuns`), `menuOnly` rows only in the menu. One thing's own rows are in its own menu or on its tab of Flow HUD, never here (26.53.226, "Where a setting lives"). Build the rows with `ns.menu.SafeRows(parts, area)`: one that fails is left out. |
| `devItem` | any (`tests`, `problems`, ...) | `{ label, tip, order, get = fn, set = fn }` (a tick) or `{ label, tip, order, open = fn }` (an opener) | (0.35.1013) One row of the Flow menu's Dev section, shown only in developer mode (`Modules/DevMode.lua`, `DM.Items()`), by `order`. Every developer-only view and switch registers one. |
| `window` | `arrow`, `tracker`, `easybutton` | see `Modules/Nav/Nav.lua`, `RouteTracker.lua`, `Rotation/Engine.lua` | A piece of Flow that is always on screen: its "Show the Flow ..." tick in Flow Settings (On your screen), its line in Flow Edit Mode and "Show <window>" in Flow's menus |
| `setupItem` | any (`autoLoot`, `zoom`, `stamps`, ...) | a row of Flow Setup: see `Modules/Setup.lua` | Flow Setup and "Suggested WoW settings" in Flow Settings: a game setting (or one of Flow's) with what Flow suggests and what it is now, or, with `choices` / `get` / `set` and no suggestion, times to pick from that Flow never picks itself (26.53.62). `quiet = true`: the page never opens by itself for that row (26.53.192). Other files add their own (`Items/Vendor.lua`, `Items/Repair.lua`, `Nav/CleanMap.lua`, `Professions.lua`) |
| `disposition` | a rule's name (`goalHeld`, `leftover`, `experiment`, `professionGear`, ...) | a rule: see `Modules/Items/Disposition.lua` | What Flow would do with a bag item and why (sell, keep, bank, auction): `/flow inventory`, the bag marks, Flow Seller, Flow Banker. New reasons to keep or sell an item are new rules (`Items/BagPurpose.lua`, `Items/Goals.lua`, `Items/Experiments.lua`, `Gear/SetCopies.lua`, `Quests/Leftovers.lua`, `Items/BagSweep.lua`: 26.52.11, `bestTier` 21.5 keeps the best potion, elixir, bandage, food and drink of each kind, a stack, with `v.bankOver` so Flow Banker takes the bank's copies over it out, and a why's `bagKeep` / `keepWords` in `D.KeepTotal`; `questStarter` 1.96; `unusedReagent` 29.7; its navGoal `libraryBooks`; settings in `ns.db.sell.sweep`; diagnostics "--- bag sweep") |
| `routeKeep` | a source (`steps`, `xpbonus`, `eatButton`) | `{ wants = fn() -> { { id, count, reason }, ... } }` | (26.52.4) What a part of Flow had you make or buy, kept while it's of use (`Modules/Items/RouteKeep.lua`, `ns.routeKeep`): the disposition rule `routeKeep` (order 1.3, after your choice and `/flow goal`, before every rule that sells) keeps that many of each item in bag order (the largest count asked, `RK.Merge`; a stack crossing it stays whole, `RK.Covers`), and what's over it follows the usual rules. A route step says what it brings with `goal.keeps = { id, count, reason }` (XpBonuses' cook and buy steps, QuestBuy's and CraftPlan's buy steps): kept while on the route and remembered per character (`ns.db.routeKeep.made`, `RK.Remember`) for `RK.HOLD` (3 h) after, until none is left in your bags. `xpbonus`: the Well Fed dish Flow picked, `eatButton`: the food the buttons offer (BuffItems `BI.FoodPick`), each up to `RK.FOOD` (20). (26.52.29) The list is kept across a new auction price (`D.keyGen`, which `D:Invalidate("prices")` and `"routeKeep"` leave alone) and built again by RouteKeep's own frame, `RK.SLICE_MS` a frame, each source a part of `/flow perf`'s "bags: the route's keep list", after a bag change or a new route step list (`RK.Route`); meanwhile a verdict goes by the last whole list and the part built (`RK.Either`). A source too slow for one frame also gives `slices = fn() -> step` (nil: ask `wants`), `step()` -> done, its list, the same as `wants` gives (26.52.36, `xpbonus`); with no list yet after a `/reload`, the bags' round of verdicts waits for the first (`RK.FirstWait`). Before something leaves your bags, `RK.Settle` finishes it there and then (`RK.KeepsNow` for a vendor sale, `V.StillKept`; `RK.PostKeeps` for a post). Diagnostics "--- route keeps" |
| `stepNeeds` | a source (`training`, `quests to pick up`, `quests in your log`) | `{ order, of = fn(goal, job) -> need, { need, ... } or nil }` | (26.53.189) What a step of the route will take (`Modules/Nav/ShopAhead.lua`, `ns.shopAhead`). A need: `{ id, quest, title, who, place, level, must, off, items = { { id, name, want } }, gather = fn(item) }`; `want` is all it takes, what you hold included. A new kind of step says what it takes here, and the buying, the bank, the mail and the keeping follow. Say nothing where the number isn't known |
| `tipReadAgain` | any (`bagSweep`, `hitLine`, ...) | `fn(itemID)` | (26.52.80) Called when an item's tooltip turned out to say more than when it was first read: forget what you kept from it. `ns.gear:TooltipLines(link)` (`Modules/Gear/TipLines.lua`) is the one reader of item tooltips; it hands out a half one with `false`, never keeps it, and reads it again when the game sends the rest. Anything that caches what a tooltip said registers here |
| `unitTipPart` | any (`questDrops`, `held`, `mob`, ...) | `{ order, write = fn(tooltip, unit, full) -> true when it added lines, ctrl = true }` | (26.52.90) A part of Flow's lines on a unit's tooltip (`Modules/UnitTip.lua`, `ns.unitTip`): the one hook asks each part in order; `full`: Ctrl is held. A `ctrl` part is asked only then. Pressing or letting go of Ctrl asks again. (26.53.2) All of what a mob drops is one part, `questDrops` (`Quests/DropTip.lua`): blocks (`{ head, lines, rate, next, quiet }`) from the route's steps (`DT.Groups`: what belongs together is one), and from `ns.questMarks.TipBlocks` (a profession's, a quest starter's). **A tooltip that writes a line for each thing of a list goes through `Modules/TipRows.lua` (`ns.tipRows`)**: `Short` (3 lines, the Ctrl hint included), `Blocks` (with Ctrl: every thing's line, then what's under each while there's room) or `Cut` (a plain list, then "and N more") |
| `itemTip` | any (`disposition`, `skillBoosters`, `hearthPin`, `questFor`) | see `Modules/Items/ItemTip.lua` | A writer of Flow's lines on an item tooltip, asked by the one tooltip hook (`itemTipPart` is the newer form) |
| `crossingNote` | `hearthstone` | `fn(goals)` | (26.52.40) Something to say on a crossing's card: called with the crossing steps each time they're worked out. Add lines at the end of `goal.details` only (`whenAt` is a place in it). |
| `crossing` | `org-uc`, `org-gromgol`, `ratchet-bootybay`, `theramore-menethil`, `auberdine-menethil`, `gromgol-uc` | see `Modules/Nav/Crossings.lua` | A zeppelin or boat between two places: weighed as a way to travel and put on the route as a step |
| `gearSet` | `fishing` | see `Modules/Gear/SetRecipes.lua` | A gear set Flow can build for a job that isn't a role (the fishing set) |
| `zoneGather` | profession name | `{ order, kinds = fn(ctx) -> kinds, still looking, note; none = "words for an empty list" }` | (26.52.108) What a gathering profession offers in the zone you're in: its tab and drawer at the top of the Flow Router. A kind's fields are at the top of `Modules/Crafting/ZoneGather.lua`, which registers Herbalism, Mining, Skinning and Fishing. (26.53.96) A kind with `pick` (a function) is a choice, not a place to look at: a click runs it; `goesThere` says whether it's the one chosen. (26.53.61) `nowhere` is why the map shows no place for its kinds; a kind with `first` leads the list; a fourth result, `about = { brief, on, tip = fn(ctrl) }`, is the drawer's short head line and the tab's tooltip |
| `gatherNode` | a node's name | see `Modules/Crafting/Nearby.lua` | A herb or ore node: the minimap's "nodes near you", the skill plan's gathering steps, and the herbs and ore your skill can gather in Flow Auctions' Gold view (`Modules/Items/GoldHour.lua`). `item` is what comes out of it, where no `itemSource` says so; it's used only when the game's name for it fits (`NB.Items`) |
| `questSource` | `questie` | see `Modules/Quests/QuestData.lua` (`rep(id)`, 26.53.199, optional: what its reward does to reputations) | Where quest data comes from, read at runtime (Questie / QuestieDB when installed) |
| `npcIds`, `trainerNames`, `skillSpots` | a region (`horde-cities`, `druid`, `alliance-elwynn`, `innkeepers`, `artisan-trainers`) | see `Modules/Nav/Places.lua` | NPCs Flow ships with before any are learned or shared: their numbers, trainers by name, and where a skill is taught |
| `sharedFacts` | `community` | written by `tools/share-facts.ps1` | Game facts Flow players shared (`Learned/Facts.lua`, read by `Modules/Facts.lua`): what class trainers teach, where unplaced quests were done |
| `learned` | `combatlog` | generated by Flow Hub | What was learned from shared combat logs (`Learned/CombatLog.lua`): read by the profiler, the fight tuning and the rotation's tracker |

Events: `ns:On(event, fn)`. Saved data ready: `ns:OnLoad(fn(db))`. Slash subcommands:
`ns.commands.name = fn(args)` gives `/flow name`. Register what can follow it beside it, for Tab in the chat line (26.53.163):
`ns:Register("commandWords", "name", { { "on" }, { "off" } })`, or `{}` when nothing does. A word that opens the window where
something's look is chosen is `config`, for every command that has one.

## Adding a class

A rotation may carry `overwhelmed`: rules like its priority list, tried (ahead of the heals) while
`E.OVERWHELMED` or more enemies are on you (`overwhelmedAt` for its own number). See the druid's.
(26.53.84) In a group, for anyone who isn't tanking, "on you" is what the game's threat status says (2 or 3), not every enemy
you're in a fight with: `Modules/Fight/GroupFight.lua`, `ns.groupFight`. A rule may also ask it `Tanked(c)` (someone else in the
group tanks, by role or Bear Form), `TargetOnYou()` (true, false, or nil when the game doesn't say) and read `notBehind` (the game
said "You must be behind your target" to your last try on this one). It has no timer: it's asked while a spell is chosen.
A rule of the priority list may say `patience = true`: shown 3 s in a fight and not pressed, it steps aside for 12 s
(`E.TakeTurn`). Give it to a spell that costs nothing of what the class fights with: it's always ready, so not pressed it
would hide every rule after it (a cat's Faerie Fire hid Rake). With too little energy for anything, `E:WaitingFor` names the first
rule that waits only for energy, unless the key holds that one. In a dungeon the game hides the target's ID and effects, so
what Flow remembers casting on a target (`A.DebuffFromMemory`) is dropped when you change target (`A.ForgetLastTarget`).
A rule shown 3 s since you last cast its spell steps aside for 12 s (`E.OW_PATIENCE`, `E.OW_REST`; 26.53.34). One whose spell leaves
something behind has only its first cast counted while that's missing: the engine knows it by `hots`, `lingers`, `kind = "buff"` or
`A.DebuffLasts` (Compat.lua), so add a new class's debuffs there.

What a spell is for, every class's, is the `spellRole` registry (below), not a class's lists: button 2's
key shows your `stealth` spell, dim, when nothing is due and your form allows it (`BB.Standby`,
BuffButton.lua), and `ns.comingBack` (`Modules/Rotation/ComingBack.lua`, `/flow comingback`) watches every known spell
with a role, plus a rotation's own spells (lists and `formKeys`), for which are on you now (`CB.ActiveNow`):
Flow Cooldowns (`ns.cooldowns`, `Modules/Rotation/Cooldowns.lua`, the one cooldown display since
0.35.847) shows those "on".
(0.35.935) A cast's mark for a fight's gap never outlives the spell's cooldown (`CD.ProbeAlive`); a face has a
tooltip (`CD.Tip`) and takes the mouse's hover and the right button (`ns.RightOnly`, Core.lua, 26.52.75: the others pass through;
set after a fight when one is on), which opens `CD.MenuRows`: the one list for the menu and its `editPane`. The
row's frame stays one face in size, its saved place the first face's; `CD.box` (`frame.FlowBox`) is laid over the faces that stand
(`CD.FitBox`, `ns.BoxOver`), and the move handle and the alignment lines go by `ns.BoxOf(frame)`. Why each of buttons 2-4 is up is kept by
`X.NoteUp` (ExtraButton.lua; `X.DueWhy` names the press) and printed in the diagnostics' "buttons up";
the row's history in "cooldowns row". A press you filled in yourself (`s.pinned`) never keeps a button up.
(26.53.4) **The buff cycle** is `ns.buffCycle` (`Modules/Rotation/BuffCycle.lua`): what's missing out of a fight, one thing a press on
the key of the button with Buffs. The order is the plan's (`BP.KEY_ORDER`, the scores in `BP.Candidates`). `BC.Held(s)` is the one rule
for when a buff waits (`E.HeldInFight`), read by `BC.HeldNow`; (26.53.296) `BC.Riding(s)`, on the move on a mount or in a form to travel in, holds only
other people's (`BC.OthersHeld`, read by `E.GroupCan`), a cure or a res that drops your form, and buff items (`BB.ItemsWait`), and `BC.TakesOff(step)` is the tip's line on what it costs; `ctx.near` (true, false, nil = not said) is `BC.EnemyNear`.
`BC.AfterForm` / `BC.BackStep` are the way back into a form; `BC.Pressed` (called by Audit.lua) and the cast events note what a press did.
In the plan a candidate with `through` may leave your form for the key, `keyOnly` takes no other press, and `btn.lend` lends Flow Look's
key (`BP.Lend`, `X.Lend`, `X.LooksKey`, `L.KeyPlan`'s fifth argument). `E.GroupNext` picks the person; `BI.Suggest` the one buff item, by
`ns.db.buffItems.used` (this character's: `BI.NoteUsed`). `BC.Glow` pulses the edge. docs/BUTTONS.md, "The buff cycle".
(26.53.41) **Your buffs first, and on screen.** `BB.DueBuffs` marks a step `keepUp` when its rule has `missing`; `BP.BuffsFirst(cands, o)` puts what's
from `route` (but `BP.BEFORE_BUFFS`) and food for a scratch under it, and `c.holds` says whether a due heal or attack may keep the key from it
(`BP.ActionFirst` is the same rule for button 1). `BS.Keeps(s, resting)` alone decides what never goes quiet; `BS.Quiet` takes the due steps as its
fifth argument (`X.DueWhy`'s third result, `BP.DueIds`' second). `BC.PullFirst`: an enemy holds buffs only where Buffs is button 1's.
`BB.HeldBuff` / `BB.ItemsWait` keep buff items off while one of yours waits. `E.QuiteHurt(ctx)` is the one "really hurt". `A.ForgetCasts` (you
died) and `A.CastOnOther` keep the memory of your casts true. `W.Count`, `W.Missed`, `W.TotalLines`: the session's sums and the problem "buffs".
(26.52.113) `ns.buffWatch` (`Modules/Rotation/BuffWatch.lua`) is for the diagnostics only since 26.53.4 (it drew a row of icons): once a second
out of a fight it lists what's off (`W.Read`: yours by `BB.BuffRows`, your group's by `E:GroupWants` and `E.GroupCovered` a few people at a
time, items by `BI.Missing`), finds each one's press in the plan and the one reason it isn't on a key (`W.Reason`, the pure `W.KeyWhy`).
`W.Follow` keeps since when, how long each reason held and the last changes ("your buffs", `W.Lines`).
A buff a rotation keeps up is written with `ns.rotation.KeepRule{ spell, reason, missing = fn(ctx), held = ns.rotation.HeldInFight }`,
which makes its `when`; a `kind = "buff"` rule without `missing` (Prowl) is for a moment and is never called missing.
`def.groupBuffs.canHeal` says when a friend may be healed (a druid as themself). `BI.BuffUse(lines)` knows a buff item by its tooltip.
(0.35.948) How long buttons 2 to 4 stay up out of a fight is `ns.buttonsStay` (`Modules/Rotation/ButtonsStay.lua`),
asked by their own show and hide (ExtraButton.lua's `refresh`, BuffButton.lua's `tick`; never in a fight):
`BS.Quiet(b, ids, now, hostile, steps)` over the pure `BS.QuietStep` lets a due thing go quiet after `BS.QUIET_AFTER`
(30) seconds unpressed (`X.DueWhy`'s second result and `BP.DueIds` say what's due; `BS.Wake` at a fight's
start and end and on leaving a rest area, `BS.LeftRest`; `ns.db.buttonsQuiet == false` turns it off);
`BS.Pressed(b)` from a PostClick hook on each button and its small icons keeps that button `AF.SECS` (7)
seconds (`BS.PressedUp`) and, after a fight, restarts every button's time (`AF.Pressed`); `BS.Always(b)` /
`BS.SetAlways` are the per-button "Always show" (button 2: `ns.db.buffButton.fillKey`, where `BB.IdleWhat`
now also shows the plan's key; buttons 3 and 4: `ns.db.extraButtons[b].always`), on the menu
(`BS.CHOICES` in `J.MenuItems`) and in Flow Settings. In the plan, a candidate that's only there while it's
wanted (`BP.PASSING`: rest, camp, buffitem, route; `c.now`) takes the key of the first button with its job
before the homes are placed (`BP.Allocate`, why "now", never homed), and the plan marks food, a bandage and a
drink `s.rest` so `X.DueWhy` counts them (they're items of kind "heal"). `ns.restWhy`
(`Modules/Rotation/RestWhy.lua`) writes down after each fight whether food was offered and where
(`R.FoodWhy`, `R.Where`, pure; `R.Fault` notes a problem of kind "rest"): the diagnostics' "rest after a fight".
(26.52.25) Everything Flow's four buttons hold for a press with nothing on it comes from `ns.emptyPress`
(`Modules/Rotation/EmptyPress.lua`: `EP.OFF`, `EP.Quiet`, `EP.NoUnit`, `EP.ClickFor`); never clear a press to nil, the
game then uses the key's own. In `BP.Allocate` a passing step that finds no key borrows a press only through `lends`
(never one `BP.KEEPS_PRESS` protects), waits under `btn.hold` (`BP.JustPressed`), and its third result says what waits
and why (`BP.WaitsWhy`). A step that needs you standing still is marked `s.still` and goes through `BI.Offer`.
`BS.Always(2)` includes button 2's next-buff tick (`BB.NextBuff`: only with its Buffs job). `Au.KeepPress` (Audit.lua)
keeps each press of buttons 2 to 4 for the diagnostics; `Au.PressFaults` feeds Flow Problems.
(0.35.956) A buff that's off takes the key the same way, but softly (`BP.KEY_WHEN_DUE`: buff, friend, groupbuff;
`c.now == "soft"`): not while the key's own spell is due itself (a cure for what's on you). The self button hands
the plan every buff that's off, not the first (`BB.DueBuffs`, `BB.MoreBuffs`, `BB.JobSteps().buffsMore`). With no
rotation in use (`E:Definition()` nil: a class's first guess left off) `E:Choose` still works out healing up
(`E:ChooseBare` with `E.NO_ROTATION`), so the plan is given food. The diagnostics' "your buffs" (`BB.BuffLines`,
`BB.BuffRows`, `BB.BuffRowText` pure) list each buff rule, on or off, due or why not, and how often others'
buffs were read or hidden (`E.groupRead`, `E.GroupReadText`).

(0.35.990) **Situations** are `ns.situations` (`Modules/Rotation/Situations.lua`; the whole list of conditions is in
[BUTTONS.md](BUTTONS.md)). A situation is a form (`none`, a name from the game's bar, `stealth`) and a mode (`fight`,
`calm`): `S.Key`, `S.Split`, `S.Name`, `S.FormsOf` / `S.KeysOf` (pure), `S.Now(fight)`. The rule is `S.Resolve(conds,
key, default, usable)`: your choice for that key, else Flow's default. Choices live in ButtonPins.lua's store
(`ns.db.buttonPins[b][slot][key]`, per character); `P.Order` is now that one key. The wider pins of 0.35.910 (`*|*`,
`Form|*`, `*|mode`) are taken out by `S.Strip`, kept in `ns.db.buttonSit.old`, and written into each form's two
situations the first time the bar shows it (`S.Adopt`, `ns.db.buttonSit.seen`; `S.Upgrade` from the store, at
`PLAYER_ENTERING_WORLD` and `SPELLS_CHANGED`). `S.Copy(store, from, to, pinnable)` and `S.Reset(store, key)` are pure;
`S.FightDefault(form)` is FightOrder's layout for any form, `S.Default(key)` the plan for the situation you're in and
that layout on the Fight buttons for another. `/flow buttons situations`, diagnostics section "situations".
(26.51.17) A choice holds across its form: `S.Kin(key, base)` (the situations a choice comes from, nearest first),
`S.Effective(store, key, opts)` (every press's choice in a situation and where it's from; `opts.base`, `inherits`,
`castable`), `S.Opts(key)` / `S.Held(key)` (the game's options), `{ flow = true }` ("Flow's default" chosen there,
written by `P.Set(b, slot, nil, cond)` when a choice would be held); used by `BP.PinsNow`, `S.TableOf`, `P.Overlay`
(its eighth argument `castable(pin, key)`), `P.Held(b, slot, cond)`, `P.Now` (a third value, where it's from) and
`P.MenuItems`. The swap of a displaced spell into the press yours left: `BP.Allocate` (the order pass's `waiting`),
`S.TableOf`, `P.Overlay`. One-time changes per character: `P.RunOnce(store, ns.db.buttonsOnce)` (`P.CatPresses`).
`Modules/Rotation/PressWatch.lua`, `ns.pressWatch`: `PW.Twice(rec)`, `PW.MovedNow(list, rec)`, `PW.Moves(list)`,
`PW.PinSig(store)` (kept on each pull as `rec.pins`), `PW.Check` at the pull (Flow Problems kind `press`), `PW.Lines`
under "--- pull".

(0.35.1044) **Form follow and the swing timer** (`Modules/Rotation/FormFollow.lua`, `ns.formFollow`: `FF.Arm` at the pull, `FF.TargetsOf`,
`FF.Entry`, `FF.Cond`, `FF.Lines`; `Modules/Rotation/SwingEdge.lua`, `ns.swingEdge`: `SW.Progress`, `SW.LineFor`, `SW.Paint`, the setting
`ns.db.rotation.swingEdge`; `ButtonsSituations.lua` `V.Overflow`, `V.MeasureFit`, `V.FitLines`).

(26.53.100) **Button 1 stays while there's something to fight** (`Modules/Rotation/KeyStays.lua`, `ns.keyStays`): `Display.lua`'s look asks
`KS.Now(step, fight)` when nothing is suggested, or when the key holds no spell in this fight. It gives a step the key is then set to
(`E.shown`, as any other) or one that's only shown (`E.stays`: the key does nothing, or has it already); `C.WantsUp` keeps the secure button up
for both. `Modules/Rotation/Reach.lua`, `ns.reach`: `R.Now()` = is the enemy you target in your weapon's reach: true, false, or nil when the game
won't say (`A.InRange` counts that as yes); `R.stand` in a test. The swing line goes by it (`SW.Can`, `SW.Look`).
What the spell choice worked out for buttons 2 to 4 holds for two and a half beats of `ns.calm` (`BB.Holds`): ask that, never "less than a second old".
Why no buff of yours is due though one is off has one answer, `BB.BuffWait()` (26.53.102: what it waits for, or that nobody has looked): the button's words
(`BB.NothingWords`), the buff cycle's line and `W.KeyWhy` all go by it or by the same rule.

(26.53.88) **How often what follows you looks** (`Modules/Calm.lua`, `ns.calm`): the spell choice, the buttons' plan and pictures, the cooldown row, the fight ring, the presses' keys and `Cast.lua`'s look take their pace from `ns.calm.Gap(pace, still)`, handed to
`ns.perf.SetOnUpdate` as `every`. Busy (`CA.BusyAt`: a fight, an enemy targeted, a cast of yours, the buttons being set up, or `CA.LINGER` s after an event in `CA.STIRS` / `CA.MINE`, a click on a window, or button 1 coming to show another step; `CA.AFTER` s after a
fight) each keeps its own pace; else all run once a second on one beat, so that they share one plan. A new job that follows the player takes a pace there; something new that changes what the buttons show without an event calls `ns.calm.Stir()`. Every other job that
only waits for something gives `SetOnUpdate` a pace too, never a count of its own inside an every-frame function.
(26.53.88) **One frame, one answer** (`Compat.lua`): `A.AuraAt(unit, i, filter)` (behind `A.Buff`, `A.Debuff` and the engine's `auraOn`) and `A.CooldownRaw` keep the game's answer until the frame is over or an event says it moved; `A.Form` makes no tables.

(26.53.85) **Ready before the pull** (`Modules/Rotation/PullReady.lua`, `ns.pullReady`): the layouts of the forms you aren't in (`S.FightDefault`, `FO.FormKeys`) are kept with everything they go by (`PY.Inputs`: known spells, the class's lists, Fight buttons,
presses taken by emergency heals, kept presses; and the spell the key locks to), and used at the pull only while all of it is the same, compared there by what it holds (`PY.Good`); else worked out on the spot (`S.WorkOut`). `PY.Make` readies them a form a
frame, out of fights: after a fight, a change of form, a new enemy targeted. Something new that a layout goes by belongs in `PY.Inputs`; every five minutes a fresh one is held against the kept one, and a difference is a Flow Problem ("ready for the pull").
**In the frame a fight begins in** only what must be on the buttons before the game locks them is done; writing down, checking and logging go through `ns.perf.Soon`. "--- turns" names each event's handlers by their longest run.

(26.53.62) **What's cast next** (`Modules/Rotation/SpellQueue.lua`, `ns.spellQueue`; docs/BUTTONS.md): `SQ.busy` is what runs (a cast, a channel, the
global cooldown), `SQ.press` the press waiting. Pure: `SQ.Reckon(busy, now, window)` (kept, too early or at once), `SQ.Open`, `SQ.GapAt`, `SQ.FaceFor`. The clicks are
read by hooks (`SQ.Hook`, `SQ.ReadPress`), your own bars by `SQ.OnBars`; `SQ.Tick` runs only while something does. `CE.Draw` (CastEdge.lua) paints the bar, blue by `SQ.Blue`
and `SQ.Gap`. A press's record is `ns.spellQueueLog` (`L.Keep`, `L.Verdict`, `L.Lines`; saved in `ns.db.spellQueue`, shared by your characters). A new button that casts goes in `SQ.BUTTONS`, or among the faces.

(26.53.272) **Flow Cast Bar** (`Modules/Rotation/CastBar.lua`, `ns.castBar`): your casts and channels, moved by `ns.castLine`. Its blue end is a second status bar under
the cast's: as long as the cast, filled with the window from its end, so the game works out its width and nothing hidden is compared; the line hangs from that fill. Pure: `FC.Length`
(the same moment as `SQ.Open`, held against it in a test). `SQ.Watched()` is true while the buttons or the bar want the queue followed; `SQ.Paint` hands the press to `FC.Next`, `SQ.Tick` a global
cooldown to `FC.Global`, and both draw the same icon (`SQ.NewMark`, `SQ.Dress`). The game's bar goes through `ns.fade` (key "cast bar") and comes back by the `fallBack` "cast bar", at the first error
(`Must`); its own fading away after a broken cast is an animation, kept at nothing by `ns.fade` (26.53.301, below at `ns.fade.Set`). `FC._driver` runs only while Flow's shows. `FC.Stale`: a bar the game left up from a cast long over is see-through when it's given back.
One choice, two places: your own frame's `cast` reads "own" while it's on (`C.Get`), and `C.Spec` draws none there. Not chosen: on for a developer's install, off on a release (`FC.First`).
**A whole batch** (26.53.290; `Modules/Crafting/CraftBar.lua`, `ns.craftBar`, CB, keeps the count and the time). Its icon is the thing made (26.53.295, `CB.Picture`: the batch's, else of the item `R.Makes(name)` finds by the recipe's name; none: the game's), of a single craft too. `FC.Holds()` (on, and "Whole batch" ticked): it's shown in Flow Cast Bar, name with
the count, the time for all of them ("1m 4s left", 26.53.303: `CB.Secs`, always with the word, since a cast's own seconds stand in the same place), the whole as a thin line (`CF.Whole`); else on Flow Crafting Bar, tied under the cast bar that shows (`ns.ties.FIRST`) until it's moved. `CB.Owned(spell)` says whether a cast
is one of the batch; `CB.Refresh()` puts the batch where it belongs after any choice, in the middle of one too. Between two, `FC.End` rests (`c.rest`) instead of letting go. Three ends, each alone enough: the batch's
own (`CB.IDLE`), the bar's (`FC.REST`), and a rest whose batch isn't running. Both bars have one look, `Modules/UI/CastFace.lua` (`ns.castFace`, CF: `New`, `Lay`, `Say`, `Secs`, `Whole`; `CF.Cut` shortens a name and never the count).
**Room for the time** (26.53.303): `CF.Secs` goes before `CF.Say`. A name with a count leaves the time the room of the widest one of its kind (`CF.WIDEST`, measured in the font chosen), so nothing moves as it counts; where even "Ch... 10/200" wouldn't fit beside it, a batch has smaller letters (`CF.Fit`).
How long one takes: the game's times for the cast; hidden, what its spell says (`CB.Usual`), and Flow's clock where that's half a second off (`CB.NEAR`). "--- cast bar" has the last batch: how many, how long one took and by whose word, and the first and last time left that stood on the screen (`CB.Seen`, `CB.Lines`).
**Its tab in Flow HUD** (26.53.292, `Modules/Rotation/CastPage.lua`, `ns.castPage`): the rows of `FC.MenuRows`, in cards, under a sample told from the time alone (`CP.Story`, pure: a spell, then a batch of three), drawn by `CF` and `FC.Dress` as the bars are.
No blue end while crafting: the next of a batch comes by itself, so there's no press of yours to time.
**No part for the latency**: the record ("--- spell queue", 7,777 presses) has the edge at the window's 0.4 s, and presses in the last 0.1 s no worse than the rest of it.

(26.52.115) **Icon and press** (docs/BUTTONS.md): `X.Truth(list, get, host, set)` and `X.Casts(b)` (ExtraButton.lua), `K.CastOf` / `K.Casts()` (CareKeys.lua) and
`FF.Casts(b)` read what a button casts from its attributes; paint from those, never from the plan. `FF.Follow` repaints in a fight, `FF.Forget` drops what was
remembered as written. An empty press's picture is `EP.Place(frame, empty)`. **Steady presses** (`Modules/Rotation/SteadyPress.lua`): `BP.SteadyCands(o)`,
`BP.SteadyHomes(cands, buttons)`, `BP.HomesPut` / `BP.HomesKeep` (pure), `BP.LayoutKey()` (kept on each pull as `rec.layout`), `PW.Strays(list, only)`.
`Au.HeldNow()`, `Au.combos`: the modifier keys the game says are down. (26.52.116) `ns.keyTrail` (KeyTrail.lua): `KT.Key`, `KT.Click`, `KT.Pressed`, `KT.Lines`.
(26.53.23) **Every key combination is a click of its own**: bind a button's key as `EP.ClickFor(key)` and its modifiers as `EP.SLOT[slot]` (`X.ClicksFor(key)` on buttons 3 and 4),
never as `LeftButton`; write what the plain key casts as `type` and `*type-flowkey` both; call `EP.BindRest()` after binding. `EP.SlotOf(click)` reads the name back.

(0.35.996) **The editor's rules** (`Situations.lua`, `ButtonPins.lua`): a choice is a spell, an item or `{ pick = true }` (follow Flow's pick);
`S.IdOf`, `S.Swap(tab, b, slot, pin)` and `P.Choose` (a swap), `S.MineOn` / `S.SetMine` (Flow's choices or yours, per mode), `P.Pinnable` is true
for every press, `P.PickByDefault` (button 1's key), `P.KeyStep(fight)` (the key's spell of yours: `Display.lua`, `Cast.lua`), `BP.PinsNow(cands, fight, keyStep)`.
`ButtonsSituations.lua`: `V.SitUsing`, `V.SitUse`, the strip's `use` button. See docs/BUTTONS.md, "Seeing and changing it".

(0.35.995) **A key by condition** (`ButtonPlan.lua`): `BP.KEY_ORDER`, `BP.KEY_WHEN_DUE`, `BP.ONLY_WHEN_DUE`, `BP.KeyOK(c, fight)`,
`BP.Afflicted`, `BP.DeadOf` / `BP.DeadNow`, `BP.NextOff`, `BP.KeyDefault`; `BP.Allocate` takes `fight` as its fifth argument and
says "default" for a key. `FO.PressKind` gives an opener no press; `FO.FormKeys` always hands the form handler a key. See
docs/BUTTONS.md, "A key: the first condition that's true, else its default".

(0.35.992) **One face for every press** is `Modules/Rotation/PressFace.lua` (`ns.pressFace`): `PF.PARTS` (picture, timer, sweep,
power, cast, sparks, swing, queue), `PF.Faces()` (every button's own picture and small icon, from `FM.HOSTS` and the `pressDeck`
registry), `PF.Ensure` / `PF.EnsureAll` (the parts a face lacks, made out of a fight; one still lacking is problem kind
"press"). `frame.faceSpell` is what a face shows (noted in `ns.PaintPower`); `CE.FacesFor` puts the cast bar on the faces
holding the spell being cast. The one mark is the sparks (`Fuse.lua`), placed by `FightMark.lua` (`FM.Now`, `FM.WillCast`,
`FM.FaceFor`, `FM.Paint`) on the fight spell to press next when it will cast; the 0.35.983 ring is gone and `Sheen.lua`'s
glint is off unless ticked. See docs/BUTTONS.md, "What a press looks like".
(26.53.315) `frame.faceId` is the spell or item a face stands for. **One spell, one picture**: `ns.shownOnce` (`ShownOnce.lua`): `SO.Doubles(cells, held, isYours)` (pure),
`SO.CellOf(id)` (the face that shows it), `EP.Twice(frame, b)` (its picture put away; `EP.Place` stays "nothing on it"). A new painter needs nothing but to end in `ns.PaintPower`.
**Eating and drinking**: `ns.meal` (`Meal.lua`): `M.Eating()`, `M.Drinking()`, `M.WorthNow()`; a test puts what it wants in `M.stand`. `E.EatingNow()` is either, `E.EatingFood()` the food alone.
**The count**: `ns.useCount` (`UseCount.lua`, saved per character in `ns.db.buttonUse`): fed by `Audit.lua`'s PreClick (`UC.Pressed`) and your casts.

(0.35.991) **The editor by situation** is `Modules/ButtonsSituations.lua`, an addition to `ns.buttonsView` (it keeps
`V.Fill` and `P.Changed` first and calls them): `V.sit` (the picked key, nil: follow), `V.SitKey`, `V.SitCell(b, slot)`
(read by `V.CellStep`, `V.FillCells`, `V.CellTip`, `V.CellClick`), `V.SitItems` / `V.CopyItems` / `V.ResetItems` (menus),
`V.SitCopy`, `V.SitReset`, `V.SetAll` / `V.FillAll` (the list under the window, a child of it). The tables are
`S.Table(key)` / `S.TableOf` (pure), castable-first is `S.Castable` / `S.CastableOf` / `S.CastableFirst`.

(0.35.988) **What each fight spell is for, and its press** are `ns.fightKinds` (`Modules/Rotation/FightKinds.lua`).
`FK.Of(spell)` gives its kind (registry `fightKind`, else its `spellRole`, else the game's text through
`FK.FromText`, else filler). `FK.Layout(order, buttons, kindOf, reserved)` places them: button 1's key is the
lock and its mate (`FO.MateOf`: the builder after the opener), its Shift and Alt the debuffs (`FK.LANES_TWO`),
button 2's key, Shift and Alt the finishers, the rare kinds (`FK.RARE`: escape, defensive, gap closer) on Ctrl
and Ctrl + Shift, the rest by `FK.RANK` on the easy presses. `FK.Keep(..., prev)` keeps each spell's press from
`ns.db.fightKeep[form]` (per character; saved by `FO.LayoutFor` out of a fight only), so one joining or leaving
moves no other; "Keep my fight presses where they are" (`ns.db.buttonsFightKeep`, on) turns that off. `FO.Now`
orders a form by its own list whether you prowl or not (stealth changes only the lock: the cause of 0.35.986's
re-deal); each candidate carries `c.cell` (`FO.CellOf`), placed first by BP.Allocate's order pass. `FK.Needs`
reads "Requires Bear Form" (or the spell's `spellRole` needs): `FO.Order` drops such a spell in another form,
`FO.FormBound` lists it in the diagnostics.

(26.53.313) **Which press of a Fight button is easy** is said in one place, FightOrder.lua: `FO.PLACES` (key, near, thumb,
more, far: easiest first) and `FO.PRESS`, the press each place is (Shift, Alt, Ctrl + Shift, Ctrl). The lanes, the rare
kinds (`FO.RARE_PLACES`), `FO.Cells` and the plan's own passes ask for a place; to move one, change `FO.PRESS` alone.
A button that also heals goes by `FO.PRESS_HEALS`: Shift and Alt are its heal's and your potion's, so its thumb place is
Ctrl. `ns.db.fightKeep` holds places ("1:thumb"); a press saved before ("1:ctrl") is read as the place it was then
(`FO.FromSaved`, `FO.WAS`), so each layout changes over once, at the next pull or look, with nothing to remember it by.
Knowingly left in the old order: buttons without Fight (`BP.SPLIT`), a buff or cure filling an empty press of a Fight button
(off Alt while another is free: Alt is the game's "cast on yourself" key), the class's own lists (`formKeys`, `C.FORM_SLOTS`:
presses only with the priority order off), and every list that is only the order icons and lines stand in (`BP.SLOTS`).

(0.35.983) **The fight's spells in priority order** are `ns.fightOrder` (`Modules/Rotation/FightOrder.lua`). One
order per form, best first: a class's `def.fightOrder` (a list or `function(engine, form, stealthed)`), else its
own presses for the form (`formKeys` / `fightKeys`: the key's, Ctrl's and Shift's lists in turn, then Alt's and
Ctrl + Shift's; `FO.FromEntry`) and its priority list's attacks; never its heals, buffs, cures or the rare
utilities (`FO.Skips`). `FO.Cells` lists the presses of the buttons with Fight in dealing order (every key, then
every Shift, Alt, Ctrl + Shift, Ctrl; a button that also heals keeps Shift and Alt) and `FO.Deal` fills them.
`FO.LockOf` is the key's spell for the fight (the class's `pullLock`, else Flow's pick when it's a fight spell,
else the first). In the plan the order is candidates of `from = "order"` (`c.order`, `c.lock`) placed by an
"order" pass of `BP.Allocate` before the homes (pins first, the lock on no other press); the class's own presses
for button 1 (`BP.ClassPresses`) step aside while it is on. `FO.FormKeys` hands `C.FormPlan` each form's dealt
row so a change of form mid-fight agrees. A class whose first rotation is off (`E.InUse`) still gets its order
(`FO.Def`), and `FO.KeyStep` / `FO.PullLock` fill button 1's key from it. `ns.db.buttonsFightOrder == false`
turns it off. **The ring** on the press to use next is `ns.fightMark` (`FightMark.lua`): `FM.Pick` over the
fight buttons' presses (button 1's read from its secure attributes) by `FO.Due` (known, usable, off its own
cooldown, your effect not on the target for more than `FO.DOT_LEFT`), or the rotation's pick when one is in use;
painted through `HeldRing.lua` (`frame.fightNext`, deck entries carry their button `b`) and an edge of Flow's own
round a big icon. **The pet** is `ns.petSend` (`PetSend.lua`, opt-in `ns.db.petSendOn`): Flow never sends a pet
itself (a protected action); with the tick and a pet out, button 1's plain key is bound (`Cast.lua C.PetCommand`,
a key command `MACRO Flow Pet` through `SetOverrideBindingMacro`) to a character macro written out of a fight
(`PS.Ensure`) for the key's spell. `PS.Judge` / `PS.Verdict` measure each pull's pet start (per character,
`ns.db.petSend.log`); the advisor `petSend` says it once when late. **Click-cast macros** are `ns.clickCheck` (`Modules/ClickCheck.lua`, 26.51.20): Flow reads the game's click bindings and never changes them ("What still casts an old rank", below); `CC.Sync` keeps one character macro per spell ("F Thorns", cast by name: the best rank) for `CC.MacroSpells` (the class definition's `heals`, `hots`, `dispels`, `groupBuffs`, its rotation's `kind = "buff"` rules with a range, `def.rez` and `ns.actions.RES_SPELLS`), best first while room lasts (`CC.MacroPlan`, `CC.Room`), out of a fight (`CC.InCombat`), debounced after login and spell changes (`CC.Schedule`); a macro already right is never written, and one the player deleted stays deleted (per character, `ns.db.clickMacros.made` / `.told`). `ns.db.clickMacrosAuto == false` turns it off; the game's side is `CC.GameIO()`, which tests replace. **First-time set-up** (`ButtonsView.lua`
`V.CHOICES`, one per count up to `J.MAX`; `V.GuideDone`): once done every picked button shows until the first
fight ends (`ButtonPreview.lua PV.SetFresh` / `PV.Fresh`) and `V.FirstKeyWords` says what button 1's key casts.

1. Create `Classes/<Class>/` with:
   - `Data.lua`: `ns:Register("class", "<TOKEN>", {...})` with specs, levelling recommendation,
     stat weights per role, weapon speed preference, armor/weapon proficiency.
   - `Spells.lua`: `ns:Register("classSpells", "<TOKEN>", {...})`.
   - `Rotation.lua`: `ns:Register("rotation", "<TOKEN>", {...})`.
2. List the files in `Flow.toc` under "Classes".

The other seven classes (0.35.891 to 0.35.893, pull requests 56 to 58) have first guesses in shared files
instead of folders: `Classes/ClassData.lua` (class data, `untested = true`: `/flow spec` says "not checked
in game yet"), `Classes/ClassSpells.lua` (trainer spells; the trainer's own list wins as for every class)
and `Classes/Others/Rotations.lua` (rotations, `untested = true`). A rotation marked `untested` is used only
when the player turns on "A first rotation for your class" (Easy keys; `ns.rotation.InUse`, read by
`E:Definition`), and each of its suggestions says it isn't checked in game. When a class gets a folder of
its own, read from the game, drop its entries there.

**Roles** (`Modules/Roles.lua`, `ns.roles`, 26.53.179): the one list, with each role's name, colour and set words (`R.DEF`); never write
`{ "dps", "heal", "tank" }` again. Three roles are every class's. The fourth, `caster`, is the second kind of damage of a class whose two wear
different gear: druid (Balance) and shaman (Elemental). A class has it when its class data has `specs.caster` and `weights.caster`; the other
seven have one kind of damage each (Shadow is the priest's; Arms and Fury wear the same), so their `dps` is it.
Which list to loop over: `R.LIST` to look something up by role (`G.ROLES` is the same); `R.Now()` for what's scored now (a role left out has no
score and no gain: nil, not 0); `R.Mine()` for choices (ticks, "Your role", words after a command); `K.CountRoles()` (Gear/KeepSets.lua) for marks and words about gear, `R.Shown(role)` to ask of the fourth alone;
`R.Specs()` / `R.InDungeon(specs)` for the dungeon pages. The fourth is scored when you play it, ticked "Keep set for" it or named a set for it, and
shown and kept only when you play or ticked it (`K.Kept`: never ticked means no, where the other three go by the old switch).
`R.IsDamage(role)` is the one answer to "is it damage?", and `ns:FightRole()` the role a fight, its records and a group go by (`dps` for both).
`ns:LevelingRole()` tells them apart: gear, food, hand-ins. Talents: `ns.TREE_LEAST` has the points a tree needs before it says anything, for Flow's
own druid build begins with five in Balance. A self-test starts with three roles (testAside).

**Spec icons** (`Modules/SpecIcons.lua`, 0.35.982): `ns:RoleIconPath(role)` (and so `ns:RoleIcon`, the
upgrade marks of `Gear/SpecBadge.lua`, tooltips, Flow Boss Drops' Upgrade column and spec ticks, gear set
icons) asks `ns.specIcons.Path`: the game's spec or talent tree icon whose name is in the spec's name
(`GetSpecializationInfoForClassID`, else `GetTalentTabInfo`; skipped when two roles share one tree), then the
spec's `icon` in the class data, then `ns.SPEC_ICON_BUILTIN[class][role]` (`Classes/ClassData.lua`), then
`ns.ROLE_ICON_FALLBACK[role]`. Kept per class after `PLAYER_ENTERING_WORLD`; the diagnostics' "spec icons"
says which source each role's came from.

The TOC listing is the only shared file a new class touches. WoW loads only the files the
TOC lists, so that one line is unavoidable.

## How the pieces connect

```
Tracker (damage taken, target TTD, heal sizes)        FightTypes (boss/aoe/elite/normal)
        \                                                   |
         Rotation Engine --- picks next spell <-------------+
            | E.current                                      |
            v                                                v
         Display (icon + button glow)              Profiler (records fights via probes,
                                                    compares best vs worst, learns "bias")
                                                            |
            Engine uses bias to order `adaptive` rules <----+
                                                            |
Advisor <--- trainer data, class spells, bags, skills, talents, profiler insights
```

### How the route is built (two layers)

1. **Which step next** (`Modules/Nav/Planner.lua`). Places are the steps: each objective, hand-in,
   quest to pick up and errand is one, with the spots it can be done at. Between two steps there is
   one cost, in running yards: the least of the straight line, a trip you've made (`Legs.lua`), the
   travel graph of layer 2 (`T.PlanCost`: flights and travel spells), a travel spell, a ride, and the
   walk round by a gate. Order rules are `deps` / `softDeps` / `blockedBy`. The search takes the 30
   nearest steps, builds an order by nearest-first, then improves the first 14 by moving and
   reversing stretches. It does not try every order.
   Before the search, `Modules/Nav/Overlap.lua` puts a quest to pick up before a step of yours
   when the quest's own objectives lie among that step's spots and its giver is within `O.GIVER`
   yards: the step gets the pickup as an order-only dep (`softDeps`) and the pickup `keep`.
   `Modules/Nav/Escorts.lua` (0.35.860) then puts an escort (a pickup WhoGives.lua marked
   `escortQuest`, or an escort step of your log) before every step of your log whose spots lie
   within `ES.RADIUS` yards of its path (`ES.PathOf`: its NPC's waypoints, else a line from the giver
   to the event's spot), the same way (`softDeps`, `keep`), unless the game has said it's timed
   (`ns.db.quests.timed`, read at `QUEST_ACCEPTED`). Every Accept step names its giver and every
   hand-in who takes it as it's gathered (`Modules/Quests/WhoGives.lua`, `WG.Name` in `gatherFrom`): the person
   first and the quest's name in quotes (0.35.944, `WG.Named` / `WG.Say`: `Sovik: accept "Chief Engineer Scooty"`,
   nobody known `Accept: "Chief Engineer Scooty"`; the step's key and kind say what it is, never its words).
   A giver who walks a path (0.35.867, `WG.OfferPlace`): the step goes where they were seen to offer it
   (`ns.db.facts.givers`, shared as `G` lines), else where their path starts: always for an escort's giver
   (0.35.868: the path is the escort; they offer it there once walked back and reset), for any other once a
   talk out on the path showed no quests (`quests.giverTalk` keeps where you stood); along the path otherwise.
   "Another player's escort" is said only with evidence (`WG.Busy`), and a giver's empty greeting names
   what the quest data says you lack (`Q:WhyNot(q, slack, true)`, `Q.WhyText`).
   An escort's pickup is held, solo, until you're within `EF.MARGIN` of the strongest enemy that attacked it
   (nothing known: the Quest levels setting, as any quest; 0.35.870) (`Modules/Quests/EscortFoes.lua`, 0.35.869: `ns.db.facts.escortFoes`, read from the nameplates in
   a fight while an escort is in your log, shared as `A` lines).
   NPCs who walk the same path (`WG.PathKey`, `WG.Companions`: a caravan's givers) are named on each other's
   steps with their quests (`WG.CompanionLine`, 0.35.870); a quest window offering a quest the route leaves
   says so on its line, naming the route's Accept step (`AT.LeftWords`, `AT.StepWords`; in chat with the bar off, `AT.WrongWords`).
   At a path's start, `WG.AwayCheck` waits `WG.WAIT_SECS` for the giver, then holds the step `WG.AWAY_SECS`
   (`quests.giverAway`, per character) until they're seen (mouseover, target, nameplate) (0.35.872).
   On the way, the arrow leads along the giver's path when it's within `WG.LEAD_DETOUR` of the straight line
   (`g.leadPath`, `WG.LeadPoint`, `WG.LeadFor` from Nav.lua's steer, 0.35.873).
   The path's ends (`Modules/Quests/GiverEnds.lua`, 26.51.7): every giver's start on the path (`WG.Companions`), or
   the start and the path's farthest point, each named by its side (`GE.Ends`, `GE.Side`); an end reaches
   `GE.END_SHARE` of the distance between them. A step at its giver's end says which (`g.walkSide`), and a sighting
   or talk of anyone in the group (`WG.watch` takes them all) elsewhere in the last `GE.HERE_SECS` puts
   `GE.WrongEndLine` first on its card. Sightings and talks at an end are visits (`ns.db.facts.walkers`, by the
   group's lowest NPC id; a new GUID for the same NPC is a reset): two at one end make a lap, one at each end half
   of one, and `GE.Next` says when they're next at the step's end; the laps are shared as `W` lines. An escort
   one level past the Quest levels limit on the same path as one on the route joins it (`GE.CycleMates`), and
   `GE.OneTrip` tells both steps to go in one trip.
   What was seen of a walking giver (`Modules/Quests/WalkerLog.lua`, 26.51.26): every contact (a sighting, a talk, a
   quest taken from them) into `quests.walkLog` (per character; by walking group, `WL.KEEP` contacts, `WL.GROUPS` groups),
   with the game's speed for the unit and, merged within `WL.MERGE_SECS`, its first and last spot. `WL.Way` (heading),
   `WL.OfferSpot`, `WL.Passes`/`WL.Times` (back the other way, round the same way: the quickest seen) and `WL.OneWay`
   feed `WL.Say`, the step's lines (`WG.Decorate`); once a time is seen `GE.Next`'s guess is left off. Escorts in your log
   are watched (`quests.escortRun`); a failure is kept with why (`quests.escortFail`, `WL.FailWhy`) and its step says
   where it's offered again (`WL.DecorateFailed`, from Goals.lua). The time back and the way are shared on the `W` line.
   `Modules/Nav/Areas.lua` then sorts the log's objective steps into groups by place (`goal.areaGroup`);
   after the search `P.Together` pulls each group's steps together where every dep still holds.
   What's shown folds further (0.35.861): a group's kill and collect steps (`AR.Foldable`) are one
   row of the Flow Tracker, the Flow Router and the map's labels (`AR.FoldOf(plan)`: rows, `leadOf`,
   `rowOf`, `members`); the plan itself keeps a step per objective.
   A collect objective whose item drops from mobs is worded by `Q.DropperText` (`Modules/Quests/DropperText.lua`,
   0.35.984): `Kill <mob> (<rank>) for <item> n/m`, the one or two best droppers (`mobs[i].rate`), rank from
   Questie's `npc.rank` (`Q.RankWord`); `goal.roams` (`Q.Roams`) marks one named mob at 2 to `Q.ROAM_MAX` places.
   The arrow, the minimap dot (`N.DotPoint`) and the world map's pin and patch all take a step's spot from
   `N.LeadSpot(s)`: the route's spot, or the spot of the next group AreaHop.lua sends the arrow to
   (`H.cur.point`, `H.SpotOf`). Diagnostics "--- area spots" (`H.SpotLines`, `H.SpotRows`).
   `Modules/Nav/MobSpots.lua` (0.35.986, `ns.mobSpots`) draws every spot of a one-mob area step
   (`MS.MobOf`: `goal.mobIds` of one) for step 1 and the step you point at: `MS.Pins` (lead, spot, been:
   `H.Been`, AreaHop's worked groups), the mob's Questie `waypoints` as paths in the data's order
   (`MS.Paths`, `MS.Legs`, a loop when its ends are within `MS.LOOP_YARDS`, `MS.Chevron` for the way it
   walks). The region round them is the step's area (`AreaShapes.lua`), not drawn here. The world map calls `MS.MapBegin`,
   `MS.Map`, `MS.MapEnd` (its own pin pool on the map's host frame, the map's own `line`); the minimap
   `MS.MiniBegin`, `MS.Mini`, `MS.MiniEnd` (clipped by `MS.ClipCircle`). AreaHop's tick asks
   `MS.Patrol` first: near a path the arrow goes to `MS.Nearest`'s point. Tooltip: registry
   `stepNote` "mobSpots" (`MS.Line`); diagnostics lines `MS.DiagLines`; `/flow mob <npc id>`.
2. **How to get to that step** (`Modules/Nav/Transit.lua`, 0.35.422 and 0.35.424). One leg is a
   small graph of its own. Places: you, the step, every flight master you know, the inn your
   hearthstone is set to, where each travel spell you know lands. Ways, each costing its seconds:
   walks, flights, your hearthstone (you to your inn, when the game says it's ready), a travel
   spell (from anywhere to where it lands). Dijkstra's algorithm (`T.Shortest`) gives the quickest
   way, so "hearthstone, then fly" is found when that's it. **The speed** (26.53.26, `Modules/Nav/TripSpeed.lua`): whatever weighs
   one way against another asks `N.TripSpeed()`, your yards over your seconds on long walks (`N.TRIP_LONG` yards without a stop, outdoors, out of
   a fight; the last `N.TRIP_KEEP` yards or so; per character, `ns.db.nav.tripSpeed`; a run until then), never `N.TravelSpeed()`, the last speed
   seen, which is only for the time shown. **Two flights about as quick** (26.53.25): the one chosen for a step's
   spot (`T.stays`, not saved; a `testAside`) stays unless another way saves more than `T.CLOSE` of it (`T.Plan`'s `stay`); the runner-up
   (`T.OtherFlight`: the quickest way with another landing) is in `T.lastBest.other` and named with its time in the log. A way that starts with a flight sends
   the arrow to the flight master (`N.fly`); one that starts with a cast is said on the arrow's
   line (`N.jump`), and Flow never casts for you. A flight or travel spell has to take under
   `T.SAVES` of the walk; a way with the hearthstone in it has to save `T.HEARTH_SAVE` seconds.
   Layer 1 prices each trip between two steps over the same places (`T.PlanCost`: all pairs of
   places solved once a plan, each step's nearest `T.NEAR` places tried), without the hearthstone:
   it's one use an hour and the planner prices each trip on its own. Boats and zeppelins are steps
   of their own (`Crossings.lua`); the rides out of Moonglade are `Rides.lua`, and since 0.35.960 a way of the arrow's graph too (`T.Carries`, `T.CarryWays`, kind `carry`: "cast, talk to Bunthen Plainswind, then fly"), not yet of the planner's (`T.Hubs`), which prices them through `C.Onward` and `R.Way`. `/flow transit`
   prints the leg. **The walk** (26.51.25) is one measure everywhere, `ns.gates.Measure(via, straight)`
   (`Modules/Nav/Gates.lua`): through the ways between maps you've crossed, as many maps as lie between
   (`G.Graph`: a node per way crossed in one direction, all shortest walks worked out once a set of ways;
   `G.Chain`, `G.Route`, `G.Via` -> `{ points, yards, through }`), the long way round (`G.UnknownWalk`) when
   two zones you've walked out of are joined by no way you've crossed, else the straight line. `G.Walk(a, b)`
   gives it for two spots; the arrow (`N.GateWalk`), walk or fly (`T.OnFoot` for the legs, `G.OpenWalk`), the
   hearthstone (`H:Saves`, `N.WalkYards`), the Moonglade ride (`R.Way`) and the planner (`G.PlanWalk`) all use
   it. **How long the walk is** (26.53.25, `Modules/Nav/TrailWalk.lua`, `ns.trailWalk`): each leg of a way (a spot to a gate, gate to
   gate, a flight master on to a spot) is the shortest way along the ground you've walked where your trails join its ends
   (`TW.LegOf`; within `TW.NEAR` of a trail), part trail and part straight line where the gap is under `TW.PART`, else the straight line. `via.how`
   says which ("trail", "part", "lines"; `G.HowWords`). The ground is the raw walks (`Walks.lua`) and the network together (`TW.Net`: the network
   forgets roads, the walks don't), one way down a drop unless that very stretch was once walked up. A trail counts for at most
   `TW.WIND` times the line and `TW.WIND_ADD` yards. Nothing is searched when a walk is asked for: the yards from every gate and
   flight master to every `TW.ANCHOR` yards of trail are worked out by a job in slices of `TW.MS` ms a frame (`TW.Slice`; never in a fight),
   `TW.FIRST` seconds after login and again when a gate or flight master is learned or you've walked `TW.AGAIN_POINTS` more points
   (`TW.Stale`); until then it's gate to gate in straight lines. A flight master is measured like a gate, so a flight's landing is too (`G.FromLanding`, also in one zone); two other spots
   in one zone stay the straight line. **A gate set aside** (`TW.Aside`): a spot where only the map's name changes. The rule is where your trails lead,
   not whether it's indoors: into that zone they go on only back by another gate of the zone you came from, within `TW.BY` yards, and
   it hides at least `TW.BACK` yards. A real tunnel or pass has trails going on from its far side; no trail from it is no evidence,
   and it counts. Set aside, its legs into that zone are the trail's yards or the line and the way round (`TW.AsideYards`); it's worked out
   again each time, never saved or deleted. `/flow gates` lists them. **A walled city with no lift or gate learned** (26.52.50): `G.CityWalked(city, into)` asks your trail network whether it
   joins the city's flight master to ground outside the city's map, one way or the other (`G.TrailOut`, respecting `Drops.lua`;
   the answer is kept until the network changes). Then `via.walked` is set, the walk is the straight line and `G.CITY_EXIT`
   instead of the guess, and the arrow follows the trail whatever its length (`N.mustTrail`, `N.TrailToAny`).
   A spot with only world yards is placed on its zone by `N.SpotMap`. The planner's walks
   to and from flight masters (`T.PlanCost`) go by the same ways since 26.52.66 (straight before, so a
   flight out of a camp over the hills was priced below a stop in it). A flight's seconds (`N.FlightSeconds`) are what it took last time, else its
   yards along the stops the game flies (`Modules/Nav/FlightNet.lua`, 0.35.625: read from each
   flight map you open, `ns.db.flightRoutes` per character and `ns.db.flightHops` for the account),
   at the speed your flights have gone. The world map draws the same routes (`MapFlights.lua`).
   **Which flights there are** (0.35.943, `FN.Shown` / `FN.CanFly`, asked by `N.FlightSeconds`): a
   flight between two flight paths of yours is planned only where the game has shown it. In order:
   a route a flight map gave between them (at either end): yes; a flight map read whole at one end
   since you last learned a flight path (`ns.db.flightRead[from] = { at, known, routes, bad }`,
   `FN.Fresh`) with no route to the other: no; a chain of connections the game drew
   (`flightHops`) through flight paths you have, none of them unconfirmed (`FN.Doubt`, 0.35.958: its route's starts and ends didn't join up, or flown it took far longer than a straight flight; `ns.db.flightHopSeen`): yes; a flight you've flown (`flightTimes`): yes;
   the game has shown anything at either end and none of those: no (it costs the walk); nothing
   read at either end (data from before 0.35.824): the old guess, flight paths of yours each
   within `N.HOP` yards (`N.FlightJoined`). The flight map's own mark for a place
   (`Enum.FlightPathState`, kept in `ns.db.flightReach`) is **not** asked: on Forever "reachable"
   means "this flight path is yours", not "you can fly there from here" (a Horde druid's
   Moonglade, with neither Everlook nor Bloodvenom Post learned, was marked reachable on every
   flight map while no map had a route to it). The diagnostics' "flight routes" count the pairs
   by rule and name the flight paths nothing joins (`FN.Alone`).

### What the route's name promises

The name on the route (Auto, Shortest, Custom route) tells the player who decided its order. It must always be true.

- **Auto and Shortest are Flow's own answers.** The same steps, place and settings give the same route, and the step you're
  already on your way to stays first. *Why:* a name that isn't true makes the player doubt the whole route, and nobody can check
  or fix an order that a forgotten click has bent.
- **No click reorders one while it keeps that name.** Ticking zones and kinds or hiding a step changes what there is to plan,
  not who plans it. Putting a step first is the player's order, so the route says Custom route from that click on. *Why:* it's
  their route now; it should say so, and say how to undo it.
- **A click adds and keeps the rest.** The ^ and every "Do this first" put the step at the top and everything else stays
  after it; on a custom route the same entry reads "Add to my custom route" and joins it. *Why:* "add" must not throw things away.
- **"Only this quest" makes one thing the whole route, and what was waits behind it** (26.53.214): a custom route like any other, in its
  words and its orange, and "x back" gives the earlier one back whole. Ctrl on anything that adds is the same entry. *Why:* it was two
  things, and one of them cleared a custom route for good. Starting over is useful, but nobody should lose a route to a click.
- **When the player's change is done, or undone, the usual order comes back**, with nothing held over from it. *Why:* they asked
  for one thing first, not for a new way to travel.

**In the code:** `F.State()` (`Modules/Nav/Focus.lua`) is the one place that says which kind it is: `"first"`, `"lines"` or nil (exactly
what the order or the mode gives). Ask it, never the saved fields. Anything new that lets the player reorder the route goes through
`N.CustomAdd` (`Nav.lua`), so it gets the name, the bar and the way back with it. Clicks and undoing are told under `Modules/Nav/Focus.lua` below.

**The tests that guard it:** "up arrow: ..." in `Modules/Tests/UpArrow.lua` (the state after each click, several clicks, done and undone) and
"custom route: a click keeps what's on the route ..." and "click: every Do this first ..." in `Modules/Tests/CustomAdd.lua`, "only this quest: ..." in `OnlyQuest.lua`,
"step menu: a quest's entries and their order ..." in `StepMenu.lua` beside it.

### Route weights

The planner (`Modules/Nav/Planner.lua`) minimises sum(distance x weight). A step's weight is
set when the route is collected: by the step itself (`navGoal`) and by the route objective
(`routeObjective`, `Modules/Nav/XpValue.lua`). `Modules/Nav/NearFirst.lua` adds a weight that
depends on where you stand, so it is applied on every plan, not at collect (`goal.farMul`): steps beyond
300 yd get up to 3x heavier, milestones are left alone. The leg back from a far step counts as far as the
leg out (`weightOf`, 26.52.95): only the legs out did, so going far first and coming back looked cheap. `/flow nearfirst on|off`. Not on the
"Shortest" objective (or with low-level quests ticked, which plans by distance): that stays the
shortest path.

### Fixed and spread-out steps

`Modules/Nav/Spread.lua` (`ns.spread`, 26.52.95): a step is **spread** by how its spots lie (`SP.Shape`): 500 yd or
more across and no one place (120 yd round a spot) with half of them. Anything else is **fixed**, and so is one
mob to find (`need` 1, `goal.roams`), however many places it was seen. No list of quests, no count of spots.

- `P:Plan` calls `SP.Take` after the cut: a spread step with fixed work in its field (a fixed step within 300 yd of one of
  its spots, not near its hand-in, not optional, not one that needs it, not for after this zone) is taken out of the
  order, and what needs it gets those fixed steps in `goal.deps` for the length of the plan (`SP.Undo`).
- After the order is final `SP.Place` puts it back behind them, at the spot that costs least: the detour, plus the walk
  between the mobs still needed (`SP.Left`: mobs within 50 yd of the way times the chance of a drop from `KillCost.lua`;
  `SP.Walk`: how thick they stand there). The entry has `s.along`, the plan `plan.along[key]`: left, got, rest,
  waits, after, detour. `plan.spreads` are the spread ones the arrow does lead to (their groups ordered by `SP.Groups`).
- Only your pick, a preview or a trip you spent something on puts a spread step first while it goes along: a hold
  (`arrived`, `settling`, `frozen`, `flight step`: `opts.by`) is set aside (`P.firstRefused`), as is keeping it first (`P.keepWhy.code` "along").
- `ns.spread.Note(plan)` after the route's own plan; `ns.spread.IsAlong(key)` is what the rest asks: `RW.Arrived` lets go of it,
  `RW.CheckPromise` and `LP.Weighed` don't count turning from it, `N:FormatStop` words its row, `AR.Fold` leaves it
  out of an area's row, `RT.AlongRows` puts it under the next step. `N.alongGoals` (optional crafting materials) is the
  other kind of "along the way": never on the route at all.
- It replaced a weight for 20 spots or more (0.35.233), `P.CertainFirst` (0.35.437) and near-first's 1.5x for item drops.
- The export says `spread` on a goal, `along` and `after` on the plan's row; `tools\route-check.ps1` keeps the same rule.
- The diagnostics' "--- route settling" has a line for each. Tests: `Modules/Tests/Spread.lua`.

### "On your way": where they're listed

`Modules/Nav/OnYourWay.lua` (`ns.onYourWay`, 26.53.37) is the one list both windows show under "On your way", so they can't differ: `OW.List(plan)` is the spread steps
taken along, then the groups of rare drops; `OW.Row` words a row (no "On the way:": the heading says it; `SP.What`, `RD.What`), `OW.Cut` keeps `OW.FEW` and counts the rest.

- `OW.Here(goal)`: only what has a spot in your zone or near you stands there. A step done in passing in another zone stays among that zone's steps, with "On the way:" before it.
- The Flow Router (`M.WayRows`, `M.FillWayRow`, a place in `M.HeadLayout`): the heading, the profession tabs, the steps, over the numbered list. `OW.Is(s, i)` leaves them out of that list; the
  numbers are the plan's own, so one is missing where such a step was. The plan, the export and "why it's here" don't know of any of this.
- The Flow Tracker (`RT.Places`, `RT.WayEntry`): the heading, `RT.WAYS` of them, the professions' line (`OW.Prof`: `OW.Kinds` puts what you need or raises a skill first, near you before the zone's).
- In both the section stands in one light panel under its heading (`ns.ui.Drawer`, 26.53.167): `M.PaintWay` from `head.way` to `head.foot`, `RT.PaintWay` from `head` to `tail`. In the Flow Router the heading is a
  bar you click (`M.WAY_HEAD`), and the rows' chevron points down (`M.MakeHandle(parent, size, true)`, `go.down`): a click puts the step at the top of the steps under it.
- `goal.points` of a group is empty: `OW.Placed(goal, map)` gives a stand-in with the places of its parts on one map, which the map draws. The tooltip's "most of them" line is the `stepNote` "thickest" (`OW.Thickest`).
- (26.53.172) A goal with `inPassing` (fishing where you are) is listed there too (`OW.Groups`). `OW.Settle` makes it `along` while anything that isn't optional is left,
  and a step like any other after that, or once you put it first yourself.
- Tests: `Modules/Tests/OnYourWay.lua`, `Modules/Tests/FishAim.lua`.

### Quests a hand-in opens

`Modules/Nav/LookAhead.lua` (`ns.lookAhead`, 26.52.114). The planner orders the steps there are; this lets one of them wait for a
hand-in whose next quest is done in the same place.

- **What opens** (`LA.Open`): `Q.NextOf` and every quest that asks for this one first (`ns.questPurpose.Follows`), one part ahead, judged by
  `LA.Judge` inside `Q:AsIfHandedIn(id, fn)` (done and out of the log while `fn` runs). It asks the rules there are, never copies:
  `Q:WhyNot`, `L.Hold`, `ns.quests.PickupRules(just)` (`Goals.lua`: the pickups' own ticks and limits), `RM.Ask("refuses")`, the custom route, rivals, zones,
  `N.CityRiders`, skipped steps, and `ns.quests.QuestGoals` for its steps (a blocked one: not counted). `nav.collect` calls `LA.Look(goals)`; the work is done on later
  frames, a hand-in each, and kept in `LA.books` until `LA.Stamp()` (level, log, ticks, zones, hidden, mode) is another.
- **Weighing** (`LA.Weigh`, after the route's own plan: `opts.main`): for each hand-in with a counted quest that shares a place with a step of yours
  (`LA.Shares`: half of either's spots within 200 yd), `LA.Trips` builds both trips from the plan, `LA.Costs` prices the legs they don't share with `P._Far`, and
  `LA.Verdict` decides: the hand-in first may be `LA.MORE` (250) yards and `LA.FRAC` (10%) longer. Four at most a plan.
- **A wait** is `nav.lookWaits[step] = { h, q, have, at }` (per character, so a reload keeps it). `LA.Put` makes it `goal.deps` + `goal.softDeps` + `goal.behind` before the
  planner runs and `LA.Undo` takes it off after. When the waiting step was first the route is planned again at once, else at the next plan.
  `goal.behind` tells `Spread.lua` that a step done on the way isn't held up by it, only what's left of it afterwards.
- **Let go** (`LA.Check`, `LA.refused`): you started on it, picked it, the quest no longer counts, the guess was wrong, or its trip is twice the margin longer
  for `LA.SETTLE` plans. A step you're heading for (`opts.keep`) has to pass `P.KeepFirst` and settle before it waits.
- **The expected quest is never a step**: it's in `LA.books` and the two trips only. Nothing the planner returns, the map, the arrow or the export reads has it.
- The stepNote `lookAhead`, "--- look ahead" in the diagnostics (what each hand-in opens, counted or why not, both trips in yards, right and wrong guesses),
  "look ahead: ..." in `/flow perf`. Tests: `Modules/Tests/LookAhead.lua`.

### Steps among elites

`Modules/Nav/EliteAreas.lua` (`ns.eliteAreas`, 26.52.127). `Goals.lua` holds a step that asks for an elite's death; this judges the steps with no mob of
their own (`EA.Counts`: things, places, people, pickups, hand-ins) by who lives round their spots.

- **The rule** (`EA.Judge`): hostile mobs within `EA.NEAR` (60) yd, at least `EA.LEAST` (4) elite of `EA.KINDS` (2) kinds, and `EA.SHARE` (half) of all. Measured on every quest
  spot of the quest data. `EA.Lives` leaves out who isn't at home there: mobs in more than `EA.ZONES` zones, NPCs with a job, no level; hostility is `ns.mobSides.EnemyOf`'s template.
  `EA.Step`: the easiest spot decides. No heights: a dungeon's doorstep on your route (`EA.DOOR`) is never held.
- **Where the mobs come from**: `S:Scan()` (Services.lua) offers each NPC to `EA.Offer` (IDs by zone only). A zone is laid out when a step there needs it (`EA.Lay` in `EA.Work`, `EA.SLICE_MS` a
  frame, never in a fight), each spot counted once (`EA.facts`), and those among elites kept over a reload (`nav.eliteSpots`). Hostile mobs you meet that the data lacks, or has as
  ordinary, are kept in `nav.eliteMet`.
- **On the route**: `N:Collect` calls `EA.Apply(list)` before `N.ResolveNeeds`. `EA.Dress` works on a copy: " (elites)", `goal.amongElites`, its tooltip lines; alone and with `Q.HoldHard()` also
  `heldAt`, `heldWhy = "elites"`, `blockedBy`, so what depends on it says why. `goal.canPick`: its menu entry isn't grey, and a picked step (`EA.Picked`) isn't held. A step you've
  been on for `EA.STAY_SECS` and stand at (`EA.STAY_YARDS`) isn't taken away.
- **Deaths** (`Modules/Nav/EliteDeaths.lua`, `ns.eliteDeaths`, 26.53.299): `ED.Died` (from Engine.lua's death record) keeps `nav.eliteDeaths[step]` per character. `ED.Holds` is the rule, asked
  each time the steps are gathered, so a saved death is judged by today's: at the level you died at, `ED.TWICE` deaths within `ED.SITTING` where you're `Q.ELITE_SOLO_ABOVE` above its
  highest mob (`ED.Top`), one below that. `heldWhy = "died"`, `heldTo` the words; the whole quest waits (`Q.HoldTogether`).
  What ends it for the quest at that level (`ED.Lift`, the record's `kept`): fighting its mobs there (`ED.Watch`, once a second), its count going up (`ED.Begin`; not in a group, nor by the fight you died in), a pick, or
  "Keep it on my route" (`ED.MenuItem` in StepMenu.lua, the link in chat). `ED.Tell` says it once. A hold that takes the step you were at is a broken promise of theme `held`
  (`N.NoteFirst`'s `old.held`); a death's is counted but isn't on the problems list. Tests: `Modules/Tests/EliteDeaths.lua`.
- `EA.Look`, once a second, says "Elites ahead" (`EA.WarnNow`). "--- elite areas" in the diagnostics, "route: elites round your steps" in `/flow perf`. Tests: `Modules/Tests/EliteAreas.lua`.

Steps that stand together (within `P.RUN_YARDS`) also move together when the planner polishes an order (`moveRun`).

### What an objective has you do to its creature

`QG.Deed` (`Modules/Quests/QuestGivers.lua`, 26.53.20, pure): `kill`, `talk` or `use`. The quest data files everyone an objective is about as `Type = "monster"`. What tells them apart is the objective's own mark (`od.Icon`, `QG.ICON`), never `friendlyToFaction`: half the
other side's mobs are filed friendly.

- `talk` (5) is always talk. Another mark, or none: talk when the log's or the quest's words say "speak with", "listen to" and the like of that creature. No mark, or `slay`: a kill. `event` (3), `interact` (17), `object` (4): `use`, unless the log says "slain" (the client's own word,
  `QG.SlainWord`) or the quest says to kill it: a few kills carry the wrong mark. Checked over the whole quest data: every objective with no mark stayed a kill.
- In `questGoals` a talk is kind `talk`: no `mobIds`, no `droppers`, never `elite` or `hard`, and an `area` only when several are asked for. Flow Look takes it for a person (`E.Spec`). A `use` is never `elite`. `L.SelectedSpec` takes kills only. Tests: `Modules/Tests/TalkSteps.lua`.

### What has to be done first

`Modules/Quests/HowTo.lua` (`ns.howTo`, 26.53.38). The quest data has an instruction for some quests (`SpecialObjectives`: a sentence, a mark, the things or people it's done at, and an
objective's number, 0 for the quest as a whole). A wrapper round `questGoals` (Goals.lua) hands each of your quests' steps to `H.Apply`, so every window shows the result without knowing of it.

- **The words** (pure): `H.Lead` makes a row's words of the sentence ("Use a Fresh Carcass." with the place added), or nil when it only names a thing, is longer than `H.LEAD_MAX` or can't stand alone; `H.Row` adds
  what comes after it. What doesn't fit is a "How:" line in `details`. With no instruction, the item's own "Use:" text (`H.FromUse`), only where it says a place.
- **`goal.how`** = `{ text, done, comes, needs }`. While it isn't done `goal.points` is the place of the instruction, and the step isn't folded into an area's row (Areas.lua).
- **`comes`** (`H.Comes`, pure): "comes" when the mob has no place in the data, or one or two within `H.NEAR_YARDS` of where it's done; "behind" for a cage or a door. Mobs seen all over get no such line.
- **Done** (`H.IsDone`): the item's spell cast, the thing opened, the person talked to or the mob seen alive; kept per character in `ns.db.quests.howDid[quest][instruction]` for `H.COMES_SECS` when it brings a mob, else
  `H.DONE_SECS`. An objective of several is never done but by its count.
- **The thing's tooltip**: `H.ThingLines(name)`, from `H.live` (your quests' instructions still to do). It goes by the name in the tooltip's first line.
- `quest:item` (Actions.lua) marks its suggestion `here` while you stand where the item is used and it's still to do; nothing reads the mark yet.
- The export's `how` field, "steps with something to do first" in the diagnostics (`H.Lines`), and the line in Flow Quest Log (`H.Say`) say what was shown. Tests: `Modules/Tests/HowTo.lua`.

**What it needs first** (`Modules/Quests/NeedsFirst.lua`, `ns.needsFirst`, 26.53.56): the quest data's `requiredSourceItems`. Questie lists each of them among the `SpecialObjectives` too, and once it has drawn the quest that
entry holds everyone who drops or sells the item: no instruction. **Read the special objectives only through `ns.quests.Marked(quest)`**, which leaves those out (H.Read, QuestGivers.lua's entries, `ns.quests.ExtraSpawns`).

- **Still to get?** `NF.ToGet`: fewer with you (bags, keyring) than the quest's words ask (`NF.Want`, "5 Intact Elemental Bracers"), not used up in the last `NF.USED_SECS` (`howDid[quest]["used<item>"]`), and not gone into a later one
  of them (`NF.Passed`: punch cards). Goals.lua makes the step (`<quest>:item:<item>`, at who drops, holds or sells it) and the quest's other steps wait for it, never the one at your bank; `NF.Apply` words both.
- **Made, not got** (26.53.258, `NF.MadeFrom`): the data knows nothing and nobody that has it, and its name ends as that of the thing the quest gave you ("Nimboya's Laden Pike", "Nimboya's Pike"). No step; the
  quest's own steps say so (`NF.SayMade`), and with it in your bags what went into it isn't asked for again (`NF.MadeIt`).
- **An instruction that gets it** (`H.Gets`): it says obtain, get, gather or collect, or it names the item and is done at one the data lists as having it. Done once you have the item.
- **The moment it changes**: `NF.Look` at `BAG_UPDATE_DELAYED` asks `ns.nav.GotIt`, which gathers from the next frame, in a fight too. `NF.After` hands the arrived hold (RouteWatch.lua) from the step that got it to the one it was for.

### A mob that's called up by a hand-in

`Modules/Quests/HandFirst.lua` (`ns.handFirst`, HF; 26.53.166). Mokk the Savage only comes when you hand Gorilla Fangs to Witch Doctor Unbagwa, in a
second, repeatable quest.

- **Which** (`HF.LinksOf`, pure): a repeatable filed under your quest (`childQuests`), and the objective's mob (to kill, or the only one with the item) has
  one single spot, within `HF.BESIDE` of whoever takes the hand-in. Over all 6154 quests of Questie's data that finds 253, 348, 409, 717, 793 and 8554, and
  nothing wrong. The same title alone finds dozens that are something else. Not covered: a repeatable that gives the quest's item itself.
- **What it takes** is part of `ns.quests.SourceItems(raw)` (`HF.Items`), so the steps to get it, the bank, the auction house and the signs on mobs
  follow. `HF.Kept` is the same while the mob is up: your bags keep them as long as the objective is open. Only the hand-in waits for them, not the quest's other steps.
- **The step** `<quest>:hand:<hand-in>` (`HF.Apply`, after NeedsFirst.lua's words); the kill has it among its `deps`. Two mobs called up by one hand-in: one step.
- **Called up** (`quests.calledUp`, per character): at `QUEST_TURNED_IN`, or the mob is seen alive (target, mouse, nameplate; by its number, `HF.watch`).
  Over `HF.UP_SECS` after it, or one of its `waves`, was last seen, or `HF.LOOT_SECS` after it was seen dead. Each change goes through `HF.Changed` (`ns.nav.GotIt`).
- **On the mobs** (26.53.168): `NF.ToFind` (NeedsFirst.lua) is the one list of what a quest in your log needs first and is still to be found on mobs, a key as well as
  what a hand-in takes. `ns.questMarks.AddNeeds` makes the nameplates' sign and count of it and, for the tooltip (`DT.StepsOf`), a step where the route has none.
- **What happened** (`HF.Note`, `quests.handStory`, per character): page, hand-in, seen, dead, done, with the route's first step then and `HF.SETTLE` seconds later; in the diagnostics.
- **How many** (`HF.Number`): the hand-in's page (`quests.handTakes`), the game's objectives for it, its words, the registered `about`. The last isn't sure, and is said so.

### Quests to learn something

`Modules/Quests/LearnQuest.lua` (`ns.learnQuest`, 26.53.17). The quest data files "Learn: Apprentice Riding" as a creature, the trainer, so it was a mob to kill.

- **Which objectives** (`LQ.Lesson`, pure): the game's own kind (`objectiveType` 5, or `type` "spell" at a trainer), else its trainer (`npcFlags`) and a lesson Flow knows by name, in the client's language, else the
  English "Learn: ...". Read in the game on 28 December: Learning to Ride is kind 14 (criteria), type "object", so it's its trainer and its name that tell. A trainer alone isn't one ("Report to ..."), nor the quest data's "spell" kind (a spell to cast). `E^obj` in the export and "--- quests to learn something" carry the game's kind.
- **The price** (`LQ.Judge`): `MT.Price` for the first riding lesson; else `ns.db.lessons` (per character: what a trainer's window showed for a lesson your quests ask for, and every riding lesson, `LQ.Take`), your class trainer's list,
  `ns.db.recipeSources`, `SP.TierCost`. None seen: `goal.optional` and `goal.priceUnseen`, never a made-up `cost`.
- **The step**: `ns.quests.LessonStep` (Goals.lua) from `LQ.Fields`: kind `classtrainer` or `proftrainer`, `goal.learns` (the lesson), no `area`, `mobIds` or `droppers`.
- **One step, not two**: `N:Collect` calls `LQ.Apply` after the ticks and a custom route. Where a step of `goal.learns.keys` is on the list (`mount:riding`, `train:class`, `train:<prof>`, `learn:<prof>:<recipe>`) the quest's own goes, its
  hand-in depends on that one, and that one gets `learnsFor` (the quest, for Flow Quest Log). Not for one you hid; one you put first stays instead. Tests: `Modules/Tests/LearnQuest.lua`.

### Rare things from everywhere: one step (26.53.5)

`Modules/Nav/RareDrops.lua` (`ns.rareDrops`). `RD.Rare(rates)` is the rule: more than `DC.MANY` kinds of mob, the best tenth under `DC.WORTH` in 100, and no few that drop it well.

- `RD.Apply`, in `N:Collect` before `N.ResolveNeeds`, takes such steps out and puts one in: `{ key = "rare:...", rare = true, along = true, parts = { the steps } }`. It's in `N.alongGoals`, never planned; put first it's a step with places. `goal.inWorld` and `goal.allOver` (Goals.lua) are what the rule needs to know of a step.
- **The quest data has its quests before its drop chances** (26.53.6): at login Questie's quests, items and NPCs can be read seconds before `DropDB` is in, so a step's `droppers` have no `rate` yet. Never keep an answer made from chances without how many there were: `judge` makes it again when that number changes, `RD.WhenReady` gathers the route again when Questie is ready, and `ns.db.nav.rareSeen[item]` (what was rare last time) counts until then.
- `RD.Is` also returns why not, for a thing that more than `DC.MANY` kinds of mob drop; `RD.Fold`'s third value is those steps, `RD.WhyLines` their lines in "--- rare drops". Their single `qbuy:` steps go by the same limit (`RD.TooDear`), unless the thing drops well somewhere.
- **Whoever looks a step up by quest or item asks `ns.rareDrops.With(goals, N.alongGoals)`**: a group's `parts` aren't in `N:Goals()`. What waits for a part gets its `blockedBy` from the fold. `goal.inGroup` (`RD.Tag`) carries a picked group through a custom route's cuts.
- Buying: `qbuy:` steps become one, `rareBuy = true` with `parts` (`BS.Goals` opens it). `RD.Shop`, `RD.Budget` and `RD.House` are the price rule; `AH:PriceAt(id, neutral)` reads one house's prices wherever you stand.
- `RT.Rows` (RouteTracker.lua) is what the tracker's rows are: `RT.WAYS` things on the way at most, the rest behind `RT.WayEntry`'s row.
- `L.Reach` (Leftovers.lua): can you come to a quest that has no step now? `V.WantBack` and `V.BuyBack` (Vendor.lua): what Flow sold and a quest misses. "--- rare drops" in the diagnostics; exported with state `way` and `parts`. Tests: `Modules/Tests/RareDrops.lua`.

What a quest pays (`ns.xpValue.Worth(id, questLevel, myLevel, inLog)`, 0.35.820): the game's
`GetQuestLogRewardXP` while it's in your log, else Questie's per-quest table (QuestieDB's Forever
`QuestXP.db`, read at runtime, never copied) times your share (`X.Share`: Forever's 100/80/60/50%),
else the level curve `X.Estimate` (shown as "about"). Use it, not `X.Estimate`, wherever a quest's
XP counts.

Quests you'll grow into (`Modules/Quests/Projection.lua`, `ns.projection`, 0.35.821, the Flow menu's
"Pick up quests I'll grow into", `ns.db.nav.questsAhead`, off as it comes): only decides which
pickups are offered; the hold in `Goals.lua` still locks the quest's steps until you're within your
limit. `PJ.Horizon` counts the route's steps before it leaves the zone (a crossing, ride, flight,
another zone or continent), `PJ.Gains` their quest XP (yours in full, in-range pickups half, ones
offered ahead none, so the answer can't depend on itself), `PJ.LevelAt` your level after them
(kills: `PJ.KillFactor` from this character's quest and all XP per level, `ns.db.nav.xpSplit`;
skipped steps: x0.8), and `PJ.Pick` offers quests one level past the limit that open by then (not
elite, not a dungeon's, giver within 200 yd of those steps, 10 log slots free, 5 at most). Decided
once per level, settled zone and limit (`PJ.Key`), not at every collect. The diagnostics' "quests
ahead" section prints the last decision.

### Route refresh

**Nothing here may hold a frame for more than about 8 ms** (26.53.55; "the game just kind of pauses and glitches": an order of 45 steps held one for 100 to 550 ms). Long work goes a few milliseconds a frame, and all of it out of **one budget a frame** (26.53.66):

- `Modules/Turns.lua` (`ns.turns`) is the one line all of it stands in: `TU.MS` (8) of a frame for everything together, what the frame has had already counted (`P.FrameMs`: all that's timed). Each job used to come back by a `C_Timer.After(0)` of its own with a share of its own,
  so a hand-in or a loot, which sets off a dozen, made frames of 100 to 150 ms with no job over 16. **Never `C_Timer.After(0, fn)`, a raw `C_Timer.NewTicker` or an own `OnUpdate` for work** (lint refuses the last two): `ns.perf.Spread` for a long job,
  `ns.perf.Later(secs, fn)` for something put off, `ns.perf.Soon(name, fn)` for what follows an event the game sends in bursts (once, however often it's asked for), `ns.perf.NewTicker` / `ns.perf.SetOnUpdate(f, fn, every)` for what comes round; they
  stand in the line by themselves. A driver that works off a list a little a frame: `TU.Worker(wants, step, h)`, its share from `TU.Share(ms, h.slack)`. `h.hand = true`: the player asked for it, before the rest. What waits longer than `TU.PATIENCE` frames gets a turn however
  full the frame is. A click's own answer isn't put in the line.
- A job that needs what another works out stands still for it with `wait()`, the third argument of `P.Spread`'s function (Flow Improvements and the route's steps wait for the verdicts on the bags: `D.Warmed`, `D.Hurry` when somebody looks).
- The arrow's search along your trails (26.53.222): `N.LookForTrail` begins it in the arrow's own turn and goes on in the next frames (`P.Spread`); `N.looking` is the one under way, dropped for another step or changed trails
  (`N.StillLooking`). Meanwhile `steerTo` keeps the trail it's on or goes straight, with `N.wayLooking` set: no way is chosen, so neither the hold (`N.NextWay`) nor the record of flips (`RW.NoteHow`) is told.
- The walk the travel icon weighs your hearthstone against is looked for the same way (26.53.291, `hearthSaving` in TravelIcon.lua, row `N.HEARTH_ROW`): one search at a time, its answer kept until you're `N.HEARTH_MOVED` yards
  on, your trails change or `N.HEARTH_OLD` seconds are gone; nothing is looked for when the icon wouldn't show it. `N.WalkYards`, `N.WalkBetween` and `N.PathYards` take `rest` last, for a search over frames.
- Work that waits out a fight: `P.Spread(name, fn, done, P.OutOfFights(secs))` (26.53.68). A number of things a frame (150 quests) isn't a share: what one costs differs a hundredfold (the last scans that counted go by time since 26.53.145: ClassQuests, ZoneQuests, ZonesLeft, Services, the dungeon index, DungeonLevels, SpellReagents, DungeonArt). What is made of them at the end rests too: pass `breathe` on as `rest`, and
  use `P.Try` for what may rest inside (`W.Scan`'s `finish`, `W.FinishEvery`, `SP.NodesHere`). A list the player can change while it's gone through (quests done, the log) is copied first.
- `V.WhenReady` (Vendor.lua): a vendor's opening goes on once every bag slot has its verdict and the route's keep list is whole, `V.READY` seconds at most; a sale waits for that list before each item (`V.CanJudge`). `V.RefreshSoon` for what changes by itself, `V:Refresh` for a click.
- The world map: `M:Redraw()` at once for a click; `M:Tick` and the first opening (`M.Make`) through the line; after `M.FILLS_NEW` new strips the areas left come in the next frame.
  `M:Redraw(true)` draws the map only. A redraw never searches your trails for the way between two steps (26.53.143): `M.WayOf` gives what's known, else what was drawn last or a straight line, and `M.WaysSoon` searches the rest over frames (`N.TrailLeg(a, b, wait, rest)`), then draws once. What's pointed at (`M.Pointed`, 26.53.72) draws it once, in the next frame with room, and the minimap's areas once too (`P:SetHover`).
- The Flow Router's rows (26.53.72): `M.FillRows` fills them over frames (one fill at a time; asked for again, or with another plan meanwhile, it goes round once more), `M._updateList` in one go. A row is whole before the fill may rest. `M.RouterShown` (the list's OnShow):
  filled from another plan, the rows go and the first comes in that very frame. Everything is written through `ns.ui.Say`, `Across` and `New` (`Modules/UI/Same.lua`), so a fill with nothing new writes nothing: a widget call costs the game far more than the Lua round it.
- A click that changes what the route is made of asks `N.Ticked(why)`, never `N:Collect()`: that gathers every source in the click's own frame.
- "--- turns" in the diagnostics: frames over 8, 16 and 33 ms of Flow's, what was in the worst, who was the dearest how often. Tests: `Modules/Tests/Turns.lua`, `WhoAsks.lua`.
- `Modules/Nav/PlanJob.lua` (`ns.planJob`) makes the route's plan: one job at a time, `PJ.MS` (3) of each frame, `PJ.HAND_MS` for what the player asked for by hand, which goes first (`PJ.Hurry`: the Flow Router opened). `N.StartRoute`
  begins it, `N.PlanRoute` is the work, `N.NoteRoute` shows it, whole. What changes meanwhile (`N.planDirty`) begins it again, `N.REPLANS` times at most, then it's finished and the next one is due. It stands still in a fight unless asked for by hand.
- The planner stops at `rest()` (`P.Rest`). It works on copies of the steps, and while it stands still everything it keeps in a file's locals is put aside (`capture`, `install`; another file's with `P.Aside(take, back)`), so a preview or a look at
  the map can plan in between. **A new file-level table the planner writes to while it plans must go in there**, or the two write over each other. `rest()` can't stop inside a `pcall`, a sort, a `gsub` or a metamethod (Lua 5.1): use `ns.perf.Try`
  for a `pcall` round something that rests. A plan that ends in an error is made again in one go, with the pcalls.
- `Modules/Nav/SameSteps.lua` (`ns.sameSteps`): steps gathered again for a quiet reason (`SS.QUIET`: a tick, a pick or a new zone is not one) that say the same as before aren't ordered again. Every field of a step counts but `SS.WORDS`, the ones only said to the player: keep what the order goes by out of those.
- `T.PlanCost` (Transit.lua) keeps each spot's nearest flight masters from plan to plan, until the places or the ways change.
- Ask for a new route with `N.Ticked(why)` or `N:RequestCollect(why)`, not `N:Collect()`: that one does it all in this frame, for tests and commands. While self-tests run everything is done in one go (`PJ.On()`); a test of the frames sets `PJ.stand` and `PJ.later`.
- Flow Improvements (`Adv.Start`) is made the same way, when it's looked at, soon after an event in `Adv.SOON`, else every `Adv.UNSEEN` seconds. "--- over frames" in the diagnostics says how many frames each took, the longest, and the slowest advisors.
  Tests: `Modules/Tests/NoPauses.lua`; the first one is the rule itself.

A refresh reads one `navGoal` source per frame, then plans in the next (`collectSpread` in
`Modules/Nav/Nav.lua`), so no frame does all of it. The new steps replace the old in one step at
the end. A change that arrives while it gathers, or a direct `N:Collect()`, makes it go once more.
A source too slow for one frame also gives `slices = fn() -> step`, where `step()` -> done, its goals: the refresh
calls it once a frame until done (26.51.32; the skill plan does a profession a frame, `SP.Slices`; `N.Sliced(fn)` stops any gathering between its pieces: the pickups, 26.52.17; the Well Fed food, 26.52.36; your quests, also within one: `questGoals`' `opts.rest(what)`, called at each mob that drops a thing and never inside a pcall, which also names the quest on the row's parts, 26.53.143). `collect` stays
for the gathering in one go (`N:Collect()`, commands, tests) and must give the same goals.

### Zones worth questing in

`Modules/Nav/WhereNext.lua` (`ns.whereNext`) looks through the quest data once a level (`W.Scan`) and keeps each zone's quests
(`z.list`). `W.Recount` then asks each one what it is to you now (`W.Kind`: take, after, level, hidden, found, not), 40 a frame,
again after a quest is taken, dropped or handed in and every `W.OLD` seconds (26.52.41). `W.Take(z)` is what "to pick up" means
everywhere (the Zones list, `N.ZoneWork`'s done for now, the zone note); `z.later` is said apart; `z.quests` and `z.xp` are both
together and rank the suggestions. `/flow where` names what's to be had now and counts the rest by reason.

`Modules/Nav/ZoneRewards.lua` (`ns.zoneRewards`, 26.53.197) adds what each zone's quests give you to wear: `z.ups` (`ZR.Of`, pure: rows, recipes, unread), judged
by `G:Compare`, `R.Best` and `K.CountRoles` as a hand-in is. `ZR.Look()` (the Zones list, `/flow where`, once after a login) starts `ZR.Work` when `ZR.Due()`:
a quest not read, or `ZR.Sig()` changed (gear, sets, ticks, professions, Flow's version). The game is asked first (`C_QuestLog.RequestLoadQuestByID`, then the
quest log's reward calls with the quest's number); the quest data add-on's `questRewards` only for quests it gave no answer for. All of that is in `ZR.E`, which
the tests stand in for. What was read is `ns.db.zoneRewards`, per character; `W.Recount` puts it on the zones again with `ZR.Fill` and `ZR.Put` and asks nothing.
`z.upgrades`, the number `W.Suggest` decides a near tie by (`W.NEAR`), is there only once every zone's are known (`ZR.Settled`), so a suggestion doesn't
change as rewards arrive. Auto (`FM`) and PlanFind don't read it.

`Modules/Nav/ZonesLeft.lua` (`ns.zonesLeft`, 26.52.81) asks the same of every quest not done in the zones you ticked, at any level, after
`W.Recount` and as often: `L.Kind` (low, high, after with the quest to do first, take, found; need, hidden and dungeon said but not counted;
never with why, `L.WHY`), `L.Sum` a zone into `L.by[zone]`, `L.Words` the row, `L.TipLines` the tooltip, `L.SplitText` the diagnostics' line
under each ticked zone. A quest over `L.FILED` levels above its zone's top is only filed there. `N.UntickItem` is the row that unticks the
zones `N.ZoneWork` calls done.

`Modules/Nav/FinishZone.lua` (`ns.finishZone`, 26.53.126) is "Finish each zone before leaving it" (`N.ZonesFirstSet`), while nothing in `FZ.Own` chooses the
route (a custom route that only waits, `ns.focus.idle`, doesn't). It took the place of three settings in 26.53.154 (`FZ.OneSetting` carries over what they were).
`FZ.Hold` in `N:Collect`, after LeanLog's: `FZ.Tally` (pure) counts each zone's quests in the log with a step that can be done now (a quest whose last step is in
another zone counts there), `FZ.Choose` picks the one zone being finished (kept per character, `nav.finishing`): the one you're in, else the one being finished
already, else the one you can be done with soonest, `FZ.Score`: the way there plus `FZ.QUEST_YARDS` (two minutes) for each quest, ticked or not. Only
`FZ.STAYS` times as quick takes the place of the one said to come next. `FZ.HoldNew` takes off the quests to pick up in zones where nothing of yours is under
way, as held steps with `leanHeld = "zone"` (every exception is in `may` and `FZ.RULES`). `FZ.Area` answers `N:Options` like a route mode's `area` (`FZ.Split`:
here, away, and what costs little on the way, `FZ.HAND_IN` / `FZ.ON_WAY`; `FZ.Ranks`: the zones after it in order, the planner's `OPT.ranks`). `FZ.Under` is
what you're on your way to: it stays through all of these. `FZ.After` remembers quests whose steps the route's objective drops, so they don't keep a zone open.
All costs are `C.OnwardFn`'s. With no zone being finished (`FZ.now` nil: the setting off, or no quest of yours to do) the split by all ticked zones
(`N.AreaSplit`) stands as before. "--- zones" has the zone, why, what keeps it open, what comes after, which quests were held or let on, and the last
`FZ.CHANGES` changes of zone with what was left behind (`FZ.Changed`).

`Modules/Nav/WholeWay.lua` (`ns.wholeWay`, 26.53.154) is the route past the next crossing. No rule anywhere asks which continent a step is on: a zeppelin, boat,
hearthstone or flight is a cost (`WW.RIDE`, with the usual wait), and the zone is the only thing finished before leaving. `WW.Order` (from `FZ.Hold`, whatever the
setting) keeps the order of the zones: `WW.Arrange` makes it with `FZ.Score` and keeps it from one gathering to the next (`nav.finishing.order`), so it doesn't
turn while you walk. `WW.Legs` cuts it into stays on a continent, `WW.Assign` puts each step in one: its zone's, or for a step outside those zones the leg it
costs least in. `WW.Judge` (from `C.Judge`) gives the crossing its `hold`: `keys` (the first leg, before it) and `over` (on this side, but in a later leg). The
planner plans the first leg and the crossing as ever; `WW.Rows` (last in `N.NoteRoute`, and when a kept plan gets new steps) puts the later legs behind it as rows with
`tail = true`, each further crossing a row of its own (`WW.Row`, `goal.whole`), the hearthstone counted only if it's ready and once. So **`N.plan` may hold steps on other
continents**: `plan.tailAt` is where they begin, `WW.HeadYards(plan)` the yards of the planner's part. What measures, compares or promises by distance goes by the
head; what asks "is this step on the route, and where" goes by all of it. `WW.Fetch` puts a quest's bank step (`goal.toHand`) before what needs it over there, by
`BF.Place`, at a bank on that side; with none known there it stays off, with its reason. "the whole way" in "--- zones" has the order.
(26.53.162) A step done in passing (optional, or `trainWhen` "passing") counts for no zone, so it has no leg. `WW.Passing` gives those on this side near you, the boarding place or a
step of the first leg (half of `P.OptionalLimit`): `hold.passing`, which `C.Order` puts before the crossing as soft deps (they order, and hold nothing up if the planner prunes one). A step
planned behind the crossing that gets no row back is noted by `WW.NoteOff` (`plan.left`, code "over"), whatever its kind, so none goes without a word.
`Modules/Nav/BankFetch.lua` (`ns.bankFetch`, 26.53.137) is the step that takes a quest's things out of the bank (`<quest>:bank`, made in `Goals.lua` with
`goal.toHand`): its words (`BF.Text`), its place and what a skip of it means. It wraps `P.Plan` (last, after LookAhead): the plan is made without such steps
(`BF.Take`; one you picked or that's asked for first is a step like any other), then each goes in before the first step that waits for it, at the last place and
the nearest bank within `BF.MORE` yards of the cheapest (`BF.Place`, `BF.Put`). With nothing on the route that waits for it, it's off the route (`plan.left`, code "bank").
(26.53.291) **The bank you were sent to stays.** A bank step that was first until now stays first, at the same bank (`BF.sent` has its spot), by `P.StaysFirst`: the keep-first rule
(15% and 200 yd, 40% and 1000 yd when costly, then the settling) for a step that's put into the plan once it's made; ShopAhead.lua asks it too. Its answer is in `P.keepWhy` and
`P.steady`, and where nothing was weighed `BF.KeptWhy` says what happened. A flight to the bank has the bank right after it. `BF.sent` and `BF.on` are saved at logout (`nav.bankSent`,
`nav.bankOn`), and for `LP.WAIT` seconds after a load a step that isn't there yet isn't taken for done (`BF.Still`).
(26.53.217) **What needs a thing from the bank never leads before the step that takes it out.** `BF.Hold` runs before the plan is made: when the nearest bank is more than
`BF.WAY` yards out of the way (`BF.Detour`), the steps that wait for it, and what waits for those (`BF.Chain`), are left out of the plan, whatever put them first
(`o.first`, `o.keep`), with `plan.left` code "bank", `wait = true` (`BF.WaitWords`). Such a bank step is placed by `BF.Pass` where the route passes a bank. Not held: your own
pick, a bank step that has led the route (`BF.sent`), one needed across the sea, or when nothing else real is left on this continent. (26.53.258) What a quest needs first
and only those steps use waits with them (`BF.Feed`, code "feeds"): one trip there, not two. `BF.Bring` (in `N:Collect`, after the mode's
cut and after the zones') puts back a bank step that a cut took away from its hand-in. `QG.Away` never reads a bank step as where a quest goes on, and
`QG.Unpark` (from `Goals.lua`) drops a "held for across the sea" mark when what needs the thing is on your side. `BF.Due` says whether it's the bank you're at now or
next: Flow Banker's Withdraw (`B.RouteFetch`, `QG.NeededHere`) goes by it, and `BF.StayWhy` is why a thing stays in. `BF.Stand(quest)` is "skip", "later" or
"due". A skip is `nav.hidden["<quest>:bank"]`, nothing else: Withdraw, Tidy, `QuestHeld.Line`, `HandIns.Now` and Flow Quest Log's reason all read
`BF.Skipped`, and `BF.MenuItem` clears it. "--- zones" lists them. Why the hand-in waits is said once, by what holds it (`N.HoldForHidden`, `N.HoldForDropped`,
26.53.142): `HandIns.Now` reads it from the held step for a quest that only lacks things in your bank or mail (`had`), and `QP.Of` for the quest's text and every
hover; an objective in the bank goes by the bank step (`QP.Which`).

`Modules/Nav/Leaving.lua` has both lines about leaving: training still to do here (your next step is in another zone), and, with a zone being finished,
the quests you leave behind (`L.Depart`: a cast that takes you away, a flight of `L.LONG` yards, a crossing; once a departure; `L.Errand` when you'll be back).

`Modules/Nav/OnTheMap.lua` (`ns.onMap`, 26.52.81) is the Flow menu's section "Map". Since 26.53.312 it **is** the menu of the Flow button on the world
map (`ns.mapButton.SafeMenuItems`), put into one section by `OM.AsOne` (pure) without what the Flow menu has elsewhere: the map's views (Windows) and
what's shown or not (Show). So a `mapLayer`, or a row added to that menu, is in both by itself; never add one to the Flow menu alone. `OM.RouteItems`
is its part "How much of the route": how many zones a continent's map marks (`nav.zonesShown`, MapOverlay.lua) and how many steps a zone's map draws
(`nav.stopsShown`, Nav.lua). A layer with a `state` has a `live` row: `Menu.LiveChanged()` redraws the open menu when what it says changes.

### Flow Planner

Your route, stop by stop (26.53.121; the design: `docs/proposals/FLOW-PLAN.md`): `Modules/Nav/PlanList.lua` (`ns.planList`) reads the route's plan (`N.plan`)
and changes nothing. `PL.Stops` (pure) gathers steps that follow each other in one place, `PL.Words`, `PL.Why` and `PL.Order` (pure) say what's to do, why it comes there and
whose order it is, `PL.Lines` makes the rows. `PL.Look` works out Flow Quest Log's verdicts and the way in all over frames, for an open window only;
`V.Look4New` (PlanView.lua) draws again when `PL.Seen` is another string, and does nothing in a dungeon.

`Modules/Nav/PlanMoves.lua` (`ns.planMoves`, 26.53.124) changes it. `PM.MoveTo` (pure) moves a block past the others until `PM.Must` says one has to come first;
`PM.Entries` (pure) makes the list for `ns.picks.Arrange`: every step from the top to the last that changed places, marked `own`. The planner holds them by rank (`OPT.lead`), crossings
too; a flight's own step is left out. An urgent step (`goal.urgentYards`) goes before an `own` order, not before a click's pick (`N:Options`). Each change notes how to take it back
(`PM.Note`), until the window closes. `PM.Ahead` shows the new order for the moment the plan takes.

`Modules/Nav/FlowPlan.lua` (`ns.flowPlan`, 26.53.132) is the left side: ticks that are the route's own, never a second set. `FP.SetKind`, `FP.SetZone`, `FP.SetRun`, `FP.ToggleFocus` and, with a custom
route on, `FP.RemoveLine` and `FP.ClearLines` call what the Flow menu calls (`N:SetKind`, `N.SetZoneOn`, `D:Prepare`, `Focus.lua`) and note how to undo it. `FP.Leads` says what decides the route in place of some of them.
Nothing is kept here (26.53.265: until then the quests added by name were, in `ns.db.plan.quests`; `FP.CarryQuests` moves an older save's over): a quest or a dungeon ticked here is an entry of `ns.picks` marked `free`, or on a custom route of lines
a line of it. `FP.Wants(id)` has such a quest picked up (QuestData.lua, Goals.lua); the steps of everything `free` count as picked (`N.PickedIn`), and `FP.Keep`, in
`N:Collect`, keeps them on a custom route's or a mode's route, but not under a mode that's `whole`. `FP.CarryOver` reads a plan saved before 26.53.132, once: one that ran becomes ticks and an `own` order, any other is kept in
`ns.db.plan.old` and offered (`FP.Offer`, `FP.TakeOffer`). `FP.KeptCost` is Flow's travel cost, each pair of places asked once.
`PL.Started` (pure, PlanList.lua, 26.53.141) counts your started quests by zone from Flow Quest Log's rows (`tough`: no step of it can be done yet, for its level or elites); the zones on the left and the foot say it.
`Modules/Nav/PlanView.lua` (`ns.planView`) is the window; `V.Wishes` (pure) makes the left list's rows.
`Modules/Nav/PlanFind.lua` (`ns.planFind`) is the search box: `F.Pick` (pure) ranks dungeons and zones by name; the quests come from `ns.questFind` (Quests/QuestFind.lua), each with where it matched.

**One way in** (26.53.256): `V.Entry()` has the words, the tip and the click of the button in the Flow Router (`FlowMapRoute.sorts[3]`) and the Flow menu's row: "Build a custom route", "Edit custom route" on one,
unmarked "Edit custom route" while something else leads before it (`V.Waits`): then the window's own button reads "Use my custom route" (`RM.Choose("custom")`). Opening the window changes nothing.

**Which of the three is marked** (26.53.271): `Modules/Nav/OrderRow.lua` (`ns.orderRow`) makes them and `OR.Paint` marks them, in the frame of the change and not with the list, which is filled a few rows a frame. `F.UpdateBar` and `RM.Update` call it, so whatever changes what leads must
end in one of those after it has set everything. `X:Mode()` is "custom" only while the custom route has a line or an entry. The tests (`Modules/Tests/OrderMark.lua`) read the buttons after each way of changing the route, in each of the three.

**One list** (26.53.265). Every change of yours to the route you're on is an entry of `N.selection.queue` (`ns.picks`), wherever you make it, and the window reads only that (`PL.Seen` has `PK.Choice()` in it, so a change elsewhere redraws it).
An entry leads (an order of yours, a ^), or is `free` (added: the planner puts it where it's the least way round, after what leads), or is a `skip` (a step taken off in the window: `how` is what's written to `nav.hidden`, `was` what was there).
`PK.Sorted` keeps those that lead in front, so `PK.Order`, `N:Options` and the cut of `PK.With` see only them. Any entry makes it your custom route: `RM.Order()` is "custom" and `RM.Lead()` / `RM.Said()` are nil even when the order under it is
Auto, which goes on choosing the steps. `RM.BackTo()` names what comes back, and the window's button, x back, the menu's Clear and choosing that order among the three are all `PK.Undo`: a run an entry ticked is unticked (`ran`), a step it skipped is back.
Ticks of kinds and zones, and a skip made outside the window, are the route's own choices as before, not entries. On a custom route of lines a skip is a plain one and the way back is `F.ClearClick`. What's put on the route is noted (`PK.Tell`, `PK.news`): while the
window is open it scrolls there once the plan has it and lights it for `V.GLOW` seconds.

**Pointing at a row** (26.53.256) shows it on the world map and the minimap by the Flow Router's own calls, never a second drawing: `M.PointAt` (a step), `M.PointAtSteps` (a stop: the first step leads, the others are `M.also`, for
`M.SoloAlso` and `mapAreas.Plan`) and `M.PointAtQuest` (its steps, else one that waits or is skipped, else `ns.questPlaces`). `V.Places` (pure) says what a line is about, `V.OnMap` shows it, `V.OffMap` ends it; Flow Quest Log and Flow Quest
Line call the same. The other way, a pin pointed at calls `M.PinPointed(key)`, and each list that added itself to `M.onPin` lights the row.

`/flow planner why` tells it in chat: the stops with their reasons, and what isn't on the route.

### Route modes: something else decides what's on the route

(A mode with `custom = true`, as `only` is since 26.53.214, is the player's custom route: `F.Active()`, `F.State()` and `X:Mode()` answer as for
any, `RM.Lead()` and `RM.Said()` say nothing for it, so there is one bar and one name. It is a mode only for what it lets through: `filter`, `keys`, `last`.)

`Modules/Nav/RouteMode.lua` (`ns.routeMode`, 26.52.51), registry kind `routeMode`: "Only this quest" and Auto (below). (Flow Planner was one until 26.53.132.) A mode never writes your zones
(`nav.zonesOn`), dungeon runs (`nav.dungeonRun`), custom route (`nav.focus`) or order: readers ask `N.ZonesSel()`, `D.RunRec()`,
`F.Active()` and `X:Mode()`, which give the mode's answer while one is on (`RM.On()`), and yours otherwise. (A step put first by a click goes first within the mode, which goes on: `F.State()` is `"first"` then too, 26.52.101.) So there is nothing to put
back, whatever ends it. **Read those four, never the saved fields.** A list with a tick a
zone asks `N.ZonesTicked()` / `N.ZoneTicked(zone)` and ticks by `N.SetZoneOn`: a mode with zones of its own (`picks`, `setZone`, `setZones`; 26.53.216) answers
there, and `nav.zonesOn` isn't written meanwhile. They ask `RM.Zoned()` (26.53.228): from the click that turns it on, before its first zone is chosen (`choosing`). `N.ZonesSel()` stays what the route goes by now. `N:Collect` cuts with the mode's `filter` where a custom route
would; an answer that fails is logged and yours is used. While self-tests run no mode is on, unless a test asks for it.
Professions mode is older and goes in front of any of them but `only`, for which it waits. The last one you asked for leads: ticking
Auto stops professions mode and puts the custom route aside; starting one of those puts Auto aside until it ends.
**`RM.Lead()` (26.53.195) is the one answer to "what leads the route in place of your own order?"**, professions mode included: its key, its
name in words, its colour, how it ends. Whatever names or chooses the order asks it (the Flow Router's row, the menu's Order, Flow Planner), and
choosing an order goes through `RM.Choose(order)`, which ends what leads first; `X:SetMode` alone doesn't. A new mode gives `title` and `stop`
(a self-test asks for it), and `color` if it has one.

### Only this quest

`Modules/Nav/OnlyQuest.lua` (`ns.onlyQuest`, 26.53.125; 26.53.214: a custom route). "If I say only this quest, it should toggle to custom route." What's on it
are the custom route's own lines (`F.Lines()`, `nav.focus`), so whatever asks what leads gets one answer. This file keeps **what waits behind them**, `nav.only`
(per character): the earlier lines and order, what was put first, the waypoint, the skips of its own steps, the party's route, and on a line the dungeon it ticked
(`ran`) or set to longer chains (`long`). `OQ.Only(fill, after)` is the one way in: it puts your route aside, lets `fill()` add with `F.AddQuest` / `AddStep` / `AddLine` /
`AddDungeon`, and if nothing was added all is as it was. `OQ.Start(id)` is that for a quest: a line with `alone = true`, what must be done before it and never what follows.
`OQ.Stop(how)` gives it all back: "back" (x back, or its last line taken off), "done", "dropped", "other" (another whole route was asked for). One added while it's on joins, and what waits stays.
A line that's done leaves by itself at two gatherings (`OQ.Over`); the last one ends it. `OQ.Keep()` is for an undo (Flow Planner). `OQ.Carry` reads what older versions saved.
**Every entry is `OQ.Item(id, title, after)` or `OQ.StepItem(goal, after)`** ("Only go here" for a step with no quest), and `OQ.Said(id)` is the line a window shows at once.
Of the mode's fields, `whole(g)` keeps a round trip or the party's quests from cutting it, and `keys` makes its steps count as picked (`N.PickedIn`): no zone, tick, level or elites take them off.
In a test it works only inside `ns.tests.Only(fn)`, which leaves the player's waypoint, party and quests alone.

(26.53.130) **When none of it can be done** the mode's `last` (asked by `N:Collect` after everything that takes steps off) puts one step on top, `OQ.WAIT`: `OQ.Stuck` (pure) walks what each held, skipped
or passing step waits for down to the first cause, `OQ.WaitWords` (pure) says it ("Needs 40 Mageweave Cloth, you have 9: ..."), and it stands at the nearest auctioneer, the dungeon's entrance or the giver when there's one on this side of the
sea, else where you are. The usual route is never mixed in: not noticing that it had come back was the report. `OQ.Said` has the same words, and the window clicked in is told again (`after(true)`) once the route is worked out.

`Modules/Nav/GameFocus.lua` (`ns.gameFocus`, 26.53.125): the game says which quest it follows, not who asked. Focus counts as pressed (`GF.Judge`, pure) only when the game's own menu was opened on that very
quest just before (`Menu.ModifyMenu`, read only) and no quest was taken, handed in or moved on in that moment; a login, progress, an accept and Flow's own pin never pass. The menus' names
(`GF.TAGS`) weren't checked on Forever: "--- only this quest" in the diagnostics says whether they opened. The same menu gets Flow's entry, and the game's quest text a tab (`gameButton` `onlyquest`; `action = true`: it opens no view).

### Auto, Shortest, Custom route: one of three

(26.53.228) **`RM.Order()` is which one is lit**, nil while something that is none of them leads (professions mode); the Flow Router's three
buttons (`SORTS`, MapOverlay.lua) and the Flow menu's Order (`Menu.OrderItems`) ask it, and both choose by `RM.Choose`. Auto is the route mode `focus` with
`objective = "auto"`: choosing that order starts the mode (`start`), another ends it. `X:Mode()` says the mode's objective while it leads; the saved order
(`nav.sorter`, the account's) is never "auto", so it's still yours when Auto ends. The colours are `ns.theme.modes`: auto, distance, custom.

Most XP was an order of its own until then. `X.Carry` turns a saved "xp" into "distance" once, and `X.SayGone` says so in chat to the first character without Auto.
Nobody's Auto is switched on for that: it would take their zones over. Shortest kept one part of it: quests `X.ABOVE` levels above you and more wait (`X.TooHigh`).

**The zones menu** (`N.ZoneMenuItems`): one row about Auto stands at its top. While Auto doesn't lead that's its switch (`FM.TopItem`, "Auto: Flow plans your route"). While it leads (`RM.Zoned`)
it's "Let Auto manage zones" (26.53.310, `FM.ZONES`): ticked, `N.ZoneDim` dims every zone's row but the one being worked (a menu row's `dim`: grey, and it takes a click); a click on one ticks it and takes the top tick off,
with Auto still on. Auto's way out is then the list's last row (`FM.OffItem`). `FM.Mine()` is the one answer to who picks, and the mode's `flowPicks` / `zoneTip` for other files; the tick calls `FM.LetFlow` and `FM.OnlyMine`.
The ticks wait in `ns.db.focusMode.kept` while Auto manages them (`FM.Kept`). Taken off with none ticked is `FM.asking`, never saved: it stands while the menu is open, the route goes on where it is, and a closed menu ticks it again.
**Another list Auto can manage** (the dungeons, not built) is a part like `FM.ZONES` (`what`, `shows`, `on`, `set`, `now`, `tip`): `Menu.AutoTick(part)` is its top row and `Menu.AutoDim(part, id)` each row's `dim`. `FM.LineItem` shows only what no other row says: tick a zone, it's
choosing, it starts when the menu closes, what Auto waits for. `FM.PickLine` has the same words for the chat, Flow Planner and the diagnostics. Auto's own menu (`FM.MenuItems`, 26.53.297) says what it does now and who chose it (`FM.NowLines`), then "Skip <zone>" with the zone
that would come next: `FM.Next` asks `FK.Pick` with that one left out, from counts at most `FM.WEIGHED` seconds old that `FM.LookAhead` makes over frames as the menu opens; then "Bring back <zone>" (`FM.BringBack`; `skipTicked`: one you had ticked is ticked again). An area being finished first (`FM.split`) is a line and a Skip of its own (26.53.298).
**The arrow's line** (`RM.ArrowLine`, `RM.UpdateArrowLine`): with something `everyday` leading it's up for the mouse only (`RM.Peek`, gone `RM.PEEK_SECS` after it), in no other line's way (`RM.Peeking`, `N.LayoutLines`). With it on no zone is ticked but the ones you picked for it, and the rows that are about your own ticks are `gone`.

### Auto: Flow picks what's worth doing

(26.52.85, called Focus until 26.53.228: [proposals/AUTO-MODE.md](proposals/AUTO-MODE.md).) The files, `ns.focusMode`, the mode's key `focus` and the saved table keep the
old name, so who had it on has it on. Every name a player reads is `FM.NAME` and `FM.ROW`. Not `Modules/Nav/Focus.lua`: that is the custom route (`ns.focus`).

- An error in it gives the player's own route back (`fallBack` "auto"): three in twenty minutes and it's off until a `/reload`, `on` still saved. Its parts that the
  route asks go through `safely()`, whose answer on an error changes nothing.
- `Modules/Quests/Purpose.lua` (`ns.questPurpose`): `QP.Of(id, o)` (pure) is what a quest is needed for; `QP.For(id)` asks the game and keeps the
  answer, `QP.Say(id, level)` is the words. What follows what is read once a session, `QP.SLICE_MS` a frame (`QP.ready`). **The one place that says
  whether a low quest is needed**: Auto, Flow Quest Log and WhyHere.lua ask it.
- `Modules/Nav/FocusPick.lua` (`ns.focusPick`) is the arithmetic, all pure: `FK.Pick` the zones, `FK.Judge` a quest step, `FK.Split` the rule about
  leaving (`FK.BREAKS` lists what may), `FK.Area` which zone you're in, `FK.Done` when a zone is done. `FK.Order` is the order of the zones the
  player ticked, `FK.Stays` keeps them where they are unless another zone is a clear gain (`FK.GAIN`).
- `Modules/Nav/Carried.lua` (`ns.carried`, 26.53.291): did you bring yourself to this zone, and not because the route asked (your own hearthstone, a portal, a flight you chose)? `CA.Look`
  sees a place you couldn't have walked to since you last stood somewhere (`CA.Jumped`) and that no trip was held for (`CA.Asked`); `CA.Here(zone)` is the answer. Then the zone is the one
  you're in at once: `FK.Area` doesn't wait its 30 s or 5 min (unless the next step is in a third zone), nor does `FZ.Settled` its minute, and `FZ.Look` takes no craft at hand for an errand.
- The player's ticks under Auto (26.53.216) are `ns.db.focusMode.pin`, read only through `FM.Picks()`. `FM.SetPick`, `FM.SetPicks`, `FM.OnlyMine` and `FM.LetFlow` change
  them; `FM.Settle` chooses once, after the last click with the menu closed. `FM.Watched` is what `FM.Tick` asks "done?" of: the zones worked, and the
  ticked ones that wait, by `N.ZoneWork` and `N.SpentZones` on the counts `FM.Filter` made (`FM.waits`).
- `Modules/Nav/FocusMode.lua` (`ns.focusMode`, saved per character in `ns.db.focusMode`) is the route mode. `FM.Filter` cuts, on copies: a source's own
  step is never changed. `FM.Tick` (every 2 s) follows the area and asks whether a zone is done; `FM.Choose` weighs the zones under `N.Sliced`.
  `FM.Lines` is the diagnostics' "auto" section.
- What's held for elites, its level or a death is settled after `FM.Filter`, so the mode's `last` word (`FM.Held`, 26.53.299) takes those quests off `FM.left` and keeps them in `FM.held`, by zone, for
  `FM.HeldLines` and the title. Until then `FM.counting` is set and `FM.Tick` asks nothing. A zone with only those left is done; `FM.Reopen` undoes that when the player takes one back.
- Low-level quests (26.53.306): `FM.TakesLow()` is the player's tick, and `FK.Judge` gets it as `c.low`. `FM.Tally`, what a zone is chosen by, goes without them. The mode's `lowLast`
  says which quests are there only for that tick: with the log nearly full LeanLog.lua holds those (`LL.LOW_WORDS`), and LogRoom.lua gives them the last slots (tier 5); one held so is off
  `FM.left`. `FM.Took` (`ns.db.focusMode.low`): taken while the tick was on, so neither `FM.Parked` nor Flow Quest Log calls it one to drop. `FM.Refuses` answers "low" when the tick
  would change it, and `OR.Reason` says that with its click.
- **Dungeons** (26.53.314): `Modules/Nav/AutoDungeons.lua` (`ns.autoDungeons`, saved in `ns.db.focusMode.dungeons`). `AD.Wants()` is the one answer to "who picks the dungeon": what the
  player said, else Auto unless a run is ticked. The tick is `AD.DUNGEONS` (`Menu.AutoTick`, `Menu.AutoDim`), as `FM.ZONES` for the zones. The mode's `runs` is `AD.Rec()`: nil while the
  player picks (theirs count), else the run they said yes to, or none; `ns.db.nav.dungeonRun` is written only by a yes and the end of that run. `setRun` is told of every click on a run,
  wherever it is: the one in mind is a yes, any other makes the choice theirs.
  - `AD.Pick` (pure) is the dungeon in mind; `AD.Look` asks it when the runs, the level or a "Not now" changed. `D:Ahead()` has the dungeons up to `D.AHEAD` levels above, read only when nothing
    at the level will do. Nothing of this runs in an instance.
  - Its quests: `AD.Role(id)` is "own" or "before" (it opens one of them); `FK.Judge` lets those through as "come", only where the player is or in a city they're in for something else (`N.CityRiders`);
    `AD.Cut` keeps to `AD.ROOM`. Ask `AD.Unpicked(id)`, not `D:Unpicked`, for "is this quest for a dungeon nobody picked?"; the weighing of zones goes on asking `D:Unpicked`, so no zone is chosen for them.
  - The question is a line hung under the Flow Tracker (`AD.ToAsk`, `AD.Paint`); the dungeon key stays away while it's up (`AD.Asking`), and shows `D:KeyRun()` else.
  - An accepted run: `AD.Split` (pure) puts every step of it before all others through `FM.Area`; `FM.Tick` judges no zone meanwhile, so the zone is as it was. `AD.IsOver` (pure) says when it ends.
- A `routeKind`'s `autoTip` is its tip while Auto leads, for a tick Auto decides part of itself (`N.KindTip`).
- `N.ZonesFirstOn()` answers for the mode, `N.ZonesFirstSet()` is the player's own tick: menus and settings show and change that one.

### Aboard a boat or zeppelin

The game doesn't say it. `AP.Tick` (`Modules/Nav/AloftPlan.lua`, once a second) adds up the seconds you're carried without moving
or falling yourself, that second or the one before, into a run (`AP.RunStep`); `AP.HasLeft` (26.52.41) makes it a crossing after
`AP.LEFT_SECS` and `AP.LEFT_YARDS` away from the boarding place it began by. A flight you chose, one the game reports, or control
taken from you rules it out (`AP.NotAboard`, 26.52.42). Each run is in the log and under "on a flight" in the
diagnostics with its seconds, yards and speed.

### Mobs the quest data calls friendly

`Modules/Quests/MobSides.lua` (`ns.mobSides`, 26.52.41): `MS.Of(npc)` -> "fight", "no" or "unsure", from the game's own answer once
one was seen (`ns.db.quests.sides[side]`), else its faction template's enemies (Questie's `factionTemplate`), else the data's
"friendly to". `MS.StepLine(mobs)` is the line on a step whose mobs may not be attackable, and watches for one coming into view.

### Dungeon runs

(26.52.43) Whether a dungeon's quest fits your level is one rule, `D.Fit(id, level)` (pure: `D.FitOf`): the dungeon's levels
(`D.Levels`) through `D.Band`, as the Dungeons list, and the level the game gives the quest from. It answers nil for any other
quest, a raid's (`D.RAIDS`), one whose objectives are all outside (`D.DoneOutside`) and a dungeon with no levels known: then
Quest levels decides. Ask `ns.quests.LevelFits(id, questLevel, level)`, which does both; never compare a quest's level yourself.
Its `words` and `why` are what the player reads. The index also files a quest with nothing placed by the dungeon its words name
(`D.NamedIn`), when the quest data tags it as a dungeon's. `goal.dungeonFit` keeps XpValue.lua from
weighing a pickup for a dungeon that fits as a quest above you.

(26.52.44) Only a picked dungeon (a prepared run) brings its quests. `D:Unpicked(id)` gives nil, or the words why not, for a
quest of a dungeon or raid none of your runs is for (`D.PickedIn`); the pickups source leaves those out, so auto accept does
too, and `OR.Reason` ("unpicked"), `W.Kind` ("dungeon", not counted as one to pick up) and `ZQ.Word` say so. The one exception
is `D.BeforeSea`, which still goes by the quest's own level, as it was made.

(26.52.39) A quest with something in several wings makes an entry a wing (`D.WingsFor` says what each has, `D.WingEntries`
makes them; `run.parts[id]` is how many, for its XP, `run.gives[id]` the words). `D.WingFor` is the one wing of a quest whose
objectives say nothing. A part finished in your log and handed in outside counts as done for the parts after it
(`ctx.handIn`): those are the run's `opens`, and its entrance waits softly for the hand-in. `D.BeforeSea` / `D:SeaPicks` are
the quests for dungeons across the sea that are given on this side while a crossing is on the route: the nearest
`D.SEA_MAX` within `D.SEA_NEAR` yards are steps of the "dungeon" source, the others a line on the crossing (`D.SeaLine`).

`Modules/Nav/Dungeons.lua` (needs Questie, read at runtime: nothing is copied into the repo)
indexes each dungeon's quests in the background, a few per frame and never in combat. `D:Runs()`
cuts them into runs (one wing, your level, one trip) and compares each with your questing XP per
hour; it's timed in `/flow perf` as "dungeon runs". A prepared run is a `navGoal` source
("dungeon"): its pickups and lead-ins (only those you can take now, `ns.quests:Available`), then
the entrance. Inside, `D:FilterInside` keeps only that dungeon's quests, your waypoint and the
party route. A gold key badge atop your quest list (Questie's tracker, else the Flow Tracker) suggests the best run (`D.KeyStatus`).
Its tooltip and its clicks are `Modules/Nav/DungeonTip.lua` (`ns.dungeonTip`, 26.53.308), the same for the Dungeons button on the minimap: `DT.State()` says what
that one is about ({ run }, { inside } or { why }), `DT.Rows(st, o)` makes the rows without a frame (the title, why, the clicks, what it takes, its quests by
`DT.Groups`), `DT.Over` shows them and follows Ctrl, `DT.Click` does the click for what the tooltip says. `DT.Lines` is the same for a menu (`D.RunItems`).
The key's tick is one row for both menus that have it (`D:KeyItem`).

`Modules/Nav/DungeonLevels.lua` (`ns.dungeonLevels`, 0.35.957) is where a dungeon's levels come from. Flow has none written
down: `DL.Of(key, wing, guessLo, guessHi)` gives the game's (`DL.Scan` asks `C_LFGList.GetActivityInfoTable` and
`GetLFGDungeonInfo` by number, `DL.PER_FRAME` a frame, once a session, never in a fight; `DL.Match` sets the entries against
Flow's dungeons by name, a wing by the words after the dungeon's), else what the game listed before
(`ns.db.facts.dungeonLevels`, kept by `DL.Learn`, shared as "D" lines by `tools\share-facts.ps1`), else another player's
(`Learned\Facts.lua`), else the guess from Questie's quest levels (`from` = game, learned, shared, guess: `DL.Resolve`).
`D.Levels` / `dungeonRange` in Dungeons.lua are the only readers (`run.lo`, `run.hi`, `run.levelsFrom`, `D:Catalog`'s `lo`, `hi`).
`/flow dungeonlevels` and the diagnostics' "dungeon levels" list every dungeon with each answer (`DL.Rows`, `DL.Lines`); a
difference, or names that don't line up at all, is a problem of kind "data" (`DL.Check`). `DL.PREFER` says which of the game's
two pairs is taken (limits or suggestion): unconfirmed on Forever. docs/DATA-SOURCES.md lists what else is hand-written.

### UI helpers

Which part to use for which job, with examples, the house rules (Tab, Escape, Enter, stacking, colours) and what isn't shared
yet: [UI.md](UI.md). A new shared part goes in `Modules/UI/`; `tools/lint.ps1` counts what is still made by hand
(`tools/ui-counts.txt`: down, never up).

- `ns.ui.TextBox(parent, opts)` (`Modules/UI/TextBox.lua`, 26.52.32): the one-line box every Flow window uses. Enter and a
  click away keep the text (`onCommit`), Escape puts back what was there (`U.Revert`), Tab and Shift+Tab go round the form
  (`U.forms`: the boxes of one window in the order they're made, `opts.form` for a row, `U.TabOrder` for another order),
  past hidden and disabled ones (`U.NextBox`, pure). `U.Put(box, text)` shows a value of Flow's: Escape goes back to it.
  `ns.ui.TextArea(scroll, opts)` (26.52.33) is the box of many lines (Escape keeps your words; `readOnly` to copy from).
  Every box of Flow's is one of the two, except the icon search on the game's macro window (`Modules/MacroIcons.lua`).
- `ns.ui.CatchKeys(frame, { onKey, onAside, whileShown })`, `ns.ui.Catch(frame, on)`, `ns.ui.Typing()` (`Modules/UI/KeyCatch.lua`, 26.53.114):
  every window that waits for a key (Flow Key Bindings, Flow Buttons, Flow Look, Flow Spells, Flow Settings). While a text box has the
  keyboard the catcher's `EnableKeyboard` is off, so the box gets every key, in a fight too; the box is asked for as Flow's boxes are entered and once a
  frame while something waits. A box that's left is only seen the next frame, so the Escape that left it isn't the catcher's as well.
- `ns.ui.Check(parent, opts)` (`Modules/UI/Check.lua`, 26.52.57): a tick, or with `radio` one of a few choices, with its words;
  `c:Put(words, width, on, tip, enabled)`. Flow Buttons and every page of Flow HUD use it (`ns.ui.ChoiceLines`, `Modules/UI/ChoiceLines.lua`: lines of choices and rows of ticks, in cards with a heading each where a page has many: `lines:Cards`, 26.53.239).
- `ns.ui.Bar(parent, { name, area })` (`Modules/UI/Bar.lua`, `ns.bars`, 26.53.93): every bar of Flow's, in the one style the player picked
  (`ns.db.bars.style`; flat until then). The styles are the registry `barStyle` (`BarFills.lua`, drawn by `tools/make-bar-fills.ps1`; never another add-on's or the game's art).
  `ns.bars.Set(key)` gives every bar made so far the other picture at once: the fill's region and colour stay, so what's anchored to it does too.
  `ns.bars.Fill(texture, r, g, b, a, area)` is for a plain texture used as a bar. `ns.bars.OnChange(fn)` hears of a change. `area`: a part's own style
  (`ns.db.bars.areas[area]`, `BS.SetArea`, read first by `BS.Pick`): `plates` and `frames` have one on screen, `threat` goes by `plates`. The game's own frames are never restyled.
  (26.53.252) **Thin bars:** `BS.High(region, units)` is told a height (by the bar itself, and by `BP.Line` where the game won't say one: nameplates) and gives a bar of up to
  `BS.THIN` pixels the style's `thin` picture; `like = region` for a bar or texture as high as another. **A picture that can't be loaded** (`BS.Loads`) is the flat one,
  noted once under "--- problems"; the "bar style" lines of the diagnostics show what the game answers for a file that's there and one that isn't. **Trying:** `BS.Try(key, area, root)`
  shows a style on the bars inside of `root` only and saves nothing, `BS.Try(nil)` puts them back. `BS.Choices(root, up)` are the pages' three rows.
- `ns.ui.Drop(parent)` (`Modules/UI/Drop.lua`, 26.53.252): a dropdown for many to pick from by eye: `d:Put({ words, swatch, tip, items }, width, up)`; in `ns.ui.ChoiceLines` a row with
  `drop = def`, on Flow's page a `settingsSection` row with `drop = def`. Its list is `ns.menu:Open(rows, { under = region, up })`; a menu row's `swatch = fn(texture)` paints a strip at its
  right, and `try = fn(on)` runs as it's pointed at and again (false) when it isn't any more or the menu goes.
  Lint refuses a status bar made anywhere else.
- `ns.ui.Tabs(parent, opts)` (`Modules/UI/Tabs.lua`, 26.52.125): a row of tabs one line tall, `row:Put(list, width)`, `row:Choose(chosen, lit)`,
  one frame a key in `row.tabs`. `U.TabFit` (pure) says what fits: names, numbers or icons alone. The Flow Router's professions use it.
- `ns.ui.FoldSign(texture, folded)` and `ns.ui.Drawer(parent, opts)` (`Modules/UI/Drawer.lua`, 26.53.167): the + or - of a heading that folds (the Flow Router's, the Flow Tracker's,
  Flow Seller's and Flow Quest Log's), and the bar and light panel of a heading that opens like a drawer, in `ns.theme.DRAWER`'s tints. `d:Put(top, lid, bottom)` writes only what moved.
- `ns.priceChart.AltClick(region, itemOf)` (`Modules/Items/PriceChart.lua`, 26.52.68): Alt + click on a row, line or button of
  Flow's that shows an item opens Flow Prices instead of the region's own click. `PC.WorksOn(owner, id)` says whether that click works on what a
  tooltip belongs to (such a region, a bag slot, a row of the auction house's lists): the item tooltip's words go by it. `PC.Held()`
  is the keys held, for tests to stand in for.
- Flow Prices' zoom (26.53.118): `PC:Fill` reads the item once into `PC.got`; `PC.Draw` draws it, `PC.zoom` steps in (`PC.ZoomMost`, `PC.ZoomFrom`, `PC.InView`, pure), and a
  turn of the wheel only asks for `PC.Draw`. The plot takes the wheel only while Ctrl is down (`PC.TakeWheel`): a frame that takes it takes every turn, and without Ctrl it's the
  game's. Do the same for any window where only Ctrl + wheel means something. The zoom isn't saved; a `testAside` puts it back after a self-test.
- `ns.ui.DragRows(list, opts)` (`Modules/UI/DragRows.lua`, 26.52.52): rows you drag into another order. `U.DropAt` (pure) says
  where a thing let go lands; the name goes with the mouse and a line shows the place. Flow Planner's stops use it.
- Flow Unit Frames (`Modules/UnitFrames.lua`, `ns.unitFrames`; pull request 77, review 0.35.981; off until
  ticked, `ns.db.screen.unitFrames == true`, and with it off nothing is made, registered or touched):
  `SecureUnitButtonTemplate` buttons for the units of `C.KINDS`, made out of combat
  only (`UF.pending` waits for `PLAYER_REGEN_ENABLED`), shown and hidden by `RegisterUnitWatch` (so a fight
  can't block it; at `PLAYER_REGEN_DISABLED` edit mode's placeholders hand back to it). Each frame has its
  own listener, `RegisterUnitEvent` for its one unit (`UF.EventsFor`), registered only while on; somebody's
  target (`UF.OF`, no unit events) and the range are read every 0.5 s on a timed
  `ns.perf.SetOnUpdate`, casts by their events. What the game allows, and why it's built so: [UNIT-FRAMES.md](proposals/UNIT-FRAMES.md). (26.53.174) In parts, `Modules/Frames/`:
  - `Choices.lua` (`ns.frameChoices`, C): `C.KINDS` (the frames), `C.FIELDS` (what can be chosen, each with its options), `C.FIRST` (each one's first value by kind), `C.Spec(kind)` (all of them, chosen or first).
    Saved only where it differs: `ns.db.screen.unitFrameLook[kind][field]`, per character. A choice more is a row in `C.FIELDS`: the page and the self-tests follow. `C.Copy(from, kind)` (26.53.176) makes one like another. A field with `least` and `most` (26.53.317: width, height, a row's length) takes any number between them; its options are a few to click (`C.Sizes`: four, the kind's default always one of them) and `C.Own` is what the page's "Own" box goes by. `C.Put` keeps a value and tells nobody, for a drag. A kind more is a row in `C.KINDS`, with a shape, a first place and the game's frame it stands in for (`UF.SHAPE`, `UF.DEFAULTS`, `UF.STOCK_OF`) and made-up people (`SM.PEOPLE`); its button is made the first time it's shown.
  - `Draw.lua` (`ns.frameDraw`, FD): the full look. It is a nameplate's drawing (`S.New`) with a layout of its own (`f.layout = { Place, Words, Signs }`), so health, casts, level, signs and picture are one code; `FD.Lay` (pure) says where all stands. `FD.Use(f, spec)` turns one full or slim.
    Slim is the nameplate's own layout in the shape `UF.SHAPE` gives its kind.
  - `Widths.lua` (`ns.frameWidths`, FW; 26.53.280): `width` is the bars'; a picture stands beside them, as large as the frame is high (`L.taken`), and makes the frame wider. `FW.Keep`, after each `UF.Fit`, moves the frame by half of what its picture grew, so the bars stand still:
    a place belongs to a lean (`FW.Lean`: + at the left, - at the right), `saved.point[5]`, or the default look's. `FW.Carry` turned the widths of before into the bars' once per character (`screen.unitFrameWidths`); where the picture was held below the frame's height, `unitFrameLook[kind].most` keeps it so until a height or a picture is chosen.
    The areas of buffs and debuffs, the click, edit mode's outline, sides changed at the screen's edge and a raid's columns go by the whole frame. A width may be any number from 30 to 400 (`C.Fits`); the page offers the usual, the default and yours (`C.Widths`).
  - `Back.lua` (`ns.frameBack`, FB, 26.53.177): an error in one. Whatever draws, places or listens goes through `timed` or `run` (one button), `guarded` (its part of `UF.Apply`) or `step` (nothing a frame hangs on), never by itself; the first three end in `FB.Broke(kind, err, f)`: `UF.GiveBack` (the game's own, through `ns.fade.Give`), `UF.PutAway` (Flow's), noted (`ns.fallBack.Note`), said once; `FB.off[kind]` until the next `/reload` or a new tick (`FB.Again`).
    In a fight the button stays, blanked by its alpha, with `FB.Plain` on it. The drawings and cast bars shared with the nameplates have `slip(err)`: whose error it is. The tests break each on purpose in a world of their own (`UF.Fresh`, `Modules/Tests/FramesBack.lua`).
    What a frame can do without is an extra (26.53.255, `FB.EXTRAS`: line, picture, signs, power, cast, glide, auras; combo points and a druid's mana in `Extra.lua`): `FB.Extra(what, fn, ...)` runs it, one error switches off that alone on every unit frame (`FB.Down(what)`), and only the rest (name, health, power, place) ends in `FB.Broke`. A new one is a row there, with what takes it away, and a way to break it in `Modules/Tests/FramesExtra.lua` (a self-test asks for it).
    The name's colour is `ns.nameTone`'s (`UF.Side`, 26.53.264), asked again at `UNIT_FLAGS` and `UNIT_FACTION`; a name inside the health bar stays white. With a picture the level goes where `Q.Spot` has it (`levelLook` in `Frames/Draw.lua`).
    No power at all (26.53.270, `UF.Powerless`): the game hides `UnitPowerMax` of every creature, and `UnitPower` too except for a unit that has no power of that kind, so a 0 that can be read beside a hidden most is "none" (`has.powerless`: `FD.Lay` gives health the room).
    A creature without mana has rage, 0 of 0, and both hidden (26.53.275; 189,599 lines of 553 kinds in the combat logs, whose advanced part says each one's power): so a creature's rage is none, by the kind of power, which isn't hidden (`UF.PowerKind`). Of any other hidden power the words are as strong as the game's own share says (`NU.WhileAny`, a curve: nothing at 0). Never ask for a nameplate but by `O.PlateOf`: the game refuses `targettarget` and its like with an error.
  - `Corner.lua` (`ns.frameCorner`, CO; 26.53.317): the lower right corner of a full frame's handle (`opts.corner`). `CO.To` turns the size of the whole frame into the bars' width and health's height (`CO.High` tries `FD.Lay`), settles on another piece's edge (`CO.Near`) and lays out that kind only (`UF.Shape`); `C.Changed` when you let go. `CO.Say` says both sizes, the bars' and the whole frame's: Width is never the rectangle you see.
  - `Auras.lua` (`ns.auraArea`, AR): one area of icons. Auras are hidden from add-ons in a fight, so the game fills it: an `AuraContainer` (`AR.NewBox`), told a filter, a count and how an icon looks. Nothing may be anchored to it (its size is hidden), so an area's room is worked out by `AR.Plan` (pure). Refused: `AR.can = false`, `AR.stats.why`, and Flow draws what it's told itself (`AR.Update`).
    "In a row" (26.53.317, `debuffRow`, `buffRow`): `AR.Plan` takes `spec.row` ("fit", "all", a number) and `spec.free`, the room round the frame, which `UF.Rows` works out from the screen and from all that's locked together with the frame (the tie's `rows`, asked by Ties.lua once everything is where it belongs). `AR.Along` and `AR.Free` (pure) choose the way a longer row runs, or cut it. What's past the frame's end is `plan.past`, not in `AR.Room`: what's locked to the frame stays where it is, and the row keeps off it.
  - `IconTime.lua` (`ns.iconTime`, IT; 26.53.241): the time on such an icon. Flow never knows it in a fight, so it only tells the icon's
    cooldown which letters (a font by name, a part of the icon: it grows with it), where, and by which rule to write (`IT.Rules`, tried on plain numbers
    by `IT.Right`; the game's own short words where it answers otherwise). `IT.Show(cd, size, pixels)` leaves them out where they couldn't be read.
  - `Squeeze.lua` (`ns.frameSqueeze`, SQ; 26.53.250): the cast bar inside (`cast = "in"`). `FD.Lay` has its room in the frame's height always (`lay.inside`) and gives it to health and power by `has.squeeze` (0 at rest, 1 casting); `SQ` moves that from one to the other, holds it `SQ.HOLD` seconds after a cast, and `SQ.Settle` jumps there for somebody else.
    Only Flow's own bars change size, never the button, so it works in a fight. Power's letters and a cast's go by their own bar, `FD.Letters` (26.53.289), which goes by "Height" alone. Health's are one size, `FD.LETTERS` (26.53.285), whatever the height, the cast or the kind of power: anything that goes by the bar breaks either "the same height, the same letters" or "a higher bar never smaller ones". Too short a bar: `FD.Fitting`, fewer numbers. `FD.Inside` is what icons standing on the frame keep off.
  - `Extra.lua` (`ns.frameExtra`, FX; 26.53.245): what only some classes have: combo points (`PC.Now` counts, `S.Combo` draws, both the nameplates') and a druid's mana in a form. Each is a field of `C.FIELDS` with `class = { ... }` (asked and kept only for those: `C.For`) and a line inside the frame:
    `FD.Lay` takes its height from health (`now` says which show), so the frame never changes size. `FX.Takes(stands)` names the game's own that go meanwhile (`UF.StockPlan`'s third argument; the rest of `UF.EXTRAS` stays the game's). Two `fallBack`s, "combo points" and "druid mana", each give back just its own.
    The numbers of power are `OWN.Power` (where) and `UF.PowerText` (what), written by `BP.Health(..., true)`.
  - `Acts.lua` (`ns.frameActs`, AC): what you can do for somebody, from the class's rotation (`groupBuffs`, `dispels`) and the spells you know: `AC.Kinds` what you can remove, `AC.Spots` the buffs to look for, one for each group of rules that exclude one another.
    The game finds a buff by spell number: `AC.IDS` has the ranks by name; a number Flow didn't have is learned out of a fight (`ns.db.screen.buffNumbers`). A new group buff for a class: a row in its `groupBuffs`, and its ranks in `AC.IDS` (a self-test asks for them).
  - `Signs.lua` (`ns.groupSigns`, GS; 26.53.175): the buffs you give, on party and raid (`buffWhich = "watch"`). `GS.Say` (pure) says what a sign shows. In a fight an add-on can't know whether a buff is there, so Flow's "missing" sign lies under and the game's own icon
    (an `AuraContainer` slot for those spell numbers) covers it while the buff is there. Where nothing covers it and the game won't say, it's "unknown", never "missing".
  - `Sample.lua` (`ns.frameSample`, SM; 26.53.175): made-up people, for the page and for Flow Edit Mode. `SM.casting` and `SM.full` (26.53.205) are the two ticks; who shows samples hears of a change through `SM.OnChange`. In edit mode `UF` poses each frame (`posing`, `pose`): nobody there, somebody made up; somebody there, them, with `SM.Fill` filling their areas to the most they may hold.
  - `Raid.lua` (`ns.raidFrames`, RF; 26.53.175): eight of the game's `SecureGroupHeaderTemplate`, one a group, so that somebody who joins or changes group in a fight gets a frame without Flow touching a secure button. Their five buttons are made ahead
    (`startingIndex`), a group a turn (`RF.Build`), when you're first in a raid. Flow hears who a button has from its "unit" attribute (`RF.Given`, `UF.Take`) and draws. The party's frames go by a state driver then (`UF.PARTY`).
  - `Page.lua` (`ns.framePage`, PG): the page Unit frames of Flow HUD, drawn from `C.FIELDS` and `ns.style.CHOICES`; All (`PG.ALL`) has what isn't one frame's: which there are, the game's own (`PG.GameRows`), lock, Default places. "Reset to default" and "Copy from" keep what was there in `PG.before[kind]` (`C.Take` / `C.Give`, `UF.Sizes` / `UF.SetSizes`) for Undo, until the window is closed.
  - `Hide.lua` (`ns.frameHide`, HD; 26.53.207): what of the game's own goes, a tick each (`HD.WHAT`; `screen.unitFrameHide[key]`, nil follows the unit frames' tick). `HD.On(key)` is your tick, `HD.Stands(key)` whether Flow shows the same now, `HD.Why(key)` the words when it doesn't. Unit frames, party and raid go through `UF.StockPlan(stands, hides)`; buffs and debuffs through `HD.Buffs()` under a fade key of their own, with Flow Unit Frames off too. Call `HD.Buffs()` (or `B.Told()`) after anything that shows or stops showing the player's. The game's raid frames go out of a raid as well; `UF.RaidCheck` gives them back when a fight starts before Flow's are made.
  - `GameMenu.lua` (`ns.frameMenu`, GM; 26.53.207): "Edit Flow's frames" in the game's unit menus, by `Menu.ModifyMenu` only, added at the end: nothing of the menu is read, kept or moved, so Set Focus and Target carry no mark of Flow's.
  - `Modules/BuffsFight.lua` (`ns.buffsFight`, BF; 26.53.207): Flow Buffs' debuffs in a fight. Reading them is refused then, so the game's own list for add-ons (`AR.NewBox`) fills rows made of Flow Buffs' parts (`B.Parts`, `B.Shape`). It hangs from the screen, never from Flow Buffs, so the strip can't become protected; made and placed out of a fight (`BF.Follow(strip, lay, o)`, `lay` = `B.Layout`'s answer for the debuffs), in sight only while a read comes back nil (`BF.See`). `BF.Ready()` false: the game's own debuffs stay.
  The secure button (`UF.Extent` is its size) is only what's clicked: the drawing hangs on it, never it on
  the drawing. `UF.Mark`: a raid mark the game hides is drawn only where the unit's nameplate shows one. Numbers the game hides are given to the bar as they are (`fillBar`) and never
  tested; a hidden "in range?" goes to `SetAlphaFromBoolean`.
  The game's own frames (`UF.STOCK`) are touched only while the frames are on and the second tick, "Hide the game's own player and target frames" (`unitFrameHideGame ~= false`, on at first since 0.35.993), is:
  through `ns.fade` (`UF.FadeGame`), each only for a kind of Flow's that stands (`UF.StockPlan`: go, stay; `UF.STOCK_OF` by kind; `UF.EXTRAS`,
  what Flow has none of, stays; so does the game's cast bar, which may sit in your frame when it's locked to it, while Flow's own frame has none: 26.53.284). `UF.Lines()` (in the diagnostics' "--- top bar") has a line for each (26.52.19). Moved
  and sized in either edit mode (`ns:MoveHandle` with `editAlso`, `UF.EditingNow`: Edit buttons or Flow Edit Mode; the wheel: `UF.ScaleFor`); places in
  `ns.db.screen.unitFramePlaces[unit] = { point, scale }`; one that's locked to another has no `point` (`Ties.lua`). An offset counts in the frame's own size, so every new size goes through `UF.SizeTo` (or the handle's `h:ScaleTo`), which keeps the middle where it is on the screen (26.53.227). First places: `UF.DEFAULTS`,
  measured by the self-test "ties: the first places at every usual size" (each at its fullest, five sizes of screen): run it after changing one. Pure helpers are covered by
  `Modules/Tests/UnitFrames.lua`. (0.35.1004) A right-click on a frame's handle opens `UF.MenuRows(unit)` (which kinds stand:
  `unitFrameShow[kind] = false`, `UF.Shows`; text mode; `UF.Resize`; lock: `unitFrameLocked`, the handle's `off`); every
  `unitFrame*` choice but the on switch is per character (`UF.PER_CHAR`, adopting the account's the first time).
- A fight's start (26.53.259, `UF.ToFight` in `Modules/UnitFrames.lua`): in edit mode only what the game is about to lock is done in it (who shows a button, the raid's base); what's drawn follows in turns, the rest after the fight (`UF.Turn(true)`). `ns.fade` does nothing for the same asked again, looks through the parts of what it hides a share at a time (`F.Share`), and takes `F.FIGHT_MS` at most for them as a fight starts or ends.
- `ns.fade.Set(key, names, on, { deep, keep })` (`Modules/Fade.lua`, 0.35.1002): the one way Flow puts a game frame out of
  the way it stands in for (Flow Top Bar's strips for the XP and reputation bars, Flow Unit Frames): alpha 0 and no mouse,
  begun and ended out of a fight only (waits for `PLAYER_REGEN_ENABLED`), never Hide(), moved or reparented (taint); each put
  back as it was once no key asks (`F.Step`, `F.Wanted`). (26.52.19) It is kept away: `hooksecurefunc` on that frame's
  `SetAlpha` undoes the game's at once, in a fight too (`SetAlpha` isn't protected on Forever; the mouse calls are), and a
  look a second catches the rest; a frame still showing after `F.SHOWS` looks is a problem of kind "game frame". `deep`:
  its parts' mouse too; `keep`: parts that stay (`SetIgnoreParentAlpha`). `F.New(world)` makes one over stand-in frames for the
  tests; `F.Say(name)` is a frame's diagnostics line (own alpha, drawn alpha, what put it back last), printed for every frame Flow Top Bar
  faded and for the unit frames. (26.52.24) Its calls go to the widget's own method (`native`), past a mixin's of the same name: the
  game's item buttons have a `SetAlpha` that dims only their picture. A problem is a frame that is up and drawn (`GetEffectiveAlpha`). Forever's own UI source, to check a frame's name, parent or what sets it: GitHub, Gethe/wow-ui-source, branch `forever` (read it, don't copy it). Flow Top Bar's strips: `IB.DrawProgress`, `IB.ProgressParts`, `IB.FadeGame`.
  (26.53.301) *Animations of the frame's own* draw over its alpha without a `SetAlpha` call, and `GetAlpha` doesn't tell while they play (the game's cast bar after a broken cast, the XP bar's
  container fading in). While a frame is away both ends of every alpha animation whose target is the frame itself are 0 (`SetFromAlpha`, `SetToAlpha`: kept by the animation, not by a Lua field, so no
  taint; not protected, so they come back in a fight): it plays as long as ever, and what the game does at its end is done. Never stop one, and never touch a switch of the game's such as
  `playCastFX`: its bar would stay up. `world.plays` (`HookScript` on `OnPlay` and `OnFinished`) sets ends the game has changed, counts for `F.Say`, and learns the alpha it leaves the frame with. One
  made later is found within `F.DEEP` looks. Glows and shakes of its parts are left alone: they're see-through with the frame. Tests: `Modules/Tests/Fade.lua`.
  (26.53.79) What a help tip hangs from isn't faded, or is put back, till the tip is gone (known tips looked at once a second, new ones looked for every `F.DEEP` seconds, out of a fight): `world.held(stays, frames, deep)`, `K.Spared()`, for everyone who fades by `ns.fade`.
  (0.35.1014) The minimap with Flow Top Bar: `IB.MinimapMode` (game, at first: untouched; popup: faded by
  `IB.PopFadeGame` and moved under the location item by `IB.PopMove`, out of a fight, closed on `GLOBAL_MOUSE_DOWN`
  elsewhere unless pinned; game: untouched). Items may carry `click` (return "menu" for the options) and `clickTip`.
  (26.53.208) The zone and the world map: `IB.ArmZone` lays `ns.mapOpen`'s secure button over the item while the mouse is on it, with `opts` (the eighth
  argument of `O.Arm`, described at the top of `Modules/Nav/MapOpen.lua`): `closes` arms it with the map open too, `ctrl` leaves the plain click to the minimap in the bar, and
  every other click, the tip and dragging a free bar go back to the item. `IB.FollowArmed` keeps it on the item after each layout. A click that left the map as it was says your key
  (`IB.SayMapKey`) and is counted in the "zone:" line of "--- top bar" (`O.ToggleLine`). In a fight nothing is armed: the item's own click says the key.
  (0.35.1052) The clock: `IB.ClockMode` (`infoBarClock`: server, local, both), `IB.ClockText`, `IB.NextClockMode`; its "clock:" diagnostics line.
  (0.35.1051) `IB.Lines()` is the diagnostics' "--- top bar" (Diag.lua): which game frames and functions exist (`IB.Presence`).
  (26.53.254) `IB.ArmOver(btn, kind, o)` is that for any item (kind: one of `O.BUTTONS`; `shift` in `o` makes it Shift-click's, `shown` asks about another window than the map).
  `Modules/InfoBarQuests.lua` (`ns.infoBarQuests`): the `quests` item, by `ns.quests:LogCount()` -> quests, most: the one count (the game's own, without hidden ones), which
  `FreeSlots` is made of too; nothing stands on the bar till `ns.routeReady.LogIn()`. An item that shows one of a few things in turn takes `IB.NextOf`, `IB.NameOf` and the
  `choice` rows (the clock, the free slots: `IB.ROOM_MODES`, `ns.db.screen.infoBarRoom`). The bank's free slots are `ns.banker.BankFree(true)`, from the record SkillPlan.lua keeps of it.
  (26.53.75) `Modules/InfoBarProfs.lua` (`ns.profBar`): the `professions` item, a tile a profession from `A.ProfessionSlots()` (the slots with the game's skill line and modifier). `PB.Sort`, `PB.State` (top, cap, open; the cap rule is `ns.profDrawer.Capped`), `PB.Words`, `PB.Lines` are pure. A click is `PB.Click`: `C_TradeSkillUI.OpenTradeSkill(skill line)` / `CloseTradeSkill` through `PB.Game` (never ShowUIPanel, never the spell: Fishing's would cast a line), Flow Professions where the game refuses, nothing in a fight. Left off: `ns.db.prof.barOff`, per character. What gives the bonus: `PB.Gives` (Fishing's reader, `ns.fishSkill`).
  (26.53.203) The dot on one: `Modules/Crafting/ProfNear.lua` (`ns.profNear`). Its next rank can be learned now and close by. What, from whom and whether you can is `CC.Way(prof, true)` (CraftCap.lua; `true`: below the cap too), a trainer's or a quest's, never a book's; a quest in your log goes by its own steps in `N.allSteps` (`PN.QuestStep`: the nearest that waits for nothing), so what the ticks or a mode leave out counts. `PN.Close` (pure): on within `PN.YARDS` in your zone, off past `PN.LEAVE`, whatever the zone. Asked again when an event marks it (`PN.dirty`) or after `PN.AGAIN`; every `PN.EVERY` seconds only the distance, not in a fight or a dungeon, nor with the item off the bar. `PN.Tip` is the tooltip's two lines, `PN.Row` the menu's (`CC.Take(prof, true)`), `PN.Line` the diagnostics' ("--- top bar").
  (26.51.5) `IB.AfterLayout` follows each layout: `IB.DrawBagSlots` (the bag strip, child of the bar; swaps through `IB.BagAction` / `IB.BagCall`, `PutItemInBag` / `PickupBagFromSlot` on `IB.BagInvSlot`, refused in a fight; 26.52.75: the profession pouch, `IB.POUCH`, the game's `Enum.BagIndex.ReagentBag`, and the keyring, `IB.KEYRING`, -1 on Forever, not classic's -2; `IB.OpenKeyring` tries `IB.KeyringWays` in turn, `ToggleKeyRing` then `ToggleBag`, looks whether its window came up and keeps what it tried in `IB.keyringLast` for the diagnostics) and `IB.PlaceHearth` (`FlowInfoBarHearth`, a SecureActionButtonTemplate on UIParent, never on the bar, laid over the icon out of a fight with `type1` from `IB.HearthAttrs`; `PostClick` right: the options). Durability: `R.Slots`, `R.CostGuess` (`ns.db.repairCost.rate`, per character, learned at each repairer, `R.NoteCost`), `R.Threshold` / `R.SetThreshold` (`ns.db.sell.repairAt`).
  (26.51.3) The game's own windows: `IB.OpenGameWindow(what)` tries `IB.OPEN[what]` in order through `IB.CallGame` (a button's `Click()` or the game's toggle; never ShowUIPanel; refused in a fight). Minimap launchers: LibDBIcon's objects, then named buttons on the minimap passing `IB.IsLauncher` (never pins: `IB.PIN_WORDS`). Reputation: `IB.WatchedFaction` reads `C_Reputation.GetWatchedFactionData` (`IB.RepFromData`) or `GetWatchedFactionInfo`; the "rep:" line (`IB.RepLine`) has both raw answers.
  (26.53.199) What the watched reputation is good for: `Modules/Quests/RepGood.lua` (`ns.repGood`). The strip's tooltip and the `rep` item's both take their lines from `IB.RepLines` (`RG.TipLines`; four at most, the lists with Ctrl). `RG.Ask` works it out over frames when a tooltip asks, and again only when the log, level, gear, skills or standing changed (`RG.Stamp`, `RG.Due`); nothing starts in a fight or a dungeon. Quests: `RG.Index` (every quest whose reward touches the faction, by the quest source's `rep`), then `W.Kind` says what each is to you; pure: `RG.Quests`. Vendors: at `MERCHANT_SHOW` `RG.ReadShop` reads each thing's tooltip, the only place this client says a standing is needed: "Requires Argent Dawn - Honored", or "Requires Honored with this faction.", whose faction is looked for in the vendor's own tooltip and left out when it isn't there. Kept in `ns.db.facts.repSells[faction] = { at, items[itemID] = { s, p, t }, who[npcID] }`, shared by your characters, bounded (`RG.Tidy`). What you could use: `RG.Use` (the judge of `Modules/Nav/ZoneRewards.lua`, `ZR.E`). "--- reputation" in the diagnostics.
- `ns:MakeMovable(frame, save)` (`Core.lua`): Ctrl-drag for ordinary panels (`ns.MoveKeyDown`: the one place that says which key moves things). `save.point` is written after a drag and read back to put the panel back after a screen change, so `save` must read back: a panel that keeps its place under a name of its own passes `ns.PointIn(function() return ns.db.x end, "myPoint")` (26.51.43); one that can't goes on the problems list.
- Buttons edit mode (0.35.858, `Modules/ButtonsView.lua`, `ns.buttonEdit`): one switch, the Flow Buttons window open.
  `ns.buttonsView:Open(at)` (a button's number, or "all"), `BE.Enter()`, `BE.Leave()`; the window's OnHide calls `BE.Off`, and
  `PLAYER_REGEN_DISABLED` calls `BE.OnFight` (drags finished first: `ns.FinishMoves(atFight, editOnly)`,
  `MoveHandle.lua`). While on: `ns.buttonPreview.ShowAll(true)` shows every button with its words, and a
  `ns:MoveHandle` made with `opts.edit` (the buttons, the cooldown row) is up, drawn and draggable with no key
  held (`ns.ButtonsEditing`, `ns.MoveKeyFor(opts)`); `opts.menu` opens the button's right-click menu from its
  handle, and a click on it opens that button's tab (`opts.pane = "buttons"`, `opts.paneAt = b`). Ctrl no longer moves those; other frames still move on Ctrl. The small
  icons beside every button ask one question, `ns.buttonPreview.PressesUp()` (button 1's through `Q.Shows`'
  `up`), so all of them linger after a modifier is let go.
- `ns.theme.LOGO` (`Modules/Theme.lua`, 0.35.827): Flow's logo, `Modules/Nav/Art/FlowLogo.tga` (64x64, made
  from `art/logo-candidates/4-three-currents.png`). Use it for what stands for Flow itself (the world map's
  Flow button, the minimap button, the Flow Tracker and Flow Router title bars, `## IconTexture`); other
  views keep an icon of what they're about.
- `ns.windows` (`Modules/Windows.lua`, 0.35.817): how Flow's windows stack, so one is always wholly
  above or under another. `ns.theme:TitleBar(parent)` registers a parent made on UIParent
  (`W.Register(f)` for a window without a title bar). A window lives in `W.STRATA` (DIALOG), unless its
  own strata is one `W.KEEP` keeps (full-screen overlays; MEDIUM, under the game's windows, only for a window
  named in `W.UNDER` (Flow Tracker, Flow Boss Drops) or registered with `ns.windows.Register(f, { strata })`,
  0.35.966: a window that set none was left under the others); it is toplevel and `W.Raise`d when shown, clicked (`GLOBAL_MOUSE_DOWN`: a click on any
  of its rows), dragged, or shown again by a click (Flow Quest Line from a row of Flow Quest Log).
  Raised: every child in its strata goes above the top child of every other shown window there,
  children kept at their level relative to the window (`W.SetBase`); near `W.CEILING` they're packed
  down again (`W.Pack`). `W.Above(a, b)` says whether a is wholly above b. A child's level is always
  its window's plus something, never an absolute number. 0.35.823: a window shown or refilled by a
  click (`W.ShownAgain`, a hook on every window's `Show()`; `W.Refilled(f)` for one refilled without
  it) comes forward, and again a frame later (`W.Flush`, after the game's own raise of the window
  clicked); it remembers the window it was opened from (`W.OpenerOf`) and closes with it
  (`W.Closed`, on OnHide). Each raise first lifts the title bar and what lies on it (the close X)
  above the window's other contents (`W.LiftBar`, `W.BarParts`). 0.35.920: a window with views or pages
  is **one** window: every page is made inside it (Flow Auctions' Sell and Buy lists, `P.Page(hub)`,
  `T.Page(hub)`), never a window of its own docked beside or under it, which is raised apart and lies
  behind or over the rest. Only `Windows.lua` makes a frame toplevel (lint), and the self-test "windows:
  no Flow window is made inside another Flow window" fails on a registered window inside another.
- The click-casting card (`Modules/ClickHint.lua`, `CH.Layout`, pure, 26.53.113): the card's size and where its rows stand come from the same few numbers, measured at every look with `ns.textFit.FullWidth(fontString)` (nil while the game doesn't know the width yet). A card sized to its words does the same.
- `ns.textFit` (`Modules/TextFit.lua`, 26.52.1): a button's words stay inside the button. Every button with words
  that `ns.theme.PanelButton` makes is watched from the start, and every other one in a Flow window when the window
  shows (a hook on `W.HOOKED.OnShow`): words that don't fit are drawn a step smaller (`F.SCALES`, `SetTextScale`),
  else cut with "..." by the game and shown whole on hover (added under the button's own tip). The fit is undone the
  moment the words change and done again a frame later, so code that sizes a button to its words measures them
  whole. A button that places its own words (two points) or a secure one is left be. Each sweep also checks
  (`F.Check`) for words past a button's edges, words that nearly touch both (`F.Near`, 26.52.35) and a label running into
  a button beside it, and notes each on Flow Problems (kind `overlap`, the window's title). A page inside a window is
  swept when it comes up (`F.SweepSoon(page, name)`: Flow Auctions' Sell page never was). `F.Need(b, pad)`: how wide a
  button has to be for its words (`P.SizeButtons`). `F.CheckLinks(win)` (26.52.22) does it for links (Nav.lua's
  `uiLink`, `flowLink`): past the window's edge, or over another. Pure: `F.Plan`, `F.Overlap`, `F.WordsBox`, `F.Past`.
- Bars under the Flow Tracker (`Modules/Nav/RouteTracker.lua`, 0.35.901): a bar that hangs under the
  tracker (the custom route bar, the quicker-way bar) never anchors itself; it calls
  `ns.routeTracker.Hang(bar, order, away)` and `RT.StackBars` lays the shown ones one under another
  by order (lower: nearer the tracker), again whenever one, or the tracker, shows or hides. `away(bar)`
  places it while the tracker is hidden. A bar with words that wrap is as tall as they are (`BR.Fit`).
- `ns.hoverList` (`Modules/HoverList.lua`, 0.35.857): lists you point along (Flow Router, Flow Tracker,
  Flow Quest Log, Flow Quest Line, Flow Dungeon Quests, menus) never fall back to the default between
  rows. `HL.Cover(row, pitch, height)` stretches a row's mouse area over the gap to the next row;
  `HL.New(name, clear)` gives a list `Enter(row)` / `Leave(row)`, and `clear()` (back to your step)
  runs only `HL.GRACE` (0.15 s) after a leave with no other row entered. A new list that does something
  on hover uses both; the self-test "hover list: neighbouring rows' mouse areas touch" checks the lists.
  `HL.WidestGap(rows, all, heads)`: the space a heading stands in between two groups of rows is no gap (26.53.43).
- The Flow Router's head (`Modules/Nav/MapOverlay.lua`, 26.52.64): `M.HeadLayout(titleHeight, wp, prof, tabs, drawer, way)` says where your
  waypoint's line, the heading "On your way", the one line for professions, their row of tabs, its drawer, the steps done in passing and the rows go, each under the one before, and `foot`, where the panel round "On your way" ends; `M.HeadFit` how many rows fit.
  `updateList` asks once the title has its final words. A new standing line goes in there, never at a height of its own.
- `ns.profTarget` (`Modules/Nav/ProfTarget.lua`, 26.52.64): where your professions send you now, one answer for the
  profession arrow and the minimap's pointer (`updateProf`), the Flow Router's professions line, its tooltip and the map.
  `PT.Now()` -> `{ kind = "node" | "step" | "here", goal, point, d, spot, next, pointer }` or nil; `PT.Pick` is the rule,
  pure. `PT.Stop(T)` is what the map draws for it: a plan entry that isn't on the route. `M.HoverProf(line)` shows it
  while a line is pointed at (`M.KeepProf` follows a new target), `M.HoldProf()` after a click.
- `ns.profDrawer` (`Modules/Nav/ProfDrawer.lua`, 26.52.108; tabs since 26.52.125): your professions at the top of the Flow Router, one
  `ns.ui.Tabs` row: the profession step (`PD.STEP`, `PD.StepTarget`), then each of `ns.zoneGather`'s
  (`Modules/Crafting/ZoneGather.lua`, `ZG.Now()`: a list a profession, kept 2 s), and the drawer under them. The drawer opens after
  `PD.REST` on a tab with the mouse come to rest (`PD.STILL`), on the next tab at once when the mouse came along the row (`PD.Along`),
  after `PD.AIM` when it came down or up through it, and closes `PD.CLOSE` after the mouse has left row and drawer. A click keeps it open
  (`ns.db.nav.profPinned`) and the steps move under it; another tab's lies over it, as tall at least, so no step moves; `PD.Collapse` closes all. A kind's places are a plan entry
  that isn't on the route, `M.HoverStop(stop)`, held by `M.HoldProf(stop)`; `goal.fill(tooltip)` marks such a place as no
  step and writes its tooltip (MarkTip, MobSpots, `M.NodeClick`). `M.MakeProfRow`'s line is there while the tabs are off (`PD.Covers`).
  (26.53.61) Something with no place known is a state of its own, not "nothing pointed at": `M.HoverStop(nil, what, why)` sets `M.none`, the
  words on the map, and `P.empty` (`MinimapPin.lua`); both maps draw nothing until it's left. Steps, groups and the professions' line go the same way (`M.OffPlan`, `M.NoneWhy`).
  Which mobs are beasts is in no data Flow reads: `ns.db.beasts[npc number] = name` keeps each one the game shows
  (`ZG.See`), Questie says where it lives, `ns.db.dropLog` what skinning gave. Questie's leather drops come off
  corpses, not from skinning: never show them as hides.
- `ns:MoveHandle(button, opts)` (`Modules/MoveHandle.lua`): for secure buttons (the Flow key),
  which can't be dragged themselves or moved in a fight: a handle over the button while Ctrl is
  held, out of combat; drag to move, mouse wheel to resize. `ns.RestorePlace` puts it back. `opts.corner` (26.53.317) gives it a lower right corner to drag (`{ on, to = fn(w, h) -> words, done, tip }`), `opts.about` a line of its own in the tooltip.
  (26.52.75) A frame that shows one thing more at a time stays the size of its first and gives its real extent as
  `frame.FlowBox` (`ns.BoxOver(box, first, last, dir)`): the handle covers that. `h:ScaleTo(size)` sets a size as the wheel does.
  (26.53.211) `opts.tie` makes a piece one that can be locked to another, and others to it (`Modules/Ties.lua`, `ns.ties`, T; its head says
  what's in `opts.tie`): unit frames and a raid's base (`UF.Tie`), Flow Buffs, Flow Cooldowns. A tie is `{ to, side, at, off, gap or more, level, lean }` (`lean`: both pictures' part when it was locked, so under or over each other a picture that grows moves no bar, `T.Skew`; 26.53.280) in
  `ns.db.screen.ties[key]` (`false`: dragged free; nothing: its first tie, `T.FIRST`, unless it has a place of its own), per character. The
  piece the mouse was over while you dragged makes it (`G.Picked`, `s.pick`), else what it's set against or stands right beside (`T.Would`,
  `T.Dropped`; 26.53.230). One that can be tied lines up with only a few (`G.Few`; `opts.tie.group`, `twin`). A party pet's `level` holds while
  the one it hangs from stands beside its own of the party (`T.Level`, `T.OWN`). What's tied at a side goes to the other when the screen ends there (`T.Swings`, `T.swung`, never saved, not in a
  fight; 26.53.234), a frame's own areas of buffs and debuffs too (`opts.tie.swing`, `UF.Swing`). Places are worked out (`T.Hang`, pure, by `T.Box`:
  the frame and the room it takes at its fullest) and each piece is hung from the screen, never from another: a secure frame anchored to Flow
  Buffs would lock Flow Buffs in a fight. Call `T.Apply()` (or `T.Later()`) after anything that places or sizes a piece or changes how much it
  may show. Secure ones wait for the end of a fight. `ns.db.screen.tieSpots[key]`: where it last hung, for when what it hangs from is off.
  (26.52.111) Having a handle makes a frame one the alignment lines (`ns.guides`, `Modules/MoveGuides.lua`) line up with: `ns.MovePieces`,
  no list of names. They go by `ns.BoxOf`, leave out what moves with the dragged one (`G.MovesWith`), and keep `G.TOUCH` where two
  meet, less the empty room a box has inside its edge (`frame.FlowPad = { b = 5 }`). `frame.FlowRefit()` is called while it's
  dragged, for one whose layout follows its place. The choice "By its place" says what that comes to (`ns.ByPlaceText`; 26.53.248): a bar hands `Menu.GrowParts` its
  own rule as `place`, and Flow HUD looks at it while it's open (`P.Watch`). A frame that shows more than its own size gives a `FlowBox`; nothing else is needed.
- `ns.problems.Note(kind, where, text)` (`Modules/Problems.lua`): what went wrong, kept once with a
  count (`ns.db.diag.problems`), in the diagnostics and `/flow problems`; shared as `E^problem`
  records scrubbed by `ns.problems.Safe`. Feed it from any check that finds trouble by itself.
  (26.53.159) An error that ends a job of `ns.perf.Spread` goes there by itself (`ns.problems.Job(name, err, co)`), whatever the job's `done` does with it: don't note it again in there. A runner with a coroutine
  of its own calls `Job` too; a test whose made-up job fails stands in for it.
- The one pass over the quest data's people (`S.ReadNPCs`, `Modules/Nav/Services.lua`) keeps them in `S.NewFound()`, a list for each of `S.KINDS`; a flag of `S.FlagsFrom` with no list (the trainers') is passed over, and one who can't be read is counted (`S.said`, "--- places: the quest data").
  (26.53.29) Blocked frames whose names differ only in their numbers, with the same call and words, are one entry (`P.Family`: `StanceButton#:SetShown()`;
  `e.lo`, `e.hi` the numbers seen, `where` "StanceButton1 to 10:SetShown()"); `P.Fold` does it for rows saved before.
  (0.35.938) A Lua error's record keeps the lines of Flow's files it was called through (`e.chain`, "called
  through:" in the list; `P.Chain` over a debugstack, file names and line numbers only, so nothing to scrub):
  the game's error handler asks `P.ChainNow` (Diag.lua), and code that catches its own errors runs through
  `P.Call(fn)` (an xpcall with `P.Handler`) before `P.Caught(err)`, as the arrow's ticker does. Not in the
  shared `E^problem` record.
- **Who touched the action buttons** (26.53.67, `Modules/BarTaint.lua`, `ns.barTaint`): reads only. `BT.CALLS` are the game's functions that make its buttons
  work before the call comes back (macros, spells put on a bar, bindings, settings); each is watched by `hooksecurefunc` and kept with the add-ons' lines it came
  through (`BT.From`). `W.Look` asks `issecurevariable` of `action` and `AutoCastOverlay.autoCastEnabled` of the 96 buttons: every 2 s out of a fight, as one begins
  and ends, right after such a call (4 a frame). The first look is only where it stood; a change after it goes to `ns.db.barTaint.turns` with what ran before, and
  out of a fight to the problems list. A blocked action (`W.Blocked`) keeps all of it, the line of Flow's that asked (`BT.Blame`, 26.53.281, from the stack of Flow's own handler: a function called through `pcall` is "UNKNOWN()" to the game), the errors the game's error window took (whose file only: that window keeps an
  add-on's mark, and an error in the game's own button code reads it) and Questie's own notes with its debug mode on. `BT.Measure` finds out in whose name this client
  lays a mark, on a table of Flow's own. `BT.New(o)` makes a watch with a clock, buttons and an `issecurevariable` passed in: the tests use that. A new call of that kind: a row in `BT.CALLS`.
  What 29 Dec showed: all 46 blocks were in six changes of form in a fight (`SPELL_UPDATE_ICON`, every button's `Update()`), the mark laid some time in the 100 s before the first (none at the change of form before that).
- **Help tips** (26.53.79, `Modules/HelpTips.lua`, `ns.helpTips`): the game's yellow "Got it" tips, only read. (26.53.80) The game's list of them can't be read (`CreateFramePool` keeps
  it behind a stand-in), so `HT.Finder(issecurevariable)` looks for them: `F.Look(frames)` goes through the parts of the frames Flow wants out of sight and of what those are in, for a frame with a tip's own fields; `F.Tips()` asks
  those found so far how they are now (`{ tip, parent, on, who }`; nil when this client's tips are another kind: the diagnostics then give their fields, names and types only). `HT.Held(tips, stays)` is every frame they hang from. A tip an add-on puts up (`HelpTip:Show`) has that add-on's mark
  on it, and the game reads its whole list of tips while it updates the bars: `ActionBarController_UpdateAll` goes over every button, and `OverrideActionBarButtonMixin:EvaluateTutorials`
  calls `HelpTip:HideAll`. Its run is marked from there on, leaves the mark on `StanceBar` and `CURRENT_ACTION_BAR_STATE`, and in a fight its changes are refused, until a `/reload`: Questie
  12.23.0's "The Journey has been rebuilt!" did that (confirmed on 30 December: the hint put away with `/questie journey` and a `/reload`, not one block came in an hour of dungeon fights). Never call a function of `HelpTip`, hook it, or hide, move or write to a tip or what it's a child of with `Hide()`: hiding closes it, in Flow's name.
  `HT.New(o)` is the watch that tells the player once (`ns.db.helpTips.told`, per character): a bar blocked (`HT.IsBar`), Questie blamed, a tip of its own up this session and `HT.HintSeen` false
  (`journeyHintsSeen.entry`, read with `rawget`: AceDB makes a section when an ordinary read finds none). `HT.Lines` stand under "action buttons".
- **Which press a lower rank came from** (26.53.67, `Modules/Rotation/Ranks.lua`): `R.Blame` names a Flow press only if it was set to that spell (`R.Sets`: a name, a
  number or a macro's text); else `CC.HoldsNow(id)` (ClickCheck.lua) names the click binding that holds that very spell number.
- **What still casts an old rank** (26.53.71, `Modules/Rotation/OldRanks.lua`, `ns.oldRanks`): one list from one pure function, `O.Find(src)`: a spell each with the
  places that hold it (`click`, `bar`, `macro`, `seen`), for every class, from Ranks.lua's book of best ranks. A click on a macro counts by what the macro casts. Only a macro
  that names a rank: likely meant, so last; one that names the best rank too is left out. Bars are left out while `spellbar.upgradeRanks` is off. `seen` is a lower rank that went
  off with no place found, only while the clicks can't be read whole. `O.List(rest)` keeps the list until `O.Dirty()` (spells, a bar slot, macros, clicks, that setting): no timer.
  The advisor `oldRanks` shows a row a spell; a click puts the best rank on a bar slot (`O.PutOnBars`, `NS.PutOn`, never in a fight) or opens
  the game's Click Casting with Flow's panel (next): `O.Todo(e)` says which an entry needs, and its `arm` lays the secure button over the row. `/flow ranks fix` is `O.Fix`: the bars at once, the panel for a click.
- **Flow Click Casting** (26.53.144, `Modules/ClickCasting.lua`, `ns.clickCasting`): a small panel beside the game's own Click Casting window; ClickCheck.lua does all the reading and writing. `C.Say(src)` (pure) makes what it
  says: a headline, a row only for a click that doesn't cast your best rank (with the spell whose macro `C.Take` hands out, or why there is none), Flow's macros on no click, and lines for Ctrl. It doesn't repeat the game's list, and
  recommends no click for anything. `C.Take` makes or corrects the macro first when it has to. What a press would do is `CC.Sync({ dry = true })`, kept by `C.Look()` until `C.Dirty()` (spells, macros, clicks, either of the game's
  windows opened or closed): no timer. `asked` tries again what the game refused: `CC.Sync` reads each macro back, and words still as they were before the write are `refused`, while words the game keeps a little differently are
  `odd` (right, never written again). The panel comes and goes with the game's window (`CC.Watch`, a frame of Flow's inside it: `C.Opened`, `C.Closed`); by itself it has a button that opens that window, or why not (`C.Way`).
  Until 26.53.144 it was a window with a line for each click and macro: with everything right it was a big table with nothing to do.
- **How Flow opens the game's Click Casting** (26.53.144, `Modules/ClickOpen.lua`, `ns.clickOpen`; read in the client's own interface code, 1.60.1): its Save hands the window's list to `C_ClickBindings.SetProfileByInfo`, which is
  marked `HasRestrictions`, and that list is built as the window is shown: shown from add-on code it carries the add-on's mark. So Flow never calls `ToggleClickBindingFrame`. Only two things open the window: `/clickcasting`, and
  the button on Options, Key Bindings (`Settings.ClickCastInitializer`), whose row is made anew each time that page is drawn. A secure button of Flow's (`FlowClickOpener`, type `click`) lies over Flow's own button while the mouse is on
  it, out of a fight (`O.Arm`, as Nav/MapOpen.lua does). On the press its PreClick opens the page (`Settings.OpenToCategory`, the documented call, which makes the game build the page itself through `SETTINGS_PANEL_OPEN`, a
  synchronous event), finds the row (`G.Row`), looks for an add-on's mark on everything the press goes through (`G.Marked`), and only then points the button at the game's. The game sets the row's `data` right before its button's click
  script and `tooltipFunc` right after it: both clean means the script was set clean. That script closes Options and opens the window. A mark: the press isn't passed on, and Flow says to type `/clickcasting`, for the rest of the session.
  Ruled out: calling the toggle (the mark), a secure button of the macro type (Forever ignores it), the secure `menu` type and a type of our own (can't be shown clean; the second drops to add-on rights), filling in the
  chat line (marks it), a game button that's always there (none). Left to show in the game: that the page is built unmarked when an add-on asks for it. If not, `G.Marked` stops it there.
  `/flow clicking` can't do it: a typed command is no press on a secure button. It shows the panel, whose button can.
- **What came of it** (26.53.144, ClickCheck.lua): "--- clicks" says how the window was last opened (`O.WayNow`: by Flow's tab, by hand ...), clean or marked and by whom (`CC.NoteWindow`), and whether a change went through, its Save was
  refused, or it closed unsaved (`CC.SaveWords`: the saved list as it opened against the one after, the window's `pendingChanges`, a blocked `SetProfileByInfo`). A change saved is looked for again in the first whole list after the next
  reload (`CC.CheckKept`). Nothing of the game's is hooked. A marked window is also said in the panel, in red, before anything is changed.
- **Reading the click bindings** (26.53.71, ClickCheck.lua): `C_ClickBindings.GetProfileInfo` gives every binding while you play and only Target and Open menu as you log out or
  reload, when the diagnostics are written (the game keeps one list a specialization and a bare one for none). `CC.Now(why)` -> list, whole: the last whole list of the session
  when the game's is bare, unless the Click Casting window was closed since (`CC.Watch`, a frame of Flow's inside it). `CC.ReadLines` puts each reading that differed in "--- clicks".
  Flow doesn't write them: `SetProfileByInfo` is marked `HasRestrictions` in the client's own documentation, as `ExecuteBinding` is; what that refuses an add-on isn't said there.
- **A click holds a macro by its place in the list** (26.53.71): that's what the game's window hands over, and the list is sorted by name. Whether the client moves the binding along when a
  macro is made or deleted before it can't be read from its interface code. So `CC.SafeName` names a new macro to sort after every one held ("Flow Rebirth" where "F Rebirth" would
  stand before "F Regrowth"), `CC.Sync` takes one back at once if a click then runs another, and `CC.FollowMacros` counts which happened (`ns.db.clickMacros.moves`: went along, or
  stayed), with a chat line and the problem "click macro" for a click that runs another macro than before.
- Walked paths (`Modules/Nav/Nav.lua` `N.Converge`, `Modules/Nav/MapPaths.lua`): the learned trail network
  (`ns.db.nav.graphs[cont]`: x, y, adj, t, indoor, and w = how often each point was walked) is
  joined where tracks run closer than `N.JoinRadius()` (weighted middle, indoor apart) after login and
  every `N.TIDY_EVERY` new points; `N.graphVersion[cont]` changes when it's rebuilt. MapPaths draws it
  from one thing made ready over frames (`P.Ready(g, cont, mapID, rest)` -> `{ pr, joins, paint }`, handed to `P.Draw(got)`, 26.53.192: never
  asked for again as the draw begins, or a step walked meanwhile makes it all anew in one frame; another map or a tidy meanwhile: from the start),
  on the world map (a tick in the map's Flow button, `ns.db.nav.mapPaths`). A full network (6,000 points) is said
  (`N.NoteFull`: the log, the problems list) and tidied at once.
- Walks (`Modules/Nav/Walks.lua`, 0.35.630): every walk as walked, never tidied, apart from the
  network: `ns.db.nav.walks[cont].tracks = { { t, s } }`, a point every `W.STEP` yards, each step two
  characters (`W.Decode` reads a track back). The oldest go past `W.MAX_POINTS` a continent. It's
  the raw material: anything that turns walks into paths can be run again on it, in game or
  offline (`tools/path-lab.ps1`: thicken the tracks into roads, fill small holes, thin to middle
  lines, prune short dead ends, keep the shortest ways between known places; a picture of each
  stage). The diagnostics' "walks" section counts points per zone. Since 26.53.170 a track also holds marks, three characters
  each (`W.Mark`): "~" the place's name at each change (a number in `walks[cont].names`, "map:sub-zone"), ":" the seconds since
  the last one, once a minute and after a stand of `W.STOOD`. Read tracks only through `W.Read` / `W.Decode` / `W.Count`.
- Trail levels (`Modules/Nav/TrailLevels.lua`, `ns.trailLevels`, 26.53.170): trails that cross on the map but not in the world.
  One rule, for every map, from the walks alone, as the game gives no height. Round each 8-yard spot you've walked, every time you
  came through is a pass (`TL.At`); passes that share an end of the circle are one way, and so is all that's reached from there, so
  one walk that turns joins two ways for good (`joined`). Two ways left apart are believed to be on two levels by `TL.Judge`: the
  doubt is 0.8 for each pass after the first of each, less when one is always walked in one line (under 2 yd wide, four passes),
  when both are indoors, when a loop was gone round in and out, and when the game's names differ all along; 0.25 is the most. "cross"
  is two ways through each other in 32 yd; "over" is two on one line for 24 yd or more, apart at both ends (48 or 56 yd). Unsure
  means one place, as before.
  **Measured** on 83,000 points of real walks (31 December 2026, `tools/trail-levels.ps1`): 551 places where two ways go through
  each other and no walk turned; 12 believed apart. A bridge is walked 0.8 to 1.5 yd wide over 64 yd, an open road 2.3 to 17: that
  tells most. By place (such crossings / believed apart): the Undercity 6 / 3, Thunder Bluff 7 / 2 (two more bridges were walked only
  twice, and wait), Thousand Needles 14 / 4, Orgrimmar 2 / 0, the Barrens 6 / 0. None looks plainly wrong: ten look right, one (in
  Desolace) can't be told from the picture, and one is right only in part: in the Undercity's lift room a walk changes level in the middle
  of its pass, so some of the floor below is coloured too. The names kept from now on are there to settle that.
  Kept in `ns.db.nav.levels[cont] = { v, seen, list, joined, at }`; a background job (`TL.Start` / `TL.Slice`, never in a fight or a
  dungeon) looks at ground walked since (`TL.New`, `TL.Spots`) after every `TL.AGAIN` points. `TL.gen` rises with each answer.
  MapPaths draws it: `TL.Paint` says which joins of the network to leave out and which lines to draw instead, in `ns.theme.walkedOver`
  (a picture "made clean" doesn't show it). The arrow doesn't go by it yet, nor do PathClean and TrailWalk.
- Water, and what a way costs (`Modules/Nav/Water.lua`, `ns.water`, 26.53.225). The trail search counts in **yards of dry ground at your usual speed** (`N.EdgeCost`):
  a dry stretch is its length, a swim its length times `WA.Weight()` = the speed of your long walks (`N.TripSpeed`) over your swimming speed
  (`WA.Speed`, learned a character in `nav.swimSpeed` from swims of `WA.LONG` yards or more, the game's usual until then). Both are averages, so mounting or stepping
  into the water changes nothing. **A stretch's time** only makes it dearer, where it took longer than its length on foot (up to `N.COST_MAX`), never cheaper: in a real save
  (1 January 2027, 10,400 timed stretches) those walked nine times or more read 12 yards a second and up for 84 of 100 yards, where nobody rode. Points move as trails are joined
  and the shortest of many rough times wins. What's kept now is the yards you ran between two points over `N.RUN`, standing left out (`N.RanOn`). Old times can't tell water either: a swim in Aquatic Form is 7.1, a run 7.0.
  **Where the water is** is kept by place, squares of `WA.CELL` yards in `ns.db.nav.graphs[cont].water`, only the wet ones, so thinning, joining, cleaning and renumbering trails can't
  lose it and the raw walks have it too. `WA.Track` (from the arrow's look) marks a square you swim through and clears one you cross with ground under you; nothing in the air or dead.
  **Who goes by it:** `astar` (the arrow, `N.PathYards` -> what it counts for, and the plain yards), `TW.Net` (walks between zones, to gates and flight masters; worked out again when the weight drifts by `TW.SWIM_OFF`). Two spots in one zone are still
  the straight line there. **Steady:** `N.KeepWay` / `N.KeptWay`: ground within `WA.BAND` yards of the way you're on counts for `N.WAY_KEEP` of its length when it's looked for anew, until you're `N.WAY_LEFT` yards off it.
  `N.SwimAhead()` is the swim still to come, said on the arrow's line from `WA.TELL` yards. The diagnostics' "--- paths" says how much of each network is water, both speeds, and for the step you're on the best way and the next best with their times and swims (`WA.Ways`).
- Drops (`Modules/Nav/Drops.lua`, 0.35.728; a "fall" faster than anything falls is a teleport and no drop, `D.Real`, 26.53.25): ground you can go down but not back up. The game gives
  no height, so a fall gives a cliff away: `IsFalling` is looked at every `D.TICK` seconds, and a fall
  of `D.SECS` or more (not on a flight, not starting in water) is kept as
  `ns.db.nav.drops[cont] = { { tx, ty, bx, by, secs, n, t, water } }` (top, bottom, the longest fall,
  times seen; the same cliff again is merged, `D.Merge`). The trail search (`astar` in Nav.lua) asks
  `D.EdgeTest(cont)` (nil when the continent has none) and skips a join that goes up a drop or down one
  of `D.HURT` seconds or more (`D.Blocks`, through a grid of cells). Nothing is drawn (0.35.729: kept for routing only).
  The diagnostics' "drops" section and `/flow drops` list them, say whether the client
  has `IsFalling`, and count stretches walked `D.ONEWAY_LEAST` times one way and never back
  (`D.OneWay`): evidence only, not a rule.
- A held trip and a quicker way (`Modules/Nav/Nav.lua` `N.Commit` / `N.HeldTrip`, 0.35.631;
  `Modules/Nav/BetterRoute.lua`, 0.35.636): the step a hearthstone or flight the arrow suggested
  was spent on stays first (`N.trip`, saved per character, at most `N.TRIP_HOLD`). Meanwhile
  BetterRoute plans without the hold (`N:Options({ noHold = true })`) every `BR.EVERY` seconds;
  when that starts elsewhere and is `BR.SAVE` yards shorter, a bar under the Flow Tracker offers
  it: Show (the map's route preview, `ns.mapOverlay:Preview`), Take it (the hold ends), Keep mine.
  One offer a hold (0.35.940): what a hold was offered and your answer are on the hold itself
  (`N.trip.offers`, `BR.Rec`: saved, and carried by `N.Commit` when the same step is held again);
  after Keep mine, or `BR.IGNORE` seconds unanswered (`BR.Age`), another needs `BR.Better` (twice
  the saving and 1000 yd more); an offer on screen stays down to `BR.STAY`; `BR.On` / the
  settings tick turns offers off (`ns.db.nav.quickerWay == false`).
  The countdown (0.35.945): an offer is taken by itself after `BR.COUNT` seconds, as Take it would
  (`BR.Take("countdown")`). `BR.Tick(left, dt, state)` is the whole decision (pure): "off" (the tick
  "Take a quicker way by itself after 5 seconds" is off, `BR.Auto`, `ns.db.nav.quickerAuto == false`:
  the offer waits and `BR.Age` applies), "fight", "showing" (Show's preview), "hover" (the mouse over
  the bar), "unseen" (the bar not on screen), each of which starts it again from `BR.COUNT`, "run",
  "take". `BR.CountWords` / `BR.Text` are the bar's words, `BR.Burn` its shrinking line; `BR.Run`
  (every `BR.STEP` while an offer is up, from `BR.State`) drives it. `BR.Take` tells RouteWatch who
  took it (`RW.Took`, read once by `RW.Changed` through `RW.TookHow`): a click is your pick (no broken
  promise), the countdown's is recorded as theme `countdown` (counted and logged, not noted as a
  problem). Takes are counted in `ns.db.nav.quickerTakes` and shown by `BR.Lines`.
- Arrived, and every change kept (`Modules/Nav/RouteWatch.lua`, 0.35.704): within `RW.NEAR` yards of
  the step the route has you heading to, `N:Options` keeps it first until it's done or you're over
  `RW.FAR` away (after a step you picked, a held trip and an urgent step). Each change of first step
  (`N.NoteFirst` -> `RW.Changed`) is kept with the time, level, route length and what held it, in
  the diagnostics' "route changes"; going back and forth twice is noted in the problems list.
  A step that just became first stays first `RW.SETTLE` seconds (`RW.Settled`, 0.35.705) unless it's done.
  Broken promises (0.35.775): at each change `RW.CheckPromise` compares the old first step with where its
  trip started (`RW.trip0`): you got `RW.PROMISE_YARDS` nearer (or `RW.PROMISE_SECS` on the way), it's still
  on the plan, the new one isn't on the way (`RW.OnTheWay`) and isn't your pick -> a record with a theme
  (`RW.Theme`), counted for good in `ns.db.nav.promises`, the diagnostics' "broken promises" section, and
  a problem entry. A zeppelin or boat taken for a step holds it first when you land (`C.ride`, `C.RideState`,
  `goal.landFor`, Crossings.lua `C.Tick` -> `N.Commit(key, "zeppelin" | "crossing")`).
  (26.53.157) A step done where you stand (`RW.InPlace`: `goal.anywhere`, `goal.cast`) is never arrived at; a source of such steps
  sets one of the two. While you're casting it, it's frozen (`RS.CastsIt`). `RW.Landed` notes what a crossing was for as you land, and
  `RW.SentAway` counts a crossing away with half of it still to do as a broken promise (theme `crossing`).
- A mode or an order switched on and off (`Modules/Nav/ModeBack.lua`, `ns.modeBack`, 26.53.157): `MB.Look`, at the top of `N:Options`, compares
  what you chose for the route (`LP.Choice` without your picks) with the last plan's. Left: the step that leads is noted with that choice
  (`nav.modeBefore`, kept over a reload). Back at it: what led meanwhile is let go, and that step leads again (`MB.Noted` ends it), or is
  the one to keep when you're over `RW.FAR` from where you were. A new mode needs nothing but its `choice` (RouteMode.lua).
- Steps beside you (`Modules/Nav/Beside.lua`, `ns.beside`, 26.52.17): the last pass of `P:Plan`, on the route's own plan
  only (`OPT.beside`, from `B.Opts` in `N:Options`). When the plan's first far step (`B.FAR`) has steps within `B.NEAR`
  yards of you after it, those go before it if the unweighted walk is `B.SAVE` yards shorter (`B.Order`, pure). Under way
  (`B.Going` from `RW.trip0`, a trip spent on it, or `B.under`: kept over a reload and after a step on its way, 26.52.20) only steps adding `B.DETOUR`
  yards may, and the trip is owed its place after them (`B.owed`, `B.KeepKey`: the step `choose` keeps; both saved in `atLogout`, `B.Load`). First steps in
  `B.HOLDS` never move, but for the camp below. `P.beside` says what was done, so RouteWatch (`RW.PutOff`) and LoginPromise don't read it as a
  broken promise or a planner that ignored what was asked.
- Training (`Modules/Nav/TrainStop.lua`, `ns.trainStop`, 26.53.42). A step's kind (`N.StepKind`: its `routeKind`) alone says which tick it goes by:
  `N.IsProfessionStop` is kind `professions` (gathering, making, buying), split off by `N.SplitProfessions` when they have a way of their own; kind
  `training` never is. `N.ProfPlace(g, on, keep)` gives the place and the rule in words, for the split and the diagnostics (`N.ProfPlaceLines`).
  `TS.Mark` (from `N:Collect`) sets `goal.trainWhen`: `stuck` (at its cap: a step like any other), `passing` (optional, within `TS.DETOUR`
  yards) or `step`, and `goal.trains` (it can be done now). `TS.AtPlan` takes `optional` off again while a trainer is in your town (`TS.Same`: one
  walled city, or `TS.WALK` yards). `B.Camp` puts a `trains` step in the town you leave before the way out (`B.TRAIN_STOP`), but not once you're
  walking out (`TS.Leaving`, from where you came in). The step names one trainer: the nearest (`P:NearestFirst`) when it's built, the one the plan goes
  to after it (`TS.AfterPlan`, `point.npc`). `P:TrainersFor` leaves out the other side's (`P.OtherSide`), `SP.TeachTier` those seen without that tier
  (`ns.db.prof.tierLacks`, per character).
- What the arrow's second line says at a step (`Modules/Nav/StepSay.lua`, `ns.stepSay`, 26.53.91): `SY.Say(goal, kind, first, who, talking)` is pure, and nil means "You're here" as before.
  `SY.Role` says whom a step is done with, from its fields (`buys.from`, `fetch`, `bank`, `mailbox`), its key and its kind; a new kind of step with a person belongs there. Who stands at the spot is the point's `npc`
  (set it when you make the points), else the one of `goal.npcs` within `SY.NEAR` yards of it. `goal.thing`: the quest's giver or taker is an object, clicked and not talked to.
- A step's custom route entry (`Modules/Nav/Nav.lua`, 26.53.91): `N.CustomLink(goal, ctrl)` -> `{ text, tip, func, disabled }` is the one line for a step wherever it isn't a menu (the professions' drawer, the step card): do it first or add it, only it with Ctrl, or
  take off (`F.OffItem`). In menus it's `N.CustomStepItem`. What a picked step waits for (`goal.deps`, not `softDeps`) comes with it through every cut and stays on the route itself: `ns.picks.WithDeps` / `WaitedFor`, pure.
- A step's right-click menu (`Modules/Nav/StepMenu.lua`, `ns.stepMenu`, 26.53.42): `SM.Items(goal, o)` is the one list of a step's own entries, for the
  map's marks and areas, both windows' rows and the arrow; each adds its extras after it. `SM.ForQuest(id, o)` (26.53.214) is the same menu for a quest in a list
  (Flow Quest Log, Flow Quest Line, Flow Planner), whether it has a step now or not: never write those entries out again. "Open in WoW's quest log" (Open it, with Ctrl) and
  "Show on the map" have `arm(row)`: Menu.lua lays the game's own button over the row pointed at (`MapOpen.lua`), since Flow may not open those windows itself. In a fight the click names the key. `SM.AddProf` adds the profession's choices and folds the
  others; `N.OpenProfMenu({ goal, point, prof, owner })` opens both for what a profession's tab, line, arrow or mark shows.
  "Skip this step" is `N.SkipItem(goal)` (26.53.112), one entry with its three ways in `sub`: find it in a list by `skip`, never by its words. The saved table is still `ns.db.nav.hidden`.
- The camp you leave from (`B.Camp`, same file, pure, 26.52.66): run after the rule above, for the first `B.LEAVES` long ways
  (`B.FAR`) of the plan. Each leaves from a place: a travel step's own spot, else the first flight master or tower of the
  way (`OPT.air`'s fourth answer), else where the step before leaves you. Within `B.CAMP` yards of it, finished hand-ins
  (`goal.finished`) go before the way when coming back for them costs `B.BACK` yards (the whole walk with and without them) and
  stopping adds `B.STOP` at most; so does a step with `goal.emptiesBags` (the merchant, 3 free slots or fewer) whatever comes
  later; and, for a trip not begun, pickups and mailbox steps. The `_STAY` numbers are for steps already first, so nothing flickers.
  A travel step held only because you've arrived near it or stand at it (`o.held`, `RS.AT_IT`) doesn't hold them back; your
  pick, urgent, an open flight map and talking to its NPC do. The trip is owed its place whether begun or not (`owed.going`),
  and `FS.Target` asks `B.TripFor`, so its flight step stays on the route behind them. The diagnostics' "camp:" lines
  (`B.CampLines`, also logged when they change) name each hand-in there and why it was or wasn't put first; `B.CardLine` is the card's.
- After the keep-first rule (26.53.97): whoever leads once `P.KeepFirst` has answered (`P.keepWhy` `first` or `weighed`) is planned as
  asked first (`OPT.first`, `keptFirst`), so the passes after it keep it: the area rule builds the order anew. Those that may still put
  another first ask whether you're on your way (`onYourWay`): an optional step's drop, the quest log's room, the steps beside you. Each
  says so in `P.led` (`P.PASSES`; theme `pass`); a new pass calls `passed(name)` and has its words there. `OPT.keepElse` is the step
  to keep when another is asked first: it's weighed as ever if that one can't go first. `N.StepToKeep` has the last one that led when there's no plan.
  `P.KeepWords` is the rule's answer in words, on every change of first step (`e.kept`, "keep-first rule: ...") and broken promise.
- Settling and costly steps (`Modules/Nav/RouteSettle.lua`, `ns.routeSettle`, 0.35.852): a travel step first
  (`P.LeadsTo`: a flight or zeppelin step with `before`) has the step it leads to straight after it (`OPT.after`
  in `valid` and `greedy`, exempt from the zone, area and hub-pickup rules) and `FS.Target` reads that step,
  not whatever the plan puts second. Flow's own travel step (`OPT.release`) is let go only when the order
  without it saves `P.COSTLY_FRAC` and `P.COSTLY_YARDS` and that has settled; it then goes just before its
  step (`P.TravelLater`), else a step near you it put off is `P.travelHold.also`, a line on the flight's card.
  A costly step kept first (`RS.Costly`: a flight, a crossing, your hearthstone, a dungeon, a long walk out
  of the zone; `OPT.keepCostly` from `RS.CostlyNow`) needs the same margin in `P.KeepFirst`. A new first step
  shows only once it has won `RS.CONFIRM_PLANS` plans or `RS.CONFIRM_SECS` (`OPT.challenger` =
  `RS.Challenger`, `RS.Confirm`). Frozen (`RS.FrozenKey`, first in `N:Options` after your pick): the flight
  map open, talking to the step's NPC (`goal.npcs`), or within `RS.FREEZE_YARDS` of a travel step. The keep
  and its step always make the cut (`inCut`). A travel step that leaves while the step it led to is still on
  the route is a broken promise (`old.travel`, theme `travel`). The diagnostics (`/flow dump`) have "route settling".
  A flight step goes up only once its step has led the route `RS.TRAVEL_SETTLE` seconds and a later plan, with
  nothing waiting to settle in its place (`RS.TravelReady`, `FS.cand`, 0.35.853); the arrow's own way still
  leads to the flight master meanwhile. (0.35.880) Within `FS.AT` yards of the flight shown for a step, that
  flight stays its way whatever the quickest way says now (`FS.KeepHere`); a flight begins once in the air
  (`N.TripBegins`, `trip.begun`), a flight map's trip included (the TakeTaxiNode hook made its trip on the
  ground, so before 0.35.880 no flight from a flight master held its step); and the arrow's way isn't
  counted as flipping on a flight (`RW.HowCounts`).
- What a route may be made of after a load (`Modules/Nav/RouteReady.lua`, `ns.routeReady`, 26.53.236): `RR.Half` says what isn't in yet (your
  quest log, the quests done, the quest data, the steps gathered since; `RR.MOST` at most), and until then `choose` makes no plan and FirstWay
  says it. `RR.TooEarly` (26.53.244): nor are steps gathered (`N.GatherNow`) or the dungeons' runs worked out (`D:Runs`) before the log, the done quests
  and the quest data are in. `RR.RunsRead`: the dungeon runs on your route were worked out from all of it (`D:RunsFrom`); until then the "dungeon" source gives no
  step for them, however long it takes. `RR.Answer` has each source's last answer (`RR.Failed`). "--- first 30 seconds" in the diagnostics.
- A dungeon's entrance and its quests (`Modules/Nav/DungeonFirst.lua`, `ns.dungeonFirst`, 26.53.236). A dep that isn't among the steps counts as
  done, so a cut that takes a run's pick-up frees its entrance. **Anything that cuts steps in `N:Collect` is followed by `DF.Bring(now, before)`**
  (the ticks, the modes, the zones, the order), which puts back what an entrance still there waits for, and the crossing. `DF.Settle`, after the last
  cut, holds an entrance whose quest went missing all the same or while a source fails (`DF.TRIES` looks). `DF.Led` notes one that led anyway.
  Also there: where a giver stands (`DF.GiverAt`), one quest under several numbers (`DF.Twins`), the words for what's to fetch (`DF.FetchLines`
  from `D.ToFetch`). `run.unknown` are quests nobody is known to give. Numbers come from `D.Counts`, everywhere.
- What you chose for the route, and when (`Modules/Nav/RouteChoices.lua`, `ns.routeChoices`, 26.53.240): `RC.Mark` looks at your kinds of step, zones,
  dungeon runs, order and mode where a change by hand comes by (`N.Ticked`, `N.ByHand`), as the steps are gathered and as the first step changes, and
  notes what differs from the last look with its time. No setter has to say anything. "--- route changes" names what was chosen in the `RC.JUST` seconds
  before each change of first step ("just before: ...") and lists them all. `RC.Cut`, after the last cut: when one filter of yours (`RC.FILTERS`: kinds, zones, only
  the run) took `RC.MOST` steps or more and left `RC.FEW` or fewer, the Flow Tracker and the map say which (`RC.Row`, `RC.Line`).
- The first seconds after a load (`Modules/Nav/FirstWay.lua`, `ns.firstWay`, 26.53.151): no arrow and no plan until Questie can be read, the
  steps have been gathered once with it and the step first at logout is among them (`W.LATE` after that gathering at most; `W.MOST` in all). The
  arrow's two lines say what it waits for. `W.Waits()` is asked before `choose()`, `W.Say` after it; once the first step leads, `W.over` ends it
  until the next load. Your corpse, a waypoint and who you follow don't wait. It took the place of the intro on the arrow (Splash.lua).
- Over a logout (`Modules/Nav/LoginPromise.lua`, `ns.loginPromise`, 0.35.927): holds count only time in game. At
  `PLAYER_LOGOUT` (and a /reload) `LP.SaveLogout` keeps the time (`nav.outAt`) and the plan's first step with why
  it's held (`N.HeldWhy`: the trip, arrived, your pick, frozen, what `N:Options` forced) in `nav.atLogout`; at load
  `LP.Load` moves every hold saved with the clock (`nav.trip`, `nav.arrivedHold`) on by the time away
  (`LP.Shift`). For `LP.WAIT` seconds after the load the logout's step (or the step a travel step led to) is
  `OPT.keep` in `choose()` (`LP.KeepNow`), with the costly margin when it was a trip you spent something on
  (`LP.COSTLY`); after each plan `LP.Weighed` says kept or changed and why (`LP.Because`) in the log and
  `nav.logins`, and a lost step goes to `RW.CheckPromise` with `old.login` (theme `login`). The diagnostics (`/flow dump`) have
  "logout and login" (what was first at the last logout, this load's outcome, what's first now). (0.35.931) Each outcome
  has a cause (`LP.CAUSES`, `LP.Cause`): yours (a pick, or the order or custom route changed since logout,
  `LP.Choice` saved with the record, `LP.ChoiceWords`; the promise is let go and isn't a broken one), hold (the
  trip that held it had run out, `LP.HoldLost`), rule, or done. In a session `RW.trip0.choice` does the same:
  a change after you changed the route yourself isn't a broken promise (`RW.ChoiceChanged`).
  (0.35.938) While the logout's step is owed its place (`LP.Pending(present, now)`: its key, or "not on the
  route yet") `N:Options` holds no step first as "only just became first" (`RW.Settled`), and a flight step
  leads for the logout's step, not for the plan before: the first plans after a load come with a few steps
  only, and the one they put first was held for a minute, so the keep-first rule was never asked.
- Clean paths (`Modules/Nav/PathClean.lua`, 0.35.634): the same recipe as path-lab, in game, as background
  work (`PC.Start`: `ns.perf.Spread`, `PC.BUDGET` ms a turn, out of fights).
  Its input is the continent's trail network and walks, outdoors (`PC.Segments`), and the places
  Flow knows (`PC.Places`: steps, learned NPCs, flight masters). `PC.Build` (pure, with `rest` and `share` to do it in parts) returns joins
  `{ pts, w, len, keep }`, saved in `ns.db.nav.clean[cont]` with the recipe (`v`), when its walks were read (`from`) and how many trails.
  `PC.Due(cont)` (26.53.312) says why it's to be made, or nil: none yet, an older recipe (`PC.RECIPE`; raise it when the recipe changes), or
  `PC.REDO` points walked since. `PC.Ask` (the tick) and `PC.Check` (each draw of the map with it ticked) start it; `PC.State` is what the row says.
  One that fails isn't tried again until the tick is clicked. MapPaths draws it while `ns.db.nav.mapPathsClean`, and **never instead of a trail it
  has nothing for**: `PC.Gaps` gives the joins of the trail network with no road within reach, which are drawn as walked beside the roads
  (indoors always), and while it's due and lacks more than `PC.MISS` of the trails (`PC.Fits`) the map is as walked altogether. (Until then a month-old
  network was drawn alone, and a zone walked since was empty, with every bend asked of the game in one frame: 1.6 s on 2 January.) The drawing is made
  ready over frames (`P.Ready`) and drawn a slice a frame; one that fails is made anew without the roads (`P.roadsBroke`), never whole in one frame.
  The arrow still follows the trail network itself.
- Minimap tiles (`Modules/Nav/MapTiles.lua`, 0.35.633): asks the game, once a session, whether an
  add-on can load the minimap's picture of the land under you (`World\Minimaps\<continent>\mapX_Y`,
  `MT.TileOf`); the answer is in the diagnostics' "minimap tiles" section. Nothing is drawn from it yet.
- `ns.Placed(frame, restore)` (`Modules/ScreenChange.lua`): every frame you can move says how it's put
  back. Flow puts them back after login and when the screen or UI scale changes, and tells the game
  not to keep its own copy of where they are (`SetUserPlaced(false)`; the game's copy in
  `layout-local.txt` overruled Flow's). Save a place with `ns.PinToScreen(frame, point)`: from the
  nearest edge or the middle (`ns.EdgeAnchor`), never from the bottom-left corner. `/flow screen`
  lists them; `/flow screen fix` puts them back now.
- **What stands where in Flow Buttons** (`Modules/ButtonsView.lua`, `ns.buttonsView`, 26.52.57) comes from the registrations, no list
  in the window: an `AddCheck` with `window = "buttons"` says its `part`: a job's key (it opens under that job's tick, `V.Options(job, b)`),
  `"set"` (what the jobs go by) or `"looks"` (how they look), both on All buttons (`V.SetTicks`), or `"show"` (when a button shows).
  `short` is its words there (46 letters at most), the label stays for Flow Settings; `own = "..."` says the window has a control of its own
  for it (which), so it isn't drawn twice. `S.PartChecks(window, part)` lists them. A self-test fails on a tick with no part. The situations
  (View, Copy to, Reset presses, All situations) are `Modules/ButtonsSituations.lua` (`V.DrawPick`, `V.DrawStrip`, `V.DrawSits`). When a
  button shows is one choice a button (`ns.buttonsStay.Show(b)`, `SetShow(b, "hide" | "due" | "always")`).
- `ns.settings:AddCheck{ group, topic, window, part, short, label, tip, get, set, synonyms }` (`Modules/Settings.lua`): a Flow
  Settings tick in its group (`S.GROUPS`, by when you use it) and its topic (`S.TOPICS` and `S.PLACES`, by
  subject): the page is filed one way or the other ("Settings filed" at its top, `S.Filing`,
  `ns.db.settings.filing`; 0.35.850), each way its own page built once (`S.ShowPage`). `S.PlaceOf(def, filing)`
  says where a tick stands, filling one name from the other (`S.GROUP_TOPIC`, `S.TOPIC_GROUP`); the page's own
  rows are `addRow(group, topic, draw)` builders. A search box finds a row by its words, and by the names of the places it stands in filed either way (0.35.854) (`S.SearchMatch`;
  `synonyms` and `S.SYNONYMS` add other words for it); `window` ("arrow", "tracker", "buttons", "improvements", or a list) puts it in that
  window's right-click menu and not on the page ("Where a setting lives", below), `under` in the section of that name.
  No Flow menu opens in a fight (`ns.menu.CanOpen`), and nothing moves in one.
  (0.35.1046, pull request 78) Under Flow in Options > AddOns the left tree lists a sub-page for each topic of `S.TOPICS`
  and one for the suggested WoW settings (`S.SUBPAGES`: `id`, `title`, `keys` the places it draws,
  `keyBlock`, `suggest`; only those with something on them, `S.SubpagesInUse`: a topic whose ticks all went to their
  windows is left out, and `S.ROW_TOPICS` names the topics the page's own rows are filed under), registered
  with `Settings.RegisterCanvasLayoutSubcategory` (the older `InterfaceOptions_AddCategory` with `parent = "Flow"`
  otherwise). Each is built the first time it's shown, out of a fight (`S.ShowSub`, `build(parent, "subject", only)`),
  from the same `addRow` builders, so a tick is the same row on the main page and its sub-page; the keys and the
  search belong to the main page and General and Appearance only. `S:Open(section)` takes a sub-page's id.
  The developer-mode taps (`S.PageEnd`) are on the main page only.
  (0.35.714) `editMode = true` lists a tick in Flow Edit Mode (`Modules/EditMode.lua`, `/flow edit`): every
  Flow feature on at once, a box over each (`frame`: a global name or a function returning the frame;
  `editPlace`: the panel section), Show or Hide each, Done keeps it, Put back returns it. Only ticks
  whose off hides something belong there.
- Tooltips (`Core.lua`, 0.35.815): open every Flow tooltip with `ns.Tip(owner, anchor)` (the game's
  tooltip spot, or beside the owner on the side with room, `ns.TipSide`; always beside it with `owner.flowTipBeside = true`, 26.53.305, for a
  button of Flow's among things of the game's that have theirs beside them; kept on the screen) and add
  its words with `ns.TipLine(tt, text, r, g, b)` / `ns.TipLines(tt, { heading, lines... }, tip)`: every
  line wraps. **How wide it is** (26.53.257, `Modules/UI/TipWidth.lua`, `ns.tipWidth`): as its words when they're short, `ns.TIP_WIDTH`
  (some 55 letters a line) with sentences, `ns.TIP_WIDE` (some 85) with Ctrl or when it would be higher than half the screen; never over
  40% of the screen's width. `TW.Pick` is pure. The least width is asked for after `SetOwner`, which empties the tooltip and drops it, and
  settled in OnShow (`TW.Fit`, which also keeps it beside its owner and off the mouse); given back as the tooltip empties or closes.
  Ctrl down or up fits the one on screen again. Never `SetMinimumWidth` by hand. A tooltip a Flow frame opens with its own `SetOwner` calls
  `ns.TipOwn(tt, owner)` right after it, before its lines. One that still comes out wider than `ns.TIP_MAX_W` (an unwrapped
  line) is wrapped again as it shows (`ns.FitTip`; never an item's, spell's or unit's tooltip). Flow's lines under an item ask for room
  with Ctrl only (`TW.Room`). "--- tooltip width" in the diagnostics says whether the game took the widths.
  A list or grid filled again ends with `ns.TipAgain(rows, ...)` (26.53.76): its tooltip follows the click.
  What's under the mouse is asked with `ns.UnderMouse()`, and any frame Flow didn't make with `ns.MayRead(f)` and `ns.ParentOf(f)` first (26.53.77, `Core.lua`): the game lets no add-on ask some frames anything.
- A step's tooltip (`Modules/Nav/StepTip.lua`, `ns.stepTip`, 26.53.52): `N:FillTooltip` and `MK.Fill` show `ST.Overview` without Ctrl
  (title with number and yards, `ST.Do` or `ST.Things` a line a thing, the steps also there, (26.53.258) why in one line (`W.Short`), what's
  left of its quest besides (`T.Lines` with `brief`), `ST.Now`, the clicks, the hint; `ST.Layout` is pure
  and keeps it to `ST.ROWS`) and `N:FillDetails` with it, which is also the step card's text. A fact is said once: the quest's own steps only in its
  list, where the one you point at reads "this step" (`here`), what else is done in the area from `goal.areaWith` (`AR.CardLines`). What shows one calls
  `ST.Keep(owner, fn)`, so it's filled again as Ctrl goes down or up.
- Marks (`Modules/Nav/MarkTip.lua`, `ns.markTip`, 0.35.856): every mark Flow draws says what it's for, in
  the step's own words. `MK.Fill(tt, goal, { spot, yards, footer, head })` is the Flow Tracker's step
  tooltip (`N:FillTooltip`) with "Step 3, 240 yd (why)" above it and "Also here:" (the other steps within
  `MK.SAME_YARDS`, `MK.CAP` of them, Ctrl for all) under it; `MK.Own` for your waypoint, `MK.Node` for a
  herb or vein. The game's own map pin (Flow's on your step, GamePin.lua, or yours) and the flight master
  Flow rings (TaxiMark.lua) keep the game's tooltip: a `GameTooltip` hook adds Flow's lines after its
  "Map Pin" (`MK.OnGameTip`; overlays on a game frame: `MK.Overlay(key, fn(tt, owner))`). A new mark uses
  these, not its own lines.
- Step areas (26.52.96), three files. `Modules/Nav/AreaShapes.lua` (`ns.areaShapes`): a step's shape in the world's yards, worked out once and kept
  (`SH.Patches(goal, cont)`; for the world map `SH.Regions` (26.53.37): the same shapes, spots joined further apart the further out the map is and until about `SH.FEW` are left, each with its
  thick parts, and `SH.Strips` to fill them), whether a place is in it (`SH.Hit`), and the minimap's pixels to yards and back (`SH.ToMini`, `SH.FromMini`).
  `Modules/Nav/AreaColors.lua` (`ns.areaColors`): the one source of a step area's colour. `AC.Of(goal)`: the arrow's step the route's colour, any other one of
  `ns.theme.areas` (a list in each palette, less those too like the route's: `AC.Usable`), kept for each step and never shared by steps within
  `AC.NEAR` yards (`AC.Assign`); `AC.Hex` for a row's number (`N:FormatStop`). Draw an area or name it in a list with these, never `theme.route` or `theme.hover`.
  `Modules/Nav/AreaTip.lua` (`ns.areaTip`): pointing at the minimap. No frame lies over it: a ticker asks whether the mouse is there (`AT.Wake`), and only then
  a driver looks at which steps lie under the cursor (`AT.Look`, `AT.Steps` in order: the arrow's, the route's, on the way, your professions', off the route).
  It says so in its own tooltip, `FlowAreaTip`, beside the game's when that's up; it never writes into `GameTooltip`, and is silent over any other frame
  (`AT.Free`). `AT.lit` are the steps lit; `P.WhatToDraw` (MinimapPin.lua) turns those, or the row pointed at in a list, into levels (`P.LEVELS`:
  lit, plain, dim), and the world map has its own (`M.AREA_LEVELS`), its spots calling `AT.FillMap`. The world map keeps the last 60 shapes
  (`areaShape` in MapOverlay.lua) and only recolours them as you go down a list. Words: `AT.What`, `AT.From`, `AT.Role`, `AT.Lines`
  (pure). A new way for a step to be on the route needs a role there. Diagnostics: "areas pointed at" (`AT.DiagLines`).
- Menus (`Modules/Menu.lua`, `ns.menu:Open(items, opts)`): a row with `opens = true` opens a menu of
  its own, one level down. Every level below the first starts with "< <the level above>" and, two or
  more down, "<< <the first level>" (`Menu.BackRows`), in its folded sections' pop-outs too; going
  back pops out the section you came from. A section's title can name itself for that row
  (`backText = "All dungeons"`). `opts.home = { name, section, build }`: where a menu opened by itself
  belongs (a dungeon's menu: `D.Home()`); `opts.again`: builds its items anew when you come back.
  Don't add your own "< back" rows. (26.52.81) A row that is ticked and opens a menu takes `tick = fn` beside `checked`, `opens` and `func`: its
  tick is drawn as a box (`Menu.HasBox`), a click on the box or Ctrl + click on the row runs `tick` and the menu stays (`Menu.Tick`), a click on
  the words runs `func`. (26.52.73) A panel with more rows than the screen has room for scrolls (`Menu.Room`,
  `Menu.View`, `Menu.ScrollBy`; strips at its ends say how many more), and keeps its place when it's drawn again or gone back to.
- `ns.buttonTip` (`Modules/Rotation/ButtonTip.lua`): one tooltip for every Flow button. A button says
  what it casts (`BT.Register(b, fn)` -> `{ step, presses, key, locked, notes, more, menu }`); `BT.Show`
  lays it out: the spell's own tooltip, "Button N · key", why; holding Ctrl (or over its move handle,
  `opts.tip`), every press and why, what's coming up and how the presses work. Any tooltip about a step starts with
  `BT.Own(tt, step)` (its spell's or item's own; true when there is one: only then a rule or an empty line, and no name
  again: `BT.PressLine`, `BT.Does`). `step.tipItem`: the item to show when the press mustn't use it (an equip step). Rows
  with rules go through `ns.itemTip.TidyRules(rows, above)`: none first with nothing above, none twice, none last.
  (26.53.302) A small icon that is one press calls `BT.OverPress(icon, button, mod, step, click, anchor)` from its `OnEnter` and `BT.Hide(icon)` from its
  `OnLeave`, on all four buttons: the step's own tooltip, `BT.PressHead` ("Shift + MB5"), why (`BT.Why`: never the name or who again), and with Ctrl
  what a click does (`BT.PressRows`, pure). No step: `EP.PlaceTip`. Ctrl going down or up runs the icon's `OnEnter` again. A picture of a step
  elsewhere gives `ns.TipOnHover` the step as its third argument (Flow Buttons' presses).
- `ns.copyBox:Show(title, lines)` (`Modules/CopyBox.lua`): the Flow Copy window, text selected
  for Ctrl+C. Everything `ns:Print` says is kept for `/flow copy`. (26.53.120) The line under the text is `C.Say(state, key)`, pure: "Copied" only for a Ctrl+C or Cmd+C seen
  in the box (`C.Key`, `ns.hands.Command()`) with something selected. `C:View` opens it to read. `opts.about` names whose text it is, and `C.Old(about, words)` says it's out of
  date while it's up. A `testAside` gives self-tests a window of their own (`FlowCopyBoxTest`), so yours keeps its text.

### Flow Meters: a fight, all fights, a run

When they show (`M.WhenKey`): `combat`, `group`, `always` or `hide`. Hide is the one saved
`ns.db.meters.off` (0.35.963): the right-click menu's Hide, `/flow meters off` and the Flow menu's
Meters tick (`M.MenuTicked`: unticked exactly when hidden; `M.MenuClick`: tick → always, untick →
hide) all read and write it, and the choice under it is kept for `/flow meters on`. The run record
(`ns.meterRuns`) reads the game's counts by itself and keeps counting while they're hidden.

`Modules/Meters.lua` (`ns.meters`) shows the game's own counts (`C_DamageMeter`, and
`UnitDetailedThreatSituation` for threat): this client gives add-ons no combat log, so nothing is
counted from events, and pets are whatever the game's count makes of them. `M.SPANS` are the three
stretches a meter counts over: `fight` and `all` are the game's sessions (`M.ReadDamage`), `run` is
Flow's own record (0.35.937, `Modules/MeterRuns.lua`, `ns.meterRuns`, saved per character in
`ns.db.meterRuns.list`):

- **A run** is one stay in a dungeon, raid or scenario. Walking in is the same run when it's the same
  instance and difficulty and you were last inside less than `R.GAP` (30 minutes) ago (`R.Same`,
  `R.Enter`): so a death and the walk back, a `/reload`, a logout or a step outside don't split it.
  Another instance, a longer gap, the game's "has been reset" message, leaving the group while outside
  (`R.Check`), or "Start a new run now" in the meters' menu end it (`R.End`). The last `R.KEPT` (5)
  are kept, only those with a fight counted beside the one you're in (`R.Tidy`, 26.53.56); a run keeps its last `R.LOG_KEPT` (60) fights one by one (older ones folded into
  `run.old`) and at most `R.MEMBERS_MAX` (60) members.
- **A fight** is your own time in combat inside the instance, as the meters' "This fight" is. Flow
  reads the game's current count once a second during it (`R.Read`, `R.Sample`, keeping the biggest
  amount seen; a read that still shows the fight before is skipped, `R.Stale`) and once more 1.5 s
  after it, then adds it to the run (`R.Close`). So a run's totals are the sum of its fights
  (`R.Sums` = `R.LogSums`; the diagnostics say "they agree"). A fight nobody did anything in isn't
  counted; one the game hid all through is counted apart (`run.hidden`).
- **Taking part** (`R.PartRows`, `R.PartText`): per member, the fights the game counted damage,
  healing or an interrupt for them in (`fights`), out of the fights fought while they were in the
  group (`present`), and seconds active (their numbers grew; each gap credited up to `R.ACTIVE_GAP`,
  5 s) against those fights' combat time. Under `R.LOW` (60%) of the fights a member is marked red.
  Where the numbers were hidden during a fight and readable only after, the whole fight counts as
  active (`run.coarse`).
- **Dispels** (26.53.83, member field `p`) are read only once a fight is over (`R.AFTER`), so they count as taking part
  (`R.Took`) but add no seconds active. `run.p` marks a run that counted them from its start: without it "none" isn't claimed
  (`R.DispelText`). The spells behind a person's number (`M.ReadSpells`) are asked for only by the meters' tooltip and the
  diagnostics, never saved. Self-tests stand in for the game's meter at `M.Game`.
- **In the window**: inside an instance, or while a run is shown, a Fight / All / Run switch stands
  above the meters (`M.StripShown`); Run fills every count's meter from the run (`R.Rows`,
  `R.GroupValue`; DPS and HPS become the total over the run's combat time) and, with `cfg().takingPart` (right-click, Taking part, off at first: 0.35.993), puts "(fights/present)" after each name (`M.WithPart`; the heading's tooltip, `l.headHit`, says what it is)
  instead of the list of its own it had until 0.35.991. `/flow meters run`, `/flow meters runs`; the diagnostics' "meters"
  section ends with every kept run (`R.Lines`).

### The threat bar on nameplates (26.52.88, slim since 26.53.87, one line in one band since 26.53.276, a race since 26.53.300)

What the player agreed to, and the steps after this one: [proposals/NAMEPLATES.md](proposals/NAMEPLATES.md).

- `Modules/PlateThreat.lua` (`ns.plateThreat`, P): when threat shows, whether you're tanking (`P.Tanking`: `E.UnitKind`'s tank, else `P.Holds`: Defensive Stance,
  Righteous Fury), and one look for all the game's events in `P.GAP`. The look goes round while you fight or a bar shows (`P.Goes`), so it starts with the group's fight.
  A change of form or stance turns the bars round at once (`P.FormChanged`, `P.drawnAs`).
- `Modules/PlateTank.lua` (`ns.plateTank`, K): who the tank is, and who's asked about each mob. `K.Pick` (you, role, form, who holds most, your pet) and `K.Settle` (someone else
  has to lead for `K.LEAD` seconds) are pure. `K.now` is what a look goes by. In a raid only those with the Tank role are asked, `K.RAID_TANKS` at most.
- `Modules/PlateThreatBar.lua` (`P.bar`, B): `B.Read` turns one mob into a mode, `r.amount` (the threat of `r.who`, who has it: how long it all is), `r.mine` (how far along that your line is) and `r.vals` (the others', the gray band); `B.Style` says what a mode looks like; `B.Paint` draws it; `B.Shape` puts the line in the middle of the band in whole pixels (`B.Inset`: what shows over and under it).
  The modes: `hold`, `lost` (you're the tank), `pull`, `loose`, `onyou` (you aren't); the file's heading has each.
- `Modules/UI/BarParts.lua` (`ns.barParts`, BP; 26.53.156): the parts a plate or a unit frame is put together from, each of use by itself at any width and height; its head lists them all. The line round the bars (`BP.LINES`, `BP.Edge`, drawn by `BP.Behind`; the frames ask `ns.style.Line`, the nameplates `S.Line`, either through `S.LineOf`) and health's numbers as three ticks (`BP.MIXES`, `BP.NumberTicks`; less where it's narrow: `BP.Shorter`, `S.Fitting`, `FD.Fitting`, and `f.less` says what went) since 26.53.237. Whole pixels (`BP.PerUnit`, `BP.Px`), the gap (`BP.Gap`, `BP.Black`, `BP.Behind`), bars under each other (`BP.Stack`), words in a bar (`BP.Into`), a line at a share of it (`BP.NewNotch`, `BP.Notch`), health in words (`BP.Health`: amount, percent, both, full, ends). None reads a choice: whoever uses them says so.
- `Modules/UI/CastLine.lua` (`ns.castLine`, C; 26.53.156): a cast on any status bar. `C.Read(c, unit)` asks the game, `C.Run(bar, c)` and `C.Stop(bar)` run it (one `C.Look` ends all that are over, and a self-test starts with none under way: 26.53.279), `C.Color(bar, text, locked)` colours it. `C.Follow(bar, at)` moves a bar for something longer the same way (the whole batch in `Crafting/CraftBar.lua`, 26.53.158). Told from the cast's own start: a status bar keeps its value in a short number, and the time since the computer started, in thousandths, goes up in it by 64 or 128 at a time after some days. Hidden times go by the game's own timer for bars, or, if it refuses, glide with the game's smoothing; "--- nameplates" says which.
- `Modules/UI/NameTone.lua` (`ns.nameTone`, NT; 26.53.260): the colour of a name, by whose side somebody is on, for nameplates and unit frames. `NT.For(unit, class)` is the colour for a name (nil: white), by the choice `NT.CHOICES` (saved as the bars' style `names`): the game's `UnitSelectionColor` (`NT.Game`), else `NT.Guess(facts)` (pure), half way to white. Ask again at `UNIT_FACTION` and `UNIT_FLAGS`. A test stands in for `NT.Game` and `NT.Facts`. What the game gave for each kind is under "--- nameplates". On nameplates it's an extra (`names`).
- `Modules/PlateSlim.lua` (`ns.plateSlim`, S; 26.53.99): how Flow's own nameplate is drawn. Pure: `S.Lay` (where each line stands), `S.Px` (whole pixels, never less than one), `S.Words` (which
  numbers it has), `S.Share`, `S.NotchShare`. The choices are `S.LISTS` (words, letters, level, gap, size, combo, numbers, written, picture, line) and `S.Choose`, saved in `plateOwn` (`S.Carry` turns choices of before 26.53.223 into these). `S.Mode()` (26.53.223) is where the words stand: "health" (the first choice, 26.53.260; `S.Alone(font, thin)`, `f.solo`: health's numbers in its bar, cast, threat and points thin, the name's line for the level and name, or the spell while it casts), "above" thin bars (`S.Thin()`, one of `S.SIZES`), "numbers" in the bars, or "all" of them; for those two the heights come from the letters (`S.Inside(font, all)`). `S.SizeOf(f)` is one plate's (its own for a tall slim unit frame, else the chosen). `S.WRITTEN` is the one list for how health is written, the unit frames' too (`C.NUMBERS`); `S.Shorter` leaves out the total, then the amount, where the longest number there can be (`S.LONGEST`, `S.Column`) has no room. A share of threat is always your own, after the word `S.THREAT`; a hidden one is handed on with it, never looked at. Its cast line runs in every frame, only while something casts.
- `Modules/PlateSquare.lua` (`ns.plateSquare`, Q; 26.53.147): what stands beside it (a dark square until 26.53.153, plain signs since): at the left who it is, level, sign and raid mark, or a picture with the level in its bubble; at the right what you want of it (26.53.161), on `q.right`, which whoever draws the plate puts there. Pure: `Q.Tone` (the difficulty colour), `Q.What` (level and sign), `Q.Plan` (each one's place, the picture's too, how far each side reaches, `wide` and `far`, and the room always kept: the level's). `Q.Put(q, s)` draws them from `{ level, mine, class, mark, todo, now, framed, picture, over }`; the quest signs are Flow's own pictures (`Modules/UI/Art`, drawn by `tools/make-plate-signs.ps1`);
  `Q.Picture` a target's picture, still (round; `Q.Ring` puts the game's dragon frame round it, or a ring, `p.edge`, which `Q.Put` gives the level's colour: 26.53.164; whole pixels, `Q.Line`, within the picture's size; picture and ring cut by one shape of Flow's, `Q.Disc`, `tools/make-disc-art.ps1`: 26.53.213) or moving (a model: masks work on textures only and `SetClipsChildren` cuts rectangles, so it can't be cut round. Square since 26.53.202: `Q.Shape(p, square)`, as large as the round one and in its place, `p.edge` a line of one pixel in the level's colour, `p.ground` what the model fills; no dragon, so `Q.Ring` says false and the small sign stands on the corner). The shape goes by the choice, `p.square`: where the game won't give the model, the still one stands in the same square, uncut. **Corners** (26.53.253): `Q.Spot(what, side, size, mirror, past, square, most)` (pure; how far out: `Q.Away`, so that the share `Q.COVER` of a sign lies on the picture, 26.53.268: the one number to change; a nameplate's raid mark is `Q.MARK_MORE` as large and doesn't fade, `Q.Solid`; a cast over thin lines is a thin line too, `f.has.thin`, or has a bar for its words, `S.CastBar()`, 26.53.269) is a sign's place from a picture's middle, for nameplates and unit frames: `Q.CORNERS` has `now` upper right, `mark` upper left, `side` lower left, `level` lower right, `Q.MIDDLES` the four after those (left, top, bottom, right); `mirror`: the picture is at the right of the bars. `Q.Box(side, k)` is the one size of them all. A frame that places its own picture hands `Q.Put` its place in `s.at` (`OWN.Signs`, Draw.lua). Without a picture `Q.Plan` puts the same four in one column at the left of the bars (26.53.274: the level on the name's line, one sign under it, `Q.Beside` says how high the bars are and where that line is; outward of it the raid mark. A unit frame keeps them in its name's line). **A nameplate's (o)** (26.53.286) is never at the left: it stands at the right of the bars beside the health bar, right under what to do and the count, which are on the name's line, left edges in line (`plan.beyond`; `q.right` is where it's measured from), and in the same place without them; a bare name has all in one row. `CORNERS.now` is for a unit frame, which says its picture's place (`s.at`). Outward of count and (o) come the share of threat (`f.shareAt`) and a friend's running buff (`f.past`). The game's calls are `Q.Info`, `Q.Cell`, `Q.Portrait`, `Q.Model`, `Q.Range`.
- `Modules/PlateOwn.lua` (`ns.plateOwn`, O; 26.53.99): that drawing on the real nameplates. `O.Whose` says which stay the game's. See "Flow's own nameplates" below.
- `Modules/PlateThreatSample.lua` (`P.sample`): the same drawing from made-up numbers, with every choice at the top: the page Nameplates of Flow HUD (26.53.219; `X.page`). A new choice is a row in `X.Rows()` or `X.TICKS`. Few samples on purpose (`X.ROWS`): what only differs by a choice shows when you make it. Those with threat race (26.53.300): `X.Made(row, secs)` is pure, `X.Step` goes on while the page shows, `X.SAYS` has the words.

**Drawing what can't be read.** The amounts are secret values in dungeons: they may go to a widget, never be compared, added or tested. Who a mob is on isn't
(`UnitThreatSituation` for you and your group), so the mode is read and only the lengths are handed on.

- *Two shares of one length* (26.53.300): all that's seen lies on `f.reach`, a frame as long as the holder's threat, and is out of 100 along it. Whoever has the mob has 100, which is known without a number; the other is
  the game's scaled share, which is 100 where the mob turns. So nothing has to be divided or compared, and where the ends meet it turns. Raw threat on the same scale would pass the end first (110% close by, 130% from afar).
- *The length, by the ruler* (`f.ruler`, `lay`, `measure`): two status bars, black on black, each beginning where the fill of the one before ends; `f.reach` ends with the last fill. Both are handed the same amount, so a hidden one is measured in
  parts without being looked at, and no joint shows. The first begins under zero by as much as makes nothing at all `B.SHORT` long. Where a width can't be known (the game's own plates, if they won't say), or an empty fill doesn't end where it begins
  (`B.Probe`, asked of a bar nobody sees), it's one straight part. Nobody's amount (a raid): whoever the mob has for a target is asked, else `B.UNKNOWN`.
- *The scale* (`B.PARTS`, in level x level; `B.Scale`, `B.Length` and `B.Amount` are pure, for the tests and the samples): why these two parts is in the file's heading. What can be read is kept by level and time into the fight
  (`B.Keep`, `plateThreat.read`), and `B.Learn` makes the scale larger by it, never smaller. `B.Now` makes it anew only as a fight begins, so no bar shrinks in the middle of one. "the scale" under "--- threat" says it all.
- *Smooth*: `ns.castLine.Eased`, the game's own, while a bar stays in one mode; another mob or another mode is there at once.
- *The closest of several*: a gray band for each, in one place. The longest shows.
- *A colour by the value*: bars `P.EDGE` wide in range, 74.9 to 75 and 89.9 to 90, are empty or full. They lie over your line's own fill (`GetStatusBarTexture`), so they're as long as it is: `f.warn` and
  `f.high` by your share, or while you tank `f.near`, one for each of the others, by theirs. By frame level any red covers any yellow.
- *Nobody's number*: not on its list is no line of yours. In a raid the tank's gray is one of four steps (`B.LeadShare`), since only the tanks are asked.
- *Lost*: the rest of your line in dark red (`f.gone`), so a mob you never hit shows a line too.

A hidden number reaches a bar through `B.Give` alone: a refusal is only that the game's own call failed on a hidden value; any other error is raised, filed as a Lua error
(`P.DrawBar`, `P.Failed`) and turns nothing off (26.53.28). `r.vals` has no gaps: only who is on its list is in it, `r.n` of them.
A look makes no garbage: tables are filled again, colours and places are set only when they change.

Every game call goes through `B.Ask`, `B.AskState`, `B.AskLead` and `B.Hidden`, which is what the tests stand in for. The bar is a child of the plate that ignores its see-through
(`SetIgnoreParentAlpha`; the game draws all but your target at 0.6): nothing of the game's own plate is written, moved or hooked. Where it stands is `B.Place`: under the health bar, inside its lower edge while the mob casts.
The combo dots (`Modules/PlateCombo.lua`) hang under it (`plate.FlowThreatBar`), or by `PC.Hang` under the spell's name while your target casts. `PC.Ready` asks the rotation's own list: a finisher
(`ns.fightKinds.Of`) whose rule is met by `E.lastCtx` and that `E:Ready` could cast.
What a quest wants of a mob (`Modules/QuestMarks.lua`) goes to `S.Marks` on Flow's plate and over the game's otherwise; `ns.questMarks.For(unit)` is the same for any unit (your target's and your focus' frame, `UF.Marks`, 26.53.253), `ns.questMarks.heard` is called when it may have changed; `ns.questMarks.One` picks the one thing shown, the current step's first, by the objective each mark is from (`key`, "677:1").
The badge at the side (`P.Read`, `P.PaintBadge`, `P.PaintHidden`) is a choice (`plateThreat.badge`), and what's left if the game won't fill a bar.

**Flow's own nameplates** (26.53.99; since 26.53.147 on unless `plateOwn.on` is false, or nothing is chosen and another nameplate add-on is loaded: `O.Chosen`). The game's plate stays, and stays what you click. `O.Clear` sets the alpha of its visible parts (`O.PARTS`) to 0 and `O.Restore` puts back
what each had; nothing is hidden, hooked or written into the game's tables (only what stands beside the bars moves: the enemy's own buffs, hung on `f.left` beyond the signs, and since 26.53.161 what holds it, a stun or a sheep (`O.HELD`), on `f.far` at the right, `O.Beside`; refused, the signs go in a row under the plate, `S.Low`). Nothing of a nameplate's is measured: the game refuses that ("restricted regions"), and a protected or forbidden part means that plate is left alone. Not `UnitFrame` itself: the game sets its
alpha again, and the debuffs would go too. The game colours the name again on many events, which brings its alpha back, so each plate's own event frame, registered after the game's, clears it
in the same frame; `O.Keep` looks at all parts with each look at the threat and counts what was found visible ("--- nameplates" in the diagnostics). `B.Update` and `PC.Update` draw on
`O.Of(plate)` when there is one. When a nameplate goes, the game takes `UnitFrame` off it before Flow hears of it and hands the same frame, as visible as it was left, to the next nameplate (26.53.160): what was touched is
kept in the record (`rec.uf`, `rec.parts`, and `hid` by the part) and put back from there; never read `plate.UnitFrame` on the way out. An error of Flow's gives that one plate back (`O.Slip`, on the problems list); `O.MANY` of them within `O.SOON` seconds give all back and keep them off until a reload (`O.Failed`).
Hidden values go to `SetValue`, `SetText` and `SetFormattedText` only. Measured outside the game with 8 mobs in a fight: 0.36 ms a second and no garbage, against 0.29 for the threat bar alone; the signs add nothing in between, they're drawn when a plate comes and when its level, kind or mark changes.
Which raid mark it is may be hidden (`O.Mark`): whether there is one is told by the game's own mark being shown, see-through as it is, and the number goes to `SetSpriteSheetCell`. A refusal (`Q.refused`) leaves the game's mark to be seen.

**Everybody's nameplates** (26.53.188; `plateOwn.whose`: nil is everyone, `"enemies"`). `O.Facts` reads what somebody is, `O.Whose(k, all)` (pure) makes a kind of it or says why it stays the game's: `mob` (what you fight, and its pets), `foe` (a player you can fight), `friend` (another player),
`calm` (everybody else, by a clear answer only: who is hostile, wanted dead by a quest of yours, or hidden is `mob`, `O.Hostile`, 26.53.253; asked again when you target one and at `UNIT_AURA`). Who has no nameplate, or one that shows nothing, and why: `Modules/PlateMissing.lua` (`ns.plateMissing`, M; 26.53.263) keeps the last ten of your targets and of the players you point at (`plateOwn.noBar`, "--- nameplates"), always those of the other side, never a player's name; `M.sides` counts the players' nameplates by side and by what Flow took them for. It's the extra `record`.
**A player of the other side who isn't flagged has no nameplate** (settled 26.53.288): a record of 1 January 2027 has one near and in sight, neither able to attack the other, reaction 2, with enemies' and friendly players' nameplates on: none. To the game they're neither enemy nor friend, and no setting is for them. The client's own list (names and help texts in `Wow.exe`): `nameplateShowEnemies` with `EnemyMinions`, `EnemyPets`, `EnemyGuardians`, `EnemyTotems`, `EnemyMinus`; `nameplateShowFriendlyPlayers` with `FriendlyPlayerMinions`, `Pets`, `Guardians`, `Totems`; `nameplateShowFriendlyNpcs`; `nameplateShowSelf`. `nameplateShowAll` isn't "everybody": "If true, nameplates are shown all the time. If false, nameplates are only shown in combat." `SoftTargetNameplateEnemy`, `Friend` and `Interact` are only for the one the game softly targets; whether that can be such a player isn't known, and it wouldn't be for those around you. If `M.sides` ever counts "a player of the other side, not flagged", this is wrong.
**Your buffs on a friend** (`Modules/PlateBuffs.lua`, `ns.plateBuffs`, PB; 26.53.283; the extra `buffs`): `plateOwn.buffs` is `due` (nil too), `always` or `off`. Only in `always` the game's list (`BuffListFrame`: yours and your pet's, two at most, none on pets and townsfolk) is seen, moved to the right; else it's one of `rec.parts`. `due`: `PB.Known` (the game's word, what was read before, `E.buffMemory`) and `PB.Pick` say which buff runs out first, `PB.Sign` draws it past all that stands at the right (`S.Beyond`, part of `f.past`). From when on is `E.DueAt(rule)` (Engine.lua), the one rule for the sign and for the key (`E.GroupCovered`): give a class's `groupBuffs` their `minutes`, never a limit. Read at `UNIT_AURA` only where a buff of yours is, or just after you cast one; one clock a second, which stands while nobody has one. A test says what they have in `PB.stand`.
Widget-only plates, your own and things stay the game's; a plate the game forbids is never handed out, only counted (`FORBIDDEN_NAME_PLATE_UNIT_ADDED`). `S.Who(f, who, only)` tells the drawing before it's placed, and every difference hangs on that: with no kind, or `mob`, the
drawing is what it was, part for part. `f.ally` has no threat, points, finishing line or difficulty colours, and numbers only as your target. `f.bare` (a `calm` one that isn't hurt, or a friend where the game's name-only setting is on) is a name without a bar, in the middle; hurt, casting, or hidden health in a fight brings the bar.
`O.Tones` (pure) has the colours: class or green by the unit frames' choice (`S.ClassTone`, `S.FRIENDLY`, one source for both). `S.Coming` draws heals on their way and shields, hidden or not. The kind is asked again at `UNIT_FACTION` and `UNIT_FLAGS`; the events only these need (`OTHERS`) aren't registered for a mob.
On players the game's `ClassificationFrame` is kept (it may show who carries a flag) and hung beyond Flow's signs. Friends' settings on Forever are `nameplateShowFriendlyPlayers` (the key `FRIENDNAMEPLATES`) and `nameplateShowFriendlyNpcs`; an older client has `nameplateShowFriends` for both. Only `Modules/FriendPlates.lua` asks for them or sets them (`ns.friendPlates`, 26.53.192; lint refuses the names elsewhere): `F.On("players" | "people")` is true, false or nil (the game doesn't say), `F.Set(who, on)` says whether it's so now (never in a fight), `F.Off(who)` is what to tell the player while they're off. This drawing only reads them, for the tip; a quest's hurt NPC has the people's switched on while its step is around you and off after (`X.FriendPlates`, `ns.db.actions.friendPlatesByFlow` = the setting Flow switched on). Measured outside the game with 40 of mixed kinds: 2.9 ms if all come in one frame,
0.2 ms for a second of a fight, as 40 enemies took before.

**Which one is on top** (26.53.243, `Modules/PlateFront.lua`, `ns.plateFront`). `FR.Rank` (pure): your target, whoever casts, the one under the mouse, the rest as the game has them. `FR.Put(rec)` raises Flow's own drawing by its level within the game's nameplates (`ns.windows.SetBase`) and keeps one that casts from being faded (`SetIgnoreParentAlpha`, `f.lit`); it's called when the target changes, a cast begins or ends (`f.front`) and the mouse meets another, never by the frame. `FR.Back` is among the steps that give one back. Which of two that overlap a click picks stays the game's.

**The cast bar, the name's room, the left side** (26.53.243). Over thin bars a cast has a bar `S.BAR` high with its words in it (`f.barred`); only a low unit frame, which has a power line, keeps the thin one (`S.CAST`). Behind it is a dark shade of its colour (`bar.ground`, `C.Color` in `UI/CastLine.lua`). `S.ForName` (pure) says what of the numbers leaves the name its room, `S.Least` the four letters that always stay. A player's crest is a sign as the elite's dragon is (`Q.SIGNS.Horde`, `O.SideOf`, `O.Flagged`: not beside the game's flag). `O.Questies(unit)` asks Questie whether its icon is seen on this one; then all at the left stands `clear` of it (`Q.Plan`).
**Questie's icon** (`Modules/PlateQuestie.lua`, `ns.plateQuestie`, PQ; 26.53.286; the extra `questie`): where Flow has its own sign for the same, Questie's frame on that nameplate has alpha 0, unless `plateOwn.questie` is set ("Questie's icon too"). `PQ.Is` tells it for sure: a child of the nameplate with an `Icon`, whose `lastIcon` is one of `Questie.icons`. Nothing of Questie's is written. `PQ.Look` runs when `S.Marks` puts a sign there (`f.marked`), looks once, and once more a frame later where Questie says it has one (it comes before Flow or after); `PQ.Wants` stays true until the nameplate goes, so it doesn't jump back when Flow's count is full first. Questie uses its frames again on other nameplates: `OnHide` gives the alpha back, `OnShow` asks anew. The game's own nameplates keep Questie's icon.

**Keeping apart** (26.53.238, `Modules/PlateApart.lua`, `ns.plateApart`). The game moves nameplates, an add-on can't. `nameplateStackingTypes` (a bit for enemies, one for friends; `nameplateMotion` on an older client) is switched by `AP.Again`, by the rule `AP.Plan` (pure: the setting now, as the game comes, the tick, are Flow's nameplates on, what Flow changed), never in a fight (`ns.AfterCombat`), and what it was is kept in `plateOwn.stack` (`stackMine` where the client keeps the setting for each character). `O.Set` and `O.Failed` call it, so it goes back with them. A change in the game's options while you play (`CVAR_UPDATE`) becomes your choice.
`AP.Hold(rec)`, the last step of `O.draw`, says the room with `plate:SetStackingBoundsFrame(rec.box)`, once a nameplate, and where a click counts with `plate:SetHitTestPoints` (the game takes that in a fight only in the tick a nameplate comes up, `CanChangeHitTestPoints`; its points hang on the game's own health bar, never on a frame of Flow's). `AP.Room` (pure) is the room: always with a cast and the threat's line, so nothing jumps. `AP.LetGo` gives both back. Read in the client's source, not seen at work: "--- nameplates" in the diagnostics lists every setting and call this client has, with its value and how it comes, and what it refused.

**Numbers** (26.53.101). `Modules/Numbers.lua` (`ns.numbers`, NU) is the one way to write a health or threat number: `NU.Short` (three digits and a letter, rounded down) and `NU.Share` (percent) are pure;
`NU.Health` and `NU.Percent` put one in a text, hidden or not. A hidden one is shortened by the game (`AbbreviateNumbers` with `NU.Points`, checked first on numbers anyone may read) or turned into a percent by a
curve (`UnitHealthPercent`); if the game refuses, the text is empty. Which number stands on a nameplate is `S.Words`, by the choice `S.NUMBERS` (none, mine, all). Each has a column as wide as its longest
(`S.Column`, measured once on plain words), so nothing measures a hidden text and the name doesn't move. A health text changes every `O.EVERY` seconds at most, the last change always lands (`O.TellWaiting`).
With numbers on your target 0.50 ms a second and 7 KB, on all 0.54 ms and 15 KB.
Your interrupt's cooldown isn't shown beside a cast: in a fight the game hides cooldown times, so its seconds could be written but not compared with the cast's.

### Rotation adaptation (and its limits)

- Rules marked `adaptive = true` that sit next to each other form a group of roughly equal
  options. The engine picks the ready one with the highest learned bias for the current fight
  type. Ties keep the written order.
- Bias comes from comparing casts per minute in the best third and worst third of comparable
  fights. "Comparable" means the same fight type and role, at least 6 seconds long, and within
  3 levels of you. Learning starts after 6 such fights.
- This is correlation, not proof. That's why it only reorders options the rotation author
  marked as interchangeable; it never adds spells or overrides heals and buffs.
- Each role has its own "good fight" metric: DPS for dps, HPS for heal, threat per second for
  tank (if the client exposes threat).
- Heals tune themselves separately (`Modules/Rotation/Adapt.lua`, `ns.adapt`, per character in
  `ns.db.adapt[1|2|3]` for fights against 1, 2 and 3+ enemies): slow running averages (`AD.ALPHA`)
  of how often a fight got dangerous, how often a heal with a cast time got cut off, and how a heal
  after War Stomp went. After `AD.MIN` fights or casts they scale `E:EarlyHeal`'s thresholds
  (`AD.Scale`, down to `AD.SLOWEST`), put an instant heal first (`AD.InstantFirst`) and War Stomp
  before a cast heal (`AD.StompFirst`), and give the self button's fight key the instant heal
  (`AD.InstantKey`). `/flow adapt` (`reset`); `ns.db.rotation.adapt = false` turns it off.
  A bucket with no numbers of its own starts from Flow Hub's shared fights (`AD.Prior`, `AD.Seed`:
  `Learned\CombatLog.lua`'s `classes[CLASS]["10-19"]`, its `enemies[0..4]` and `heals[0..3]`), counted as
  up to `AD.MIN` fights or casts (`lentFights`, `lentCasts`). Flow Hub writes that file with
  `flowjobs learned`; `tools\analyze-combatlog.ps1` writes the older shape (no `classes`) locally.

## Quest data

`Modules/Quests/QuestData.lua`, registry kind `questSource`

`Modules/Gear/KeepSets.lua` (`ns.keepSets`): the "Keep set for" row on the bag windows. `K.Keeps(role)`
(per character, `ns.db.gear.keepSet`) is asked by the `inSet` and `laterOrOtherRole` disposition rules and the
item tooltip; `K:Build(role)` makes the game's equipment set for a role (`K.Job`, run by SetBuild.lua below). `K.CountRoles()` (26.52.123) is the one answer to "whose upgrade is an upgrade", and since
26.53.181 to "whose icon is shown" too: every ticked role (pure: `K.Counting`), so ticked, kept, shown and counted are one list. It's an array, the first to look
for an upgrade for first, with `main` (the role you play: never take `roles[1]` for it), `placed` (you put them in order yourself) and `row` (the same roles as
the ticks stand, for icons side by side). The order is `ns.db.gear.specOrder` (per character; nil: the usual one), moved with SetOrder.lua's `SO.Moved` by `K.MoveTo`,
`K.Move`, `K.UsualOrder`. `K.BestGain(diffs, roles)` picks the role a piece is for (the first's, else the biggest gain; when placed, the first in the order that has
one), `K.ForText` names it, `K.PickWhy` says why it went first. It's made once a frame: call `ns.roles.Forget()` after changing a tick by hand. Quest rewards, loot rolls, vendor lines, crafts, weapon
skills and the boss drops' starting ticks ask these.
(26.53.229) Does one of the game's sets count, for marks and icons? `K.SetKept(name)`: kept or not, the spec it's for, its place among the ticks (`K.RolesOfSet`;
a set that's no spec's always counts). SetMarks.lua's index (`SM.For(itemID)`: the sets that count, in the ticks' order, read once until a set or `ns.roles.gen`
changes), SetIcons.lua's row (`SI.Sets()`; `true` for all) and the order (`SO.Shown`, `SO.Merge`) go by it. `Modules/Gear/TickSets.lua` (`ns.tickSets`) has what a click on a
tick does to the set itself: `ns.db.gear.setMade[role]` (per character) records a set Flow built for a tick, and `TS.Same` says whether it's still just that.
`TS.Settle(role)` does what `TS.Next` (pure) answers for the last click: build, take it out (`SC.LeftOut` marks the copy `off`, so it holds no gear), or wait for a fight, a swap
or the set to be off you. A set that isn't on the record is the player's: never deleted but by the tick's menu, which asks. What to wear now asks `ns:LevelingRole()`, and what bags keep asks `K.Keeps`.
What a click on a spec's set puts on beside its pieces, and what's better but stays (26.52.126), is one list: `K.Plan(role, opts)` -> on, stay, each
stay with `why` (`K.WHYS`; `K.WhyText`). `K.Fill` (pure) fills the slots, the biggest gain first, each piece held against what's there by then.
`SX.For(set)` returns both lists for an icon, `K.View(role)` for a spec, `K.TopUp` puts them on, `K.MarkStates` gives the arrows in the bags. A new reason to
hold a piece back goes into `K.Plan`, never into one of those. `ns.db.gear.setClicks` keeps the last clicks for the diagnostics; `ns.db.bank.gear` the links of
what's wearable in the bank. A plan weighs each thing with `G:Weigh(link)` (what it is, whether you can use it, its scores), not `G:Compare`, which adds the
gains over what you wear: the plan holds it against the set itself (26.53.182).
**Who paints never plans** (26.53.182). `K.MarkStates` and `K.WaitText` cost nothing: they read the list `K.Marks(role)` has (`list, sure`; kept until gear,
sets or a choice change) and ask for a new one, which one job makes over frames (`K.AskMarks`, a `P.Spread`, the row `K.MARKS_PERF`). Until it's there
`K.StateOf` goes by the old list: a thing keeps its arrow, a moved one takes it along, and one the list never saw has `false` (no arrow), never a guess. Then only
the slots that say something else are painted again (`K.MarksDiffer`, `B.SlotsAgain(keys)`, Flow Banker's `B.GridAgain`). To make a plan over frames yourself, pass
`pace = { breathe = , seen = {} }` to `K.View`, `SX.For` or `K.Plan`; it rests inside, so call it with `ns.perf.Try`, not `pcall`. A test asks with
`K.AskMarks(role).Rush()` first.

A change in score has one step and one look (26.52.124, `Modules/Gear/SpecBadge.lua`): `ns.UPGRADE_STEP` (0.5), `ns.SpecTrend(diff)` ("up",
"down", "same") and `ns.ChangeText(diff, decimals)`, its words in `ns.theme.good`, `bad` or `even`. `ns.ROLE_COLOR` is for a role's name, never a number.
The one "that's an upgrade" arrow is there too (26.53.180): `ns:UpgradeArrow(parent, size)`, `:Set(role, roles)` (nil hides it) for a picture and `ns.UpgradeMark(role)`
for a line of text. The spec's icon beside it when several are ticked, plain with one (26.53.181); the role is always `K.BestGain`'s answer. Never draw `bags-greenarrow` yourself. Where
an item has the spec badge with an arrow for each (bags, bank, vendors, Flow Seller), that names the specs and there's no second arrow.

Where prices are kept (0.35.772, `Modules/Items/Auction.lua`): the latest price and time per item in FlowDB
(`ns.db.ah.now[realm] = { p = { [id] = copper }, t = { [id] = time } }`, read by `AH:Price(id)` and `AH:Known()`, never
loading anything), and the history (`h`, `f`, how many were listed) in `FlowPricesDB.prices[realm][id]`, the saved data
of the `FlowPrices` add-on (`FlowPrices/`, `## LoadOnDemand: 1`). `AH.LoadHistory(why)` loads it once a session, at the
auction house, `AH:Prices()` (Flow Prices, Flow Trader, Flow Banker's prices, experiments) and a tooltip with Ctrl held;
never after `PLAYER_LOGOUT` began (`ns.loggingOut`, Core.lua), so a reload doesn't read or write it. `AH:Prices(true)` and
`AH.Entry(id)` don't load: without the history they answer from the latest prices. The first load moves what FlowDB
still holds (`AH.Fold`: older copies of your faction merged into the realm the game names now, `looks` dropped,
histories thinned to `AH.HIST_MAX`). Without the FlowPrices add-on the history stays in `ns.db.ah.prices`, as before.
The diagnostics' "loading" section times Flow's files, the saved data and setting up, and says where the history is.
`realm` is the realm and the house: "<realm>-Horde", or "<realm>-Neutral" while a neutral house is open (`AH.house`). For one house or the other
wherever you stand (26.53.111): `AH:PriceAt(id, neutral)` and `AH.EntryAt(id, neutral, load)`; `AH.At(house, fn)` runs anything as if you
stood there (`HF.Home` is that for your own side's); `AH.AsRead(fn)` runs it at the house whose answers the game is giving: the open one, else the one you
just left. What reads the game's auction events goes through that last one, for an answer may come after the window closed.

What a `/reload` costs (26.52.104, `Modules/ReloadTime.lua`, `ns.reloadTime`; diagnostics "--- reload", the last section): both halves of each
of the last ten in one line. Leaving: Core.lua hands its `PLAYER_LOGOUT` handlers to `RT.Leave`, which runs and times each (the
diagnostics' sections through `RT.Section`, the self-tests through `RT.Tests`) into `ns.db.reloadOut`, whole once `RT.Left` has closed it.
Coming back: `RT.World` joins it with `ns.loadClock` (`RT.Join`) into `ns.db.reloads`; the time between Flow's last line and its first is the
game's own (`RT.Gap`, by a clock that goes on through a reload, checked against the time of day). After: the long frames of the first 40 s
(`ns.loginFrames`), each with Flow's timed work in it and the dearest row (`ns.perf.Tick`), and where the client has `C_AddOnProfiler`, each
add-on's own time (`LF.Addons`). `RT.Averages` puts reloads with self-tests beside those without.
To keep it short, a count that hardly moves in a session goes through `ns.diag.Once(key, fn)` (as you leave, the one from after login is
given, with its time), and on a release every section that took `D.HEAVY` ms after login is kept as it was read then.

How a visit's prices are looked up (0.35.1053, `Modules/Items/Auction.lua`): one chain of searches, one at a time
(`nextSearch`; its state `nil` / "wait" / "asked" and a number every step carries, so a step from before is void and only
an idle chain is started: `startChain`). The scan queues the bag items Flow would post first (`AH.PostFirst`,
`AH.PostIds`: kinds "sell", "bag", "watch"); a Post's look-up (`AH.LookNow(id, name, "post")`) goes to the front; the
whole list (`ReplicateItems`) and anything waiting on `AH.WhenIdle(name, fn)` (your own auctions' read,
`OwnedAuctions.lua` `OW.AskWhenFree`) go only once the queue is empty. The game's parts are Flow functions the
self-tests stand in for: `AH.IsOpen`, `AH.Ready` (the search slot), `AH.Send`, `AH.Keep`, and on Flow Auctions'
side `P.AtHouse` and `P.Send`; `P.Hold` is Post's gate (`P.Fresh`, the row priced again by `P.RowNow` when the
answer came after it was made). `AH.Answer(id, row)` takes an answer for the search in flight or for any item still
queued. Each visit keeps its own lines (`AH.Note`, `ns.db.ah.visits`, the last `AH.VISITS`): every search with its kind,
each answer, wait, retry and hold, each post with the age of its price; the diagnostics' "auction visit" section.

What is looked up, and the bar's buttons (26.53.36). On opening (`AH.Opened`, a second later `AH.Begin`) only the items nobody has said the
price of here for `AH.FRESH` (15 min) are queued (`AH.DueItems`, by `AH.SeenAt`: the price's time, or `ns.db.ah.now[house].n[id]`, when a look
found nobody listing it); Read prices (`AH.ScanNow`) queues all. `P.Fresh` goes by the same time with `P.GRACE` more, and `P.AgeCheck` asks again
for a price that goes old on the list, so one shown as ready posts. `AH.Pause` / `AH.Resume` / `AH.Cancel`: while `AH.Quiet()`, `AH.LookNow` refuses
every kind but "post" and "buy", what was queued waits in `AH.parked`, and nothing of the whole list is asked or read; leaving clears it. Such
rows are "old" (`P.States`): Post is live and looks the price up.

The whole list (26.53.36, `Modules/Items/WholeList.lua`, `ns.wholeList`): `WL.Plan` (pure) says "resume", "read", "wait", "ask" or "later" from the
last ask (`ns.db.ah.asks`, account-wide), the list left part-way (`WL.st.job`) and what the game holds now (`WL.Count`, a few rows compared:
`WL.SameRows`). `WL.Start` does it once the searches are done; `WL.Came` takes the event, `WL.Tick` ends the wait after `WL.WAIT` s, `WL.Stop`
keeps what was read and its place. Prices are kept at the time the list came, never over a newer one (`AH.KeepWhole`, `keepOne`). Reading takes
`WL.MS` a frame; what follows runs one after the other through `ns.perf.Spread(name, fn(breathe), done, later)`, the way to do long work some
ms a frame (its fn also gets `due`, `wait` and, since 26.53.316, `say(part)`: what it does from here on, named in /flow perf and when a frame was long). The self-tests stand in for `WL.Can`, `WL.Ask`, `WL.Count`, `WL.Row`, `WL.Now`, `WL.Clock` and `WL.After`.

Flow Auctions is drawn from one list (26.53.36): `P.RefreshSoon(secs, why)` makes it some rows a frame (`P.RefreshGo`), once however many ask, and
`P.Apply` shows it. Inside `P.With` / `P.Share`, `P.Listed()` gives that list; draw with `P.Listed()`, never with a `P.List()` of your own.

What you pick to post (26.53.24, `Modules/Items/PostPick.lua`, `ns.postPick`): `K.Pick(bag, slot)` puts an item in `K.list` (this visit
only, never saved; a `testAside`), and the `postPick` disposition rule (order 0.3, before every other) has it for the auction house until
`K.Posted` (from `P.Record`), `K.End` (a right-click on its row) or `K.EndAll` (the auction house closes). `P.List` always lists it, first
(`row.pick`, `row.noPrice` when there's no price to ask, `row.want` how many in all). Two ways in: the drop, a cover over the whole window
while `CURSOR_CHANGED` says you hold an item (`K.Over`), and the game's right-click, followed by a `hooksecurefunc` on its window's
`SetPostItem` (`K.Follow`); no bag click is ever replaced. `D:EachBagItem(fn, true)` reads the profession pouch after the bags: ask for it
in what sells, posts or says so, not in what counts room or banks.

A post counts once the auction house has taken it (26.52.35, `Modules/Items/PostSent.lua`, `ns.postSent`). A press is
`P:Click(row)` -> `P:Post` (`PS.Block`: one unanswered, or the message slot busy: refused, with why) -> `P.PostNow` ->
`P.Send` (the game's calls, its price confirmation too), then `PS.Sent(rec)`. The game's own window comes in through
`X.GamePost` (hooks on the four posting calls) -> `PS.FromGame`. `PS.Created(auctionID)` gives an answer to one post
(`PS.Pick`: by item and price when `PS.Info` knows them, whose things left the bags, else the oldest waiting); `PS.Suspect`
(a drop, an error) and the wait running out (`PS.WAIT`) end in `PS.Check`, where the bags decide. `PS.Count` is the only
place a post enters Flow's records: `P.Record` (the item's record, the ledger, so the post log and the ladder) or
`X.NotePost`; entries carry `by` ("game" / "bags") and `aid`. `P.PostSettled` says what came of it and repaints. Buttons:
`PS.Waiting()` greys them, `P.PaintPosts` / `H.PaintPost` paint only those. Look-ups: `AH.holds` functions are given the
kind that would go next (`AH.Held(kind)`); `PS.Hold` lets nothing go while a post is unanswered, and only "buy" and "post"
for a few seconds after a press or while you point at a Post button (the game's own Sell page too: `PS.Placed`, `PS.OverGamePost`, 26.53.36). `OW.MarkAll` / `OW.Assign` (`OwnedAuctions.lua`) match
the house's list to posts one to one, by `aid` first. The self-tests stand in for `P.Send`, `PS.Now`, `PS.After`,
`PS.Bags`, `PS.SlotFree` and `PS.Info`.

Buying (26.51.41, `Modules/Items/Trader.lua` and `Modules/Items/BuyLog.lua`): a press of a buy button is `T:Click(row)`,
one step a press, said by `T.Button(job, id, has, open, dear)` (words, can, why). The look-up goes through the same chain as
kind "buy" (`T.Search` -> `AH.LookNow(id, name, "buy")`, first in line by `AH.FrontAt`), never beside it; while a purchase
is under way the chain sends nothing else (`AH.holds`, `AH.Held`; Trader's hold is `T.Holds`: a quote asked or paid, a
listing found for `T.READY_HOLD` s), and neither the whole list nor `AH.WhenIdle` work starts. What a route row still
needs is counted at every press (`T.LeftOf`): `T.RouteNeeds(goals, T.ExtraOf)` takes off what you hold that the step's
count doesn't know of (a quest's step, `g.questLeft`, made by `QB.Steps` with the same count: bank, mailbox and what's on
its way; any other: mailbox and on its way). On its way is `ns.db.buyLog.coming` (per character), added when a payment is
sent (`BL.AddComing`, taken off on `COMMODITY_PURCHASE_FAILED`) and crossed off when the mailbox shows it (`BL.MailRead`,
`BL.Arrived`). The game's calls are Flow functions the self-tests stand in for: `T.IsOpen`, `T.Search`, `T.Quote`,
`T.Pay`, `T.Bid`, `T.CancelQuote`, `T.SlotReady`; `T.Priced` and `T._Results` take the game's answers. Each action is a
line of `BL.Add(kind, text, id)` (`ns.db.buyLog.sessions`, the last `BL.SESSIONS`, `/flow buylog`, the diagnostics'
"auction house actions"); `BL.Problem` puts a buy loop (`BL.Loop`), a stale row (`T.CheckStale`), a slow scan
(`AH.SlowWords`), a look-up, price or payment with no answer, and a game error right after a press on the problems list.

Buying at a vendor (26.53.92, `Modules/Items/VendorBuy.lua`, `ns.vendorBuy`): the steps whose `goal.buys.from` is "vendor", in one click.
`W.Wants(goals, gained)` is what they still lack (`BS.Merge` with "vendor"; `BS.Gained` takes off what came into your bags since the route
took the step in), `W.Plan` what of it your money, bags and the vendor's stock allow, in whole bundles, `W.Lots` the purchases (at most
`GetMerchantItemMaxStack` each). `W.Click(offer)` works it out again and buys only what the button said; `W.Next` makes one purchase (`W.Buy`, the
one line that spends money), `W.Came` waits for it in your bags, `W.Stop` ends it on an error, a closed vendor or no answer. A Shift-click on an item
(a hook after `MerchantItemButton_BuyMultipleStacks`) opens a box for any number (`W.Pick`); the game's `StackSplitFrame` is never touched. Nothing with an
extended cost, nor what the game would ask about first (`W.Plain`, `W.HIGH`). If the client blocks `BuyMerchantItem` for Flow, the button is gone on
that version (`ns.db.vendorBuy.refused`). Tests stand in for `W.Buy`, `W.Item`, `W.Have`, never the game's. "--- vendor buying" in the diagnostics.
What it says (26.53.305): `W.Words` gives the button's words, longest first, and `W.Fit` takes what fits: the name goes before the number, its end is cut, the
price never (`W.Wide` measures; tests stand in for it). Pointing at it (`W.Over`) opens the item's own tooltip; Flow's lines (`W.TipLines`, `W.Then` for the next
clicks, `W.For` for what the steps want it for) are the `itemTipPart` "vendorButton", so they come back when the game fills the tooltip again (Ctrl, an item just loaded).

An item's name (26.53.128, `Modules/Items/ItemName.lua`, `ns.itemName`): the game has it only a moment after it's first asked for,
so nothing says `"item " .. id` (lint refuses it). `IN.Say(id)` is the game's name, else what Flow knows (`IN.Known`: `itemSource`,
recipes, `ns.db.ah.mkt`, the quest data), else "a recipe" / "an item", with the game asked and the `nameDraw` registry called when it
answers; `IN.Say(id, true)` the same behind a number ("12 item"); `IN.InStep` for a step's words (the steps are gathered again);
`IN.When(id, fn)` for a chat line; `IN.Late(name, id)` for a name that was saved; `IN.Diag(id)` for the diagnostics, with the number.
Never save what `IN.Say` gave without reading it back through `IN.Late`.

Whose auction house it is (26.53.136, `Modules/Items/NeutralHouse.lua`, `ns.neutralHouse`): the auctioneer's own word, else the goblin
towns' zones, else neutral when the auctioneer is there and says no side (`AH.HouseOf`). Places outside those towns are `NH.CAMPS` and
`ns.db.ah.camps`; `AH.NeutralSpot` and `AH.InNeutralTown` know them. A plan's price is `ns.buyWays.Prices()(id)`.

**Shopping ahead** (26.53.189, `Modules/Nav/ShopAhead.lua`, `ns.shopAhead`, switch `ns.db.nav.questBuy` through `ns.questBuy.On()`): what the steps ahead ask for is bought on the way there.
Before each plan `SA.Apply(goals, rest)` (Nav.lua, N:Collect, after the round trip is joined) goes over the steps a piece at a time: each `stepNeeds` source says what a step takes; `SA.Share` takes off bags, bank and mail,
once for each thing, less what other steps keep and finished quests hand in; `BW.Ask` / `BW.Choose` pick the auction house or a vendor for each; `SA.Judge` (pure) says yes or no with a word of `SA.WHY`. Then there's one goal a place
(`goal.shop` = "ah", "vendor", "bank" or "mail"; `goal.parts`, each with its `goal.buys`), in place of the `qbuy:` steps of the same quests. How long a quest not taken yet would take to gather (`SA.LookAt`) is worked out once a
session in the background line; until then it isn't bought. **Where it goes is decided in the plan, not by `deps`**: `P.Plan` is wrapped, plans without these steps, and `SA.Place` (pure) puts each where it costs the least way before the first step that
needs it, at most `SA.MUST_SECS` (a profession you raise) or `SA.SECS` of travel out of the way; over the sea that's before the crossing, unless an auction house of yours is near where it lands. With no such place it's in `plan.left` with code "shop".
So no flight or crossing ever waits for a step that can't be made. `ns.db.nav.shop` (per character): `offers` (steps that came up, with what they're for: they keep their key, and the price no longer takes them away), `left` (a town left
without buying: not asked there for `SA.DAYS`), `kept`. An error in it leaves the route without it (`ns.fallBack`). Nothing of it runs in a dungeon. Diagnostics: "--- shop ahead".
**What a step takes is spoken for** (26.53.194): every need of the route goes into `kept` (`SA.Keep`; `live`: only while a step needs it; else bought for it, until the quest is done), with the switch off too, and `SA.Spoken()` is the one list,
`{ [item] = { n, reason } }`, all needs added up. Read it, don't check again: the routeKeep `shopAhead` (so what's sold, posted and, by the rule's name, put away: `B.Banks`, `B.Pick`), the food your buttons offer (`BuffItems.lua`) and the
crafts' stock (`SA.Bags(id)`, `SA.Bank(id)`: what's over). `SA.spokenGen` moves when the list does. Its bank step takes the last bank before the step (`o.late`).
**Errands** (26.53.194, `Modules/Nav/Errands.lua`, `ns.errands`): a goal with `errand = true` (the Banker's "put away") helps nothing the route is doing. `P.Plan` is wrapped once more: the route is planned without it, then `ER.Place` (pure) puts it
in where it costs at most `goal.detour`: before the flight, ship or long walk out of a town, else between steps; never before a step in the town you're in or land in, never before a flight you were sent to without it; `goal.pressing` (bags full) may go first.

**Where a profession's things are bought** (26.53.198, `Modules/Nav/BuyWhere.lua`, `ns.buyWhere`): at the end of `N:Collect`, when the route's steps are settled, `WH.Apply` takes the steps with `goal.buys.profs` and what waits for them (`WH.Taken`), follows the
last plan without them (`WH.Route`, landings counted) and asks `SA.Place` where it passes an auction house of your side (`WH.Houses`, both continents) or one of the step's vendors. The step's copy has that one place, its zone in the words and `whereWords`; passing
none, it goes to `N.blockedGoals` (`waitsPlace`) with what needs it. Left alone: nothing else to do (`WH.Busy`), your pick, on your way to it (`WH.Going`). `beside(g)`: a profession with its own pointer waits until the route is there. Diagnostics: "where the route buys" under "--- buy steps".

A vendor or the auction house (26.53.129, `Modules/Nav/BuyWays.lua`, `ns.buyWays`): a step whose `goal.buys.profs` names the
professions it's for may be bought either way. `BS.Apply` calls `BW.Apply` first: all the steps for one item become one (the first
made keeps its key, or the one the player put first; `deps` on the others follow), at the way `BW.Choose` finds cheapest in all:
price, plus the detour from you or from a step of the last plan (`BW.Detour`, `BW.Secs`), at `BW.PerHour()`. The step's copy has
`otherWay` (its tooltip's line) and `weighed` (with Ctrl). `buys.learn` puts recipes bought in one place in order. `BW.was` keeps the
way chosen. A maker outside the profession plans that leaves `profs` out (food, quests) keeps its own choice. The numbers and why:
docs/TRADING.md, "A vendor or the auction house".

What a step buys (26.52.30, `Modules/Nav/BuySteps.lua`, `ns.buySteps`): whoever makes a step that buys something sets
`goal.buys = { item, name, need, price, from, bank, same, words }`. `need` is what the maker still lacks by its own count,
before the mail; `price` copper each (nil: unknown); `from` "ah" or "vendor"; `bank` "counted" (the bank is off `need`
already), "add" (it comes off too) or nil; `same` a name for makers counting one shortfall (the skill plan and the crafting
plan, "craft": the larger need, not the sum); `words(n, cost)` the step's text for n. Read it with `BS.FieldOf(goal)`, never
the text, the kind or the key (QuestBuy.lua's steps carry the same in `item`, `questLeft`, `qty`, `cost`, read there).
`BS.Merge(goals, extraOf)` makes one entry an item, what you hold counted once; `T.RouteNeeds` is its rows and what's met,
over `BS.Goals()` (the route's steps and `N.profGoals`; not hidden or locked ones). In `N:Collect`, after the bank steps,
`BS.Apply` puts a changed copy in the place of each auction step something of which is in the mail or on its way: the rest
to buy, or, with the same key, "Take 9 X out of your mailbox" (`mailbox = true`, at `BS.Mailboxes`); `BS.QuestMail` adds
`mail:<item>` steps for quests' materials in the mail. The mailbox's count is its last read less what left it before it
closed (`BL.Snap`, `BL.MailClosed`, `ns.db.buyLog.took`). At the auction house `BS.Check` writes both lists to the buy log
and notes a step with no row; `BS.LooksBought` (a guess, for the checks only) notes a step that seems to buy and has no
field, in every plan and in the self-test over every `navGoal` source. `boons.dish` keeps the Well Fed dish picked
(`BN.FoodChoice`'s `hold`, `atHouse`, `BN.DISH_SWITCH`). "--- buy steps" in the diagnostics.

Whether a thing is worth posting is one rule (26.51.2, `Modules/Items/Posting.lua`): `P.Pays(each, vendor, cut, dep)`,
what one sold leaves after the house's cut (`P.Net`) less the deposit (`P.DepShare(id)`, the house's own as a share of the vendor's price:
`HouseFees.lua`, 26.53.73), against `P.PaysNeed(vendor)` (a tenth more than a vendor, and a copper). Flow Auctions' Sell list reads it
through `P.Beats`; the bag marks through `P.Check(id, seen, vendor)` (the ask Post would use), which Disposition.lua's
`D.CheckOf` passes to `D.MaterialVerdict` and `D.SurplusVerdict`: a material that fails is the vendor's, with the
numbers in its reason, and one with no price says so and is looked up (`P.List`'s `unpriced`, `P.LookUnpriced`). The
Sell page scrolls with the wheel (`P.offset`, `P.Scroll`, `P.MoreText`).
(26.53.60) A disposition rule may answer "ah" by its own reckoning: `verdictFor` puts each such verdict to the list itself (`D.ListRefuses` ->
`P.Refuses`, made of `P.RowOf` and `P.LeftOut`), and what it wouldn't take becomes a vendor's (`D.NotListed`). A new rule needs no price check of
its own for that. "Bought to resell" is `D.ResaleOf(item)`: a resale deal (`h.resale`), not every Flow Trader buy.

(26.53.73) **What a house keeps is asked in one place**: `Modules/Items/HouseFees.lua` (`ns.houseFees`): `HF.Cut(house)`, `HF.Quote(house, dur)`,
`HF.Paid` / `HF.Back(house, com)`, `HF.Dep` (what a post costs unsold, as a share of a vendor's price) and `HF.Sunk` (what it costs even sold). What one post already made cost is `HF.Cost(post)` (26.53.178), never its `dep` or `deposit`: those are the game's quote, five times too high for a stack at the neutral house. house nil: the one
you're at, else your own side's. Learned from the ledger, whose posts and letters carry `house`, `dur`, `com`, `paid` (your purse, `PostSent.lua` `PS.PaidOf`), `quoted`,
`back` and `kept` (`PostLog.lua` `PL.Letter` puts a letter on its post and names its house). Item records are by house (`P.Records(house)`), and so is `L.BackSince`. `HF.Home(fn)` runs fn as if away
from any auction house: at the neutral one the bag marks ask it for what doesn't pay there (`D.Elsewhere`, `v.elsewhere`). Never use a cut or a deposit of your own.
What a post brings and costs is `P.CostOf(row, ask)` and `P.CostLines` (every Post button's tooltip: `P.AddCost`), the list's line `P.TotalText`. Your auctions at both houses: `OW.Houses()`.
(26.53.173) **Which house this is and what it costs, in words, is made in one place**: `Modules/Items/HouseWords.lua` (`ns.houseWords`), out of `ns.houseFees` at each drawing and never kept. `HW.Line(row)` is
Flow Auctions' line on every view (`H.PaintHouse`, `f.house`, at `H.HOUSE_Y`), `HW.TipLines(row, full)` its tooltip with both houses in columns (`HW.Columns`), `HW.Say` / `HW.The` the short forms for a step's card
(`stepNote` "neutralHouse", `P.TripNote`) and a sentence, `HW.BothLine(row, here)` the line of a Post button's tooltip about the other house (only with a price at most `HW.KNOWN` old). Never write a cut, a deposit or a
house's name of your own. Whether a spot on the map has a neutral house: `AH.NeutralSpot(point)`.

(26.53.173) **Flow checks whose house it is** (`Modules/Items/HouseCheck.lua`, `ns.houseCheck`): `HC.Opened` starts a visit with what `AH.HouseOf` said, `HC.Quote` (from `P.Deposit`) looks at the deposit the game asks, `HC.List`
(from `WL.Came`) at the length of the whole list. The quote comes before the auctioneer's word, the word before the list. When they say the other house, `HC.Goes` turns Flow over to it, remembers it for that auctioneer
(`ns.db.ah.auctioneers`, by NPC number) and notes a problem; prices read before it was known wait in `ns.db.ah.moves` and are moved by `NH.Shift`. `ns.db.ah.sizes` has each house's last length. `HC.Lines` is its part of "--- posts".

(26.53.77) **Which auction letters are new is decided in one place**: `Modules/Items/Letters.lua` (`ns.letters`). `LT.Read` lists the mailbox's, `LT.Sort` says which weren't
counted yet, by what never changes in a letter (`LT.Key`, no buyer's name: it comes late) and when it ends; `ns.db.ledger.known` keeps them. `L.ScanInbox(early, letters, now)`
puts the new ones in the ledger, and from there everything else hears of them (`ledgerEntry`). Never count from the mailbox yourself.
What was counted wrong before that is mended once at login: sales by `LT.MendOnce`, returns by `Modules/Items/LettersBack.lua` (26.53.78, `ns.lettersBack`: `LB.Find`, `LB.Posts`,
`LB.Rungs`; `ns.db.ledger.falseBacks` says what went). A post's `out` can be "unknown" since: closed, and nobody can say how; it's neither sold nor back.

(26.52.69) What Flow Auctions asks is learned: `Modules/Items/PriceLearn.lua` (`ns.priceLearn`) reads every post with its book and result
(`ns.db.postLog`) into six price steps, and `P.List` asks `LN.Ask` for each row's price and count (`row.learn`; `p.plan` "main" or "try" on the post).
How it decides: that file's head and docs/TRADING.md. `ns.db.ah.learn` false: `P.Price`, 1% under. `/flow pricing`; diagnostics "learned prices".

(26.51.27) The cheapest listing alone no longer decides: `Modules/Items/SellEvidence.lua` (`ns.sellEvidence`) weighs it
(`SE.Weigh`, pure) with what else Flow knows (`SE.Gather`): when it was seen, how deep it is (the last look's
cheapest, units at it, units listed and deep price, kept in Flow's own data by `AuctionBook.lua` `B.Cheapest`, and
this session's search), your own sales in the ledger (`SE.Ours`, the last `SE.DAYS` = 30 days), a week's median of
the cheapest (`SE.Median`, when the history is loaded) and units gone an hour. Its answer is `P.Check`'s: `pays` (from
the cheapest, or `from = "past"`: the deep price past a thin cheapest, in `basis`), `current` (a fresh price with its
book says the vendor), or `hold` (no current price, but your sales say it sells over a vendor: kept for the auction
house and posted only after a fresh look, since `P.BasisOf` gives Flow Auctions no price and it lands in `unpriced`).
The verdict keeps it as `v.check`, the inventory rows as `r.check`, and its reason ends "Flow went by: ..."
(`SE.Words`). `D.KeepSold` (Disposition.lua, run on every verdict by `guardSold`) is Flow Seller's guard: a tradeable
crafting material that any other rule would vendor is held the same way.

(26.53.8) A hold ends at the next look at the auction house. `ns.db.ah.cheap[house][itemID]` also keeps `lk` (last looked up
while you carried it), `no` (nobody listed it then), `md` (the week's median) and `part` (the answer stopped short), made by
`B.NextCheap` (pure); `AH.Answer` tells `AH.NoneListed` of an empty answer, and `AH.YourLook` takes the price of a material you
search for yourself. `SE.Weigh`: a book of the same look or a later one is the price's (`SE.Matches`); a price under `SE.FRESH` decides
unless it's odd with no book (`SE.Odd`); a look decides for `SE.SETTLED`. Whatever has action "ah" is in `P.List`, or in its
`unpriced` with an end: `P.LeftOut` (pure) lists the rest for the diagnostics, `odd` where the mark and the list disagree. The
route's step counts the held stacks apart (`P.ToList`'s fourth answer, `P.TripText`).

`Modules/Items/Trader.lua` (`ns.trader`, the Flow Trader view): Auction.lua's full read hands it every listing
(`T.ReadStart` / `T.ReadListing` / `T.ReadDone`); `T.Listing` and `T.Deals` (pure) find listings under the vendor's
price or at half the item's usual price (`T.Usual`, from the price history). A purchase is a job of clicks:
search, `T.Pick` (what's still within the limit and the budget), then the game's own purchase calls.

`Modules/Gear/SetRecipes.lua` (`ns.setRecipes`, registry `gearSet`): `{ name, icon, what, offer(), wants() }`, a gear set
Flow can build: `SR.Build(key)` (`SR.Job`, run by SetBuild.lua) puts the wanted links on, saves the game's equipment set under that name
and icon, and switches back. `SR.IconFor(name, game)` is the picture a set shows (yours, the default, the game's). `SR.DefaultFor(name)` is the
default for sets of that name: the one the player set (`ns.db.gear.setDefault`, shared), its recipe's, its spec's;
`SR.SetDefault` / `SR.Reset` are the menu's "Make this the default" / "Reset to the default".
`Modules/Gear/SetIcons.lua` draws the sets on the bag window; `Modules/Gear/KeepSets.lua` builds the specs' sets.
(26.52.83) `Modules/Gear/SetChange.lua` (`ns.setChange`) is the one answer to "what would putting this set on change": `SX.Change(d)` (pure) plays
the click through (the set's pieces, a two-hander and the off hand, then `K.Plan`'s better pieces with `opts.skip` / `opts.worn` / `opts.linkOf`) and lists
what differs from what you wear; `SX.Slots` gives the bag slots for `ns.bagIcons.Highlight({ ["bag:slot"] = true })`, `SX.Lines` the tooltip's.
**Gear asked for in a fight** (26.53.40, `Modules/Gear/AfterFight.lua`, `ns.gearWait`): `W.Want(key, { what, act, on, look, blocked, hurry, settle, changed })` puts one thing on as the fight ends, by AfterCombat's queue.
It waits for what `W.Blocked` names (`W.UNTIL` has the words: a fight, dead, casting, a loading screen, Flow swapping gear), looks `W.LOOK` s after asking whether it's on, goes back to waiting when a pull came between, and
leaves it after `W.TRIES` refusals, one a fight. The last ask for a key wins; `W.End(key, how, say)` takes it off; nothing is saved. Keys: `set` (`SI.Queue`; `SI.PutOn(set)` is the one way to put a set on for
whoever asks, `SI.Click` also takes a waiting one back), `wear<id>` (`K.WearChosen`), `bag<n>` (`IB.BagLater`). `ns.ui.WaitMark(button, on)` is the mark. For things one click means clearly; not for building or editing sets.
`Modules/Gear/SetOrder.lua` (`ns.setOrder`, `ns.db.gear.setOrder`, per character, by name): anything that lists sets sorts with `SO.Sort(list, SO.Saved())`.
`Modules/Gear/SetEdit.lua` (`ns.setEdit`): the menu's edits. The game can only save what you're wearing, so `SE.SetSlot` puts the set on, saves
it and puts your own gear back, and saves nothing unless every other piece is on. `SE.Busy()` says whether Flow is swapping gear;
`SE.Carry(old, new)` moves what Flow keeps by a set's name.
**Save over a set only through these** (26.53.1): what Flow changes by itself through `SE.SaveOver(set, changed, by)`, which refuses unless every piece but
the `changed` slots is on (`K.Save` calls it); what the player chose through `SE.SaveInto(id, ignored, name, by)`, which flags the slots the set leaves
alone (a bare `SaveEquipmentSet` puts them back in); a new set through `SE.Create`. All of them first keep what the set was (`SC.KeepBefore`,
`ns.db.gear.setBefore`, `SC.VERSIONS` a set) for "Back to how it was before ..." (`SC.BackItems`, `SC.Back`).
**Wearing gear to save it goes through `ns.setBuild.Run(jobs, each, finished)`** (`Modules/Gear/SetBuild.lua`): it notes your gear, and for each job puts on
`pieces` (`use`: the game's set that has them), then `plan()`'s, checks that just that is on you, calls `save(changed)`, and at the end puts your gear back
(`SB.PutBack`, which waits out a fight; `ns.db.gear.setBack` finishes it after a reload). `ns.db.gear.setBuilds` has the last ones for the diagnostics.

A crossing can be a cast: `C.Casts(me)` (the hearthstone when ready and bound across the sea, the known `travelSpell`s),
`C.BestCast` / `C.CastWins` against `C.Best`'s ride; the step then carries `goal.cast`, which `N.ShowTravel` shows and the
Flow key casts. `ns.quests.HardAbove()` (the Flow menu's Quests section, `ns.db.nav.questsAbove`) is how far above the player
a quest may be; `H.Offer(..., picked)` gives no hearth step in a zone that isn't ticked.

**Is a trip to your class trainer worth it** (26.52.82, `Modules/Nav/TrainTrip.lua`, `ns.trainTrip`). `TT.Look(pause)` weighs every trainer
of your class (`TT.Trainers`) a piece a frame: the way there and back to your next step by `W.CostFn`, travel spells and the hearthstone with
its cooldown (`TT.Round`, pure), against `TT.Allowed` for the spells you use (`ns.spellUse`) and can pay. `TT.Judge` says "trip", "hearth" (once
it's ready) or "pass". `TT.Step` gives the errands' `train:class` step its points: a milestone at one trainer for a trip, else optional at any.
`TT.Rows` is the "trainer" advisor's `rows`; its `check` still gives one line a spell, which the step counts. `/flow training`.

**A step across the sea worth going there and back for** (26.53.9, `Modules/Nav/RoundTrip.lua`, `ns.roundTrip`). A step whose source gives it
`goal.roundTrip` (`{ by, backBy, what, name, place, sec, sig, count }`; `TT.Step` does, when the verdict is "trip") and whose places are all on
another continent becomes three rows: `tour:go`, the step, `tour:back`. The planner can't place a step on another continent, so it plans only
`tour:go`, whose point has `lands` where the way home puts you, and `RT.Rows(plan)` puts the other two behind it. In order:
`RT.Cut(list)` (in `N:Collect`, stage `round`) leaves only the step, what's beside it (`RT.Joins`), what's in the town you're in and `tour:back` while you're over there;
`RT.Join(goals)` (after `C.Judge`) adds the trip at home and has the crossing wait for it; `RT.First` (in `N:Options`, after the other rules)
puts it first, or right after a picked, urgent or held step or the one you're on your way to. `RT.Phase` (pure) says "go", "out", "home" or
"over" from `ns.db.nav.roundTrip` (this character's), so a reload changes nothing; `TT.Step` keeps to the same trainer while it's "out".
`ns.db.nav.roundDone` keeps what you left there from being offered at once. `RT.WhyNot` (pure) is every reason there's none, and
`RT.Line(key)` says it under "class training" in the diagnostics. Another source can use it: give its goal a `roundTrip`.
The town you're in (26.53.15): a walled city's own map (`ns.gates.Walled`), all of it, or else `RT.WALK` yards on foot (`N.WalkBetween`) of the
spot where you stood when the place first had a step, plus `RT.BESIDE` of you, no further than `RT.LEAVE` from that spot. The place is
`rec.stop` (`RT.StopAt`, pure: another once you're `RT.LEAVE` yards off, in a city, or landed), and a step taken stays till it's done
(`RT.Carry`). `RT.Kind` (pure) lets in only what's done by standing there; `RT.Choose` (pure) takes a chain whole or not at all. They come
after the trip's own step and before `tour:back`, which `RT.PutOff` tells RouteWatch isn't a broken promise. `RT.Tick` looks every 2 s and asks for
a new route only when one would differ. The trip then has `RT.MORE` seconds left at least, `RT.MAX` more in all.

**Where your hearthstone is worth most** (26.52.40, `Modules/Nav/HearthWhere.lua`, `ns.hearthWhere`). For every inn you can
use with a step of yours within `W.ROUND` yards, and your home: over the steps ahead (the route's, and those that only wait
for a crossing), the way there from your other steps, and from your home for a trip away (`W.TRIP`), less the cast and the
way from the inn. The way is what you really have: `C.OnwardFn` (on foot, known flights, rides), the crossings, your travel
spells. Sooner steps count more, hand-ins, pickups and unticked zones half (`W.Weight`), a hub a little more (`W.HUB`).
`W.Places`, `W.Matrix`, `W.Rank` and `W.Better` are pure; `W.Look(pause)` asks the game a piece a frame (`slices` of the
`hearth` source) and keeps the answer (`W.Fresh`). `W.Better` wants a clear lead (`H.LEAD_MIN` steps, `H.LEAD_TIMES` your
home's worth, `H.MIN_SAVE` seconds saved; a city `H.CITY_STEPS` steps outside it). It's said in two places: a line on the
crossing's card, for an inn close to where you land (`W.ForCrossing`, kept in `ns.db.hearth.promised`), and the step, for an
inn you're at (`H.Choose`). The step also needs a sign you quest from there: the crossing's word, `W.MANY` steps to quest at
round it, or a quest taken by it (`ns.db.hearth.accepted[inn][questId]`) with an objective within `H.WORK_NEAR` yards
(`H.QuestingNear`, 0.35.776). An inn passed up isn't offered again, nor a lesser one beside it, until the ticked zones
change or twice as many steps are round it (`ns.db.hearth.passed`, `H.PassedUp`). The tick is `ns.db.hearth.off`
(`H.On`, `H.SetOn`) wherever it's shown. The diagnostics' "--- hearthstone" has the best three inns with their numbers and why
there's a step or not.

A capital (`walledMap`, `N.IsCity`) is a hub, not a questing zone, and isn't picked (0.35.789): `N.ZoneOn` is
always true for it, the zone filter never leaves it out, and the zone lists drop it (`N.NotCities`; a grey line
with `N.CITY_TIP` says what a city gives instead). Its quests to pick up are sorted by `N.QuestKind(raw)` in
`N.CityRiders` after the zone filter (0.35.778): class quests stay (and may take you there); a breadcrumb that
leads into one of your zones is a step of its own, tagged "leads to <zone>"; a chain part leading into your zones
and a profession quest ride along only while another step of yours is in that city ("while you're here"); the
rest leave the route (`N.cityLeftOut`). Where a quest leads is `N.QuestLeadsTo` (its mobs, the droppers of its
items, its objects, who takes it in, and for a breadcrumb the next quest's giver), read once per quest by
`N.CityQuestLeadsTo`; a breadcrumb to a quest you've taken or done leads nowhere.

Auto-accept (`Modules/Quests/AutoTurnIn.lua`, 0.35.791) goes by two ticks, `ns.db.quests.autoAccept` (Flow's
route, on unless turned off) and `ns.db.quests.acceptAll` (everything, grey quests too): `AT.Allows(all, route,
onRoute, fromItem)`, where `onRoute` is a step that has you take it (`AT.Routed`, by id or, for lists
without ids, by title; **`Modules/Quests/TakeStep.lua`, `ns.takeStep`, 26.53.191, is the one answer to "does this step take a quest, and
which?"**: `TS.Of(goal)` is the number in a `pickup:<id>` key, or `goal.takesQuest` of a step called after something else, with
`goal.takesName` for the quest's name; a new step of that kind sets both, and never ask the key yourself. `TS.On` is "is it on the route?") or one judged to be the route's, and `fromItem` a quest with no NPC (an item started it). **The quest on
the screen is judged by itself, at once** (26.53.69, `OR.Judge` in OffRoute.lua): the route hears of a quest a hand-in opens only seconds
later. `AT.Decide` gets `judged` (true, false with `off`, or nil: the quest data is still being read) and waits for nil alone, up to
`AT.ROUTE_WAIT`. What is left is `AT.left` (`AT.Leave`): its line over the bar (`AT.LeftWords`), tooltip (`AT.LeftTip`) and click (`AT.LeftClick`,
the reason's `fix`). While the window is up it's judged again when `AT.Stamp` changed. A list with names only asks `AT.IdByTitle`. Repeatable hand-ins are never
taken, but for one that takes a crate you filled for a quest in your log (`ns.filledCrates`, 26.53.119); a visit the player does by hand (`AT.Paused`, below) leaves it all to them. The ticks stand on the game's gossip and quest
windows (`Modules/Quests/AcceptBar.lua`, `ns.acceptBar`: a child frame on each window's top edge, like
GameButtons.lua's tabs, off with "Flow buttons on WoW's windows"), in Flow Settings (Quests) and in
`/flow accept route | all | off`.
**One visit to an NPC** (`Modules/Quests/Visit.lua`, `ns.visit`, 26.53.35) runs from their first window (`V.Window`) until the windows have been
closed for `V.GAP` seconds, the target is let go or they're clicked again after that close, or someone else's window comes up. Ctrl or Shift held at
the first window, or Ctrl pressed later, makes it by hand (`V.ByHand`) to its end. **Anything Flow does by itself at an NPC asks `AT.Paused()`**, never the keys: quests, the
one gossip picker (`VendorTalk.lua`, `OneChoice.lua`), a party member's shared quest (its window is a visit of its own). What Flow would have done is
noted with `V.Left(what)` for "auto accept" in the diagnostics. The same visit keeps which pages were opened (`V.MarkShown`, `V.WasShown`). Not part of it: selling and
repairing (a shop's window, with their own ticks) and "Join?" (always yes). The tooltip's line is `AT.TIP` where `AT.QuestNpcs` or `AT.ActsNow` (the quest data's NPC, or a line
picked before) says Flow would act, `V.Line` while it's by hand, which `B.Line` also puts over the accept bar. Everywhere else the words are `AT.HOLD`.
**A quest that starts something the moment it's accepted** (`Modules/Quests/StartsNow.lua`, `ns.startsNow`, 26.53.31) is held on every
one of those paths and for a shared one: `AT.Decide` gets `starts` (why) and answers "hold", so its page stays open, `SN.Hold` puts a
line over the accept bar (`bar.line`) and one in chat, and a list opens it last, once a visit (Visit.lua). `SN.Of(facts)`
is the one pure rule: the quest's words (`SN.Words`: escort, protect, defend), else the quest data's flag 2 (the party is asked) when an
objective begins with a fight, or Questie's own never-accept list (read at runtime) has it, else what was learned. The flag alone isn't
enough: stories and errands carry it. Learned: `QUEST_ACCEPT_CONFIRM` followed by that quest in your log, `ns.db.facts.startsNow`, shared
as `E|questID` (`tools/share-facts.ps1`, `startsNow` in `Learned/Facts.lua`). Off with `ns.db.quests.waitEscort = false`. **"Join?"** from
your group (`Modules/Quests/EscortParty.lua`, `ns.escortParty`, 26.53.35) is answered yes whatever else goes on (`EP.Decide`; a full log waits for a free slot, `EP.Room`); whether the
quest came is checked (`EP.Check`) and kept for the diagnostics (`EP.Lines`, under "shared quests"). Names go through `EP.Same`: on Forever `UnitName` gives a first and a last name, messages
"First Last", the combat log "First-Last-Realm". You starting one: `EP.Count` names who isn't on it (`EP.Way`: a way of asking the game is believed only when it knows *you* are on it), and
`EP.HoldLine` adds to the held page's line who is known not to be able to join. Never written to the party.
**And once it's taken, it leads** (`Modules/Quests/StartedQuest.lua`, `ns.startedQuest`, 26.53.200). `QUEST_ACCEPTED` asks `SN.Kind` (whatever the setting) and keeps
`ns.db.nav.started.taken[quest] = { t, over }` for the character; `N:Options` asks `SQ.First` before every other rule and gives `by = "started"`: the quest's own objective step,
not its hand-in, for `SQ.LEAD_SECS` (30 min: an escort can be lost without the game failing the quest). `over` names what you had put first by then: that gives way, a pick made since
doesn't. `SQ.Asked` keeps its steps through every cut (`N.PickedIn`), and `SQ.Running` lifts the holds for level, elites and an escort's enemies. A new word for `by` has to be known in
`B.HOLDS` (Beside), `RT.First` (RoundTrip), `RW.Theme` (RouteWatch: counted with "urgent", kept on purpose), `MK.BY_WORDS` (MarkTip) and `BR.Look`'s `held` (BetterRoute).
**Failed:** `SQ.Mark` gives `<quest>:failed`, and `pickup:<quest>` once you've abandoned it, `urgentYards` (`SQ.AGAIN_YARDS`) for `SQ.AGAIN_SECS` after it was first seen failed; later the failed step has `SQ.BESIDE_YARDS`, and abandoning it (`SQ.Gone`) starts the time afresh (26.53.201). In professions mode
`SQ.Asked` keeps it only for a quest the mode teaches by (`PF.Teaches`). What that mode cuts is worded by `WO.ProfMode` (WhyOff.lua), for `WO.Of` and the hand-ins (`H.Now`).
**What to use on whom:** an objective done with the quest's thing carries `goal.useOn = { item, who, words, have, need }` (Goals.lua); `SQ.UseWords` (pure) makes the row when the log's words name
neither, unless `HowTo.lua` has the data's own instruction; `SQ.Order` takes an order only from the quest's own text (every creature named there, and the sentence of the first says so; English).
**Keep someone alive through waves** (`Modules/Quests/DefendQuest.lua`, `ns.defendQuest`, 26.53.232). `DQ.Read` (pure but for the data) says whom a quest that `SN.Of` calls an "event" has you protect
(`DQ.Whom`: the quest's "Protect ..." or "Defend ...", English; a name only from who gives it, takes it or is in its instructions, "him" only when that's one person) and what with (HowTo.lua's first
instruction). `DQ.Apply` runs after `SQ.Apply` in Goals.lua: the row (`DQ.Row`, `DQ.ROW_MAX` letters), `goal.guard = quest`, and the spots: the thing's, and the protected one's while attackers are on them
(`DQ.On`, latched `DQ.LATCH` seconds) or once the thing is used (`SL.Spent`). `DQ.Changed` asks for a gathering (`N.GotIt`) only when that turns, and repaints the Flow Tracker when `DQ.Tail` (health, wave)
says something else; `N:FormatStop` adds the tail. `DQ.PageLine` is the part `SN.PageLine` adds before you accept.
**What happened in it** (`Modules/Quests/StartedLog.lua`, `ns.startedLog`): `SQ.Took` starts a record for every quest that begins at once, `ns.db.nav.startedLog[quest] = { run, the one before }`, this character's, and a
look once a second while it runs (`SL.Read`: nameplates, target, mouseover, focus and whom those attack; this client keeps the combat log from add-ons). Attackers are those whose like attacks someone of the
quest's; `SL.Waves` puts them in waves, `SL.GAP` seconds without a new one between two. Uses of the thing: the cast at it, or the right-click with its name in the game's tooltip and what followed (many
things report no cast). Deaths (`SL.Fell`) come from `UNIT_DIED` and `PARTY_KILL`, which say nothing of a source, and from nameplates that go; `run.fell` has when, those together as one. `SL.Over` learns `ns.db.facts.started[quest] = { first, n = { 3, 4 }, gaps = { 46 }, lo, hi, foe, thing, again }` (`SL.Merge`: the most of each wave, the soonest), shared as
`U|quest|first|3,4|46|lo|hi|attacker|thing|again`. `SL.DecorateFailed` puts why it failed on the `<quest>:failed` step (`goal.failWhy`, only what Flow saw). Diagnostics: "--- started quests".
**The buttons in it:** `SL.Attacked()` (attackers on the one you protect) stands for an enemy targeted in `BP.Candidates`, buttons 3 and 4's and button 2's; `SL.Around()` is `around` in `ns.fight:Info()`, which makes
the fight "Several enemies" and nothing else: `attackers` and `onYou` stay yours, so no heal, potion or escape is advised for it.
**What an NPC offered** is in the trail of "--- auto accept" at every window (`AT.OfferLines`), with "NOT OFFERED" and the NPC's words for a `pickup:` step of theirs that wasn't there. Why a giver
holds a quest back (Triage while somebody else is at it?) isn't known: those lines are there to settle it, and the player is told nothing meanwhile.

`Modules/Nav/Crossings.lua` (`ns.crossings`, registry `crossing`): `{ how, faction, a = { name, place, map, x, y }, b = ... }`,
a zeppelin or boat between two continents. Its `navGoal` gives one step a continent where steps of yours wait
(`C.Waiting`, `C.Best`: shortest from you to the boarding place plus from the landing to the nearest of them);
`C.Learn` corrects both ends from a real trip (`ns.db.nav.crossingEnds`).
**What comes before a crossing** (26.53.154; until then `C.Holds` held it for the steps on this side): `C.Judge(goals)` at the end of `N:Collect` asks
`WholeWay.lua`: the steps of this stay by the order of the zones, never all those on this continent. `C.ForPlan` in
`N:Options` turns that into `deps` for each plan and undoes it after (`C.Undo`), so a pick counts at once. It holds nothing for
your own pick, or once you've set off (`C.SetOff`). `C.Believed` drops a learned end more than `C.OFF` yards from where the crossing is. A held crossing's flight waits too (`FS.First` isn't asked). The card's line
is `C.WhenWords`. Until then the planner's weight alone held it: that multiplies the way *into* a step, so it said "board from
where the way is shortest", not "last", and a ready hearthstone took the rest away.
A crossing whose two ends are on one continent (Grom'gol to Undercity, optional `sec`: the ride and the wait) is never a
crossing to another continent (`C.Best` takes only one that lands on another continent); it's a step (`ride:<key>`, `C.RideStep`)
only while the quickest way to the route's next step starts with it, and the travel planner takes it (its `goal.before` = the step
 it's for: `N.ApplyBefore` adds the zeppelin step to that step's `deps`, so the planner puts the tower first) (`T.Shuttles`: its
towers are `dock` places, the ride a way of kind `"ride"`, and the arrow leads to the tower). Flights go by the routes the
flight maps showed (`FN.Shown`, above; until 0.35.943 by the flight map's "reachable" mark, `N.LearnReach` / `N.CanFly`, which
only says a flight path is yours).
**The way on from a landing** (0.35.943): a crossing and a cast in its place (`C.Best`, `C.BestCast`) are weighed by what
they cost here plus the way on from where they land to the nearest step, and that way on is priced as the route prices a
trip (`C.OnwardFn` -> `C.Onward(land, step, walk, air, ride)`: the walk by the ways between zones `G.PlanWalk`, the flights
and casts of the travel graph `T.Cost` (a kept `T.PlanCost`, which also returns the first and last place of the way), a
ride `R.Way`; the least wins), for the `C.PRICE` steps nearest the landing by the line (`C.NearestOn`). It was the straight
line: Teleport: Moonglade beat a ready hearthstone at Freewind Post for a step in Orgrimmar. The step's text says the way
on (`C.ThenWords`, `C.CastText`: "Cast Teleport: Moonglade, then the druids' flight to Thunder Bluff"), its details give it
leg by leg with why each flight counts (`C.OnwardLine`), and `/flow crossings` lists every way weighed (`C.weighed`).
Boats, zeppelins, flights, gates, rides and casts are still separate pieces that the travel planner joins per trip: a ride
isn't a way of the travel graph (`T.Edges`), so "cast, ride, then fly" is priced for a crossing but the arrow's
"Quicker: ..." line can't offer it.

`Modules/Nav/FlightStep.lua` (`ns.flightStep`, 0.35.807): the same for a flight. While the travel planner's quickest way
to the route's next step (`T.Way`, weighed against the walk by the gates as the arrow's `steer` weighs it) has a flight in
it, its `navGoal` `flight` gives one step, `fly:<from>><to>` ("Fly from Freewind Post to Thunder Bluff"), at that flight
point's flight master (`FS.Master`: the flight NPC Flow knows within 250 yd of `ns.db.flights[from]`), with `before` =
the step it's for. `N:Options` asks `FS.First` and puts it first (instead of that step, or while that step was first),
so the arrow, the map's dot and the Flow Router all go to the flight master; the flight holds `FS.HOLD` seconds so it
doesn't come and go as you walk. `N.FlightBegun` calls `FS.Begun` when you take off: the step it was for is held
first (`N.Commit`, why `"flight"`, after which `FS.First` steps aside) and the goals are gathered again, so the flight
step leaves the route. Its kind is `flights`, under the group `flights` with `flightpaths`. `RW.WayTo`
(RouteWatch.lua): turning to a step whose `before` is the step you were heading for keeps the promise. (26.52.50) `FS.Choose` is the one
place that decides on a flight, for the step going up, staying, and `FS.Recheck`, which looks every `FS.LOOK` seconds and gathers the
route again when the flight isn't the way any more; `FS.Held` lets go once the walk is as quick. The step's point carries `lands` (where
the flight puts you down) and `flown` (the ride in running yards), a zeppelin's (`C.RideGoal`) too: the planner's `far` measures the
next leg from there. The diagnostics (`/flow dump`)
has its line ("flight step").
**Being carried to where a flight begins is on the way to it** (26.53.184). `FS.Leg` (pure) sorts a flight taken into `there` (the one planned), `start` (to where the
planned one begins, or where who the arrow led you to puts you down: the druids' flight, Rides.lua) and `elsewhere`; only the last lets go (`FS.LetGo`, with the hold
an earlier flight made). `start` holds the step with why `"ride"`, which `FS.First` lets the flight step go before, and the flight step goes on being made in the air
(`FS.LegStep`, from `N.taxiTrip.leg`, kept through a `/reload`). Places are compared by name or by where they are (`FS.SamePlace`, `FS.Where`): a ride's names are Flow's,
the game's are in the player's language. `N.FlightBegun` asks the same for a step without a flight step (`N.fly`, `N.ride` with `N.rideFor`).

`Modules/Nav/TravelPromise.lua` (`ns.travelPromise`, 26.53.72): a travel step you've gone for (`RW.Went`, the measure of a broken promise) goes on being made by its source, `FS.Step` or `C.RideStep`, though the quickest
way is another by now. `TP.Kept(prefix, me)` gives it with the step it leads to; `TP.Over` says when it's given up or can't be, `TP.Worth` when a way without a cast is clearly quicker (the planner's margin for a trip). `TP.End(why)` lets it go, and
`P.KeepWhy` says that reason in a broken promise: code and theme `gone`, apart from `cut` (there, and left out) and `after` (it waits for a step that isn't planned; theme `waits`). A new source of travel steps asks `TP.Kept` too.

A `routeKind` may say what it does on a custom route (`custom`): `"lines"` for the quest kinds (the picked lines stand in
for them), `false` for a kind that starts unticked there (professions), nothing for an errand that starts ticked. While a
custom route is on, `N:Includes` / `N:SetKind` / `N:SetAllKinds` read and write the custom route's own ticks
(`ns.db.nav.focusKinds`, `F.KindOn`) for the other kinds, and `F.Filter` keeps those steps beside the lines' (`F.Errand`).

`Modules/Nav/Focus.lua` (`ns.focus`): a custom route's quest lines (`ns.db.nav.focus`, per character). `F.Line`
(pure) turns a picked quest into its chain: what's undone before it, what the data chains after it, and on to the
quest that teaches a class spell. `F.Filter` (called as Nav gathers steps) keeps only the lines' steps and adds the
line's next pickup. `N:Select` is wrapped to add a line.

**A custom route is one of two kinds, and `F.State()` is the one place that says which** (26.52.101): `"lines"` (only the lines you
picked, `F.Active()`), `"first"` (something you put at the top, everything else after it), nil (exactly what the order or the mode
gives). `X:Mode()` answers "custom" for both, so the radio, the colour and the arrow need nothing more; ask `F.State()` when the kind
matters, `F.StateText()` for the words, `X:Base()` for the order that plans the rest. `nav.sorter` is "custom" only for the lines.
`Modules/Nav/Picks.lua` (`ns.picks`) keeps what you put first: `N.selection.queue`, the last clicked on top, at most `PK.MOST`; an entry is a
step, a quest line or a dungeon run (`PK.Lead`, `PK.Remove`, `PK.Undo`), or since 26.53.265 something only added (`PK.Add`) or a step taken off ("One list", under Flow Planner). `PK.Keep` holds their steps on the route whatever is unticked,
`PK.Order` gives the planner their ranks (OPT `lead` and `picks`; `P.WithNeeds` gives what a pick waits for the same rank), and the rest
is planned from where they leave you. `PK.Look` (each gathering) drops one that's done or gone; one that only waits stays. The last gone:
"Back to Shortest." (or Auto) once. Undoing lets go of every hold the pick made (`PK.LetGo`), and the step that led before it is weighed first again
if that was under `PK.BACK_SECS` ago (`N.keepBack`). Saved per character (`nav.picks`, `nav.selectedKey`); an older save's custom route stays one of lines.

Every entry that adds to a custom route (a step's menus, the step card, Flow Improvements' links, a dungeon's menu, Flow Quest Line, `F.AddLineItem`) takes its words from `N.CustomAddLabel(ctrl, kind)` (the table `N.ADD_WORDS`: for a quest, a step, its line, a whole line, a dungeon, what it reads with Ctrl, with no custom route, and beside one; `N.AddKind(goal)`) and its click from `N.CustomAdd(only, add, why)`: a click keeps what's on the route and puts this at the top (`N.addFirst`; on a custom route of lines it joins them; on one you've changed, or with Flow Planner open, it's only added: `N.addFree`, unless the entry says `top`, as the ^ does and the menu of a step on the route), Ctrl held is `OQ.Only` with `add(true)`. What `add` says in chat it says only without `only`. A step's `add` is `N.StepAdder(goal)`. Menu entries come from `N.CustomAddItem` (marked `customAdd`; `Menu.CtrlChanged` redraws them as Ctrl goes), buttons follow Ctrl through `N.OnCtrl`. The ^ is `N:PutFirst(key, ctrl)`, the same `N.CustomAdd`; its tooltip and the line under it follow Ctrl (`M.UpTipLines`, `M.PaintUp`). `F.OffItem(goal)` takes a step off, `F.MenuItems(goal)` is the rest of a line's entries.

`Modules/Nav/Legs.lua` (`ns.legs`): times each trip between two steps (`L.Look`, pure, a look a second) and
keeps the quickest by pair of 40-yard squares (`ns.db.nav.legs`, shared by your characters). The planner's
`legs` option (`L.Yards`) answers "exact" (the cost) or "area" (stretches the straight line).
[FLOW-GRAPH.md](FLOW-GRAPH.md) is the plan for sharing them and for a whole-game order.

`Modules/Quests/QuestBags.lua` (`ns.questBags`): sorts every quest thing in the bags into hand in / sell /
bank / finish / stuck (`QG.Plan`, pure). `QG.MarkTurnIn` (called from Goals.lua) sets `goal.frees`, and with
nearly full bags `goal.keep` (the planner never cuts it as too far) and a low weight. `QG.Waits()` and
`QG.NeededHere(id)` tell Flow Banker what to put away and what to take back out.

`Modules/Items/BankMoves.lua` (`ns.banker`, 26.53.76): what Flow Banker's buttons move, and its grids. `B.List` (in) and `B.TakeOut`
(out) decide; `B.AgreePut` and `B.OutCells` make the cells of Deposit and Withdraw from those same lists, so green is just what
goes (`B.Green`). One choice an item for both, `B.Rules()`: "bank" or "carry". `B.PutPlan` and `B.TakePlan` give `{ green, n, slots }`,
the stacks to go and those that fit now; `B.Button` turns one into a button's words, on or off, and its tooltip. What's held back is in
`B.stayWhy` with its reason. Sell, keep and destroy choices are the page "choices" (`B:ShowOverrides`, `B.ChoiceLines`), which has no tab.

`Modules/Items/KeepAmount.lua` (`ns.keepAmount`, pure): how many of a material your professions need
(`K.Need`: a guide's remaining points, one craft of a grey extra, a stack for Skinning's and Herbalism's
extras; nil where it can't tell). The `professionMaterial` rule puts it on its verdict as `keepCount`;
`D:Decide` turns the bag slots over it (`D.OverSlots`) into a `surplusMaterial` verdict (auction house),
and `B.TakeOutRows` takes what's over it out of the bank (`row.take`, `K.TakeSlots`). It also registers
the `craftNow` advisor (what you can craft for skill with what you've saved).

`Modules/Crafting/PlanKeeps.lua` (`ns.planKeeps`, 26.53.103): one count for the skill plan and what's kept. `PK.Of(prof, id)` gives `K.Need` the
plan's own chances (`SP.Chance`), what the plan's walk takes to your training cap (`PK.Plan`, `SP._simulate`, once a skill) and `beside`: the guide's recipes
made off its path (`K.OffPath`) or a material after its last stretch (`K.Onward`: the points you hold too little of the next material for, `K.ONWARD_STACKS` stacks
at most, looking as far as the craft's aim, `PK.Top`). The plan's held pass makes no more of a recipe than `PK.Most`, so the two can't disagree: the test
"nothing the skill plan counts on is over" goes through every craft's guide.

`Modules/Crafting/ProfChoice.lua` (`ns.profChoice`, 0.35.1025): one choice per profession, saved per character in
`prof.choice`: `asgo` (keep, gather, never buy), `fast` (buy at the auction house: `craftbuy` steps and the skill
plan's auction step only for these) or `notnow` (`P.ForGold` true, so nothing is kept; `ns:ActiveProfessionPlan()`
leaves it out of the route's profession steps). `PC.Migrate` reads the old `prof.gold` / `prof.keepFor` ticks until a
choice is saved; `PC.Partners` moves a gathering profession and its crafts together (26.53.95: a craft on `notnow` leaves its
gatherer alone). Shown as ticks since 26.53.95, all from one pure maker, `PC.Ticks(prof, q)`: a craft's `aim:<key>` and `buy`, a gathering
profession's `keep:<craft>`, which is the craft's own choice (`PC.Tied`) or, for a craft that lives on something else too
(`PC.SIDE`: fish and Cooking), `prof.sellFrom[gatherer][craft]`, asked by `professionMaterial` through `PC.SoldFrom`. `prof.mustBuy[prof]`: buying
came with the aim because nothing gathers for it (`PC.CantGather`), so it isn't a tick. A craft's aim (26.53.98) is `Modules/Crafting/CraftAim.lua`'s
(`ns.craftAim`, saved in `crafting.aim` as part of `crafting`: `pace`, `carry`, `cap`; `prof.aimAt` says when each was set, so `CA.Loaded` can tell a lost one at a load, 26.53.155), and `CA.Of(choice, aim)` (pure) says the one in use: `notnow` when the choice is, and never
`carry` with `fast`. Each profession's aims are `CA.List(prof)`, the default first: the crafts' four, or a gathering guide's own `aims` (26.53.172: Fishing's `water`, `pace`, `cap`, `notnow`; `CA.Has` asks, and Herbalism, Mining and Skinning have none).
Fishing's aim and the tick for its fish are two things. `SP.Pace` is its number, `SP:Targets` its optional step, `SP.Behind` Flow Improvements' words,
not for `water`, "Enough for the zone I'm in" (26.53.206, `Modules/Crafting/FishZone.lua`, `ns.fishZone`): that has no number for your level (`SP.Errand`: the errands' skill-up step, only for a profession without an aim). `FZ.Words`
is Flow Improvements' line when your own skill is short of `FS.Need` for the zone you've stayed in (`FZ.Settle`: `FZ.STAY` seconds; a city, a flight and a dungeon leave it), with `FishPlan.lua`'s place to level in first. `FZ.Target` is its optional step by the same rule (26.53.209): `t.water = { zone, to }`, made by `FP.SpotsIn` for that place alone. The zone that counts and the place are saved (`prof.fishZone`); on the way to the step, and there, it takes `FZ.SENT` seconds since you came or last cast for another zone to count (`FZ.Led`), or arriving would end the step. And `SP.PlannedCatch` leaves those fish out of Cooking's count.
`CA.Set` is the one way to pick it, from every menu and the goal box; `PC.Aimed` moves the choice with it, `PC.Shown` repaints the places
that say it. `SP.Pace` is 300 for `cap` with `fast`, your level's for `pace` with `fast`. `PC.CarryAims` gave the old `fast` its aim once a character (`prof.aimed`), a saved `pace` left as it is. `PC.MenuItems` wraps them ("Focus on ...", `PF.OnlyItem`, first) for a
profession step's menu, `PC.RouteMenuItems` (your other professions, a `{ rule = true }` between two) and Flow Professions' buttons; `/flow profchoice` sets the same. A menu row with
`gone = true` (set in its `refresh`) isn't drawn (`Menu.Here`). `SM.Items(g, { left = true })` is a left click's menu: no "Open it". The diagnostics' "profession choices"
(`PC.DiagLines`, 0.35.1040) say each choice and where it came from; `PC.GoldNote` is the Fast plan's gold check.

`Modules/Crafting/ProfFocus.lua` (`ns.profFocus`, 26.52.3): **professions mode**, the route as a professions plan and
nothing else, per character (`ns.db.prof.focus`: `on`, `all`, `picks`, `buy`, `said`). The quests that teach one of its professions
(`PF.Taught`, 26.53.191: `SP.Tier`'s and the guides') keep their own steps: `PF.Asked`, in `N.PickedIn`. It isn't a custom route:
`F.Active()` is false while it's on, so the custom route's lines wait. The hooks all ask `PF.On()` (false while a
self-test runs, unless it sets `PF.testing`): `ns:ActiveProfessionPlan` and `SP:Targets` give the ticked professions
(target 300, `mode = true`), `N:Includes` asks `PF.Kind` (a `routeKind`'s `profMode`: `true` always on, `false` off;
kinds with `custom = "lines"` are off; the rest by your usual ticks), `N:Collect` cuts the list with `PF.Filter`
(`PF.Keep`), `PC.Of` answers for a ticked profession by "Buy what it needs", `N:Select` puts a step of it first
(`PF.TakePick`), `LP.Choice` carries it so switching is the player's own choice. `PF.StatusOf` (pure) says how each one
stands (go, train, capped, done, learn, noplan, unsure), `PF.News` what to say in chat, once. Its bar hangs under the
Flow Tracker (`PF.UpdateBar`), its line under the arrow (`PF.toggle`), its rows are `PF.MenuItems` in the menu's
Professions section (`Menu.ProfessionItems`, with the usual route's tick and `N.PROF_WAYS`). `PF.OnlyItem(prof)` starts it for one profession from a step's menu.
(26.53.204) The Flow Tracker's title bar names it too, as any mode that leads (`RT.Title`'s `lead`, from `RM.Lead`). `PF.Watch` runs `PF.PARTS` each on its own, first right
after the tracker is made (`ns.startUp`), and the diagnostics say what of it was on the screen (`PF.OnScreen`) and when it first was (`PF.NoteSeen`).
The design and what comes next: `docs/proposals/PROFESSIONS-MODES.md`.

`Modules/Crafting/FishSpots.lua` (`ns.fishSpots`, 26.52.3): the places to fish Flow knows. Spots are learned from your catches
(`FS.Note`, `ns.db.fishSpots`, shared by your characters) and guessed from fishing trainers' places; the skill a zone's
water asks for is `ZL.ZONES[zone][4]`, the skill nothing gets away from is `ZL.CleanOf`.

`Modules/Crafting/FishCasts.lua` (`ns.fishCasts`, 26.53.96): what became of each cast, by zone and skill (`ns.db.fishCasts.rows`): caught, got away,
too early, let go, or broken off with nothing said. Pure: `FC.Rate` (the share landed; nil with fewer than `FC.ENOUGH` fish on the hook, or when
too many casts end with nothing said), `FC.PerPoint` (catches a skill point), `FC.CastSecs`.

`Modules/Crafting/FishPlan.lua` (`ns.fishPlan`, 26.53.96): where to go. One place a zone (`FP.Places`), its trip and what its fish are worth worked
out a zone a turn (`ns.perf.Spread`) when you change zone or every `FP.KEEP` seconds; the choice (`FP.Rank`, pure) again when your skill, bags or
pick change. `FP.Landed` is your own count over the first game's rule (`FP.Share`); `FP.Lure` and `FP.LureHelps` are the one answer to "is a lure
worth it" (the step, the fishing button). The words say which of it is counted and which is a rule or a guess: keep it that way. A picked place is
`ns.db.prof.fishPlace`, dropped when professions mode stops. For its aim alone (`FP.Spots(own, max, true)`, 26.53.172) it's the zone you're in when
`FP.PASSING` of the fish are landed there (`FP.Passing`), else the best place as an optional step; no lure and no waiting for training.

`Modules/Crafting/FishSkill.lua` (`ns.fishSkill`, 26.53.61): your skill against a zone's water. `FK.Read` takes the amount and minutes from the
game's own text, `FK.On` is what's on you (food, lure, pole), `FK.Bag` and `FK.Sold` what you could put on, `FK.Way` (pure) the best of it,
`FK.Here()` all of that for the zone you're in. Two skills, never mixed: `ZL.OwnSkill()` for training, recipes and what raises it, `ZL.Skill()` (own and
bonus, `FK.Water`) for a zone's water. Whether the game counts a bonus there isn't known: `FK.Note` keeps catches and refusals that could tell in
`ns.db.fishLog`, `FK.Counts` reads them, and the words say "if" until then. The action `fish:boost` offers the food before the first cast.

`Modules/Crafting/BetterRecipe.lua` (`ns.betterRecipe`, 26.53.11): materials wait for the guide's better recipe when only learning it is
missing. Pure: `BR.Step` (the guide's recipe you haven't got that takes a material, not green yet and within your training), `BR.WaitsFor`
(only for a craft at `BR.WEAK` or less, never for a vendor's material), `BR.Words`. `planProfession` leaves such a craft out of the held
pass, so its bank fetch goes too; `BR.Skipper(prof)` is `SP.MakeNowSkillUps`' third argument (craftNow, CraftAim, CraftHint). The guide's own
recipe for your skill is never skipped. `BR.For` names the recipe in the `professionMaterial` rule, `BR.HeldFor` lists them in Flow Professions.

`Modules/Crafting/Sellers.lua` (`ns.sellers`, 26.53.11): who sells what, read at `MERCHANT_SHOW`: recipes and whatever an `itemSource` marks
`vendor` (`SL.Worth`). `ns.db.facts.sells[itemID][npcID] = { name, map, x, y, price, f }`, shared as "V" lines (`F.ShareLines`,
`tools/share-facts.ps1`, back as `sells` in `Learned/Facts.lua`). SkillPlan's `vendorPoints` adds them to the quest data's sellers.

`Modules/Items/OneFood.lua` (`ns.oneFood`, 26.53.11): the one food. `OF.Choose` (pure) gives `pick`, `backup` (fewer than
`OF.NEARLY_OUT` of the pick) and `dish` (Get my XP bonuses on, or Well Fed food not to be eaten to heal, and nothing that does both). The
`bestTier` rule asks `OF.Verdict` for food, the Eat button `BI.Agreed` (`OF.Goes`), the XP bonuses `XB.Foods`: ask it, never pick a food
apart, or one part sells what another has you make. What a step made is safe while `ns.db.routeKeep.made` has it.

`Modules/Items/XpFood.lua` (`ns.xpFood`, 26.53.190): food that gives XP, by its own tooltip (`XF.Read`, kept as `gives` in `BS.Static`), never
a list. While you level (`XF.Levelling`) the `xpFood` rule (order 8.5) keeps all of it, for every class, before every rule that lets food go;
your own choice comes first. `XF.Counts(id)` is the one question to ask. `OF.Choose` leaves it out (`OF.Apart`), so it neither takes the healing
food's place nor goes for it. `XF.Stay` (pure) says which kind keeps a stack in the bags (share of XP, then `BI.FoodScore`); `B.Pick` puts the
rest away (`XF.PutAway`), marked `noTrip`, which `B.TripStacks` leaves out: it's put away at a bank and never makes a step there. `it.xp`
(`BI.Rescore`) has the buttons offer it first when Well Fed is off and eat it last to heal. A tooltip that isn't whole yet keeps the food till it is.
"XP food" under "bag sweep" in the diagnostics names each kind, how many in bags and bank, and why.

`Modules/Crafting/HeldMats.lua` (`ns.heldMats`, 0.35.952): what your professions can do with the materials you
hold. Pure: `H.Index` (every recipe by the material it takes: your recipes, the account's book, the shared one),
`H.Can` (crafts the held materials allow; what a vendor sells never limits), `H.LearnState` (a recipe you don't
know, by the trainer's list: guide / known / trainer / later / far / greyLikely / nowhere / unseen; `H.GreySpan`
estimates grey from the guide's own steps), `H.Uses` and `H.Opinion` (what the keep rule is told: the recipe to
name, `more` = how many are kept for unlearned recipes, or `drop` with the sale reason), `H.HeldFirst` (make what
gives skill from held materials, surest colour first, capped by `H.CAP`), `H.ToLearn` (unlearned recipes whose
materials you hold). From the game: `H.Ctx(prof)`, `H.Use(prof, id)` (asked by the `professionMaterial` rule,
which passes `more` to `K.Need` and sets `i.notKept` for `unusedMaterial`'s reason, `D.NotKeptText`), `H.Lines`
(`/flow held`, diagnostics "held materials"). `planProfession` (SkillPlan.lua) runs the held pass before
`simulate`, which starts from the skill it leaves: steps `craft:<prof>:<recipe>` (`held = true`), `learnheld:<prof>`
(one step at the trainer, `cost` = the lessons' prices), `trainerlist:<prof>` (no list read yet) and
`readwindow:<prof>` (a recipe learned since the window was read has no colour). A profession you haven't learned
(planned, or "keep for") keeps only what its guide takes. `Modules/Crafting/RecipeSources.lua` reads the
trainer's list (`RS.Service`: the "skill asked" call answers name then rank; `RS.ListState` read / partial /
failed; `RS.Row`; `RS.Lines`). (26.53.204) **A visit answers the step, not the read**: `RS.Visit(ev, who, read)` takes the window's events ("show",
"settled", "update", "close"), `RS.Judge` says whether it's a profession's and how that's known (the game, its title, its lessons, a trainer Flow knows), and
`RS.Mark` keeps the visit (`ns.db.trainerVisits`, per character) from the moment the window is open, so `SP.AskTrainer` asks no more until `RS.Stale`. Every window is one
"[trainer]" line in the log, and an error in it is on the problems list (`RS.Run`, for Trainer.lua's reads too). The step's words are `trainAsk` (`RS.AskWords`), its
trainer's name put before them by `TS.Name`. `H.HeldWorth` is `H.HeldFirst` without what can't be expected to give a skill point, unless `H.Needed`. `R:MarkKnown` files a trainer-taught recipe by the recipe book (`R.BookProfession`).

**Verdicts are decided again a few each frame (0.35.936).** Any bag, gear or skill change forgets every
verdict (`D:Invalidate`), and a verdict costs about 1 ms, so whatever next asked for all of them paid for
the whole bag or bank in one frame. Disposition.lua now works through the bag slots itself, `D.WARM_MS` a
frame (`D.WarmStep`, the perf row "bags: deciding again, a few each frame"), and through the bank's things
once somebody asks with `D.Warmed(true)`. **Anything that needs every verdict at once** (a list of the
whole bag or bank, a count) asks `D.Warmed()` first and goes by its last answer until it says yes, or
leaves its work with `D.WhenWarm(fn)`: the bag marks' tick (`B.TickWork` "wait"), Flow Banker's bag look,
the Flow key's upgrade check (`X.WhileDeciding`) and its selling errand (`MM.CountNow`). One slot asked
for by itself (a tooltip, a click) is still decided on the spot.
(26.53.68) **Asking with the bank counts while the verdicts stand forgotten**, whether or not the bank was decided before (`warm.wantBank`), and a function left with
`D.WhenWarm(fn, true)` keeps the bank asked for until it has run (`warm.waitBank`); nobody asked since: the bank isn't decided again. A look for upgrades goes through `U.LookSoon`
(UpgradeNotice.lua), one however often it's asked for. **Out of patience** (after a login the items' details forget them every other second): `D.Settle(rest, withBank)` decides them
one at a time inside a `P.Spread`, never the next asker in its own frame (Flow Improvements after `Adv.READY` s, the route's sources after `N.READY`: `N.BagsReady`). "--- turns" names who still had `D.SPOT` or more decided in one frame.
**Work that rests on its way** (26.53.74) goes by them again only once they stand: `D.Resting(breathe, withBank, wait)` is a rest after which they all do, whatever changed meanwhile (Flow Improvements hands it to every advisor). What runs later than it asked asks again
(`B.NotYet`, the bag marks; (26.53.182) its lists, `B.LISTS`, go one after the other through `B.Steps`, each asking first, in a turn of its own once `B.LIST_MS` are
gone, and the slots get what the turn has left: `B.SlotShare`. A slot over `B.SLOT_LONG` ms is named in "--- turns" with its dearest part), and what follows a move of things runs in `ns.banker.WhenSure(fn)`. `D.Paced(fn, ...)`: decided within a share of the frame, so not put down in "--- turns".
(26.53.60) What follows the verdicts for good registers once with `D.Follow(fn)`, called each time all are in, and reads only the kept ones
of what leaves your bags with `D:Inventory(breathe, true)`: `Modules/Items/BagWorth.lua` (`ns.bagWorth`), what your bags would bring, one sum
for the gold on Flow Top Bar and the route's auction house step (what counts: [TRADING.md](TRADING.md)). It uses `P.RowOf`, one row of Flow Auctions'
Sell list, runs in `ns.perf.Spread` and never in a fight.
(26.53.82) `Modules/Items/BagRoom.lua` (`ns.bagRoom`) follows them the same way, only with `BR.TIGHT` free slots or fewer (`LR.Free(true)`: bags that take
anything): `BR.list`, the stacks that cost least to throw away, cheapest first. The amber x, its tooltip and Flow Improvements all read that list and `/flow bagroom`
works out the same one afresh (`BR.Judge`): anything else that names what to drop must too. `BR.Stays` says what's never on it, `BR.Worth` what a stack
brings (nil: not known, so not cheap either).
`Modules/Nav/QuestLine.lua` (`ns.questLine`, Flow Quest Line, 0.35.786) reads a quest's whole chain from the quest
source (`QL.Chain`: back by the quest that leads to it, forward by `nextQuestInChain`), gives the Flow Router's
rows their badge (`QL.Badge`: D or 2/10; `QL.MakeBadge`/`QL.SetBadge`) and opens the dungeon's menu or the
chain's window (`QL.Open`, `/flow questline`). The dot on the Flow Router's top row is `OQ.StepItem`'s click (only its quest,
or only that step); `F.AddLine` adds a step's quest line without making it next.
(26.53.10) Under its summary the window says the part shown (`QL.DetailsOf`: its asks, giver, ender) and what to do now (`QL.NowOf`,
`QL.NowLine`: its step on the route, else its giver; `QL.Way`), with a waypoint button. `QL:Show(quest, key, { lines, first, cant })`
is how Flow Dungeon Map opens it (`DW.QuestClick`), with its own words for the quest and the quest that comes first.
`Modules/Quests/QuestReview.lua` (`ns.questReview`, Flow Quest Log, 0.35.790) gathers what Flow knows of each quest
in your log from the route's own steps (`QR.Facts`: on the plan, `blockedGoals` with `heldAt`, their continent, its
dungeon, battleground, chain from QuestLine.lua) and gives it a word (`QR.Verdict`: now, later, run, drop). Drop asks
in Flow's own menu (`QR.DropItems`) and abandons through `QR.GameAbandon` (stood in by the tests). `QR.CheckCrossed`
names the droppable quests left on a continent when yours changes (`/flow questlog left`).
(0.35.950) `QR.Verdict` puts a finished quest before its dungeon or battleground (a hand-in, never "run"), says who
takes it (`QR.ToWords`, from the `:done` step's `npcs` and map), drops a dungeon's quest more than `QR.OLD` levels
under you, a battleground's while that route kind is off (`bgOff`) and a quest on its own `QR.GREY` under you, and
names a custom route in force: `F.SetAside` (Focus.lua) hands `QR.Facts` every step as it was before the custom
route's cut (`F.all`), so those quests keep their place and reason (`aside`); a quest with no step at all reads
"Flow can't place it". `QR:Show(only, view, words)` takes the summary line for a subset.
`Modules/Quests/QuestGroups.lua` (`ns.questGroups`, 26.52.37) groups Your quests by where each is done next (`QR.sortBy.log`
"place", the default, the tick By zone; the Quest header's other sorts give a flat list). `QR.Facts` notes every step of a quest with its
map, continent and number on the route (`stepList`); the deciding is pure: `GR.Steps` puts the next one first (an
unfinished quest's hand-in last, though Goals.lua lists it first), `GR.Place` says where that is (a dungeon by name with
its entrance's zone, a finished quest where it's handed in, else `unknown`: never where it was taken), `GR.Build` makes
the continents and zones in order with their counts, and `GR.Lines` leaves out what's folded. `f.stepMap`, `f.cont` and
the Zone column follow the same next step. In `QR.Paint`, `f.lines` is what's on the list (`{ group }` or `{ row }`, a
heading drawn on one of the same rows by `GR.PaintHead`), `f.shown` the quests in that order, folded ones too. Folds:
`ns.db.questReview.folded`, per character; while `QR.only` is set (Tidy up, those left behind) `QR.onlyFolds`, this look's
own. `QR.Select` opens the headings its quest is under (`GR.Reveal`).
(26.52.45) `QR.Lay` lays a row, and the headers over it, out as a tree (from `GR.ROW_X`, no Zone cell, the Zone header over
the headings) or flat. In Your quests a row's word is `QR.What`, `GR.KindOf`'s kinds as the headings count them ("Hand
in"), and `GR.TotalWords` says the line at the top from the same counts; `row.word` stays `QR.Verdict`'s (Tidy, the Zones
view). `GR.Reason` is the reason less what the headings say; the details keep it whole.
(26.53.152) `GR.Working` (pure) says which quests you're working on: to hand in, to do now, or to do in the zone the list is about (`GR.Main`: `FZ.now`, else where
you are). By zone they're `GR.Tree` (`GR.Build`, the zone being finished first), in any other order `GR.Flat`; either way "Later" holds the rest (by zone: with
zones of its own, keys `l:` and the zone's) and "Dropped for now" stands last (`FN.Rows()`, rows with `away`, in `f.lines` but never in `f.shown` or a count).
The sort is one choice, `QR.SetSort`, kept per character (`questReview.sort`); the tick By zone is `"place"` or not. `GR.Bands` gives each line its shade
(`ns.theme.BANDS`) and `GR.Brackets` the continents' brackets on screen, both pure and worked out over the whole list. A group with `shut` starts folded and keeps "opened" (`folds["+" .. key]`): ask `GR.Folded`, never `folds[key]`. Any filter or
tick that picks quests (`GR.Narrow`) lists them with neither. This zone isn't ticked over it (`QH.Viewed`); the Zones view still starts with it.
`Modules/Quests/ForNow.lua` (`ns.forNow`, 26.53.150): quests dropped for now. `FN.Why` (pure) says why a quest in the log can't be done now, `FN.Bar` why
it's kept all the same, `FN.Waits` what a dropped one waits for; `FN.Now` reads both from the game for the window (`ForNowWindow.lua`), the button and the
diagnostics. Kept in `ns.db.quests.forNow`, per character. Three questions for everyone else: `FN.Waiting(id)` (it waits: no step, not new, not accepted:
`Q:Missed`, `PickupRules`, NewQuests, LookAhead, WhereNext, `OR.Reason`, `AT.Decide`), `FN.Due(id)` (it's time: wanted whatever its zone or level, `Q.AskedAnywhere`,
and `FN.Keep` in `N:Collect` puts its step back after the cut by zones) and `FN.WaitWords(id)`. **A new source of pickups asks `FN.Waiting`.** `FN.Drop` is only
ever called from a click; `FN.Verify` looks a moment later whether the game did it. `FN.Watch` (every 5 s, outside) brings back what's due and makes the one
offer a visit (`FN.Say`, a `SetItemRef` hook for its link).
`Modules/Quests/QuestHere.lua` (`ns.questHere`, 26.52.91) is the two ticks at the window's top. The zone filter is one of three:
this zone (`QR.hereOn`, set each time `QR:Show` opens it, off with `only`), the zones picked in the Zone header
(`QR.filters.log.zone`, or `QR.zoneState` in the Zones view), or all; a pick clears `hereOn`, `QH.SetHere` clears the picks. Which
zones a quest is in is `row.zones` (`GR.Zones`: its steps, its hand-in, its dungeon and that one's entrance; where it was taken when no
place is known), and the header's values count by it too. `QH.Keep` (pure) gives the rows and the split "12 here, 18 elsewhere"; the
other headers filter what's left (`QR.Passes`). `QH.Follow` looks again at a zone change while the window is open. In the Zones view
"all" is `QH.Mine` (your questing zones and this one): every quest would be thousands of rows, sorted again at every quest taken.
Worth dropping (`QH.SetDrop`) is the What filter "Could drop" over `QR.Rows` in either view, with the zones, the What picks and `only`
put aside in `QR.dropWas` and given back by `QH.EndDrop`. Diagnostics "quest log" (`QH.Lines`). A test that opens the window gets it
with no tick on (`ns.tests.QuestLogAside` turns `QH.OPENS_HERE` off).
`Modules/Quests/QuestFind.lua` (`ns.questFind`, 26.53.117) finds a quest by anything in it, for every window with a box. A quest is an
*entry* (`QF.Entry`: its name and parts by kind, `QF.KINDS`); `QF.Look`, `QF.Pick` and `QF.Where` are pure. A window calls
`QF.Use(who, after)` when its box is typed in and `QF.Leave(who)` when it closes: the names, then your quests' parts, then everybody's are
read over frames from single fields of Questie's (`QF.DataParts`), not in a fight, and dropped with the last window. `QF.Search(typed)`
answers from what's in so far. The game's and Questie's calls are `QF.env`'s, which the tests replace.
`Modules/Quests/QuestSearch.lua` (`ns.questSearch`) is Flow Quest Log's box: while `QS.On()`, `QR.Paint` lists `QS.List` and nothing is
written to the filters; the other quests' rows are the Zones view's (`ZQ.Row`), worked out over frames (`QS.Fill`).
`Modules/Quests/QuestText.lua` (`ns.questText`, Flow Quest Text, 26.52.26) is a quest's text beside Flow Quest Log: a child
of its window (it stacks, moves and closes with it), opened by a row's Text link (`QR.TextLink`, `QR.TextClick`), by
`QR.Select` and by a row's click (`QR.RowClick`, 26.53.134); `ns.db.questReview.text` keeps it open. The game's calls are `QT.env`'s
functions, which the tests replace. As Blizzard's own code for this client has it, `GetQuestLogQuestText` takes the
quest's place in the log and `GetQuestLogRewardInfo` / `GetQuestLogChoiceInfo` its number, so nothing is selected;
`QT.Read` selects the quest (and puts yours back) only when that gives nothing, once each time a quest is opened, never
on an update. `QT.View` gathers, `QT.Blocks` (pure) says what's shown, `QT.Paint` draws only when that changed.
`QT.SideFor` picks the side with room, clear of Flow Quest Line; with none, the log's clamp insets hold both on the
screen. A quest not in your log: Questie's words, read as shown and never kept. Diagnostics "quest text" (`QT.Lines`):
the call that gave it, lengths, why none; never the words.
`Modules/Quests/QuestSteps.lua` (`ns.questSteps`, 26.53.134) ties objectives to steps: `QP.Of(id, which)` (which: the objective's number, "done", "pickup") finds the step with that key on the route, among
what's skipped, held, met in passing (a step's `parts` too) or cut, and says it: "step 3", "waits: ...", (26.53.258) "after the rest", "waits for your bank" (`QP.OFF`, by WhyOff.lua's code), with the whole reason (`WO.Of`) as its tip. Flow Quest Text's blocks carry it (`step`, `quest`, `whole`, `click`: a block
with one of these gets a button over its words), and `QP.Line` puts the quest line there. A click on a quest in Flow Quest Log opens that panel and no Flow Quest Line (`QR.RowClick`, wrapped in QuestText.lua): two windows for one quest were one too many.

`Modules/Quests/QuestTip.lua` (`ns.questTip`, 26.53.140) says every step of a quest, start to hand-in, wherever a quest is pointed at: `T.Lines(id, { more, bare, giver, max, hint })` is the
one call. `T.Of` gathers (the quest data, your log, `QP.Of`, `ns.writs.Price`; all through `T.env`, which the tests replace), `T.Say` puts it in lines. The game's quest list and objective tracker are only listened to
(`EventRegistry:RegisterCallback` for "QuestMapLogTitleButton.OnEnter" and "OnQuestBlockHeader.OnEnter", `T.EVENTS`), and the lines are in a tooltip of Flow's own (`FlowQuestTip`) beside the game's: never add lines
to the game's there, and never call its quest map's functions. The tracker says nothing when the mouse leaves, so Flow's tooltip looks ten times a second, only while it's up. AcceptBar.lua's line has `T.OfferLine` and `T.OfferTip`.
`Modules/Quests/QuestHeld.lua` (`ns.questHeld`, 26.52.122): a quest's thing in your bank or mail is one you have. Anything that lists
what's left of your quests asks it, never the log's `complete` alone: `QH.Finished()` (which quests are finished, and where the things
of those the game doesn't count are), `QH.Of(q)` (one quest, by objective), `QH.WORDS` / `QH.Line` for the words. It counts what the bank
(`SP.BankCount`) and the mailbox as last read (`BL.MailCount`) hold, not Flow Banker's "parked" list.
`Modules/Quests/Tidy.lua` (`ns.tidy`, `/flow tidy`, diagnostics "tidy") is the
tidy list, built from those rows: `T.Kind` (handin, drop, stuck), `T.Held` (every quest item of a quest in your log
that you own: bags by `ns.api.Count`, bank by `ns.db.bank.items`; the Banker's "parked" list names items flagged,
owned or not), `T.Frees`, `T.Build` / `T.TextLines` (pure), `T.RowLine` (Flow Quest Log's details panel), `T.Open`,
and the advisor "tidy" (`T.Advice`). Nothing in it abandons or destroys.
`Modules/Quests/HandIns.lua` (`ns.handIns`, 26.52.13): a finished quest is always handed in. Goals.lua marks a hand-in
with nothing left to do `goal.finished`, and every rule that takes steps off the route leaves those alone (the zones
you picked, the Battlegrounds tick, the holds for a step before them, the planner's 30 nearest); a new cut must too.
`N:Collect` calls `left(stage, list)` after each cut (`H.Watch`, `H.Left`, `H.Done`), so one that went says which cut
took it (`H.STAGES`: your choice, a wait, no way, or a mistake, which goes on the problems list); a new cut gets its
own call and stage. `H.Stand` / `H.Now` say where a hand-in stands ("route", "wait", "you", "none"): Flow Quest Log's
rows carry it (`stand`, `standWhy`, `over`), `H.CrossingLines` names those a crossing's step waits with, and `T.Advice`
speaks only of "none", and of unfinished quests to drop only while `QR.LogFull` (`LL.Nearly`, LeanLog.lua: 10 slots free of 40 or fewer).
`Modules/Quests/LeadIns.lua` (`ns.leadIns`, 26.52.87): whether a quest waits for the one that leads to it. The quest data's
"next quest in the chain" is no requirement (that's `Q:WhyNot`'s "needs"); the scan keeps who leads to whom in `Q.prevOf` and
holds nothing back itself. `L.Hold(id)` is the one answer (`Q:Missed`, `OR.Facts`, `ZQ.Row`, `W.Kind` and ZonesLeft's `L.Kind` ask it), kept
`L.KEEP` seconds; `L.Judge` (pure) decides from `L.Facts`: beside (`L.BESIDE`), `L.DETOUR` yards more by `FP.KeptCost`, before it
on the plan, or in your log and handed in there; and only a lead-in that would be a step of yours (`L.IsStep`). One let go stays so
(`ns.db.quests.leadFreed`, per character). `L.Offered`, from every offer (also `AT.Facts`, before it decides), frees a quest at once
and writes `ns.db.facts.notNeeded` (shared as "B" lines), which `Q:WhyNot` goes by: `L.NotNeeded`. It never undoes a lead-in's
going first where that's cheap, on another character. Diagnostics "lead-ins" (`L.Lines`).
A lead-in whose next quest you're on or past is gone (`Q:WhyNot` "crumb", `Q.Past`). `Q.Unlisted` and `Q.AddUnlisted` add the quests
you're on that the game's list leaves out; Journal.lua's "x" event is one that left your log without a hand-in (`J.LeftOnly`).
`Modules/Quests/OffRoute.lua` (`ns.offRoute`, 26.52.17): is a quest one for the route, and if not, why. `OR.Reason` (pure, from
`OR.Facts`) goes through the cuts in the route's own order; **a new cut on pickups gets a reason there**, or auto accept takes what the
route leaves out. No reason: it's the route's (`OR.Judge`, 26.53.69). The rules are the route's own: `Q.PickUp` (shared with the look through all
quests), `PickupRules().wants`, `N.CityRiders`, `D.Fit`, `D:Unpicked`, `ns.leanLog.Judge`. With an NPC offering it (`offer.here`), what only says "you can't get it
yet" doesn't count. The diagnostics ("offered, not a step") judge `OR.AGREE` of the route's steps that way and name those that differ; one the route
has read and hasn't as a step is a problem entry (`OR.Gap`). Each offer that isn't a step is kept (`ns.db.quests.offRoute`); `OR.Say` is a line in chat, only
with the bar off (once a quest, `offRouteSaid`; `quiet` reasons are the player's own choice). In a zone that isn't ticked an offer is left, chain or not
(26.53.150; one the quest data doesn't know too), but for your class's and what `OR.Near` says: it ends where you stand, or is done in the zone being finished.
`Z.HandedIn` (ZoneNotice.lua) then says once what the zone has. `N.planReadAt` counts from when the look the pickups
came from *began* (`N.KnowsFrom`, `Q:MissedFrom`): a plan made while it runs knows nothing of what changed since.
**The quests coming up, for your bags** (26.53.70, `Modules/Quests/QuestData.lua`): `Q:QuestItems()` says what items the quests in your log and those coming up ask for.
`Q.ComingRefused(q, Q.ComingRules())` asks whether the route will ever send you to one coming up, by the route's own parts: `Q.LevelFits` (judged `UPCOMING_LEVELS`
on), `N:YourTick("lowQuests")` (your tick, whatever a mode or custom route makes of it), `Q.ContinuesChain`, `nav.hidden`; `Q.AskedAnywhere`, your class's, picked and
a run's quests always count. **Only a refusal that lasts refuses here**, unlike `OR.Reason`: a full log, a part before it, a mode, a zone or dungeon not picked now, a city's or an
object's quest still count. A refused one is `refused` on the item's entry (`later` / `laterOut` beside a quest in your log), and the bags' rule `questNeeds` then keeps only what
`D.EasyAgain` says can't be had again. `Q:ComingAgain()`, at the end of `N:Collect`, judges the last look's quests again when `Q.ComingStamp` changed, and forgets the
verdicts only when the list did. Questie's data has no number for most of these quests, so none is kept by count. Diagnostics "quests coming up" (`Q.ComingLines`).
`Modules/Nav/WhyHere.lua` (`ns.whyHere`, 26.52.63): the other side, why a step *is* on the route. `W.Of(goal)` gives every reason,
strongest first, from what let the step on: `W.Facts` asks the functions the route is cut with (`D.WhyRuns` / `D.RoleIn` for the runs,
`F.LineOf` for the custom route, a route mode's `why`, `N.ZoneOn`), and `W.Reasons` (pure) words them. **A source of steps that aren't
quests writes `goal.because`** as it makes the step: what set it off, one whole sentence, or `{ words, how }` (`how`: what changes it). A
step that only gets you to another has `forStep`, `whyFor`, `helps` or `before`, and that step is named with its first reason. `N.CityRiders`
keeps its rule in `cityInto` / `cityAlong`; the dungeon source keeps the run in `forRun`. Shown by the stepNote `whyHere` (card, tooltip), `AR.FoldLines`,
Flow Quest Line, Flow Quest Text (`QT.env.why`), `/flow nav why` and the export's `why`, all in the same words. `W.Check` looks at a
few planned steps every 5 s and notes one with no reason as a problem: give its source a `because`.
`Modules/Nav/WhyOff.lua` (`ns.whyOff`, 26.52.84): why a step isn't on the route, for every kind. `WO.Of(goal)` gives the words and a code: held back
(`blockedBy`), hidden, cut in `N:Collect` (`WO.STAGES`, fed by the same `left(stage, list)` as the hand-ins), or left out by the planner, whose plan
carries `left = { [key] = { code, ... } }`. **A new cut calls `left` with a stage worded in `WO.STAGES`; a new place in Planner.lua that drops a step writes
`leftOff`.** A step with no reason is a problem entry. Shown by `/flow nav why`, "--- off the route" and the export's `off` / `offcode` (route-check.ps1).
`P.HeldPlaces` (Planner.lua): up to `P.HELD_PLACES` steps of quests in the log that miss the 30 nearest take the places of the farthest quests to pick up.
`Modules/Quests/LeanLog.lua` (`ns.leanLog`, 26.53.44): the one place that says whether a new quest waits. Two rules: the log nearly full
(`LL.Numbers(max)`: stop at 10 free of 40, start at 13, the same share of another size; `LL.Look` keeps the state, `quests.lean`, per
character), and one dungeon at a time (`LL.Next`: the run that's next, worked out once a second; `LL.Chosen` what you chose by what you
did, else the saved one, else `LL.Before`'s order). `LL.Judge()` gives a function for a batch of quests, `judge(id, raw, continues)` -> the
words and "log" / "run", or nil; every exception is in it. A source of pickups that has judged a quest writes `goal.lean` (`{ words, code }`,
or false); `LL.Hold` in `N:Collect`, after your zones, takes the waiting ones off as held steps (`blockedBy`, and `goal.leanHeld`, by which the
crossings, `HearthWhere` and Flow Planner pass them over). What you were walking to when a rule began stays (`LL.Walking`, `lean.keep`). `LL.Own` and
`LL.OwnRuns` name what chooses its quests itself (Flow Planner, Auto, professions mode, a party's route, a custom route; in Auto the quests of its `lowLast` wait all the same). Auto accept has the
verdict "lean" (`LL.Offer`), the quest window `LL.PageLine`, the Flow Router `LL.RouterLine`, a waiting run `LL.After` / `LL.RunTip`, the
diagnostics' "quest log" `LL.Lines`. A self-test has room and no next run (`LL.stand`, a `testAside`).
`Modules/Nav/LogRoom.lua` (`ns.logRoom`, 26.53.46): the log's room along the route. `LR.Gather` in `N:Collect` (after Overlap; `LR.Fit`, pure) sets the
quests to pick up, by worth (`LR.Tiers`, `LR.Before`), against the free slots: one without a slot gets the hand-ins that make it as `goal.deps`
(soft; `goal.roomAfter`; `LR.Undo` takes them off again), so whatever puts a step first goes to the hand-in (`P.ReadyDep`), and one no hand-in makes room
for is held (`leanHeld = "full"`). **A source of pickups needs no full-log check of its own.** `LR.Order` in the planner (`OPT.room`, the route's own plan
only, before Beside.lua) moves groups of ready hand-ins forward while room is short: an order's score is its yards plus `LR.EARLY` for each slot and yard
it's freed later (`LR.WORK` a step's own work), `LR.PER_SLOT` the extra yards a slot may cost. It never goes before a step asked for, a costly one or one you're
on your way to; with `LL.Own` nothing moves. `LR.on` is what went forward, kept more easily than won. Its last act takes an accept without a slot off
the plan (off code "full"). `LR.Opens(id)`: a hand-in whose next part is taken there frees none. Shown by `LL.Line`, the stepNote `logRoom`, auto accept
(`LR.Waits`, verdict "lean") and the diagnostics' "quest log" (`LR.Lines`: the count after each step, what moved, what it cost).
`Modules/Quests/QuestShare.lua` (0.35.950): a shared quest goes through `AT.Decide` with `fit` / `fitWhy` from
`QS.Fit(QS.Facts(id))` (on the route; else known to the quest data, level within `QS.BELOW` / `QS.ABOVE`, more than
`LL.STOP`'s log slots free, a dungeon's or in a picked zone or the one you're in), `sharedAll`
(`ns.db.quests.shareAll`, the In a group tick) and `rival` (never taken). One left to you is logged, noted for the
diagnostics (`QS.Lines`, "shared quests") and said once in one line (`QS.Left`, `QS.LeftText`).
Since 0.35.806 the window has two views (`QR.view`: "log", "zones") and a header a column (`QR.HEADS`; `QR.HeaderItems`
builds each filter menu, `QR.filters[view][column]`, `QR.Passes`). The log's rows carry their zone (`QR.ZoneOf`: the
dungeon, the quest data's zone as the route's zone map, or the first step's). `Modules/Quests/ZoneQuests.lua`
(`ns.zoneQuests`) is the Zones view: once a session, out of a fight, a few ms a frame, it files every quest
of the quest data under its zone map and its giver's (`ZQ.BuildIndex`, `ZQ.UiOf`); for the zones picked it sorts each
quest in batches (`ZQ.Start`, `ZQ.Row` with `ZQ.Context`: the plan, `blockedGoals`, `hiddenGoals`, `Q:Missed`, the
route's level floor and ceiling, Route includes, `N.ZoneOn`) and gives it a word and its reason (`ZQ.Word`; the
quest data's own "why not" is `Q:WhyNot`, the code behind `Q:Available`, put in words by `Q.WhyText`). `ZQ.Summary` is
a zone's line. The game button's `above = true` (`GB.Above`) stands a tab one strata over its window (the world map).
0.35.811: every header filter is one pattern, `{ all, set }` (`QR.PickValue`, `QR.PickAll`, `QR.AllOn`, `QR.Ticked`;
Zones' zones are `QR.zoneState`, its Show all "the zone you're in"); its entries are `stay` menu entries with a
`refresh`, so the menu stays open and the window too. Where a quest is comes from `ZQ.Places` (where its giver,
object or item's dropper stands, where its objectives are, and the quest data's own zone) and `ZQ.ZonesFor` (where you
do it and where you take it; the filing only when nothing else is known); the log's Zone column goes by the same order
(`QR.ZoneOf`). `QR.LineState` says how far along a quest line a quest is (done, on, next, later) for the Line column.
`QR.Verdict`'s third value says what a quest that could drop is part of and whether anything needs it (`QR.PartOf`,
`QR.Matters`). What you point at goes in a panel at the window's foot (`QR.ShowDetails`, `QR.DetailLines`,
`QR.PlaceText`), not a tooltip over the map. "Show on map" and "Map" arm `ns.mapOpen` (the game's own zone button opens
the map); `Modules/Quests/QuestPlaces.lua` (`ns.questPlaces`) marks a quest's places on the open map from the quest data
(`QM.Spots`, `QM.Show`; Flow's own frames on the canvas, cleared when the map or Flow Quest Log closes). Lint now
refuses a module table set in two files (`ns.x = ...` after another file's `ns.x`) and a function defined twice with
`:` in one place and `.` in the other.
`Modules/Quests/QuestPick.lua` (0.35.792) adds `QR.Select(id)`: the step card's quest link (`N.QuestLink`) opens Flow Quest
Log scrolled to that quest (`QR.ScrollFor`) and lights its row (`QR.MarkPicked`, wrapping `QR.Paint` and `QR.Show`).
26.52.22: with Ctrl held the same link opens the game's log on the quest's full text, by `ns.mapOpen`'s "log" kind
(`Modules/Nav/MapOpen.lua`): a secure button over the link while Ctrl is held, answering to `ctrl-type1` only, whose press
goes to the game's Quest Log button and whose release to the quest's own line (`useOnKeyDown` set before each half;
`O.LogStep` decides, pure). The game's log folds other zones' sections as it opens, so `O.ExpandFor` runs between the two.
A line an add-on has touched (`issecurevariable`, `O.LineOf`) is never clicked. `O.LogText` is the diagnostics' line.
A link whose words and click follow Ctrl is `N.FollowCtrl(link, { words, tip, arm, disarm })` (Nav.lua), and links along a
window's foot are placed by `N.LayoutLinks(f, links)`: rows by what fits, each link sized for its longest words.
`Modules/Quests/Events.lua` (`ns.events`, 0.35.793) reads Questie's event dates itself (`EV.Window`, `EV.Within`, `EV.IsOn`):
`EV.State(id, q)` is Questie's answer from load time unless the date has crossed a start or end since, so `Q:Offered`,
`hiddenByQuestie`, the quest steps (`EV.Over` + `EV.Hold` in the "questie" navGoal: "event over") and Flow Quest Log
(`eventOver`) follow it. `EV.Look` runs every `EV.TICK` (5 min) and says when an event begins or ends.
`Modules/Quests/NewQuests.lua` (`ns.newQuests`, 0.35.793) keeps quests NPCs offer that the quest data doesn't have
(`ns.db.facts.offers`, account; `ns.db.newQuestsMe` per character: offered to it, or not its own), makes pickup steps of them
(navGoal "newQuests", `NQ.Steps`), and marks one gone when a character it was offered to sees its NPC's list without it
(`NQ.Note`; Flow Quest Log: `gone`). Shared as `O|...` lines (`F.ShareLines`, `tools/share-facts.ps1`, Flow Hub `qoffer`).
`Modules/Quests/Rivals.lua` (`ns.rivals`, 0.35.844) finds rival quests: two that can't both be finished because one's work
undoes the other's standing (Gelkis Alliance and Magram Alliance). Found at runtime, never from a list of IDs: the quest data's
`exclusiveTo`/`disabledByQuest`, a `reputationReward` that lowers the other's reputation-objective faction, the game's word that
a kill for one lowered the other's faction (`ns.facts.RepOfKill`, RepKill), or the kill targets' NPC `factionID` matching the
other's giver or taker (`RV.Undoes`). `RV.Judge` keeps the side you're furthest along (handed in, finished, standing, quests
after it); `RV.Apply` (Nav.lua's Collect) holds the other's steps with the reason and a rival's pickup; `AT.Decide` returns
"rival" for an offer (never taken for you; `RV.Say` tells you why); Flow Quest Log marks it "Could drop" or "can't finish"
(`rival`); advisor "rivalQuests" says to drop or abandon it. Pairs seen are kept in `ns.db.quests.rivals` (account). The
diagnostics' "--- rival quests" shows what each rule read.
`Modules/Items/CrateSteps.lua` (`ns.crateSteps`, 0.35.908) plans quests that count crates you fill ("1/3 Waylaid Crates
delivered"). `CS.Apply` (Nav.lua's Collect, before the rival quests) finds each objective whose own words (`CS.Words`, the
title left out) name a family of crate in your bags (`CR.Family`: "Waylaid Crate" of "Waylaid Crate: Journeyman Herbs");
while you carry fewer ready to deliver than it still asks for, `CS.Plan` makes each crate's steps (`CS.CrateSteps`: read its
label; `Bank: take out` its materials; or `Get 10 Kingsblood for ...`, blocked with what you have; then `Fill ...: 10
Kingsblood`, the Flow key's crate:use) and adds their keys to the objective's `deps`, so `N.HoldForDropped` holds the
objective and its turn-in with "first: ..." until the crates are filled. The game's count still decides when it's done.
What a hand-in of the family takes (QUEST_PROGRESS's required items) is kept by item number once the objective's count goes
down after it (`CS.ConfirmNow`, `CS.Confirm`; `ns.db.crates.handIn`, account; `.notFor` when the count stood still for `CS.SETTLE`
seconds). A crate a quest wants is filled from everything in your bags (`CR.wanted`, `e.forQuest`), not only what's spare, but for what
something else counts on (`Modules/Items/CrateShare.lua`, `ns.crateShare`, 26.53.122: `SH.Held` = your crafting plans' own sums,
`PK.Plan`, or what another step's `keeps` names, whichever is more; `SH.Stock` gives what's free, with the words for the rest). The crate's
list is read from its bag slot (`C_TooltipInfo.GetBagItem`); what can't be read is printed word for word in the diagnostics' "--- crates".
`Modules/Items/FilledCrates.lua` (`ns.filledCrates`, 26.53.119) answers "is this a crate I've filled?" for all of it. `FC.Judge` (pure), surest
first: a hand-in took one and it counted, or didn't; filling a crate made it (`sealedOf`); else inferred from the item: soulbound, no
vendor price, no quest item, nothing to open, its name ending in the family's noun and saying "Sealed" or a tier crates come in. `FC.Ready` is
what `CS.Apply` sets against what's left: with enough ready there are no crate steps, no `need` and no `CR.wanted`, and the objective's
text becomes the delivery (`FC.Step`; the log's own words stay in `g.logWords`). `FC.Wants` reads what your quests want from the log itself, not
from the route, which may be a custom one without them. The disposition rule `filledCrate` (order 1.25) keeps one, with the quest's name in
the reason. `FC.Fill` (pure) learns what a fill made over several bag events, up to `FC.NEAR` seconds apart. For auto turn-in
`FC.Choose` picks a hand-in from an NPC's list only when a hand-in of yours or the game's words for it say which crate it takes, and `FC.Page`
lets a page through only when it takes nothing but filled crates and the quest still wants them.
`Modules/Crafting/CraftBank.lua` (`ns.craftBank`, 26.51.28): a craft step whose materials lie in your bank. `CB.Apply` (Nav.lua's
Collect, after the crate steps) sets every craft step's materials (`kind = "craft"`, `reagents`, `makeCount`) against your
bags, then your bank (`CB.Stock`, shared by the list, less what another step's `fetch` already takes out), and makes a
"Bank: take out ..." step (`CB.Step`: key `bank:<the craft's key>`, `fetch`, `before` and `helps` = the craft, its
`optional` and `provider`) that the craft waits for (`deps`); the craft's first line says where its materials are
(`CB.FirstLine`, `CB.CanWords`). Left alone: a craft already waiting for a bank step, a locked one, and a plan's step
marked `stocked` (SkillPlan.lua sets your bags and bank against its own steps and makes `bank:<profession>`). `before`
makes the bank visit the way to the craft for RouteWatch (`RW.WayTo`). "--- craft bank" in the diagnostics.
(26.53.107) Then `CB.Merge` puts one step in place of all of them, and of the skill plan's own (`craftFetch`; what each craft takes is its
`bankTakes`, only for a recipe you can make, or one whose step, `byTrip`, is in the bank's town: `SP.SameTrip`): key `bank:crafts` (`CB.ALL`),
`uses` = the crafts, `CB.Fetch` = what comes out (one recipe from two sides once, no more than the bank has and your bags have room for),
`serves` = their keys. A craft with nothing to make it of is locked (`CB.Missing`), and so is one whose materials go to a craft before it
(26.53.108, `CB.Makes`: how many of each recipe what comes out makes, which the step's words say too). An item name the game hasn't loaded
is asked for by `SP.ItemName` and the steps are gathered again when it comes; a pick or a custom route's own step is called what it says now (`F.SaysNow`). `CB.Keep` / `CB.Undo`: a step handed back at the next
gathering is as it came. `CB.Settled`, late in Collect, leaves out crafts that went; `CB.Split`, after `N.SplitProfessions`, puts the visit in both lists: before
the crafts beside the route, and on the route as `passing` (optional, `detour` = `CB.DETOUR`), as training is (TrainStop.lua). `CB.AfterPlan` names the
town of the bank the plan chose. The planner's `prune` takes what waits for a dropped step off with it (`waiters`), and weighs that step without them.
`Modules/Crafting/CraftFirst.lua` (`ns.craftFirst`): the one answer to "can it be made now, and if not, what comes first" (`CF.Of`, pure; `CF.Now`) and the one
maker of its words (`CF.Text(goal)`, `CF.BankWords`). Anything that names a craft step uses `CF.Text`, never `goal.text`. A bank beside an auctioneer
(ServiceSwap.lua) is a bank like any other once both windows opened there within `SW.VISIT` seconds (`SW.Together`, `SW.both`). The XP-bonus
food steps (`XB.Worth`) are optional with `detour` = `XB.WorthYards` (a dish's buff minutes x its percent, as running yards).
`Modules/Quests/Writs.lua` (`ns.writs`, 26.53.133) is for an objective that counts other quests, begun by things in your bags ("1/3 Craftsman's
Writs fulfilled"): right after the crate steps in N:Collect, `WR.Apply` finds it by its words (`WR.KNOWN`, and families learned from what begins a
quest: `ns.db.writs.families`, account; one that collects an item is left alone) and judges each writ in your bags, bank and log by its own quest
(`WR.Judge`, pure): done, too low, or for what it asks "held", "make", "buy" (these can be done), "short", "dear", "none". The objective itself is
always off the route (`blockedBy`), since the game counts it when a writ's own quest is handed in: "first: read ..." beside a `writ:read:<item>` step
(after `writ:bank:<item>`), or "no writ you can fulfil: ...". What's blocked is in no crossing's list (`WW.Judge` sees only the route's steps).
Cheap is `WR.CHEAP` and `ns.rareDrops.Fits(cost, quest)`. For one in the log, too dear blocks its steps and takes out its `qbuy:` (`WR.Block`), and one
yours to make gets `writ:make:<quest>:<item>`. None of these steps has a `useItem`: the Flow key opens and reads no writ.
Since 26.53.139 all of it is left to the player ("left to you: ...", `goal.canPick`) unless `WR.Asked()` has the quest (put first, a custom route, "Only
this quest", Flow Planner) or a writ that can be done has its customer within `WR.NEAR` of a step of the plan (`WR.IsNear`; it stays within
`WR.NEAR_KEEP`, or while it leads: `ns.db.writs.near`, per character). Asked for, `WR.Buy` finds what's missing: the writs among Flow's prices
(`WR.Look`, by name from the quest data, a few a frame), each at one house's prices, chosen by `WR.Pick` (pure: writ + items + `BW.Fare` of the trip, a
customer beside one already chosen costs none; `ns.db.writs.buying` keeps the choice), as `writ:buy:`, `writ:item:` and `writ:to:` steps. Those and
the log's own (`WR.Link`, before the route's filters) are the objective's `deps` and have it as `inGroup`, so a pick or "Only this quest" brings them, and a
pick that waits lets them lead as a group (`PK.Order`). `WR.OfferWords` keeps auto accept off a writ's quest (`o.yours`), `WR.TipLines` is the
`itemTipPart` "writ", and the disposition "writNotWanted" (1.955) sells one when the auction house pays more than a vendor.
`Modules/Items/CrateValue.lua` (`ns.crateValue`, 26.51.10) weighs each crate to fill: `CV.Apply` (inside `CR.Now`) gives each entry
its sale empty (`CV.SaleOf`: Flow Auctions' `P.Check`), its cheapest bundle (`CV.FillCost`, materials valued by `CV.ValueOf`),
what a hand-in pays (`CV.PayOf`: learned, or a crate of the same tier, quality and kind) and `CV.Plan`'s act: "quest" (the
cheapest crates for what a quest still wants, `ns.db.crateValue.need`, per character, set by `CS.Apply` through
`CV.SetQuestNeed`), "favor" (cheapest Favor first up to `CV.Wanted`: the Favor vendors' recipes for your professions up to
`CV.TIER_AHEAD` past your cap, unknown to you, less the Favor held), "sell", "lookup", "keep", or "spare" (the setting
`ns.db.crates.fillSpare`). `CR.PickFor` fills only quest, Favor and spare crates. The disposition rule `waylaidCrate` (order
1.95) keeps or lists a crate with `CV.Reason`'s words; Flow Auctions' Sell rows carry it for `P.WHY_RULES`. Learned from the
game (account): `ns.db.crates.shop` (MERCHANT_SHOW, what costs Merchant's Favor and its "Requires" lines), `.pay` (the
quest window's reward at QUEST_TURNED_IN, by the item it took), `.sealedOf` (what a fill made: FilledCrates.lua), `.info`,
`.favorId`. `Modules/Items/KeptWorth.lua` (`ns.keptWorth`) is the advisor `keptWorthSelling`: kept-for-what-it-is items
(`KW.RULES`) the auction house pays at least `KW.TIMES` a vendor for; never a sale.
`Modules/Items/SpellReagents.lua` (`ns.spellReagents`, 26.52.79) reads the "Reagents:" line of each class spell you know from its tooltip, a few a
frame after login and when your spells change; no table of ranks. `SR.Of(name)` -> "now" / "past" / "later" and the words, asked first by the
`ownClassReagent` rule (BagPurpose.lua); nil (the game doesn't say) leaves the old rule. `ns.db.spellReagents.asked` (per character) is what each
spell has asked for. Its advisor and its navGoal `spellReagents` (optional) are what to buy. `Modules/Rotation/SpellUse.lua` (`ns.spellUse`):
`SU.Of(spell)` -> "fights" (cast lately), "keys" (your rotation), "bars" or nil: ask it before suggesting anything for a spell.
`Modules/Items/LockedBox.lua` (`ns.lockedBox`, 26.52.79): the lock on a box is the game's "Locked" line in its bag slot's tooltip
(`LB.Read`), never slot info's `isLocked` (the slot is busy). The `lockedBox` disposition says what opens it (a key only when `A.SkillShort(A.SkillNeeds(its tooltip), A.Skill)` is nil: 26.52.118); `LB.Pressed` watches a press of "Open".
`Modules/Items/BankBags.lua` (`ns.bankBags`, 26.52.119): the `spareBag` disposition. `SP.ReadBank` keeps `ns.db.bank.bags` (`BB.Read`: `{ bag, size, used, inv, id,
kind, sure }`, size 0 = a bought empty slot) and `ns.db.bank.asked` (this client's answers, for the diagnostics); a bank read before that counts by `parts`. `BB.Judge`
(pure) gives every bag in your bags and bank a place on you, then in the bank; `BB.Now` keeps it until `D.keyGen` or the bank changes; `BB.Swaps` are those for the
bank, `BB.Swap` does one and looks (`BB.Look`, `BB.Done`) whether the game did it. `ns.db.bankBagsMove` (the account's): a bank bag's things were seen to go along.
`Modules/Items/BagSlots.lua` (`ns.bagSlots`) is the one place that asks for a bag's equipment slot and moves bags; Flow Top Bar's strip uses it too.
`Modules/Items/SalesLog.lua` (`ns.salesLog`, 26.52.119): `ns.db.sales` (this character's), the last `SL.MAX` vendor sales `{ id, name, n, price, at, why, slots, back }`:
Flow Seller's as each leaves your bags, yours from the buyback tab (`why` nil). The bank's containers are `SkillPlan.lua`'s, never the keyring (`SP.IsBank`).
`Modules/Items/UseNow.lua` (`ns.useNow`, 26.53.109): the one answer to "should this be read or used now?": `UN.For(id, verdict)` -> `{ why = "step" | "route" | "learn", goal }` or nil, for the (o), the tooltip's line and Flow Banker
(`B.Needed`). `UN.Now()` works the set out once a frame at most, from the step you're on, the steps on, beside and locked off the route (`UN.Doable`: nothing it waits for, and you're at it) and `X.Learnables` (Actions.lua, read again when your bags,
a skill or your level change). A step that has the player use, read or open something out of their bags carries `useItem = itemID`; `inBags = true` as well when it's locked only for having no place on the map; `reads = true` for a book, which the Flow key offers
only if the game lets you read it. Not for a quest's item used at a place (its own button has that), nor the hearthstone. The slots are painted again when `UN.Sig()` changes. Diagnostics: "--- use now".
`Modules/Items/SellChoice.lua` (`ns.sellChoice`, 26.53.106): the words for a sale by hand and for a choice that lasts, and its Undo. `D.SetChoice(id, what, by)` and `D.SetNever(id, on, by)`
(Disposition.lua) are the only writers of `ns.db.sell.mine` and `.never`; `by` is the click in words, kept by `SC.Note` in `ns.db.sell.how` (per character: `{ what, by, at, was }`). A choice the
player should see made goes through `SC.Make(id, what, by, name)` ("sell", "keep", "list", "back"), which gives a line with what was `before`; `SC.Say` puts it in Flow Seller (`V.DrawLines`) or, with
that closed, in chat, and Flow Banker shows its own over the grid (`B.said`). `SalesLog.lua` hands each stack you sold yourself to `SC.Sold`: no line where Flow would have sold it (`SC.Offered`, `D:DecideId`).
`Modules/Items/HowGot.lua` (`ns.howGot`, 26.53.94): how you got each item, the `howGot` part of the item tooltip. `ns.db.howGot` (this character's): `copies` by the item's own ID (its GUID, which the tooltip's data has too)
`{ id, name, o = { how, who, what, at, paid, first } }` (or `either`: two alike that came together), `stacks` by item number `{ lots, cut }` (`cut`: some were used, so only the last lot is told), and `notes`, what came and isn't
put to its copy yet. An event only calls `G.Note` or, where your bags must prove it (a vendor, a quest's reward, a trade), `G.Expect`; `G.Settle` does the rest 1.5 s later, never in a fight or a dungeon unless you point at the item.
Letters: `G.MailRead` holds one `mailRead` against the next (`G.FromLetters`, pure: letters and bags before and after). More new copies than came: nothing is said (`G.Match`). `G.Tidy` at login drops what's been gone a week, 300 of each at most.
Other players' names are in there: never put it in `Share.lua`, `Export.lua`, the log or a problem.
`Modules/Items/GoldPlan.lua` (`ns.goldPlan`, 26.53.53) is Flow Auctions' Gold view, the one that opens away from an auction house too (`/flow gold`; `H.Place` hides the bar's buttons there):
a plan over the lists of `GoldHour.lua`. `GP.State` gathers, `GP.Plan` (pure) writes the lines, `GP.Farm` chooses the farm (measured, then slow to sell, then a hint; never a dungeon),
`GP.Auctions` reads your own auctions against their posts, `GP.Can` and `GP.Go` say and do what a click does. What's saved for is the registry `goldGoal`. Your bags are gone through by `P.Spread`,
only while it's open: `GP.Rest` stops both when it's closed, and a search of Questie by a mob's name (`Q:NPCsByName(names, while_, done)`) waits there. `Modules/Items/MobDrops.lua` (`ns.mobDrops`) adds a step to `G.Job`: followed things that sell, dear enough (`MD.Items`), the mobs that drop them from Questie as it runs,
kept when you can farm them alone (`MD.Fits`) and it's no world drop (`DC.Judge`), in the zone with most of them. It never says a chance or a gold an hour: at `MD.TRY` of your corpses the mob is in
`G.Mob`'s list or gone. `MD.GoTo` sets the waypoint at a mob's place.
`Modules/Items/GoldHour.lua` (`ns.goldHour`, 26.53.16) is the lists under that plan: what makes this character the most gold an hour. `G.Job` is a list of
small steps over what others keep (zones and time by source from `FarmLog.lua`, a corpse's loot and skin from `ns.db.dropLog`, a kill's time from `KillCost.lua`, the
`gatherNode` kinds with Questie's spawns read as they are); `G.Run` does them `G.BUDGET` ms a frame, `G.Start` keeps the answer `G.KEEP` seconds, `G.Lines` prints
the same for the diagnostics. The pure parts (`G.Mob`, `G.Runs`, `G.Best`, `G.Headline`, the cells and tips) take their numbers. A new way to make gold is a list in `d` with
`perHour` and `hint` on each row: `G.Best` compares them all. Luck is `F.Luck` in `FarmLog.lua`, the one rule for it.
`Modules/Fight/KillCost.lua` (`ns.killCost`, 26.52.92) is what a kill costs you and so how long a drop takes. A `fightProbe` notes the mobs in the fight; `K.Judge`
says whether it counts and how many died (any of: your target dead, its XP line, its corpse looted, which `DL.OnLoot` tells it). Then a window (`K.Open`,
`K.Step`, fed by movement, cast and loot events, no timer) splits the time till the next pull into the mob's (`rest`), the walk and idling. `ns.db.killCost[mob]`
(per character) is running sums by the mob's level, faded by `K.AGE` a level you gain, capped at `K.KEEP` kills and `K.MAX_MOBS` kinds; `K.Seed` starts it from
the profiler's fights. `K.Chance` blends the quest data's chance (worth `K.PRIOR` corpses) with your looting, `K.Rank` sorts droppers by a kill's time over that,
and `K.Verdict` names a fastest only when the gap beats chance. Shown by `DT.ListLines` (Ctrl), the stepNote `killCost` and `/flow speed`; **it changes no route**.
`ns.db.dropLog[mob].t[item]` counts only corpses looted while the item was needed, and `DL.Tally` goes by it.
`Modules/Quests/MobTip.lua` (`ns.mobTip`, 26.52.90) adds the Ctrl lines on a mob's tooltip. `Modules/Quests/SkinLog.lua` (`ns.skinLog`) has the skill a mob
needs (`S.Need`, a rule by level), the words (`S.Line`) and your record, `ns.db.skins[profession]` (shared): `d[over] = { tries, points }`, `over` your
skill less what it needed, `c` the colours the game wrote a corpse's line in, `least`. `S.STEPS` is an assumption, used until `S.ENOUGH` tries near your
skill. `Modules/Quests/DropLog.lua` keeps `ns.db.dropLog[mob]`: `n` and `items` (quest items, every corpse, as before), `a`, `l`, `junk`, `gear` (all
loot, only corpses looted alone), `s` and `k` (skinned), `g` / `no` (what gathers from it). It loads before `LootFilter.lua`: it must read the window at
`LOOT_READY` before Flow's junk filter takes or closes it.
`Modules/Quests/DropChance.lua` (`ns.dropChance`, 26.52.77) is the one rule for "is an item that starts a quest worth killing this mob for"
(`DC.Judge`: your own looting, else `Q.DropRate`, else how many kinds of mob and zones `Q:DropInfo` counted, else worth it). The nameplate's "!"
(`ns.questMarks.DropMark`), its tooltip (`AddDropLines`) and the tracker's line (`Q:DropNear`) all ask it. `ns.db.quests.dropSince` (per character)
keeps when each such quest came on the list and which zone let it in.
`Modules/Quests/DropLines.lua` (`ns.dropLines`, 26.53.65) takes Questie's own line for such a quest off the mobs that aren't worth it. Questie notes it for every
dropper (`QuestieTooltips:RegisterQuestStartTooltip`, kind "itemFromMonster", key `m_<npc>`) whatever its option `enableAvailableItems` says, which only hides
icons. With that option off, a `hooksecurefunc` on that function takes the note out of `lookupByKey`, in memory, and keeps it in `L.hid`; `L.Back` puts the same note
back when the option is on (a hook on `QuestieQuest.ToggleAvailableQuests`) or `DC.Of` changes its mind. Its `lookupKeysByQuestId` is left alone, so its own
`RemoveQuest` works as before (hooked too: what it removed is never put back). A quest is judged once, over frames (`L.Go`), and a redraw then costs a table look.
`L.Word(id)` reads Questie's table for the diagnostics. A Questie without those functions: `L.listens` is false and nothing happens.
`Modules/Items/SellNotWear.lua` (`ns.sellNotWear`, 26.52.76) is an upgrade the player would rather sell. Two values of the per-character
choice (`D.SetChoice`, `ns.db.sell.mine`): "list" (sell it at the auction house, don't wear it) and "wear"; `ns.db.sell.listed` keeps
when, and `SN.Settle` ends a choice once the thing is sold, worn or gone. The rule `sellOrWear` (order 9.5, before `equip`) holds
an unbound upgrade a sale leaves `SN.Need` for (`v.held`; setting `ns.db.sell.askWear`), and the advisor of that name asks. **Whatever puts gear
on or counts on it without `D:Decide` asks `SN.NotToWear(bag, slot, link)`** ("yours", "ask" or nil): the gear sets (`K.Wants`), the weapon
after fishing (`X.BestWeapon`), a one-hander's partner (`G:BestPartner`), weapon training, the `gear` advisor. A new such place must too.
Verdicts and inventory rows carry `listed`: Flow Seller's "make room" and BagRoom.lua leave those alone, and one makes the auction house trip worth it.
`Modules/Nav/DungeonArt.lua` (`ns.dungeonArt`, 0.35.793) looks for each dungeon's picture in the game's files by name
(`DA.Bases`, `DA.Path`: `Interface\WorldMap\<Name>\<Name><floor>_<tile>`), once a version, after working out how a missing
file reads on this client (`DA.Calibrate`, `DA.Rule`); found ones are in `ns.db.dungeonArt.found` and `DM.MapOrArt` draws them
("art:<floor>" for a floor) where the game's map list has none.
`Modules/Nav/DungeonWindow.lua` (`ns.dungeonWindow`, Flow Dungeon Quests, pull request 48, 0.35.850) lists every dungeon
(`D:Catalog`) and one dungeon's quests (`D:QuestList`) grouped by what each is for you (`DW.GroupRows`), with a waypoint to its
entrance. (26.52.74) Part of Flow Dungeon Map's window: `DW.Attach(f)` puts the dungeons in `f.left` and the quests in
`f.questPanel`; `DM:Open(name, tab)` is the one way in ("quests" or "bosses", nil keeps the tab), and each draw calls
`DW.Follow(name)`, so the picture, bosses and quests are always of one dungeon. `DM.Layout` (pure) folds the list, then scales.
`Modules/Nav/DungeonWings.lua` (`ns.dungeonWings`, 26.52.74): a wing's name to its dungeon and wing (`DG.Split`), wing and floor of the
picture (`DG.FloorFor`, `DG.WingOfFloor`: only dungeons whose floors are known to be wings), and the wing you're in by the small area's
name, learned from bosses met in any language (`ns.db.nav.wingZones`, `npcWing`).
`Modules/Nav/DungeonPoint.lua` (`ns.dungeonPoint`, 26.52.74): pointing at a row turns the picture to its floor (`DP.Enter`, `DP.Leave`),
a click keeps it (`DP.Keep`), a mark lights its row (`DP.OnMark`), and `DP.Say` (pure) words it without claiming a spot nobody gives.
`Modules/Nav/DungeonSpots.lua` (`ns.dungeonSpots`, 26.53.47): where bosses stand on the game's pictures. `BossSpotData.lua` (generated by
`tools/flow-boss-spots.ps1`) has them by the picture's folder and creature: floor, x and y as shares of the picture, rough or not.
`DS.Draw(f)` puts the numbered skulls on the floor shown (from `drawPicture` and again from `DB.Draw`, whose order gives the numbers;
`DS.Marks`, `DS.Spread` pure); `DS.For(f, what)` is what `DP.Show` circles with `DS.Circle` (a boss, or the bosses a quest needs) and
`DS.FloorFor` the floor it turns to. Beaten: `DS.BeatenIn`, from `ns.dungeonLeft`'s visits. A picture not in the data draws none.
`D.QuestParts(id)` (Dungeons.lua) is who gives a quest, where each thing it needs is and who takes it, inside or out, read from Questie;
`DQ.PartLines` words it, and `D.DoneIn(id)` is the dungeon it's done in (false: given in one, done outside), used by the
Flow Tracker's dungeon group, the map's next quest and the route's "inside a dungeon" reason.
(0.35.933, phase 1 of the Flow Journey proposal) Each dungeon on the left has its whole count (`DW.WholeCounts`, `DW.LeftLine`:
"2 of 4 quests done" of its quests for you, in your log, to get; kept per `D.gen`, the last one standing until it's counted again); a click
turns the whole window to it (`DW:DungeonOnMap`); the picked one says this trip's run on its own line (`DW.RunText`).
(26.53.220) `DW.CatchUp` is the window's one background job (`DW.PERF`, `P.Spread`): `DW.Tick` starts it once a second when
`DW:Signature` moved or a row is still to count. It reads the picked dungeon's quests in steps (`D:QuestList(key, breathe)`,
`DW.RowsFor(run, wing, breathe)`), asks for a soft `DW:Refresh(true, ready)`, then counts a dungeon at a time and fills only its row. A
soft refresh paints only when `DW.Face`, all the window's words in one text, is different; `DW.Follow` does nothing for the same dungeon
and wing with nothing moved. Something new in the window goes into `DW.Face` too, or it won't show until the next click.
(26.53.7) `DW.Listed` (pure) is what the list shows: `D:Catalog()` through the two filters (`nav.dungeonListMine`,
`nav.dungeonListLevel`, per character; "at your level" is `D:AtLevel`, the Dungeons menu's list) and the search. A row's box, the picked
dungeon's tick (`DW:ToggleRoute`) and the Dungeons menu's boxes are one switch, `D:SetRunMode(run, "with" | "off", more)`; `D.TicksChanged`
redraws the open window. `D.CustomItem(run)` is the one custom route entry (words and tooltip follow Ctrl; Ctrl + add also sets
`nav.dungeonLong`), used by `D.RunItems` and the window's button.
(26.53.10) `D.CutRuns` counts a quest far below you and says how many are (`run.grey`): only what Flow suggests by itself leaves them out
(`D.Fresh`, `D:SeaPicks`). `run.waits` are quests that open after one in your log. `D.Counts` is the dungeon's own quests, as
`DW.WholeCounts`; `before` is the other quests that come first. `nav.dungeonGo` (per character, `D.GoIn`) marks a run with nothing left that
was ticked or set by hand: its entrance is a step and its custom route line stays until you've been. `F.WaitText(run)` says why a custom
route waits (`F.IdleWhy`, `F.DungeonWhy`); `F.NoteDungeons` logs the steps each dungeon line gave, or why none, when that changes.
`DW.Listed` also gives the headings with both filters on; `DW.LevelWords` and `DW.FitLine` are a row's third line.
`Modules/Nav/DungeonNow.lua` (`ns.dungeonNow`, 26.52.73) is the one answer to "which dungeon now", for every dungeon window, button and
key opened without a name (`N.Order`: the one you're in, the first on the route, one with quests left, a finished one last; `N.Key`,
`N.Runs`), and the dungeons to pick from (`N.Groups`: yours, near your level, the rest, names this game says nothing about).
`Modules/Nav/DungeonMap.lua` (`ns.dungeonMap`, Flow Dungeon Map) draws a dungeon from the game's map data, reading only
(`DM.api`: `C_Map.GetMapInfo`, `GetMapArtLayers`, `GetMapArtLayerTextures`, `GetMapGroupMembersInfo`,
`C_EncounterJournal.GetEncountersOnMap`; never the world map's own functions). `DM.Read(map, api)` gathers it, `DM.Grid`,
`DM.Fit`, `DM.TilePlace`, `DM.Spot`, `DM.Note`, `DM.FindByName` are pure; what each dungeon gave is kept in `ns.db.dungeonMaps`.
`Modules/Nav/DungeonBosses.lua` (`ns.dungeonBosses`, 0.35.819) is the list at the window's right: a dungeon's bosses from
`BossLootData.lua` (`DB.InstanceFor`: where you met one of its bosses, Questie's areas, the journal's name), each boss's name
(`DB.NameOf`: what the game showed you, the Dungeon Journal, Questie), the order you beat them (`DB.RunFor`, `DB.Beat`,
`DB.Ordered`: learned from your target dying and the corpses you loot; add-ons get no combat log on Forever) and each drop
read from the game as it runs (`DB.LootRow`, `DB.SortLoot`: `ns.gear:Compare` for the spec marks, `ns.quests:QuestItems()`,
`ns.api.Count`; redrawn on `GET_ITEM_INFO_RECEIVED`). Learned names, orders and drops are the account's
(`ns.db.dungeonBosses`: `names`, `order`, `inst`, `drops`, `loots`); the run you're in is the character's (`ns.db.bossRun`).
(0.35.874) Each boss is a small table: `DB.Lines(built, dungeon, opts)` gives the boss, its note, a header (`cols`) and its
drops (indented by `DB.INDENT`), with columns for the slot (`DB.SlotText`), the drop chance (`DB.DropText`: "-", "2 of 5"
until `DB.DROP_MIN` corpses looted, then a share; only with "Drop chances" on, off by default and not tested) and the
upgrade for the spec picked at the top (`DB.Specs`, `DB.SpecItems`, `DB.GainFor`, `DB.UpText`; "any" = the best of the
class's specs). (0.35.962) The specs are tick boxes: `ns.db.bossView.roles` a set, never empty (`DB.RolesFrom` reads an old
`role`, `DB.Ticked` keeps the last tick, `DB.Toggle`); `DB.ViewRole` gives one role, or the set when several are ticked, and
`DB.GainFor`, `DB.Gains`, `DB.UpText`, `DB.TipLines` and `DB.Build` take either: a drop is an upgrade for any spec ticked, the
column and tooltip name each (`DB.GainWords`, `DB.ShortName`; Flow Boss Drops and the Flow Tracker follow). "Upgrades only" is
the character's too (`upOnly`); both start at `ns:LevelingRole()`. Roll hints and keep reasons still go by `ns:LevelingRole()`.
`Modules/Nav/BossNotes.lua` (`ns.bossNotes`) is the note under each boss: Flow's own words (`bossNote` registrations in
`Modules/Nav/BossNotesData.lua`, by creature number with the name they were written for; `BN.NoteOf` hides one whose name
doesn't match the boss's, and the diagnostics list it as TO FIX), or the player's edit (`ns.db.bossNotes.edits`, shared by
the account: right-click > Edit, `BN.Save`, `BN.Reset`). Copy: `BN.OpenCopy` puts it in a box with the words selected for
Ctrl+C. Party / Raid: `BN.Send` splits it into chat lines (`BN.ChatLines`, 250 letters) and says them through
`BN.SendChat` (Flow's one wrapper of `SendChatMessage`) in `BN.Channel` (raid, party, or nowhere: greyed out alone), only on
a click.

`Modules/Crafting/Recipes.lua` (`ns.recipes`) reads each profession window: your recipes (`ns.db.crafting`, per character;
`R:Known(prof)`) and, from 0.35.924, the **recipe book** (`ns.db.recipeBook[prof][recipe] = { item, reagents, seenAt }`,
shared by the account): every recipe seen whole in any window, the ones you haven't learned and other players' linked
professions too. `R.OpenIsMine` / `R.Judge` say whose the window is (the game's linked / guild / NPC calls first; without
them, a profession you don't have, or a skill not yours): only your own is saved as your recipes, and only it feeds the
materials kept for you (`Modules/Items/Reagents.lua`). A recipe of yours without all its materials (`partial`, and an
empty list always is: `R.Settle`) takes them from the book (`R.FillFromBook`, marked `fromBook`). Diagnostics: "recipes read".
From 0.35.926 the book Flow comes with (`sharedRecipes`, `Learned/Recipes.lua`, written by `tools/share-recipes.ps1` from
the books players shared) fills what yours lacks (`R.Shared`, marked `fromShared`); `R.Materials(prof, name)` gives a
recipe's materials from your recipes, your book, then the shared one.

`Modules/Crafting/CraftPlan.lua` (`ns.craftPlan`, Flow Crafting Plan) sets your stock against the skill
plan's steps (`SP._simulate`) in order: `CP.Stages`, `CP.Status`, `CP.Order`, `CP.Lines` are pure.

`Modules/Quests/QuestBuy.lua` (`ns.questBuy`, navGoal `questbuy`): an optional "buy" step at an
auctioneer for each item objective in your log that Flow has an auction price for (`qbuy:<quest>:<objective>`,
with `cost`); the price is the test that the item can be bought. Setting `ns.db.nav.questBuy`.

(`{ order, label, available, get, allIds, doable }`).

- **native** (always): the game API, for completed quests and your quest log.
- **questie** (optional): reads Questie + QuestieDB at runtime if you have them installed.
  They support Forever's classic content. **Never copy their data into this repo:** they have
  no clean licence (treat as all rights reserved). Reading them at runtime as an optional
  dependency is fine, and other guide addons such as Guidelime do the same.
  Flow also changes a few of Questie's own settings, always the switch Questie's menu flips and
  always reversibly: its tracker (`RT.SetQuestieTracker`), its "!" for drops (Setup), and its
  townsfolk icons (`Modules/Nav/CleanMap.lua`: "Clean map" keeps a copy of your choices, by Questie
  profile name and account-wide since Questie's profile is shared, then turns them off and redraws
  through `QuestieMenu:OnLogin(true)`; off puts the copy back).
- **LibQuestDB-1.0** (MIT, covers some Forever-only quests): placeholder until its API is
  confirmed in game.
- Route files from RestedXP (CC BY-NC-SA), Guidelime (all rights reserved) and similar guides
  can't be bundled either. They're for reference only, or for reading at runtime if you have
  that addon installed.
- Flow is licensed under the GPLv3 (`LICENSE`). That holds only while the repo contains no
  third-party data or route text.

Missed quests today: doable quests in zones you've already completed quests in, that you
haven't done and aren't on. **Next step:** route steps (quest ID, NPC, coordinates) so it can
say "you passed this step without picking up X". Also a "learn" mode that records quest
givers from `QUEST_ACCEPTED`, for Forever-only quests that no database covers yet.

## Developer mode (0.35.1008)

`ns.Dev()` (Core.lua) says whether developer mode is on: the player's choice (`ns.db.dev.on`, set by five taps on the button at the bottom of
Flow Settings (`S.PageEnd`), or `/flow dev on|off|auto`, Modules/DevMode.lua), else on only on a developer install
(`## X-Flow-Dev: 1` in Flow.toc; `ns.DevInstall()`). A chat line only for people building Flow (progress, things
learned, errors the problems list keeps anyway) goes through `ns:Debug(msg)`, which says nothing on a release; an
event handler's error goes to `ns.HandlerError` (chat in developer mode only) and always to the problems list.
Answers to a command the player typed, and things the player must act on, stay `ns:Print`. A view or check meant
only for developers reads `ns.Dev()`. (Taint logging and the self-tests at a reload still go by the install,
`D:IsDev()` in Diag.lua.)
In developer mode the Flow menu has a Dev section (`ns.menu.DevItems`): each developer-only view or switch is one
registration, `ns:Register("devItem", key, { label, tip, order, get/set or open })` (a tick or an opener). A new
developer-only view (Flow Price Experiments has one) registers one there.
A line said while a typed `/flow` command runs (`ns.inCommand`, Core.lua) is an answer: `ns:Debug` says it too. Lines said in the
first minute after login that nobody typed for are counted (`DM.Saw`, from CopyBox.lua's `ns:Print`): the diagnostics'
"developer mode" section names them, and on a release each is a problem record of kind `chatter` (0.35.1044).

### Running the self-tests (26.52.47, 26.52.104)

`Modules/Tests.lua` has the harness (`T`, `ns.tests.RunOne`, `ns.tests.With`), `Modules/TestRun.lua` (`ns.testRun`) runs them,
`Modules/TestAside.lua` keeps your route out of them.
A test that opens Flow Quest Log is registered through `ns.tests.QuestLogAside(fn)` (26.52.48): Flow Quest Text closed at the start,
both windows as the player left them after.

- **Kept as it goes:** `ns.db.tests.run` is the run in hand (`R.New`): which tests are done (`done`, by their place in the list; `sign`, `R.Sign`,
  says it's the same list), the tally, the failures, the slow tests' times, and `now`, the test it's in. `R.Count` writes one test's result.
  `ns.db.tests.last` is only ever a whole run. Results are never carried to another version: which code a test goes through isn't known.
- **In what order** (`R.Queue`): one the game stopped, those that failed when they last ran, the quick ones as listed, then the slow ones
  (`R.SLOW` ms or more), the longest since run first. What's known of each is kept over versions (`R.Known`): `ns.db.tests.slow`
  (`{ ms, turn }`) and `.failing`, so slow tests take turns even when no version stays long enough to be tested whole. A slow one that no
  longer fits in the time left waits for one that does. The game can't read which files changed: `/flow test <words>` runs an area at once.
- **What failed** is tried again alone at the next reload (`R.Again`), in a whole run's result too; one that passes then is counted as
  passed and named ("1 of them only when tried again: ...").
- **At a reload or logout** (`R.AtLogout`, the last check of `D:Snapshot`): at most `R.MOST` ms (1.5 s, 26.52.104; it was 8) of tests with what goes round them, and none
  started later than `R.UNTIL` ms after the diagnostics began. More at the next one: `ns.tests.Due` is true while a run isn't whole. A kept run is only
  carried on by the same version with the same tests (`R.Fits`); `/flow test reload` starts a new one.
- **Not once the game has let go of the character** (26.52.62, `R.Gone`): at a logout, unlike a `/reload`, it can answer money, XP, bags and quests
  with nothing. The tests wait for the next reload, and the diagnostics' second line and `tools/route-check.ps1` say so.
- **Stopped by the game** ("script ran too long", or a failure later than `R.DOUBT` ms, since a test sees a stopped click as a click that didn't
  work): the test isn't counted and goes first next time; stopped `R.CUTS` times, it has failed. `R.Settle` does it, called again by Diag.lua
  in case the game stopped the runner itself, and at the next login `R.LeftOver` finds a run nothing after survived.
- **What a stopped or erroring test had changed is put back** (`R.Keeper`, made at the start of a run at logout): the saved data from a copy
  that remembers which table each was, Flow's own functions, everything stood in with `ns.tests.With` (`ns.tests.Unwind`), the verdicts.
- **What you're in the middle of is put aside for each test** (26.53.12, `Modules/TestAside.lua`): `ns.tests.RunOne` calls `A.Take` before a test and `A.Back` after it, `R.MendLight` calls `A.BackAll` for one that was stopped.
  The trip there and back, picks, custom route, hidden steps, a crossing or flight set off with, and the crossings on the route are gone during a test, so a made-up step is picked as itself whichever continent you're on; the route's steps and plan
  stay and are put back. (26.53.49) The Flow Router is open and unfolded in a test too (`mapListCollapsed`, `wayFolded`, `profPinned`): folded by the player it has no tabs to point at. (26.53.77) No dungeon run is ticked (`dungeonRun`, `dungeonOnly`, `dungeonGo`). It matters most at a reload: the tests run before the step you were on and your picks are saved (the order in `Flow.toc`). Where you stand isn't stood in for: a test that needs a place stands in `N.PlayerPos`. (26.53.162) No bar hangs under the Flow Tracker (`RouteTracker.lua`, "bars under the Flow Tracker"): what one test left up pushed the next one's bars down. Yours are back after it.
- **Where a typed run is** (26.53.51, `Modules/TestWindow.lua`, `ns.testWindow`): Flow Self-Tests. `R.Typed` calls `TW.Begin`, `TW.Tick` between two lots of tests (written every `TW.EVERY` s at most, not at all when hidden) and `TW.End`,
  through a guard that logs what goes wrong there and goes on; `R.Stop` ends a run and keeps it to carry on. `R.AtLogout` never opens it. A `testAside` takes it out of `ns.windows`' list for each test; its own tests make another one (`TW.unnamed`).
  (26.53.120) `R.ended` is the last typed run that came to its end; `R.Text` puts which run it was above the results its button View to Copy opens in Flow Copy (26.53.143: one button, it was Copy and View).
- **What a test sets off isn't your problem** (26.53.49, `Modules/Problems.lua`): while one runs, `ns.problems.Note` keeps what it's given in a list of the tests' own; a Lua error and a blocked action are real and go to yours. A test that
  looks at what's noted puts its own list in `ns.db.diag.problems`.
- **A test that goes by your level stands in for it** (26.53.309): dropping quests for now asks only `FN.Level` (`Modules/Quests/ForNow.lua`). A `testAside` empties saved choices, not a frame made with them: `ns.tests.CastPlay` lays both cast bars
  out again before its test. Another puts an open Flow Drop for Now back with your list (`Modules/Quests/ForNowWindow.lua`).
- **A test of something drawn in whole pixels says how many pixels a unit is** (26.53.311): it stands in for `ns.barParts.PixelsOf` with a few sizes of screen, and asks for whole pixels within half a one of what's meant, never for the units themselves (`Modules/Tests/ThreatBar.lua`).
- **A test starts standing still, however you are** (26.53.43, `Modules/Rotation/BuffCycle.lua`): `BC.State`, what the buffs' rule `BC.Held` goes by (form, moving, riding, hidden, eating, on a flight), gives `BC.stand` when it's set,
  and a `testAside` sets it to `BC.STILL`. A test of another state puts its own there; one that wants the game asked sets it to nil.
- **A test goes by the usual choices for the professions, never the player's** (26.53.115, `Modules/Crafting/ProfChoice.lua`): the aims, the buying and keeping ticks, the plan
  and professions mode (`PC.SAVED`, `ns.db.crafting.aim`, `.active`) are empty in a test, and back after it. What a test gathers from them doesn't stay: the skill plan's last steps
  and what it buys are put back too, and `D.TestBack` drops a verdict the test decided (`D.decided`). A test about a choice makes its own.
- **A test starts with nobody typing, and Flow Key Bindings closed** (26.53.114): `ns.ui.Typing()` gives `ns.ui.typing` when it's set (`false`: nobody), put there by a
  `testAside`. Another (`Modules/BindMode.lua`) puts an open Flow Key Bindings aside with its unsaved changes, and closes one a test left open.
- **A test never sees or changes your setting for nameplates that keep apart** (26.53.238, `Modules/PlateApart.lua`): a `testAside` sets `AP.stand` to `{}`, a game that has no such setting; a test puts in what the game has (`{ on = false, default = false }`).
- **A key is put into words in one place** (26.53.246, `Modules/KeyNames.lua`, `ns.keyNames`): `K.Short(key)` ("S-MB5") on a button, a bar and in a line of text, `K.Words(key)` ("Shift + mouse button 5") within a sentence, `K.Full(key)` ("Mouse button 5 (MB5)") once in a tooltip; `K.ShortOf(keys)`, `K.FullOf(keys)` for several. They take the key as it's bound (`"SHIFT-BUTTON5"`); none gives "". A Flow button's tooltip gets `key` (short) and `keyFull`. Lint refuses `GetBindingText` elsewhere.
- **Whether somebody has mana is asked in one place** (26.53.287, `UF.HasMana(unit)` in `Modules/UnitFrames.lua`): true, false, or nil when the game doesn't say. It goes by the kind of power: the most a creature can have is hidden, so lint refuses `UnitPowerMax` about anybody but "player" elsewhere. The druid's roots go by it. Mana doesn't mean it stands off: of 183 kinds of mana mobs in December's combat logs 116 hit more than they cast, and the live combat log, which would tell, is closed to add-ons.
- **How near somebody is, is asked in one place** (26.53.281, `Modules/HowNear.lua`, `ns.howNear`): `N.Within(unit, N.TEN)` or `N.TWENTY_EIGHT` (yards) gives true, false or nil (it may not be asked now, or the game hides it). In a fight the game
  forbids the question about anybody but an enemy you can attack, and whoever asks is "blocked from an action"; `N.May` is that rule. A self-test stands in for `N.Fight`, `N.There`, `N.Enemy`, `N.Dead` and `N.Game`. Lint refuses `CheckInteractDistance` elsewhere.
- **A test starts with nothing held down, whatever you hold** (26.53.80, `Modules/Hands.lua`, `ns.hands`): the one place that asks the game for Ctrl, Shift, Alt (`H.Ctrl`, `H.Shift`, `H.Alt`; `H.Command` is Ctrl or a Mac's Cmd), a mouse button (`H.Mouse("LeftButton")`) and its own
  "is this click a ..." (`H.Modified("CHATLINK")`). A `testAside` sets `H.stand` to `H.NOTHING`; a test that wants something held puts it there (`{ ctrl = true, LeftButton = true, CHATLINK = true }`). `tools/lint.ps1` refuses the game's own calls
  elsewhere, except for now in `Modules/Rotation/` and `Modules/Nav/DungeonTracker.lua`, not moved over yet.
- **A test starts standing still on the ground, whatever carries you** (26.53.149, `Modules/Going.lua`, `ns.going`): the one place that asks the game for a flight path (`G.Flight`), your own wings (`G.Flying`; `G.Air` is either), a mount, a swim
  and your speed (`G.Speed`). Each says true, false or, when the game won't say, nil. A `testAside` sets `G.stand` to `G.STILL`; a test that wants one puts it there (`{ flight, flying, mounted, swimming, speed }`). The flight or ship you're on, the plan for
  its landing and your last speed are put aside with it (`Modules/TestAside.lua`), or a test's plan would be taken for your landing. `tools/lint.ps1` refuses the game's own calls elsewhere.
- **A test starts in a frame with room** (26.53.262, `Modules/Turns.lua`): a `testAside` sets `TU.room`, so `ns.turns.Full` says no and what a test drives by hand (`P.SetOnUpdate` with a time) runs when it's due, not up to three frames later because the run has filled the frame. A test about a full frame stands in for `ns.turns.Full`.
- **A test starts with your buttons not up** (26.53.193, `Modules/Rotation/ButtonPreview.lua`): `PV.active` is false (true in Flow Edit Mode) and `PV.upFor`, the seconds since you let go of a modifier, nil; both are yours again after it, so the buttons fade on from there.
- **A test has no choices of yours for the buttons** (26.53.218, `Modules/Rotation/Situations.lua`): `ns.db.buttonPins` and `ns.db.buttonSit` (with its `off`, the situations you set to "Use Flow's choices") are
  empty tables in a test (`testAside`), and the plan is made again on either side (`BP.Invalidate`).
- **A test that runs another (`ns.tests.RunOne`) is still a test after it** (26.53.215): `ns.tests.running` goes back to what it was, or the rest of it ran with the player's own Auto leading. `ns.db.focusMode` is an empty table in a test (`testAside`).
- **A test sees none of your settings for friends' nameplates** (26.53.192, `Modules/FriendPlates.lua`): a `testAside` sets `F.stand` to `{}`, a game that says nothing; a test puts in what the game has (`{ nameplateShowFriendlyNpcs = "0", ... }`).
- **A test starts outside, wherever you are** (26.53.27, `Modules/Inside.lua`, `ns.inside`): the one place that asks the game whether you're in a dungeon. `I.Where()` gives inside or not and the kind (`party`, `raid`, `pvp`, ..., `none`),
  `I.Info()` its name, difficulty and number. Each caller keeps its own meaning (a dungeon only, a raid too, anything inside). `I.stand` is a test's own place (`{ kind, name, difficulty, id, map }`), put aside by a `testAside`; light mode's one-second
  answer isn't carried between the two. `tools/lint.ps1` refuses `IsInInstance` and `GetInstanceInfo` in any other file.
- **What waits inside a dungeon or a raid** (26.53.32, `Modules/InsidePause.lua`, `ns.insidePause`): `ns.Paused()`, asked of the game once a second; not a battleground, not a raid group outdoors (they keep `ns.Lite()`: there's a position there),
  not with the tick "Ease off in raids, dungeons and battlegrounds" off. `N:Collect` and `N.GatherNow` gather nothing and leave `N.litePending`; coming out asks for one spread gathering, and until it's in (`N.Awaits`, 10 s at most) no new route is planned
  from the old steps. `LP.CameOut` moves the holds and promises on by the time inside. Bags: `D.Changed` forgets only the verdicts of items whose slots changed, `D.Whole` all of them before a sale and on the way out; `D.WarmHolds` waits out fights.
  (26.53.81) Two looks through the quest data wait too: what there is to pick up (`Q:Missed`) and people by name (`Q:NPCsByName`, unless a window asked).
  Timing: a row that must wait is `IP.Row`'s or a job's with `outside`; `IP.Lines` (`/flow perf`, "--- perf") compares the rows with those on the way in, self-tests apart (`st.test`), and names a waiting row that ran. The last four stays: `ns.db.perf.stays`.
  (26.53.85) Each stay's cost in fights and out of them apart (`cost.fight`, `cost.calm`; Perf.lua keeps `st.fms`, `st.fkb` and `P.FightSecs`), and a section of its own, "--- inside", that a reload cut short keeps (`D.QUICK`).
- **By hand** (`R.Typed`): the rest of the kept run (`/flow test all`: every one again) at `R.FRAME` ms a frame, no copy (you're playing
  meanwhile), waiting in a fight; it says first how long it takes (`R.LeftMs`). This is how a version is tested whole before a release.
- **Said:** `R.TopLine` is the diagnostics' third line on a developer install; a stopped run is a
  problem of kind "self-tests" (a version left before it was tested whole no longer: the line names the last one that was). The run's lines have the slowest tests, the time by area, what the tests set off by the rows of
  `/flow perf` (`R.RowsText`), and the game's pace (`R.Pace`: a fixed bit of work beside the best time seen), which tells a slow moment from slow tests.

## Falling back to the game (26.53.171)

An error of Flow's never leaves the player without what the game itself would have given them. For a feature that hides, moves, switches off
or replaces something of the game's, or takes a key (`Modules/FallBack.lua`, `ns.fallBack`):

1. **Register the way back** beside the feature: `ns:Register("fallBack", key, { name = "Flow's X", back = { { "the game's X", fn, fight = true }, ... } })`.
   `back` is the game's part, the most needed first. Each step runs by itself, so one that errors keeps none from being done. `fight = true`
   only for what the game allows in a fight (an alpha, a setting that isn't protected): the others wait for its end (`ns.AfterCombat`).
   `name` makes the usual sentence in chat, `words` is one of your own. `stands()`: false while it isn't in the game's place; an error is then only noted.
2. **Run the work through it**, never in a bare `pcall`. `Run(key, fn, ...)`: a slip is noted and it goes on; `many` within `soon` seconds (3 in 60;
   `FB.LONG` for what's looked at many times a second) and it falls back. `Must`: one error is enough, for what has no second try (the pull,
   a login, looting). `Try`: a part it can do without. An error you caught yourself: `Slip` or `Fail`.
3. **Ask `IsDown(key)` wherever the feature would hide or take the game's part again.** It's down until a `/reload`; `Run` and `Must` don't run it any more (`goesOn`: they do).
4. **Test it broken**: in `FB.OnPurpose(fn)`, with an error that names no file (`error("...", 0)`; 26.53.221: one that names a file stays off the player's list of problems too), and look whether the game's part is there. Outside `OnPurpose` an
   error in what runs through here fails the test, as it should. Stand in for Flow's own functions, never the game's.

Ready to use: **keys** (`feature = key` on the `ns.binds.Owner`, and `ns.binds.LetGo(key)` as the step: they're the player's again, and nothing binds them),
**frames out of sight** (`ns.fade.Give(key)`, or `Give(key, { names })` for some of them, with `fight = true`: in sight at once, their mouse after the fight), **the keyboard** (`ns.ui.CatchKeys` does it by itself; `letGo` closes your window).
The chat says it once, `ns.problems` has the error with file and line, and "--- fallen back" in the diagnostics what was given back. While nothing is wrong it costs one protected call.
Nameplates have their own (`O.Slip`, by the plate), for the name and the health only. **Everything else on them is an extra** (26.53.249, `O.EXTRAS`): `room`, `click`, `front`, `line`, `picture`, `signs`, `cast`, `heals`, `names`, `record`, `buffs`, `questie`, each a `fallBack` of its own (`"nameplates, room"`), run through `O.Extra(what, fn, ...)`, or `f.extra` from `PlateSlim.lua`. One error and that one is off until a `/reload`; `off` takes away what there is of it, `parts` are the game's that show again. A new one on a nameplate goes there too, with its break in `BREAKS` (`Modules/Tests/PlateApart.lua`), whose made-up nameplates refuse to be measured, as the game's do. What was looked at, and what was left as it is: [proposals/FALL-BACK.md](proposals/FALL-BACK.md).

## What starts when: a login, a reload, a reload in a fight (26.53.54)

Three questions for anything new that starts by itself:

1. **Must it work in the first frame, in a fight too?** A button, a key, a macro, the spells that feed them: a `firstUp` registration beside its code (`Modules/FirstUp.lua`, `ns.firstUp`). `keep` gives plain values (saved per character in
   `ns.db.firstUp`, read at each pull and when you leave), `run(kept)` puts them back and needs nothing that comes later: no spellbook, bags, route or icon. All run in one frame at ADDON_LOADED (`FU.Listen`, called by `LoadEnd.lua` so it comes after
   every other handler), each on its own: one that fails or returns false is tried again at PLAYER_LOGIN, at PLAYER_ENTERING_WORLD, a second later and as the fight ends. Under the game's lockdown only the `free` ones run and one line says what waits.
   While `FU.Holds()` (you left in a fight, or are in one) the live code leaves the buttons as they were put back: a driver that writes a button asks it first. "--- first up" has what the game allowed at each event: **when its lockdown begins after
   a reload in a fight isn't known until a save shows it.**
2. **Does it do real work, or need something that arrives late?** `ns.startUp.Queue(name, rank, fn, wait, { after, calm, windows })` (`Modules/StartUp.lua`): ranks `see`, `route`, `advice`, `rest`. One begins at a time, by rank, after five frames
   under 50 ms with no fight; in a fight one every 5 s, with frames never smooth one a second, the cheapest first by what they took last time (`ns.db.startUp`; under 5 ms counts as equal). `ns.perf.After(secs, fn, rank)` of two seconds or more joins by
   itself until the first frame. `ns.startUp.Need(name)` runs one now, as opening one of its `windows` does; `Waits(name)` says it hasn't begun: code that would work on its result asks that (`N.GatherNow`). A long job still goes through `ns.perf.Spread`:
   the line decides when it begins, not how it runs. "--- start up" has each with its time.
3. **Neither?** A plain timer, for what only waits for the game and takes under 2 ms.

**Leaving** in a fight, or in a group inside a dungeon, is quick (`RT.Short`): no self-tests, of the diagnostics only `D.QUICK`, and their second line says CUT SHORT.

**The snapshot after a login** is read a piece a frame, outside fights: a section's long loop calls `ns.diag.Rest()` between two things (never inside a `pcall`). One whose longest piece was over `D.PIECE` (8) ms last time isn't read while you play, only as you leave and by `/flow dump` (`ns.db.diag.took`, 26.53.66). What a section takes as you leave, with its answers kept, can be far less than after a login: a dear one is forgotten slowly (`D.TookNow`, 26.53.68).

**Pauses** (`Modules/Pauses.lua`, `ns.pauses`): the whole session is watched. A frame over 100 ms, and twice what frames have been taking, is kept with Flow's timed work in it (`ns.perf.Tick`), the game's add-on profiler where it's on, and what was going
on; loading screens and typed self-test runs are left out. "--- pauses": how many an hour, how many Flow's (half of it or more), the job behind most, the last 20, the six sessions before. More than twice as many an hour as in those: the problems list. Only
work under a name of its own is told (`ns.perf.Wrap`); the first 40 seconds' go to `ns.loginFrames` too, for "--- reload".

## Where a setting lives (0.35.1019)

**On the thing itself; the page is for globals** (26.53.210: "almost all of our options are on the elements where they impact the
thing. The only ones that should show up in the main options are the globals"). Where each went: `docs/proposals/SETTINGS-MAP.md`.

A tick added with `ns.settings:AddCheck{...}` has a **home**, what it's about (`S.Home(def)`: `window = "..."` on the tick, else
`S.HOME_OF` by the start of its words, Modules/SettingsHomes.lua), or a reason to stay on the page (`general = "why"`, else
`S.GENERAL_OF`): it touches many things, or nothing you could click. Self-test "settings: every setting has a window or a reason to be
general" fails on a tick with neither, and "settings: every row on Flow's page says why it's global" on a row of the page's own
(`addRow(group, topic, why, draw)` in `build()`) with no reason.

- **The homes**: `S.HOMES[key] = { title, order, where, rows, bar, whole, sections, hud, open, parts }`. `where` is how you get there in words
  ("right-click its title"); `rows` its menu's own rows; the other fields are told above `S.Under` in Settings.lua. `route` is the one that
  isn't a thing on the screen: how the route is planned, in the Flow menu (`Menu.PlanItems`, "Planner").
- **Its menu**: the home's `rows`, then its ticks, each in the section `under` names (`S.UNDER_OF`; none: the first). `S:WindowItems(key)`
  gives the ticks for a menu built elsewhere, `S.HomeSection(key, title)` one section. A row that stands for a tick in shorter words has
  `same = "<label>"`, so it isn't listed twice. The cog and a right-click on a title bar (`ns.theme:TitleBar`, `S.HomeOfTitle`), and
  `S:OpenFor(key)`, open it (`S.OpenMenu(home, section, text)`).
- **The search** on the page looks through the homes too (`S.Elsewhere`, `S.ElsewhereFind`) and lists at its foot what it finds there, with where
  it is ("Flow Tracker: right-click its title"); a click opens that menu. No list of its own: a tick or a row is found by being there (`find` adds words).
- **The Flow menu's Show** (26.53.297, `Modules/ShowMenu.lua`, `ns.showMenu`): every tick for what's on your screen, once: the bars (`menuWindow`, `kind = "bar"`) and what
  Flow Edit Mode can show (`E.Build`). `SM.ROWS` gives each its part, order and short name, by the start of its label; one without a line there stands behind More and a
  self-test names it. A row says just the thing, without "Flow"; `SM.PART_MAX` rows a part at most, the seldom used in `SM.MORE_PARTS`. Nothing is saved there.
- **Short names in menus** (26.53.297): `short{ "how the label starts", "its words in a menu", ... }` in SettingsHomes.lua (`S.SHORT_OF`, `S.Shorten`). The page and the search
  keep the long label. A tip is its first words, the rest with Ctrl (`Menu.ShortTip`). The names of pop-outs other files mention are `ns.menu.PLANNER`, `.SHOW` and `.MAP`.
- **Show**, the page's second group: is it on the screen at all? Those ticks are in their thing's menu too (`shows = true`, or
  `S.SHOWS`), since what's off can't be right-clicked.
- **Flow HUD's tabs** (26.53.226, `hud = "<the tab's key>"`): the buttons, cooldowns, buffs, cast bar, unit frames and nameplates. Their choices are drawn by the tab
  (`editPane`), and a cog, their menu and the search open it (`S.OpenHud`; `open(section, text)` goes to one part: the tab Key rules, a job's options).
  `rows` is what the search looks through: the menu's own rows, or the tab's lines as rows (`S.LineRows`). A line that stands for an added tick in
  other words is named in `S.HUD_SAME`; self-test "settings: a tab's line and the tick it stands for are one setting".
- **What your keys cast** is on Flow HUD, Buttons, Key rules (`Modules/Rotation/KeyRules.lua`): a tick says `window = "buttons", part = "keys"`; the ones with no tick are `R.OWN`.

**In a fight** (26.52.78) Flow Settings opens in a window of Flow's own (`S.OpenOwn`, Modules/SettingsWindow.lua): the game's Options
can't be opened by an add-on then (`Settings.OpenToCategory` runs the protected `OpenSettingsPanel`; blocked 27 Dec). `S:Open`
chooses by the fight, and `S.GameOpen`, the only caller of `OpenToCategory`, refuses in one. The window has pages of its own
(`S.UseBody`, `S.StandInOwn`), built by the same `build()`: the page on the game's canvas is never moved.

## Updated while the game loads it (26.53.233)

The game reads `Flow.toc` and then its files one by one; git writes what changed one by one too, by name, capitals first. A `/reload`
in the middle of an update gets some files of each version. `Version.lua` (read first, written last) and `AtEnd.lua` (read last,
written first) say nothing but their version, and `Modules/HalfLoad.lua` (`ns.halfLoad`) compares them with the one the game read in
`Flow.toc`: with the three alike, no file is of another version. What it can't see is at the top of that file.

- `H.On()`: half loaded. `H.Line()`: in words, with the versions. Ask it before you keep anything that says "this version is broken": a
  test's result (`R.AtLogout`, `R.Typed`), a problem (`P.Note` puts it in `P.half`, this session's only).
- **Nobody writes the two by hand.** `tools\lint.ps1` does when they differ from `Flow.toc`, and fails that once so they're committed with it. It
  also refuses a file in `Flow.toc` whose name would sort before `AtEnd.lua` or after `Version.lua`, and any other first or last place.
- The same mix at two loads in a row isn't an update under way but wrong files: nothing is held back, and the diagnostics' third line says so.

## Versions, problem reports and releases (26.51.1, 26.51.4)

- **Versions** are YY.WW.patch from 26.51.1 (it followed 0.35.1053): the year, the ISO week, and a count of changes
  within the week, loosely (CLAUDE.md, "Every change"). Nothing compares them as text: `ns.VersionParts(v)` splits one
  into numbers and `ns.VersionAfter(a, b)` compares number by number (Modules/Help.lua); the once-a-version checks
  (the self-tests at a reload, the dungeon pictures) only ask whether it changed. The release scripts use
  PowerShell's `[version]`, which orders the same way. Old `0.35.x` numbers in comments and the changelog stay.
- **Where a problem goes**: GitHub's issue forms, `.github/ISSUE_TEMPLATE/` (`bug_report.yml`, `feature_request.yml`,
  `config.yml`). In the game, `ns.report.ISSUES` is the link (`/issues/new/choose`) and `ns.report.PLACE` the same place
  said shortly; `R.WhereLine(what)` is the one sentence that says where to paste. `/flow report` (`R.Lines`),
  Flow Feedback (`FB.Build`, the `where` line under its box), `/flow help` (the "more" and "report" topics) and the
  end of Flow Settings' main page (`S.IssuesText`, `f.issuesLine`) all take it from there; self-test "report: every
  in-game pointer names GitHub's issue forms" checks them.
- **A release**: [PUBLISHING.md](PUBLISHING.md), "Cutting a release". [RELEASE-CHECK.md](RELEASE-CHECK.md) is walked
  in game first; [RELEASE-NOTES.md](RELEASE-NOTES.md) gets a `## Since <last release>` summary for players, which is
  the GitHub release's description and, through `tools\curseforge-upload.ps1`, the top of the CurseForge changelog.

## Placeholders to grow into

- `gearAnalyzer`s: sockets, set bonuses, equip effects, enchants, armor type, resistances,
  unique, combos, and valuing weapon speed (see `docs/GEAR_PLAN.md`).
- Per-fight-type rotation lists for boss/elite once there's data showing they should differ.

## From pull requests 62 to 77 (0.35.965 to 0.35.981)
**Where a profession's things are bought** (26.53.198, `Modules/Nav/BuyWhere.lua`, `ns.buyWhere`): at the end of `N:Collect`, when the route's steps are settled, `WH.Apply` takes the steps with `goal.buys.profs` and what waits for them (`WH.Taken`), follows the last plan without them
(`WH.Route`, landings counted) and asks `SA.Place` where it passes one of every auction house of your side (`WH.Houses`, both continents) or the step's vendors. The step's copy has that one place, its zone in the words and `whereWords`; passing none it goes to `N.blockedGoals`
(`waitsPlace`), with what needs it. Left alone: nothing else to do (`WH.Busy`), your pick, on your way to it. `beside(g)`: a profession with its own pointer waits until the route is there. Diagnostics: "where the route buys" under "--- buy steps".

- **One gossip decision**: `VT.Decide` (`Modules/Items/VendorTalk.lua`) is the only `GOSSIP_SHOW` picker:
  the shop line, then the only line (`ns.oneChoice`, `OC.Kind` from `VT.IsOther`, `OC.Risky` refuses
  words such as unlearn or bind), one modifier check, one guard against picking twice (`VT.TooSoon`).
- **Flow Dungeon Quests' visit lines** come from `Modules/Nav/DungeonVisit.lua` (`V.For(name)`, `V.KillLine`,
  `V.LastLine`, `V.TimeText`), the same record as the chat line on entering. Five clocks still say what
  "a run" is, with different gaps: `nav.dungeonIn` (Dungeons.lua, 10 min), `dungeonVisits` (15 min),
  `meterRuns` (MeterRuns.lua, 30 min, the best defined: instance and difficulty) and `bossRun`
  (DungeonBosses.lua, 3 h), and `dungeonLeft.visits` (below: one wing of one copy, told by the copy's number in a
  creature's GUID, else 30 min). They should become one, that last one's way.
- **What a dungeon still has of yours** (26.52.120) is `Modules/Nav/DungeonLeft.lua` (`ns.dungeonLeft`): `DL.Log(name, log)` reads your quest
  log for the wing you're in (`DL.Adjust`, with `D.NeedsOf` for what each quest needs and where: each open objective gets `pick`, `where`,
  `elsewhere`; a quest whose things lie in your bank or mail is finished: `QuestHeld.lua`), and the Flow Tracker's group, Flow Dungeon Map's next quest, the message on
  leaving and the reminder all go by it. `DL.Moment(why)` is the one way the reminder comes up: a new moment is a line in `DL.MOMENTS`
  and a call; the window (`DungeonNotice.lua`) only draws what the visit says (`v.open`, `DL.Refresh`). Where things lie is `DungeonPickups.lua`: learned
  (`ns.db.facts.pickups`, shared as `I|quest|objective|area|boss|object`) and two hints of a guide's, said to be that until learned.
- **When a dungeon is worked out** (26.53.81, `Modules/Nav/DungeonMoments.lua`, `ns.dungeonMoments`): the player's rule is "maybe after each boss fight; we don't want to constantly recalculate". One list of moments: you came in (or reloaded), another wing, a boss
  beaten, a line of a quest here finished or a quest taken or given in, you left; and at most three more looks while names of drops are missing. `MO.Tell(why, secs)` puts one in; what comes together is one working out, about a second later, two after a fight.
  `MO.Facts(name)` is what was worked out (your log read for the wing, what's left, the boss list, what's beaten), once a moment, kept until the next; nil before the first and never worked out in a fight. The quest log's events only set a mark: out of a
  fight `MO.Compare` reads the lines of your quests in here (`ns.quests.Objectives`), writes a number that went up into the facts and calls the `count`s. Something new that speaks of the dungeon registers a `dungeonMoment`; don't give it an event of its
  own. A self-test has nothing kept (`MO.live`: each question is worked out on the spot) unless it plays its own dungeon in `MO.Own(fn)` with `MO.Heard`.
- **The arrow's size, and where its lines go** (26.53.86). One number, `N.ARROW_SIZE` (`Nav.lua`); the arrow is drawn for a frame of 56 and `N.ScaleArrow(a, k)` is the only way to scale one, so rings, beam, icons and the profession arrows follow.
  `N.ArrowGaps(style)` is the room to the nearest line above and below, from how far each style reaches as it turns (`N.ARROW_REACH`). `Modules/Nav/ArrowFit.lua` has the sum: `N.ArrowFit` (pure) says where each part ends and whether it's over the
  game's red text, from `ns.infoBar.Ends()` and `ns.errorBand.Starts()` (only read). It has 2.4 units to spare on the player's screen: a taller line or a bigger arrow goes past, and "--- screen" in the diagnostics says so. `nav.pointSize` is the size a saved
  place is for: change the size and `N.KeepPlace` has to know the one before it (`N.ARROW_WAS`).
- **The arrow inside a dungeon** (26.53.33) is `Modules/Nav/InsideView.lua` (`ns.insideView`), a frame of its own hung from the arrow's place (title "Flow Arrow"). `IV.Text(IV.Facts(name, f))` words those facts in at most `IV.LINES` lines, one place each, so the panel keeps
  its size (26.53.81); it works nothing out by itself. "What's next?" (`IV.Ask("panel" | "notice")`) is a job of a piece a frame: a gathering if one is owed (`N.Gatherer`; twice if the crossing step would come out differently,
  `IV.SameCrossings`), `N.NextFrom(spot)`, which is the route's own choice, and `ns.waysOut.Look`. Each piece runs in `N.AsIfAt(spot, fn, ...)`: for that call `N:PlayerPos()` is the dungeon's door (`D:EntranceFor(key, from, wing)`)
  and `ns.inside` says outside; both are put back after it, an error too. Use that, never a stand-in of your own.
  The ways are `Modules/Nav/WaysOut.lua` (`ns.waysOut`): each way out is a spot and seconds to it, and `C.OnwardFn` (the crossings' own) times the rest, so there's no second set of travel rules. `WA.Order` sorts and leaves out,
  `WA.Rows` words it; both pure. Where the door isn't known, running out isn't weighed. The setting is `ns.db.nav.insidePanel`.
  (26.53.89) It's `IV.Rest()` high with no answer open (80; there are 86 between Flow Top Bar and the red text): the place is the title bar's words, "What's next?" stands beside the last line. `IV.Place()` says how far it hangs from
  the arrow's edge: up by `IV.Above` (pure: it ends above the red text when the arrow stands above it, never over the bar) and by `IV.Aside` (Flow Look's button). `IV.Moved` takes that off again before it saves the arrow's place.
- **What the key asks of your bags all the time is kept until they move** (26.53.89): `CR.ForKey()` (`Crates.lua`; worked out over frames, never in a fight or a dungeon, the last list standing meanwhile) and `BR.OpensNow()` (`BagRoom.lua`).
- **What a recipe is short of** is `SP.Stock` (bags, bank, bars from ore), also for Flow Batch's "Almost"
  (`Modules/Crafting/Shortfall.lua`, `S.Short`) and the "Used in" tooltip lines (`S.TipLines`, off).
- **At the cap, how to go on** (26.53.196, the same file): `CC.Way(prof)` is the one answer (words, the step, its place, why a click can't go there; nil below the cap
  and after the last rank), used by the box on the profession's window (`CraftHint.lua`, `panel.goBtn`; `CC.Box` for one that gathers) and by "On your way" (`ProfDrawer.lua`: `CC.Ready` adds
  a tab for a capped profession with no `zoneGather`, `PD.Train` the line in any capped one's drawer). `CC.Take` puts the step first through `N.CustomAdd`; `CC.Asked` makes the errands
  offer `train:<prof>` for it whatever the plan, the ticks or professions mode say. Nothing but that click adds it. While self-tests run `CC.Ready` and `PD.Train` are empty unless `CC.testing`.
- **Crafting stops at the training cap** (26.53.185) is `Modules/Crafting/CraftCap.lua` (`ns.craftCap`). `H.Craft(recipe, n, info)` with what the run is for (`{ by, prof, goal, asked }`) starts one (`CC.Begin`);
  `CC.Purpose` says whether it's for skill, `CC.Wanted` how many a quest or another step wants of it, `CC.Act` what happens at the limit (`CC.Limit`: the cap, or the plan's target): stop, ask, go on, only say. The stop is
  `C_TradeSkillUI.StopRecipeRepeat` (in the client, not in Blizzard's documentation), asked once and judged by what follows: `crafting.stop` keeps "works", "no", "blocked" or "error" for this build of the game, and while it can't be counted on
  (`CC.CanStop`) a press makes no more than the points left (`CC.Fit`). A craft the game is told of by anything but Flow's button ends Flow's run (`CC.Started`, from CraftBar.lua's hooks). `CC.Next(prof)` is the next tier in words
  (by `SP.Tier` and `SP.TierGoal`), `CC.SoonWords` the line before you craft. The last ten runs of a character are in `crafting.runs`, in the diagnostics under "skills".
- **Making things in a form** (26.53.90) is `Modules/Crafting/CraftForm.lua` (`ns.craftForm`). `CancelShapeshiftForm()` is protected, so while the mouse is on a covered Make button (`F.Cover(button, job, draw)`) and `F.Plan` says "leave", a secure
  button lies over it: its press casts the form's own spell, which leaves the form, and its release runs the button's own click. If the form is still on at the release nothing is sent; the box says to press again (`F.Said`), since a craft
  needs a click. It's never a child of a panel or anchored to one, and hides as a fight starts. A click that could still be refused asks `F.Stops` first; the Flow key's step is `F.KeyStep`. Which recipes: `F.Refuses`, from what `FormSpells.lua`
  recorded (`FlowDB.facts.forms`); unseen, all but First Aid (the logs have bandages made in three forms, and cooking refused in all of them). Opening crates, eating and using a bandage were never refused in a form, so they aren't covered. A test starts
  in no form; one that wants a form sets `F.stand`. "--- craft in a form" in the diagnostics has each click: how the form went, after how long, how long the button was held, and what the game said.
  `H.NowWords` (`CraftHint.lua`, pure) is the sentence for "Make 4" under "make 7".
- **Aura lists**: `A.Auras(unit, "HELPFUL" | "HARMFUL", into)` in `Modules/Rotation/Compat.lua` (`A.Buffs`, `A.Debuffs`,
  26.52.2), beside `A.Buff`: nil when any name or time is hidden, so a list keeps what it had (Flow Buffs, `B.Latest`).
  Flow Buffs' look is pure: `B.Layout(n, { style, dir, perRow, size, width, from })` gives every cell's place and the
  frame's size; its options are `ns.db.screen.buffStripLook` (shared, as its place is), read through `B.Opt` (a value
  Flow can't use reads as the default) and changed by `B.SetOpt`, from its right-click menu (`B.MenuRows`) or Flow Settings.
  (26.53.247) **The order** is `ns.buffOrder` (`Modules/BuffOrder.lua`, pure): after each fresh read `O.Mark(marks, rows, peaks)` gives a row `len` (how long
  it lasts in full: `row.lasts`, the game's word, else the longest seen), `seq` and `new`, and `O.Sort(rows, way)` orders by one of `O.WAYS`. The first of the
  list stands at the fixed end whichever way the bar grows. A new order is one more row of `O.WAYS` and its word in `O.Sort`.
  **Debuffs not among your buffs** are laid out by `B.DebuffOpts(o, lineW, from)`: after them, or beside them (`o.side`: `B.Side()`), in `B.DebuffSize()` and
  `B.DebuffStyle()`; beside, they aren't counted in `used`. `B.Swing` is the tie's `swing`: Ties.lua asks it once it knows where the strip will stand. BuffsFight
  gets that same layout, so the game's rows stand where Flow's did. `B.Zones` is the room of each in Flow Edit Mode. `B.CARDS` and `B.Dealt` put the menu's rows in the
  cards of the tab; its sample (RowPages.lua) moves once a second, only while it's seen.
  "Collapse always-on buffs" (26.52.107, the option `collapse`, off): a row of `A.Auras` carries `always` only when the game says
  its length and its end are both 0 (`A.AlwaysOn`), never by name; `B.Split` parts those from the rest (a debuff keeps its row) and
  `B.Arrange` places rows, debuffs apart and icons, the icons lowest on the screen whichever way the bar grows. `B.Lines` (under
  "--- aura tooltips") says what the game called always on. The strip's own size never changes with it.
  (26.52.111) Where icons stand in room they don't fill is `across` (`auto` = the side it fills from, `B.AcrossOf`) and `updown`,
  over the one rule `ns.AlignShift(where, free)` (MoveHandle.lua), which Flow Cooldowns' "Line up" uses too (`CD.FirstAt`). The rows
  and `used` are the same for each. `B.Box` is the box over all that shows, laid on `strip.FlowBox` by `B.FitBox`.
  A stone, oil or poison on a weapon is no aura: `B.WeaponRows` (26.52.28, off until ticked) makes rows like a buff's with a
  `slot`, named by `B.EnchantText` from the weapon's tooltip lines, and `ns.auraTip` shows the weapon (`slot` in what `get` gives).
- **A buff's or debuff's tooltip** is `ns.auraTip` (`Modules/AuraTip.lua`, 26.52.18) in every view that draws auras: once
  `T.Attach(frame, get, opts)` (get(frame) -> `{ unit, name, harm, inst, spell, at, view, hint }`), then `T.Changed(frame)`
  each time the view draws the frame. `T.Fill` takes the first way that works: by the aura's instance ID, by its place
  among the unit's auras (looked for as you point), the spell's tooltip, Flow's short one; it is filled again while you
  point. "--- aura tooltips" in the diagnostics (`T.Lines`) says which way and why not a better one. An icon that only
  needs the hover takes `ns.HoverOnly(frame)` (`Core.lua`): clicks go through.
- **Flow Boss Drops** (`Modules/Nav/BossFight.lua`) comes up on `ENCOUNTER_START`, or as you target a boss in a fight (`F.Poll`,
  26.52.28). It reads one boss: `DB.Names(dungeon)` gives names only, `DB.Build(dungeon, role, want)` only the bosses `want`
  says yes to. Flow Dungeon Map's list is `DB.Build` without `want`.
- **Clicks on the game's minimap**: the game pings at any button's release, so nothing is hooked on it. Shift+right-click is a
  clear frame of Flow's own that lies over the map only while Shift is held (`MinimapFrame.lua`, `M.CatchClicks`, 26.52.28).
- **Settings as text** (`Modules/SettingsShare.lua`): an `AddCheck` row may carry a stable `id`; without
  one its label, trailing notes stripped (`SS.Bare`), is the key.
- **Flow Dungeon Map's tabs** on the group finder and the world map are `gameButton`s (`Modules/Nav/GroupFinderTab.lua`).
- **Flow Look** prefers the quest you selected (the game's tracked quest, else Questie's focus:
  `L.SelectedQuest`, the choice pure in `L.SelectedFrom`) over the route's step, any count.
- **The Flow Look window** (`Modules/Nav/LookSetup.lua`, 26.51.11) sets up a real macro ("Flow Look", this
  character's; `L.SetupWant`, under 255 characters) and its key, in two steps (`L.MacroStep`, `L.KeyStep`). The key is pressed, not typed
  (`L.AskKey`, an overlay; `L.MouseKey`, `L.KeyWords`); `L.KeyDo` (pure) says whether `L.PutKey` makes the macro. (26.52.103) The key is **lent**: `L.BindKeys` lays it
  over the game's bindings (an override, out of a fight) only while there's something to look for, so the action bar's own key is back the moment there isn't. Never
  `SetBinding` it: from 26.51.11 to 26.52.102 it was written there and what it did before was lost; `L.GiveBack` takes such a one off, once a character (`ns.db.look.lent`).
  In an instance `L.Rests` (pure) leaves it to the player when the names were set elsewhere (`ns.db.look.begun`) and no live one is in sight. The lines are the same ones either way (below), so
  the window counts the macro as done when it's what the key wrote last (`L.IsKept`). A part of a name is swapped for the whole name
  seen (`L.Learn`, kept in `ns.db.look.full`; `L.MacroEntries`): the game's `/target` doesn't find a mob by part of its name. Flow Top
  Bar's `look` item is registered there.
- **Flow Look's key is never a dead end** (`Modules/Nav/LookKey.lua`, 26.52.99). A macro can be written only out of a fight, so `L.KeyBody` (pure) writes for
  each pick (`L.PickMob`: keep, look, plate, none) lines that also work in a fight, with `[combat]`: a live enemy targeted is left alone or swapped for the one looked for
  (26.53.282, "never on another one" below); the table above it says what each does. A macro can't ask "someone else's": out of a fight the pick does (`careful`, `none`). Your live free target is kept unless a free one is surely closer (`closer`, `L.Band`, 26.52.105: steps the game tells, never a guess); a press that was to
  switch and didn't (`L.SwitchDone`) keeps yours `L.STAY_SECS`. A nameplate goes in as `first` or `try` only where the name alone comes to nothing or could find yours again. `L.Watch` looks every `L.WATCH_SECS` at who's in sight
  (range, tags; no new tables: `L.Candidates` and `L.PickMob` fill theirs again) and calls `L.Ask` only when `L.SamePick` says the lines would differ;
  `L.Ask` never writes during a press (the macro is running), and `PLAYER_REGEN_DISABLED` writes a last time. `L.TagNow` picks the spell ("later": known, not
  castable this moment, written all the same), `L.TagInfo` adds one for the other forms. `L.WhyNot` (pure) says why a press cast nothing; `L.NoteMiss` keeps
  it in `ns.db.look.misses` (per character, `L.KEEP_MISSES`, the same one counted, never a name). The tests play the macro's lines against a field of mobs.
- **Flow Look: too far, and a mark** (`Modules/Nav/LookFar.lua`, 26.53.59). `L.TooFar` (pure) reads `L.PressFacts`: the spell's range, the game's red words (`L.FarWord`), beyond 28 yards with no tag spell;
  `L.CheckFar` says it once a mob (`L.ShowFar`, a plain frame on `ns.errorBand.Make`'s band). `L.MarkFor` (pure) picks the one the next press may mark: your kept target, or the only free one in
  sight; never one with a mark or whose mark is hidden (`L.MarkOf` false), and once each (`L.WasAsked`). `L.KeyBody` adds its `/tm` line (`opts.far`) only where there's room once names, spell and the rest are in, and
  returns whether it did; `L.NoteAsk` has the macro written again without it as that press ends, since a second `/tm` takes the mark off. `L.MarkResult` keeps what came of it in `ns.db.look.marks` and in the miss.
  The setting is `ns.db.look.farMark` (nil: 2, 0: none), `farGroup`; its rows (`L.MarkRows`) are in Flow Look's menu, with a `face` each: the picture on a choice's button.
- **Flow Look: never on another one** (26.53.282, `LookKey.lua`, "Never on another one"). On Forever an enemy let go of with `/cleartarget` still counts for the rest of that macro: `[harm]`, `[noexists]` and a cast that name nobody take it (most likely the soft enemy; five of five recorded presses). Every line after the clear says `@target`.
  That this is enough isn't proved, so `L.KeyBody` has two kinds of lines. Safe: `opts.wrong` (another live enemy targeted, out of a fight: no cast and no mark in the press that looks) and `fight = "stop"` (`/stopmacro [combat,harm,nodead]` before anything is let go of; "none" without that command). Quick: `fight = "clear"`, and no `wrong`.
  `L.ClearSays` (pure) reads each press and sets `ns.db.look.clears`: true once an enemy was let go of and given back, or the right one found in its place; false when it wasn't given back, or after any cast on another (`L.WrongCast`). `L.FightHow` picks the fight's lines; one the key has just tagged is kept either way.
  The last `L.KEEP_LAST` presses are in `ns.db.look.last` with their lines and whom the spell went to, other players never by name. In a macro of Flow's that clears a target, never write a bare condition after it.
- **Flow Look: Ctrl only targets and marks** (`Modules/Nav/LookOnly.lua`, 26.53.278). A second macro, "Flow Look mark" (`L.ONLY_MACRO`), without a cast line, not `[nomod:ctrl]` in the first: the game picks the binding as the key goes down
  but reads `[mod]` as the macro runs, and a quickly released Ctrl would have cast. `L.OnlyFor` (the modifier: `L.OnlyMod`, Ctrl, Shift, Alt, the first one not in the key) says which combination and what has it already (`taken`: never bound over). `L.onlyUse`: "mark",
  "same" (only people: the one macro casts nothing anyway), "still" (the macro can't be made: the combination is bound to a click that does nothing, since an unbound one falls back to the key alone, which tags), nil.
  `L.OnlyPick` keeps any live target, near or far; `L.OnlyMark` (pure) puts `/tm` in only when who it hits surely has no mark, since a second one takes it off: read from your target, or by a name not in `L.markedAt` these `L.MARK_KEPT` seconds.
  The macro's `/click FlowLookButton mark` tells `L.StartPress` which one ran. What's said: `L.KeyTail` (from `ns.hands`, painted by `L.ShowOnly` at `MODIFIER_STATE_CHANGED` and `UPDATE_STEALTH`, no work a frame) and `L.KeyLines`, the one source of the
  lines in both tooltips and the window. Kept in `ns.db.look.only`: presses, marks asked for and there after, and spells that went with one (should be 0).
- **People on purpose** (26.53.278). `L.IsPerson` is an eye's person, or a typed name the game says you can't attack (`L.NotePerson`), never one an eye or your step has you kill. `L.HasMark`: a hidden mark (`L.MarkOf` false) is one. `E.Errand` (LookEye.lua, kinds in `E.PEOPLE`) is the eye of a step with no quest
  (buy, train, fly, talk): the nearest `E.ERRAND_MOST` who do it, over when the route has no such step (`E.Ended`, "gone").
- **Flow Look's Auto** (`Modules/Nav/LookAuto.lua`, 26.53.304): `ns.db.look.auto`, off as it comes. `RT.AreaNow` gives the steps the tracker has for where you are (folded or hidden too; one it has already counts until `RT.AREA_GO` yards), `E.AreaSpecs` their
  mobs, and `E.AutoPlan` (pure) makes the list: the first step's first, people only for that one, without the eyes you clicked, the steps that are over (`E.Ended`) and those turned off by hand with their mobs (`d.autoOff`, by step, until it ends: `E.OffWeed`).
  Its entries stand in the eyes' list (`d.track.list`) with `auto = true`, always last (`E.Write`), so the macro, the sound, `L.Near` and `E.IsFriend` need nothing of their own; they never go into `d.eyed`, "Up" or the window's box (`E.Box`, `E.WithAuto`).
  `E.AutoTick`, once a second, asks the route only when `N.plan` is another table, you've gone `E.WALKED` yards or `E.AUTO_AGAIN` seconds passed; the same steps (`E.AutoSig`) change nothing, other ones are set once they've stood `E.AUTO_SETTLE` seconds (`E.AUTO_MOST` at most),
  at once as a fight ends. It waits in a fight, on a flight and while the route is being made; inside an instance its names go out once. With Auto on `E.Set` keeps your own names active instead of putting them aside, so `L.Match`'s `exact` may be the set of names that go whole (`E.Whole`).
  `E.Click` hands over to `E.AutoClick`; `only` marks what Ctrl + click left, which goes back to Auto's when it's switched on. `L.BegunAt` never counts Auto's names as set by you. `E.ListRows` is the list with whose each is. What the old tick `d.step` did is Auto (`L.StepToAuto`); `L.StepWatched` is left for the job "Flow Look's key" with Auto off.
- **The Flow Tracker's title bar** ends in `RT.TitleParts` and `RT.LayoutTitle` (RouteTracker.lua): the group's button or Flow Look's eye (`E.LayoutAll`, lit while Auto is on) before the locked count, never both, and the title stops at it. `E.NearFirst` orders the macro's names by the way to each step's nearest spot, worked out again only after `E.WALKED` yards; the kind in sight still goes first (`L.KeyBody`).
- **A step with many mobs** (26.53.63). `ns.killFirst.Of(goal)` (`Modules/Fight/KillFirst.lua`) is the one order of the mobs that drop a step's thing: `K.ListFor`'s, looked at once in `KF.SECS`, never in a fight, and
  kept (`ns.db.killFirst`, per character) until another is better by `K.REAL` (`KF.Settle`, pure). The step's words, "from ..." in the tooltips of a step and an area, and the eyes' names all take it (an item's own tooltip still has the likeliest: `Items/ItemSource.lua`).
  An eye watches all of them; one from before gets the rest (`E.Renewed`, not where names were taken out by hand: `cut`). `E.Order` (pure) puts the macro's names in order: yours (with Auto on then the eyes you clicked), in sight, with Auto on the first step's, the mob's own nearest spot in
  steps of `E.HERE` yards, its step's, then the quickest. What doesn't fit goes in by the word several share (`Modules/Nav/LookWords.lua`: `L.FirstWords`, pure; the game's `/target` takes the beginning of a name).
  That line stands after the cast, as a macro can't ask a name: the press that finds one never tags it, `L.CheckWord` reads who it is, and one that doesn't count, found or in sight (`L.others`), keeps the word out
  (`L.wordRest`). Only `[nocombat]`, and only names an eye set. `L.KeyBody` returns the words and whole names it used; `E.FindLine` (pure) is the tooltips' one line about them. What the words found: `ns.db.look.words`.
- **Whose nameplate has Flow's (o)** (`Modules/Nav/RouteMarks.lua`, 26.52.102, `ns.routeMarks`): every arrow update calls `RM.Check(choice)`, which compares the plan, the
  arrow's step and its row with the last ones (no tables), gathers the names only when one is another (`RM.Names`, pure: each name with its rank and every step that wants it)
  and draws again only when they differ. `ns.questMarks.SetRouteNames` keeps them; `targetOf` leaves out a mob you can attack whose steps are all done by the quest log
  (`QM.Needed`, `QM.StepDone`), before the route has caught up. `QM.RouteLines` is the diagnostics' "the (o)" part of "--- quest marks": each name's steps, and when they were last set.
- **Flow Look on the world button, and people** (26.52.106). `Modules/Nav/LookWorld.lua` registers three Flow Actions (`look:seen`, `look:have`, `look:look`: in sight, your target, none yet; `L.WorldNow`,
  pure) of the type `look`, whose key command is the macro itself (`SP.COMMAND.look`; a secure button can't run one). `L.WorldButton` is that button (never 1, nor with the job "Flow Look's key" ticked
  on one), `L.AnyKey` the key to show. A person an eye looks for (`E.IsFriend`) is `friend` in the candidates and the macro's entries: `L.KeyBody` writes `/tm` for them, no cast, and none once
  they're `marked` (`RAID_TARGET_UPDATE`); such a one is done with, so everyone else in sight comes before it (`L.Band`). An add-on may not mark: only the macro.
- **Is a press of Flow Look's key of use here?** (`Modules/Nav/LookNear.lua`, 26.53.296). `L.Near()` -> yes or no, why, and what's known; only what is shown goes by it, never the key or the macro. `L.NearStep` (pure but for its
  state) has the rule: in sight (and `L.NEAR_SEEN` seconds after), within `L.NEAR_COME` yards (`N.HERE_YARDS`) and until `L.NEAR_GO`, or no place known. `L.NearSteps` finds the steps behind the names, `L.NearPlace` the nearest
  of their points; yards are looked at once in `L.NEAR_LOOK` seconds, who's in sight each time. Read by `X.HostWhy` (the job's button), the action `look:look` (`away` on its step: it has the key and isn't `due`, so `X.DueWhy` and
  `BP.RowDue` pass it over) and `L.SmallUp` (the small button; `L.NearTick`). A new thing that shows for Flow Look asks `L.Near` too.
- **The areas of your steps on the world map** (`Modules/Nav/MapAreas.lua`, 26.52.109, `ns.mapAreas`): one switch (`ns.db.nav.mapAreas`, on by default), apart from the look (`MapTrail.lua`, which drew none until
  then). `MA.Plan` (pure) says whose areas are drawn, how solid and in what order; `MapOverlay.lua` draws them. Players differ on it, so it's a setting: don't flip the default (`MA.Default`: off only with Z-Flow
  installed and the clean trail on).
- **The eyes on the Flow Tracker** (`Modules/Nav/LookEye.lua`, 26.52.93, `ns.lookEye`): `E.Spec` (pure) says who a step is about and whether
  they're common mobs, watched without a sound (`E.Quiet`, 26.52.94; `E.Named`: rank, how many spots, how many are asked for; givers by how far their path reaches), `E.Next` what a click
  makes of the list, `E.Ended` when a step is over. What the eyes set is `ns.db.look.track` (`list` of steps, `own` names put aside,
  `wrote`); its names go into `ns.db.look.names` like typed ones, so everything else reads one state, and `E.Track()` is nil as soon as
  those are changed elsewhere. `/flow look` ends it through `E.Drop`. (26.52.102) Whose a name is: `ns.db.look.eyed` holds each name an eye set, with its step; the window saves through
  `E.TakeNames` (what Flow put in its box is `f.was`; only what differs is typed), nothing in `eyed` goes into `own` or the history, and `E.Weed` drops one still there when its step is over. `RT:Refresh` calls `E.Layout`; the
  Flow Router only has Show (`ns.showMenu.Items`). (26.52.100) An eye is a switch: `E.Next` never touches the others unless Ctrl is held, `E.Adopt` keeps those lit by a typed name
  or the step's mob lit, `E.QuestItems` is the menu's "Every mob of ...". Several kinds: `L.PickMob` gives the `kind` of the nearest free one (`L.NearOf`: the game says
  only 10 or 28 yards), `L.KeyBody` puts it first, so what a full macro leaves out (`L.macroDropped`, `L.NoRoom`) is never the one in sight.
  Which key to show anywhere: `L.KeyNow` (`L.KeyShown`, pure), never `d.key`; `L.PaintKey` writes it by the button, grey while the key is the player's own. The macro and the key go through `ns.AfterCombat`. `L.AlertHow` (pure, Look.lua) decides what a mob
  in view is worth saying, `L.KeyTaken` what else its key does.
