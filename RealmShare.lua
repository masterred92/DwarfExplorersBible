-- RealmShare.lua: realm-wide sighting sharing (1.8.0). On by default, with an off switch (/deb share on|off, and a
-- checkbox in the window). After login, out of combat, DEB joins a custom channel ("DEBShare") that no chat frame shows,
-- and sends a trimmed copy of your own sightings (ShareData.lua's DEB2 record format) to it as addon messages, a few
-- chunks a minute, never in combat, in chat lockdown or inside an instance. Other DEB users' sightings arrive the same
-- way and are checked, capped and kept like party and guild sightings, but in their own, larger pool of realm sources
-- (ShareData.MAX_REALM_SOURCES) so they can never push out the sightings of your party or guild. Nothing is ever typed
-- into the channel: it carries addon messages only, and its join, leave and notice lines are filtered from chat.
local _, ns = ...
local C, Core, Dr, DS, SD = ns.Compat, ns.Core, ns.Drops, ns.DropShare, ns.ShareData
local R = {}
ns.RealmShare = R

R.CHANNEL = "DEBShare"
R.PREFIX = "DEBREALM"        -- its own prefix: older versions never see these messages
R.JOIN_DELAY = 15            -- seconds after login (let General and Trade take their numbers first)
R.JOIN_RETRY = 10
R.JOIN_TRIES = 4
R.TICK = 30                  -- how often DEB considers sending
R.SEND_GAP = 3               -- seconds between chunks
R.MAX_PER_MIN = 10           -- chunks sent per minute, at most
R.BROADCAST_GAP = 900        -- a changed payload goes out at most every 15 minutes
R.REFRESH = 3600             -- an unchanged payload is resent after an hour (for people who logged in since)
R.MAX_CHUNKS = 120           -- payloads longer than this are never sent or accepted
R.MAX_IN_SENDER = 60         -- chunks accepted per sender per minute
R.MAX_IN_TOTAL = 600         -- chunks accepted per minute, all senders
R.CAPS = { vendors = 10, gather = 100, mobs = 60, fish = 20, treasure = 20 }   -- what a realm payload holds
R.FILTERED = { "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "CHAT_MSG_CHANNEL_JOIN", "CHAT_MSG_CHANNEL_LEAVE",
  "CHAT_MSG_CHANNEL_LIST", "CHAT_MSG_CHANNEL" }

local queue, sentAt = {}, {}
local lastHash, lastBroadcast = nil, nil
local joinTries, joined, filtered = 0, false, false
local inSender, inTotal, inWindow = {}, 0, 0

local function settings() return ns.RM and ns.RM.Settings and ns.RM.Settings() end
function R.Enabled() local s = settings(); return s ~= nil and s.realmShare ~= false end

-- The channel's number, or nil when you aren't in it.
function R.Number()
  if not GetChannelName then return nil end
  local n = C.SafeNumber((GetChannelName(R.CHANNEL)))
  return n and n > 0 and n or nil
end

local function ours(name)
  name = C.Safe(name)
  if type(name) ~= "string" then return false end
  name = name:lower():gsub("^%d+%.%s*", ""):gsub("^%s+", ""):gsub("%s+$", "")
  return name == R.CHANNEL:lower()
end

-- Hide it: no chat frame shows the channel, and its notices (you joined, you left) never reach one.
function R.Hide()
  if ChatFrame_RemoveChannel then
    for i = 1, NUM_CHAT_WINDOWS or 10 do
      local frame = _G["ChatFrame" .. i]
      if frame then pcall(ChatFrame_RemoveChannel, frame, R.CHANNEL) end
    end
  end
  if not filtered and ChatFrame_AddMessageEventFilter then
    filtered = true
    local function hide(_, _, _, _, _, channelName) if ours(channelName) then return true end end
    for _, event in ipairs(R.FILTERED) do ChatFrame_AddMessageEventFilter(event, hide) end
  end
end

-- Join it (once per login unless you switch sharing off and on), out of combat.
function R.Join()
  if not R.Enabled() or R.Number() then if R.Number() then R.Hide() end return false end
  if C.InCombat() or not JoinPermanentChannel then return false end
  joinTries = joinTries + 1
  JoinPermanentChannel(R.CHANNEL, nil, 1)
  R.Hide()
  return true
end

local function joinLater(delay)
  if not (C_Timer and C_Timer.After) then return end
  C_Timer.After(delay, function()
    if not R.Enabled() or R.Number() then if R.Number() then R.Hide() end return end
    Core.SafeCall("realm join", R.Join)
    if joinTries < R.JOIN_TRIES then joinLater(R.JOIN_RETRY) end
  end)
end

function R.Leave()
  queue, lastHash = {}, nil
  if R.Number() and LeaveChannelByName then LeaveChannelByName(R.CHANNEL) end
  joined = false
end

-- /deb share on|off and the checkbox.
function R.SetEnabled(on)
  local s = settings()
  if not s then return end
  s.realmShare = on and true or false
  if on then joinTries = 0; joinLater(1) else R.Leave() end
  if ns.RM.RefreshShare then ns.RM.RefreshShare() end
end

-- Sending -------------------------------------------------------------------------------------
function R.CanSend()
  if not (R.Enabled() and R.Number()) then return false, "off" end
  if IsInInstance then
    local inside = IsInInstance()
    if C.IsSecret(inside) or inside then return false, "instance" end
  end
  return DS.CanSend()
end

local function keys(t)
  local out = {}
  for k in pairs(t or {}) do out[#out + 1] = k end
  table.sort(out, function(a, b) return tostring(a) < tostring(b) end)
  return out
end

-- Your own sightings, cut to R.CAPS.
function R.Snapshot()
  local full = SD.PersonalSnapshot()
  local snap = { vendors = {}, gather = {}, mobs = {}, fish = {}, treasure = {} }
  for i = 1, math.min(R.CAPS.vendors, #full.vendors) do snap.vendors[i] = full.vendors[i] end
  for i = 1, math.min(R.CAPS.gather, #full.gather) do snap.gather[i] = full.gather[i] end
  for i = 1, math.min(R.CAPS.fish, #full.fish) do snap.fish[i] = full.fish[i] end
  for i = 1, math.min(R.CAPS.treasure, #full.treasure) do snap.treasure[i] = full.treasure[i] end
  for i, cid in ipairs(keys(full.mobs)) do
    if i > R.CAPS.mobs then break end
    snap.mobs[cid] = full.mobs[cid]
  end
  return snap
end

local function minuteCount(now)
  local n = 0
  for i = #sentAt, 1, -1 do
    if now - sentAt[i] >= 60 then table.remove(sentAt, i) else n = n + 1 end
  end
  return n
end

local pumping = false
local function pump()
  if pumping or #queue == 0 then return end
  pumping = true
  local function step()
    pumping = false
    if #queue == 0 then return end
    local now = C.Clock()
    if not R.CanSend() or minuteCount(now) >= R.MAX_PER_MIN then return end   -- the next tick carries on
    local result = C_ChatInfo.SendAddonMessage(R.PREFIX, queue[1], "CHANNEL", tostring(R.Number()))
    if result ~= 0 then return end
    table.remove(queue, 1)
    sentAt[#sentAt + 1] = now
    if #queue > 0 and C_Timer and C_Timer.After then pumping = true; C_Timer.After(R.SEND_GAP, step) end
  end
  step()
end

-- Every R.TICK seconds: queue the payload when it changed (at most every BROADCAST_GAP) or is due again (REFRESH).
function R.Tick()
  if not R.CanSend() then return false end
  if #queue > 0 then pump() return true end
  local sid = Dr and Dr.SourceId()
  if not sid then return false end
  local snap = R.Snapshot()
  if SD.IsEmpty(snap) then return false end
  local payload = SD.Encode(sid, snap)
  local chunks, hash = DS.BuildChunks(payload)
  if #chunks > R.MAX_CHUNKS then return false end
  local now = C.Clock()
  local changed = hash ~= lastHash
  if lastBroadcast and now - lastBroadcast < (changed and R.BROADCAST_GAP or R.REFRESH) then return false end
  queue, lastHash, lastBroadcast = chunks, hash, now
  pump()
  return true
end

-- Receiving -----------------------------------------------------------------------------------
local function allowIncoming(sender, now)
  if now - inWindow >= 60 then inSender, inTotal, inWindow = {}, 0, now end
  if inTotal >= R.MAX_IN_TOTAL or (inSender[sender] or 0) >= R.MAX_IN_SENDER then return false end
  inTotal = inTotal + 1
  inSender[sender] = (inSender[sender] or 0) + 1
  return true
end

function R.OnAddonMessage(prefix, text, channel, sender, _, _, _, name)
  prefix, text, channel, sender = C.Safe(prefix), C.Safe(text), C.Safe(channel), C.Safe(sender)
  if prefix ~= R.PREFIX or channel ~= "CHANNEL" or not ours(name) or not R.Enabled() then return end
  if type(text) ~= "string" or #text > DS.MAX_CHUNK or type(sender) ~= "string" or sender == "" then return end
  if DS.IsSelf(sender) then return end
  local hash, i, n, data = text:match("^D:(%x+):(%d+):(%d+):(.*)$")
  if not hash or #hash > 16 or (tonumber(n) or 0) > R.MAX_CHUNKS then return end
  if not allowIncoming(sender, C.Clock()) then return end
  DS.Assemble(sender, hash, i, n, data, function(payload) SD.Import(payload, true, sender, true) end, R.PREFIX)
end

function R.Status()
  if not R.Enabled() then return "realm sharing is off" end
  local n = R.Number()
  return n and ("realm sharing is on (hidden channel %d, %d realm source%s kept)"):format(n, SD.RealmSources(), SD.RealmSources() == 1 and "" or "s")
    or "realm sharing is on (joining the hidden channel...)"
end

function R.Reset() queue, sentAt, lastHash, lastBroadcast, joinTries, inSender, inTotal, inWindow, pumping = {}, {}, nil, nil, 0, {}, 0, 0, false end

local function registerPrefix()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(R.PREFIX) end
end
registerPrefix()

local function schedule()
  if not (C_Timer and C_Timer.After) then return end
  C_Timer.After(R.TICK, function() Core.SafeCall("realm sync", R.Tick); schedule() end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("CHAT_MSG_CHANNEL_NOTICE")
f:SetScript("OnEvent", function(_, event, ...)
  if event == "CHAT_MSG_ADDON" then
    Core.SafeCall("realm message", R.OnAddonMessage, ...)
  elseif event == "CHAT_MSG_CHANNEL_NOTICE" then
    local text, _, _, channelName = ...
    if ours(channelName) and C.Safe(text) == "YOU_JOINED" then joined = true; R.Hide() end
  elseif event == "PLAYER_LOGIN" then
    registerPrefix()
    R.Hide()
    joinLater(R.JOIN_DELAY)
    schedule()
  elseif event == "PLAYER_REGEN_ENABLED" then
    if R.Enabled() and not R.Number() and joinTries < R.JOIN_TRIES then joinLater(R.JOIN_RETRY) end
  end
end)
R._frame = f
function R.Joined() return joined end
