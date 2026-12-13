-- 1.6.0: where recipes are learned (Learn.lua), the passive fishing log (Fishing.lua) and the Forever Fishing link.
package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
M.installLDB()
local tipLines = {}
GameTooltip = M.frameObj("GameTooltip")
rawset(GameTooltip, "AddLine", function(_, t) tipLines[#tipLines + 1] = t end)
rawset(GameTooltip, "AddDoubleLine", function(_, a, b) tipLines[#tipLines + 1] = a .. " = " .. b end)
UISpecialFrames, tinsert = {}, table.insert
GetMoneyString = function(c) return c .. "c" end
local postCalls = {}
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) postCalls[kind] = fn end }
Enum = { TooltipDataType = { Item = 0, Unit = 2, Object = 4 }, ItemClass = { Tradegoods = 7 }, LootSlotType = { Item = 1, Money = 2 } }
hooksecurefunc = function() end
local zone = "Westfall"
GetRealZoneText = function() return zone end
GetSubZoneText = function() return "" end
local CLASS = { [2589] = 7, [728] = 9, [2553] = 9, [6330] = 9, [6291] = 0, [6303] = 0 }
C_Item = { GetItemInfoInstant = function(id) if CLASS[id] then return id, "", "", "", 134400, CLASS[id], 0 end end }

local ns = M.loadAddon(".", "DwarfExplorersBible")
ns.CommunityDrops = nil
M.fire("PLAYER_LOGIN")
local RM, Le, F, SD, V = ns.RM, ns.Learn, ns.Fishing, ns.ShareData, ns.Vendors
local db = KennyDwarfExplorersBibleDB
local function has(lines, s) for _, l in ipairs(lines) do if tostring(l):find(s, 1, true) then return true end end return false end
local function texts(list) local t = {} for _, l in ipairs(list) do t[#t + 1] = l.text end return t end

-- 1. Bundled client data: recipe items, the skill they ask for, starter recipes; Classic hints (nexus, MIT).
local sp, sk = Le.Teaches(6330)
M.check(sp == 7755 and sk == 100 and RM.Name(6330) == "Recipe: Bristle Whisker Catfish", "Recipe: Bristle Whisker Catfish teaches 7755, Cooking 100")
M.check(Le.Teaches(728) == 2543 and Le.IsRecipeItem(728) and not Le.IsRecipeItem(2589), "Recipe: Westfall Stew is a recipe item; Linen Cloth isn't")
M.check(#Le.ItemsFor(7755) == 1 and Le.ItemsFor(7755)[1] == 6330, "the catfish spell maps back to its recipe")
M.check(Le.ClassicText(728) == "In Classic: sold by Kendor Kabonka (Alliance)", "Classic hint for Westfall Stew")
local catfish = texts(Le.ForSpell(7755))
M.check(catfish[1] == "Recipe: Bristle Whisker Catfish (Cooking 100)" and catfish[2] == "Source not confirmed yet",
  "nothing observed and no Classic source: Source not confirmed yet")
M.check(texts(Le.ForSpell(3275))[1] == "Learned with the profession", "Linen Bandage: learned with First Aid")
M.check(texts(Le.ForSpell(2160))[1]:find("^Trainer or quest") ~= nil, "no recipe item and not a starter: trainer or quest, not confirmed")
local stew = texts(Le.ForSpell(2543))
M.check(stew[2] == "Source not confirmed yet" and stew[3] == "In Classic: sold by Kendor Kabonka (Alliance)", "unconfirmed, then the Classic hint")

-- 2. Player observations: a merchant selling the recipe (limited stock), a mob dropping it, a container holding it.
M.check(V.Record({ { id = 728, unit = 200, avail = 1 }, { id = 4865, unit = 5, avail = -1 } }, "Kendor Kabonka", "Stormwind City", "Trade District", M.now),
  "a merchant with a recipe item is remembered")
M.check(V.SoldBy(728)[1].limited == true and #V.SoldBy(4865) == 0, "recipe kept with limited stock; non-crafting goods still skipped")
local loot = {}
GetNumLootItems = function() return #loot end
GetLootSlotType = function(i) return loot[i].kind end
GetLootSlotInfo = function(i) return 134400, "x", 1, nil, 1 end
GetLootSlotLink = function(i) return loot[i].link end
GetLootSourceInfo = function(i) return unpack(loot[i].sources) end
local fishing = false
IsFishingLoot = function() return fishing end
UnitIsDead = function() return false end
local function link(id) return "|cffffffff|Hitem:" .. id .. "::::::::|h[x]|h|r" end
local function window(guid, items)
  loot = {}
  for _, id in ipairs(items) do loot[#loot + 1] = { kind = 1, link = link(id), sources = { guid, 1 } } end
end
window("Creature-0-4372-0-1-116-0000000001", { 728, 2589 }); M.fire("LOOT_OPENED", false, false)
window("Creature-0-4372-0-1-116-0000000002", { 2589 }); M.fire("LOOT_OPENED", false, false)
M.check(db.drops[116][728].seen == 1 and db.drops[116][728].loots == 2, "a recipe item from a corpse is counted like a trade good")
M.check(ns.DropShare.EncodePersonal():find("728", 1, true) ~= nil, "and goes into the drop sync string")
M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 3365)
window("GameObject-0-4372-0-1-2843-0000000003", { 6330, 2589 }); M.fire("LOOT_OPENED", false, false)
local chest = db.treasure.spots["o|2843|Westfall|"]
M.check(chest and chest.n == 1 and chest.items[6330] == 1, "Opening a container: its recipe item is logged by Treasure.lua")
local seen = Le.Observed(728)
M.check(has(seen, "Vendor: Kendor Kabonka (Trade District, Stormwind City) — 200c (limited stock)"), "vendor line with limited stock")
M.check(has(seen, "Dropped by NPC 116, Westfall: 1 in 2 looted corpses"), "mob line with counts")
M.check(has(Le.ItemLines(6330), "Found in: Unnamed container, Westfall (1 of 1 opened)"), "container line")
M.check(not has(Le.ItemLines(6330), "Source not confirmed yet"), "an observation replaces 'Source not confirmed yet'")

-- A Classic hint that names the vendor or mob Forever already confirmed is hidden; a different name stays.
M.advance(5); window("Creature-0-4372-0-1-116-0000000007", { 2553 }); M.fire("LOOT_OPENED", false, false)
ns.RecipeSources[2553] = "boss;NPC 116"
M.check(has(Le.ItemLines(2553), "Dropped by NPC 116") and not has(Le.ItemLines(2553), "In Classic"), "Classic boss hint hidden when that mob is seen dropping it")
ns.RecipeSources[2553] = "boss;Someone Else (Horde)"
M.check(has(Le.ItemLines(2553), "In Classic: dropped by Someone Else (Horde)"), "a hint naming a different mob stays")
ns.RecipeSources[728] = "vendor;Somebody Else (Alliance)"
M.check(has(Le.ItemLines(728), "In Classic: sold by Somebody Else (Alliance)"), "a hint naming a different vendor stays")
ns.RecipeSources[728] = "vendor;kendor kabonka (Alliance)"
M.check(not has(Le.ItemLines(728), "In Classic"), "the match ignores case and the faction")
ns.RecipeSources[728] = "vendor;Kendor Kabonka (Alliance)"

-- 3. Tooltips: the recipe item, and a recipe row in the Materials list.
tipLines = {}
RM.AddTooltipLines(GameTooltip, 728, false)
M.check(has(tipLines, "Teaches") and has(tipLines, "Learn from:") and has(tipLines, "Vendor: Kendor Kabonka"), "recipe item tooltip: Teaches + Learn from")
M.check(not has(tipLines, "In Classic"), "the Classic hint is hidden when a seen merchant is the vendor it names")
tipLines = {}
Le.AddRecipeLines(GameTooltip, Le.RecipeOf(7755))
M.check(tipLines[1] == "Learn from:" and has(tipLines, "Recipe: Bristle Whisker Catfish (Cooking 100)"), "recipe row tooltip lists its recipe item")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 2589, false)
M.check(not has(tipLines, "Learn from:") and not has(tipLines, "Fishing ("), "Linen Cloth: no recipe or fishing lines")

-- 4. Fishing log: pools by name (from the pool's tooltip), open water (bobber), rates after 20 catches.
local POOL = "GameObject-0-4372-0-1-180682-00000000AA"
local BOBBER = "GameObject-0-4372-0-1-35591-00000000BB"
postCalls[4](GameTooltip, { guid = POOL, lines = { { leftText = "Oily Blackmouth School" } } })
M.check(db.fishing.objNames[180682] == "Oily Blackmouth School", "pool name learned from its tooltip")
fishing = true
for i = 1, 20 do
  M.advance(5)
  window(POOL, i % 4 == 0 and { 6291, 6303 } or { 6291 })
  M.fire("LOOT_OPENED", false, false)
end
M.fire("LOOT_OPENED", false, false)   -- the same window again within a second: not a new catch
local s = db.fishing.spots["Westfall|Oily Blackmouth School"]
M.check(s and s.n == 20 and s.items[6291] == 20 and s.items[6303] == 5, "20 pool catches counted once each")
postCalls[4](GameTooltip, { guid = "GameObject-0-4372-0-1-180683-00000000EE", lines = { { leftText = "Firefin Snapper School" } } })
M.advance(5); window(BOBBER, { 6291 }); M.fire("LOOT_OPENED", false, false)
M.check(db.fishing.spots["Westfall|Firefin Snapper School"] and db.fishing.spots["Westfall|Firefin Snapper School"].n == 1 and db.fishing.spots["Westfall|Open water"] == nil,
  "bobber loot goes to the pool you last pointed at in this zone (the client doesn't name the pool)")
M.advance(F.HOVER_TTL + 1); window(BOBBER, { 6291 }); M.fire("LOOT_OPENED", false, false)
M.check(db.fishing.spots["Westfall|Open water"].n == 1, "bobber loot with no pool pointed at lately is open water")
M.advance(5); window("GameObject-0-4372-0-1-999999-00000000CC", { 6303 }); M.fire("LOOT_OPENED", false, false)
M.check(db.fishing.spots["Westfall|Fishing pool"].n == 1, "a pool DEB hasn't named yet")
postCalls[4](GameTooltip, { guid = "GameObject-0-4372-0-1-180683-00000000EF", lines = { { leftText = "Firefin Snapper School" } } })
M.advance(5); window("GameObject-0-4372-0-1-999998-00000000CD", { 6303 }); M.fire("LOOT_OPENED", false, false)
M.check(db.fishing.spots["Westfall|Firefin Snapper School"].n == 2 and db.fishing.objNames[999998] == nil, "an unnamed pool uses the recent hover without storing an unverified object name")
postCalls[4](GameTooltip, { guid = "GameObject-0-4372-0-1-180683-00000000EF", lines = { { leftText = "Firefin Snapper School" } } })
M.advance(5); window("GameObject-0-4372-0-1-999998-00000000CE", { 6303 }); M.fire("LOOT_OPENED", false, false)
M.check(db.fishing.spots["Westfall|Firefin Snapper School"].n == 3 and db.fishing.objNames[999998] == nil, "a recent hover is still usable but does not persist a guessed name")
fishing = false
local rows = F.CatchesOf(6303)
M.check(rows[1].spot == "Oily Blackmouth School" and rows[1].pct == 25 and F.Text(rows[1]) == "Oily Blackmouth School, Westfall: 25% of 20 catches",
  "catch rate shown after 20 catches")
M.check(F.Text(rows[2]) == "Fishing pool, Westfall: 1 in 1 catches (learning)", "small sample is labelled learning")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 6303, false)
M.check(has(tipLines, "Fishing (Dwarf Explorer's Bible):") and not has(tipLines, "Forever Fishing"), "fish tooltip; no Forever Fishing line when it isn't installed")

-- 4b. Hovering a pool (a game object): the normal tooltip lists what was logged there.
tipLines = {}
F.TooltipCleared(GameTooltip)
postCalls[4](GameTooltip, { guid = POOL, lines = { { leftText = "Oily Blackmouth School" } } })
M.check(has(tipLines, "Catches here (Dwarf Explorer's Bible):") and has(tipLines, RM.Name(6291) .. ": 100% of 20 catches")
  and has(tipLines, RM.Name(6303) .. ": 25% of 20 catches"), "pool hover: top catches as a percentage of the catches")
postCalls[4](GameTooltip, { guid = POOL, lines = { { leftText = "Oily Blackmouth School" } } })
local n = 0
for _, l in ipairs(tipLines) do if l:find("Catches here", 1, true) then n = n + 1 end end
M.check(n == 1, "the same tooltip build adds the lines once")
tipLines = {}; F.TooltipCleared(GameTooltip)
postCalls[4](GameTooltip, { guid = "GameObject-0-4372-0-1-181111-00000000DD", lines = { { leftText = "Floating Wreckage" } } })
M.check(has(tipLines, "No catches logged yet"), "a pool nobody has fished: No catches logged yet")
tipLines = {}; F.TooltipCleared(GameTooltip)
postCalls[4](GameTooltip, { guid = "GameObject-0-4372-0-1-2843-00000000A1", lines = { { leftText = "Battered Chest" } } })
M.check(#tipLines == 0, "a chest gets no fishing lines")
db.fishing.spots["Westfall|Greater Sagefish School"] = { zone = "Westfall", spot = "Greater Sagefish School", n = 7, items = { [6303] = 3, [6291] = 1 } }
ns.Cache.Bump()
tipLines = {}; F.TooltipCleared(GameTooltip)
postCalls[4](GameTooltip, { guid = "GameObject-0-4372-0-1-181112-00000000DE", lines = { { leftText = "Greater Sagefish School" } } })
M.check(has(tipLines, RM.Name(6303) .. ": 3 in 7 catches (learning)"), "a small sample is labelled learning")
local many = { zone = "Westfall", spot = "Stonescale Eel Swarm", n = 30, items = {} }
for i = 1, 7 do many.items[7000 + i] = 10 - i end
db.fishing.spots["Westfall|Stonescale Eel Swarm"] = many; ns.Cache.Bump()
M.check(#F.PoolLines("Stonescale Eel Swarm") == 1 + F.POOL_TOP + 1 and F.PoolLines("Stonescale Eel Swarm")[#F.PoolLines("Stonescale Eel Swarm")] == "+2 more", "only the top 5 plus a +more line")
-- The fallback: a shown tooltip with no unit or item whose first line is a pool.
local fake = M.frameObj("GameTooltip")
local fakeLines = {}
rawset(fake, "AddLine", function(_, t) fakeLines[#fakeLines + 1] = t end)
rawset(fake, "IsShown", function() return true end)
rawset(fake, "GetUnit", function() return nil end)
rawset(fake, "GetItem", function() return nil end)
local realTip = GameTooltip
GameTooltip = fake
GameTooltipTextLeft1 = { GetText = function() return "Oily Blackmouth School" end }
M.check(F.CheckTooltip(fake) and has(fakeLines, "Catches here") and F.HoveredPool() == "Oily Blackmouth School", "fallback also remembers the hovered pool")
M.check(not F.CheckTooltip(fake), "and only once")
rawset(fake, "GetItem", function() return 6291 end)
fakeLines = {}; M.fire("UPDATE_MOUSEOVER_UNIT")
M.check(#fakeLines == 0, "a tooltip showing an item is left alone")
GameTooltip, GameTooltipTextLeft1 = realTip, nil

-- 5. Sharing: F records round-trip through ShareData; shared catches add to yours.
local text = SD.EncodePersonal()
M.check(text:find("/F,Westfall,Oily Blackmouth School,20,", 1, true) ~= nil, "fishing spots go into the DEB2 sightings string")
local snap, sid = SD.Decode((text:gsub("^DEB2:[%w]+:", "DEB2:ffff00001111:"):gsub(":(%x+):", ":00000000:", 1)))
M.check(snap == nil, "a changed string fails its checksum")
local other = SD.Encode("ffff00001111", { vendors = {}, gather = {}, mobs = {},
  fish = { { zone = "Westfall", spot = "Oily Blackmouth School", n = 10, items = { [6303] = 5 } } } })
snap, sid = SD.Decode(other)
M.check(snap and #snap.fish == 1 and snap.fish[1].items[6303] == 5, "decoded F record")
M.check(SD.Apply(sid, snap, "abcd1234", "Friend-TestRealm"), "shared fishing applied")
rows = F.CatchesOf(6303)
M.check(rows[1].catches == 30 and rows[1].seen == 10, "shared catches added to yours")
local bad = SD.Encode("ffff00002222", { vendors = {}, gather = {}, mobs = {},
  fish = { { zone = "Westfall", spot = "X", n = 2, items = { [6303] = 5 } } } })
M.check(#SD.Decode(bad).fish == 0, "an item seen more often than the catches is rejected")

-- 6. Forever Fishing: shown only when loaded and its /fish exists; runs that handler, guarded.
M.check(not F.ShowLink(6303), "not loaded: nothing fishing-related")
M.loaded = { ForeverFishing = true }
M.check(not F.ShowLink(6303) and not F.OpenFF(), "loaded but no /fish registered: no link")
local ran, lastMsg = 0, nil
SLASH_TESTFISH1 = "/fish"
SlashCmdList.TESTFISH = function(msg) ran = ran + 1; lastMsg = msg end
M.check(F.ShowLink(6303) and not F.ShowLink(2589), "loaded: link on fish only")
M.check(F.OpenFF() and ran == 1, "OpenFF runs /fish")
M.check(lastMsg == "journal", "OpenFF passes journal so /fish opens the Fishing Journal")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 6303, false)
M.check(has(tipLines, "Open in Forever Fishing: /fish journal"), "fish tooltip names /fish journal when Forever Fishing is installed")
M.check(has(tipLines, "Forever Fishing by Hamish336: https://www.curseforge.com/wow/addons/forever-fishing"), "fish tooltip credits Forever Fishing with its CurseForge link")
SlashCmdList.TESTFISH = function() error("boom") end
M.check(F.OpenFF() == false, "an error in /fish is caught")
M.done("Learn and fishing (1.6.0)")
