# Where Flow's game data comes from, and what is still typed in

An audit of 13 December 2026 (0.35.959), after "our dungeon levels don't align with what the game shows, can we
data drive this so we are always in sync? What other things can we remove hard codings from?"

Flow has four places to get a fact about the game from, best first:

1. **The game, now**: a function of the client, read behind an existence check and a `pcall`.
2. **The game, earlier**: what Flow read when a window was open or a thing happened, kept in the saved data
   (`Modules/Facts.lua`, `ns.db.places`, `ns.db.prof.tierSeen`, `ns.db.prices`, recorded recipes) and shared between
   players (`Learned\*.lua`, `tools\share-*.ps1`).
3. **Questie, at runtime**, when it's installed. Nothing of Questie's is copied into the repo (CLAUDE.md, Data rules).
4. **A list typed into Flow**: a guess, to be marked as one and corrected by 1 to 3.

A list of kind 4 with nothing above it is what this page is about. "To probe" means the function is known from
other WoW clients and hasn't been seen on Forever: the game's interface code isn't on disk, so a probe and a
diagnostics line come first, and nothing is to be explained from memory of how the game works.

## Done

| What | Was | Now |
|---|---|---|
| Dungeon level ranges (0.35.957) | Not typed in, but guessed: the levels of each dungeon's quests in Questie, widened by its wings' bosses. "Blackrock Depths 1-60". | `Modules/Nav/DungeonLevels.lua`: the game's group finder (`C_LFGList.GetActivityInfoTable`, then `GetLFGDungeonInfo`), else what it listed before (`ns.db.facts.dungeonLevels`), else another player's ("D" lines in `Learned\Facts.lua`), else the guess, said to be one. Diagnostics "dungeon levels"; a difference is a problem. Unconfirmed until a reload: the name match, and which of the game's two pairs its list shows (`DL.PREFER`). |
| Zone level ranges (0.35.959) | `ZL.ZONES` in `Modules/Nav/MapZoneLevels.lua`: 41 zones typed in from Classic's table. | `ZL.Levels`: `C_Map.GetMapLevels` when this client has it and answers (to probe: the diagnostics' "zone levels" says, and lists each difference as a problem), else the list. |
| Spec icons (0.35.982) | Only Paladin and Druid named one in their class data: the other seven classes' upgrade marks were bare coloured squares. | `Modules/SpecIcons.lua`: the game's spec or talent tree icon (`GetSpecializationInfoForClassID`, else `GetTalentTabInfo`; to probe: the diagnostics' "spec icons" says which answered), else the class data's, else a built-in signature-spell icon per class and role (`ns.SPEC_ICON_BUILTIN`), else the role's. |

## The list, most player-visible wrong data first

Each row: where, how much, what the player sees of it, what could replace it, and the risk.

| # | What | Where, how much | The player sees | Could come from | Risk |
|---|---|---|---|---|---|
| 1 | **Riding and mount: level, prices** | `Modules/Nav/Mounts.lua`, `mountRule`: level 40, riding 100 g with the first mount in it, 20 g for another (two players' guides, 26.52.65; it was classic's 20 g + 80 g), 8 races' trainer and vendor names, 5 riding spell ids | "Save for your mount", the "Learn riding" step and its price (says "about" and whose number it is) | Done in 26.52.65 for your own character: the trainer's line is read when its window opens (`MT.ReadTrainer`, `ns.db.mount.riding`) and wins; the diagnostics' "mount" lists what it offered. Unconfirmed until one has been opened: the lesson's name. Left: sharing it (a fact kind `riding` = level and the highest price seen, since each player's has their discount in it), the mount's price at the vendor (`ns.db.prices` at `MERCHANT_SHOW` already records it). NPC names: `ns.db.places` roles and Questie titles | Low. Only replaces an estimate once seen; shared, it's right for everyone before they get there |
| 2 | **Class trainer spells of the seven guessed classes** | `Classes/ClassSpells.lua` 16-188 (about 160 rows), `Classes/Druid/Spells.lua`, `Classes/Paladin/Spells.lua` | "Get X (level N, class trainer)", `train:class` steps | Already corrected by facts (`spells`, `first`, `lacks`), but `Learned\Facts.lua` is empty: nobody has shared. Rows with `quest` or `note` are never corrected. Next: share the maintainer's own characters' facts; let `first` correct `note` rows too | Low. The work is sharing, not code |
| 3 | **Zone fishing skill and catches** | `MapZoneLevels.lua` (41 zones' fishing skill), `MapZoneFish.lua` (about 40 zones, 2-8 catches each with a share) | The zone card's "Fishing 130 (205)", the Ctrl list | Learned: your own catches by zone are already seen at loot (`Guides.lua` learns drop rates); a fact kind `fish` = zone, item, count. The skill needed (the least that catches anything; `ZL.CLEAN` is from where nothing gets away, 26.52.60): "to probe" (the fishing skill line's modifier, or the "fish got away" message per zone) | Medium: many catches are needed before a share means anything; keep the typed list as the start |
| 4 | **Profession tiers: level, skill, price, books and quests** | `Modules/Crafting/SkillPlan.lua` 763-816: `TIER_LEVEL`, `TIER_COST`, `TIER_BOOK`, `TIER_QUEST` | "Train Journeyman X" with its price; has sent a player who couldn't pay (0.35.176) | Already read at the trainer (`ns.db.prof.tierSeen`) but kept per account only. Make it a shared fact (`T` lines) so the first visit isn't a guess. Books: the vendor's price is in `ns.db.prices` | Low |
| 5 | **Profession guides: recipes, skill colours, materials** | `Modules/Crafting/Guides.lua` 157-299 (5 professions, about 50 steps), `GuidesCrafting.lua` 114-297 (5 more, about 90) | The crafting plan's steps | Recorded recipes win when seen (`ns.db.crafting`, `Learned\Recipes.lua`: 1688 shared). Left typed: the levelling path and the learn levels. A trainer's list is read since 0.35.952 (`RS.ListState`): the learn level can come from it | Medium: the path is a choice, not a fact; only its numbers can be data |
| 6 | **Vendor prices** | `Guides.lua` 109-148, `GuidesCrafting.lua` 41-71: about 70 items with a price in copper | Step costs, "buy 5 thread" | `ns.db.prices` already wins once you've seen the vendor. Share it (a fact kind `price` = item, copper; reputation discounts make it "highest seen") | Low |
| 7 | **Gather nodes, their skill and object ids** | `Modules/Crafting/Nearby.lua` 27-67 (41 nodes), `Guides.lua` 41-89, `Places.lua` 87-93 | "Nearby: Iron Deposit x3", "+skill", gather steps | The skill a node asks: the game's red tooltip line when you can't ("Requires Mining 125"), learned at hover (to probe: tooltip text on Forever). Object ids: Questie by name at runtime, as now | Medium: tooltip scanning needs care with taint (read Flow's own tooltip only) |
| 8 | **Inns and capitals** | `Modules/Hearth.lua` 26-57 (23 innkeepers), `Modules/Nav/Gates.lua` 53-58 (6 walled cities) | "Set hearthstone" step, city tips | Innkeepers: `ns.db.places` role "innkeeper" (learned at `CONFIRM_BINDER`) and Questie's NPC flags (`Services.lua` already reads them): the typed list becomes the fallback. Cities: `C_Map.GetMapInfo(id).mapType` (to probe whether Forever marks cities) | Low for inns; cities are 6 rows and stable |
| 9 | **Crossings and their words** | `Modules/Nav/Crossings.lua` 47-72 (6 zeppelins and boats, one ride time), `Dungeons.lua` 1766-1782 (`D.TravelHint`: 6 sentences naming them again) | "Zeppelin to Undercity", the hint on another continent | Ends are already learned (`ns.db.nav.crossingEnds`). `D.TravelHint` should be built from the `crossing` registry instead of its own sentences (the unified travel plan covers this). Ride times: learn them like flight times | Low; wait for the travel plan |
| 10 | **Boss lists, wings and loot** | `Modules/Nav/BossLootData.lua` (32 instances, 295 bosses, 1363 drops: the approved AllTheThings exception), `Dungeons.lua` 55-74 (`D.WINGS`: 3 dungeons, about 60 boss ids), `BossNotesData.lua` (119 notes, Flow's own words) | Flow Dungeon Map's list, wing runs | The Dungeon Journal named 0 of 154 on Forever (diagnostics, 13 Dec), so not the game. Learned kills and drops (`ns.db.dungeonBosses`) aren't shared yet: share them (proposed in 0.35.819's notes). Wings: the group finder's parts (see "dungeon levels" after a reload) may name them | Medium. Sharing learned boss order and drops is the maintainer's call |
| 10b | **Boss spots** | `Modules/Nav/BossSpotData.lua` (193 bosses, 221 spots on 19 dungeons' pictures: the approved EzWoW Dungeon Route Guide exception, 26.53.47) | Flow Dungeon Map's skulls and circles | The game gives no position inside a dungeon, and Questie has none for them: nothing to learn it from today | Low: the spots don't change; a new picture needs a new fit |
| 11 | Quest XP curve and the cut below your level | `Modules/Nav/XpValue.lua` 20-37 | "XP: about N", Most-XP order | `GetQuestLogRewardXP` first already. The cut (`DECAY`): learn it from the XP a hand-in really gave against the log's number | Low, small gain |
| 12 | Weapon masters, weapon skill price | `Modules/Gear/WeaponSkills.lua` 17-33 (8 NPCs, 10 s) | "Learn Swords (weapon master)" | The trainer's list, read like a class trainer's (fact kind) | Low |
| 13 | Class proficiencies | `Modules/Gear/Score.lua` 221-231, class data | "can't use" marks | `IsPlayerSpell` on the skill spells already; armour: `C_Item.IsEquippableItem`/the red tooltip line (to probe) | Low |
| 14 | Auction cut and deposit | `Disposition.lua` 926, `Vendor.lua` 53, `Ledger.lua` 303/328, `Trader.lua` 45, `Posting.lua` 32: five copies of 0.05, 0.2, 0.3 | Sell or auction, resale gain | `L.Cut` from sale letters and `CalculateItemDeposit` already exist: every copy should ask `ns.ledger` | Low: a tidy-up |
| 15 | Aura and bandage durations | `Compat.lua` 163, 575; `BuffItems.lua` 879-1037 | Rebuff timing when auras are hidden | The game's aura when readable (already); else learn from your own cast-to-fade times | Medium (secret values) |
| 16 | Continent names, 4 copies | `Crossings.lua` 43, `Dungeons.lua` 1762, `WhereNext.lua` 384, `MapTiles.lua` 21 | "steps wait in Kalimdor" | `N.ContinentName` (reads `C_Map`) is already there | None: a tidy-up |
| 17 | Talent builds, rotations, spell roles, stat weights | `Classes/**`, `Rotation/SpellRoles.lua`, `ButtonPlan.lua` | The key's suggestions | Not data the game has: Flow's own advice. Stay typed; `Learned\CombatLog.lua` already tunes them | n/a |
| 18 | Quest colour bands, minimap yards per zoom, run and ghost speed | `QuestLevels.lua` 38, `MinimapPin.lua` 10, `Nav.lua` | Colours, pins, times | `GetQuestDifficultyColor` (to probe), `GetUnitSpeed` (already) | Low, small gain |

Nothing typed in: flight paths and their joins (`FlightNet.lua`, all from flight maps you open), gates between
zones (learned), NPC spots (learned, Questie), quest data (Questie), `DungeonPlan.lua` and `DungeonMap.lua`.

## Recommended order

1. Read the two new sections after a reload ("dungeon levels", "zone levels") and settle what's unconfirmed.
2. Share what is already learned: run `tools\share-facts.ps1` on the maintainer's own saved data. `Learned\Facts.lua`
   is empty, so every correction Flow knows how to make (rows 2 and 4) reaches nobody.
3. Row 1 (riding and mount) and row 4 (profession tiers) as shared facts: both have sent players to a trainer
   with the wrong expectation, both are a trainer line Flow already reads.
4. Row 6 (vendor prices shared) and row 14, row 16 (one source for a number that has five copies).
5. Row 8 (inns from places and Questie), row 9 with the unified travel plan.
6. Rows 3, 7, 10: each needs a decision first (what counts as enough catches; tooltip reading; sharing boss data).

## To probe on Forever

`C_Map.GetMapLevels` (zone levels: in the diagnostics since 0.35.959), `C_LFGList.GetActivityInfoTable` fields
and `GetLFGDungeonInfo` (dungeon levels: since 0.35.957), `GetQuestDifficultyColor`, `C_Map.GetMapInfo().mapType`
for cities, the tooltip's "Requires <skill> N" line on a node, `GetTrainerServiceInfo` at a riding trainer and a
weapon master, `EJ_*` (there, but it names none of the 154 encounters asked for).
