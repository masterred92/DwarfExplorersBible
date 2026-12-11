-- 1.8.0: a fast-loot addon empties the window on LOOT_READY, before LOOT_OPENED. Loot.lua's snapshot keeps every recorder working.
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


-- A fast-loot addon: the window is full at LOOT_READY and already empty at LOOT_OPENED.
local function fast(guid, items, isFromItem)
  window(guid, items); M.fire("LOOT_READY", true)
  loot = {}
  M.fire("LOOT_OPENED", true, isFromItem or false)
end
local CHEST = "GameObject-0-4372-0-1-2843-00000000A1"
local POOL = "GameObject-0-4372-0-1-180682-00000000AA"
postCalls[4](GameTooltip, { guid = CHEST, lines = { { leftText = "Battered Chest" } } })
postCalls[4](GameTooltip, { guid = POOL, lines = { { leftText = "Oily Blackmouth School" } } })

-- 1. Chest (treasure).
fast(CHEST, { 2589, 728 })
local s = db.treasure.spots["o|2843|Westfall|Sentinel Hill"]
M.check(s and s.n == 1 and s.items[2589] == 1 and s.items[728] == 1, "chest emptied before LOOT_OPENED is still recorded")
M.fire("LOOT_OPENED", true, false)
M.check(s.n == 1, "a second LOOT_OPENED for the same session is not counted again")
M.fire("LOOT_CLOSED")
M.advance(61); fast(CHEST, { 2589 })
M.check(s.n == 2, "a new session (LOOT_READY again) is a new opening")

-- 2. Mob drops.
M.advance(5); fast("Creature-0-4372-0-1-116-0000000001", { 2589, 728 })
local d = db.drops[116]
M.check(d and d[728] and d[728].seen == 1 and d[728].loots == 1 and d[2589] and d[2589].seen == 1, "corpse emptied before LOOT_OPENED: drops counted")
M.fire("LOOT_CLOSED")

-- 3. Fishing (pool name and catches).
fishing = true
M.advance(5); fast(POOL, { 6291 })
fishing = false
local f = db.fishing.spots["Westfall|Oily Blackmouth School"]
M.check(f and f.n == 1 and f.items[6291] == 1, "fishing catch emptied by the fast looter is counted once")
M.check(db.treasure.spots["o|180682|Westfall|Sentinel Hill"] == nil, "and a pool is still not a container")
-- The Materials page: a fished-up item is no longer "Not seen in the world yet".
local card = ns.RM.CalloutCard(6291, "Westfall", 10)
M.check(card.kind == "farmHere" and card.detail == "Fished from Oily Blackmouth School, Westfall", "Materials callout: Fished from <pool>, <zone>")
card = ns.RM.CalloutCard(6291, "Elwynn Forest", 10)
M.check(card.kind == "nearest" and card.detail:find("Fished from Oily Blackmouth School, Westfall", 1, true) ~= nil, "from another zone it is the nearest spot")
local wf = ns.Where.WhereToFarm(6291, "Westfall", 10)
M.check(not wf.empty and wf.here.gather[1].spot == "Oily Blackmouth School" and wf.here.gather[1].n == 1, "WhereToFarm carries the pool and the count")
M.check(ns.Where.TooltipText(6291) == "Fish here: Westfall", "tooltip: Fish here")
M.fire("LOOT_CLOSED")

-- 4. Gathering (Where.lua): the herb cast, then the window.
M.advance(61); M.fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 2366)
fast("GameObject-0-4372-0-1-1618-00000000A4", { 2447 })
local g = ns.Where.AllGather()["Westfall"]
M.check(g and g[2447] and g[2447].k == "herb" and g[2447].n == 1, "herb emptied by the fast looter is a gathering sighting")
M.check(db.treasure.spots["o|1618|Westfall|Sentinel Hill"] == nil, "and not a container")
M.fire("LOOT_CLOSED")

-- 5. Lockbox from your bags (isFromItem).
guidItem = 4634
M.advance(5); fast("Item-4372-0-4000000000A1B2C3", { 2589, 3818 }, true)
local box = db.treasure.spots["i|4634||"]
M.check(box and box.n == 1 and box.items[3818] == 1, "lockbox emptied before LOOT_OPENED is recorded")
M.fire("LOOT_CLOSED")

-- 6. No LOOT_READY (the old order) still works from the live window; a window with nothing in it records nothing.
M.advance(61); window(CHEST, { 2589 }); M.fire("LOOT_OPENED", false, false)
M.check(s.n == 3, "LOOT_OPENED alone reads the live window")
M.fire("LOOT_CLOSED")
loot = {}; M.fire("LOOT_READY", true); M.fire("LOOT_OPENED", true, false)
M.check(s.n == 3, "an empty window records nothing")
M.fire("LOOT_CLOSED")

-- 7. A stale snapshot (a window that never opened) is not used for the next window.
window(CHEST, { 2589 }); M.fire("LOOT_READY", true)
M.advance(120); window("GameObject-0-4372-0-1-2850-00000000B1", { 6291 }); M.fire("LOOT_OPENED", false, false)
M.check(db.treasure.spots["o|2850|Westfall|Sentinel Hill"] and s.n == 3, "a snapshot older than a minute is dropped for the live window")

-- 8. A window that closes without a LOOT_OPENED is recorded from its snapshot, once.
M.advance(61); window(CHEST, { 2589 }); M.fire("LOOT_READY", true); loot = {}
M.fire("LOOT_CLOSED")
M.check(s.n == 4, "LOOT_READY then LOOT_CLOSED (no LOOT_OPENED) still records the opening")
M.fire("LOOT_CLOSED")
M.check(s.n == 4, "and a second close records nothing")

-- 9. Kenny's case: Forever Fishing's fast loot, a pool, and a client that names only the bobber (or nothing) as the source.
C_Spell = { GetSpellName = function(id) return id == 7620 and "Fishing" or "Other" end }
local ME = "Player-1-0001"
local function lootMsg(id, guid) M.fire("CHAT_MSG_LOOT", "You receive loot: " .. link(id) .. ".", "", "", "", "", 0, 0, 0, "", 0, 1, guid or ME) end
local function pointAtPool() postCalls[4](GameTooltip, { guid = POOL, lines = { { leftText = "Oily Blackmouth School" } } }) end
local BOBBER = "GameObject-0-4372-0-1-35591-00000000B0"
local oily = db.fishing.spots["Westfall|Oily Blackmouth School"]

-- 9a. The bobber is the source and the flag is false: still fishing, and the pool is the one you pointed at.
M.advance(61); pointAtPool()
local n0 = oily.n
fishing = false
fast(BOBBER, { 6291 })
M.check(oily.n == n0 + 1 and oily.items[6291] >= 1, "a bobber window is a fishing catch even when IsFishingLoot says no; it goes to the pool you pointed at")
M.fire("LOOT_CLOSED")

-- 9b. No source at all, and the flag only turns true by LOOT_OPENED.
M.advance(5); pointAtPool()
loot = { { kind = 1, link = link(6303), sources = {} } }; fishing = false; M.fire("LOOT_READY", true); fishing = true; loot = {}
M.fire("LOOT_OPENED", true, false)
fishing = false
M.check(oily.n == n0 + 2, "no source GUID and a flag that is only set at LOOT_OPENED: still counted once, at the pointed-at pool")
M.fire("LOOT_CLOSED")

-- 9c. The fast looter empties the window BEFORE our LOOT_READY handler: only the loot messages remain.
M.advance(5); pointAtPool()
M.fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-9", 7620)
loot = {}; M.fire("LOOT_READY", true); M.fire("LOOT_OPENED", true, false); M.fire("LOOT_CLOSED")
lootMsg(6291); M.advance(0.5); lootMsg(6303)
M.advance(F.GROUP_GAP + 0.5)
M.check(oily.n == n0 + 3, "an emptied window is counted once from the loot messages (two items, one catch)")
M.fire("UNIT_SPELLCAST_CHANNEL_STOP")

-- 9d. The window path and the messages for the same catch are one catch.
M.advance(10); pointAtPool(); M.fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-10", 7620)
fast(BOBBER, { 6291 })
lootMsg(6291); M.advance(F.GROUP_GAP + 0.5)
M.check(oily.n == n0 + 4, "a catch the window recorded is not counted again from its loot message")
M.fire("UNIT_SPELLCAST_CHANNEL_STOP"); M.fire("LOOT_CLOSED")

-- 9e. Other people's loot, loot when you are not fishing, and no pool pointed at (open water).
M.advance(10)
lootMsg(6291, "Player-1-0777"); M.advance(F.GROUP_GAP + 0.5)
M.check(oily.n == n0 + 4, "another player's loot message is not yours")
M.advance(60)
lootMsg(6291); M.advance(F.GROUP_GAP + 0.5)
M.check(oily.n == n0 + 4 and not db.fishing.spots["Westfall|Open water"], "loot while you aren't fishing is not a catch")
M.advance(F.HOVER_TTL + 1)
M.fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-11", 7620)
loot = {}; M.fire("LOOT_READY", true); M.fire("LOOT_OPENED", true, false)
lootMsg(6291); M.advance(F.GROUP_GAP + 0.5)
M.check(db.fishing.spots["Westfall|Open water"] and db.fishing.spots["Westfall|Open water"].n == 1, "no pool known: Open water, <zone>")
M.fire("UNIT_SPELLCAST_CHANNEL_STOP")
M.check(#F.TraceLines() > 3 and has(F.TraceLines(), "loot messages recorded at Open water"), "/deb fishlog has the trail")

-- 1.8.1: two READY events, second after another addon emptied the window.
M.fire("LOOT_CLOSED"); M.advance(61)
local repeatGUID = "GameObject-0-4372-0-1-2843-00000000F1"
local beforeN = s.n
window(repeatGUID, { 2589 }); M.fire("LOOT_READY", true)
loot = {}; M.fire("LOOT_READY", true); M.fire("LOOT_OPENED", true, false)
M.check(s.n == beforeN + 1, "repeated READY preserves original full observation")
M.fire("LOOT_CLOSED")
-- An item GUID preserves bag context even when OPENED was missed.
M.advance(61); guidItem = 4634
local beforeBox = box.n
window("Item-4372-0-4000000000A1B2FF", { 3818 }); M.fire("LOOT_READY", true)
loot = {}; M.fire("LOOT_CLOSED")
M.check(box.n == beforeBox + 1, "closed fallback retains item GUID context")
-- No valid contents must not increment denominator.
M.advance(61); loot = {}; M.fire("LOOT_OPENED", false, true)
M.check(box.n == beforeBox + 1, "empty item observation does not count")
M.fire("LOOT_CLOSED"); M.advance(61)
guidItem = nil; hooks.UseContainerItem(0, 2)
window("Item-4372-0-4000000000A1B2D1", { 3818 }); M.fire("LOOT_OPENED", false, true)
local trunk = db.treasure.spots["i|21228||"]
local trunkCount = trunk.n
M.fire("LOOT_CLOSED")
window("Item-4372-0-4000000000A1B2D2", { 3818 }); M.fire("LOOT_OPENED", false, true)
M.check(trunk.n == trunkCount, "pending bag attribution is single use")
M.fire("LOOT_CLOSED"); M.advance(61)
zone = "Westfall"; pointAtPool()
M.fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-location", 7620)
local priorFish = oily.n
lootMsg(6291); zone = "Duskwood"
M.advance(F.GROUP_GAP + 0.5)
M.check(oily.n == priorFish + 1, "fallback retains location at receipt")
M.fire("UNIT_SPELLCAST_CHANNEL_STOP")

-- Consecutive casts within one timer gap must not combine or reuse a pool hint.
M.advance(61); zone = "Westfall"; pointAtPool()
local open = db.fishing.spots["Westfall|Open water"]
local poolN, openN = oily.n, open.n
M.fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-A", 7620)
lootMsg(6291)
M.advance(0.2)
M.fire("UNIT_SPELLCAST_CHANNEL_STOP")
M.fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-B", 7620)
lootMsg(6303)
M.advance(F.GROUP_GAP + 0.5)
M.check(oily.n == poolN + 1 and open.n == openN + 1, "each cast has its own buffer and pool hint")
M.fire("UNIT_SPELLCAST_CHANNEL_STOP")

M.done("LOOT_READY snapshot (1.8.0)")
