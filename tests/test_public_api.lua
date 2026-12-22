package.path = "./tests/?.lua;" .. package.path
local mock = require("mock_wow")
mock.install()
mock.installLDB()
GameTooltip = mock.frameObj("GameTooltip")
UISpecialFrames, tinsert = {}, table.insert
TooltipDataProcessor = { AddTooltipPostCall = function() end }
hooksecurefunc = function() end
KennyDwarfExplorersBibleDB = nil
local ns = mock.loadAddon(".", "DwarfExplorersBible")
mock.fire("PLAYER_LOGIN")
local api = DEB_API
mock.check(api.version == 1 and api.IsReady(), "API ready")
local id = next(ns.RM.byReagent)
mock.check(api.HasItem(id) and api.HasItem("item:" .. id), "item lookup")
mock.check(not api.HasItem(-1) and not api.HasItem({}), "invalid lookup")
local summary = api.GetItemSummary(id)
mock.check(summary.itemID == id and summary.usedIn > 0, "summary")
local recipes = api.GetRecipesUsing(id)
recipes[1].product = -1
mock.check(api.GetRecipesUsing(id)[1].product ~= -1, "detached recipes")
mock.check(api.RegisterIntegration("TestAddon", { handlesAltClick = true }), "register")
local registered = api.GetIntegrations()
mock.check(registered.TestAddon == true, "ownership")
registered.TestAddon = false
mock.check(api.GetIntegrations().TestAddon == true, "detached registration")
mock.check(api.UnregisterIntegration("TestAddon") and api.GetIntegrations().TestAddon == nil, "unregister")
mock.done("public addon API")
