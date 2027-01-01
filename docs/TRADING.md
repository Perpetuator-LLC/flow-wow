# Trading on the auction house: what we know, and the experiments

Notes from working out how Flow should help a player make gold on WoW: Forever, and the
experiments running to test it. Keep this up to date as results come in: it's the memory
between sessions. (Started 2026-12-02.)

## Where the numbers come from

- **Flow's own reads** (best: your realm and faction). Every whole read of the auction house
  keeps the cheapest price per item (`ns.db.ah` prices: `h` every visit, `f` whole reads only)
  and, since 0.35.667, how many were listed and in how many auctions (`qty`, `auctions`, and the
  read before). In game: Flow Prices (Alt + click an item) and the Ctrl tooltip.
  Since 0.35.930 the two lists are saved packed, one string each (`hs`, `fs`: "at,price,at,price"),
  because reading a million separate numbers made opening the auction house freeze for 190 ms. In the
  game nothing changes: `e.h` / `e.f` unpack on first use (`AH.SERIES`, a metatable set at load), and
  `AH.PackAll` packs them again at logout. A script reading `FlowPrices.lua` must split `hs`/`fs`.
  Checked on disk, 12 Dec 2026: the file saved at 18:13 holds 7748 `hs` and 7706 `fs` strings and no `h`/`f`
  table (7.96 MB; the file before it, 11 Dec, 9.37 MB, all tables). The 183 ms read that session was that
  older file's last. The packed file's own read time isn't measured yet ("--- loading", "history loaded in").
- **Public prices** (TradeSkillMaster's free data, all US Forever realms): `tools\save-prices.ps1`
  saves a day's files to `..\flow-market-data\<date>\`. The region file has `avgSalePrice`,
  `saleRate` and `soldPerDay` (real sales), the per-ruleset files `minBuyout` and `marketValue`.
  They differ from your realm's reads (a Hi-Explosive Bomb: 29.5s cheapest in the Normal file,
  12s on your realm), so use them for volume and history, Flow's reads for prices.
- **Vendors**: Wowhead's Forever pages list what each NPC sells, at what price and whether stock
  is limited (`/forever/npc=<id>`, the `sells` list; a zone's NPCs from `/forever/zone=<id>`, with
  their tags). Read through the in-app browser (plain downloads get a page without the data).
  Flow also notes every vendor price you see in game (`ns.db.prices`).
- **Your own trades**: the ledger (`Modules/Items/Ledger.lua`): Flow Trader's buys, every
  auction letter (sold, won, back unsold), every post. `/flow trades`, the Ctrl tooltip,
  Flow Prices' bottom section.
- **Each post with its market** (0.35.919, `Modules/Items/PostLog.lua`, `/flow posts`, the
  diagnostics' "posts"): the book beside it (this visit's search or the last whole read: cheapest,
  p10, p25, median, deep price, units listed, units under ours), how old Flow's price was, the house,
  who posted it, when the game's "A buyer has been found" line came (time to sell, not the mailbox's
  time) and what the letters brought (merged letters split back to posts). 1,000 kept per character.
- **The book per read** (0.35.919, `Modules/Items/AuctionBook.lua`, `/flow book <item>`): for items
  in your bags, posted in the last 30 days or watched, each whole read keeps units, auctions, the
  cheapest and how many at it, the price at 5/10/25/50% of the units, the mean, the dearest and the
  deep price (the first price with max(5, 3% of units) under it); your own listings left out. Kept
  30 reads per item, per house, in FlowPrices (`b`; the cheapest 12 levels of the last look in `lv`).
- **Which house**: prices are kept per realm and house since 0.35.919: a neutral town's house
  (Booty Bay, Gadgetzan, Everlook) goes under `<realm>-Neutral`. The log says at each visit which
  house it was and why (the auctioneer's faction, the map). Reads from before that are mixed in.
  Both are shown side by side since 26.53.111 ("Two houses' prices side by side", below).
- **What sells here** (0.35.923, `Modules/Items/Market.lua`, `/flow market`, the diagnostics' "market"):
  each look at a followed item (a whole read or a search) against the one before at that house, 2 minutes
  to 12 hours apart: the units fewer at each of the earlier look's cheapest 12 prices are "gone" (bought or
  taken down; a cheaper relist counts as gone too). Kept as units and seconds, 30 comparisons an item, in
  Flow's own data (`ns.db.ah.mkt`), with the rate over looks under 15 minutes apart (nearly all
  bought). While the house is open Flow looks up what you have for sale and what you hold again every 5
  minutes (`M.EVERY`, at most 15 items, not within a minute of a search of your own).
- **Sellers at the cheapest** (0.35.923): at each whole read, how many sellers list at the cheapest price
  and within 5% of it: a count, never a name.
- **How soon we're undercut** (0.35.923): a post that went up with nothing under it gets `cut` (seconds
  until a look first showed someone else's units under its price) or `ok` (the last look that still had
  it in front).
- **What farming brings in** (0.35.932, `Modules/Items/FarmLog.lua`, `/flow farming`, the diagnostics'
  "farming"): per day and zone, per character, 30 days: item counts by source (kills, skinning, herbs,
  mining, fishing, chests, other), looted coin, and seconds out (not resting, on a flight or dead, and
  moved, fought or looted in the last 5 minutes; counted every 30 s). Priced when shown, not when kept: the
  book's 25% price, else the cheapest, less the cut; a vendor's when more, and for grey and bind-on-pickup
  things. Source rules: a herb or ore is its profession's (`itemSource`); a corpse's first loot window is
  the kill, its second (or one just after a gathering profession's cast) is skinning; an object is a chest;
  a box opened from the bags is left out. The log's "loot window on a ..." lines say what the game gave
  as the source, to check these rules against.
  From 26.53.16 the item's own class decides too (`F.Is`, `F.Source`): gear, cloth and food off a corpse are the kill's however
  often it's opened, and a herb with no `itemSource` (Fadeleaf, Wintersbite, Firebloom, Grave Moss) is herbs, not a chest's. Days kept before are
  read by the same rule (`F.Reread`). Time is kept by source as well (`a` in a day's cell, `F.Did`): from the end of one thing (a kill,
  a corpse, a skin, a plant, a vein, a catch) to the end of the next, at most 5 minutes, and none across a shop, flight, town or absence.
- **A plan for gold** (26.53.53, `Modules/Items/GoldPlan.lua`, Flow Auctions' Gold view, `/flow gold` anywhere, the diagnostics' "gold plan"): the target
  (riding), sold auctions in the mail, what to list, what's still up, the farm. The farm is the best measured one you can do alone; a dungeon never is,
  and is named in the tooltip when it brought more. The hours are given twice: if all that's listed and up sells, and if nothing does.
  *An owned auction's price* (read 28 Dec, 34 of ours against their posts): each while it's up, the whole auction's once it's sold.
- **Mobs by what they drop** (26.53.53, `Modules/Items/MobDrops.lua`): Elemental Earth, 1.17g on 28 Dec with 998 up and 277 gone in 5.4 hours, came from
  mobs no list of ours named. A mob looted 10 times alone is ranked like a skinned one (under 30 a hint). Below that it's "worth a try", with the price and
  no gold an hour. Looked at: things followed at the house (`ns.db.ah.mkt`), 6 or more gone an hour, worth at least half your best hour if one kill in ten gave
  one. About 40 kinds of mob drop Elemental Earth, so "many kinds means a world drop" alone would hide it: the quest data's chance, asked as the game runs, only
  says whether it's 2 in 100 or better (`DC.Judge`), and is never shown, kept or counted with. With no chance there, the kinds and zones decide, so a real drop
  of many mobs that no quest wants can be missed.
- **What makes the most gold an hour** (26.53.16, `Modules/Items/GoldHour.lua`, under that plan, `/flow farming`, the end of the
  diagnostics' "farming"): three lists. *Zones*: 7 days, 30 minutes or more, luck left out, under 2 hours a hint. *Kill and loot*: a corpse's
  loot and skin from the drop log over the kill's own time from `KillCost.lua` (fight, afterwards, walk); it assumes there's always a next one,
  and leaves out coin, grey things and gear, which the drop log doesn't keep. *Herbs and ore*: price and places only, until you've been timed at it.
  Luck is one rule (`F.Luck`): came fewer than 3 times, not gathered, and one is worth a tenth of an hour's take or more. Slow: fewer
  go in an hour than you'd bring (for a plant, fewer than 20).
- **The Market view** (0.35.940, `Market.lua` `M.Gather` / `M.Row` / `M.Cells` / `M.Tip`, a page of Flow
  Auctions): one row an item from all of the above (seen twice at this house, posted in 30 days, or farmed
  in 7 with a price here). Price: the last book's 25% price, else the cheapest. Gone an hour: the rate
  between looks at most 15 minutes apart when there is one, else over all looks. Gold an hour = that rate
  times the price after the cut: the whole market's take, shared by every seller, so a ceiling, not what we
  would earn; the list is sorted by it. Farming an hour: this item alone in its best zone (`F.BestOf`).
  The diagnostics' "market" section ends with the view's first ten rows.

## What we've learned

- **Skinning one good beast beats every zone and dungeon so far** (one level 40 druid, Skinning 247, Herbalism 210; 7 days to 28 Dec 2026, today's listings less 5%).
  Highland Fleshstalkers in Arathi: 57 s a kill (41 s fighting, looting and healing, 16 s walking), 2.8s of skin and 3s of loot, so **3.7g an hour**
  while there's a next one (83 skinned). Zones with luck left out: Shadowfang Keep 2.4g (0.6 h, a hint), Arathi 2.3g (4.6 h), Scarlet Monastery 2.0g (2.8 h),
  Stranglethorn 2.0g (1.4 h, a hint), Alterac 1.6g (1.2 h, a hint). So the dungeons brought about what Arathi did, no more.
- **Luck made the dungeons look best.** With everything counted Alterac was 9.4g an hour (one ring, 7.5g) and Scarlet Monastery 3.5g (one necklace, 1.43g).
- **Dear herbs nobody here has tried**: Wintersbite 16s each after the cut (Herbalism 195, 34 places, all in Alterac), Firebloom 9.5s (205: Tanaris, Searing
  Gorge, Blasted Lands, Badlands), Grave Moss 6.1s (120: Duskwood, Desolace, Wetlands), Purple Lotus 5.7s (210), against Goldthorn 3.1s, Khadgar's Whisker 1.8s and Fadeleaf 1.7s, which were picked.
  These are listings, and nobody has followed how fast they sell. The test: an hour in Alterac, where Goldthorn, Khadgar's Whisker and Fadeleaf grow too.
- **Gathering pays, speculation lost.** By 2026-12-02: your own cloth, leather and herbs sold
  for +2.35g over vendoring them. Flow Trader's resale buys were behind (Eggscilloscope
  Prototype bought at 70s each when the market said 11g, then the market fell to 2g).
- **Vendor gear is a trap.** Rusted Chain Boots and Round Bucklers had listings walking down
  from 94s to 7s; Flow Trader read the tall ones as the usual price and bought to resell. A
  buyer walks to any armour vendor instead. Flow now caps plain (white/grey) vendor armour and
  weapons at 1.5x the vendor's price, in Flow Auctions and Flow Trader (0.35.665).
- **Vendor goods sell above vendor, by how rare they are.** Thunder Bluff's 35 vendors (354
  items) against 13 days of prices:
  - plentiful goods (dyes, spices, thread, flux): 0.9 to 1.5x the vendor price, steady volume;
  - recipes, patterns and limited stock: 2 to 5x (Strong Fishing Pole 9s, 44-65s; Formula:
    Enchant 2H Weapon - Lesser Intellect 5.26s, ~19s; Pattern: Mystic Medium Armor Kit 4.76s,
    ~9.9s);
  - many vendor goods sell for *less* than a vendor charges (vials, Mild Spices, Nightcrawlers,
    food and water): never buy those to resell.
- **Green gear's cheapest listing sits at about its vendor price.** Four random-suffix greens
  vendored on 2026-12-11 (Pathfinder Vest, Spiked Chain Shield and Shoulder Pads, Pagan Mitts) had
  three weeks of whole reads at 1.0-1.6x their vendor price (the mitts up to 2.2x; one day's spike
  apart): at the cheapest, the auction house would have paid about 5s more for the four, before any
  deposit lost. Flow's
  vendor-or-auction rule for gear, recipes and other tradeable leftovers (`D.WorthAuction`) asks for
  about 2.4x the vendor price (what's left after the cut and a 30% fee at least twice the vendor
  price, and 1s more); trade goods go to the auction house unless they fail Flow Auctions' own rule (26.51.2, below). Its price is the cheapest of the
  item ID, **any suffix**: "of Intellect" can't be priced on its own yet. Since 0.35.917 the reason
  says the numbers (`D.AuctionNeed` gives the rule and its words one threshold): "Vendor 25.2s. Cheapest
  listing 28s (any suffix, seen 1 day ago). Flow auctions it from about 61s."
- **Bind-on-equip greens now go to the auction house when it pays** (0.35.1015, `Modules/Items/BoeList.lua`). "Almost
  all my green items that are BoE are just getting vendored, and sometimes they sell for 2 or 3 times the price."
  They went because `D.WorthAuction` (the unneededGear rule) wanted about 2.4x the vendor price. A tradeable green
  or better that no role wants is now kept for the auction house when the cheapest listing, after the cut and the
  deposit counted as lost (20% of the vendor price for 24 h: Bristlebark Boots 1.59s on 7.95s), leaves 1.5x the
  vendor price and a silver more: about 1.8x at the cheapest. Its own mark (green "BoE") and a "list it" reason
  with the numbers. Still the cheapest of any suffix; still disenchanted first by an enchanter; still vendored
  once it came back unsold until the deposits ate the gain (`P.GaveUp`). Watch: the four greens of 11 Dec sat at
  1.0-1.6x, so many will still be vendored, and the ones listed will show whether 1.8x sells.
- **Crowded markets don't move.** Thousands of Hi-Explosive Bombs listed: no room to play.
- **The house's cut goes by the house: 5% at your own side's, 15% at a neutral one** (corrected 30 Dec 2026, 26.53.73). This
  line said "about 15%, not 5%" from 13 of 14 letters of 29 Nov (0.35.524). Of the 113 sale letters in the save of 30 Dec, 95 show
  5%, 13 a little less (sales of a few copper, rounded) and 5 show 15%: those five are the only ones of posts at a neutral house. So November's were
  probably a neutral house's too; which house they came from wasn't kept, so that isn't known. Every rule reads the
  cut of the house you're at (`HF.Cut`, by `D.Cut`), away from one your own side's. More: "Two houses, two sets of fees", below.
- **The post log before 26.51.44 holds test pairs**: from 13 Dec each reload's self-tests added "Linen Cloth x20 at 15c"
  (Flow) and "Bent Spoon x1 at 2g" (the game's window) to the real log. 26.51.44 takes those pairs out once
  (`PL.DropTestPairs`); a reading of older diagnostics should leave them out by hand.
- **Limited stock means limited stock.** Sewa Mistrunner had no Strong Fishing Pole on
  2026-12-02 (sold out; it restocks on a timer nobody's measured).
- **Merchant's Favor and Craftsman's Writs** (Forever's own): Waylaid Crates pay Favor
  (Apprentice 5/10, Journeyman 10/20 white/green, sometimes doubled); writs pay reputation, not
  Favor. Favor buys recipes (30-45), bags, later a mount; it isn't tradeable. Blizzard said on
  2026-11-19 they're looking at changing it. (Since the 8 Dec 2026 hotfixes, writs pay more reputation and two one-time
  quests pay Favor too: "Research: gold on Forever (2026-12)" below.)

## Two houses, two sets of fees (30 Dec 2026, 26.53.73)

"As I went to post it, I couldn't tell how much gold I was going to use in fees for each thing." 29 Dec 23:24, Booty Bay, 26
auctions, the first at a neutral house. From the player's save of 30 Dec 00:48 (the ledger's letters, the post log's quotes):

| | Your own side's (Horde) | Neutral (Booty Bay) |
|---|---|---|
| Cut | 5% (95 of 113 letters) | 15% (5 of 5 letters) |
| Deposit quoted, 8 h | 20% of a vendor's price | 100% (1 post) |
| Deposit quoted, 24 h | 60% | 300% (25 posts) |
| Back with a sale, single items | the whole quote | the whole quote (1 letter: Red Woolen Bag, 21s) |
| Back with a sale, things that stack | the whole quote | **a fifth of the quote** (4 letters) |

- All 26 together: 7.49g of deposits quoted for asks of 33.8g. 12 Thick Leather: asked 58.7s, deposit quoted 1.08g, 21.6s back when they sold.
- **Is the quote wrong for things that stack, or is four fifths kept even when they sell?** Answered on 31 Dec: the quote is wrong ("Whose house is Kresky's", below). The letters brought back 60% of a vendor's price
  (Kingsblood x35 6.3s of 31.5s, Medium Leather x40 12s of 60s, Fadeleaf x7 5.25s of 26.25s, Thick Leather x12 21.6s of 108s), which is what the
  Horde's house asks for 24 h. The purse can't say for that evening: it fell 1.17g in 22 minutes with 8 quests handed in meanwhile. So each post
  now keeps your gold before and after (`PS.PaidOf`, `p.m0`, `p.m1`, `p.paid`; anything else that moved your gold leaves it "not known", with why).
  Read "deposit ... quoted, ... paid" under "--- posts". Two clean ones at a house decide it from then on (`HF.Paid`); until
  then the whole quote counted as the cost, and a stack's sale as bringing back a fifth. (Since 26.53.173 a fifth is the guess for both, as measured.)
- **What that evening had thrown off.** Flow Trader: its deposit was the middle of the last 20 posts, all neutral ones, so 200% of
  a vendor's price (as high as it went) for the Horde's house too, and it passed over deals. Learned prices: the last deposit of
  each thing posted there counted at home (`LN.Visit`). Bag marks weren't: they used a fixed fifth, and the cut's middle of 20 letters was still 5%.
  15 items' records held the neutral house's deposit and gain, which would have had Flow give them up at home once they came back.
- **Now one file answers for a house** (`Modules/Items/HouseFees.lua`), learned from that house's own posts and letters; what came back unsold and an item's record are kept by house too.
- **24 hours cost three fifths at home, not the fifth every rule reckoned with.** With Auto, a thing goes up for 24 h only when it
  pays by the rule with that deposit; between about 1.4 and 1.8 times a vendor's price it goes up for 8 h instead.
- **What pays at home and not at the neutral house** keeps its auction-house mark there and isn't put up ("7 left for your own
  auction house: worth posting there, not here"). At the neutral house a single thing must bring about 2.5 times a vendor's price for 8 h; one that
  stacks about 1.5 times (1.4 at home), now that a fifth of the quote is known to be its whole deposit (26.53.173).
- **Each house lists only its own auctions**: not to be seen from the other. The letters reach any mailbox (those of 00:36 were read far from Booty Bay).
- **Booty Bay's two auctioneers are one house** (31 Dec 2026, 26.53.110). O'reely and Graves stand a few steps apart. Whole reads 33 minutes apart:

  | | O'reely, 11:55 | Graves, 12:28 | Horde |
  |---|---|---|---|
  | Listings / items | 35,496 / 4,665 | 36,502 / 4,656 | |
  | Boar Ribs | 1.80s | 1.80s | |
  | Wild Hog Shank | 102 at 50c | 102 at 50c | |
  | Ashwood Seed | 30s | 30s | 3.98s |
  | Superior Healing Potion | 7.96s | 7.55s | 2.71s |

  The game names no faction for either auctioneer, so Flow goes by the map (`AH.NEUTRAL_MAPS`).
- **Say it at every visit, or its absence says something too.** The line about a neutral house came once in seven days, so O'reely's window had it and Graves'
  didn't, and the player took Graves for a cheaper auctioneer. 26.53.110 had it there for as long as a neutral house was open; still nothing at your own side's, and "deposits 5
  times your own side's" sounded scary. Since 26.53.173 the line is there at every house, in the same place, in money.
- Trading between the two houses isn't built. The player agreed to a small test by hand (30 Dec): "Experiment: two houses", below.

### Whose house is Kresky's? The neutral one (31 Dec 2026, 26.53.173)

A third auctioneer stands upstairs in Booty Bay, Auctioneer Kresky [9858], and was taken for the Horde's. The save of 22:30, after a visit from 22:25 to 22:29, says neutral, three ways:

| | Kresky | Neutral, as known | Horde, as known |
|---|---|---|---|
| Listings in the whole list | 41,982 | 35,496 to 37,241 at the other two that day | 300,081 (15:59) |
| Deposit quoted, 8 h | 100% of a vendor's price (45s for 30 Heavy Leather, 1.8s for 6 Kingsblood) | 100% | 20% |
| Deposit quoted, 24 h | 300% (12s for 2 Heavy Hide) | 300% | 60% |

The game named no side for Kresky, as for the other two. Flow had it right and had filed its prices at the neutral house: nothing to put right.

- **For things that stack, the neutral house's quote is five times what it takes.** Seven posts with the purse read before and after: 45s quoted and 9s paid, 12s and 2.4s,
  1.8s and 36c, 10.5s and 2.1s, the rest the same fifth. Seventeen letters brought that fifth back with the sale. So a stack's deposit costs the same at both houses, and comes back at both.
  What's really dearer at the neutral house is the cut: 10s more on each 1g.
- **No other money made those numbers.** The purse before each post is to the copper the purse after the one before it, from 13.689g at 22:28:13 to 13.5484g at 22:28:40, ten posts in a row.
- **Posts from before the purse was read counted at the quote until 26.53.178:** the 26 of 29 Dec. The ledger had 3.36g "kept" by the neutral house of 16 stacks that sold (none was), and returns at five times
  their cost. So Kingsblood (8 back once, "2.4s lost", really 48c, 64c to be gained) would have been given up there from the next visit on. Now `HF.Cost(post)` answers for every post: what was measured, else the house's usual
  share of the quote; the old letters are put right once (`HF.MendCosts`).
- **What the measured deposit changes in what goes up there:** a stack pays from about 1.5 times a vendor's price instead of 2.5. Of 34 stacking things posted before and priced at the neutral house that night, 7 paid by the cheapest
  listing either way and none fell between the two, so that evening's list is the same but for Kingsblood. The 10% rule is as it was.
- **Still open: single things** (a bag, a piece of gear). One letter brought the whole quote back (Red Woolen Bag, 21s), so Flow takes it that the whole quote is paid. No purse was read for one yet.
  Post one at a neutral house with nothing else going on: "--- posts" has "quoted" and "paid".
- **Flow looks for itself now** (`Modules/Items/HouseCheck.lua`): the deposit quoted as you post tells a house whatever its auctioneer says, and so does the length of the whole list when the two
  houses' differ three times or more. The quote comes before the auctioneer's word, the word before the list. Under "--- posts", every auctioneer met has a line: name, number, house, what told it, listings.
- **A list misfiled once misleads later.** The newest "Horde" list kept was 43,185 long: the camp's, from before 26.53.136. A length that's nothing like a house's others is passed over.
- **Say what a house costs in money, at both.** "5 times" was true of a figure the game shows and false of what leaves the purse. One file makes the words (`Modules/Items/HouseWords.lua`).

### Two houses' prices side by side (31 Dec 2026, 26.53.111)

- **What's shown.** The tooltip's price names its house and is always your own side's; the neutral one is a second line in a neutral town, and both are under
  Ctrl. Flow Prices draws both. "We want to keep it simple and just really short, but we want it to be clear what it is": no modes and no setting. "The highest"
  or "the lowest of the two" was turned down: of 5,812 items priced at both houses, 71% are listed over 20% dearer at the neutral one, so the highest would
  nearly always be a price nobody at home pays.
- **A neutral town** is within 300 yards of the middle of Booty Bay, Gadgetzan or Everlook (`AH.NEUTRAL_TOWNS`, `AH.InNeutralTown`), not the whole zone:
  Grom'gol is in Booty Bay's. Booty Bay's middle fits where its auctioneer and its dock were read; the other two are from the maps and not checked in the game.
- **"Neutral prices stay on after you leave": they didn't.** `AH.house` is cleared as the window closes since 0.35.921 (11 Dec 2026), and the bags are judged
  again then; a self-test holds it now.
- **What was wrong was the other way round.** Flow was back at your own side's house in the first moment of the close, and what came after that was filed
  there: a search's answer (its price since 26.53.8, its book since 0.35.921), your own auctions' list (since 26.53.73), and the price and listings noted
  beside a post decided after you'd left. Four visits to Booty Bay on 31 Dec show no answer left waiting at the close, so little of it can have
  happened, and what did can't be told from a real price: nothing was cleaned up. Now `AH.AsRead` files an answer at the house it's from, and `AH.At(house, fn)`
  runs what's left of a read as at its own house.
- So a read left at a neutral house needn't be kept whole in the frame it closes any more (6,370 prices took 264 ms in one frame at your own side's, 26.52.84).

## A letter once (30 Dec 2026, 26.53.77)

Two faults in how the ledger knew a letter it had counted. Both from the player's save of 30 Dec 20:30 (500 entries, 277 posts):

- **Ten sales stood twice**, 1 to 11 seconds apart: Tiger Meat x11 and Scroll: UPDOG that evening, eight more since 23 Dec, a Ring of the Underwood at
  7g the dearest (6.69g too much). Each pair is alike in every field kept (price, cut, deposit, what it paid), and each time only as many had ever been
  up at that price as one of the two sold. Of what a letter was known by, only the buyer's name isn't kept, so that must have changed between two
  reads: the game seems to hand it over later. **By elimination, not seen**: "got the buyer's name only later" under `/flow trades` in the
  diagnostics counts it from now on. The mailbox errors of that minute weren't the cause: the other eight had none.
- **Seven returned auctions were counted at each of seven visits** (42 false "back unsold"). The first read of a visit often comes before the game's
  list, sees 0 letters, and that was kept as "nothing there", so the next read took every letter still lying there for new.
- Everything that follows the letters was fed the same: the posts (`PL.Letter`; the ten found no post of theirs left, the returns closed older ones),
  the ladder, learned prices, the house's fees (a false sale of a neutral post, on no post, counted its 15% cut as your own side's), and giving up on
  an item (`L.BackSince`).
- **Now** (`Modules/Items/Letters.lua`): a letter is known by what never changes in it and by when the game will throw it away (now + days left), which
  is as good as the moment it came. Two equal sales are two because they came at two moments, or lie there together. Known letters are remembered
  three days after they're gone; the first read of a visit only adds.
- **The false sales are taken out once** at login (`LT.Doubles`): only an exact twin within 10 seconds whose removal still leaves all you ever had up at
  that price sold. On that save: those ten and no other.
- **The false returns are taken out once too** (26.53.78, `Modules/Items/LettersBack.lua`; the player's choice). A repeat goes only when the same thing and count
  came back at an earlier look, nothing of yours could have run out between the two looks (each post's own length; 2 to 48 hours where it isn't known; what
  sold is out), and at least two such stand at that look. On that save: 42 of 122 returns, the same seven at six visits (29 Dec 19:07 to 30 Dec 00:23: Heavy
  Hide x1 and x2, Heavy Leather x1 and x2, Heavy Stone x2, Liferoot x1, a Craftsman's Writ), and no other. The deposit can't be compared: Flow puts it there,
  from the item's latest post (Liferoot's read 15c, then 2.25s).
- **Left, as it can't be told**: an Eggscilloscope Prototype back 23 Dec 22:34, 24 Dec 08:26 and 09:30: the last two may be repeats, but stand alone. Each return of 27 and 28 Dec that looks like
  an earlier one had a post of its own that could have run out.
- **What that changes**: back since the last sale, Heavy Hide 14 to 2, Heavy Leather 13 to 1, Liferoot 8 to 2, the writ 10 to 4, so none of them is given up on
  any more (Heavy Stone had sold since). Deposits lost in all 3.72g to 3.39g. The items' own records and the ladders had counted none of it.
- **Five old posts had been closed or filled by them** (Heavy Hide 11 and 20 Dec, Heavy Leather x4 and x1 27 Dec, Liferoot x9 20 Dec): their letters never came. The
  four that were closed stay closed as "unknown" (`p.out`), which learned prices don't count; open, they'd take the next return of that item for theirs.
- What it can still miss: a letter alike in everything that came within a minute of one already taken.
- **Whose letter an item came out of** (26.53.94, `Modules/Items/HowGot.lua`) goes by Flow's readings of the mailbox, held against your bags; no reading was added. Before that nothing kept who sent what: the last reading is
  overwritten by the next, so what was taken on the evening of 30 Dec can't be told any more (its last reading, 20:30, is empty). The ledger still names what the auction house sent back that evening: 2 Fish Oil and 8 Kingsblood.

## Prices Flow learns by itself (27 Dec 2026, 26.52.69)

"I expect you to be learning and improving ... should you be undercutting or not? I can't tell you that." Flow had asked 1% under the
cheapest from the start; `Modules/Items/PriceLearn.lua` decides from the posts now. What 134 posts since 11 Dec said:
- **Just under the cheapest nearly always sells, mostly within 20 minutes** (47 results sold, 3 back; posts at one price within the hour are one result). That is the sign of a price that
  could be higher, not proof of it: hardly anything had been posted between that and the middle price.
- **Well over it hasn't sold in big markets.** Medium Leather (12,000 listed, cheapest 82c, middle 99c): 74c, 82c, 84c and 94c sold; 1.12s, 1.31s and
  1.47s came back. In thin ones it has: patterns and a manual page at 3 to 20 times the cheapest (3 of 4 results).
- **Two ladders of 25 Dec, read 27 Dec.** Light Leather (22,000 listed, cheapest 31c, middle 39c), 2 at each: 28c, 30c, 33c, 35c and 38c sold; 40c, 42c, 45c,
  47c and 50c came back. Raw Longjaw Mud Snapper (2,400 listed, cheapest 4c, middle 5c): 4c sold, all 19 rungs from 5c to 23c came back. With Medium
  Leather above: in a big market it sells up to just under the middle price and stops there. That can be a fifth over the cheapest.
- **Known since 27 Dec 12:12: the middle length ("24 h") is 8 hours.** 21 of 21 read on the house's list: 8.0 h. So the three are classic's 2, 8 and 24
  (deposits a twentieth, a fifth and three fifths of the vendor price); 24 isn't read yet (`ns.db.ah.lives`). Everything before 26.52.71 was up for 8
  hours, so a chance learned from it is a chance in 8 hours. Flow picks 8 or 24 for each thing (`LN.Length`), 24 reckoned as two goes at a buyer.
- **First posts at learned prices (27 Dec 12:12, 24 posts).** Within 4 minutes: Citrine, Heavy Leather, Greater Healing Potion and Medium Leather just under
  the cheapest, and 2 Briarthorn at 50c with the cheapest at 34c and 351 units under it (heard after 190 s).
- **An auction posted for "24 h" can be back within 10 hours.** 12 Medium Leather, 6 Bloodbelly Fish and 3 Greater Mystic Essence posted 23 Dec
  22:32 were in the mail by 08:26, count and deposit the same. Perhaps "24 h" is classic's 8 here. Each post keeps how long the house
  gives it now (`p.life`, `OW.Lives`): read it before trusting the 12/24/48 on the buttons, or changing the length Flow posts for.
- **Letters were on the wrong posts** (oldest first; under 11 h refused), so a ladder's "learned" price could be a rung that hadn't sold. Now the very
  count, not seen sold, dearest first (`PL.BackOrder`), and the old letters once again (`PL.Replay`).

How it decides, in one place (the file's head says the same):
- Six steps read from the item's listings (just under the cheapest, past the cheapest 10%, 25%, just under the middle price, 1.25 and 1.6 times it).
  A sale counts for every step under it too, one back unsold for every step over it. Half-life 5 days; one item's posts at one step within
  an hour are one result; an item with few leans on others of its kind (200 or more listed, or fewer), those on a first guess.
- Worth of a step = price after the cut x how often it sells, what comes back worth 90% of that again less its deposit, or a vendor's price.
- The bulk goes at the best step (a little-known chance read low), 20% (20 at most) at the next dearer one that might be better, or
  whatever the next is when nothing dearer was tried for 3 days. No bulk at a step nothing is known about, nor at one that came back
  unsold 4 times running, however well it sold before.
- Tried in a made-up market, 60 days of 6 items, against 1% under every time: the same where only the cheapest sells, +11% where the cheapest
  quarter sells too, about +40% where buyers go to the middle price, +23% when that ends halfway, +14% when it starts halfway. **A simulation, not
  gold**: each post there sells or not by itself, where a real market fails in runs. With a 10-day half-life and no 3-day try it never noticed the market coming back.

**Next, once there are a few weeks of posts:** compare the gold a unit of "main" and "try" posts by step (each post keeps `plan` and its book),
the length to post for, and whether the hour or day matters.

## An upgrade is worth its price too (27 Dec 2026, 26.52.76)

A ring that was an upgrade also listed for about 16g, and one press of the Flow key would have bound it. `Modules/Items/SellNotWear.lua`: gear
that isn't bound, and that a sale leaves 5g or more for (`SN.ASK`; 2g while saving for riding, `SN.ASK_SAVING`), waits for the player's choice.
What a sale leaves is `D.BoeNet` (after the cut, the deposit counted as lost). The figure rests on a listing, which is only what somebody asks: with one
unit listed at the last look (`ns.db.ah.cheap[..].u`) or a price over a week old it counts as half, so a lone 6g ask doesn't stop an upgrade and a
lone 16g one still does. **Not known yet:** how often a single rare listing's price is paid. Each post keeps its book, so the ledger can tell
after some weeks; then `SN.DOUBT` should be a measured number.

## A post called isn't a post made (24 Dec 2026, 26.52.35)

"Let's say I have 4 items, and I'll say I want to do 4 stacks of 1 each ... at the end, I still have 2 left." Flow counted
a post when `PostCommodity` / `PostItem` came back without an error. From the diagnostics of that morning:

- 08:37, a ladder of Medium Leather: 5 posts called, 3 `AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED`, 3
  `AUCTION_HOUSE_AUCTION_CREATED`. One of the drops was Flow's own read of your auctions, sent a second after each post.
- 08:40, the next ladder: the 93c rung was called in the same second as the 74c one, and dropped.
- The house's list at 08:41 had none of the three (2 at 1.07s, 2 at 1.31s, 1 at 93c). The post log and the ladders still
  have them as posted, and two were marked "up" from other auctions at nearly the same price (94c, and a single at 1.31s).

**What Blizzard's own auction house code does** (read from the Forever client's interface source, 1.60.1, build 71619):
its Post button is off while `C_AuctionHouse.IsThrottledMessageSystemReady()` says no, and is painted again on
`AUCTION_HOUSE_THROTTLED_SYSTEM_READY` and `..._MESSAGE_SENT`. The posting calls return true when the price needs a yes
(`ConfirmPostCommodity` / `ConfirmPostItem`, the same values); the game then fires `AUCTION_HOUSE_POST_WARNING`, or
`AUCTION_HOUSE_POST_ERROR` when it won't take that price. A dropped message's event doesn't say which message it was.

**The rule now** (`Modules/Items/PostSent.lua`): no post while the slot is busy or the last one is unanswered; a post is
counted on `AUCTION_HOUSE_AUCTION_CREATED`; after a drop, an error or 5 s of silence your bags decide; a late answer still
counts, once. Every record has `by` ("game" or "bags") and, from the game, `aid`, the auction's number, which is also in
the house's list (`auctionID`), so a post and its auction are matched by number, not by price.

- **Prices in the house's list:** a sold auction's `buyoutAmount` is the whole auction's (148 for 2 at 74c), one still up
  is each (94 for 2 at 94c).
- **The sale notice does come.** `AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION` with 4 (auction sold), the item's name and the
  auction's number arrived at 08:37:27, 08:40:41 and 08:41:51. With `aid` on each post, that is the time to sell this file
  has been missing. Flow doesn't use it yet.
- **Older records are left alone.** That a post isn't on the list an hour later doesn't prove it never went up: you may
  have cancelled it, and Flow doesn't record that.
- **The sound at each press isn't Flow's.** Flow plays none for a post, and Blizzard's coin sound is in its own Post
  button only, so it comes from the game client itself, when it's asked, not when the auction is made.
- **Still for the game to show:** whether a price confirmed in the same press also opens Blizzard's own "are you sure"
  window; whether several single things in one post give one `AUCTION_CREATED` each (Flow counts them that way, and by
  your bags otherwise); whether your bags change before or after the event (either works).

## Giving up never happened on Forever (24 Dec 2026, 26.52.31)

A Craftsman's Writ: Tranquil Mechanical Yeti, bought by Flow Trader to resell, had come back unsold 28 times by mail
(the ledger's "28 back unsold"), was refused by a vendor twice, and was seen at 0c. Flow still marked the spares
"Auction house". Three causes:
- **The give-up count was empty.** `P.Note(rec, "expired")` is fed by the game's chat line for an expired auction.
  No record in the saved data had a single expiry, so that line doesn't come on Forever. `P.GaveUp` now also counts
  the ledger's "expired" letters since the last sale (`L.BackSince`).
- **Given up only changed the words.** `D.MaterialVerdict` added "(didn't sell ...)" to the reason and still answered
  "ah". It now answers "sell", and `refusedGuard` turns that into "drop it when you need the room" for something
  vendors refuse. (The 19 Nov rule "crafting materials never go to a vendor" predates any price data; 26.51.2 had
  already sent unpaying materials to a vendor.)
- **0c read as "no price".** `ahPrice > 0` was the test for "known". A price under a copper is now "worth nothing there".

Open question: several non-stacking items' search answers came back far under the whole list's cheapest
(Shredder Operating Manual - Page 12: 47c against 4.25s; Skinning Knife: 13c against 1.99s; the Writ: 0c against
10c). Each answer's line now carries the row the game sent (`AH.RowWords`); read those before changing `AH.UnitFrom`.

## The read that never ended, and the 15 minutes (28 Dec 2026, 26.53.36)

Three visits read from the save of 28 Dec (26.53.33). The bar never finished on the last two.
- **17:19:41** to 17:20:41: 48 bag items read in 41 s, the whole list (`ReplicateItems`) asked for at 17:20:23. The window closed 18 s later, before it came.
- **17:22:02** to 17:23:36: asked again at 17:22:04, 1.7 minutes after. It hadn't come 92 s later.
- **17:30:58** to 17:34:21: asked at 17:31:30, 9.4 minutes after that and 11.1 after the first. It hadn't come 171 s later.
- Earlier that day, at 13:06:55, one came 22.6 s after asking. Flow only kept when it had last *read* the list whole, so one it had left was asked for
  again at once. Nothing ended the wait, so the bar stood there and Read prices stayed greyed.
- **The reading: the game sends the list about once in 15 minutes for an account.** That is a reading of these visits, not a documented fact
  for Forever. The public API notes say it for the retail client ("15 min account-wide throttle between each successful call"). Whether the
  list asked for at 17:20:23 was ever sent isn't known, nor what the game counts from, so Flow counts from its last ask, answered or not. Every ask is
  now kept (`ns.db.ah.asks`), and the diagnostics' "auction visit" section says how many of those made 15 minutes apart came. One that doesn't,
  asked that far apart, is a problem ("the whole list never came") and speaks against it. Flow never asks sooner, so it won't learn whether a
  shorter wait would do.
- **How long it takes**: it has come 17 to 23 s after asking (254,000 listings). Flow waits 45 s.
- **Not known: whether the game keeps its list once the window closes, or through a `/reload`.** Nothing was found written about it. On
  coming back Flow looks (as many listings, and the rows it kept the same) and the visit's lines say which it was: "the game still holds the
  whole list ... going on at N", "the list left part-way is gone", or, for one that came after the window closed, whether its first row can be read.
- **The whole list didn't hold posts up**: at 17:22, 21 posts went through while it was waited for, the first 3 s after asking. What can is the searches: the
  first visit's read waited 15.9 s of its 41 s for the game's search slot, which a post shares.
- **Reading it is slower now, on purpose**: the 253,966 listings of 13:07 took 37 s at 400 a frame, so about 60 ms a frame. At 4 ms a frame they may take
  a minute or two more (worked out, not measured). The next visit's "the whole list read: ... s after asking" says how long.
- **By item**: one timer for all (5 minutes) is gone. An item is looked up when its price, or "nobody lists it", is over 15 minutes old at
  that house, whoever read it.
- **Post stutter**: 22 posts, 58 ms on average and 91 at worst in "event AUCTION_HOUSE_AUCTION_CREATED". Each made Flow Auctions' list several times at
  once and again 0.6 s later. Now it's made once, some rows a frame. The row's parts in "--- perf" ("the records", "the window") say what's left.

## A stutter at every price read (23 Dec 2026, 26.52.29)

Each answer a read brings forgets the bag verdicts (`keep` in Auction.lua), so that "auction it or sell it" follows the
new price. Two things built on the verdicts didn't depend on prices, but were rebuilt with them anyway:
- the route's keep list (RouteKeep.lua): 59 ms once, inside one item's verdict;
- the potions and food sorted by tier (BagSweep.lua): 11 ms at worst.

Since 26.52.29 a price forgets only the verdicts (`D:Invalidate("prices")` leaves `D.keyGen` alone). The keep list is
built a share a frame, and a sale or post finishes it first. The Sell list's refresh at the end of a read waits for the
verdicts to be worked out again, a few a frame (`D.WhenWarm`). What we don't know yet: which of the keep list's three
sources was the slow one. `/flow perf` now names each, so read it after the next visit.

## No bar, and Sell prices from the read before (23 Dec 2026, 26.52.9)

"I just went to the auction house in org and I never see the scanning progress meter ... It would also be great if the
posting prices used the current scan results, they seem to be delayed as if the prices suggested for sale are from the
last scan." Read from the save of 23 Dec 22:32 (26.52.4), which holds both Orgrimmar visits:
- **Visit 1, 22:26:13 to 22:26:49 (36 s).** The read began a second in: 36 bag items, the 8 Flow would post first (Bloodbelly
  Fish, Greater Mystic Essence, Kingsblood, Heavy Leather, Pattern: Shadowskin Gloves, Medium Leather, Crocolisk Meat, Murloc
  Fin: all answered by 22:26:20, 0.1-0.5 s each), then 28 more, done at 22:26:44 (30 s; 10.9 s of it waiting for the game's
  search slot). The whole list was asked for at 22:26:45; the window closed 4 s later, before it came, so it was never read.
  So bags-first works (0.35.1053, 26.51.41).
- **Visit 2, 22:27:25 to 22:31:58.** "no scan: the last was 1 min ago": nothing read, and nothing said in chat (the line went
  to the log only). The whole list, due and never read, was skipped with the bags.
- **Why no bar**: the bar (0.35.653) showed only while the whole list was read (`full.busy`; 0.35.663 took the bag look-ups
  off it, "that means nothing to me"). Visit 1's whole list never came, visit 2 read nothing: no bar either time.
- **Were the Sell prices stale? Yes, on screen.** Flow Auctions opens on its Summary 3 s into a visit (22:26:16: 2 of 36 read)
  and its Sell list was filled then and again only at a click (a Post, a box, a length, the wheel); nothing repainted it as
  answers came. So it showed the read before's prices for the rest of the visit. A post itself was re-priced (`P.Hold`,
  0.35.1053) when the price was newer than the row, so what went up was the fresh price, but what you read on the list
  wasn't. And `P.Fresh` let a price under 15 minutes old post while this visit's search of it was still queued.
  In visit 2 the list's prices were visit 1's, a minute old: right, since nothing was read again.
- The save's list (22:31) already shows the fresh reads: Heavy Leather asked 2.48s on a 1.51s cheapest (SellEvidence's "past
  the cheapest few", 26.51.27), Medium Leather 1.47s on 70c (the same), Bloodbelly Fish 4s and Greater Mystic Essence 30s
  (resale floors: not under what they were bought for). Those asks are rules, not staleness.
- **Now** (`Modules/Items/Auction.lua`, `Modules/Items/Posting.lua`):
  1. the read has two parts (`AH.scan`; each item's `seg`): **your bags** (what you'd post, `kind` "sell", now with what's
     marked for the auction house with no price yet) and **the market** (the rest of your bags, the watch list, then the whole
     list when due, counted as `AH.FULL_UNITS` = 40 look-ups). The bar shows from the window opening ("about to read"), over
     Flow Auctions when it's open, else over the game's window: green for the bags, orange for the market (`AH.BarParts`,
     `AH.BarWords`). A read with no bar on screen 2 s in is a problem ("scan bar", kind auction);
  2. a skipped read is said once in chat and in the buy log; the whole list is still read when due (by item since 26.53.36, above).
     **Read prices** on the Sell page and `/flow ah scan` read now (`AH.ScanNow`);
  3. `P.Fresh`: a price from before this visit waits while this visit's read of it is on its way, however young; a price
     read this visit posts. Each Sell row is "ok" (live) or "reading price..." with Post greyed and no price in its boxes
     (`P.Live`, `P.States`); an old price with no read coming is asked for at once (kind "sell");
  4. every answer for a row on the list (or reading) repaints Flow Auctions 0.3 s later (`P.OnAnswer`, `P.RefreshNow`, the
     `auctionRead` registry's new `answer` and `partDone`); the buy log says each row that moved ("post list refreshed from
     fresh read: Heavy Leather 1.49s each (was 2.48s)") and "your bags' part done: 8 thing(s) you'd post read in 7 s";
  5. `P:Post` refuses Flow's own price when it's old (since 26.53.36: over 15 minutes, by the item's own time) and notes a problem ("post", kind auction): `P.Hold`
     should never let one through, so one in "--- problems" is a bug.
- **Not known yet**: how long the whole list takes to come after it's asked for on this visit's pattern (the window closed
  4 s after asking); the next visit that stays a minute says it in the buy log ("the whole list came: ... s after asking").
  Not tried in game yet: the bar's two colours, and whether the Sell rows' repaint every 0.3 s during the bags' part costs
  a hitch (each repaint decides your bags again).

## How a visit looks prices up, and the "6 days ago" Post (20 Dec 2026, 0.35.1053)

"As I got there ... it said that it scanned the whole auction house. Normally it would scan the things in my bag first
... every time I click post, it says Flow's price for it is from 6 days ago. Looking it up now. Click again in a moment."
- **What the saved data showed**: nothing of the visit. The save read was 15:41 on 0.35.1049, before it (every bag item's
  price "seen 6 days ago", the route's next step the auction house). The log keeps 400 lines and a reload's self-tests fill
  most of them, so a visit's `[ah]` lines can be gone by the next save anyway. Each visit now keeps its own lines
  (`ns.db.ah.visits`, the last two, four since 26.51.41; the diagnostics' **"--- auction visit"**): every search with its kind (`sell`: a bag
  item Flow would post; `bag`, `watch`, `post`: a Post click's look-up, `market`), each answer with the price and seconds,
  each wait for the game's search slot (2 s and more), each search asked again or counted as nothing listed, each Post held
  (with the price's age) or posted (with whose price and its age), your own auctions' read, the whole list asked and read,
  and a closing line with the counts.
- **A fault the code shows, enough on its own to give the report** (read from the code, not seen in a log): one search
  at a time was a chain that anyone who found it "idle" started again (the scan, each Post click, the Market view's round),
  and "idle" was `one.id == nil`, also true while the chain waited for the slot (`IsThrottledMessageSystemReady`). A
  Post click during a wait started a second chain. Each waiting chain cleared `one.id` every 0.3 s, so the search in
  flight was forgotten: its answer was dropped ("not the item Flow asked for") and its time-out never marked it, so it
  left the queue unpriced and not looked at. The next click found nothing pending and nothing looked at: "looking it up
  now" again, for ever. The slot is often busy at the start of a visit (the whole list asked at the same moment, and
  since 0.35.1038 your own auctions' read at 3 s), which is when you click Post.
- **The order**: the whole list (`ReplicateItems`) was asked for first, beside the bag searches. Whether it holds the
  search slot while the game sends it isn't known (the progress bar's own note from 0.35.663 says the bag searches "follow"
  the whole read, so it seems to). Now the bag items Flow would post go first, then the rest of your bags and the watch
  list, then your own auctions' read and the whole list.
- **Not known yet**: whether the whole read finished on that visit (its prices would have made Post's price fresh, so it
  most likely didn't, or was left), and whether the game drops a search's answer when another query goes out meanwhile.
  The next visit's "auction visit" section says both: "the whole list came" / "full scan", and "no answer in 4 s ... asked
  again".

## The bag mark said auction house, Flow Auctions didn't list it (20 Dec 2026, 26.51.2)

"There's Silverleaf, but it is showing me that the auction price is the same as the vendor price, so ... why it's not
just saying the vendor and it's showing the auction house icon. Same as going with Raptor Hide."
- **Two rules.** The bag mark for a material none of your professions use (`D.MaterialVerdict`) said "auction house"
  whatever it was worth (0.35.471's "materials go to the auction house, never a vendor"); Flow Auctions' Sell list left
  out anything whose ask didn't beat a vendor after the cut (`P.Beats`). In the last save (15:41, before that visit):
  Raptor Hide seen 2.28s, asked 2.25s, a vendor pays 2.08s: 5.75c each over a vendor after a 5% cut, before any deposit;
  a fresher price a little lower drops it off the list and leaves the mark.
- **Ten rows.** The Sell page drew its first `P.ROWS` (10) rows and had no scrolling. The save listed 18 things to post,
  sorted by what all of each would fetch; Silverleaf (12 at 17c) was 13th, so it never showed.
- **No fallback made the auction price equal the vendor's**: none in the code (`D:AuctionQuote` is Flow's own price or
  Auctionator's). "The same as the vendor price" reads as Raptor Hide's 2.28s against 2.08s, or a fresh look-up at about
  the vendor's price; the visit isn't in the save, so which isn't known. The next save's "auction visit" says each answer.
- **Now one rule** (`P.Pays`, through `P.Check` for the marks): what one sold leaves after the house's cut and the
  deposit (counted as lost, 20% of the vendor price a day for the length chosen) has to beat the vendor by a tenth and a
  copper. Both the marks and the Sell list read it, so they agree. A material that fails it is the vendor's, with the
  numbers in the reason; with no price it stays marked for the auction house and says "no auction price known yet", the
  Sell page names those and looks them up first. The page scrolls with the wheel ("Rows 1-10 of 18").
- What this costs: Raptor Hide-like items (within ~10% of the vendor) now go to a vendor. The deposit share is from one
  measurement (Bristlebark Boots, 24 h); a commodity's deposit on Forever isn't measured. Read `P.Deposit`'s answers in
  the post log (each post keeps its deposit) to check it.

## Buying for the route: every press bought, the row never changed (20 Dec 2026, 26.51.41)

"It's trying to buy the blood belly fish, and it keeps saying that there's 5 things to buy ... I click it again, it says
quoting, and then it comes back and doesn't really have anything figured out ... sometimes it yells at me and says it
can't do this while it's scanning ... after I buy things on the buy window, it doesn't update ... I don't know if I'm
overbuying stuff right now."
- **What the save showed** (22:11, 26.51.28; the ledger's own times, since the 400-line log only reached back to 22:08):
  five quest buy steps at the Thunder Bluff house (Bloodbelly Fish 2, Shellfish 1, Greater Mystic Essence 3, White
  Bandit Mask 1, Barbaric Harness 1). Bloodbelly Fish was bought **four times, 2 each** (22:06:51, :58, 22:07:02,
  22:08:11): 8 held for a need of 2. Shellfish twice for a need of 1; Greater Mystic Essence twice, 3 each, 17 s apart
  (22:10:20, 22:10:37): 6 for a need of 3. About **1.05g paid for things the quests don't need** (6 fish ~20.8s,
  3 essences 84s, a Shellfish 47c). Each cycle took 3 seconds (search, quote, pay, the success event): the buying worked.
- **Why it looked like a loop.** What you buy comes by mail; a quest counts only your bags; the route's step and the Buy
  row are made from the quest's count. So after paying, the row was still "Buy 2 Bloodbelly Fish" and the button was
  back at "Buy": nothing had visibly happened, and the next press bought 2 more. Flow Trader's `T:Bought` took a bought
  item off the *deals* list only, never the route's.
- **"Can't do this while it's scanning"**: Flow Trader refused any press while `AH.Busy()` (your bags' look-ups, the
  whole list, the Market view's round): "Flow is still reading prices; try again in a moment", and Flow Auctions' line
  said "not now (the auction house must be open, and Flow not reading prices)" for every refusal. The button stayed
  enabled. On this visit the bag look-ups were 30 items in 26 s; the visit before also read the whole list.
- **Why look-ups are slow**: each answer came in 0.1-0.8 s with 0.0 s waited for the game's slot; nearly all of the 26 s
  was Flow's own pause between searches (`AH.STEP` 0.7 s, now 0.3 s).
- **Now** (`Modules/Items/Trader.lua`, `Modules/Items/BuyLog.lua`):
  1. what you bought counts as yours while it's on its way by mail (`ns.db.buyLog.coming`, per character; counted when the
     payment is sent, taken off if the game says it failed, crossed off when the mailbox shows it). A quest's buy step
     (`QB.Steps`, `g.questLeft`) and its Buy row (`T.RouteNeeds`) take off what's on its way, in your mailbox and in your
     bank; any other buy step what's on its way and in the mailbox. The row and the step go as soon as you have enough;
  2. each press counts again (`T.LeftOf`): never a quote for more than still needed, and nothing paid once it's met
     ("You already have 2 of 2 Bloodbelly Fish (2 bought, on its way by mail): not buying more.");
  3. a press's look-up goes through Flow's one chain of searches, first in line (kind `buy`, `AH.FrontAt`), never refused
     for a scan; while a purchase is under way (a listing found, a quote asked, a payment) the chain sends nothing else
     (`AH.holds`): whether another search spoils a pending quote on Forever isn't known, and holding costs a few seconds;
  4. the button names the next press (Buy, Buy 2, Pay 7s 12c) and greys what can't be done now with its reason; an item
     found over its limit is "Too dear" for 5 minutes instead of being looked up at every press;
  5. **the buy log** ("--- auction house actions", `/flow buylog`): each press, look-up (listings, the cheapest, seconds),
     quote, payment, the game's events and errors, the route's buy list before and after, and the scans' times; three
     sessions per character. Problems noted by themselves (kind "auction"): the same item looked up 3 times in 5 minutes
     with nothing bought, a row still shown 1.5 s after its need was met, bag look-ups over 90 s or the whole list over
     150 s, a look-up, quote or payment with no answer, and a game error within 3 s of a press.
- **Not known yet**: which game event (if any) fires for a single auction's buyout on Forever (the log now writes
  `AUCTION_HOUSE_PURCHASE_COMPLETED` and the "You won an auction" line when they come); whether a search during a
  pending quote cancels it. Bags still keep every Bloodbelly Fish "for your quest" (8, not the 2 it needs): the bag rule
  keeps all of a quest's item, a separate question.

## The route said "buy 9", Flow Auctions said nothing (24 Dec 2026, 26.52.30)

"flow is telling me to go buy 9 things, I get to the AH in TB and Flow Auctions has no clue what to buy, these things are
supposed to be in sync."
- **What the save showed** (08:22, 26.52.22): the auction house opened at 08:19:44 and 08:21:41, "the route's buy list: 0
  (nothing)" both times, while the route's first step was the Well Fed food to buy (kind `merchant`). Flow Auctions read
  its list from steps of kind `buy` with "Buy N X at the auction house" in their words; this step had neither.
- **The dish changed on arrival.** At 08:18:55 it was 9 Rockscale Cod; with the prices read there it was 9 Bristle Whisker
  Catfish. Flow keeps the dish it picked unless another costs 70% of it or less, and never changes it at the auction house.
- **Two more ways a buy step was lost**: a profession's (`need:<item>`) whenever professions have their own arrow (those
  steps are kept apart from the route's), and any of them while the Buy page's filter was left on Vendor flips or Resale.
- **Now** a step says what it buys in one field (`goal.buys`, docs/ARCHITECTURE.md "What a step buys"), set by its maker:
  the food (auction house or vendor), the crafting plan, the skill plan (materials, tools, recipes, books, lures), mounts;
  a quest's own fields are read the same way. Two steps for one item add up; the two crafting plans, which count the same
  shortfall, don't.
- **What's listed**: the steps on the route, and optional ones the plan left off as too far out of the way (you're at the
  auctioneer now). Not steps you hid, nor locked ones (you can't pay yet): the buy log names those ("locked, not listed").
- **Not known yet**: how long a bought item takes to reach the mailbox on Forever; and whether the game says the mailbox is
  empty for a moment as it opens (Flow doesn't believe an empty first look until the game's own update comes).

## One dumped listing sent Heavy Leather and Wild Steelbloom to a vendor (20 Dec 2026, 26.51.27)

"Flow just sold Wild Steel Bloom and Heavy Leather, and I figured those would be better to sell in the auction house."
Read from the save of 20 Dec 21:19 (26.51.24), the price history (FlowPrices, 16:12) and the character's ledger:
- **Heavy Leather [4234]**: the 16:05 whole read's cheapest was **50c, one unit of 1,439 listed** (5% of the units at
  4.45s or under, the median 5.68s; thirty whole reads since 21 Nov at 1.80-3.50s). A vendor pays 1.50s. Flow had sold
  90 for 2.01g after the cut (2.23s each), 9 of them that same afternoon at 2.43s. Its verdict line wasn't in the save
  (already sold), but the rule gives it: posted at 49c it leaves about 17c after the cut and a 30c deposit; Flow wanted
  1.66s: "to a vendor".
- **Wild Steelbloom [3355]**: the same read's cheapest was **50c, the vendor's own price** (4,960 listed, up from 833;
  no book kept: none were in the bags at that read). Three weeks of reads at 63c-1.05s, the last three before it 94c-2.21s.
  Flow had sold 25 for 17.3s (69c each after the cut), **15 to 17 days before**. The verdict: "posted at 49c it would
  leave about 36c ... Flow wants 57c: to a vendor".
- **Why**: the one rule (26.51.2, `P.Check`) judged the cheapest listing Flow last saw, alone: no age limit (5 hours here;
  "seen 6 days ago" happens), no depth (one unit), and nothing of what Flow itself had sold it for. Flow Seller sells
  what the bag rules mark "sell", so it sold them. The last read before a session often has one odd unit at the bottom:
  a commodity house shows every seller's cheapest, and anyone can list one unit at any price.
- **Now** (`Modules/Items/SellEvidence.lua`, `SE.Weigh`), in order:
  1. the cheapest pays: the auction house, as before;
  2. the cheapest is a **thin few** (fewer units than the book's deep price skips, max(5, 3% of the units)) and the
     **price past them** pays: the auction house, and Flow Auctions asks 1% under that price, not under the dump.
     How the cheapest stood (its units, the units listed, the deep price) is now kept in Flow's own data at every look
     (`ns.db.ah.cheap`), so a reload doesn't lose it;
  3. a **current** price (under an hour old) with its book, and neither of the above paid: the vendor. A market that
     really fell is believed;
  4. otherwise (an old price, or none, or no book), **your own sales** in the last 30 days at enough over a vendor (what
     each paid after the cut, less the deposit, against the same tenth-and-a-copper) keep it for the auction house; so
     does a week's median of the cheapest, for something that has sold over a vendor for you before. It isn't posted
     at the old price: Flow Auctions lists it under "no price yet", looks it up first, and the rule runs again on the
     fresh price and its book;
  5. otherwise the vendor (a true junk material, never sold over a vendor).
  The same weighing guards Flow Seller for any other rule that would vendor a tradeable crafting material
  (`D.KeepSold`), except your own "sell" choice, what this house can't take (under a silver where copper prices are
  refused), and what Flow Auctions gave up on (its unsold deposits ate the gain). Every such reason ends "Flow went by:
  cheapest 50c seen 5 h ago; 1 of 1439 listed at it; past the cheapest few 4.50s; you sold 90 for 2.23s each after the
  cut in 30 days; 2774 gone an hour", so the diagnostics' bag lines show the inputs.
- **Why 30 days**: Wild Steelbloom's sales were 15-17 days old, so 14 would have missed them all; sessions are 20-80 h
  apart; and Flow already follows an item's book for 30 days after a post (`B.DAYS`). A wrong hold costs a bag slot until
  the next look at the house, and is never posted without that look; a wrong vendor sale loses the difference for good.
- **Why under an hour is "current"**: the price comes from the last whole read or search; a visit's searches refresh
  every bag item, and Flow Auctions looks again before posting anything older than 15 minutes (`AH.FRESH`). An hour
  covers walking from the auction house to a vendor; five hours (this case) does not.
- **Changed in 26.53.8** (next section): the price's book no longer has to show the same cheapest to the copper, a recent
  price decides without one unless it's far under the usual, and every hold ends at the next look.
- **Not known yet**: how often a read's cheapest is one odd unit; whether 3% (the deep price's share) is the right depth
  for a thin market (Steelbloom's 4,960 units: 149 skipped). The next saves' bag lines say what each verdict went by.

## Marked for the auction house, not listed, not sold: silk in limbo (28 Dec 2026, 26.53.8)

The player asked why Flow said to auction Silk Cloth at about 2s when a vendor pays 1.5s. Read from the save of 28 Dec 10:29 (26.53.6):
30 Silk Cloth marked for the auction house, "0 thing(s) to post", and not Flow Seller's.
- **The player's decision, 28 Dec: the strict rule stays.** What's left after the cut, with the deposit counted as lost, must
  beat a vendor by a tenth (`P.Pays`). Thin margins go to a vendor: "vending this is probably fine and not worth the extra for
  the risk". Silk at 1.97s leaves about 1.55s and needs 1.66s. Don't loosen it.
- **Why the price and its book disagreed.** The whole read ended at 10:19:45: 1.97s. The book kept of the item was from
  10:20:05: 1.96s, 18 of 12,928 at it, 1.99s past them. No search of Flow's ran then (the visit's own lines end their searches
  at 10:19:08), so it was one in the game's own window. Such a search was kept as the item's book, but never as its price.
  `SE.Matches` wanted the two equal to the copper, so the book counted for nothing. Two more ways to the same end, from the code:
  the price is rounded down and the book to the nearest copper, and the book leaves your own listings out. (It isn't a book lost at
  a reload: `ns.db.ah.cheap` kept it.) At 10:08 they happened to agree, and the same silk was the vendor's.
- **What followed.** A price nine minutes old with no book counted as weak, so your 15 sold at 2.85s held it. `P.BasisOf` gives
  Flow Auctions no price for a held item, so it wasn't listed. A look-up brought the same thin price, and the next mismatch, or an
  hour gone by, held it again: no end.
- **Now** (`SE.Weigh`): a book of the same look or a later one is the price's book. A price under an hour old decides,
  with or without one; with none, not when it's under three quarters of what the item usually goes for (`SE.ODD`: the week's
  median, else your own sales), which may be one odd listing. A look-up while you carried the item (`lk` in `ns.db.ah.cheap`)
  decides for a day (`SE.SETTLED`) however the price ages. Nobody listing it at that look (`no`): listed at what yours sold for,
  when that pays, else the vendor; a rare one, or one no vendor buys, stays and says so.
- **A second way into the same limbo, found in the code**: the learned price (`LN.Ask`) starts from the cheapest listing, the
  mark from the price past a thin few. An item with one odd 50c listing was marked at 4.50s and asked at 49c, which isn't worth
  posting, so it was left out. `P.AskHeld` keeps the plain price then. And a material held from another rule's vendor went to
  that vendor if the look said it pays (`D.KeepSold` knew only "hold").
- The diagnostics' "--- auctions" ends with "marked for the auction house, not listed", each with why (`P.LeftOut`). "TO FIX"
  is one where the mark and the list disagree; it's on the problems list too.
- **Not known yet**: whether a look the game answers with no rows always means nobody lists it (then the mark is wrong until
  the game's next answer), and whether a day is right for `SE.SETTLED`.

## Cloth held for quests nobody would be sent to (29 Dec 2026, 26.53.70)

About 170 Silk Cloth, 27 Mageweave and 10 Wool were held at level 41 for the cloth donations: level 60 quests that can be taken far earlier. Flow's
bags went by the level a quest can be taken at, the route by the quest's own. They go by the same rules now (`Q.ComingRefused`; docs/ARCHITECTURE.md).
What that changes for selling, worked out on that evening's save outside the game:

- **Wool goes to the auction house**: about 1.48s each, First Aid being past it.
- **Mageweave stays**, all of it: First Aid can use more than is held.
- **Silk stays there**, because it had been bought back from a vendor, and that choice wins. Without it, First Aid would keep some and the rest would be a **vendor's**: 1.94s asked
  against a vendor's 1.5s doesn't pass the strict tenth after the cut and deposit.
- Held stock of this kind never showed in "What your bags would bring", so that sum can grow by an update alone.

## The seller sold what the plan wanted (30 Dec 2026, 26.53.103)

"Flow Seller learned that I'm going to sell them, and so it's been selling them all." It hadn't learned anything: no choice was saved, and a sale by hand makes
none (`SellEvidence.lua` weighs only what the auction house paid). It sold 19 Silk Cloth by its own rule, "more than your professions need (23 kept)", while the crafting plan wanted 32.

- **Two sums.** The seller counted points and a quarter over; the plan counts a yellow craft as 0.6 of a point and a green one as 0.2. Now one (`ns.planKeeps`).
- **And more after its stretch** of the guide while you hold too little of what comes next: a vendor's few silver don't buy the points back. Two stacks at most.
- On that save (First Aid 201/225, Cooking 144/225): Silk Cloth 23 to 72 (32 for the plan, 40 to go on with; 31 held, none spare), Raptor Egg 39 to 47 (44 held, all
  in the bank), Mageweave Cloth 88 to 119 (9 held), Thunder Lizard Tail 0 to 15 (none held), Raptor Flesh 63 to 57 (45 held). Cost: 1 bag slot and 1 bank slot.
- The strict tenth (`P.Pays`) is as it was: it says where a spare goes, not what is spare.
- **A sale by hand makes no choice, and says so** (26.53.106, `ns.sellChoice`): "Just this once.", with "Always sell it". Only four things make a lasting one: that button, a click in Flow
  Seller, buying back at a vendor, and Flow Banker (Shift-click, Seller overrides). Each says how it came about in "--- sell choices": read that first when a player says Flow "learned" to sell something.

## What your bags would bring (29 Dec 2026, 26.53.60)

`Modules/Items/BagWorth.lua` (`ns.bagWorth`) keeps one sum of what Flow would part with now, for the gold on Flow Top Bar, its tooltip and the
route's auction house step:

- **The auction house's part** is `P.RowOf`'s price, the function `P.List` (Flow Auctions' Sell list) is made of, or `SE.Usual` (a week's median,
  else what yours sold for) where that's lower, times all you have, less the cut from your letters; never under a vendor's price.
- **A vendor's part** is the vendor price of what's marked to sell, and of what's marked for the auction house but left out of the list.
- **No price yet, or held for a look:** not counted, and said. Things to disenchant and everything kept: not in it.
- **The Gold tab's "List ... from your bags"** is the auction house's part too (`GP.ToList`, by the same `P.WorthOf`).
- Flow Auctions' Summary shows what it asks, before the cut and not capped at the usual price, so it's a little higher. The tooltip says so with Ctrl.

It asks for no verdict: `D.Follow(fn)` calls it once all are in, and `D:Inventory(breathe, true)` reads the kept ones. What the bags gained this
session (`W.Book`) stands still while an auction house, a bank, a mailbox or a trade is open, and starts anew after it.

On the save of 29 Dec 17:32: 2.96g, of it 2.42g at the auction house (9 slots; the old way said 2.62g) and 54.2s at a vendor. Flow Auctions asked 2.6g.

## Marked for the auction house, on no list (29 Dec 2026, 26.53.60)

The problem 26.53.49 couldn't explain: "marked for the auction house, but Flow Auctions doesn't list it and Flow Seller won't sell it". The save of
29 Dec 18:27 named it: four pages of the Green Hills of Stranglethorn (rule `leftover`), asked at 5s against a vendor's 3.75s. The list was right (5s
leaves 4s after the cut and the deposit, the strict rule wants 4.14s); **the mark was wrong, twice**:

- **They were never bought to resell.** Flow Trader bought 14 pages for the quest (its "for your route" deals), and the ledger's `L.Holding` answers for
  every buy. `D.ResaleVerdict` took any of them for a resale. Only a resale deal has the price it was bought to fetch (`h.resale`), so that decides now;
  the rest are judged like anything else you carry. The quest is done, so these are a vendor's. Of the 19 things that ledger still counted as
  held, one was a resale (Shadowhide Two-handed Sword).
- **A resale's mark never asked what the list would.** Nor did other rules that say "the auction house" by a price of their own. Every such mark is now put
  to the list's own code as it's decided (`D.ListRefuses` -> `P.Refuses` -> `P.RowOf`, `P.LeftOut`). What the list wouldn't take is a vendor's
  (`D.NotListed`), with the reason; what you chose to sell, not wear, stays and says so. A real resale the rule refuses is judged by the other rules first.

So the mark, the Sell list, Flow Seller, the route's count and what your bags would bring have one answer. A price of your own still lists a thing whatever
it leaves (typed or cleared, it's marked again: `P.SetYours`). What vendors refused has no vendor's price to beat (`D.VendorPays`).
The check runs inside each verdict, so it's kept cheap: nothing is asked for what the list's own rule decided, and your own sales are read only for
what the plain price wouldn't list.

Not looked into: Flow Trader can still offer a resale whose price only just beats a vendor's; its own least gain (50s) makes that rare.

## Post what you pick, and the pouch nobody read (28 Dec 2026, 26.53.24)

Asked for on 28 Dec: Maple Seeds, Stranglethorn Seeds and 53 Silk Cloth went up in the game's own window, because Flow Auctions had no way to take them.
- **Two different causes.** The silk was kept by a rule ("you bought it back before", and for First Aid), at 1.97s against a vendor's 1.5s. The seeds weren't
  kept: `ownClassReagent` had both as outgrown, to sell or auction. They lay in the profession pouch (container 5 on Forever), and `D:EachBagItem` read the bags
  0 to 4 only, so no list of Flow's had them. What sells, posts, looks prices up and marks now reads the pouch too (`D:EachBagItem(fn, true)`). The bank, the free
  slots and what a quest or craft holds don't: the pouch takes no bag slot. A row from there has `stacks = 0`, so it never makes a trip to the auction house by itself.
- **A pick** (`Items/PostPick.lua`) is a rule before every other (`postPick`, order 0.3), for this visit only and never saved. It goes past the "keep" rules, the route's
  keep list (`RK.PostKeeps`), what Flow gave up on, and the tenth over a vendor. The strict rule itself hasn't changed: it decides for everything you didn't pick.
- **It counts like any post**: the ledger, the post log and `PriceLearn.lua` get it through `P.Record`. So picks are also evidence for things Flow never lists, silk near a
  vendor's price first of all. A price or number typed on a picked row is the pick's own, not kept in `ns.db.ah.yours`.
- **How much**: the number you typed, else all of it, a few at a time where Flow does so (`P.Few`, a learned price's first lot). `row.want` says when the pick is done.
- **Not known yet**: whether the game's own window minds that the item in its sell slot is gone after Flow's post (a right-click puts it there too), and whether
  `CURSOR_CHANGED` comes for every way of picking an item up.

## Where we price, against what sold (measured 2026-12-11)

From the saved data on 0.35.916 (122 of Flow's posts from 30 Nov to 10 Dec, the mail letters, 24 whole reads):

- **What a read keeps**: per item, only the cheapest unit price (`f`, `h`), and the units and auctions
  listed at the last two whole reads. Price levels (units at each price) are kept only for watched items
  (`/flow exp watch`, four so far). So no percentile, mean or median of a past read can be worked out.
- **A neutral auction house's reads are in the Horde history.** Three whole reads (29 Nov 16:34 and 19:27,
  5 Dec 19:50) held 4,700-5,000 items against ~7,100. Only 6-7% of their prices agreed within 2% with the
  Horde reads either side (median 1.5x apart); the two on 29 Nov agreed with each other (66%). Flow keys
  prices by realm and faction, so these show in Flow Prices' chart and count as "the cheapest".
- **One sale letter can be several posts.** Commodity buyers take the cheapest units first, and our 1 + 6
  Medium Hide at 3.93s came back as one "x7" letter. A letter's time is when the mailbox was read, not
  the sale.
- **We almost never post above the cheapest, and expiries follow the item, not the price.** Of 78 posts
  with a Horde whole read at most 2 h before: 69 at or under its cheapest (60 sold, 9 expired: vendor
  gear, Hi-Explosive Bombs, Shredder pages at 4-7x the region's sale price, a claw, a writ); 9 above (7
  sold, 2 expired: a bomb at 1.00x, Rusted Chain Boots at 1.32x).
- **The leak is posting under the market.** 26 sold posts went under 0.95x the freshest cheapest Flow had
  seen: about 1.58g after the cut, at 1% under it instead. Deadly Throwing Axe 76s (48.75s against 1.30g),
  Kingsblood ~35s (posted at 1.69s seven times while reads said 2.00-2.49s: a kept "your price", see "Are pricing experiments really running?" below), Wool Cloth
  30s (the whole-silver rounding fixed in 0.35.653).
- **Medium Hide**: the Horde cheapest went 3.00s (30 Nov), 3.69 and 3.97 (4 Dec), 4.88 (5 Dec, a search),
  5.00 (7 Dec), 4.25 (10 Dec; 1,441 listed in 316 auctions). We posted 1 at 3.65s (cheapest 3.69s, sold
  within 1.2 h) and 7 at 3.93s from a read 19 h old. Flow's own search 18 s after the post saw 4.88s, so
  ours were 20% under the live price. All 7 went in one purchase. The 3.25s point in the chart on
  5 Dec is the neutral house. Region (TSM): average sale 3.36-3.69s, 420-610 sold a day.
- **Reads are too far apart to count sales.** 21 Horde whole reads in 13 days: 0.3-7.6 h apart within a
  session (13 pairs under 12 h, the shortest auction), 20-80 h between sessions. In the watched items'
  short gaps, what vanished was at the cheapest levels (Mystic Medium Armor Kit: 4 units, then 11, all but
  one at 5.94-5.97s). Bought and cancelled can't be told apart.

## Crafting to sell (measured 2026-12-11)

One character's 41 known recipes (`Recipes.lua`) against the latest Horde prices (what it makes x 0.95, less the
reagents at their own prices):
- Best: Herb Baked Egg +3.18s, Camp Chair +2.22s, Fish Bowl +1.31s, Silk Bandage +0.90s; everything else
  under +0.5s.
- Most cooking and first aid lose against selling the materials: Coyote Steak -10.8s (reagents 13.75s,
  sells 3.08s), Woolen Tourniquet -5.5s, Heavy Wool Bandage -3.6s, Dig Rat Stew -2.3s, Wool Bandage -1.8s.
- At this level crafting to sell isn't where the gold is: selling what you gather raw is. Read it again
  as recipes are learned.
- Six Blacksmithing and Mining recipes (Rough Copper Vest, Copper Rod, Copper Bracers, the two rough
  stones, Smelt Copper) are saved with no reagents and not marked `partial`, so their margins can't be read.
  Why: those windows were last read on 7 November, by a Flow from before 10 November that had no way to
  read materials on this client and no `partial` flag; they weren't opened since. From 0.35.922 a recipe
  with no materials is marked `partial` (when read, at load, and when learned at a trainer), and the
  diagnostics' "recipes read" section lists them. Opening Blacksmithing and Mining once reads them again.

## Are pricing experiments really running? (read from the code and saved data, 13 Dec 2026)

**No, not by Flow itself.** Asked "I'm not convinced you're really doing these pricing experiments", the code says:
- Flow Auctions asks 1% under the cheapest listing Flow last saw (`P.Price`; a silver under, in whole silver,
  where copper prices aren't taken), or your own price (typed in the row, `ns.db.ah.yours`), or an experiment's
  planned price (`X.Held`). Nothing ever tries a higher or lower price on purpose to learn from it.
- The experiments (`Modules/Items/Experiments.lua`, `/flow exp`) are only the ones the player starts: four so far
  (`vendorflip`, `wall`, `heavykit`, `leatherball`), the last posts on 4 Dec. Flow records every post of their
  items and what came of it; it doesn't start or vary anything.
- The one rule that moves a price by itself (`P.Raise`: ask more after a sale within minutes of posting) waits for
  the game's "A buyer has been found" chat line. **It has never been heard**: 0 of 78 posts kept since 11 Dec have
  `heard`, and no item in `ns.db.ah.posts` has `fast` or `lastSoldIn`. So that rule never fired, and every outcome
  (Flow Prices' marks, the experiments' hours to sell, `/flow posts`) comes from mailbox letters, whose time is
  when the mailbox was read. Why isn't known yet: from 0.35.1011 the auction house's own events
  (`AUCTION_HOUSE_SHOW_NOTIFICATION`, `..._FORMATTED_NOTIFICATION`, `AUCTION_HOUSE_AUCTION_CREATED`,
  `OWNED_AUCTIONS_UPDATED`) are logged as `[ah] notice ...` and any text in them that reads as a sale line is
  taken as one (`PL.Notice`). Read the log after a session with a sale to see which one carries it.
- Developer view: **Flow Price Experiments** (`/flow priceexp`, developer mode only, `Modules/Items/PriceExperiments.lua`)
  shows this answer, the experiments, each item Flow would post with where its price came from and the data behind
  it, and the latest posts.

### Kingsblood: why 5 at 1.69s "never sold" when 2 at 1.69s had

From the saved data (account `Flow.lua` and the character's own, saved 13 Dec 22:06; the post log, ledger and FlowPrices):
- **Every Kingsblood post but the last was at exactly 1.69s**: 1 Dec (4), 2 Dec (20, 38), 4 Dec (10, 1), 5 Dec (8),
  7 Dec (2), 13 Dec 09:14 (5), all by Flow Auctions (`src = "flow"`). Flow's own price follows the cheapest seen
  and was never 1.69s after 1 Dec (reads 2.00s to 6.69s). With no experiment holding Kingsblood and no purchase of
  it, the only way Flow Auctions posts one fixed price for twelve days is **a "your price" kept in the row**
  (`ns.db.ah.yours[3356]`, "kept until you change it or empty the box"). It isn't there now: the boxes were emptied
  before the 22:02 post, which went up at Flow's 2.62s. The table doesn't keep when it was set, so this is read
  from the pattern, not seen; from 0.35.1011 each post keeps where its price came from (`how`: yours, exp, flow;
  `/flow posts` says "your price"). The 0.35.917 note above ("cause not known yet") is this.
- **The 2 that sold**: posted 7 Dec 12:27 at 1.69s (cheapest seen at 12:26: 2.45s); the sale letter was read
  10 Dec 19:56 (when within those 3 days it sold isn't known: no sale notice is ever heard, above).
- **The 5**: posted 13 Dec 09:14 at 1.69s. The search two minutes before showed 2,145 listed, the cheapest 3.48s
  (25%: 3.65s): ours was 51% under every other unit. On a commodity house a buyer takes the cheapest units first,
  so the first purchase of any Kingsblood takes ours. At 21:56 the cheapest was 2.65s (1,541 listed): the market
  moved and units went. Flow's data can't say whether ours sold: no letter was read after 09:14 and no notice is
  heard, so the post log says "open". Flow's book leaves your own listings out, so it can't see them either.
  If the game's own Auctions tab still lists them, that is something Flow's data doesn't explain; check it there.
- What doesn't explain it: being undercut (nobody was under 1.69s), a high price, or the auction's length (24 h;
  not expired by 22:06).

### Medium Leather at 1.47s

Your price (`yours[2319] = 147`). Flow's book at the 21:57 post: cheapest 86c, 1,949 listed, **1,700 units under
ours**. 1 at 1.00s and 4 at 1.47s sold between 10 and 13 Dec (letters read) while the cheapest was 0.79-1.02s: a
buyer of many units sweeps every cheaper unit first, so a price above the cheapest sells only after those 1,700
go (or a buyer takes that many at once). The 8 at 1.47s are a fair test of that; the post log will say.

### What a real pricing experiment would need (built in 26.52.69: "Prices Flow learns by itself", above)

1. **Hear sales.** Find which event carries "A buyer has been found" on Forever (the `[ah] notice` lines); without
   it there is no time-to-sell, only mailbox times.
2. **See our own listings** (built in 0.35.1038, `Modules/Items/OwnedAuctions.lua`: read at each visit and after each post; posts and ladder rungs get `upAt` and `soldSeen`, a sale time to within two reads; what the Forever client's entries hold is logged as `[ah] owned: ...` to check the price matching). Read the game's owned auctions (`C_AuctionHouse.GetOwnedAuctions` or the owned-auction
   events) at each visit: which of ours are still up, so "unsold" is known before the letter.
3. **Arms, chosen by Flow.** For an item with steady sales (the market view's gone-an-hour), post alternate
   batches at prices from a small set relative to the book (the cheapest -1%, the 10% price, the 25% price), one
   arm per post, recorded with the post (`how = "exp:<arm>"`). Small batches, a cap on the gold at risk.
4. **Score each arm** by gold an hour after cut and deposits (sold units x price x 0.95, less deposits lost,
   over hours listed), with at least ~10 posts an arm before moving the default.
5. **Show it** in Flow Price Experiments: arms, posts, sold within 24 h, hours to sell, gold an hour.
Until 1 and 2 exist, step 3 would produce numbers that can't be trusted.

### The first experiment Flow runs: Flow Price Ladder (0.35.1027)

"I have hundreds of Peacebloom and hundreds of Mageroyal. What if we did a stack of 20 at different price intervals
so we could learn?" Built from the proposal above (`Modules/Items/PriceLadder.lua`):
- Flow Auctions, Sell, a row's **Ladder** button: N stacks of S from low to high. Flow offers S = the item's stack
  (20 at most), N = how many stacks you hold (8 at most), prices from 90% to 160% of the cheapest Flow saw, evenly
  spread (`LD.Rungs`, `LD.Defaults`); all four are editable in Flow Price Ladder.
- (26.52.35) No more rungs than your stacks make (`LD.Plan`): the last may go up short, and the prices are spread over
  the rungs there are. The window says "Uses all 4." or "Leaves 2 in your bags.". A rung is done once the auction house
  has taken it; one that didn't go up stays the next.
- Each press of the row's Post button posts the next rung ("Rung 3/8"): one post a click, because the game takes a
  post only from a click (a hardware event). Whether Forever would take more than one a click isn't tested.
- Rungs are matched to the ledger (`ledgerEntry`): a post at the rung's very price posts it (the game's window counts
  too), a sale letter at its price (within 1c) sells it, an expired or cancelled letter brings back the oldest rung
  still out. `/flow ladder` and Flow Price Experiments list each rung.
- Once all are back, the highest rung that sold is the item's price in Flow Auctions ("Learned: sells at up to 1.6s
  within 12 h (8 rungs, 13 Dec)"), unless your own price or an experiment's stands. "Within 12 h" is the auction's
  length: an auction only sells before it expires.
- **What it can't know yet**: sale times. The "A buyer has been found" line has never been heard, so a rung's time is
  the letter's (when the mailbox was read). It learns the highest price that sold, not how fast. Also, a commodity
  buyer takes the cheapest units first: the low rungs sell first by construction, so the top rung that sold shows
  what buyers would pay when the cheaper ones (ours and others') were gone, within one auction's hours. Read it as
  "sells at up to", not "sells fast at". The ladder learns only when every rung is back, so read the mail.
## The experiments (posted 2026-12-02, about 23:00, 48-hour auctions)

`/flow exp` in game shows each one's posts, sales, hours to sell and deposits.

| Experiment | Item | Bought | Posted | Hypothesis |
|---|---|---|---|---|
| `vendorflip` | Formula: Enchant 2H Weapon - Lesser Intellect | 1 at 5.26s (Nata Dawnstrider) | 1 at 18.7s | Limited vendor stock sells for 3-5x |
| `vendorflip` | Strong Fishing Pole | none (sold out) | - | (same; buy when Sewa restocks) |
| `wall` | Pattern: Mystic Medium Armor Kit | 3 at 4.76s (Mahu) | 1 at 9.8s, 2 at 29.9s | Listings at 3x make one just under the cheapest sell faster (8 were listed, cheapest 9.9s) |
| `heavykit` | Pattern: Mystic (or Forceful) Heavy Armor Kit | 1 at ~19s (by mistake) | 1 at 24.9s | With few listed, someone pays over the cheapest (20.4s); if unsold, repost just under it |

To read the results: `tools\read-diag.ps1` after a reload (the experiments, the trades and the
mailbox are in it), and the next day's public prices for how many sold across the region.

### Results (read 2026-12-04)

| Experiment | Result |
|---|---|
| `vendorflip` Formula: Enchant 2H Weapon - Lesser Intellect | Sold in 19.9 h for 17.8s after the cut, bought at 5.26s: **+12.5s**. Confirmed. |
| `heavykit` Pattern: Mystic Heavy Armor Kit | Sold in 19.8 h for 23.7s, bought at ~19s: +4.7s. Few listed, someone paid over the cheapest. |
| `wall` Pattern: Mystic Medium Armor Kit | The offer just under the cheapest sold in 19.8 h (9.31s, bought 4.76s: +4.5s); the two "anchors" at 29.9s came back unsold. **Anchoring didn't help**: drop it. |

- **A good flip gets copied.** The formula sold at 19-24s on 2-3 Dec; on 4 Dec there were 55 listed at
  9.96s from 55 sellers. Still about +4s each after the cut at 9.96s, but thin, and it'll go thinner.
  Rule: rotate between flips, and before buying check how many are listed (over ~10 at under 2x the
  vendor's price: skip it this time).
- **Gathering is the steady earner**: +9.72g over vendoring across 116 sales (4 Dec). Best: Medium,
  Light and Pristine Leather, Stranglekelp, Earthroot, Wild Steelbloom, Coal, Spider's Silk, Clam Meat,
  Shredder Operating Manual pages (12: 19s for 2), a Journeyman Textiles crate (20.9s).
- **Still losing**: Hi-Explosive Bomb (5 unsold, -37.5s in deposits), plain vendor gear (Tanned Leather
  Belt 15 unsold, Round Buckler 26 unsold), Eggscilloscope Prototype (19 unsold). Don't post these.

## Experiment: `leatherball` (picked 2026-12-04)

Orgrimmar's supply vendors, read from Wowhead Forever (stock 1 = limited), against the region's public
prices (2026-12-04) and Flow's own reads of the realm:

| Item (vendor) | Vendor | Region avg sale | Sold/day | Realm now | Verdict |
|---|---|---|---|---|---|
| Pattern: Heavy Leather Ball (Tamar) | 20s | 37.4s | 3.7 | 26 listed, all at 99.98s+ (28.9-35.9s ones gone) | **picked** |
| Recipe: Free Action Potion (Kor'geld) | 18s | 22.8s | 10.7 | 68 listed, from 30.7s | crowded: skip |
| Formula: Enchant 2H Weapon - Lesser Intellect (Kithas) | 4.73s | 12.4s | 8.2 | 55 at 9.96s | crowded |
| Pattern: Blue Overalls (Borya) | 3.55s | 7.6s | 4.6 | from 7.99s | small (+4s): a later test |
| Recipe: Elixir of Superior Defense (Kor'geld) | 1.3g | 1.66g | 6.4 | from 1.56g | over the 50s risk limit |
| Schematic: Thorium Widget (Sovik) | 1.26g | 1.61g | 2.7 | from 1.79g | over the limit |
| Pattern: Lavender / Pink Mageweave Shirt (Borya) | 35.6s | 63-66s | 1.5 | from 99.99s | slow sellers (rate 0.16) |

Also limited: Formula: Enchant Chest - Minor Intellect (3s, sells ~4.8s), Pattern: Blue Linen Vest
(1.77s, ~5.7s), Pattern: Red Woolen Bag (4.44s, ~7s), Schematic: Red Firework (18.9s, 0.5 a day).
Unlimited at Tamar: Pattern: Mystic / Forceful Medium Armor Kit at 5.29s (Mahu in Thunder Bluff sells
the Mystic one for 4.76s; it sold at 9.31s).

**Hypothesis:** when a reseller has bought up a recipe's cheap listings and walled it at ~1g, one
listing at about half (49.99s) sells within 48 hours. Bought at 20s: +27s after the cut if it does.
If it comes back unsold, repost at 35s (the region's usual price): still +13s.

**How:** buy one from Tamar (Leatherworking Supplies, Orgrimmar); `/flow exp start leatherball | walled at
1g, one at half sells within 48h`; `/flow exp add leatherball test` + shift-click it + ` at 49.99s`; then
Post next lists it at 49.99s (since 0.35.725 an experiment's item is held: no vendor sale, no posting at
Flow's own price). Posting it yourself in the game's window works too; the experiment records both.

## Experiment: two houses (agreed 2026-12-30, not started)

Tries "Cross-faction prices at the camp's neutral house" ("Other opportunities, ranked", below) by hand. Flow has nothing built for trading between houses.

**Direction:** buy at the neutral house, sell at the Horde's (5% cut, the normal deposit). The other way pays 15% and the
neutral deposit ("Two houses, two sets of fees", above).

**What:** two items, about 10 of each, about 1g in all. Bought only on a trip the player makes anyway, after the riding lesson.

| Item | Neutral, cheapest (29 Dec 23:24) | Horde, cheapest (30 Dec 00:43) | Horde, usual | Go only if the Horde's is still |
|---|---|---|---|---|
| Tiger Meat [12202] | about 6.7s (139 at the cheapest) | 9.40s, a deep book at 9.4 to 9.7s | middle about 6.45s since 29 Nov; 6.9 to 9.5s in the last days | 8s or more |
| Red Wolf Meat [12203] | 3.0 to 3.2s (894 up in 148 auctions) | 18.97s, **a spike**: 25 auctions left of 322 two days before | middle about 2.9s over a month | 5s or more |

At those limits, sold at the limit less 5%: about 90c each on Tiger Meat bought at 6.7s, about 1.5s each on Red Wolf Meat bought at 3.2s. One that comes back unsold loses its deposit too.

**What it answers:** is the gap still there when the goods arrive, how long do they take to sell, and what is left after the cut
and the deposit. Write down for each: paid each, the Horde's cheapest on arrival, posted at, sold when, what the letter paid.

**Don't trust one read against another.** Comparing single whole reads overstates gaps: an odd low or high read looks like one. Compare
with the item's usual price at the house where it would be sold. Of 5,065 items read at both houses that night, the neutral
cheapest was a middle of 1.66x the Horde's (quartiles 1.15 and 3.62), mostly thin gear listings. For goods with a measured Horde
rate, buying neutral to sell Horde left 2 to 30c each. All of these are asks, not sales.

**Not known:** how long mail takes between your own characters on Forever (the player will mail one item to an alt), and whether the
neutral auctioneer by the Crossroads shows the same listings as Booty Bay.

## The routine (from 2026-12-04)

What we keep doing because it pays, and how each next idea is tested:
1. **Every town visit**: post what you gathered (leather, herbs, cloth, ore, crates, manual pages) with
   Post next (Flow Auctions' bar, 0.35.724). This is most of the profit, and costs nothing but clicks.
2. **One vendor flip at a time**: a limited-stock recipe or pattern from a city vendor, bought only when
   few are listed; posted just under the cheapest. Record it as an experiment (`/flow exp`) and stop
   once it's crowded.
3. **One new test a week**, small (under 50s at risk), with a written hypothesis: the next candidates are
   other cities' limited vendor recipes (Orgrimmar, Undercity) and the cooking materials that sold well
   (Clam Meat at 5x the vendor).
4. **Read the results** after the next reload (`/flow exp`, `/flow trades`) and write them here: keep what
   paid, drop what didn't, try the next one a little better.

## Buying to level a profession (0.35.1027)

(26.53.98: shown as an aim and a tick, "Buy what's missing at the auction house". "Level it fast" below is that tick on, with
"Push to the cap" for the whole way up, or with "Keep pace with my level" up to your level's skill; "as I go" is it off.)
Each profession has one choice (`Modules/Crafting/ProfChoice.lua`, Flow Professions' rows): **Level it as
I go**, **Level it fast** or **Not now**. Only "Level it fast" makes buying steps: the Crafting Plan's
"Buy N X at the auction house" (`craftbuy`, read by Flow Auctions' Buy view) and the skill plan's
auction step for a material with no other source (`SP.NeedWhy` says why otherwise). "As I go" is the
contributor's "don't tell me to buy"; "Not now" sells the materials (`P.ForGold`, read by
`Disposition.lua`'s `professionMaterial`). A saved choice beats the old ticks (`prof.gold`,
`prof.keepFor`), which follow it for what still reads them.

On Fast (0.35.1027) the path aims at the cap (`SP.Pace` returns `SP.FAST_TARGET`, callers cap it), every stage
is shopped for and a recipe sold as an item too (`CP.Shopping`'s `whole`), up to `CP.FAST_SHARE` of your gold.
`PC.FastPlanOf` adds it up: each material at the cheaper of a vendor and the auction house, recipes at the
trainer's price read from its list (`RS.Row`) or the recipe item's price; no price seen is counted, never guessed.

## Where a profession's materials are bought (1 Jan 2027, 26.53.198)

`Modules/Nav/BuyWhere.lua`: what to buy and whether from a vendor or the auction house stays `BuyWays.lua`'s choice; *where* is the route's. At most 3 minutes out of the way (`SA.SECS`), 10 for a
profession professions mode raises (`SA.MUST_SECS`), flights counted. Passing none, it waits. The saving weighed by BuyWays still goes by the houses of the continent you're on.

## Buying ahead for the route (1 Jan 2027, 26.53.189)

"Flow should have just told me stop and pick up these mats." In Thunder Bluff, beside its auction house, the route said to fly to Gadgetzan to a cook who asks for 12 Giant Eggs, 10 Zesty Clam Meat and 20 Alterac Swiss. All three
were for sale where the player stood, for about 95s. Buying was a rule of its own for recipes, for materials and for quests already in the log; nobody looked at what a step further on would ask for.

Now one rule looks along the route (`Modules/Nav/ShopAhead.lua`, docs/ARCHITECTURE.md "Shopping ahead"):

- **A profession you're raising, with buying on:** always bought, when you can spare it (`RD.Spare`, less the lessons on the route).
- **Any other quest:** only when price + the way there costs less than the time gathering takes, at what your hour brings (`BW.PerHour`); never over what the quest gives; not when its things come along with other steps.
- A thing just found far over its usual price (`T.DearOf`) isn't bought there. All of a step's things go to the one house with a price for the most of them, then the cheapest.
- Once a step has come up, a price that moves a little doesn't take it away; too dear for your purse does.
- A profession with nothing chosen for its buying follows the switch while it's raised (`PF.Buying`, `PC.Aimed`); a choice made by the player stays.

## A vendor or the auction house (31 Dec 2026, 26.53.129)

"It's only 48 silver. It seems like, isn't that something I can buy at a vendor? or no? can we go get the heavy silk bandage?"
In Thunder Bluff, First Aid 201: Manual: Heavy Silk Bandage was a trip to Dustwallow Marsh (22s there, 23.9s at the auction house,
117 listed), and Manual: Mageweave Bandage was on the route twice (50s and 46.9s, 109 listed). Prices alone were compared, and two
plans each made a step. Recipes a vendor sells are resold in number near the vendor's price, so for these the way decides, not the price.

The rule (`Modules/Nav/BuyWays.lua`), for every recipe and material of a profession that may buy at the auction house:

- In all = the price + the time there and back x what an hour brings. The hour: your zones of the last 7 days, luck left out
  (`F.Week`, `F.Luck`), once an hour's worth is known; until then 2.5s a level (1g at level 40). In this save it comes to about 2.3g,
  so ten minutes cost about 38s.
- The time is from where you are, or from a step you go to anyway, whichever is nearer; long ways as flown (2 minutes and 30 yards a
  second), 15 minutes one way to another continent. What one vendor sells shares one trip, and so does all the auction house has.
- A trip of its own (over a minute) must also save 10% of the price.
- Never at the auction house: over 1.5 times the vendor's price and 20s or more above it. 95s and 1.8g listings of a 22s manual have
  been seen.
- No price seen at your own side's house: the vendor. The neutral house counts only while you're in its town.
- A vendor with limited stock (`limited` in `itemSource`): the trip counts twice, and the step says "may be sold out".
- The way chosen stays unless the other is 15% cheaper in all.
- What you hold isn't bought (26.53.135): a recipe in the bags, the bank or the mail is off the list (`CP.HoldsRecipe`), and what's in the
  mail comes off either way's need. On 31 Dec the manual bought at 16:00 was on the route again at 16:08 and 16:21: the shopping
  list asked only "known yet?", and First Aid 201 can't learn it before 210.

The same afternoon the other manual, Heavy Silk, stood at 25.9s in Thunder Bluff and about 22s at the vendor, with a quest 1,330 yards
from that vendor on the route. That's four minutes there and back, about 15s of time, for 4 silver: bought where you stand. With the quest
150 yards from the vendor it's the vendor, and so it is when no auction house is near.

This is about buying only: the 10% rule for selling (`P.Pays`) has nothing to do with it. "--- buy steps" lists each thing's two ways.

## The camp's house was kept as our own (31 Dec 2026, 26.53.136)

Read at 15:59 in Thunder Bluff: 300,081 listings, Manual: Mageweave Bandage 48.9s (9 found at the press). Read at 16:22 at the camp by the Crossroads:
43,185 listings, the same manual 1.95g (6). Both went into the Horde's prices, because Flow told a neutral house by its zone and
knew only the three goblin towns.

- **The auctioneer's side tells.** `UnitFactionGroup("npc")` said "Horde" at 23 of 23 visits in two Horde cities, and nothing at Booty
  Bay or the camp. So an auctioneer who is there and has no side is a neutral one (`AH.HouseOf`, `Modules/Items/NeutralHouse.lua`);
  a map where one said our side is never taken for neutral.
- **Not measured yet:** the cut and deposit at the camp. Flow takes them, and the listings, for the same as Booty Bay's. The first
  post or sale from there says ("--- posts", "what each auction house keeps").
- Prices read there before are moved once (`NH.PutRight`), by the times the camp's window opened. An older visit no longer in that
  list stays in the history.
- Any price for a plan is `AH:PriceAt(id)` or `BW.Prices()`, never `AH:Price(id)`, which is the open house's.

## Research: gold on Forever (2026-12)

"How are people making money in Forever? ... We have these waylaid crates that keep coming in. It seems like we're
selling all the items that can go into those. Should we be turning those in? Are there ... opportunities ... we're
missing ... because we just don't know certain pieces of information?" Researched on 20 Dec 2026: the web (guides,
Wowhead and its comments, the Blizzard forum; Reddit's search wasn't reachable), and the player's own saved data
(the save of 20 Dec 16:37 on 26.51.5: a level 35 Horde druid, Herbalism 195, Skinning 225, Cooking 140, First Aid
194, Fishing 82; 23.6g; the Horde house's whole read of 20 Dec). **Research only: nothing below is built.**

How to read it: **[game]** is read from the player's saved data or Flow's own price reads (this realm, Horde house);
**[web]** is a guide or comment, with its date; **[Classic]** is how Classic or Season of Discovery work, not
confirmed on Forever. A price is the cheapest listing at the last whole read unless it says otherwise: one cheap
listing can make it low, so treat a single number as a hint and the ledger's sales as the evidence.

### What Forever is, for gold

- A Classic-era world (level cap 60, patch 1.60.1 on 9 Dec) with its own systems: an account-wide **Legacy** tree
  (points from 65 challenges, 16 a character; perks for gathering, vendors and Favor), **Scarce** gathering materials,
  Durotar Supply and Logistics / Azeroth Commerce Authority (**crates, Merchant's Favor, Craftsman's Writs**), library
  books, a new levelling zone for the 30s-40s, and quest gold from level 48 (hotfix of 10 Nov). [web: warcraftmaps.com/gold
  and /legacy, updated 26 Nov-16 Dec; Wowhead's Durotar guide, 9 Dec]
- The auction house is the **newer, commodity kind** (`C_AuctionHouse`): a buyer of herbs or leather takes the cheapest
  units first, whoever posted them. [game: this file, "Where we price, against what sold"] One guide says it is
  "identical to Classic" (48 h listings); that's wrong for this client. [web: world-of-warcraft-forever.wiki, 14 Sep]
- There's a **neutral auctioneer at the Durotar Supply camp** outside the Crossroads, which takes turns with a banker
  every three days. [web: Wowhead Durotar guide and a comment, Dec] Flow keeps neutral prices apart since 0.35.919.
- The goal in front of this character: **Apprentice Riding at 40 costs 100g** (90g at Honored with the trainer's
  faction). [web: warcraftmaps.com/gold, citing Method, 20 Nov] The character has 23.6g at 35. [game]
- Most "gold guides" are written by sites that sell gold or boosts (misti.services says so in its FAQ; overgear,
  mmonster and others sell it); their numbers have no source and often contradict each other. Two sites were useful:
  warcraftmaps.com (farms, Legacy, crate ranking; its gold-an-hour figures are worked out from Classic drop rates, and
  its Stranglethorn herb loop "has not been played in Forever") and Wowhead's Forever guides.

### Waylaid Crates: what they are and what a turn-in pays

- **Drops**: from creatures level 10 and up and from chests, anywhere, including dungeons; no rate is published ("one
  to three" by level 20 is one writer's guess). [web: zockify 18 Dec, method.gg 3 Nov, games.gg 21 Nov] Reading the
  label turns it into a crate of one kind; **an unfilled crate is tradeable** (the player sold two: Journeyman
  Textiles 20.9s, Journeyman Parts 51.3s, no deposit taken) [game]; a **filled** crate is a soulbound Sealed crate
  [web: games.gg].
- **Thirty kinds**, each filled with *one* bundle from its list: herbs, ore, textiles (cloth and leather) and
  curiosities (enchanting dust) are "gathered"; fabrics, ingots and parts are "crafted". The herb ones:
  Apprentice 20 Peacebloom / 20 Silverleaf / 10 Earthroot / 10 Mageroyal / 10 Briarthorn; **Journeyman** 10 Stranglekelp /
  10 Bruiseweed / 10 Wild Steelbloom / 10 Grave Moss / 10 Kingsblood; **Earthly Expert** 20 Liferoot / 10 Fadeleaf /
  10 Goldthorn / 10 Khadgar's Whisker; **Flowering Expert** 10 Wintersbite / 10 Firebloom / 20 Purple Lotus / 10 Arthas'
  Tears; Earthly Artisan and Flowering Artisan (Sansam, Sungrass, Blindweed, Ghost Mushroom, Gromsblood; Dreamfoil,
  Silversage, Plaguebloom, Icecap). Leather: Apprentice Textiles 20 Light Leather (or 40 Linen); Journeyman 20 Medium
  Leather (or 20 Wool, 40 Silk); Expert 20 Heavy Leather (or 40 Mageweave); Artisan 20 Thick or 20 Rugged Leather.
  [web: zockify, method.gg and talentsforever.com agree on every count; the player's two crates read the same, game]
- **A turn-in at Dokimi** (Crossroads, 50.1, 29.3) pays **Merchant's Favor and a little silver, no XP, no
  reputation**: Apprentice 5 Favor (white) / 10 (green), Journeyman 10 / 20, Expert 15 / 30, Artisan 20 / 40
  (unconfirmed); about 2.5s / 5s / 7.5s of silver. [web: Wowhead 9 Dec (Apprentice, Journeyman only), zockify, warcraftmaps;
  silver from games.gg and timesaver.gg] The player's own Sealed Crate turn-in recorded 0 XP. [game: quest journal]
  The doubling is said to be for green crates (zockify, Wowhead) or for crafted ones (talentsforever): not settled.
- **One-time quests**: Shipping Label (after the first crate) 2,000 reputation, 50 Favor, about 660 XP (the player got
  656 at level 33) [game, web]; **You're Hired!** (3 more crates) 3,000 reputation, 25 Favor, a Sealed Journeyman Writ;
  **Special Deliveries** (3 writs) 4,000 reputation, 30 Favor, a Sealed writ of your choice. [web: Wowhead 9 Dec] The
  player has done the label and 1 of 3 for You're Hired!. [game: crates section]
  A writ begins a quest of its own that asks for the writ and one made thing, handed in to a customer (174 of them, asking for level 10, 20, 35 or 55).
  [quest data] It doesn't say how many; the Lesser Mana Potion one asked for 1. [game: 31 Dec] The profession isn't needed when you buy the thing.
  [web: rankedboost, theclick.gg] A writ's item number is its quest's + 169,800 for the five compared (94213 -> 264013); Flow asks the quest data instead.
- **What a writ costs is its writ, its thing and the trip.** Each has a customer of its own: Lesser Mana Potion to Ash'alari in Ashenvale (2,345 yd from
  the camp by the Crossroads). [game: 31 Dec, 16:39] Prices that day: that writ 98s, its potion 29c; Blue Glittering Axe writ 2.9s, the axe 3.8g; Major Rejuvenation
  Potion writ 9.7s, the potion 2.22g. **The cheapest writs are the bad buys:** their thing costs gold. At the neutral house, writ + thing: Gyromatic
  Micro-Adjuster 1s + 14.98s (one listed), Lesser Invisibility Potion 19.98s + 4.45s, Crafted Solid Shot 24.97s + 0.08s, Elixir of Defense 23.06s + 4.99s. [game: 16:22]
- **What they pay:** You're Hired! and both sealed crates gave 0 XP at level 43. [game: quest journal, 31 Dec] What a writ or Special Deliveries gives in XP and
  gold isn't known: the diagnostics' "writs" now has the game's own answer for each writ in the log. The quest item stays in the bags when its quest is abandoned. [game]
  So Flow leaves them to the player and offers unwanted ones for sale (26.53.139, `Modules/Quests/Writs.lua`).
- **The filled crates** seen so far: Sealed Journeyman Crate [248766] and Sealed Expert Crate [248767], white, soulbound, class Junk, no
  vendor price. [game: bags, 31 Dec] The hand-in is a repeatable quest, "A Sealed Crate"; the quest data has nine of that name at the same
  NPC and none says which crate it takes. [quest data] Both counted for You're Hired! when handed in on 31 Dec. [game]
- **Reputation** comes from writs (175 / 225 / 300 since 8 Dec; one-time per writ per character now, they were daily),
  the two quests, and from Friendly a Forged Delivery Receipt (15 Favor) stuck on any empty crate: 50 reputation.
  [web: Wowhead 9 Dec; forum 16 Nov] One player's route to Honored cost 40-60g. [web: Wowhead comment, 17 Nov]
- **What Favor buys**: recipes for Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, Leatherworking, Tailoring
  (30-240 Favor, many need Friendly or Honored), certifications at skill 300 (1,000), a toy (1,200, Honored), a pet
  (1,500, Revered), the Pack Kodo (6,000, Exalted), a tabard (200, Exalted). **Favor isn't tradeable and the recipes
  bind on pickup**, so Favor never turns back into gold. [web: Wowhead, talentsforever; the recipe tooltips say
  "Binds when picked up", Wowhead's item data]
- **For this character the only Favor buys are the Cooking smoothies**, and they are worth having: each is a mana
  drink that makes you well fed **with 5% more experience from kills** for 15 minutes. Venomous Smoothie (Cooking 25),
  Slimy Smoothie (100), Mrrggl Smrrthle (125): 30 Favor each; Calcified Smoothie (180, Friendly) 60; Spicy (200) 60;
  Wicked (250) 90. Their materials are cheap things this character carries or sells (Sweet Nectar, Hot Spices, a
  Large Fang; Spider Ichor; a Murloc Fin). [web: Wowhead item data and Durotar guide, read 20 Dec] Flow already lists
  them as "not learned; not on the trainer's list". [game: held materials] Its other professions are gathering ones.

### The crate verdict: sell, except for the Favor you'll spend

What the crates and their fills fetch here (Horde house, whole read of 20 Dec; [game]):

| Crate (empty) | Price | Cheapest fill here | Fill cost | Turn-in pays |
|---|---|---|---|---|
| Journeyman Herbs (in bags) | 36.0s | 10 Bruiseweed (28c) | 2.8s | 10 Favor, ~5s |
| Earthly Expert Herbs | 39.0s | 10 Khadgar's Whisker (1.79s) | 17.9s | 15 Favor, ~7.5s |
| Flowering Expert Herbs (in bags) | 1c | 20 Purple Lotus (3.33s) | 66.6s | 15 Favor, ~7.5s |
| Apprentice Herbs | 25.9s | 20 Silverleaf (10c) | 2s | 5 Favor, ~2.5s |
| Journeyman Textiles | 19.3s | 20 Medium Leather (1s) | 20s | 10 Favor, ~5s |
| Expert Textiles | 10.5s | 20 Heavy Leather (50c) | 10s | 15 Favor, ~7.5s |
| Journeyman Parts | 40.1s | (crafted parts) | - | 20 Favor |
| Fabrics (Apprentice / Journeyman / Expert / Artisan) | 2.69g / 69s / 1.09g / 1.68g | (cured hides, bolts) | - | crafted: said to pay double |

- **The pattern**: an empty crate sells for about what its Favor would cost someone to get another way, so **a crate
  with a cheap fill is worth a lot empty, and one with a dear fill is worth nothing** (Flowering Expert Herbs: 1c here,
  1,916 listed on one EU house [web: timesaver.gg, 20 Dec]). Other sites see the same: Journeyman Herbs 42-50s, Earthly
  Expert Herbs 41-50s, Expert Textiles 3-5s. [web: outof.games (US Alliance), timesaver.gg (EU Horde), 20 Dec]
- **Journeyman Herbs, the one in the bags**: sold empty it brings **34.2s** after the cut (no deposit on crates).
  Filled with 10 Bruiseweed and turned in it brings 5s and 10 Favor, and costs the 34.2s it would have sold for and
  2.8s of Bruiseweed: **about 32s for 10 Favor, 3.2s a Favor**. The herbs themselves are a small part of it.
- **Flowering Expert Herbs, the other one**: worth nothing empty; filling it costs at least 66.6s (20 Purple Lotus, which
  this character can gather from Herbalism 210 [Classic]) for 7.5s and 15 Favor: **about 3.9s a Favor**. Don't fill
  it for Favor; it's a throwaway crate for a Forged Delivery Receipt (50 reputation, from Friendly) or the cheapest
  way to count one of You're Hired!'s crates if its fill is gathered anyway.
- **The herbs Flow sold that a Journeyman crate takes** (ledger, since 30 Nov): Kingsblood 106 for 1.71g (1.6s each),
  Bruiseweed 83 for 62s (75c), Stranglekelp 18 for 36.7s (2.0s), Wild Steelbloom 25 for 17.3s (69c); a crate's bundle
  of 10 is 6.9s-20s at those prices against the turn-in's 5s. Selling them was right for gold: each bundle put in a
  crate would have bought 10 Favor for 2-15s, and Flow had no use for Favor. [game]
- **Verdict**: **sell**: the empty crates whose price is over a few silver, and the herbs, leather and cloth. **Turn in**
  only for Favor that will be spent: here the smoothie recipes (90 Favor for the three this character can learn now, 150
  with Calcified, 300 for all six) and You're Hired! (2 more crates: 3,000 reputation, which makes Friendly, the
  Calcified Smoothie's requirement, plus 25 Favor and a Sealed Journeyman Writ). The player should already hold about
  60 Favor (50 from the label, 10 from the one crate) [inferred, not read: Flow doesn't read currencies], which buys two
  of the three smoothies now. Fill with the crate that gives Favor cheapest: a crate worth little empty with a cheap
  fill (Expert Textiles, 10.5s, with 20 Heavy Leather: 0.9s a Favor at today's cheapest 50c, 3.1s at the 2.2s Flow sold
  it for), never the Journeyman Herbs crate that sells for 36s. Gold given up for all 300: about 10g at 3.2s a Favor, a third of that for the 90.
- What would change it: a crafting profession (Favor recipes for it, many at Friendly/Honored), a Legacy rank in
  Performance Bonus (a 5-15% chance of double Favor per turn-in), or a change to Favor (Blizzard said on 19 Nov they're
  looking at it).

### Other opportunities, ranked

Gold an hour is a guess unless it says measured; Flow's farming log holds only 0.4 hours (1.04g an hour, Desolace).

1. **Sell every empty crate worth more than its Favor to you** (see above). 20s-2.7g a crate when one drops, no extra
   time; the player's two sales made 72s. Confidence: high for price (own sales, three sites agree on the pattern),
   unknown for how often they drop. Flow needs: a crate verdict with the numbers (below); today Flow Auctions keeps the
   Journeyman Herbs crate in the bags as "use it" ([game]: `unsellable`).
2. **Scarce materials: Frilled Lichen.** The best-paid thing this character gathers: 5 sold for 1.98g (39.6s each),
   cheapest now 36.8s, about 320 gone an hour on the house [game: ledger, market]. Pristine Leather, the skinning one,
   sold 6 for 9.82s (1.6s) [game]. Both are "Scarce" items (Wowhead item data). The Legacy perk Bountiful Harvest raises
   the chance of Scarce materials from Herbalism, Mining and Skinning by 20% a rank, up to double [web: warcraftmaps
   /legacy, 26 Nov]. Not known: which herbs give Lichen and how often, and the player's Legacy ranks. Flow needs: the
   farming log to count Scarce drops per node kind and skill; a diagnostics line with the Legacy perks taken.
3. **A herbing loop in Travel Form** at Herbalism 195-225: Fadeleaf 3.4s, Goldthorn 3.15s, Khadgar's Whisker 1.79s,
   Liferoot 1.35s, Kingsblood 0.5-1.6s, Purple Lotus 3.33s (210) [game: prices]; Fadeleaf about 4,400 gone an hour,
   Liferoot 1,400 (from 0.2 hours of looks: a hint) [game: market]. warcraftmaps' northern Stranglethorn loop (Grom'gol to sell) [web, 26 Nov; Classic node
   data, not played on Forever]. Guess: 2-4g an hour with skinning on the way, plus Lichen; low confidence until the
   farming log has an hour of it. This is the only listed way to the 76g still needed for riding at 40.
4. **The smoothies (experience, not gold)**: 5% more kill XP while well fed, for 30-90 Favor each (above). Confidence:
   high that the buff exists (item data); its worth depends on how much of the XP comes from kills (Flow's XP bonuses
   section measures that).
5. **Things Flow keeps that sell**: 12 Deviate Fish kept as food (3.34s each at the house, 4c at a vendor: about 38s),
   7 Carved Centaur Totems kept because vendors won't buy them (7.7s each: about 51s) [game: inventory]. The totem is "a
   universal currency among the centaur of Desolace" [Wowhead item data]: what it buys isn't known, so look before
   selling. Confidence: high on price, low on volume (small markets).
6. **Vendor recipe flips** (see "The experiments"): paid +12.5s and +33s, then got crowded within two days. The formula
   is at 23 listed for 10.4s now [game: watch]: dead. Rotate, one at a time, as written in "The routine".
7. **Cross-faction prices at the camp's neutral house.** (To be tried by hand: "Experiment: two houses", above.) Flow's early neutral reads were 1.5x apart from the Horde
   house's (median) [game, 11 Dec]; one site shows a 95g vs 451g gap on a weapon [web: warcraftmaps, a one-hour
   snapshot]. Unknown whether it pays after travel and the neutral house's cut. Flow needs: a compare of the two houses'
   books for what you hold, from the reads it already keeps.

Not worth it at this stage: crafting to sell (measured above), Craftsman's Writs to sell (the Tranquil Mechanical
Yeti writ came back unsold 28 times; a writ's quest wants a costly item) [game], Forged Delivery Receipts (reputation
this character has no use for), and quest gold (from level 48). Stop: the posts that keep coming back (254 auctions
back unsold, 2.15g of deposits lost, 1.05g of it on Hi-Explosive Bombs) [game: trades].

### What Flow could verify in game before acting

- **Merchant's Favor held, and Durotar Supply standing**: read the currency (`C_CurrencyInfo`) and the faction at each
  diagnostics snapshot. Settles the 60 Favor guess and when Friendly comes.
- **What a turn-in really pays**: the quest journal already records each Sealed Crate turn-in; add the money and the
  Favor gained (the currency before and after), per crate kind and quality. Settles green-doubles vs crafted-doubles.
- **A crate's depth on the house**: the book for each crate kind in the bags (how many listed, the 25% price), so one
  odd listing (2.69g, 1c) isn't taken as its price.
- **Scarce drops**: per node kind and skill in the farming log; Legacy perks in the diagnostics.
- **What the Centaur Totems buy**: the vendor that takes them (Flow notes every vendor's list it sees).

### Proposal (1, 2, 3 and 6 built in 26.51.10; 4, 5 and 7 still proposed)

1. **A crate verdict with numbers** (`Crates.lua`, read by `Disposition.lua` and Flow Auctions): for each crate, sell
   empty (its price after the cut) against fill and turn in (the cheapest bundle, valued at what its materials fetch,
   less the turn-in's silver), as a cost per Favor. Fill the cheapest crates until the Favor you still want is reached;
   sell the rest empty, with the reason in numbers ("Sells for 34s empty; filling it costs 32s for 10 Favor, which you
   don't need"). A crate a quest wants (You're Hired!) still counts, but the cheapest one goes, not the first.
   **Built in 26.51.10** (`Modules/Items/CrateValue.lua`, `CV.Plan`): the bag rule `waylaidCrate`, the Flow Seller block,
   Flow Improvements and Flow Auctions' Sell rows carry the reason. What a hand-in pays is learned at the quest window,
   what filling a crate makes from the bags; nothing about crates is written in by hand.
2. **"Favor you want"**, worked out, never asked: the Favor recipes for your professions you can learn now or within
   the next tier (here the smoothies), and the one-time quests' crates. Zero when there's nothing to buy: then every
   crate is for sale. A setting can keep the old behaviour (fill when spare) for players who collect.
   **Built in 26.51.10** (`CV.Wanted`): the Favor vendor's list is read when it's opened (none seen: none wanted, and
   the diagnostics say so); the quests' crates come from Flow's crate steps (`CV.SetQuestNeed`). The setting is "Fill
   every Waylaid Crate you have spare materials for" (Loot and selling).
3. **Read Favor and the supply faction** into the diagnostics and the crates section (above).
   **Built in 26.51.10** (`CV.Lines`, in "--- crates"); a client that doesn't give one says so there.
4. *(Still proposed.)* **Route steps** only when they pay: "Turn in 2 crates at Dokimi (You're Hired!: Friendly, 25 Favor)" when the crates
   are cheap ones, and "Buy Recipe: Slimy Smoothie from Aza'bek (30 Favor)" through Flow's XP bonuses list once the
   Favor is there.
5. *(Still proposed.)* **Count Scarce materials** in the farming log, and the Legacy perks in the diagnostics; then rank herbing zones by
   gold an hour including Lichen.
6. **Kept things worth selling**: food or "vendors won't buy it" items whose auction price is many times their use
   (Deviate Fish) get a line in Flow Improvements, not an automatic sale.
   **Built in 26.51.10** (`Modules/Items/KeptWorth.lua`, advisor `keptWorthSelling`, "--- kept worth selling").
7. *(Still proposed.)* **Two experiments, small**: (a) one hour of the herbing loop with the farming log on, against an hour of questing;
   (b) post the Journeyman Herbs crate at the house's price and see that it sells within a day (a crate sale is one
   unit: the post log will say).

### Sources (read 20 Dec 2026; the date each page gives)

- Wowhead, Durotar Supply and Logistics guide (9 Dec, with comments from 7-20 Nov):
  https://www.wowhead.com/forever/guide/durotar-supply-and-logistics-reputation-professions (the body needs a browser);
  item data from Wowhead's tooltips (the smoothie recipes, Frilled Lichen, Pristine Leather, Carved Centaur Totem).
- Crates and their bundles: https://www.zockify.com/forever/waylaid-crates/ (18 Dec),
  https://talentsforever.com/waylaid-crates (14 Dec), https://www.method.gg/wow-forever/how-to-get-waylaid-crates-and-merchants-favor-in-wow-forever (3 Nov),
  https://games.gg/world-of-warcraft/guides/wow-forever-waylaid-crates-turn-in-fills-and-merchants-favor/ (21 Nov: payouts, "not worth it if you buy the fills").
- Crate prices on other houses: https://outof.games/realms/forever/auctions/waylaid-crates/ (US Alliance, hourly),
  https://timesaver.gg/tools/wow-forever/merchants-favor/waylaid-crates (EU PvP Horde, 20 Dec).
- Crate ranking, Legacy, farms: https://warcraftmaps.com/factions/durotar-supply-and-logistics (4-16 Dec),
  https://warcraftmaps.com/legacy (26 Nov), https://warcraftmaps.com/gold (11-20 Dec),
  https://warcraftmaps.com/gold/farms/stranglethorn-druid-travel-form-herbs (26 Nov).
- Players: https://us.forums.blizzard.com/en/wow/t/waylaid-crateswrits-not-worth-it/2418453 (16 Nov: reputation is per
  character; buy crates and writs at the house; recipes argued both ways).
- Read and not useful (no sources, or selling gold): world-of-warcraft-forever.wiki's gold guide (14 Sep),
  misti.services (sells gold), rankedboost's crafting page (skill-300 methods). Not readable: overgear, gamsgo,
  mobalytics, icy-veins (403), Reddit.

## Next

- **What actually sells.** Each whole read now keeps how many were listed. Next: compare reads
  listing by listing (seller kept only for the session, never saved): a listing gone well before
  it could expire was most likely bought; the same seller back at a new price was a cancel and
  repost. From that, sales a day per item, checked against the public `soldPerDay`.
- **The Market view, next**: it lists (0.35.940). Still to add: the price to ask (once the pricing
  experiment has a week of data), your cost basis per item, and our share of the gold an hour (ours sold
  against all gone).
- **More candidates**: other cities' vendors (Orgrimmar, Undercity) the same way; recipes and
  patterns with few listed are the best bets so far.
- **Bags**: Trog Brew, Heavy Wool Bandages and Lesser Mana Potions in the bank may not be worth
  keeping (healing does the job of bandages so far); decide by levelling speed, not by habit.
