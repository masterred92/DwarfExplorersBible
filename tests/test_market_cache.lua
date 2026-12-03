package.path = "tests/?.lua;" .. package.path
local W = require("mock_wow"); W.install(); W.installLDB()
local ns = W.loadAddon(".", "DwarfExplorersBible")
local P=ns.Prices
KennyPriceLog=nil
GetRealZoneText=function() return "Stranglethorn Vale" end
GetSubZoneText=function() return "Booty Bay" end
GetLocale=function() return "enUS" end
C_Map={GetBestMapForUnit=function() return 1434 end}
W.fire("AUCTION_HOUSE_SHOW")
P.Remember(2589, 1, W.now)
W.fire("AUCTION_HOUSE_CLOSED")
GetRealZoneText=function() return "Stormwind City" end
GetSubZoneText=function() return "Trade District" end
C_Map.GetBestMapForUnit=function() return 1453 end
W.fire("AUCTION_HOUSE_SHOW")
local p, label, id=P.Get(2589,"scan")
W.check(p ~= 1, "neutral passive lookup contaminates faction cache")
local rec=P.Resolve(2589,"sell","scan")
W.check(rec.price ~= 1 or rec.source ~= "live", "prior neutral result must not be presented as live faction result")
W.fire("AUCTION_HOUSE_CLOSED")
P.Remember(2447,2,W.now)
W.check(P.cache[2447] == nil,"closed AH ignores passive price update")
W.done("DEB issue repro")
