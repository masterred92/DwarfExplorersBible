-- Loot.lua: the loot window as the recorders see it. Fast-loot addons take the items during LOOT_READY, so by
-- LOOT_OPENED the slots can already be empty. Drops.lua snapshots the window on LOOT_READY (LOOT_OPENED reads it live
-- when no snapshot came first) and every recorder (drops, fishing, treasure, gathering) reads through here.
-- A snapshot is one loot session: it is used once, so the same window is never counted twice.
local _, ns = ...
local C = ns.Compat
local L = {}
ns.Loot = L
L.MAX_AGE = 60       -- seconds a snapshot stays usable

local snap, active, nextId, lastKey = nil, nil, 0, nil

local function pack(...) return { n = select("#", ...), ... } end

-- One read of the window: slot type, info, link and sources for every slot, and whether it is fishing loot.
local function read()
  nextId = nextId + 1
  local s = { id = nextId, at = C.Clock(), slots = {} }
  s.n = GetNumLootItems and GetNumLootItems() or 0
  for i = 1, C.SafeNumber(s.n) or 0 do
    s.slots[i] = {
      type = GetLootSlotType and GetLootSlotType(i) or nil,
      info = GetLootSlotInfo and pack(GetLootSlotInfo(i)) or pack(),
      link = GetLootSlotLink and GetLootSlotLink(i) or nil,
      src = GetLootSourceInfo and pack(GetLootSourceInfo(i)) or nil,
    }
  end
  if IsFishingLoot then s.fishing = IsFishingLoot() end
  local guid = s.slots[1] and s.slots[1].src and s.slots[1].src[1]
  guid = C.Safe(guid)
  s.key = s.id .. "|" .. (type(guid) == "string" and guid or "")   -- session + source GUID
  return s
end

-- LOOT_READY: fires before any fast-loot addon can empty the window.
function L.Ready()
  local fresh = read()
  if snap and C.Clock() - snap.at <= L.MAX_AGE then
    local oldN, newN = C.SafeNumber(snap.n) or 0, C.SafeNumber(fresh.n) or 0
    if oldN > 0 and newN == 0 then return end
    local oldGuid = C.Safe(snap.slots[1] and snap.slots[1].src and snap.slots[1].src[1])
    local newGuid = C.Safe(fresh.slots[1] and fresh.slots[1].src and fresh.slots[1].src[1])
    if oldN > 0 and oldGuid == newGuid and (snap.key ~= lastKey or C.Clock() - snap.at < 1) then return end
  end
  snap = fresh
end
-- A snapshot LOOT_OPENED never used (the window closed first): still to be recorded.
function L.Pending() return snap ~= nil and snap.key ~= lastKey and C.Clock() - snap.at <= L.MAX_AGE end
-- LOOT_CLOSED: the session is over.
function L.Closed() snap = nil end

-- LOOT_OPENED: the window to record, or false when this session was already recorded.
function L.Begin()
  if snap and C.Clock() - snap.at > L.MAX_AGE then snap = nil end
  active = snap or read()
  if active.key == lastKey then active = nil return false end
  lastKey = active.key
  if ns.Fishing then ns.Fishing.Trace(("window: %s slots, fishing flag %s at READY / %s now, first source %s"):format(
    tostring(C.Safe(active.n)), tostring(C.Safe(active.fishing)), tostring(C.Safe(IsFishingLoot and IsFishingLoot())),
    tostring(C.Safe(active.slots[1] and active.slots[1].src and active.slots[1].src[1])))) end
  return true
end
function L.End() active = nil end

-- Readers: the snapshot while a window is being recorded, else the live window.
function L.Count() if active then return active.n end return GetNumLootItems and GetNumLootItems() or 0 end
function L.Type(i)
  if active then return active.slots[i] and active.slots[i].type end
  return GetLootSlotType and GetLootSlotType(i) or nil
end
function L.Info(i)
  if active then local s = active.slots[i] and active.slots[i].info; if s then return unpack(s, 1, s.n) end return end
  return GetLootSlotInfo(i)
end
function L.Link(i)
  if active then return active.slots[i] and active.slots[i].link end
  return GetLootSlotLink(i)
end
-- { guid, quantity, guid, quantity ... } for a slot, or nil when the client has no GetLootSourceInfo.
function L.Source(i)
  if active then local s = active.slots[i] and active.slots[i].src; return s and { unpack(s, 1, s.n) } end
  return GetLootSourceInfo and { GetLootSourceInfo(i) } or nil
end
-- Fishing loot? Yes when the snapshot (LOOT_READY) or the live window (LOOT_OPENED) says so: the flag may only be set
-- by the time the window opens, so either one is enough.
function L.Fishing()
  if active and active.fishing == true then return true end
  local live = IsFishingLoot and IsFishingLoot()
  if live ~= nil and live ~= false then return live end
  return active and active.fishing or live
end
