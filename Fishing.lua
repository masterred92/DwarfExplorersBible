-- Fishing.lua: a passive catch log. When a loot window comes from fishing (IsFishingLoot), it counts one catch and
-- every item in it, by zone and spot: the fishing pool the loot came from (GetLootSourceInfo names the pool's game
-- object; its name is learned from the pool's own tooltip when you point at it) or "Open water" (the loot comes from
-- your Fishing Bobber, or the client names no source). Read-only: it never casts, equips, loots or clicks anything.
-- Shared counts from other Bible users (ShareData.lua) are kept apart and added in for display.
-- Forever Fishing (by Hamish336, All Rights Reserved): when that addon is loaded, DEB offers to open it with its
-- documented /fish command (/fish journal opens its Fishing Journal). DEB never reads or calls anything else of it.
local _, ns = ...
local C, Core, RM = ns.Compat, ns.Core, ns.RM
local F = {}
ns.Fishing = F

F.BOBBER = 35591        -- Fishing Bobber game object: loot from it is open water
F.OPEN_WATER = "Open water"
F.POOL = "Fishing pool"  -- a pool whose name DEB hasn't learned yet
F.MIN_CATCHES = 20      -- a catch rate is shown after this many catches at a spot (like mob drops)
F.MAX_SPOTS = 80
F.MAX_ITEMS = 30
F.MAX_NAMES = 400      -- game object names kept (pools and Treasure.lua's containers)
F.REPEAT = 1.0          -- seconds: the same loot source again this soon is the same window, not a new catch
F.FF_ADDON = "ForeverFishing"
F.FF_COMMAND = "/fish"
F.FF_JOURNAL = "journal"  -- argument passed to /fish so it opens the Fishing Journal directly
F.FF_URL = "https://www.curseforge.com/wow/addons/forever-fishing"  -- Forever Fishing on CurseForge (project 1708816), shown as credit

local db, last
local castSerial, recordedCasts = 0, {}
local activeCast, castPool, castZone

function F.Attach(d)
  db = d
  db.fishing = type(db.fishing) == "table" and db.fishing or {}
  db.fishing.spots = type(db.fishing.spots) == "table" and db.fishing.spots or {}
  db.fishing.objNames = type(db.fishing.objNames) == "table" and db.fishing.objNames or {}
end

local function str(v)
  v = C.Safe(v)
  if type(v) == "string" and v ~= "" then return v end
  return nil
end

-- Game object entry ID from a GUID ("GameObject-0-<server>-<instance>-<zone>-<entry>-<spawn>"), else nil.
function F.ObjectID(guid)
  guid = str(guid)
  local entry = guid and guid:match("^GameObject%-%d+%-%d+%-%d+%-%d+%-(%d+)%-%x+$")
  return tonumber(entry)
end

-- Object names (pools, chests), learned from object tooltips (TooltipDataProcessor, Object type).
function F.LearnObjectName(guid, name)
  local id, nm = F.ObjectID(guid), str(name)
  if not (db and id and nm) or id == F.BOBBER then return end
  local names = db.fishing.objNames
  if not names[id] then
    local n = 0
    for _ in pairs(names) do n = n + 1 end
    if n >= F.MAX_NAMES then return end
  end
  names[id] = nm
end

-- The first source GUID of the open loot window: a string, nil when the client names none, false when it hides them.
function F.SourceGUID()
  if not GetLootSourceInfo then return nil end
  local n = C.SafeNumber(ns.Loot.Count()) or 0
  for slot = 1, n do
    local g = (ns.Loot.Source(slot) or {})[1]
    if C.IsSecret(g) then return false end
    g = str(g)
    if g then return g end
  end
  return nil
end

-- A game object's name, once its tooltip has shown it (pools here, chests for Treasure.lua).
function F.ObjectName(id) return db and db.fishing.objNames[id] or nil end

-- Pools. A pool is a game object whose name reads like one, or one DEB has logged catches at.
local POOL_WORDS = { "School", "Swarm", "Wreckage", "Elemental Water", "Debris", "Shoal", "Pool", "Patch of" }

local function isPool(name)
  for _, s in pairs(F.All()) do if s.spot == name and name ~= F.OPEN_WATER and name ~= F.POOL then return true end end
  for _, w in ipairs(POOL_WORDS) do if name:find(w, 1, true) then return true end end
  return false
end

-- A short trail of what the fishing code saw, for /deb fishlog.
local trace = {}
function F.Trace(line)
  trace[#trace + 1] = ("%.0fs %s"):format(C.Clock() or 0, line)
  if #trace > 10 then table.remove(trace, 1) end
end

-- The loot window's source is the Fishing Bobber: in this client the pool itself may never be named.
function F.FromBobber()
  local guid = F.SourceGUID()
  return guid and F.ObjectID(guid) == F.BOBBER or false
end

-- The last pool you pointed at in this zone (its tooltip), or nil. Catches are attributed to it when the loot source
-- is the bobber, or a pool DEB hasn't named, because the client doesn't say which pool the bobber is on.
F.HOVER_TTL = 30
local hover
local function notePool(name)
  if name and isPool(name) then hover = { name = name, zone = C.GetZone(), at = C.Clock() or 0 } end
end
function F.HoveredPool()
  if hover and hover.zone == C.GetZone() and (C.Clock() or 0) - hover.at <= F.HOVER_TTL then return hover.name end
  return nil
end

-- The spot the open window came from: pool name, F.POOL, or F.OPEN_WATER. Returns spot, source GUID; nil when hidden.
local function currentCast()
  return activeCast and (C.Clock() or 0) <= F.fishUntil and activeCast or nil
end
local function attributedPool()
  if currentCast() then return castZone == C.GetZone() and castPool or nil end
  return F.HoveredPool()
end
function F.Spot()
  local guid = F.SourceGUID()
  if guid == false then return nil end
  local id = F.ObjectID(guid)
  if id and id ~= F.BOBBER then
    local name = F.ObjectName(id)
    local pointed = attributedPool()
    if not name and pointed then name = pointed end   -- inferred for this observation only
    return name or F.POOL, guid
  end
  return attributedPool() or F.OPEN_WATER, guid
end

-- Items in the open window: { [itemID] = true }, or nil when the client hides any of it.
function F.ReadItems()
  if not (GetNumLootItems and GetLootSlotLink) then return nil end
  local n = ns.Loot.Count()
  if C.IsSecret(n) then return nil end
  local out = {}
  for slot = 1, C.SafeNumber(n) or 0 do
    local link = ns.Loot.Link(slot)
    if C.IsSecret(link) then return nil end
    local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
    if id then out[id] = true end
  end
  return out
end

local function spotCount()
  local n = 0
  for _ in pairs(db.fishing.spots) do n = n + 1 end
  return n
end

-- Count one catch at zone/spot with its items. Bounded: MAX_SPOTS spots (the least fished goes), MAX_ITEMS items each.
function F.Record(zone, spot, items)
  if not (db and type(zone) == "string" and zone ~= "" and type(spot) == "string" and type(items) == "table") then return false end
  local key = zone .. "|" .. spot
  local s = db.fishing.spots[key]
  if not s then
    if spotCount() >= F.MAX_SPOTS then
      local low, lowN
      for k, v in pairs(db.fishing.spots) do if not lowN or (v.n or 0) < lowN then low, lowN = k, v.n or 0 end end
      db.fishing.spots[low] = nil
    end
    s = { zone = zone, spot = spot, n = 0, items = {} }
    db.fishing.spots[key] = s
  end
  s.n = s.n + 1
  local held = 0
  for _ in pairs(s.items) do held = held + 1 end
  for id in pairs(items) do
    if s.items[id] then s.items[id] = s.items[id] + 1
    elseif held < F.MAX_ITEMS then s.items[id] = 1; held = held + 1 end
  end
  if ns.Cache then ns.Cache.Bump() end
  return true
end

-- Called by Drops.lua for a fishing loot window.
function F.OnLoot()
  if not db then return false end
  local spot, guid = F.Spot()
  if not spot then F.Trace("window skipped: the client hides the source") return false end
  local items = F.ReadItems()
  if not items or next(items) == nil then F.Trace("window skipped: no items to read (a fast looter took them; the loot messages will count it)") return false end
  local now = C.Clock() or 0
  local cast = currentCast()
  if cast and recordedCasts[cast] then return false end
  if not cast then activeCast = nil end
  F.fishUntil = now + F.AFTER_CATCH   -- loot messages for this catch may still follow
  if guid and last and last.guid == guid and last.cast == cast and now - last.at < F.REPEAT then return false end
  last = { guid = guid, at = now, cast = cast }
  local ok = F.Record(C.GetZone() or "?", spot, items)
  if ok then
    F.lastCatchAt = now
    if cast then recordedCasts[cast] = true else hover = nil end
    F.Trace("window recorded at " .. spot)
    if ns.ShareData then ns.ShareData.OnPersonalChange() end
  end
  return ok
end

-- Loot messages (a safety net for fast-loot addons that empty the window before we read it) ------------------------
-- While you are fishing (the Fishing channel, or a catch just recorded), the items you receive are one catch. A catch
-- the loot window already recorded is not counted again.
F.CATCH_WINDOW = 25    -- seconds after the Fishing channel starts that your loot counts as a catch
F.AFTER_CATCH = 4      -- seconds after a catch or the channel ending that loot messages still count
F.GROUP_GAP = 1.5      -- loot messages this close together are one catch
F.fishUntil, F.lastCatchAt = 0, nil
local FISHING_SPELLS = { 7620, 131474 }

local function isFishingSpell(spellID)
  spellID = C.SafeNumber(spellID)
  if not spellID then return false end
  for _, id in ipairs(FISHING_SPELLS) do if id == spellID then return true end end
  local get = C_Spell and C_Spell.GetSpellName
  local name = get and C.Safe(get(spellID))
  if type(name) ~= "string" then return false end
  for _, id in ipairs(FISHING_SPELLS) do if name == C.Safe(get(id)) then return true end end
  return name == "Fishing"
end

function F.OnChannelStart(spellID)
  if isFishingSpell(spellID) then
    castSerial = castSerial + 1
    activeCast, castPool, castZone = castSerial, F.HoveredPool(), C.GetZone()
    hover = nil
    recordedCasts[castSerial - 16] = nil
    F.fishUntil = (C.Clock() or 0) + F.CATCH_WINDOW
  end
end
function F.OnChannelStop()
  if (C.Clock() or 0) < F.fishUntil then F.fishUntil = (C.Clock() or 0) + F.AFTER_CATCH end
end

local buffers = {}
local function flushLoot(key, b)
  if buffers[key] ~= b or (C.Clock() or 0) - b.last < F.GROUP_GAP - 0.001 then return end
  buffers[key] = nil
  if b.cast and recordedCasts[b.cast] or (not b.cast and F.lastCatchAt and math.abs(b.first - F.lastCatchAt) <= F.GROUP_GAP) then
    F.Trace("loot messages: already counted from the window") return
  end
  local zone, spot = b.zone, b.spot
  if F.Record(zone, spot, b.items) then
    F.lastCatchAt = b.first
    if b.cast then recordedCasts[b.cast] = true end
    F.Trace("loot messages recorded at " .. spot)
    local W = ns.Where
    for id in pairs(b.items) do
      if W and (RM.byReagent[id] or RM.byCamp[id] or (ns.Learn and ns.Learn.IsRecipeItem(id))) then W.Note(id, "fish", zone) end
    end
    if ns.ShareData then ns.ShareData.OnPersonalChange() end
  end
end

-- CHAT_MSG_LOOT: text and the looter's GUID (the 12th event argument).
function F.OnLootMessage(text, guid)
  if (C.Clock() or 0) > F.fishUntil or not db then return end
  text, guid = C.Safe(text), C.Safe(guid)
  local me = UnitGUID and C.Safe(UnitGUID("player"))
  if type(text) ~= "string" or type(guid) ~= "string" or guid ~= me then return end
  local now = C.Clock() or 0
  local cast = currentCast()
  local key = cast or 0
  local b = buffers[key]
  for id in text:gmatch("|Hitem:(%d+)") do
    if not b then
      b = { first = now, items = {}, cast = cast, zone = C.GetZone() or "?", spot = attributedPool() or F.OPEN_WATER }
      buffers[key] = b
    end
    b.items[tonumber(id)] = true
    b.last = now
  end
  if b and C_Timer and C_Timer.After then
    C_Timer.After(F.GROUP_GAP, function() Core.SafeCall("fishing loot", flushLoot, key, b) end)
  end
end

function F.TraceLines()
  local out = { ("fishing: hovered pool %s, %d named objects, %d spots logged"):format(tostring(F.HoveredPool()),
    db and (function() local n = 0 for _ in pairs(db.fishing.objNames) do n = n + 1 end return n end)() or 0, db and spotCount() or 0) }
  for _, l in ipairs(trace) do out[#out + 1] = l end
  return out
end

-- Your spots, for sharing: { { zone, spot, n, items } }.
function F.Own()
  local out = {}
  for _, s in pairs(db and db.fishing.spots or {}) do out[#out + 1] = s end
  table.sort(out, function(a, b) if a.n ~= b.n then return a.n > b.n end return a.zone .. a.spot < b.zone .. b.spot end)
  return out
end

-- Your spots plus shared ones, summed: { ["zone|spot"] = { zone, spot, n, items } }.
function F.All()
  local function build()
    local out = {}
    local function add(s)
      local key = s.zone .. "|" .. s.spot
      local e = out[key]
      if not e then e = { zone = s.zone, spot = s.spot, n = 0, items = {} }; out[key] = e end
      e.n = e.n + s.n
      for id, k in pairs(s.items or {}) do e.items[id] = (e.items[id] or 0) + k end
    end
    for _, s in pairs(db and db.fishing.spots or {}) do add(s) end
    for _, sh in pairs(db and db.sightShares or {}) do for _, s in ipairs(sh.fish or {}) do add(s) end end
    return out
  end
  return ns.Cache and ns.Cache.Get("fishing.all", build) or build()
end

-- Where itemID was caught, most likely first: { { zone, spot, catches, seen, pct (nil under MIN_CATCHES) } }.
function F.CatchesOf(itemID)
  local out = {}
  for _, s in pairs(F.All()) do
    local seen = s.items[itemID]
    if seen and seen > 0 then
      out[#out + 1] = { zone = s.zone, spot = s.spot, catches = s.n, seen = seen,
        pct = s.n >= F.MIN_CATCHES and math.floor(seen * 100 / s.n + 0.5) or nil }
    end
  end
  table.sort(out, function(a, b)
    if (a.pct ~= nil) ~= (b.pct ~= nil) then return a.pct ~= nil end
    if a.seen * b.catches ~= b.seen * a.catches then return a.seen * b.catches > b.seen * a.catches end
    return a.zone .. a.spot < b.zone .. b.spot
  end)
  return out
end

function F.IsFish(itemID) return #F.CatchesOf(itemID) > 0 end

-- "Oily Blackmouth School, Westfall: 45% of 40 catches" / "Open water, Elwynn Forest: 2 in 7 catches (learning)"
function F.Text(row)
  local where = row.spot .. ", " .. row.zone
  if row.pct then return ("%s: %d%% of %d catches"):format(where, row.pct, row.catches) end
  return ("%s: %d in %d catches (learning)"):format(where, row.seen, row.catches)
end

-- Forever Fishing --------------------------------------------------------------------------
function F.FFLoaded()
  if not (C_AddOns and C_AddOns.IsAddOnLoaded) then return false end
  local ok, v = pcall(C_AddOns.IsAddOnLoaded, F.FF_ADDON)
  return ok and C.Safe(v) == true
end

-- The SlashCmdList handler registered for /fish, or nil.
function F.FFHandler()
  if type(SlashCmdList) ~= "table" then return nil end
  for key, fn in pairs(SlashCmdList) do
    if type(key) == "string" and type(fn) == "function" then
      for i = 1, 9 do
        local s = _G["SLASH_" .. key .. i]
        if type(s) ~= "string" then break end
        if s:lower() == F.FF_COMMAND then return fn end
      end
    end
  end
  return nil
end

-- Show the Forever Fishing link for this item? (Forever Fishing loaded, its /fish exists, and it's a fish.)
function F.ShowLink(itemID)
  return itemID ~= nil and F.FFLoaded() and F.FFHandler() ~= nil and F.IsFish(itemID)
end

-- Runs Forever Fishing's /fish journal (opens its Fishing Journal). Returns true when it ran.
function F.OpenFF()
  if not F.FFLoaded() then return false end
  local fn = F.FFHandler()
  if not fn then return false end
  local ok = pcall(fn, F.FF_JOURNAL)
  return ok
end

-- Item tooltip: catch rates, and the Forever Fishing line when it's installed.
function F.AddTooltip(tooltip, itemID)
  local rows = F.CatchesOf(itemID)
  if #rows == 0 then return false end
  tooltip:AddLine("Fishing (Dwarf Explorer's Bible):", 0.4, 0.8, 1)
  for i = 1, math.min(4, #rows) do tooltip:AddLine("  " .. F.Text(rows[i]), 0.85, 0.85, 0.85, true) end
  if #rows > 4 then tooltip:AddLine(("  +%d more"):format(#rows - 4), 0.6, 0.6, 0.6) end
  if F.ShowLink(itemID) then
    tooltip:AddLine("Open in Forever Fishing: " .. F.FF_COMMAND .. " " .. F.FF_JOURNAL .. " (or the Fishing button in DEB)", 0.5, 0.5, 0.5, true)
    tooltip:AddLine("Forever Fishing by Hamish336: " .. F.FF_URL, 0.5, 0.5, 0.5, true)
  end
  return true
end

-- Pools: hovering a fishing pool (a game object, no unit or item) lists what DEB logged there. Pools are matched by the
-- name the tooltip shows: a name DEB logged catches at, or one that reads like a pool.
F.POOL_TOP = 5
-- Catches logged at pools of this name (every zone, yours and shared): { { id, seen } }, most often first, and the total.
function F.PoolCatches(name, zone)
  local total, items = 0, {}
  for _, s in pairs(F.All()) do
    if s.spot == name and (not zone or s.zone == zone) then
      total = total + s.n
      for id, k in pairs(s.items) do items[id] = (items[id] or 0) + k end
    end
  end
  local rows = {}
  for id, k in pairs(items) do rows[#rows + 1] = { id = id, seen = k } end
  table.sort(rows, function(a, b) if a.seen ~= b.seen then return a.seen > b.seen end return a.id < b.id end)
  return rows, total
end

-- Lines for a pool tooltip, or nil when the name isn't a pool: "Item: 45% of 40 catches" / "Item: 2 in 7 catches (learning)".
function F.PoolLines(name)
  if not (db and name and isPool(name)) then return nil end
  local rows, total = F.PoolCatches(name, C.GetZone())
  local out = { "Catches here (Dwarf Explorer's Bible):" }
  if total == 0 then out[2] = "No catches logged yet" return out end
  for i = 1, math.min(F.POOL_TOP, #rows) do
    local r = rows[i]
    out[#out + 1] = total >= F.MIN_CATCHES and ("%s: %d%% of %d catches"):format(RM.Name(r.id), math.floor(r.seen * 100 / total + 0.5), total)
      or ("%s: %d in %d catches (learning)"):format(RM.Name(r.id), r.seen, total)
  end
  if #rows > F.POOL_TOP then out[#out + 1] = ("+%d more"):format(#rows - F.POOL_TOP) end
  return out
end

local shown = setmetatable({}, { __mode = "k" })   -- tooltip -> pool name we already added lines for
function F.AddPoolTooltip(tooltip, name)
  name = str(name)
  if not name or shown[tooltip] == name then return false end
  local lines = F.PoolLines(name)
  if not lines then return false end
  shown[tooltip] = name
  tooltip:AddLine(lines[1], 0.4, 0.8, 1)
  for i = 2, #lines do tooltip:AddLine("  " .. lines[i], 0.85, 0.85, 0.85, true) end
  return true
end

-- Fallback for a tooltip the data hook missed: a shown GameTooltip with no unit and no item whose first line is a pool.
function F.CheckTooltip(tooltip)
  if tooltip ~= GameTooltip or not (tooltip.IsShown and tooltip:IsShown()) then return false end
  if tooltip.GetUnit and select(2, tooltip:GetUnit()) then return false end
  if tooltip.GetItem and tooltip:GetItem() then return false end
  local left = _G.GameTooltipTextLeft1
  local text = left and left.GetText and left:GetText()
  notePool(str(text))
  if not F.AddPoolTooltip(tooltip, text) then return false end
  tooltip:Show()   -- grow to fit the new lines
  return true
end

function F.TooltipCleared(tooltip) shown[tooltip] = nil end   -- the client rebuilds a tooltip from scratch

local function OnObjectTooltip(tooltip, data)
  if tooltip ~= GameTooltip or type(data) ~= "table" or C.IsSecret(data.guid) then return end
  local line = type(data.lines) == "table" and data.lines[1]
  F.LearnObjectName(data.guid, line and line.leftText)
  local name = line and str(line.leftText)
  notePool(name)
  F.AddPoolTooltip(tooltip, name)
end

local function check() Core.SafeCall("pool tooltip", F.CheckTooltip, GameTooltip) end
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
f:RegisterEvent("CHAT_MSG_LOOT")
f:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
f:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
f:SetScript("OnEvent", function(_, event, ...)
  if event == "UPDATE_MOUSEOVER_UNIT" then check() return end
  if event == "CHAT_MSG_LOOT" then
    local text, _, _, _, _, _, _, _, _, _, _, guid = ...
    Core.SafeCall("fishing loot message", F.OnLootMessage, text, guid)
    return
  end
  if event == "UNIT_SPELLCAST_CHANNEL_START" then local _, _, spell = ...; F.OnChannelStart(spell) return end
  if event == "UNIT_SPELLCAST_CHANNEL_STOP" then F.OnChannelStop() return end
  if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Object then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Object, function(t, d) Core.SafeCall("object tooltip", OnObjectTooltip, t, d) end)
  end
  if GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipCleared", F.TooltipCleared)
    GameTooltip:HookScript("OnShow", function()
      check()
      if C_Timer and C_Timer.After then C_Timer.After(0, check) end   -- the first line may not be set yet
    end)
  end
end)
RM.AddModule(F)
