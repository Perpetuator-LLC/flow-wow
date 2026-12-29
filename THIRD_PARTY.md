# Third-party material

Flow is licensed under the GPLv3 (`LICENSE`). This file lists everything in the repository that
was made from someone else's work, with its licence notice. Anything not listed here is Flow's own.

## AllTheThings (MIT)

- **What is used:** which items each dungeon and raid boss can drop, as numbers only: instance id,
  area id, encounter id, creature id, item id. No name, description, comment or code.
- **Where:** `Modules/Nav/BossLootData.lua`, a generated file. Its header records the AllTheThings
  commit it was made from.
- **How it is made:** `tools/flow-boss-loot.ps1 -Att <local checkout>` reads the instance files
  under `.contrib/.db/forever/dungeons & raids/` of a local checkout. The checkout itself is never
  committed here.
- **Source:** https://github.com/ATTWoWAddon/AllTheThings

Licence notice, as the MIT licence requires:

```
MIT License

Copyright (c) 2026 AllTheThings WoW Addon

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## EzWoW Dungeon Route Guide (GPL 3)

- **What is used:** where dungeon bosses stand, as numbers only: creature id, the floor of the game's picture, the spot on it
  and whether it's rough. None of its code, text, pictures, routes or notes.
- **Where:** `Modules/Nav/BossSpotData.lua`, a generated file. Its header records the commit it was made from.
- **How it is made:** `tools/flow-boss-spots.ps1 -Guide <folder> -Commit <sha>` reads the guide's `MinimapData.lua` and
  `DungeonData.lua` as text, from a copy that is never committed here. It turns each boss's place on the guide's drawing into
  a place in the world and that into a place on the game's own picture. How, and how each floor was checked, is at the top of
  the tool. What it adds itself are measurements of the game's files: the ground each picture covers (the game client's map
  table, build 4.4.2, read through wago.tools), where the pictures have a skull painted, and how the guide's drawings lie over
  the game's minimap.
- **Source:** https://github.com/ezwow-addons/EzWoW-DungeonRouteGuide, by ezwow-addons, under the GNU General Public License
  version 3 (`LICENSE` here is the same licence).
- **Its own source, from its data notice:** many of its boss and rare spots were worked out from the spawn positions in
  Classic-DB of the CMaNGOS project (https://github.com/cmangos/classic-db), GNU General Public License version 3.

World of Warcraft content and materials are trademarks and copyrights of Blizzard Entertainment. Neither Flow nor the projects
above are affiliated with Blizzard.

## Not used

Read at runtime only when the player has them installed, never copied here: Questie and QuestieDB.
Never read and never copied: DungeonJournal and other "All Rights Reserved" journal add-ons, the
AtlasLoot forks, Wowhead and the Forever data sites.
