-- Empty SavedVariables: first login creates the alt record and loses nothing later.
package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
M.installLDB()
GameTooltip = M.frameObj("GameTooltip")
UISpecialFrames, tinsert = {}, table.insert
TooltipDataProcessor = { AddTooltipPostCall = function() end }
hooksecurefunc = function() end
KennyDwarfExplorersBibleDB = nil
local ns = M.loadAddon(".", "DwarfExplorersBible")
M.fire("PLAYER_LOGIN")
local db = KennyDwarfExplorersBibleDB
M.check(type(db) == "table" and db.schema == 4 and type(db.alts) == "table", "empty save becomes a schema 4 table")
local me = db.alts["TestRealm-Horde-Kenny"]
M.check(me and type(me.learned) == "table" and type(me.skills) == "table" and me.name == "Kenny", "this character is recorded on first login")
M.check(ns.Alts.RecipeStatus(2996) == nil, "no alts: no recipe status line")
M.check(#ns.Alts.Roster("") == 1, "roster still lists the logged-in character")
M.done("empty alt save")
