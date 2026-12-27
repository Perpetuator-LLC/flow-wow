# DRY audit: where Flow does the same job more than once (2026-12-20, from 26.51.28)

The maintainer asked whether the parallel lanes have been building the same thing more than once. They have.
This file lists every group of code that does the same job in more than one place. For each group it gives
the places, what differs between the copies, which copy should stay (or a new shared home), the lines saved,
the risk, and the self-tests that cover it.

**How it was found.** Seven read-only surveys, one for each area (Nav and travel, Items and auctions,
Rotation and buttons, Quests and escorts, UI and menus, Crafting and professions, small helpers). Each one read
the bodies and compared them; none of them matched on names alone. A scan for runs of 5 or more identical
lines in two or more files was added on top. About 214,000 lines in 454 files were covered. Line numbers are
as of 26.51.28 and will drift.

**Risk** is low when the copies are byte-identical pure helpers and merging them changes nothing. It is
medium when the copies differ in small ways, or sit on a hot path. It is high when merging would change a
decision the player sees: what is sold, where the route goes, what a key casts.

**Top findings.** Seven rules decide "auction house or vendor" (H1); a walking quest giver is recorded three
times and timed two ways (H2); the walk to a step is built seven ways, and the hearthstone weighed twice an arrow
frame (H5, H6); about 20 hand-rolled "after the fight" queues and 13 debouncers (M1, M2); about 40 saved-data getters
(M3); about 20 copies of a window shell (M17), one of which hides a bug: ten windows aren't put back after a
screen change; about 150 hand-built hover tooltips (M18). Merging the medium and high groups would save roughly
2,000 to 2,500 lines; the bigger gain is one rule where there are now several that disagree (14 bugs listed below).

**Merged in this lane** (low risk, no behaviour change, one version each) is in the table at the end. Everything
else waits for the maintainer's go-ahead, in the order suggested under "Suggested order".

---

## Bugs the audit found on the way (fix on purpose, not as part of a merge)

These are copies that are wrong, not just repeated. Each fix changes behaviour, so none was made here.

1. **A hidden value handed back.** `safe(x)` is written as `ns.api.Safe(x) or x` in
   `Modules/Items/CrateValue.lua:305` and `Modules/Quests/Projection.lua:187`. `Safe` returns nil for a value
   the game hides, so the `or x` gives the hidden value straight back to code that then tests it (CLAUDE.md:
   "testing a secret errors"). **Fixed in 26.51.42** (`CV.Safe`, `PJ.Safe`).
2. **`yes(v)` tests a hidden value.** `Modules/Rotation/ButtonPlan.lua:570` is
   `E.Yes and E.Yes(v, false) or (v and true or false)`. When `E.Yes` says false, the `or` falls through and
   tests `v`. The four other `yes` copies are correct; all five should be `ns.rotation.Yes(v, false)`. **Fixed in 26.51.42** (`BP.Yes`).
3. **Item cooldowns not unwrapped.** `Modules/Rotation/Display.lua:424-433` and `:602-605` read an item's
   cooldown in a pcall but do arithmetic on the start and duration without `Safe`. In a fight that can error. **Fixed in
   26.51.42** (`ns.ItemCooldown`; the second place already went through `ns.CooldownText`, which unwraps).
4. **Flow Seller assumes a 5% auction cut.** `V.AH_CUT = 0.05` (`Modules/Items/Vendor.lua:53`, used at
   `:57,76,84`) never reads the cut your sale letters show (15% on 13 of 14 sales, 0.35.524), unlike the rest
   of Flow. `V.TightSell` and the "make room" totals run on it. `Modules/Gear/RollHint.lua:67` passes no cut
   to `D.AuctionOrVendor` either, so it also gets 5%. **Fixed in 26.51.44**: `V.TightSell`, `V.RoomLine`,
   `V.RoomTotals` and `R.Fate` take the cut, `D.Cut` when none is given.
5. **A caravan escort's attackers are never recorded.** `Q.IsEscortQuest(raw)` (`Modules/Quests/QuestNeeds.lua:45`)
   counts "caravan"; `ns.quests.IsEscort(objectives)` (`Modules/Nav/Goals.lua:1552`) doesn't. WalkerLog's
   watched runs use the first, `EF.ActiveEscorts` (`Modules/Quests/EscortFoes.lua:89`) the second. **Fixed in 26.51.46**:
   `EF.EscortsIn` asks both.
6. **New spells may name a lower rank as the one you know.** `Modules/NewSpell.lua:482,505,517` take the id a
   spell's name looks up as "the rank you know"; `Modules/Rotation/Ranks.lua` exists because on Forever the
   name can stand for a lower rank. `upgradeBars` should prefer `ns.ranks.book[name].id`. Not checked in game. **Fixed in 26.51.46** (`NS.TopId`, from the
   spellbook's best rank).
7. **`EF.ActiveEscorts` has no old-API fallback** (`Modules/Quests/EscortFoes.lua:89-103`), unlike the shared
   quest-log reader `ns.quests.LogEntries`. **Fixed in 26.51.46**: it reads through it.
8. **Ten windows aren't put back after a screen change.** CraftPlan:392, Deaths:245, AuctionHub:151, Banker:980,
   PriceChart:271, Meters:650, DungeonMap:322, DungeonWindow:369, QuestLine:233 and QuestReview:864 pass
   `ns:MakeMovable` a write-only proxy (`setmetatable({}, { __newindex = ... })`) and restore their point by hand.
   The proxy has no `__index`, so the restore inside `MakeMovable` (`Core.lua:531`, through `ns.Placed`) always
   reads nil (checked in the code: `save.point` on that proxy is always nil). Professions, which passes `ns.db.prof`
   itself, is put back. (See M17.) Not seen in game. **Fixed in 26.51.43**: `ns.PointIn(where, key)` reads and
   writes; it was eleven (the advice list too); a save that can't read back is noted on the problems list.
9. **The reminder card and the advisor disagree on a profession's next tier.** `P.TierReady`
   (`Modules/Professions.lua:443`) uses `SP.Tier` only once the trainer has been read; before that it has its own
   rule (`rank >= max-25` and a level table byte-identical to `SP.TIER_LEVEL`), which knows nothing of book and
   quest tiers. So it says "Train the next Cooking tier" at 200 (Artisan Cooking, First Aid and Fishing come from a
   quest at 225), while `Advisor/Builtins.lua:417` asks `SP.Tier` and says otherwise. **Fixed in 26.51.45**: `P.TierReady` asks
   `SP.Tier` only; the card says how (trainer, book, quest) and the price (`P.TierText`, `P.CostOf`).
10. **First Aid's window read as Cooking.** `Crafting/CraftHint.lua:28` (`openProfession`, which `Crafting/Batch.lua:105`
    uses) falls back to `C_TradeSkillUI.GetBaseProfessionInfo`, which `Items/Reagents.lua:53` notes answered "Cooking"
    with First Aid open. Three other readers of the open profession (`Recipes.lua:342` `R.OpenName`, `Recipes.lua:88,131`,
    `Reagents.lua:37,56`) each try the calls in their own order (see M20). **Fixed in 26.51.45**: one rule, `R.OpenOf` /
    `R.OpenName`, for all four; the base profession only where no line reader exists.
11. **A trainer that gives only a number for the skill needed.** `TR.ReadTier` (`Modules/Trainer.lua:242`) takes only
    the second return of `GetTrainerServiceSkillReq`; `RS.Service` (`Crafting/RecipeSources.lua:99`) reads both shapes. **Fixed in 26.51.45**: `TR.ReadTier` reads it
    through `RS.Service`.
12. **Three readers skip the bank check.** `Nav/XpBonuses.lua:117`, `Boons.lua:338` and `Nav/Goals.lua:587` read
    `ns.db.bank.items` directly instead of `SP.BankCount`, which also asks `ItemCount(id, true)` (see M21). **Fixed in 26.51.45** (`XB.BankCount`, and the two others call
    `SP.BankCount`).
13. **The craft button can light for a recipe Batch counts as 0.** `X.CanMakeWith` (`Rotation/Actions.lua:629`) doesn't
    leave out partly read recipes; `B.CanMake` (`Crafting/Batch.lua:33`) does. **Fixed in 26.51.45**: `X.CanMakeWith`
    counts with `B.CanMake`.
14. **To check: the player's position as a plain table.** `N:PlayerPos` (`Nav/Nav.lua:40`) and `liveFrom`
    (`Nav/Follow.lua:78`) call `pos:GetXY()`; `DM.XY` (`Nav/DungeonMap.lua:94`), `Crafting/GatherSpots.lua:75`,
    `Share.lua:299` and `InfoBar.lua:545` also read a plain table (CLAUDE.md: "vectors that are plain tables"). The route
    works in game, so `C_Map.GetPlayerMapPosition` may give a vector here; worth one line in the diagnostics before
    deciding. **26.51.46** adds that line (the "api" section's "player map position", `ns.api.PosShape`); a
    plain table goes on the problems list by itself. Both kinds of reader work on a vector (it has .x and .y too), so
    nothing else changes until the line says otherwise.

Also fixed with them, found by the auction-buy lane (26.51.41):

- **A quest's item kept whole.** The bag rule kept every one of an item an open quest asks for (8 Bloodbelly Fish for a
  need of 2). **Fixed in 26.51.44**: the quest's number is kept (`Q.CountAsked`, `D.KeepTotal`), with planned crafts';
  the rest goes by the usual rules, part of a stack too (`K.SpareInSlots`, Flow Seller splits it off).
- **Self-tests wrote into the post log** (Linen Cloth, Bent Spoon at every reload). **Fixed in 26.51.44**:
  `ns.tests.WithLedger` stands in the ledger and its followers; the saved pairs go once (`PL.DropTestPairs`).

---

## High value, high risk (decisions the player sees)

### H1. "Does the auction house beat a vendor?": seven rules

| Rule | Where | Formula |
|---|---|---|
| `P.Net` / `P.PaysNeed` / `P.Pays` / `P.Beats` | `Modules/Items/Posting.lua:213-235` | `ask*(1-cut) - vendor*0.20*hours/24 >= vendor*1.10 + 1c`; used by `P.Check` and `SE.Weigh` (`SellEvidence.lua:103`) |
| `P.Gain` / `P.Verdict` | `Posting.lua:42,122` | older: no deposit, no margin; still used for row gains and post/vendor (`:340,452,460,549,642`) |
| `D.AuctionNeed` / `D.WorthAuction` | `Modules/Items/Disposition.lua:963-972` | `listing*(1-cut) >= max(vendor*2.30, vendor*1.30+100)`; gear, ammo and other rules (`:1479,1524,1567,1619`), `Gear/RollHint.lua:67` |
| `D.BoeNet` / `BoeNeed` / `BoeWorth` | `Modules/Items/BoeList.lua:27-41` | `(max(vendor*1.5, vendor+100) + vendor*0.20)/(1-cut)` |
| `V.TightSell` | `Modules/Items/Vendor.lua:50-58` | `ah <= 2s or ah*0.95 <= vendor*1.25`, cut fixed at 5% |
| `KW.Find` | `Modules/Items/KeptWorth.lua:25` | `net >= 5*vendor`, at least 50c more each and 20s in total |
| `guardSold` | `Disposition.lua:1215-1225` | repeats `P.Check`'s `SE.Weigh{...}` argument table field for field (but runs with no price, so "yours" and "median" still hold) |

**What differs:** each has its own margin, deposit or fee model, and its own source for the cut. The same item
can be "worth posting" in Flow Auctions (1.1x) and "sell" under the gear rule (2.3x).
**Shared home:** one net function (`P.Net`), and each rule as data: `ns:Register("auctionRule", "material" |
"gear" | "boe" | "tight" | "kept", { x =, more =, deposit = })`. `guardSold` calls a `P.CheckEv(id, seen, vendor, ev)`
that allows no price. The numbers stay each rule's own; only the arithmetic is shared.
**Saves** 40-60 lines, and stops the next lane writing an eighth rule. **Risk:** high: sell and keep decisions.
**Tests:** `Tests.lua` (P.Gain, P.Verdict, P.Check, TightSell), `Tests/AuctionLookups.lua:228-232`,
`Tests/AuctionSell.lua`, `Tests/SellReasons.lua`, `Tests/SellEvidence.lua`, `Tests/CrateValue.lua:242`, `Tests/RollWindow.lua`.

### H2. A walking quest giver: recorded three times, timed two ways, described four ways

- **Three stores for one sighting.** `sighting()` (`Modules/Quests/WhoGives.lua:480`) writes the same event to
  `WG.NoteSeen` (`:471`, `quests.giverSeen`, the last only), `WL.Seen` (`WalkerLog.lua:464`, `quests.walkLog`)
  and `GE.Sighted` (`GiverEnds.lua:379`, `facts.walkers`). A talk fans out the same way from `checkOffers`
  (`QuestData.lua:562-611`), whose count of quests on offer is a hand copy of `WhoGives.lua:581-585`.
- **Two lap models in one record.** `GE.NoteVisit` / `GE.Next` (`GiverEnds.lua:209,251`: time back to the same
  end, 1200 s to 4 h; end to end, the latest not the quickest; visits merged within 900 s) and `WL.Passes` /
  `WL.Times` (`WalkerLog.lua:212,234`: at the offer spot, by heading, 300 s to 4 h, quickest; merged within 300 s).
  Both write `facts.walkers[gid]`, and the group id can differ: GE takes the lowest NPC id in the group,
  `WL.GroupOf` (`:100`) the NPC's own when `GE.groups` isn't filled yet. They are kept from talking over each
  other by hand (`quietNext`, `WhoGives.lua:375-377`).
- **Two offer-spot sources:** `WG.OfferSpots` (`WhoGives.lua:671`) and `WL.OfferSpot` (`WalkerLog.lua:200`, which
  falls back to WG's).
- **Four "where are they" texts:** `WG.MovesLine` (`:230`) and `WG.LastSeenLine` (`:271`) share a two-line
  `where`; GE's "They're at ... seen there at" (`GiverEnds.lua:354`); `WL.Say`'s "Last seen" (`WalkerLog.lua:341`).
  `WG.SeenLine` (`:244`) and `WL.Say:330` say almost the same sentence.

**Shared home:** one entry point, `ns.walkerLog.Contact(npc, kind, pos, guid, offered)`, called from both
`sighting()` and `checkOffers`; WL's contact list the one raw store (`WG` "last seen" and GE's visits read from
it); WL's timing model, which knows the heading, with GE's end-based "next at" folded in; one group-id function.
**Saves** 150-250 lines. **Risk:** high (what a walking-giver step says; saved data shape).
**Tests:** `Tests/WalkerLog.lua`, `Tests/GiverEnds.lua`, `Tests/GiverOffers.lua`, `Tests/Escorts.lua`,
`Tests/WhoFirst.lua`. Untested: `WG.SeenLine`, `StartLine`, `LastSeenLine`, `GE.Sighted`.

### H3. The four modifier presses (Shift, Ctrl, Alt, Ctrl + Shift)

Tables and key builders in `Rotation/Cast.lua:559-573` (`C.SLOTS`, `C.SlotKey`), `Rotation/CareKeys.lua:37-41,65`
(`K.SLOTS`, `K.MODS`, `K.KeyFor`), `Rotation/ExtraButton.lua:223-228,252` (`X.PRESSES`, `X.KeysFor`),
`Rotation/Queue.lua:43` (`Q.ORDER`) and its fallback at `ClickSlots.lua:98`. Six word tables: `ButtonPins.lua:43`,
`ButtonPlan.lua:1174`, `ButtonTip.lua:28`, `Audit.lua:182`, `PressWatch.lua:22`, `ExtraButton.lua:702`.
**What differs:** slot order (Cast puts Ctrl first; CareKeys and Queue put Shift first); ExtraButton names the
combined slot `"ctrl-shift"` and builds keys by joining strings, the others through `C.ModKey`.
**Shared home:** one `ns.presses` table `{ slot, mods, word, bind }` and one `KeyFor`.
**Saves** about 40 lines. **Risk:** high for the key builders (which keys get bound), low for the word tables.
**Tests:** `SlotKey`, `KeyFor` in `Tests.lua`; `KeysFor` in `Tests/Buttons.lua`.

### H4. Secure attribute writers for presses and click icons

Main button: `Cast.lua:622` (`C.SlotAttributes`) with `:637-652`, and `CareKeys.lua:191` (`K.Attributes`), `:265`,
`:471-479`. Click icons: `ClickSlots.lua:177-187`, `CareKeys.lua:404-412`, `ExtraButton.lua:230` (`X.Attrs`), `:264`
(`X.PressAttrs`). **What differs:** default unit (`"target"` in Cast, `"player"` in CareKeys); Cast also clears the
old un-starred names; ExtraButton's are pure and return a table. **Shared home:** ExtraButton's pure model plus
one apply helper that writes only what changed. **Saves** about 40. **Risk:** high (what a press casts; out of
combat only). **Tests:** `SlotAttributes`, `K.Attributes` (`Tests.lua`), `X.Attrs` (`Tests/Buttons.lua`),
`PressAttrs` (`Tests/ButtonsSteady.lua`).

### H5. "The walk to a step": built seven ways (hot path)

Every copy starts from `G.Measure` (`Nav/Gates.lua:424`) or `G.Walk` (`:433`) and adds its own parts:

| Place | What it adds |
|---|---|
| `N.WalkYards` (`Nav/TravelIcon.lua:100`, the hearthstone icon) | the longest of straight line, trails (`N.PathYards`) and `G.Walk` |
| `N.GateWalk` (`Nav/Nav.lua:~6159`) | only wraps `G.Measure(via, direct)` |
| the arrow's `steer` (`Nav.lua:~6250`), `FS.Step` (`Nav/FlightStep.lua:220-224`), `T.Lines` (`Nav/Transit.lua:772-773`) | the same three lines each: `G.Via`, `GateWalk`, `T.Way` / `T.OnFoot`; `T.Plan` (`Transit.lua:252`) adds `T.OnFoot` (`G.OpenWalk` plus Legs) |
| `N.AirRoute` (`Nav.lua:~4426`) | `GateWalk`, then `TR.Plan(..., N.AIR_SAVES)` with **no** `onFoot`, so Legs never count, though its comment says it matches `T.Way` (used at `~4859`, `~6279`, `~6761`) |
| `R.Way` (`Nav/Rides.lua:167-171`) | straight line or `G.Walk`; no trails, no Legs |
| `weighWalks` (`Hearth.lua:307`) | `G.Walk` for your walk and the walk from the inn |
| the planner's `far` (`Nav/Planner.lua:104`) | Legs (an exact one wins outright), then `G.PlanWalk` across maps, then air, port, ride |

Trails count only for the hearthstone, Legs only for flights and the planner, and `G.Via` runs twice an arrow
update. 0.35.785's frozen arrow (two `N.WalkYards`) came from this family. **Shared home:** one
`N.WalkFor(p, pt, direct, via)` that settles the parts once (callers pass a `via` they have); `G.Measure` called
directly instead of `N.GateWalk`. **Saves** about 30 lines, and one rule for walk, fly or hearthstone.
**Risk:** high (route choices), and the performance lane works here. **Tests:** `Tests/WalkVia.lua`,
`Tests/MapPaths.lua:2196-2201`, `AirRoute` and `P._Far` in `Tests.lua`; nothing tests `T.OnFoot`, `T.Way`, `FS.Step`.

### H6. The hearthstone weighed twice for the same arrow frame (hot path)

`N.HearthCue` (`Nav.lua:~6453`, the arrow's subtitle) and `hearthSaving` (`Nav/TravelIcon.lua:73`, the icon) each keep
a 3-second cache and each call `H:Saves`. The cue passes the straight `choice.d` and needs `pt.map`; the icon passes
`N.WalkYards` (with trails) and also handles world-only steps. So the icon can say "use your hearthstone" while the
subtitle says nothing. **Keep** the icon's answer; `HearthCue` reads it. **Saves** about 12. **Risk:** high (what the
arrow says), hot. **Tests:** `Tests.lua:11569-11571`.

### H7. Recipes by material, built twice

`Items/Reagents.lua` reads the open profession window again on the same events and keeps `db.reagents[id][prof]`;
`Crafting/Recipes.lua` already saves every recipe with its materials and `H.Index` (`Crafting/HeldMats.lua:70`) builds the
same material-to-recipe map from it. Reagents also keeps partly read recipes and optional reagents. Read by
`Items/Disposition.lua:778,908` and `Crafting/ProfChoice.lua:254`. **Saves** about 60. **Risk:** high (what is kept).

---

## Medium value or medium risk

### M1. "Do it after the fight": about 20 hand-rolled queues

**26.51.47:** the shared home exists: `ns.AfterCombat(key, fn)` and `ns.afterCombat.Held(key, fn)` (`Modules/AfterCombat.lua`).
The windows-in-a-fight change uses it for every new wait (buttons' set-up, keys, Flow Edit Mode's buttons, game settings);
the copies listed here are still to move onto it.

`if InCombatLockdown() then pending = ...; return end` plus a `PLAYER_REGEN_ENABLED` handler, in: `AutoPush.lua:240/258`,
`ButtonsView.lua:792/876`, `ClickCheck.lua:442/565`, `Fade.lua:50/84`, `GameButtons.lua:497/528`, `RollWindow.lua:201/297`,
`Nav/CleanMap.lua:92/106`, `Nav/QuestItems.lua:261/273`, `Nav/RouteTracker.lua:120,145/152`, `NewSpell.lua:516/536` and
`:369/590`, `Professions.lua:692/733`, `Rotation/BuffButton.lua:1215/1482`, `Rotation/Cast.lua:763/1238`,
`Rotation/ExtraButton.lua:646,670/1067`, `ScreenChange.lua:92/218`, `UnitFrames.lua:687/865`, `InfoBar.lua:1310-1317`
and `:2505`, `Nav/Look.lua:1121`.
**Shared home:** `ns.AfterCombat(key, fn)`: keyed, last call wins, one handler. **Saves** about 30-60.
**Risk:** low for the ones that hold a flag; medium for those holding a list, a reason or a delay, and where
handler order matters (`Cast.lua:1137` resets `slotText` before `:1238` calls `ApplyKey`). Nothing tests `ApplyKey`.

### M2. Debouncers: 13 hand-rolled

`if flag then return end; flag = true; C_Timer.After(d, function() flag = false; pcall(f) end)` in
`Advisor.lua:388`, `Crafting/Batch.lua:324`, `KeepSets.lua:503`, `UpgradeNotice.lua:188,206`, `Nav/PartyHelp.lua:161,497`,
`Nav/DungeonWindow.lua:733`, `NewSpell.lua:567`, `Quests/WalkerLog.lua:650`, `Rotation/Actions.lua:562`,
`ScreenChange.lua:208`, `Nav/DungeonTracker.lua:347`. Variants: `DungeonBosses.lua:1065` (also checks the frame is
shown), `Professions.lua:729` (`C_Timer.NewTimer`). **Shared home:** `ns.Debounce(delay, fn)` returning a trigger
(Perf.lua, beside `P.Every`). **Saves** about 40. **Risk:** low for the plain ones.

### M3. Saved-data getters: `db()` x16, `cfg()` x9, `store()` x16, `saved()` x3

Every file has its own getter for its piece of `ns.db`. Four shapes: guarded (`ns.db and ns.db.X`, can return nil:
Cultivation, ProfChoice, Diag, Look, LookSetup); unguarded (`ns.db.X`: Choices, Profiler, MeterRuns, RouteTracker,
QuestMarks, Audit, Rotation/Tracker, Meters, PlateThreat, Whispers); made on first use (InfoBar, UnitFrames,
PriceChart, Cooldowns, Share, BuffButton, CareKeys, OwnedAuctions, PriceLadder, DungeonArt, Gates); made and
filled in (Experiments, Ledger, PostLog, DungeonVisit, NewQuests, BossNotes, DungeonBosses). Byte-identical pairs:
`Look.lua:39` / `LookSetup.lua:36`, `InfoBar.lua:53` / `UnitFrames.lua:86` (both `ns.db.screen`, and `InfoBar.lua:52`'s
`saved()` returns the same table again), `BuffButton.lua:32` / `CareKeys.lua:47`.
On top: 126 `saved.X = saved.X or ...` lines in `ns:OnLoad` handlers (`saved.quests` set up in 8 files) and 102
inline `ns.db.X = ns.db.X or {}`.
**Shared home:** `ns.Saved(key, fill)` in Core.lua beside `ns:OnLoad`: returns `ns.db[key]`, made a table if it
isn't one, nil while `ns.db` is nil; `fill(t)` for the ones that fill in sub-tables. CleanMap (per Questie
profile), Walks (per continent), ButtonPins (migrations) and PetSend stay as they are. **Saves** 80-120 lines.
**Risk:** medium (the guarded ones would make their table instead of returning nil; OnLoad already makes every
one, so in practice nothing changes, but it touches 40 files).

### M4. Item worth, item counts in bag slots, bag loops

- **What one of an item is worth:** `CV.ValueOf` (`Items/CrateValue.lua:354`, reads `ns.auction:Price`, so skips
  Auctionator) and `CV.SaleOf` (`:376`, `D:AuctionPrice`) in the same file; `F.Value` (`Items/FarmLog.lua:299`);
  `Items/Materials.lua:57,71` (no cut); `M.Row` (`Items/Market.lua:200`). One `D:Worth(id)` on `D:AuctionQuote`.
- **Stack count of a slot:** inline in `Crates.lua:118,134,172`, `CrateSteps.lua:223,372`, `CrateValue.lua:628`,
  `Materials.lua:51`, `Banker.lua:805`; named in `Vendor.lua:27` (`stackCount`, old-API fallback), `Disposition.lua:1691`
  and `Goals.lua:190` (`stackOf`, one with `Safe`, one with the fallback). One `D.StackOf(bag, slot)` beside `D:EachBagItem`,
  or the count as a fourth argument to its callback.
- **Bag loops beside `D:EachBagItem`:** `SkillBoosters.lua:83` (`bagLinks`, same loop), `Gear/Score.lua:455`,
  `Gear/Sets.lua:30`, `Banker.lua:881,891`, `LootRoom.lua:121`. Find-in-bags x4: `D:FindInBags` (`Disposition.lua:103`),
  `locate` (`Posting.lua:474`), `Gear/Sets.lua:30`, `Goals.lua:211`.
- **Free slots:** `freeBagSlots` (`Vendor.lua:1152`: family 0 only, 99 when the API is missing, no pcall) and
  `R.Free(true)` (`LootRoom.lua:104`: pcall, `Safe`, nil when missing), plus `Export.lua:96`, `Rotation/Actions.lua:737`.
**Saves** about 100. **Risk:** medium (TightSell runs on the free-slot count; worth feeds crates and the farm log).
**Tests:** `Tests/CrateValue.lua`, `Tests/FarmLog.lua`, `Tests/CrateSteps.lua`, `EachBagItem` stubs in `Tests.lua`.

### M5. Quest-log readers that walk the log again

`ns.quests.LogEntries` (`questLog`, `Nav/Goals.lua:36-74`) reads both the new and old API. Walked again in
`Quests/EscortFoes.lua:89-103` (no old API), `QuestMarks.lua:238-268` (`readQuests`, same fields), `Quests/QuestData.lua:108-121`
(`loadLog`, ids only: fine to keep), `Quests/LearnedSpots.lua:82-106` (needs `numFulfilled`), `Nav/MapOpen.lua:226-247`
(needs collapsed state), `Nav/PartyHelp.lua:102` (calls `LogEntries`, then `GetQuestObjectives` again for counts).
**Proposal:** `LogEntries` keeps `have` / `need` per objective; PartyHelp, LearnedSpots and EscortFoes read those.
**Saves** 40-60. **Risk:** medium (QuestMarks runs on every `QUEST_LOG_UPDATE`).

### M6. Objective counts "x/y": five parsers

`ns.quests.Counts` (`Nav/Goals.lua:1198`), a copy in `Nav/PartyHelp.lua:107`, `parseObjective` + `questMarks.Count`
(`QuestMarks.lua:91,102`), and on step text (which `Theme.lua:325` rewrites to "x -> y") `AR.Count`
(`Nav/Areas.lua:259-260`) and `DT.Progress` (`Quests/DropTip.lua:52`). One `ns.quests.CountOf(text)` returning
have, need and the rest, reading both forms. **Saves** about 15. **Risk:** low to medium; all heavily tested.

### M7. Three walks over the same Questie record

`QM.Spots` (`Quests/QuestPlaces.lua:61`), `ZQ.Places` (`Quests/ZoneQuests.lua:299`) and the item-to-droppers part of
`Q:DropInfo` (`Quests/QuestData.lua:1214`) walk Starts, ObjectiveData and droppers each their own way. One "visit a
quest's things by role" iterator. **Saves** about 40. **Risk:** medium; nothing tests QM or ZQ directly.

### M8. Level bands

Floor and ceiling written in `Nav/Goals.lua:1706,1710`, `Quests/NewQuests.lua:213-214`, `Quests/ZoneQuests.lua:431-432`,
with fallbacks that drift (`or 4`, `or 3`). `QR.HIGH = 4` (`Quests/QuestReview.lua:41`) is a fixed number where the
route uses `Q.HardAbove()` (3 by default); `QR.GREY = 10` restates `QL.Tier`'s grey (`Quests/QuestLevels.lua:56`).
**Proposal:** `Q.LevelBand(level)`; `QR.GREY` from `QL`; decide `QR.HIGH` on purpose. **Risk:** medium (which quests
are offered).

### M9. Big buttons and press icons built three times

Big buttons: `Rotation/BuffButton.lua:1019-1050`, `Rotation/ExtraButton.lua:477-515` (same edge, icon texcoords,
`keyText`, `modTag`, right-click macro, `RegisterForClicks`), `Rotation/Cast.lua:407-430`. Press icons:
`ClickSlots.lua:104-127`, `CareKeys.lua:366-394`, `ExtraButton.lua:525-545`. `ns.MakeFlowButton` / `ns.MakePressIcon`,
keeping the global names (`FlowKeySlotN`, `FlowButtonNPressI`). **Saves** 60-80. **Risk:** medium (secure frames).

### M10. Step icon, name and item id

`tonumber(tostring(s.item):match("(%d+)"))` 18 times (`Display.lua:228,399,424,602,682,1015`, `ButtonTip.lua:47,136`,
`CareKeys.lua:289,295`, `ButtonPins.lua:361,579`, `ExtraButton.lua:308,880`, `BuffButton.lua:718`, ...). Step icon in
`Display.lua:1009`, `ExtraButton.lua:292-310`, `ButtonsView.lua:461`, `CareKeys.lua:286`, `BuffButton.lua:714-722`,
`Cooldowns.lua:403` (two read the icon with `GetSpellTexture`, the rest with `A.SpellInfo`: they can differ for a
spell that changes with your form). Step name in `ButtonTip.lua:43`, `ButtonPins.lua:575`, `CareKeys.lua:292` (they
differ in what they say with no name). **Shared home:** `ns.step.ItemId` / `Icon` / `Name`. **Saves** about 50.
**Risk:** low for the item id, medium for icon and name.

### M11. Spellbook walkers and "is this spell known"

`A.KnownSpells` (`Rotation/Compat.lua:254`) and `R.Entries` (`Rotation/Ranks.lua:78`) are the same loop (Ranks has no
classic fallback, so its rank book is empty there). `NewSpell.lua:551,622` and `Classes/Paladin/Rotation.lua:474,496`
walk the book afresh instead of the cached `E:KnownSpells()`. Known-by-id: `knowsSpell` (`Compat.lua:495`, local),
`Gear/Score.lua:187`, `InfoBar.lua:2440`, `Nav/Mounts.lua:47,68`. **Shared home:** `A.SpellBookEntries()`,
`A.KnowsSpellId`. **Saves** about 30. **Risk:** medium.

### M12. Aura scans outside Compat; item cooldowns; bar scans

`Engine.lua:1286` (`auraOn`), `Paladin/Rotation.lua:221` (`blessingUp`), `Boons.lua:197`, `UnitFrames.lua:257` beside
`A.Buff` (a filter argument would cover them). Item cooldown reads: `Display.lua:424-433,602-605`, `BuffItems.lua:551-558`,
`Hearth.lua:293`, `Boons.lua:343,500` (`A.ItemCooldownRaw`). Action-bar scans `for slot = 1, 120`: `NewSpell.lua:31,520`,
`ClickSlots.lua:63`, `Advisor/Builtins.lua:263` (`A.BarSpells`). **Risk:** medium, low, low.

### M13. Unit-tooltip hooks: six (merged, 26.52.90: `Modules/UnitTip.lua`, `unitTipPart`)

The same `TooltipDataProcessor` / `OnTooltipSetUnit` pair in `QuestMarks.lua:669`, `Quests/AutoTurnIn.lua:640`,
`Quests/DropTip.lua:150`, `Quests/HeldTip.lua:102`, `Quests/RepKill.lua:611`, `Rotation/GroupTip.lua:106`. One hook and
`ns:Register("unitTip", name, fn)`. **Saves** about 45. **Risk:** low to medium (the order lines appear in a tooltip).

### M14. Money text and "N min ago"

`ns.auction and ns.auction.Money or ns.Money` at 25 places; `AH.Money` (`Items/Auction.lua:351`) floors where `ns.Money`
rounds and says "0c" where it says "?". `H.Coins` / `H.COIN` (`Items/AuctionHub.lua:55-67`) repeat `ns.MoneyIcons` /
`ns.COIN_ICONS` (`Money.lua:38-51`) except that negatives are clamped. The g/s/c split is written 5 times
(`Money.lua:44`, `AuctionHub.lua:59`, `LootRoom.lua:87`, `Posting.lua:313,319`), each with its own output (kept: the tests
assert them). "N min ago": `AH.Ago` (`Auction.lua:1198`), `B.Ago` (`Banker.lua:1125`), and hour fallbacks in
`Disposition.lua:984`, `SellEvidence.lua:154`, `Posting.lua:528`. The two money parsers (`AH.ParseMoney`: a bare number is
gold; `P.ParseMoney`: silver) are **not** the same job and stay apart. **Risk:** low to medium (text only).

### M15. Medians: five

`X.Median` (`Items/Experiments.lua:153`), `T.Usual` (`Items/Trader.lua:79`), `SE.Median` (`Items/SellEvidence.lua:72`),
`median` (`Items/Market.lua:113`, lower middle of a sorted list), `L.CutOf` (`Items/Ledger.lua:316`, lower middle inline).
They differ in averaging the two middles or taking the lower. `ns.Median(list, lower)`. **Risk:** low to medium.

### M16. Item and spell names, item ids from links

- `item:(%d+)` 75 times outside the tests, `%[(.-)%]` 25 times. `B.IdOf` (`Items/BagIcons.lua:445`) and `idOfLink`
  (`Items/CrateSteps.lua:196`) are byte-identical. `ns.ItemIdOf(link)`, `ns.ItemNameOf(link)`.
- `(C_Item and C_Item.GetItemInfo) or GetItemInfo` 10 times in 6 files, though `ns.api.ItemInfo` exists.
- Item name from an id, about 12 copies that disagree on nil versus `"item N"` and on pcall: `Crafting/CraftPlan.lua:172`,
  `Quests/Tidy.lua:229`, `Nav/Goals.lua:255,263`, `Items/Banker.lua:1134`, `Quests/DropTip.lua:127`, `Rotation/BuffItems.lua:362`,
  `Crafting/CraftHint.lua:112` = `Crafting/SkillPlan.lua:59`, `Items/PriceChart.lua:187`, ... `ns.ItemName(id, fallback)`.
- Spell name by id: `ClickCheck.lua:223` = `ClickHint.lua:150`, `Rotation/Adapt.lua:166`, `Items/FarmLog.lua:190`,
  `Crafting/CraftBar.lua:160`. `A.SpellName(id)` in Compat.
- Item icon: `(C_Item.GetItemIconByID(id)) or GetItemIcon(id)` 6 times (`BuffButton.lua:721`, `BuffItems.lua:480,520,563`,
  `CareKeys.lua:290`, `ExtraButton.lua:309`); `A.ItemIcon` tries the two the other way round.
**Risk:** low each, but many files.

### M17. The window shell: about 20 copies (and the restore bug, bug 8)

*(26.52.34: this, M18 and M25's ticks are staged in [docs/UI.md](../UI.md), "Next stages". Its names for the parts are the
ones to use.)*

`CreateFrame` on UIParent, a background through `ns.theme:PaintGround`, `ns.theme:TitleBar`, the saved point put
back, `ns:MakeMovable`, `tinsert(UISpecialFrames, ...)` for Esc, and a `UIPanelCloseButton` at `TOPRIGHT 2,2`: about
14 lines in `Deaths.lua:236`, `Nav/QuestLine.lua:222`, `Professions.lua:56`, `Items/PriceChart.lua:261`, `CopyBox.lua:60`,
`Crafting/CraftPlan.lua:~385`, `Nav/DungeonMap.lua:~315`, `Nav/DungeonWindow.lua:~362`, `Advisor.lua:645`, `AskClaude.lua:318`,
`ButtonsView.lua:160`, `Feedback.lua:122`, `Items/AuctionHub.lua:154`, `Items/Banker.lua:983`, `Items/PriceExperiments.lua:157`,
`Items/PriceLadder.lua:206`, `Setup.lua:294` (25 close buttons, 22 `UISpecialFrames` lines). **Shared home:**
`ns.windows.New(name, { w, h, title, icon, save, alpha })` in `Windows.lua`, given a real save table (or a proxy with
`__index`). **Saves** about 200. **Risk:** medium: where ten windows sit after a screen change changes (it fixes bug 8).
**Tests:** `Tests/Windows.lua`, `Tests.lua:4106`, `:3303`.

### M18. Hover tooltips from a list of lines: about 150 places

115 copies of `SetScript("OnLeave", function() GameTooltip:Hide() end)`; 34 static one- or two-line tooltips (`ns.Tip`,
`AddLine`, `Show`) in 17 files (MapOverlay x7, Settings x5, Vendor x3, ...); about 19 "heading, then body lines" loops
whose colours drift (heading `1,.82,0`, `1,.82,.25` or white; body `.8`, `.85`, `.9` or `1`): `MapButton.lua:122,338,389`,
`Nav/RouteTracker.lua:454,597`, `Quests/AcceptBar.lua:59`, `Nav/Look.lua:449`, `Items/Banker.lua:1027,1065`,
`Items/Posting.lua:856`, `Nav/MapOverlay.lua:2298,2981`, `Nav/MarkTip.lua:172`, `Quests/RepKill.lua:605`,
`Items/BagIcons.lua:756`, `Gear/SetIcons.lua:171`, `Advisor.lua:685`; and two byte-identical `tip(region, lines)` helpers
(`ButtonsSituations.lua:186`, `ButtonsView.lua:138`). 17 raw `SetOwner` calls skip `ns.Tip` (so no wrap-to-fit):
`Crafting/CraftHint.lua:255,260`, `Nav/MobSpots.lua:314`, ... **Shared home:** `ns.TipOn(region, anchor, linesOrFn, style)`
in Core.lua on `ns.TipLines`. **Saves** 250 or more. **Risk:** low for the static ones; medium for the loops (one
colour standard).

### M19. The step right-click menu, built five times

`Nav/MapOverlay.lua:321` (map pin), `:743` (area), `:2391` (Flow Router row), `Nav/RouteTracker.lua:419` (Flow Tracker row),
`Nav/Nav.lua:7114` (arrow): a title, "Open it", `CustomStepItem`, "Point the arrow here (your waypoint)", `LaterItem`,
`LaterLevelsItem`, "Hide this step", `AddNotHere`. They differ in `FirstItem`, where `AddLineItem` is inserted (by index:
5 on the map, 6 in the Tracker), the Tracker's `questLine.Badge`, and whether `RouteItems` follows. `ServiceSwap.lua:326`
finds "Hide this step" by its text. **Shared home:** `N.StepMenuItems(g, { first, blocked, point, line, badge })` beside
`N.LaterItem`. Also: the "settings for this window" section (`Advisor.lua:830`, `Nav.lua:7130`, `RouteTracker.lua:251`,
`Rotation/Buttons.lua:868`) and "append `RouteItems`" (6 places) as `Menu.WindowSection` and `Menu.Append`.
**Saves** about 95. **Risk:** medium (the order of a menu is visible: choose one on purpose). **Tests:** `Tests.lua:4073`,
`:3898`, `:3921`, `Tests/HideLater.lua`, `Tests/ServiceSwap.lua:87`, `Tests/CustomAdd.lua`.

### M20. Which profession window is open: four readers (bug 10)

`Crafting/CraftHint.lua:28`, `Crafting/Recipes.lua:342` (`R.OpenName`), `Recipes.lua:88,131-135`, `Items/Reagents.lua:37,56-61`.
One `R.OpenName()` returning the profession and rank, in the readers' order; CraftHint keeps only its frame check.
**Saves** about 20. **Risk:** medium. **Tests:** `Tests.lua:1919`, `:24406`.

### M21. Bags plus bank: about 14 places (bug 12)

`SP.BankCount` (`Crafting/SkillPlan.lua:1338`) is the one that asks both the bank Flow saw and `ItemCount(id, true)`.
Added up by hand: `Crafting/HeldMats.lua:409`, `CraftPlan.lua:154`, `Items/KeepAmount.lua:215`, `Items/HaveCount.lua:33`,
`Nav/XpBonuses.lua:117-118`; bank-only in a pcall: `Crafting/Shortfall.lua:200`, `Items/Goals.lua:165`,
`Items/Disposition.lua:1709`, `Items/Crates.lua:144`, `Items/CrateSteps.lua:208`, `Crafting/CraftBank.lua:196`.
**Shared home:** `ns.api.Held(id)` returning bags and bank. **Saves** about 35. **Risk:** low to medium.

### M22. Trainer windows, stock ledgers, "how many can I make", gathering spots

- **Trainer readers:** `Trainer.lua:32` `serviceInfo` (classic and Forever return orders) with three loops
  (`listAvailable:38`, `record:131`, `ReadTier:229`), and `RS.ReadWindow` (`Crafting/RecipeSources.lua:256`) doing it again.
  One `TR.Services()` (bug 11). **Saves** about 30. **Risk:** medium.
- **Stock ledgers:** `CB.Stock` (`Crafting/CraftBank.lua:39`) is a cut-down `SP.Stock` (`SkillPlan.lua:1351`) plus `Claim`;
  `CP.Stages` (`CraftPlan.lua:28`) keeps its own. **Saves** about 20. **Risk:** medium.
- **Makeable from your bags:** `B.CanMake` (`Batch.lua:33`), inline `SkillPlan.lua:446-452`, `CraftHint.lua:96`,
  `X.CanMakeWith` (`Rotation/Actions.lua:629`, bug 13); `H.Can` (`HeldMats.lua:100`) knows vendors, a real variant.
  **Saves** about 15. **Risk:** medium.
- **Gathering spots:** `NB.Spots` (`Crafting/Nearby.lua:104`) and `SkillPlan.lua:1655-1664` list the same nodes (one
  case-insensitive, one exact); node skills twice, the `gatherNode` registry and Mining's `nodes` in `Guides.lua:196`.
  **Saves** about 25. **Risk:** medium.
- **Skill lines walked outside `ns.api`:** `Advisor/Builtins.lua:382-394`, `Nav/Mounts.lua:49` (`find("Riding")`).
- **Profession name lists:** `Compat.lua:403-406`, `Professions.lua:15-19`, `Nav/Services.lua:39`, `ProfChoice.lua:335`
  (`P.GATHER` and `PC.GATHER` differ on Fishing on purpose).

### M23. Map and coordinate helpers (hot in places)

- **Map spot to world point**, each wrapping `N.ToWorld` its own way (58 raw calls in 35 files): `Nav/Rides.lua:98`,
  `Nav/Crossings.lua:378` (divides by 100 first: keep that), `Nav/Dungeons.lua:868` (no pcall), `Nav/Escorts.lua:106`,
  `Hearth.lua:526`, `Export.lua:73`. `N.WorldOf(pt)` returning cont, wx, wy (uses `pt.wx` when there). **Saves** about 40.
- **Nearest spot of a step:** `nearestPoint` (`Nav.lua:869`), inline at `~4953`, `~5507`, `N:NearestSpot` (`~7493`),
  `F.Nearest` (`Nav/NearFirst.lua:55`), `QG.YardsTo` (`Quests/QuestBags.lua:400`, `math.huge` for none),
  `SP.YardsTo` (`Crafting/SkillPlan.lua:1500`), `P:AddGoal` (`Nav/Party.lua:238`). `N.NearestPoint`. **Saves** about 45.
- **Yards between two map spots:** `H.YardsFromYou`, `H.Between` (`Hearth.lua:533,539`), `WG.Yards`
  (`Quests/WhoGives.lua:627`), `MK.Yards` (`Nav/MarkTip.lua:107`). **Saves** about 20.
- **Map id to name**, with different words for none: `N.ZoneNameOf`, `Quests/Projection.lua:231`, `G.Name`
  (`Nav/Gates.lua:105`), `Nav/MapOpen.lua:162`, `Nav/ServiceSwap.lua:185`, `Professions.lua:505`, `QG.MapName`, inline
  `Hearth.lua:694`, `Quests/Repeatables.lua:231`. `ns.api.MapName(map)`; each caller keeps its own `or "..."`. **Saves** 25.
- **Climbing to the zone or continent:** `N.ContinentName` (`Nav.lua:~1861`) and `continentOf` (`Quests/WhereNext.lua:~418`)
  are byte-identical loops; `continentMap` (`Nav.lua:~4747`); `N.ZoneOf` and `PJ.ZoneOf` (`Quests/Projection.lua:215`) differ
  (PJ gives the top map reached; switching would change the XP projection's zone keys). **Saves** about 35.
- **On the world map:** `HP.OnMap` (`Nav/HearthPin.lua:54`) and `QM.OnMap` (`Quests/QuestPlaces.lua:48`) nearly identical;
  `toMap` / `toMapRaw` (`Nav/MapOverlay.lua:65,78`, hot). **Saves** about 35.
- **Point to segment:** `D.PointSeg` (`Nav/Drops.lua:57`) = `MF.SegDist` (`Nav/MapFlights.lua:262`) = `ES.SegDist`
  (`Nav/Escorts.lua:52`, tables); inline in `MS.Nearest`. **Saves** about 15.
- **The player's position:** `DM.XY` (`Nav/DungeonMap.lua:94`) as `ns.api.XY` everywhere (bug 14).

### M24. Two registries for item tooltip lines

`"itemTipPart"` (`Crafting/Shortfall.lua:291`, `Gear/Score.lua:437`, `Items/Auction.lua:1305`, `Items/HaveCount.lua:56`,
`Items/ItemSource.lua:240`) and the older `"itemTip"` (`Gear/SetMarks.lua:123`, `Items/BagIcons.lua:763`,
`Items/SkillBoosters.lua:111`, `Nav/HearthPin.lua:132`, `Quests/Leftovers.lua:454`), adapted by `Items/ItemTip.lua:149-152`
through `IT.ORDER` and `IT.SHORTEN`. Move the old ones over with their order and shortening inline, then delete the
adapter. **Saves** about 15. **Risk:** low if the order is copied exactly. **Tests:** `Tests.lua:18501,18519,14934,27893,16457`.

### M25. Smaller UI copies

- **Labelled tick boxes outside `ns.settings`:** 24 (`Quests/AcceptBar.lua:65`, `Nav/MapOverlay.lua:2097-2224`,
  `Items/Vendor.lua:330,349,369`, `Items/Banker.lua:957`, `ButtonsView.lua:197,207`, `KeepSets.lua:546`, `DungeonWindow.lua:419`,
  `LookSetup.lua:504`, `EditPanes.lua:147`, `Professions.lua:97`, `Share.lua:468`, `Setup.lua:320`). `ns.theme:Check(parent,
  label, tip, get, set)`. **Saves** about 120. Vendor's and Banker's "Auto-cleanup" ticks and their `sortBags` one-liners
  (`Vendor.lua:644`, `Banker.lua:772`) are the same.
- **Dead code:** `Nav/MapOverlay.lua:2096-2175` builds five tick boxes, four hidden and marked `.retired`, the fifth hidden
  at `:2168`; nothing reads `f.modeQuests`, `f.modeOptimal`, `f.profs`, `f.showHidden`, `f.showLines`. About 75 lines to delete.
- **Done in 26.52.33 (`ns.ui.TextArea`).** Multi-line edit box in a scroll frame: `CopyBox.lua:78`, `SettingsShare.lua:304`, `Feedback.lua:148`, `AskClaude.lua:383`
  (the read-only handler twice). `ns.copyBox.EditIn(parent, opts)`. **Saves** about 40.
- **Key label:** `(GetBindingText and GetBindingText(key, "KEY_", true)) or key` in `BindMode.lua:40`, `Settings.lua:591`
  (`S.KeyLabel`), `Nav/DungeonFocus.lua:300`, and inline in BuffButton (2) and Cast (4).
- **Moving and saving by hand** outside `MakeMovable`: `Advisor.lua:332`, `Items/AuctionHub.lua:289`, `MapButton.lua:104`,
  `Nav.lua:6593,6738,7085`, `RouteTracker.lua:277`, `Rotation/Cast.lua:1525` (a `moving` option would cover most).
- **The two dungeon buttons** in `MapButton.lua:114-127` and `:381-394` share OnClick and OnEnter.
- **Custom route leftovers:** `D.ADD_TEXT` (`Nav/Dungeons.lua:2561`) is a literal copy of `N.CustomAddLabel(false, D.ADD_WHAT)`
  (a test keeps them equal; compute it); `Nav/Focus.lua:508` has a fallback for a missing `N.CustomAddItem` that can't happen.
  The family itself (`N.CustomAddLabel`, `CustomAddItem`, `CustomStepItem`, `Nav.lua:5157-5215`) is already one.

---

## Low risk (identical copies)

| Group | Copies | Places |
|---|---|---|
| Test helper `with()` | 60 | every test file (merged, 26.51.33) |
| Dungeon name `plain()` | 6 | **merged, 26.51.35**: `Nav/BossNotes.lua:44`, `DungeonBosses.lua:78`, `DungeonFocus.lua:34`, `DungeonMap.lua:77`, `DungeonTracker.lua:40`, `DungeonVisit.lua:33` |
| Tooltip `unitOf(tt)` | 5 | **merged, 26.51.35**: `QuestMarks.lua:652`, `Quests/DropTip.lua:129`, `Quests/HeldTip.lua:68`, `Quests/RepKill.lua:589`, `Rotation/GroupTip.lua:99` |
| `knows(spell)` = `E.Knows and E:Knows(spell) or false` | 4 (+2 inline) | `Rotation/ButtonPlan.lua:569`, `FightOrder.lua:344`, `Situations.lua:453`, `ButtonPins.lua:359`; inline `Situations.lua:552`, `ClickCheck.lua:451` |
| `button(parent, text, w)` | 5 (+4 at height 20) | **merged, 26.51.38** (the five, and the two height-20 `small`s): `Nav/Party.lua:367`, `Nav/PartyHelp.lua:554`, `NewSpell.lua:102`, `Setup.lua:259`, `AskClaude.lua:301`; height 20: `ButtonsSituations.lua:180`, `EditPanes.lua:81`, `ButtonsView.lua:132`, `Nav/BossNotes.lua:194` |
| `clock(t)` = `date("%H:%M", t)` | 3 (+4 inline) | **merged, 26.51.36** (the three; Escorts' inline ones left): `Quests/WhoGives.lua:45`, `GiverEnds.lua:56`, `WalkerLog.lua:67`; inline `Nav/Escorts.lua:349,384,422,443` |
| `toWorldDefault` | 2 | **merged, 26.51.36**: `Quests/WhoGives.lua:620`, `GiverEnds.lua:57` |
| `questOf(key)` (as `F.QuestOf`) | 5 | `Quests/QuestReview.lua:184`, `Nav/Escorts.lua:232`, `Nav/Dungeons.lua:1698`, inline `Quests/QuestIcons.lua:76`, `Nav/Goals.lua:2124`. **Not** the same: `QI.QuestOf` and `Nav/Party.lua:262` (no pickups), `Nav/XpValue.lua:90` and `Quests/Projection.lua:79` (objective or done only) |
| `QL.Forward` / `F.After` (walk the chain onward) | 2 | `Nav/QuestLine.lua:81`, `Nav/Focus.lua:84`; only the cap differs (30, 20) |
| Quest id from `QUEST_ACCEPTED` | 2 (+5 weaker) | **merged, 26.51.36** (the two; the weaker five left): `H.AcceptedId` (`Hearth.lua:615`), `acceptedId` (`Quests/WalkerLog.lua:611`) |
| NPC id from a GUID | 4 | **merged, 26.51.36** (WhoGives and WalkerLog; QuestData and NewQuests inline, left): `Quests/WhoGives.lua:454` (`WG.NpcIdOf`), `WalkerLog.lua:459`, `QuestData.lua:564`, `NewQuests.lua:177`; **not** `Nav/Places.lua:194` (Creature only) |
| Class rule `join(...)` | 3 | **merged, 26.51.40**: `Classes/Druid/Rotation.lua:285`, `Classes/Paladin/Rotation.lua:399`, `Classes/Others/Rotations.lua:88` |
| `withModifiers(key)` | 3 | `BindMode.lua:46`, `Settings.lua:581`, `NewSpell.lua:67` |
| World-map `canvas()` | 3 | `Nav/HearthPin.lua:70`, `MapOverlay.lua:53`, `Quests/QuestPlaces.lua:29` |
| Auction cut `P.Cut` / `T.Cut` / `D.Cut` | 3 | **merged, 26.51.39**: `Items/Posting.lua:34`, `Trader.lua:47`, `Disposition.lua:953` |
| `money(c)` = `ns.Money(c)` | 3 | **merged, 26.51.39**: `Items/Posting.lua:691`, `PriceChart.lua:186`, `PriceExperiments.lua:28` |
| Table size `count(t)` | 3 | `Nav/Dungeons.lua:84`, `Splash.lua:21`, `Nav/Escorts.lua:318` (= `QD.Count`, `Quests/QuestDump.lua:23`) |
| `safe(v)` = `Safe(v)`, or `v` with no API | 2 | `RollWindow.lua:103`, `UnitFrames.lua:82` |
| Spell or item tooltip for a step | 3 | **merged, 26.52.46**: `BT.Own` (`Rotation/ButtonTip.lua`), for `ExtraButton.lua` and `Display.lua` too |
| `note()` | 2 | `Items/OwnedAuctions.lua:31`, `Posting.lua:535` |
| Flight-master name before the comma `short()` | 2 | `Nav/FlightNet.lua:180`, `Transit.lua:725` (Transit's errors on nil) |
| Rank of a spell id | 2 | `ClickCheck.lua:226` (`rankOf`) = `R.RankOf(subOf(id))` (`Rotation/Ranks.lua:34,67`) |
| Questie "try `.` then `:`" | 3 | `Q:QuestieGet` (`Quests/QuestData.lua:224`), `call` in `Nav/Goals.lua:85`, `Quests/QuestDump.lua:40` |
| `L.Now` / `L.LogNeeds` loop | 2 | `Quests/Leftovers.lua:74-88`, `:388-402` |
| Auctioneer or banker list to points | 2 | `Crafting/CraftPlan.lua:345`, `Items/Posting.lua:1270` |
| Mouse focus read | 2 | `ClickHint.lua:119`, `Nav/MapOpen.lua:476` |
| Prompt frame (background, stripe, text) | 2 (+1) | `Nav/Party.lua:381`, `Nav/PartyHelp.lua:569` (+`Advisor.lua:631`) |
| Straight-line `dist(ax, ay, bx, by)` | 18 (+3 table form) | **merged, 26.51.34**, all but the four hot files (Gates, Nav, Planner, Transit: the performance lane's): `dx*dx` form: `Nav/AreaHop.lua:42`, `Crossings.lua:76`, `FlightStep.lua:60`, `Legs.lua:61`, `MobSpots.lua:38`, `AloftPlan.lua:51`; with a `sqrt` upvalue (hot): `Gates.lua:49`, `Nav.lua:31`, `Planner.lua:48`, `Transit.lua:64`; `^2` form: `FlightNet.lua:32`, `LoginPromise.lua:38`, `MapFlights.lua:48`, `MarkTip.lua:105`, `PartyHelp.lua:515`, `RouteSettle.lua:43`, `RouteWatch.lua:32`, `TaxiMark.lua:28`; tables: `Escorts.lua:46` = `Overlap.lua:47`, `Rides.lua:133`. **Not** the same: `Nav/Dungeons.lua:395`, `Rotation/Actions.lua:241` |
| `canvasScale()` | 2 | `Nav/HearthPin.lua:75`, `Quests/QuestPlaces.lua:34` (`MapOverlay.lua:59` lacks the guard) |
| Skill-up chance by colour | 2 | **merged, 26.51.37**: `Crafting/SkillPlan.lua:382` (`CHANCE`), `Crafting/HeldMats.lua:47` (`H.CHANCE`) |
| Crafts left by colour | 2 | **merged, 26.51.37**: `Crafting/HeldMats.lua:48` (`H.CAP`), `Items/KeepAmount.lua:73` (`K.CRAFTS_LEFT`) |
| Colour words | 2 (+2 variants) | **merged, 26.51.37** (the two; variants left): `Crafting/HeldMats.lua:49` (`H.COLOUR`), `Items/KeepCorner.lua:123` (`KC.DIFF`); variants `CraftAim.lua:103`, `CraftHint.lua:178` |
| Gathering-to-craft pairs | 2 | **merged, 26.51.37**: `Professions.lua:306` (`P.CRAFTS_FOR`), `Crafting/ProfChoice.lua:42` (`PC.CRAFTS_FOR`) |
| Tier levels | 2 | `Professions.lua:439` (`TIER_LEVEL`), `Crafting/SkillPlan.lua:767` (`SP.TIER_LEVEL`) (see bug 9) |
| Level-to-skill curve | 2 (+1) | **merged, 26.51.37** (Builtins; `SP.Pace` left): `Advisor/Builtins.lua:403-411` is `ns.api.ProfessionTarget` (`Rotation/Compat.lua:364`) inline; `SP.Pace` (`SkillPlan.lua:657`) a third with a clamp |
| Item name with the item-source registry first | 2 | `Crafting/CraftHint.lua:112`, `Crafting/SkillPlan.lua:59` (`SP.ItemName`) |
| Sorted ids of a table | 2 (+3 inline) | `Crafting/Shortfall.lua:36`, `SkillPlan.lua:1765`; inline `CraftHint.lua:89,124`, `CraftPlan.lua:36` |
| Object spawn loop | 2 | `Crafting/SkillPlan.lua:124` (`objectPoints`), `:191` (`SP.ObjectPointsOn`) |
| Recipe found by name in the open window | 2 | `Crafting/CraftHint.lua:138` (`H.Select`), `:230` (`H.Craft`) |
| Hover tip `tip(region, lines)` | 2 | `ButtonsSituations.lua:186`, `ButtonsView.lua:138` (merged, 26.51.38) |
| `small(parent, text, w)` (height 20) | 2 | `EditPanes.lua:81`, `ButtonsSituations.lua:180` (merged, 26.51.38) |

---

## Not duplicates (checked, and kept apart on purpose)

- `AH.ParseMoney` and `P.ParseMoney`: one reads a bare number as gold, the other as silver.
- `Q.EscortNote`, `ns.quests.EscortLine`, `WL.AgainLine`: pickup, in the log, after a failure.
- `ES.Lines` (`Nav/Escorts.lua:355-447`) prints all four walking-giver stores side by side; it shrinks by itself once H2 is done.
- `QG.QuestOf` (`Quests/QuestBags.lua:56`) maps an item to a quest; only the name is shared.
- The class data tables (`Classes/ClassData.lua`, `Druid/Data.lua`, `Paladin/Data.lua`) repeat on purpose: each class's own.

---

## Merged in this lane (no behaviour change)

Each is one version and one commit, lint at 0 warnings, and a self-test that pins what the shared helper
answers. Where copies differed, the note says which behaviour was kept.

| Version | What became one | Copies | Lines | Kept behaviour / test |
|---|---|---|---|---|
| 26.51.33 | `ns.tests.With`, the test helper that stands a value in | 60 | about -350 | byte-identical; "tests: with stands a value in and puts it back, even after a failure" |
| 26.51.34 | `ns.api.Dist`, `ns.api.DistPt`, straight-line yards | 17 | about -25 | nine wrote `(dx)^2`, which can differ from `dx*dx` only in the last bit; nil still errors. "api: one straight-line distance" |
| 26.51.35 | `ns.TipUnit` (the unit a tooltip is about), `ns.dungeons.Plain` (a dungeon's name to compare by) | 5 + 6 | about -30 | identical; "tooltips: one reader of the unit ...", "dungeons: one name to compare by" |
| 26.51.36 | `WG.Clock`, `WG.MapToWorld`, `WG.NpcIdOfGuid`; WalkerLog's `acceptedId` is `H.AcceptedId` | 3 + 2 + 2 + 2 | about -20 | identical (with no `GetQuestLogTitle` both give nil); "walker log: the shared small helpers ..." |
| 26.51.37 | `SP.CHANCE`, `K.CRAFTS_LEFT`, `H.COLOUR`, `P.CRAFTS_FOR`; Builtins uses `ns.api.ProfessionTarget` | 2 + 2 + 2 + 2 + 2 | about -15 | tables never written to; "professions: the colour tables are one table each ..." |
| 26.51.38 | `ns.theme.PanelButton`, `ns.TipOnHover` | 7 + 2 | about -40 | height 22, or 20 passed by the two `small`s; every caller passes three arguments. "click: one panel button maker, and one hover tip ..." |
| 26.51.39 | `D.Cut` for Flow Auctions and Flow Trader; `ns.Money` for three wrappers; `B.IdOf` for CrateSteps | 3 + 3 + 2 | about -15 | same 5% fallback; "auctions: one reader of the auction house's cut ..." |
| 26.51.40 | `ns.rotation.JoinRules` for the class rotations | 3 | about -12 | identical; "rotation: one rule list from several, in order" |

In all: about 500 lines fewer (about 150 in add-on code, about 350 in the tests). None of it has run in the
game yet: the self-tests run at the next `/reload`.

---

## Suggested order for the rest (for the maintainer's go-ahead)

Value against risk, the bugs first because they are wrong now, not only repeated:

1. **Bugs 1, 2, 3** (hidden values tested): three one-line fixes, each with a test. Low risk.
2. **M1 and M2**, `ns.AfterCombat(key, fn)` and `ns.Debounce(delay, fn)`: start with the copies that only hold a
   flag; about 30 places. Low risk for those; leave Cast, ExtraButton and BuffButton's key queues for last.
3. **M3**, `ns.Saved(key, fill)`: 40 getters. Medium risk only in name; do it in two or three commits by area.
4. **M17**, `ns.windows.New`: fixes bug 8 (ten windows not put back) and removes about 200 lines.
5. **M18**, `ns.TipOn`: the static tooltips first (low), the heading-and-body loops after a choice of one colour.
6. **Bug 9 and M20 to M22** (professions): the reminder card through `SP.Tier`, one open-profession reader, one
   bags-plus-bank count, one trainer reader. Each changes what a step says in a few cases; take them one at a time.
7. **M4, M14, M15, M16** (items): worth, stacks, bag loops, money text, medians, names. Medium; many files.
8. **M5 to M8** (quests): `LogEntries` with counts, one count parser, one Questie walk, level bands. Medium.
9. **M9 to M13** (buttons and spells): only after the button lanes settle; M13 (`"unitTip"` registry) can go earlier.
10. **H1** (auction rules as data) and **bug 4** (Flow Seller's 5%), together, with the trading notes (`docs/TRADING.md`).
11. **H2** (walking givers): one store, one timing model. The biggest single saving (150 to 250 lines); the saved
    data changes shape, so it wants a migration and a game session to check.
12. **H3, H4** (presses and attributes): one table and one writer. Taint and key binding risk; last of the
    button work.
13. **H5, H6** (walk and hearthstone): with the performance lane, which is in those files now.
14. **H7** (recipes by material): what the sell and keep rules keep changes; last.

Low-risk copies still left (in the table above without "merged"): `knows` (4), `spellName` (2), table `count` (3),
`safe` (2), `withModifiers` (3), `canvas` / `canvasScale` (3 + 2, MapOverlay hot), the step tooltip (2), `note` (2),
`short` (2), the rank of a spell id (2), the Questie call (3), `L.Now` / `L.LogNeeds`, the auctioneer list, the mouse focus
read, the prompt frame, `QL.Forward` / `F.After`, the object spawn loop, the recipe finder, sorted ids, CraftHint's item
name. Each is a few lines; they can go in one more commit any time.

## How to keep it from coming back

- Before adding a helper, grep for its job, not its name: the copies here had the same body under different
  names (`npcOf`, `npcIdOf`, `NpcIdOf`; `small`, `button`).
- Lint already refuses a function defined in two files. A check for a `local function` body that is
  byte-identical in two files (the scan used here: runs of 5 or more identical lines) could join it, as a
  warning first.
