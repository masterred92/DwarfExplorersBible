package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
local ns = M.loadAddon(".", "DwarfExplorersBible")
local db = KennyDwarfExplorersBibleDB
local D = ns.Drops
local data = ns.CommunityDrops
local cid, id = 6, 2589
local first = "Creature-0-1-0-1-6-AA"
local second = "Creature-0-1-0-1-6-BB"
local function row()
  for _, e in ipairs(D.SourcesOf(id).rows) do if e.cid == cid then return e end end
end
local reference = row()
M.check(reference and reference.community and reference.loots > 0 and D.MobName(cid) ~= "NPC 6", "fresh install has named linen sources")
M.check(not next(D.PersonalSnapshot().kills), "reference does not enter export or personal counters")
M.fire("PARTY_KILL", "player", first)
M.fire("PARTY_KILL", "player", second)
M.fire("PARTY_KILL", "player", first)
M.secret["hidden"] = true
M.fire("PARTY_KILL", "player", "hidden")
D.Record({ [second] = { [id] = true } })
D.Attach(db)
D.Record({ [second] = { [id] = true } })
M.fire("PARTY_KILL", "player", second)
M.check(db.confirmedKills[cid] == 2 and db.dropKills[cid] == 1, "two kills, one looted corpse, duplicate events and reload")
D.ApplyShare("testpeer", { kills = { [cid] = 19 }, drops = {}, names = {} }, "123")
local e = row()
M.check(e.personalLoots == 1 and e.personalSeen == 1 and e.debLoots == 20 and e.debSeen == 1, "all eligible DEB corpses enter the denominator")
M.check(e.seen == reference.seen and e.loots == reference.loots, "reference remains independent")
local function resetReference()
  assert(loadfile("DropReference.lua"))("DwarfExplorersBible", ns)
end
DropTablesData = { built = data.built + 1, format = 1, mobs = { [cid] = { name = "New name",
  buckets = { [1] = { opened = 4, items = { [id] = { drops = 2 } } } } } } }
resetReference()
M.check(row().loots == 4 and row().seen == 2 and ns.DropReference.Name(cid) == "New name", "newer optional data replaces the snapshot")
DropTablesData.format = 2
resetReference()
M.check(row().loots == reference.loots, "incompatible external format uses bundled sample")
M.done("Community drops")
