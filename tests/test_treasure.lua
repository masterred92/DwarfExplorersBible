-- 1.7.0: containers (Treasure.lua): world objects and bag items you open, what they held, tooltips, sync.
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
local zone, sub = "Westfall", "Sentinel Hill"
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
local RM, T, SD, F, Le = ns.RM, ns.Treasure, ns.ShareData, ns.Fishing, ns.Learn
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

-- 1. Bundled client data: which bag items open, and the Lockpicking skill of their lock.
M.check(T.Lock(4634) == 70 and T.Lock(4632) == 1 and T.Lock(21228) == 0 and T.Lock(2589) == nil, "Iron Lockbox needs Lockpicking 70; Mithril Bound Trunk has no lock; Linen Cloth doesn't open")

-- 2. World containers: named from the tooltip, counted once per opening, recorded with zone and subzone.
postCalls[4](GameTooltip, { guid = CHEST, lines = { { leftText = "Battered Chest" } } })
window(CHEST, { 2589, 6291, 728 }); M.fire("LOOT_OPENED", false, false)
local s = db.treasure.spots["o|2843|Westfall|Sentinel Hill"]
M.check(s and s.n == 1 and s.items[2589] == 1 and s.items[6291] == 1 and s.items[728] == 1, "a chest opening is recorded with every item in it")
M.fire("LOOT_OPENED", false, false)
M.check(s.n == 1, "the same chest again within a minute is the same opening")
M.advance(61); window(CHEST, { 2589 }); M.fire("LOOT_OPENED", false, false)
M.check(s.n == 2 and s.items[2589] == 2 and s.items[6291] == 1, "after it respawns it counts again")
zone, sub = "Duskwood", ""
M.advance(61); window("GameObject-0-4372-0-1-2843-00000000A2", { 2589 }); M.fire("LOOT_OPENED", false, false)
M.check(db.treasure.spots["o|2843|Duskwood|"].n == 1, "another zone is its own place")
M.advance(61); M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 3365)   -- Opening
window("GameObject-0-4372-0-1-2844-00000000A3", { 6291 }); M.fire("LOOT_OPENED", false, false)
M.check(db.treasure.spots["o|2844|Duskwood|"].n == 1, "a locked chest opened with an Opening cast is recorded too")
M.advance(61); M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 2366)   -- Herb Gathering
window("GameObject-0-4372-0-1-1618-00000000A4", { 2447 }); M.fire("LOOT_OPENED", false, false)
M.check(db.treasure.spots["o|1618|Duskwood|"] == nil, "a gathered herb is not a container")
M.advance(5); window("Creature-0-4372-0-1-116-0000000001", { 2589 }); M.fire("LOOT_OPENED", false, false)
M.check(next(db.treasure.spots, next(db.treasure.spots)) ~= nil and db.treasure.spots["o|116|Duskwood|"] == nil, "a corpse is not a container")
fishing = true
M.advance(5); window("GameObject-0-4372-0-1-180682-00000000AA", { 6291 }); M.fire("LOOT_OPENED", false, false)
fishing = false
M.check(db.treasure.spots["o|180682|Duskwood|"] == nil and db.fishing.spots["Duskwood|Fishing pool"] ~= nil, "a fishing pool is fishing, not a container")
M.check(T.Name("o", 2843) == "Battered Chest" and T.Name("o", 2844) == "Unnamed container", "names come from the tooltip; unseen ones say so")

-- 3. Bag items: the item is found from its GUID, else from the bag item you just used; stale uses don't count.
guidItem = 4634
window("Item-4372-0-4000000000A1B2C3", { 2589, 3818 }); M.fire("LOOT_OPENED", false, true)
local box = db.treasure.spots["i|4634||"]
M.check(box and box.n == 1 and box.items[3818] == 1, "a lockbox opened from your bags, found by its item GUID")
guidItem = nil
hooks.UseContainerItem(0, 2)
window("Item-4372-0-4000000000A1B2C4", { 3818 }); M.fire("LOOT_OPENED", false, true)
M.check(db.treasure.spots["i|21228||"] and db.treasure.spots["i|21228||"].n == 1, "else the last bag item you used")
M.advance(6)
window("Item-4372-0-4000000000A1B2C5", { 3818 }); M.fire("LOOT_OPENED", false, true)
M.check(db.treasure.spots["i|21228||"].n == 1 and db.treasure.spots["i|4634||"].n == 1, "a use from a while ago isn't guessed")

-- 4. Tooltips: where a material was found, what a container opens into, its lock; recipe items leave it to "Learn from".
tipLines = {}
RM.AddTooltipLines(GameTooltip, 6291, false)
M.check(has(tipLines, "Found in: Battered Chest, Westfall (2 of 2 opened)") or has(tipLines, "Found in: Battered Chest, Westfall (1 of 2 opened)"), "material tooltip: Found in: container, zone (n of M opened)")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 4634, false)
M.check(has(tipLines, "Opens into (Dwarf Explorer's Bible):") and has(tipLines, "Linen Cloth (1 of 1)") and has(tipLines, "Needs Lockpicking 70"), "lockbox tooltip: contents and the lock skill")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 2447, false)
M.check(not has(tipLines, "Opens into") and not has(tipLines, "Found in"), "an item that isn't openable and was never found in a container says nothing")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 21228, false)
M.check(has(tipLines, "Opens into") and has(tipLines, "Needs Lockpicking") == false, "a trunk with no lock: no lock line")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 728, false)
local twice = 0
for _, l in ipairs(tipLines) do if tostring(l):find("Battered Chest", 1, true) then twice = twice + 1 end end
M.check(twice == 1 and has(Le.ItemLines(728), "Found in: Battered Chest, Westfall (1 of 2 opened)"), "recipe item: the chest is listed once, under Learn from")

-- 5. Fishing treasure and lockbox drops are linked from the container's own record.
db.fishing.spots["Westfall|Open water"] = { zone = "Westfall", spot = "Open water", n = 30, items = { [21228] = 3 } }
ns.Cache.Bump()
local fished = F.CatchesOf(21228)
M.check(#fished == 1 and fished[1].pct == 10, "a fished-up trunk shows in the fishing log")
window("Creature-0-4372-0-1-117-0000000009", { 4634 }); M.fire("LOOT_OPENED", false, false)
M.check(db.drops[117] and db.drops[117][4634].seen == 1, "a lockbox dropped by a mob is counted like a trade good")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 4634, false)
M.check(has(tipLines, "Dropped by NPC 117"), "lockbox tooltip: dropped by")

-- 6. Groups for the Treasure tab: your zone first, then bag items, then other zones nearest first.
local groups = T.Groups("Duskwood")
M.check(groups[1].title == "Duskwood" and groups[2].title == "Opened from your bags" and groups[3].title == "Westfall", "your zone, bag items, other zones")
M.check(#groups[2].entries == 2 and groups[2].entries[1].kind == "i", "bag containers listed")
local n, zones = T.Summary()
M.check(n == 5 and zones == 2, "summary: containers and zones")
local held = T.Contents(T.All()["o|2843|Westfall"])
M.check(held[1].id == 2589 and held[2].id == 728 and held[3].id == 6291, "materials and recipes first, then the rest")

-- 7. Sharing: T records round-trip; other clients' records add to yours; unknown record types are skipped.
local text = SD.EncodePersonal()
M.check(text:find("/T,o,2843,Westfall,Sentinel Hill,2,", 1, true) ~= nil and text:find("/T,i,4634,,,1,", 1, true) ~= nil, "containers go into the sightings string")
local other = SD.Encode("ffff00001111", { vendors = {}, gather = {}, mobs = {}, fish = {},
  treasure = { { kind = "o", id = 2843, zone = "Westfall", sub = "Moonbrook", n = 10, items = { [6291] = 4 } },
    { kind = "i", id = 4634, zone = "", sub = "", n = 5, items = { [3818] = 2 } } } })
local snap, sid = SD.Decode(other)
M.check(snap and #snap.treasure == 2 and snap.treasure[1].items[6291] == 4, "decoded T records")
M.check(SD.Apply(sid, snap, "abcd1234", "Friend-TestRealm"), "shared containers applied")
local all = T.All()["o|2843|Westfall"]
M.check(all.n == 12 and all.items[6291] == 5 and all.subs["Moonbrook"] == 10 and all.subs["Sentinel Hill"] == 2, "shared openings added to yours, subzones kept")
M.check(T.All()["i|4634|"].n == 6, "shared bag containers add up")
local function rebuild(rec)   -- a snapshot string with hand-made records (checksum made valid)
  local sidx = "ffff00002222"
  return "DEB2:" .. sidx .. ":" .. ns.DropShare.Hash(sidx .. ":" .. rec) .. ":" .. rec
end
local mixed = SD.Decode(rebuild("Z,whatever,1/T,o,2843,Westfall,,3,6291:5/T,x,1,A,,2/T,o,2843,,,2/T,o,9,Elwynn Forest,,4,6291:2:9/T,o,2843,Westfall,,3,6291:2/V,Bob,Elwynn Forest,,5:10:0"))
M.check(mixed and #mixed.treasure == 2 and mixed.treasure[1].zone == "Westfall" and next(mixed.treasure[1].items) == nil
  and next(mixed.treasure[2].items) == nil and #mixed.vendors == 1,
  "unknown record types are skipped; bad kind, empty zone and duplicates are rejected; bad items are dropped")
-- 8. 1.6.0 stored container finds as gathering kind "open"; they are dropped, shared ones ignored.
db.gather["Westfall"] = db.gather["Westfall"] or {}
db.gather["Westfall"][728] = { k = "open", n = 2 }
ns.Where.Attach(db)
M.check(db.gather["Westfall"][728] == nil, "old 'open' gathering sightings are removed")
db.sightShares.x = { gather = { { zone = "Westfall", id = 728, k = "open", n = 3 } } }
ns.Cache.Bump()
M.check(ns.Where.AllGather()["Westfall"] == nil or ns.Where.AllGather()["Westfall"][728] == nil, "shared 'open' sightings are ignored")
M.done("Treasure (1.7.0)")
