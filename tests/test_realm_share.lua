-- 1.8.0: realm-wide sharing (RealmShare.lua): the hidden channel, throttled sends, checked and capped receiving.
package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
M.installLDB()
GameTooltip = M.frameObj("GameTooltip")
rawset(GameTooltip, "AddLine", function() end)
rawset(GameTooltip, "AddDoubleLine", function() end)
UISpecialFrames, tinsert = {}, table.insert
GetMoneyString = function(c) return c .. "c" end
TooltipDataProcessor = { AddTooltipPostCall = function() end }
Enum = { TooltipDataType = { Item = 0, Unit = 2 }, ItemClass = { Tradegoods = 7 }, LootSlotType = { Item = 1 } }
hooksecurefunc = function() end
C_Item = { GetItemInfoInstant = function() end }

-- Channel API.
local joinedAs, joins, leaves, removed, filters = nil, {}, 0, {}, {}
GetChannelName = function(n) if joinedAs and n == joinedAs then return 5, n end return 0 end
JoinPermanentChannel = function(n) joins[#joins + 1] = n; joinedAs = n end
LeaveChannelByName = function() leaves = leaves + 1; joinedAs = nil end
NUM_CHAT_WINDOWS = 3
ChatFrame1, ChatFrame2, ChatFrame3 = {}, {}, {}
ChatFrame_RemoveChannel = function(frame, name) removed[#removed + 1] = { frame = frame, name = name } end
ChatFrame_AddMessageEventFilter = function(event, fn) filters[event] = fn end
local inInstance = false
IsInInstance = function() return inInstance end

KennyDwarfExplorersBibleDB = { schema = 1, settings = {}, chars = {}, extra = {}, names = {}, cache = {} }
local ns = M.loadAddon(".", "DwarfExplorersBible")
ns.CommunityDrops = nil
M.fire("PLAYER_LOGIN")
local R, SD, DS, W = ns.RealmShare, ns.ShareData, ns.DropShare, ns.Where
local db = KennyDwarfExplorersBibleDB
db.dropShareId = "alicehost01"
local realSend, stamps = C_ChatInfo.SendAddonMessage, {}
C_ChatInfo.SendAddonMessage = function(prefix, ...)
  local r = realSend(prefix, ...)
  if r == 0 and prefix == "DEBREALM" then stamps[#stamps + 1] = M.clock end
  return r
end
local function realmMsgs() local out = {} for _, m in ipairs(M.addonMessages) do if m.prefix == R.PREFIX then out[#out + 1] = m end end return out end

-- 1. On by default; joins the hidden channel after login, out of combat; hides it from every chat frame.
M.check(R.Enabled() and R.PREFIX == "DEBREALM" and M.addonPrefixes["DEBREALM"], "on by default; its own prefix is registered")
M.check(#joins == 0, "nothing joined at the very moment of login")
M.combat = true
M.advance(R.JOIN_DELAY + 1)
M.check(#joins == 0, "not in combat")
M.combat = false
M.fire("PLAYER_REGEN_ENABLED"); M.advance(R.JOIN_RETRY + 1)
M.check(joins[1] == "DEBShare" and R.Number() == 5, "joined DEBShare after combat")
M.check(#removed >= 3 and removed[1].name == "DEBShare", "removed from every chat frame")
local hide = filters["CHAT_MSG_CHANNEL_NOTICE"]
M.check(hide and hide(nil, "CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "", "", "5. DEBShare") == true and not hide(nil, "CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "", "", "1. General"),
  "its notices are filtered; other channels' are not")
for _, ev in ipairs(R.FILTERED) do M.check(filters[ev], "filter on " .. ev) end
M.fire("CHAT_MSG_CHANNEL_NOTICE", "YOU_JOINED", "", "", "5. DEBShare")
M.check(R.Joined(), "the join notice is noticed")
M.advance(60)
M.check(#joins == 1, "joined once")

-- 2. Sending: trimmed, batched, throttled.
local zonesFor = { "Elwynn Forest", "Westfall", "Duskwood" }
for i = 1, 150 do W.Note(2000 + i, "herb", zonesFor[i % 3 + 1]) end
local snap = R.Snapshot()
M.check(#snap.gather == R.CAPS.gather, "a realm payload holds at most " .. R.CAPS.gather .. " gathering records")
local wanted = #DS.BuildChunks(SD.Encode("alicehost01", R.Snapshot()))
M.check(wanted > R.MAX_PER_MIN, "the test payload needs more chunks than one minute allows (" .. wanted .. ")")
M.advance(R.TICK + 1)
local msgs = realmMsgs()
M.check(#msgs >= 1 and msgs[1].chatType == "CHANNEL" and msgs[1].target == "5" and msgs[1].message:find("^D:%x+:1:%d+:DEB2:alicehost01:"), "first chunk goes to the channel number")
for _, m in ipairs(realmMsgs()) do assert(#m.message <= DS.MAX_CHUNK) end
M.advance(60 * (math.floor(wanted / R.MAX_PER_MIN) + 2))
M.check(#realmMsgs() == wanted, "the whole payload goes out, once, over a few minutes")
local worst = 0
for i = 1, #stamps do
  local n = 0
  for j = i, #stamps do if stamps[j] - stamps[i] < 60 then n = n + 1 end end
  worst = math.max(worst, n)
end
M.check(worst <= R.MAX_PER_MIN, "never more than " .. R.MAX_PER_MIN .. " chunks in any 60 seconds (worst " .. worst .. ")")
W.Note(9999, "mine", "Alterac Mountains")
M.advance(R.TICK * 3)
M.check(#realmMsgs() == wanted, "a change waits for the broadcast gap (dedupe)")
M.advance(R.BROADCAST_GAP)
local afterChange = #realmMsgs()
M.check(afterChange > wanted, "then the changed payload goes out")
M.advance(60 * (math.floor(wanted / R.MAX_PER_MIN) + 2))
local sentAll = #realmMsgs()
M.advance(R.BROADCAST_GAP * 2)
M.check(#realmMsgs() == sentAll, "an unchanged payload is not resent before the refresh time")
M.advance(R.REFRESH)
M.check(#realmMsgs() > sentAll, "but is refreshed after an hour for people who logged in since")

-- 3. Never in combat, in an instance, or with sharing off.
M.advance(1200)
W.Note(9998, "mine", "Westfall"); R.Reset(); M.addonMessages = {}
M.combat = true; M.advance(R.TICK * 3)
M.check(#realmMsgs() == 0, "nothing sent in combat")
M.combat = false; inInstance = true; M.advance(R.TICK * 3)
M.check(#realmMsgs() == 0, "nothing sent inside an instance")
inInstance = false; M.lockdown = true; M.advance(R.TICK * 3)
M.check(#realmMsgs() == 0, "nothing sent in chat lockdown")
M.lockdown = false
M.slash("/deb", "share off")
M.check(not R.Enabled() and leaves == 1 and not R.Number() and M.printed("realm sharing is off"), "/deb share off leaves the channel")
M.advance(R.TICK * 3)
M.check(#realmMsgs() == 0, "and sends nothing")
M.slash("/deb", "share on"); M.advance(5)
M.check(R.Enabled() and #joins == 2 and R.Number() == 5, "/deb share on joins again")
M.slash("/deb", "share maybe")
M.check(M.printed("usage: /deb share on|off"), "bad argument prints usage")

-- 4. Receiving: checked, capped, kept apart from party and guild sources.
local function payloadFrom(sid, gid)
  return SD.Encode(sid, { vendors = {}, gather = { { id = gid, k = "herb", zone = "Westfall", n = 3 } }, mobs = {}, fish = {}, treasure = {} })
end
local function deliver(payload, sender, name, prefix, channel)
  local chunks = DS.BuildChunks(payload)
  for _, c in ipairs(chunks) do M.fire("CHAT_MSG_ADDON", prefix or R.PREFIX, c, channel or "CHANNEL", sender, "", 0, 5, name or "DEBShare") end
end
deliver(payloadFrom("bobhost0001", 2447), "Bob-TestRealm")
local src = db.sightShares["bobhost0001"]
M.check(src and src.realm == true and src.gather[1].id == 2447, "a realm source is stored and flagged")
M.check(W.AllGather()["Westfall"][2447].n == 3, "and counts like any shared sighting")
deliver(payloadFrom("evehost0001", 2447), "Eve-TestRealm", "General")
deliver(payloadFrom("evehost0002", 2447), "Eve-TestRealm", "DEBShare", "DEBDATA")
deliver(payloadFrom("evehost0003", 2447), "Eve-TestRealm", "DEBShare", R.PREFIX, "GUILD")
M.check(not db.sightShares["evehost0001"] and not db.sightShares["evehost0002"] and not db.sightShares["evehost0003"], "other channels, prefixes and chat types are ignored")
local bad = payloadFrom("evehost0004", 2447):gsub("^DEB2:evehost0004:%x+:", "DEB2:evehost0004:00000000:")
deliver(bad, "Eve-TestRealm")
M.check(not db.sightShares["evehost0004"], "a payload that fails its checksum is dropped")
local nShares = 0
for _ in pairs(db.sightShares) do nShares = nShares + 1 end
M.fire("CHAT_MSG_ADDON", R.PREFIX, "D:abcd:1:999:xyz", "CHANNEL", "Eve-TestRealm", "", 0, 5, "DEBShare")
M.fire("CHAT_MSG_ADDON", R.PREFIX, "junk", "CHANNEL", "Eve-TestRealm", "", 0, 5, "DEBShare")
M.fire("CHAT_MSG_ADDON", R.PREFIX, ("D:abcd:1:1:"):rep(1) .. ("x"):rep(300), "CHANNEL", "Eve-TestRealm", "", 0, 5, "DEBShare")
local nAfter = 0
for _ in pairs(db.sightShares) do nAfter = nAfter + 1 end
M.check(nAfter == nShares, "oversized chunks, too many chunks and junk change nothing")
M.check(SD.Decode("DEB2:x:00000000:G,1,herb,Westfall,99999999999") == nil, "decode still rejects bad numbers")
M.slash("/deb", "share off")
deliver(payloadFrom("evehost0005", 2447), "Eve-TestRealm")
M.check(not db.sightShares["evehost0005"], "nothing is accepted while sharing is off")
M.slash("/deb", "share on"); M.advance(5)
deliver(payloadFrom("alicehost01", 2447), "Eve-TestRealm")
M.check(not db.sightShares["alicehost01"], "your own source id is never taken from the realm")
deliver(payloadFrom("bobhost0001", 2449), "Mallory-TestRealm")
M.check(db.sightShares["bobhost0001"].gather[1].id == 2447, "a source id stays bound to the player who first sent it")

-- 5. Per-sender and total input caps.
M.advance(61)
for i = 1, R.MAX_IN_SENDER + 20 do
  M.fire("CHAT_MSG_ADDON", R.PREFIX, ("D:%08x:1:2:%s"):format(i, "x"), "CHANNEL", "Spam-TestRealm", "", 0, 5, "DEBShare")
end
local accepted = 0
M.advance(61)
for i = 1, 5 do
  deliver(payloadFrom("flood" .. i .. "host000", 2447), "Flood" .. i .. "-TestRealm")
  if db.sightShares["flood" .. i .. "host000"] then accepted = accepted + 1 end
end
M.check(accepted == 5, "ordinary senders are still heard after a flood")

-- 6. Realm sources have their own, larger cap and never push out party sources.
SD.Apply("partyhost001", { vendors = {}, gather = { { id = 2447, k = "herb", zone = "Duskwood", n = 1 } }, mobs = {}, fish = {}, treasure = {} }, "11111111", "Pat-TestRealm", false)
M.check(db.sightShares["partyhost001"].realm == nil, "a party source isn't a realm source")
M.advance(61)
for i = 1, SD.MAX_REALM_SOURCES + 20 do
  M.now = M.now + 1
  SD.Apply(("r%dhost"):format(i), { vendors = {}, gather = { { id = 2447, k = "herb", zone = "Duskwood", n = 1 } }, mobs = {}, fish = {}, treasure = {} },
    ("%08x"):format(i), "R" .. i .. "-TestRealm", true)
end
M.check(SD.RealmSources() == SD.MAX_REALM_SOURCES, "realm sources are capped at " .. SD.MAX_REALM_SOURCES)
M.check(db.sightShares["partyhost001"] ~= nil, "party and guild sources survive a realm flood")
M.check(db.sightShares["r1host"] == nil and db.sightShares["r" .. SD.MAX_REALM_SOURCES + 20 .. "host"] ~= nil, "the oldest realm source goes first")
SD.Apply("r170host", { vendors = {}, gather = { { id = 2447, k = "herb", zone = "Duskwood", n = 2 } }, mobs = {}, fish = {}, treasure = {} }, "22222222", "R170-TestRealm", false)
M.check(db.sightShares["r170host"].realm == nil, "a source also heard from your party stops counting as a realm source")
M.check(R.Status():find("realm source", 1, true) ~= nil, "status mentions the realm sources")

-- 1.8.1: a reduced realm copy cannot erase full data and heartbeat refreshes age.
local full = { vendors = {}, gather = { { id = 2447, k = "herb", zone = "Westfall", n = 2 }, { id = 765, k = "herb", zone = "Westfall", n = 1 } }, mobs = {}, fish = {}, treasure = {} }
local small = { vendors = {}, gather = { full.gather[1] }, mobs = {}, fish = {}, treasure = {} }
SD.Apply("fullmaint01", full, "11112222", "Owner-TestRealm", false)
M.now = M.now + 20
SD.Apply("fullmaint01", small, "33334444", "Owner-TestRealm", true)
M.check(#db.sightShares.fullmaint01.gather == 2, "realm cannot erase full data")
local oldAt = db.sightShares.fullmaint01.at
M.now = M.now + 20
SD.Apply("fullmaint01", full, "11112222", "Owner-TestRealm", false)
M.check(db.sightShares.fullmaint01.at > oldAt, "unchanged validated source refreshes age")
local badSender = SD.Apply("fullmaint01", full, "11112222", "Other-TestRealm", false)
M.check(not badSender, "same hash does not bypass sender check")
deliver(payloadFrom("fakechan01", 2447), "Other-TestRealm", "NotDEBShare")
M.check(not db.sightShares.fakechan01, "channel name must match exactly")

-- Realm observations update overlapping monotone counts without deleting full records.
small.gather[1] = { id = 2447, k = "herb", zone = "Westfall", n = 5 }
SD.Apply("fullmaint01", small, "55556666", "Owner-TestRealm", true)
M.check(#db.sightShares.fullmaint01.gather == 2 and db.sightShares.fullmaint01.gather[1].n == 5, "realm updates overlapping count without erasing full row")
M.check(not SD.Apply("fullmaint01", full, "77778888", "Alt-TestRealm", false), "an unknown character cannot claim a source")
M.check(ns.Drops.TrustSender("fullmaint01", "Alt-TestRealm"), "receiver explicitly trusts an alt for an existing source")
M.check(SD.Apply("fullmaint01", full, "99990000", "Alt-TestRealm", false), "trusted alt can replace account snapshot")
M.check(SD.Apply("fullmaint01", full, "99990001", "Owner-TestRealm", false), "original sender remains trusted")
M.check(not SD.Apply("fullmaint01", full, "99990002", "Stranger-TestRealm", false), "unapproved sender still rejected")
M.check(not ns.Drops.TrustSender("nosuchsource", "Alt-TestRealm"), "cannot trust an unknown source")
local drops = { kills = { [116] = 1 }, drops = { [116] = { [2589] = { seen = 1, loots = 1 } } }, names = {} }
M.check(ns.Drops.ApplyShare("fullmaint01", drops, "12345678", "Owner-TestRealm"), "drop snapshot from original sender")
M.check(ns.Drops.ApplyShare("fullmaint01", drops, "12345679", "Alt-TestRealm"), "trusted alt can update drop snapshot too")
M.check(not ns.Drops.ApplyShare("fullmaint01", drops, "12345680", "Stranger-TestRealm"), "untrusted drop sender is rejected")
M.check(db.dropShares.fullmaint01.kills[116] == 1, "alt does not duplicate cumulative drop counts")

M.done("Realm sharing (1.8.0)")
