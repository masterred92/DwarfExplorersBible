-- Treasure.lua: where containers are and what's inside. Two kinds, both remembered passively when you open them:
--   "o" a world object (chest, crate, barrel): the loot window's source is a GameObject GUID; its name is learned from
--       its tooltip (Fishing.lua keeps the names), the place is your zone and subzone.
--   "i" an item you open from your bags (lockbox, junkbox, trunk, crate, clam, fished-up treasure): the item is found
--       from the loot window's item GUID, or from the last bag item you used. It has no place; fishing treasure is
--       linked through the fishing log, which already records where it was caught.
-- Each container place keeps how often it was opened and, per item, in how many opens it appeared (contents only
-- show what players saw). Data.lua's openable table (client ItemSparse flag + Lock table) says which bag items open
-- for loot and what Lockpicking skill their lock needs. Shared counts from other Bible users (ShareData.lua) are kept
-- apart and added in for display. Read-only: it never opens, picks, loots or clicks anything.
local _, ns = ...
local C, RM = ns.Compat, ns.RM
local T = {}
ns.Treasure = T

T.MAX_SPOTS = 120       -- container places kept (the least opened goes)
T.MAX_ITEMS = 30        -- items kept per place
T.OBJECT_REPEAT = 60    -- seconds: the same chest again this soon is the same opening (reopened, half looted)
T.USE_WINDOW = 5        -- seconds a bag item you used still counts as "the item you opened"
T.UNNAMED = "Unnamed container"
T.GENERIC_ICON = "Interface\\Icons\\INV_Misc_Bag_09"

local db, lastUse
local seen = {}         -- guid -> time of the last counted opening

function T.Attach(d)
  db = d
  db.treasure = type(db.treasure) == "table" and db.treasure or {}
  db.treasure.spots = type(db.treasure.spots) == "table" and db.treasure.spots or {}
end

-- The Lockpicking skill an openable bag item's lock asks for (0 = none), or nil when the item isn't openable.
function T.Lock(id)
  local o = ns.Data and ns.Data.openable
  return o and o[id] or nil
end

function T.Name(kind, id)
  if kind == "i" then return RM.Name(id) end
  return ns.Fishing and ns.Fishing.ObjectName(id) or T.UNNAMED
end

-- Recording ---------------------------------------------------------------------------------
local function spotCount()
  local n = 0
  for _ in pairs(db.treasure.spots) do n = n + 1 end
  return n
end

-- Count one opening of a container place with the items it held. Bounded: MAX_SPOTS places, MAX_ITEMS items each.
function T.Record(kind, id, zone, sub, items)
  if not (db and (kind == "o" or kind == "i") and type(id) == "number" and type(zone) == "string" and type(sub) == "string"
    and type(items) == "table" and (kind == "i" or zone ~= "")) then return false end
  local key = ("%s|%d|%s|%s"):format(kind, id, zone, sub)
  local s = db.treasure.spots[key]
  if not s then
    if spotCount() >= T.MAX_SPOTS then
      local low, lowN
      for k, v in pairs(db.treasure.spots) do if not lowN or (v.n or 0) < lowN then low, lowN = k, v.n or 0 end end
      db.treasure.spots[low] = nil
    end
    s = { kind = kind, id = id, zone = zone, sub = sub, n = 0, items = {} }
    db.treasure.spots[key] = s
  end
  s.n = s.n + 1
  local held = 0
  for _ in pairs(s.items) do held = held + 1 end
  for item in pairs(items) do
    if item ~= id or kind == "o" then
      if s.items[item] then s.items[item] = s.items[item] + 1
      elseif held < T.MAX_ITEMS then s.items[item] = 1; held = held + 1 end
    end
  end
  if ns.Cache then ns.Cache.Bump() end
  if ns.ShareData then ns.ShareData.OnPersonalChange() end
  return true
end

-- Called by Drops.lua for a loot window that isn't a corpse, a fishing catch or a gathered node.
function T.OnObjectLoot()
  local F = ns.Fishing
  if not (db and F) then return false end
  local guid = F.SourceGUID()
  local entry = guid and F.ObjectID(guid)
  if not entry or entry == F.BOBBER then return false end
  local items = F.ReadItems()
  if not items or next(items) == nil then return false end
  local now = C.Clock() or 0
  if seen[guid] and now - seen[guid] < T.OBJECT_REPEAT then return false end
  for g, at in pairs(seen) do if now - at >= T.OBJECT_REPEAT then seen[g] = nil end end
  local zone, sub = ns.Where.PlayerZone()
  if not zone then return false end
  local ok = T.Record("o", entry, zone, sub or "", items)
  if ok then seen[guid] = now end
  return ok
end

-- The bag item whose loot window is open: from its item GUID, else the last bag item you used a moment ago.
local function openedItem()
  local guid = ns.Fishing.SourceGUID()
  if type(guid) == "string" and guid:find("^Item%-") and C_TooltipInfo and C_TooltipInfo.GetItemByGUID then
    local ok, data = pcall(C_TooltipInfo.GetItemByGUID, guid)
    local id = ok and type(data) == "table" and C.SafeNumber(data.id)
    if id then return id end
  end
  if lastUse and (C.Clock() or 0) - lastUse.at <= T.USE_WINDOW then return lastUse.id end
  return nil
end

-- Called by Drops.lua for a loot window opened from an item in your bags.
function T.OnItemLoot()
  if not (db and ns.Fishing) then return false end
  local items = ns.Fishing.ReadItems()
  local id = openedItem()
  lastUse = nil
  if not id or not items or next(items) == nil then return false end
  return T.Record("i", id, "", "", items)
end

-- Reading ----------------------------------------------------------------------------------
function T.Own()
  local out = {}
  for _, s in pairs(db and db.treasure.spots or {}) do out[#out + 1] = s end
  table.sort(out, function(a, b)
    if a.n ~= b.n then return a.n > b.n end
    return ("%s%d%s%s"):format(a.kind, a.id, a.zone, a.sub) < ("%s%d%s%s"):format(b.kind, b.id, b.zone, b.sub)
  end)
  return out
end

-- Your places plus shared ones, summed by container and zone (subzones listed):
-- { ["kind|id|zone"] = { kind, id, zone, n, items = { [item] = seen }, subs = { [subzone] = opens } } }.
function T.All()
  local function build()
    local out = {}
    local function add(s)
      local key = ("%s|%d|%s"):format(s.kind, s.id, s.zone)
      local e = out[key]
      if not e then e = { kind = s.kind, id = s.id, zone = s.zone, n = 0, items = {}, subs = {} }; out[key] = e end
      e.n = e.n + s.n
      if s.sub and s.sub ~= "" then e.subs[s.sub] = (e.subs[s.sub] or 0) + s.n end
      for item, k in pairs(s.items or {}) do e.items[item] = (e.items[item] or 0) + k end
    end
    for _, s in pairs(db and db.treasure.spots or {}) do add(s) end
    for _, sh in pairs(db and db.sightShares or {}) do for _, s in ipairs(sh.treasure or {}) do add(s) end end
    return out
  end
  return ns.Cache and ns.Cache.Get("treasure.all", build) or build()
end

local function rate(a, b)   -- a.seen/a.n > b.seen/b.n
  return a.seen * b.n > b.seen * a.n
end

-- Containers that held itemID, best first: { { kind, id, zone, name, n (opens), seen } }.
function T.FoundIn(itemID)
  local out = {}
  for _, e in pairs(T.All()) do
    local k = e.items[itemID]
    if k and k > 0 and not (e.kind == "i" and e.id == itemID) then
      out[#out + 1] = { kind = e.kind, id = e.id, zone = e.zone, name = T.Name(e.kind, e.id), n = e.n, seen = k }
    end
  end
  table.sort(out, function(a, b)
    if rate(a, b) ~= rate(b, a) then return rate(a, b) end
    if a.n ~= b.n then return a.n > b.n end
    return a.name .. a.zone < b.name .. b.zone
  end)
  return out
end

-- "Battered Chest, Westfall (3 of 12 opened)" / "Mithril Bound Trunk (3 of 20 opened)"
function T.FoundText(r)
  return ("%s%s (%d of %d opened)"):format(r.name, r.zone ~= "" and (", " .. r.zone) or "", r.seen, r.n)
end

-- What an entry held, crafting materials and recipes first, then by how often: { { id, seen } }.
function T.Contents(e)
  local out = {}
  for id, k in pairs(e.items) do out[#out + 1] = { id = id, seen = k, useful = (RM.byReagent[id] or RM.byCamp[id]
    or (ns.Learn and ns.Learn.IsRecipeItem(id))) and true or false } end
  table.sort(out, function(a, b)
    if a.useful ~= b.useful then return a.useful end
    if a.seen ~= b.seen then return a.seen > b.seen end
    return a.id < b.id
  end)
  return out
end

-- The entry for one bag item (opened anywhere), or nil.
function T.ItemEntry(id)
  return T.All()[("i|%d|"):format(id)]
end

-- Tooltip ------------------------------------------------------------------------------------
function T.AddTooltip(tooltip, itemID)
  if not (ns.Learn and ns.Learn.IsRecipeItem(itemID)) then   -- a recipe item's tooltip already says this under "Learn from:"
    local rows = T.FoundIn(itemID)
    for i = 1, math.min(3, #rows) do tooltip:AddLine("Found in: " .. T.FoundText(rows[i]), 0.4, 0.8, 1, true) end
    if #rows > 3 then tooltip:AddLine(("  +%d more"):format(#rows - 3), 0.6, 0.6, 0.6) end
  end
  local lock, entry = T.Lock(itemID), T.ItemEntry(itemID)
  if lock == nil and not entry then return end
  tooltip:AddLine("Opens into (Dwarf Explorer's Bible):", 0.4, 0.8, 1)
  local list = entry and T.Contents(entry) or {}
  for i = 1, math.min(4, #list) do
    tooltip:AddLine(("  %s (%d of %d)"):format(RM.Name(list[i].id), list[i].seen, entry.n), 0.85, 0.85, 0.85, true)
  end
  if #list > 4 then tooltip:AddLine(("  +%d more"):format(#list - 4), 0.6, 0.6, 0.6) end
  if #list == 0 then tooltip:AddLine("  nothing recorded yet: open one and it's remembered", 0.6, 0.6, 0.6, true) end
  if lock and lock > 0 then tooltip:AddLine(("  Needs Lockpicking %d"):format(lock), 0.85, 0.85, 0.85) end
  local drops = ns.Learn and ns.Learn.DropLines(itemID) or {}
  for i = 1, math.min(2, #drops) do tooltip:AddLine("  " .. drops[i], 0.85, 0.85, 0.85, true) end
end

-- The Treasure tab -----------------------------------------------------------------------------
-- Containers grouped by where they are: { { title = "Westfall" | "Opened from your bags", entries = { entry } } }, your
-- zone first, then the bag items, then other zones nearest first. entry = { kind, id, zone, name, n, items, subs }.
function T.Groups(zone)
  local W = ns.Where
  local byZone, bags = {}, {}
  for _, e in pairs(T.All()) do
    local row = { kind = e.kind, id = e.id, zone = e.zone, name = T.Name(e.kind, e.id), n = e.n, items = e.items, subs = e.subs }
    if e.kind == "i" then bags[#bags + 1] = row
    else byZone[e.zone] = byZone[e.zone] or {}; table.insert(byZone[e.zone], row) end
  end
  local function order(list) table.sort(list, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.name .. a.id < b.name .. b.id end) end
  local zones = {}
  for z, list in pairs(byZone) do
    order(list)
    local d = z == zone and -1 or W.Distance(zone, z) or W.UNKNOWN_ZONE
    zones[#zones + 1] = { title = z, entries = list, d = d }
  end
  table.sort(zones, function(a, b) if a.d ~= b.d then return a.d < b.d end return a.title < b.title end)
  local out = {}
  local function put(g) out[#out + 1] = g end
  if zones[1] and zones[1].title == zone then put(table.remove(zones, 1)) end
  if #bags > 0 then order(bags); put({ title = "Opened from your bags", entries = bags }) end
  for _, g in ipairs(zones) do put(g) end
  return out
end

function T.Summary()
  local n, zones = 0, {}
  for _, e in pairs(T.All()) do n = n + 1; if e.kind == "o" then zones[e.zone] = true end end
  local z = 0
  for _ in pairs(zones) do z = z + 1 end
  return n, z
end
T.EMPTY = "No containers yet. Open a chest, crate, lockbox or trunk and Dwarf Explorer's Bible remembers where it was and what was inside."

-- Bag items you use are remembered for a moment, to name the item behind an item loot window.
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  if hooksecurefunc and C_Container and C_Container.UseContainerItem and C_Container.GetContainerItemID then
    hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot)
      local ok, id = pcall(C_Container.GetContainerItemID, bag, slot)
      id = ok and C.SafeNumber(id)
      lastUse = id and T.Lock(id) ~= nil and { id = id, at = C.Clock() or 0 } or nil
    end)
  end
end)
RM.AddModule(T)
