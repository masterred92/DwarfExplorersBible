## 2.3.0

- Best skill-up on Materials also shows a leveling route to 300 for Tailoring, Leatherworking, Blacksmithing, Engineering, Alchemy, Cooking and First Aid. Enchanting, Mining, Herbalism, Skinning and Fishing are not covered yet.
- Choose Cheapest or Fewest materials. Both show expected gold and material counts from your current skill. Owned mats on you and your alts reduce what is still needed. Marked gathering professions count those materials as gathered.
- Trainer learn skills are estimates until you open a profession trainer. The guide can open beside the trainer and mark recipes the route needs. It never trains for you.
- Cheapest checks every bundled route, and the fewest-materials route, against your owned and gathered materials, and shows the one with the lowest gold still to spend, so it never costs more than Fewest materials.
- Leveling routes only use materials a vendor sells or that have an auction price, leave out bind-on-pickup, raid and rare specialty bars, and never need more than 3,000 of one material. Leatherworking buys Light, Medium, Heavy, Thick and Rugged Leather instead of turning huge piles of Ruined Leather Scraps into higher leather.
- Beside a profession trainer, the lower pane lists that trainer's recipes as learn now, learn later or not needed. Gathering buttons in the lower pane switch Mining, Herbalism, Skinning and Fishing between auto (from your alts), on and off.
- Camp station recipes stay off unless you include them. Working Overtime can be set to lower the expected craft count.

## 2.2.0

- New dark-slate look across the guide: flat 1 px borders, a slim header band, warm dwarven gold accents, muted slate hint text and flat slate buttons in place of the red template art.
- Tabs use a gold underline under the active tab. Lists, section headers, menus and the search popup use the same slate surfaces.
- The Export / Import windows and the craft tracker match the new look.
- Dragging the guide, the craft tracker or an Export / Import window never starts in combat, and a drag in progress stops when combat starts. Opening and closing the guide in combat works as before.
- Supports WoW: Forever 1.60.1 and 1.60.2. Combat and player map reads treat secret or failed values as unknown.
- Existing `KennyDwarfExplorersBibleDB` saves, slash commands, tabs and settings are unchanged.

## 2.1.0

- Open Dungeons with `/deb dungeons` or plan an exact level with `/deb twink 29`. Compare gear by character, build, dungeon and slot. Pin targets and check their next known replacements. Rankings use sampled loot and weighted stats.
- Try Balling on a Budget with `/deb budget` for owned gear, one suggested run and affordable enchants. Set your limit in silver with `/deb budget 25`. Tips are extra.
- Use the new minimap button to open the guide. Shift-click for Budget, right-click for settings or drag to move it.
- Manage the minimap button, alerts, tooltips, sharing, upgrade preview and budget under Options > AddOns or `/deb options`. Restore window positions with `/deb resetui`.
- Pick a character, dungeon or slot directly. DEB remembers builds and window positions.

- Plan future gear in Alt Needs, review skill-ups and pin a cross-character material checklist with source hints and estimated remaining costs.
- Added recipe discovery and top-tie Need and Greed sounds. Toggle them with `/deb recipesound off` and `/deb tiesound off`.

- Filter crafted upgrades by equipment slot and see stat changes next to item level.
- See missing material counts and names. Green means materials are in the crafter’s bags, blue means a transfer or bank visit is needed, and red marks shortages.
- Right-click a recommendation to hide it and its alerts for that character. Right-click it in Hidden to restore it.

## 2.0.0

- Find potential crafted upgrades as you level. DEB names a recorded crafter or suggests a profession for tradable gear.
- Use `/deb upgrades` to compare characters, preview the next five levels and see which materials to gather. Hover for stat changes, click for recipes or Shift-click to plan a craft in Shopping.
- Open each alt's professions and bank to refresh saved information. Alerts can be turned off from the Upgrades tab.
- Added read-only upgrade results for integrations. Existing saved data and Alt-click settings are preserved.

## 1.9.2

- Public versioned DEB API for optional third-party addon integrations, item navigation and recipe snapshots.
- Registered integrations can request Alt-click ownership; players can override with `/deb integration standalone` or restore automatic handling with `/deb integration auto`.
- Developer documentation and regression tests added. Existing saved data is preserved.

## 1.9.1

- `/deb alts` roster tracks crafting Legacy milestones at 150, 225 and 300 for Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking and Tailoring. The roster line shows completed marks and the closest next mark across your characters.
- Shopping rows and the craft view show craft cost vs buy price when every reagent and the result have a price. Missing prices stay unknown.
- Optional PriceLog or MatTooltip price bridge for that spread. If neither addon is installed, DEB keeps using its own price sources and never invents a price.
- `/deb chef off | on | 0-5` applies Master Chef's cooking extra-result chance (rank 5: 50%, expected yield x1.5) to cooking craft cost and profit. Off by default.
- Recipe advice, alt lines and "My professions" skip the wrong class (Poisons for non-Rogues, Comprehension for non-Mages) and recipes above the viewed skill.
- Combat: alt-click does not open the guide, and the window's refresh waits until combat ends. Login and `/reload` stay quiet.
- Existing `KennyDwarfExplorersBibleDB` saves keep learned recipes, skills, bags, bank and settings.

## 1.9.0

- Alt roster on the Alts tab (`/deb alts`): each character on this realm with class colour, level, professions and skill, gold (plus the realm total), rested, and last seen. Click a character to filter Materials by their professions.
- Recipe items and recipe rows show one line naming alts who already know the recipe or can learn it, for example `Alts: Thoric (Known), Brann (Alchemy 225)`. On by default; `/deb alts tooltip` turns it off.
- Each login records class, level, zone, gold, rested and profession ranks. Known recipes are still recorded only when that character's profession window opens.
- `/deb alts remove <name>` forgets a deleted alt. `/deb alts filter <name>` shows that alt's professions in Materials; `/deb alts filter me` returns to this character.
- Existing `KennyDwarfExplorersBibleDB` saves keep learned recipes, skills, bags, bank and settings.

## 1.8.3 (2026-12-16)

- Recipe data rebuilt from the build 1.60.1.71427 client tables and that build's server hotfixes. Six new skill-315 recipes are added, one per profession: Blessed Moonwell Water (Alchemy), Dark Iron Brazier (Blacksmithing), Wisplight Lantern (Enchanting), Moongazer's Lens (Engineering), Drums of Glory (Leatherworking) and Shroud of Stars (Tailoring), each taught by its own recipe item. The recipe total goes from 2,091 to 2,097, and recipe items from 1,589 to 1,595. The other 2,091 recipes are unchanged.
- Community drop rates refreshed from the Forever Drop Tables contributors' latest snapshot (CC BY-SA 4.0): 215 crafting materials (was 206) and 6,976 mob and material pairs (was 6,245).
- Zones.lua is rebuilt for build 71427; no zone changed.

## 1.8.2

- Recipe data refreshed from the latest server hotfixes for build 1.60.1.71346: 26 Alchemy recipes have new reagent counts. The four Flasks (Titans, Distilled Wisdom, Supreme Power, Chromatic Resistance) now take 20 of their first herb and 6 of their second reagent instead of 30 and 10 (Flask of the Titans: 20 Gromsblood and 6 Stonescale Oil), and 21 other potions and elixirs take one reagent less (Greater Mageblood Elixir, Major Mana Potion, Mighty Rage Potion and others). Five recipes (Elixir of the Owl, Elixir of Sages, Major Spellblasting Potion, Major Frenzy Potion, Major Mender's Potion) now take a Crystal Vial instead of an Imbued Vial. The recipe total is unchanged (2,091).
- Community drop rates refreshed from the Forever Drop Tables contributors' latest snapshot (CC BY-SA 4.0): 206 crafting materials (was 199) and 6,245 mob and material pairs (was 5,557).
- Zones.lua is rebuilt for build 71346; no zone changed.
- The Fishing button on caught fish, and the fish tooltip line, now open Forever Fishing's Fishing Journal with its `/fish journal` command instead of plain `/fish`. The button tooltip and fish tooltip also show Forever Fishing's CurseForge link as credit: https://www.curseforge.com/wow/addons/forever-fishing. As before, the button only appears when Forever Fishing is installed and its `/fish` is registered.

## 1.8.0

- Fix: fishing catches at a pool were not recorded against the pool. DEB only took the pool from the loot window's source object, but when you fish the source is your Fishing Bobber (or nothing), so every catch was filed as "Open water" and the pool hover found nothing. Now a catch goes to the pool you last pointed at in the zone (within 10 minutes), a pool DEB hasn't named takes the name of the pool you pointed at and keeps it, and with no pool known the catch is "Open water, <zone>". A bobber window now counts as fishing even if IsFishingLoot() is false when the window is read.
- Fix: a fast-loot addon that empties the loot window before DEB reads it no longer loses the catch: while you are fishing, the items in your own loot messages are recorded as one catch (and never twice with the loot window).
- New `/deb fishlog` prints the last things the fishing code saw (window contents, fishing flag, source, pointed-at pool), for diagnosing a catch that isn't recorded.
- Gathering routes for herbs and ore: the tooltip of a gathered herb or ore, the Materials callout hover and `/deb gather` show the skill each node asks for, what colour it is at your skill (orange, yellow, green, grey; read live from your Herbalism and Mining), and the zones it grows in, nearest first. Zones you or your party found it in come first, then a "Classic hint" from WoW Classic data. Skill levels: Wuild/GatherLite (MIT); zone lists: Classic WoW Wiki (CC BY-SA); both credited in README and LICENSE-GATHER-NODES. No coordinates or map drawing; skinning has no node data and is left out.
- Realm-wide sharing (on by default; `/deb share on|off`, or the checkbox at the bottom of the window): after login, out of combat, DEB joins a hidden custom channel ("DEBShare", shown in no chat frame, its join and leave notices filtered) and exchanges sightings with other Bible users on your realm as addon messages (prefix DEBREALM; older versions ignore them). It sends a trimmed copy of your own sightings (up to 100 gathering spots, 20 fishing spots, 20 containers, 10 merchants, 60 mobs), at most 10 chunks a minute, a changed payload at most every 15 minutes and an unchanged one hourly, and never in combat, chat lockdown or an instance. Received data is validated like party sightings, capped per sender and per minute, and kept in its own pool of up to 150 realm sources (party and guild sources keep their 30, so a realm flood can't push them out; the realm cap is higher because a realm has many more senders). Turning it off leaves the channel and ignores incoming data. **Needs a live two-player test before release:** channel join and hiding, the number passed to SendAddonMessage, and message delivery can only be confirmed in the game.

## 1.7.0

- New Treasure tab (`/deb treasure`): world chests, crates and barrels you open, and lockboxes, junkboxes, trunks, crates and clams you open from your bags, with zone, subzone and what was inside. Containers are listed by zone, your zone first.
- Tooltips: "Found in: <container>, <zone> (n of M opened)" on materials and recipes; lockboxes and trunks say what they open into, the Lockpicking skill of their lock (client tables) and where they dropped or were fished up.
- Container sightings are shared with your group like other sightings (older versions ignore them). Lockboxes dropped by mobs are counted like trade goods.
- Container finds from 1.6.0 (recipe items found in chests) now live in the Treasure log; the old "open" gathering sightings are dropped and ignored.
- The tab bar has five tabs of 120 px.
- Fix: fast-loot addons (Fast Auto Loot, SpeedyAutoLoot) take the items during LOOT_READY, so by LOOT_OPENED the window could be empty and catches, drops, containers and gathering went uncounted. The window is now snapshotted on LOOT_READY (LOOT_OPENED still works without it) and every recorder reads that snapshot, once per loot session.
- Fish and other items you caught now show on the Materials page (callout and "Nearest" tooltip line) as "Fished from <pool>, <zone>" instead of "Not seen in the world yet". A window that closes without LOOT_OPENED is recorded from its snapshot too.
- Hovering a fishing pool now lists what DEB logged there in the normal tooltip: the top 5 catches as "Item: N% of M catches" ("learning" under 20 catches), or "No catches logged yet". Pools are matched by the name the tooltip shows.
- Recipe tooltips no longer repeat the "In Classic" hint when a vendor or mob confirmed in Forever is the one it names.

## 1.6.0

- Recipe items now say what they teach, at what skill, and where to learn it ("Learn from:"): merchants, mob drops and containers seen in Forever, "Learned with the profession", or "Source not confirmed yet" with the WoW Classic source as a hint (nexus-devs/wow-classic-items, MIT). Recipe rows show the same in their tooltip. 1,589 recipe items from client build 1.60.1.71346, including two Forever-only ones known only from hotfixes.
- Recipe items from corpses, merchants and opened containers are now remembered and shared like crafting materials.
- Passive fishing log: catches per pool (or open water) and zone, with catch rates on fish tooltips after 20 catches, shared through the sightings channel. No casting or automation.
- When Forever Fishing is installed, fish you've caught get an "Open in Forever Fishing" button and tooltip line that run its `/fish` command.

## 1.5.1

- Recipe data rebuilt from client build 1.60.1.71346 (the Dec 9 raid launch) plus its server hotfixes: reagent counts updated on 181 recipes, including Stealthman 52 and Enriched Thorium Breastplate; the Onyxia crafts and the Malleable Essence of Nature raid recipes are confirmed current.

## 1.5.0

- Added Forever community farming sources for 199 crafting materials. Compare drop frequency per opened corpse with personal observations and scroll the full source list.
- Count identifiable player or party kills separately from looted corpses. Existing counts retain their original meaning.
- Include corpses with zero sightings from DEB contributors in the shared sample. Count crafting reagents outside the trade-goods item class.

## 1.4.2

- Scope passive auction observations to the faction market and the current auction house visit. Label older cache records with their unknown market.

## 1.4.1

- Refined the existing dark-brown and gold Materials, Shopping, Seeds and Alts layout: clearer columns, search, selected tabs and section headers, full details on hover and a direct Sources button.
- Preserve the entire fitted crafting chain and explain estimated profit versus cash needed when using owned materials.
- Clearly label stale and undated prices; reject invalid and future-dated provider observations. Existing price-source preferences remain intact.

# Changelog

## 1.4.0
- `/deb profits` ranks the current profession filter by estimated net profit per craft (up to 500 recipes, incomplete recipes excluded). With classified recent PriceLog records, a learned recipe can be compared against selling every raw input; optional MatTooltip integration.
- New PriceLog classification prevents neutral/unknown searches entering DEB's fallback cache when supported.
- Expanded tooltips show replacement-cost break-even prices per output, including auction fees and variable yield; optional PriceLog observations flag legacy market uncertainty.
- Opt-in `/deb nativeprofit` shows a read-only selected-recipe estimate beside Blizzard's profession window. Alternative/optional reagent schematics are not guessed. Native layout has not been separately tested in-game.
- `/deb acquire <itemID> <quantity> <total copper>`, `/deb cost <itemID>` and `/deb clearcost <itemID> confirm` record and inspect weighted purchase averages per realm/faction. This is manually entered acquisition history, not a remaining-stock lot ledger.

## 1.3.1
- With a compatible PriceLog installed, expanded item tooltips show seven-day observed asking-price range, median, sample count and freshness.
- Invalid, outdated or missing provider data is ignored; observations are explicitly not completed sales.
- Standalone use and short tooltips remain supported.

## 1.3.0
- Four tabs: Materials, Shopping, Seeds and Alts, with `/deb materials`, `/deb shop`, `/deb seeds` and `/deb alts`.
- Bag and bank counts per character. Bags are read once after a burst of bag changes and never in combat; the bank is read while it's open and remembered. Only items the addon has a use for are saved.
- Shopping list: add a recipe's missing mats or single items, mark lines done, Clear done, Clear all. Lines are split into Vendor (grouped by merchant with a copper subtotal), Grab from Alt and AH, with an estimated cost. With the AH open, a click on a line searches for it at the AH. A line without a price says so instead of counting as 0g.
- Alts: who can craft a recipe and who has the mats (filterable), for your characters on the same realm. Only same-faction alts count as mailable.
- "Make now" filter (your bags and bank, optionally with your alts) and "Best skill-up" sort (orange, yellow, green; then cheapest per expected skill point, using the usual Classic estimate).
- Seeds tab: herb seeds, the Greenhouse and the Seed Hybridizer in your bags and bank, what each seed grows into (reported by Icy Veins), which recipes use it, the AH value of the crop, and an All / Ready to plant filter. The seed tooltip lists exact bag and slot locations ("In your bags: bag N slot M"); nothing is planted or used for you.
- Profit: buy-all vs mats-in-bags lines. A missing price makes the result incomplete (no profit figure) instead of 0g, and the price's age is shown. A vendor price beats a dearer AH price.
- Remembered vendors: each merchant you open is kept with its zone, subzone and crafting goods (price, limited stock); at most 60 merchants and 150 goods each. Merchants in your zone are listed first, then the nearest.
- Farm here / nearest spot: where to get a material, starting with your zone (counted mob drops, your own gathering, merchants), then the nearest zones that suit your level. Zones come from the client's map tables (1.60.1.71139 via wago.tools), level ranges from the client. No bundled mob, node or coordinate lists.
- Sharing: vendor and gathering sightings are shared with other Bible users in your party, raid or guild over a separate addon channel (`DEBDATA`), with the same limits as drop sharing. The 1.2.1 drop channel and format are unchanged. `/deb export` adds a second line with your sightings; `/deb import` takes either line or both.
- Drop sharing: senders are matched by name and realm (realm spaces, hyphens and case ignored), so a player with the same name on another realm can't overwrite a source, and your own messages are recognised across realm name forms.
- Bundled Forever baseline prices for 598 crafting reagents (`forever.normal.horde.us`, captured 27 Nov 2026). Always last; any live PriceLog, Auctionator, TSM, Auctioneer or DEB scan price beats it. Items with no live or baseline price stay unknown (never 0g).
- Tooltips are short: uses and the best one, what you have and the AH price, a vendor or farm line when it's near, and "Hold Shift for full crafting breakdown". Shift adds price age, alt counts, the top 5 uses, what it's made from and who can craft it, vendors you've seen and the nearest spot.
- Window: four tabs under the title (the same as the slash commands). Materials gets a "Right here / Nearest spot / Vendor" card under the header, a "You have N (bags, bank)" line, a price-source badge, "+ Shop" on the header and on each row, red counts for mats you're short of, and a plain message when no recipe matches the filters. Shopping, Seeds and Alts each have their own list, buttons and empty message. Nothing is resized or moved in combat; anything that needs it waits until combat ends.
- Export and Import explain the two lines (drops, then sightings).
- Derived lists are cached and rebuilt only after a change (never in combat).

## 1.2.1
- Recipe data rebuilt from client build 1.60.1.71139 (via wago.tools), plus that build's server hotfixes. 2,091 recipes (was 2,090).
- Pattern: Centaur Hoofwarmers is now in the recipe list (Leatherworking, yellow/grey at 170/180; 12 Thick Leather and 2 Heavy Silken Thread), after the Nov 23 hotfix made the pattern learnable.
- SAF-T Tabs and SAF-T Copper Bomb now use Linen Cloth instead of a Linen Cloak (that build's SpellReagents hotfixes, via wago.tools).
- Skywall Souffle now uses 1 Small Egg and Mild Spices (was 2 Small Eggs and Simple Flour); Pincer Bites use Mild Spices instead of Simple Flour (same source).
- Drop data can be shared. Export Drops and Import Drops (and `/deb export` / `/deb import`) copy or accept a drop string for Discord or a whisper. In a party, raid or guild, your own counts are also sent automatically to other Dwarf Explorer's Bible users, only out of combat, in short hidden addon messages. Rates from different people are added together and labelled "from N kills" (no longer "your" kills). A rate still shows after 20 kills of a mob, counting everyone you've imported or received from. Pasting the same string twice does not double the numbers: each export has an id, and a later import from that id replaces the earlier one. Only your own kills are exported or sent, never imported numbers, and never the list of corpse GUIDs used to skip a corpse you've already counted. Shared data stays in your SavedVariables; it is not added to the bundled recipe data.
- Drop sharing: the mob tooltip uses combined kills (same as the material page). The export window is Ctrl+C only. Incoming sync accepts only party, raid, guild and instance chat. A large payload keeps reassembling under throttle, and a newer snapshot replaces stale queued chunks instead of stacking them. Each synced source is tied to the first player who sent it, and at most 50 sources are kept.

## 1.2.0
- New window, from UI Bot's approved mockup: 660x632 and opaque, Back with a clickable breadcrumb, a bigger header (icon, name, price and where it's from), recipe icons, profit on the right, and "not learned" or a tick next to each profession.
- Search shows results as you type (up to 8, with how many recipes use each) and matches the start of words: "copp" finds Copper Bar and Handful of Copper Bolts, "opper" finds nothing. An exact name comes first.
- "Show only" boxes: Known, My professions and Has a price. They're remembered between sessions; only My professions is ticked at first. Until you've opened a profession window, My professions shows everything and a grey line under the boxes says "Open a profession window once to use this filter."
- Crafting chain strip, built from recipe data only (not from the pages you came through): this material, the recipe you point at and that result's most profitable next step; in "Made from" mode, the recipe's first reagent and then this material. Before you point at a row it shows this material's own chain (its most profitable use at each step). The strip follows the row under the mouse and stays on it after the mouse leaves; one click on a row opens it, and clicking a step in the strip opens that item. The current material has a gold outline.
- Recipes with no skill data are white; grey still means no skill-up. Items nothing crafts say "Not crafted" instead of "Made by 0". The scrollbar only shows when the list doesn't fit.
- Drops from your own kills: the addon counts the trade goods in each mob corpse you loot (once per corpse, even after a reopen or `/reload`). After 20 kills of a mob, the mob's tooltip and the material's "Drops from" section show the rate, "from your N kills" (N counts only the mobs listed). Before that the mob's tooltip says "Learning drops: N of 20 kills". The + next to "Drops from" opens the full list, with its own "Drops from (your N kills)" header and a - to close it; the - at the bottom, Escape or Back close it too. Escape works through the game's own close-window list, so the addon never takes the keyboard. Corpses where the game hides the mob or any item are skipped, and not counted on a later reopen either. Loot from items, fishing, chests, Pick Pocket and skinning, mining, herbing or opening right after you cast it is left out; other casts (Auto Shot, Shoot, spells) don't affect counting, and a pick-pocketed mob still counts once killed. No loot database.
- Recipe data rebuilt from client build 1.60.1.71037 (via wago.tools). Its tables are identical to 1.60.1.70959's and wago.tools lists no hotfixes for 71037 yet, so the 70959 hotfixes are applied. The 2,090 recipes are unchanged from 1.1.0.
- Nov 19 hotfix: Hybridize Seeds now says "(can fail)" (Blizzard hasn't published the chance), and Scarce Herb Seeds only show Plant Seeds, with "Can't be hybridized since the Nov 19 hotfix" in their tooltip.

## 1.1.0
- Recipe data now includes the server hotfixes Blizzard has pushed since launch (client build 1.60.1.70888 plus its hotfixes, via wago.tools). 2,090 recipes (was 1,971) using or making 2,461 items (was 2,331).
- New professions: Herbalism, Skinning and Fishing camp crafts (Incense Candle, Greenhouse, Seed Hybridizer, Camp Chair, Field Guide, Trapper's Workbench, Fish Bowl, Fishing Rack, Fishing Hut), all 26 Poisons, and Comprehension (Study).
- Herb seeds show their camp uses instead of nothing: plant 1 at a Greenhouse, or hybridize 2 at a Seed Hybridizer.
- 83 recipes are back whose crafted item wasn't in the client's item table, including the 32 Artisan's Tier Leatherworking pieces that use Fel Leather, 20 Blacksmithing and 16 Tailoring pieces, Revealing Draught and Critter Cookie. 71 are named from Blizzard's hotfixed item records; the 12 Blizzard still keeps out of the game files are listed under the recipe's name and marked "Not released yet".
- Skill levels fixed for 21 recipes: Tanning Rack 125/125 (was 140/145), Coarse Grinding Stone gives skill-ups to 90 (was 75), and 19 camp crafts now go grey at the level you learn them.
- Five Tailoring bags take one more bolt after the Nov 11 hotfix: Red Mageweave Bag, Green Silk Pack, Black Silk Pack, Green Woolen Bag and Red Woolen Bag.
- Black Lotus is marked as sold by a vendor in Forever. Once you've opened that vendor's window, its price caps what Black Lotus costs in profit maths.
- The potion copies the game says can't be used in profession recipes (Minor and Lesser Healing and Mana, Swiftness, Free Action, Greater Healing) say so in their tooltip.
- The recipe tooltip lists any tool the recipe needs in your bags, for example the Runed Golden Rod for the Arcane Salvager.
- `/deb report` shows which client build the bundled data is from.

## 1.0.5
- Rebuilt the recipe list from the current WoW: Forever client tables (build 1.60.1.70862, via wago.tools). The 1,971 recipes, reagents, skill levels and vendor prices are unchanged from 1.0.4.
- README: the release workflow already publishes tagged versions to CurseForge, Wago Addons and GitHub Releases.

## 1.0.4
- No duplicate AH price in tooltips: when MatTooltip is installed, its price line is the only one on trade goods.

## 1.0.3
- `/deb prefer <unknown id>` now lists the valid source ids instead of searching for an item called 'prefer ...'.
- Slash commands typed before the addon finished loading are ignored instead of erroring.

## 1.0.2
- Now published on CurseForge and Wago Addons; download links added to the README.
- Releases are published automatically from tagged versions.

## 1.0.1
- Recipes now come from WoW: Forever's own client data (1,971 recipes) instead of vanilla data; many Forever recipes use different reagents.
- Skill shown as where the recipe turns yellow/grey, coloured for your skill like the profession window.
- Vendor-sold reagents (thread, flux, vials...) are costed at the vendor price, learned from merchant windows you open.
- Profit is only shown when every price is known (no more optimistic "partial" profits).
- Auctioneer prices: pass the item ID, so Auctioneer no longer prints "Link is not item".
- Profession scans are debounced; tooltip lines can't be added twice.

## 1.0.0 (first release)
- Pick a material by Alt-click, `/deb <name, link or ID>` or the search box, and see every recipe that uses it: profession, skill level, other reagents, and whether you know it.
- Latest auction price for the material, reagents and results, reagent cost and estimated profit after the AH cut, each labelled with its source.
- Price sources: PriceLog, Auctionator, TradeSkillMaster, Auctioneer, and its own cache of your AH searches. Order set with `/deb prefer` or `/deb order`.
- Crafting chains: click a result to follow it, Back to return, "Made from" for the recipes that create an item.
- Bundled recipe list plus recipes recorded from your own profession windows.
- Tooltip line "used in N recipes" and an LDB launcher. Game version: WoW: Forever 1.60.1 (Interface 16001).
