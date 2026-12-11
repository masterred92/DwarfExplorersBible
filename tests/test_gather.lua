-- 1.8.0: gathering routes (Gather.lua, GatherNodes.lua): node skills, colours for your skill, zones nearest first.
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
local hooks = {}
hooksecurefunc = function(tbl, name, fn) hooks[name] = fn; return tbl end
local zone, sub = "Elwynn Forest", ""
GetRealZoneText = function() return zone end
GetSubZoneText = function() return sub end
local CLASS = { [2589] = 7, [6291] = 0, [4634] = 15, [21228] = 15, [728] = 9, [3818] = 7, [2447] = 7 }
C_Item = { GetItemInfoInstant = function(id) if CLASS[id] then return id, "", "", "", 134400, CLASS[id], 0 end end }
local bag = { [1] = 4634, [2] = 21228 }
C_Container = { UseContainerItem = function() end, GetContainerItemID = function(b, s) return b == 0 and bag[s] or nil end }
local guidItem
C_TooltipInfo = { GetItemByGUID = function() return guidItem and { id = guidItem } or nil end }

local ns = M.loadAddon(".", "DwarfExplorersBible")
ns.CommunityDrops = nil
M.fire("PLAYER_LOGIN")
local RM, G, W = ns.RM, ns.Gather, ns.Where
local db = KennyDwarfExplorersBibleDB
local function has(lines, s) for _, l in ipairs(lines) do if tostring(l):find(s, 1, true) then return true end end return false end

local loot = {}
GetNumLootItems = function() return #loot end
GetLootSlotType = function(i) return loot[i].kind end
GetLootSlotInfo = function() return 134400, "x", 1, nil, 1 end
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
local CHEST = "GameObject-0-4372-0-1-2843-00000000A1"


local mySkill = { [182] = 50, [186] = 70 }   -- Herbalism, Mining by skill line
GetProfessions = function() return 1, 2 end
GetProfessionInfo = function(i) local line = ({ 182, 186 })[i]; return "x", 1, mySkill[line], 300, 0, 0, line end
local printed = {}
local function out(m) printed[#printed + 1] = m end

-- 1. Bundled data: skills from GatherLite (MIT), zones from the Classic wiki (CC BY-SA), all zones known to Zones.lua.
local tin = G.Nodes(2771)[1]
M.check(tin and tin.kind == "ore" and tin.name == "Tin Vein" and tin.min == 65 and tin.levels[2] == 90 and tin.levels[3] == 115 and tin.levels[4] == 165, "Tin Vein: Mining 65, yellow 90, green 115, grey 165")
local unknownZone
for item, rows in pairs(ns.GatherNodes) do
  for _, n in ipairs(G.Nodes(item)) do for _, z in ipairs(n.zones) do if not ns.Zones.zones[z] then unknownZone = z end end end
  M.check(#rows > 0 and G.Nodes(item)[1].min, "item " .. item .. " has a node with a minimum skill")
end
M.check(unknownZone == nil, "every hint zone is a zone the client map tables know")
M.check(#G.Nodes(2589) == 0 and #G.Lines(2589) == 0, "Linen Cloth is not gathered: no lines")
local onlyMin = G.Nodes(219401)[1]
M.check(onlyMin and onlyMin.name == "Cold Iron Deposit" and onlyMin.min == 125 and onlyMin.levels == nil, "a node that publishes only its minimum has no tiers")

-- 2. Your skill, read live by profession id; colours by node skill.
M.check(G.MySkill("ore") == 70 and G.MySkill("herb") == 50, "Mining 70 and Herbalism 50 read from the client")
M.check(G.Tier(tin, 60) == "locked" and G.Tier(tin, 70) == "orange" and G.Tier(tin, 90) == "yellow" and G.Tier(tin, 115) == "green" and G.Tier(tin, 165) == "grey", "tier by skill: locked, orange, yellow, green, grey")
M.check(G.Tier(onlyMin, 100) == "locked" and G.Tier(onlyMin, 125) == "open" and G.Tier(tin, nil) == nil, "min-only nodes are open or locked; no skill, no tier")
local noProf = GetProfessions
GetProfessions = function() return nil end
M.check(G.MySkill("ore") == nil, "no professions: no skill")
GetProfessions = noProf

-- 3. Zones: where you found it first (nearest first), then the Classic hint (nearest first).
M.check(W.Note(2771, "mine", "Loch Modan"), "a Tin sighting")
W.Note(2771, "mine", "Loch Modan"); W.Note(2771, "mine", "Darkshore")
local zs = G.Zones(2771, "Elwynn Forest")
M.check(zs[1].zone == "Loch Modan" and zs[1].n == 2 and zs[2].zone == "Darkshore" and zs[2].n == 1, "logged zones first, nearest first")
local hint = {}
for i = 3, #zs do hint[#hint + 1] = zs[i] end
local ordered = #hint > 1
for i = 2, #hint do if hint[i].n ~= 0 or hint[i - 1].cost > hint[i].cost then ordered = false end end
M.check(ordered and #hint >= 3, "then the Classic hint zones, nearest first, none repeated")
local seen = {}
for _, z in ipairs(zs) do M.check(not seen[z.zone], "zone listed once: " .. z.zone); seen[z.zone] = true end

-- 4. Tooltip lines.
local lines = G.Lines(2771)
M.check(lines[1].text == "Tin Vein: Mining 65 — you're at 70: orange" and lines[1].color[1] == 1, "tooltip: node, skill, your colour")
M.check(lines[2].text:find("^Gather in: Loch Modan %(found 2x%), Darkshore %(found 1x%), ") and lines[2].text:find("%(Classic hint%)") and lines[2].text:find(" %+%d+$"), "tooltip: zones with your counts, then hints, then +more")
M.check(G.Lines(2771, true)[1].text:find("(yellow 90, green 115, grey 165)", 1, true), "Shift shows the tiers")
mySkill[186] = nil; GetProfessions = function() return 1 end
M.check(G.Lines(2771)[1].text == "Tin Vein: Mining 65 (yellow 90, green 115, grey 165)", "without Mining the tiers are shown instead of a colour")
mySkill[186] = 70; GetProfessions = function() return 1, 2 end
tipLines = {}
RM.AddTooltipLines(GameTooltip, 2771, false)
M.check(has(tipLines, "Tin Vein: Mining 65") and has(tipLines, "Gather in:"), "the item tooltip carries the gathering lines")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 2589, false)
M.check(not has(tipLines, "Gather in:"), "an item that isn't gathered carries none")

-- 5. Best nodes for your skill.
local best = G.Best()
M.check(#best == 2 and best[1].prof == "Herbalism" and best[2].prof == "Mining" and best[2].skill == 70, "best list per profession you have")
local rows = best[2].rows
local ok = #rows > 0 and #rows <= G.MAX_NODES and rows[1].tier == "orange"
for _, r in ipairs(rows) do if r.tier ~= "orange" and r.tier ~= "yellow" and r.tier ~= "green" and r.tier ~= "open" then ok = false end end
M.check(ok, "only nodes you can gather that still give skill-ups (or publish only a minimum), orange first")
G.Print(out)
M.check(#printed > 3 and printed[1]:find("^Herbalism 50") and has(printed, "Mining 70") and has(printed, "Classic hint") and has(printed, "Tin Vein (orange)"), "/deb gather prints each profession's best nodes")
printed = {}
GetProfessions = function() return nil end
G.Print(out)
M.check(printed[1]:find("no Herbalism or Mining", 1, true), "/deb gather without gathering professions says so")
SlashCmdList.KENNYDWARFEXPLORERSBIBLE("gather")

-- 1.8.1: recommendations are unique and unavailable API is handled safely.
GetProfessions = function() return 1, 2 end
for _, p in ipairs(G.Best()) do
  local unique = {}
  for _, row in ipairs(p.rows) do
    M.check(not unique[row.name], "one recommendation per node")
    unique[row.name] = true
  end
end
GetProfessions = function() error("unavailable") end
local skillOK = pcall(G.MySkill, "herb")
M.check(skillOK, "unavailable profession API does not throw")

M.done("Gathering routes (1.8.0)")
