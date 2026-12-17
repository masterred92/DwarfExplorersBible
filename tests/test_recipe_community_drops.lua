-- Community Drop Tables drops of recipe items: lookup, layering with DEB's own drops and Classic hints, line text.
package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
local tipLines = {}
GameTooltip = M.frameObj("GameTooltip")
rawset(GameTooltip, "AddLine", function(_, t) tipLines[#tipLines + 1] = t end)
rawset(GameTooltip, "AddDoubleLine", function(_, a, b) tipLines[#tipLines + 1] = a .. " = " .. b end)
UISpecialFrames, tinsert = {}, table.insert
GetMoneyString = function(c) return c .. "c" end
TooltipDataProcessor = { AddTooltipPostCall = function() end }
Enum = { TooltipDataType = { Item = 0, Unit = 2, Object = 4 }, ItemClass = { Tradegoods = 7 }, LootSlotType = { Item = 1, Money = 2 } }
hooksecurefunc = function() end
GetRealZoneText = function() return "Westfall" end
GetSubZoneText = function() return "" end
local CLASS = { [2589] = 7 }
C_Item = { GetItemInfoInstant = function(id) if CLASS[id] then return id, "", "", "", 134400, CLASS[id], 0 end end }

local ns = M.loadAddon(".", "DwarfExplorersBible")
M.fire("PLAYER_LOGIN")
local Le, R, D, RM = ns.Learn, ns.DropReference, ns.Drops, ns.RM
local db = KennyDwarfExplorersBibleDB
local data = ns.CommunityDrops
local function has(lines, s) for _, l in ipairs(lines) do if tostring(l):find(s, 1, true) then return true end end return false end
local function indexOf(lines, s) for i, l in ipairs(lines) do if tostring(l):find(s, 1, true) then return i end end end
local function resetReference()
  assert(loadfile("DropReference.lua"))("DwarfExplorersBible", ns)
  R = ns.DropReference
end

-- 1. Bundled data: recipe drops in their own table, separate from the material index.
local items, pairs_, recipeItems = 0, 0, 0
for item in pairs(data.items) do
  items = items + 1
  if Le.IsRecipeItem(item) then recipeItems = recipeItems + 1 end
  pairs_ = pairs_ + #data.items[item] / 3
end
M.check(items == 215 and pairs_ == 6976 and recipeItems == 0, "material drops unchanged: 215 materials, 6,976 pairs, no recipe items")
local n, rp = 0, 0
for item, triples in pairs(data.recipes) do
  n = n + 1
  rp = rp + #triples / 3
  M.check(Le.IsRecipeItem(item), "recipe table holds only recipe items")
end
M.check(n == 387 and rp == 742, "387 recipe items with 742 mob/recipe pairs from the bundled snapshot")
local helm = R.RecipeSources(251351)
local bosses = {}
for _, row in ipairs(helm) do bosses[D.MobName(row.cid)] = row end
M.check(bosses["Charlga Razorflank"] and bosses["Charlga Razorflank"].seen == 1 and bosses["Charlga Razorflank"].loots == 15,
  "Plans: Guard's Chain Helm: Charlga Razorflank 1 in 15")
M.check(#R.RecipeSources(2589) == 0 and #R.RecipeSources(728) == 0, "no recipe drops for Linen Cloth or a recipe without community drops")
M.check(#R.Sources(251351) == 0, "recipe drops stay out of the material source list")
local mobRecipes = 0
for _, row in ipairs(R.ForMob(4421) or {}) do if Le.IsRecipeItem(row.item) then mobRecipes = mobRecipes + 1 end end
M.check(R.ForMob(4421) ~= nil and mobRecipes == 0, "mob material list for Charlga Razorflank has no recipe items")

-- 2. Line text and order: dungeon boss, a recipe with no Classic hint, one with a Classic hint.
local lines = Le.ItemLines(251346)
M.check(lines[1] == "Community: dropped by Lord Pythas: 1 in 26 looted corpses", "dungeon boss recipe drop line")
M.check(not has(lines, "Source not confirmed yet"), "a community drop replaces 'Source not confirmed yet'")
lines = Le.ItemLines(14486)
M.check(lines[1] == "Community: dropped by Overmaster Pyron: 2 in 7 looted corpses" and #lines == 1,
  "Cloak of Fire had no Classic hint: only the community line")
lines = Le.ItemLines(2406)
M.check(lines[1] == "Community: dropped by Dustwind Savage: 1 in 125 looted corpses"
  and lines[2] == "Community: dropped by Kul Tiras Marine: 1 in 172 looted corpses" and lines[3] == "In Classic: world drop",
  "community drops first, then the Classic hint")
lines = Le.ItemLines(14504)
M.check(#lines == 5 and lines[5] == "+3 more" and lines[1]:find("^Community: dropped by NPC %d+: ") ~= nil,
  "more than four community mobs: four lines and '+3 more'")
M.check(has(Le.ItemLines(252794), "Community: dropped by NPC 3872: 1 in 3 looted corpses"),
  "unnamed mobs are kept and named like material sources (NPC <id>)")
lines = Le.ItemLines(728)
M.check(lines[1] == "Source not confirmed yet" and lines[2] == "In Classic: sold by Kendor Kabonka (Alliance)",
  "a recipe without community drops keeps 'Source not confirmed yet' and its Classic hint")

-- 3. Tooltips: the recipe item and the recipe row in the Materials list.
tipLines = {}
Le.AddTooltip(GameTooltip, 251346)
M.check(has(tipLines, "Learn from:") and has(tipLines, "  Community: dropped by Lord Pythas: 1 in 26 looted corpses"),
  "recipe item tooltip shows the community drop")
tipLines = {}
Le.AddRecipeLines(GameTooltip, Le.RecipeOf(Le.Teaches(14486)))
M.check(has(tipLines, "Community: dropped by Overmaster Pyron"), "recipe row tooltip shows the community drop")

-- 4. Layering: DEB's own drops first, then community drops, then the Classic hint.
local loot = {}
GetNumLootItems = function() return #loot end
GetLootSlotType = function(i) return loot[i].kind end
GetLootSlotInfo = function(i) return 134400, "x", 1, nil, 1 end
GetLootSlotLink = function(i) return loot[i].link end
GetLootSourceInfo = function(i) return unpack(loot[i].sources) end
IsFishingLoot = function() return false end
UnitIsDead = function() return false end
local function link(id) return "|cffffffff|Hitem:" .. id .. "::::::::|h[x]|h|r" end
local function window(guid, items)
  loot = {}
  for _, id in ipairs(items) do loot[#loot + 1] = { kind = 1, link = link(id), sources = { guid, 1 } } end
end
window("Creature-0-4372-0-1-116-0000000001", { 2406 }); M.fire("LOOT_OPENED", false, false)
window("Creature-0-4372-0-1-116-0000000002", { 2589 }); M.fire("LOOT_OPENED", false, false)
lines = Le.ItemLines(2406)
local own, community, classic = indexOf(lines, "Dropped by Defias Bandit"), indexOf(lines, "Community: dropped by"), indexOf(lines, "In Classic")
M.check(own == 1 and community and community > own and classic and classic > community,
  "DEB's own drop, then community drops, then the Classic hint")
M.check(lines[1] == "Dropped by Defias Bandit, Westfall: 1 in 2 looted corpses", "DEB's own drop line is unchanged")
-- DEB saw the same mob the community saw: one line, DEB's own.
window("Creature-0-4372-0-1-3117-0000000003", { 2406 }); M.fire("LOOT_OPENED", false, false)
lines = Le.ItemLines(2406)
M.check(has(lines, "Dropped by Dustwind Savage") and not has(lines, "Community: dropped by Dustwind Savage"),
  "a mob DEB saw drop the recipe isn't repeated as a community line")

-- 5. A Classic boss hint is hidden when the community saw that boss drop the recipe.
ns.RecipeSources[251351] = "boss;Charlga Razorflank"
M.check(not has(Le.ItemLines(251351), "In Classic"), "Classic boss hint hidden when the community saw that boss drop it")
ns.RecipeSources[251351] = "boss;Someone Else (Horde)"
M.check(has(Le.ItemLines(251351), "In Classic: dropped by Someone Else (Horde)"), "a hint naming a different boss stays")

-- 6. Newer optional DropTables data replaces the bundled recipe drops too.
local built = data.built
DropTablesData = { built = built + 1, format = 1, mobs = {
  [4421] = { name = "Charlga Razorflank", buckets = { [1] = { opened = 20, items = { [251351] = { drops = 3 }, [2589] = { drops = 5 } } } } },
  [999001] = { buckets = { [1] = { opened = 4, items = { [251351] = { drops = 9 } } } } },
} }
resetReference()
local live = R.RecipeSources(251351)
M.check(#live == 1 and live[1].cid == 4421, "newer optional data replaces the bundled recipe drops")
lines = Le.ItemLines(251351)
M.check(not has(lines, "NPC 999001"), "invalid counts (more drops than opened corpses) are skipped")
M.check(has(lines, "Community: dropped by Charlga Razorflank: 3 in 20 looted corpses"), "live recipe counts are used")
M.check(not has(lines, "Community: dropped by Viscous Fallout"), "bundled recipe drops are not mixed with newer data")
local mats = 0
for _, row in ipairs(R.ForMob(4421) or {}) do if Le.IsRecipeItem(row.item) then mats = mats + 1 end end
M.check(mats == 0 and R.Sources(2589)[1] and R.Sources(2589)[1].seen == 5, "live material index still holds only materials")
DropTablesData.format = 2
resetReference()
M.check(#R.RecipeSources(251351) == 4, "incompatible external format uses the bundled recipe drops")

-- 7. Community recipe drops never enter DEB's saved or shared counters.
M.check(db.dropKills[4421] == nil and db.drops[4421] == nil and db.drops[3670] == nil, "community recipe drops do not enter personal counters")
M.done("Recipe community drops")
