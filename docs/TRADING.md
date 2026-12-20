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
  as the source, to check these rules against. Time is by zone, not by source.
- **The Market view** (0.35.940, `Market.lua` `M.Gather` / `M.Row` / `M.Cells` / `M.Tip`, a page of Flow
  Auctions): one row an item from all of the above (seen twice at this house, posted in 30 days, or farmed
  in 7 with a price here). Price: the last book's 25% price, else the cheapest. Gone an hour: the rate
  between looks at most 15 minutes apart when there is one, else over all looks. Gold an hour = that rate
  times the price after the cut: the whole market's take, shared by every seller, so a ceiling, not what we
  would earn; the list is sorted by it. Farming an hour: this item alone in its best zone (`F.BestOf`).
  The diagnostics' "market" section ends with the view's first ten rows.

## What we've learned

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
- **The house's cut is 5%** (from your sale letters); the deposit comes back when an item sells.
- **Limited stock means limited stock.** Sewa Mistrunner had no Strong Fishing Pole on
  2026-12-02 (sold out; it restocks on a timer nobody's measured).
- **Merchant's Favor and Craftsman's Writs** (Forever's own): Waylaid Crates pay Favor
  (Apprentice 5/10, Journeyman 10/20 white/green, sometimes doubled); writs pay reputation, not
  Favor. Favor buys recipes (30-45), bags, later a mount; it isn't tradeable. Blizzard said on
  2026-11-19 they're looking at changing it.

## How a visit looks prices up, and the "6 days ago" Post (20 Dec 2026, 0.35.1053)

"As I got there ... it said that it scanned the whole auction house. Normally it would scan the things in my bag first
... every time I click post, it says Flow's price for it is from 6 days ago. Looking it up now. Click again in a moment."
- **What the saved data showed**: nothing of the visit. The save read was 15:41 on 0.35.1049, before it (every bag item's
  price "seen 6 days ago", the route's next step the auction house). The log keeps 400 lines and a reload's self-tests fill
  most of them, so a visit's `[ah]` lines can be gone by the next save anyway. Each visit now keeps its own lines
  (`ns.db.ah.visits`, the last two; the diagnostics' **"--- auction visit"**): every search with its kind (`sell`: a bag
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

### What a real pricing experiment would need (proposed, not built)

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
- Each press of the row's Post button posts the next rung ("Rung 3/8"): one post a click, because the game takes a
  post only from a click (a hardware event). Whether Forever would take more than one a click isn't tested.
- Rungs are matched to the ledger (`ledgerEntry`): a post at the rung's price posts it (the game's window counts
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
