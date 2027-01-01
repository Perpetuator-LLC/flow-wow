# Share your Flow places

Flow learns where things are as you play: every NPC you talk to (vendors and whether they
repair, trainers, flight masters, innkeepers, bankers, auctioneers, quest givers) and every
mailbox you open. It remembers them for all your characters, and uses them for your route and
for "Nearest repair / vendor / flight master..." (right-click the arrow).

You can share what your Flow has learned with every Flow player. It's **opt in**, and only goes
out when you send it.

## What's shared

NPCs only:
- their name and NPC ID;
- where they stand (map and coordinates);
- what they do (vendor, repair, trainer, flight master, innkeeper, banker, auctioneer, quest giver);
- which faction used them (so a Horde vendor is never offered to an Alliance player).

Plus where mailboxes are. **Nothing about you**: no character names, realm, account or play
times.

Since 0.35.220 the same command also lists the **game facts** your Flow has learned:
- what class trainers teach: the class, the spell, its rank, the level it asks and its price;
- spells Flow's own class lists expected that no trainer had (Cure Poison at 14, for one);
- where a quest's objective was done, or the quest handed in, for quests the quest data has no
  place for: the quest's number and a map spot;
- what a creature's kill does to a faction's reputation (0.35.841): the creature's NPC number and
  name, the faction and the amount (a loss below 0), marked when it was seen with a reputation
  bonus; and creatures seen to give none in several kills.
- where a quest giver who walks a path (a caravan, a patrol) offered a quest, and where their
  greeting had none of it on offer (0.35.867): the quest's number, the NPC number and a map spot.
  Flow then puts that quest's Accept step where the giver gives it, for every player.
- the strongest enemy that attacked an escort (0.35.869): the quest's number, its level and its name, so the
  escort waits until players are strong enough.
- how long a group that walks a path back and forth (a caravan) takes to come round, and from one end to the
  other (26.51.7): the NPC number and the two times in seconds, so the step can say when they're next at its end.
  Not when you saw them: those clock times stay with you.
- a dungeon's levels as the game's group finder lists them (0.35.957): the area's number, the wing, the lowest and
  highest level, so a dungeon the game doesn't list for you still has the game's levels.
- where a quest's thing was picked up inside a dungeon (26.52.120): the quest's number, which of its objectives, the
  game's name for the place ("Gallery of Treasures"), the boss beaten before it and what it lay in, so every player's
  Flow can say where to look. The game gives no position inside, so there's none in it.
- a quest an NPC offered although the quest data puts another one before it (26.52.87): the two quest numbers, so
  no player's Flow keeps it back for that one.
- a quest that starts an escort or a fight as soon as it's accepted, seen when someone in your group started one
  (26.53.31): the quest's number, so no player's Flow accepts it for them.
- the attackers' waves in a quest that starts at once (26.53.232): the quest's number, how many came in each wave and how many seconds
  apart, their levels and the name of one, and how soon the thing it has you use (a cannon) could be used again, so every
  player's Flow can say what's coming before they accept.
- who sells a recipe, and the spices, books and tools Flow's guides buy (26.53.11): the item's number, the vendor's NPC number
  and name, the map spot, the price and which side can buy there, so a "Buy Recipe" step has a place for every player.
- recipes a profession trainer's whole list didn't have (0.35.1049): the profession, the recipe and the skill the
  list was read at, so no player is sent to a trainer to ask about a recipe it doesn't teach.

These are facts about the game, the same for every player. Again nothing about you. `/flow facts`
shows what your Flow has learned.

Since 0.35.926 your **recipe book** goes too, once you share: every recipe your Flow saw whole in a
profession window (your own, or one another player linked in chat), with the item it makes and its
materials (item numbers and how many). Not when you saw it or whose window it was. Flow comes with
the book everyone shared (`Learned\Recipes.lua`), so a recipe whose materials your Flow couldn't
read takes them from there.

## How

1. In game: `/flow places share`, then `/reload`. The game saves the list when you reload.
   `/flow places` shows how much Flow has learned and whether you're sharing.
2. Send it to Flow. Either:
   - **with Claude:** ask your Claude session "share my Flow places". It follows CLAUDE.md: it runs
     the script and opens a pull request for you; or
   - **by hand:** in your Flow folder run
     `powershell -ExecutionPolicy Bypass -File tools\share-places.ps1` and
     `powershell -ExecutionPolicy Bypass -File tools\share-facts.ps1` and
     `powershell -ExecutionPolicy Bypass -File tools\share-recipes.ps1`, then commit
     `Learned\Places.lua`, `Learned\Facts.lua` and `Learned\Recipes.lua` on a branch and open a pull request (see CONTRIBUTING.md). Data-only pull
     requests need no version bump or CHANGELOG entry.
   - **no Git?** Send your `WTF\Account\<name>\SavedVariables\Flow.lua` to the maintainer, who runs
     `tools\share-places.ps1 -From <that file>` (and `share-facts.ps1`, `share-recipes.ps1`). The scripts read only the shared list and the recipe book from it.
3. Once it's merged, every Flow player gets those spots with the next update.

`/flow places share off` takes the list out of your saved data again (at your next reload).

## How Flow uses shared spots

- Your own visits always come first. A shared spot is used only for an NPC you haven't talked to
  yourself.
- Only spots your faction can use.
- "Nearest ..." says when the one it picked was found by another Flow player.

## For the maintainer

`tools\share-places.ps1` merges a player's list into `Learned\Places.lua`, the file that ships
with Flow:
- new NPCs are added;
- known ones only gain roles, factions or an NPC ID; where they stand stays as first shared, so it
  doesn't flip between players;
- every field is checked (names can't contain quotes or control characters; coordinates are
  between 0 and 1), and the output is sorted, so the same data always gives the same file.

`-DryRun` shows what would change without writing anything.
