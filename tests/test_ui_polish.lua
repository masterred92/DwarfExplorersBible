-- 2.2.0: dark-slate look, flat buttons, combat-safe drags, and secret-safe combat and map reads.
package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
M.installLDB()
GameTooltip = M.frameObj("GameTooltip")
UISpecialFrames, tinsert = {}, table.insert
GetMoneyString = function(c) return c .. "c" end
TooltipDataProcessor = { AddTooltipPostCall = function() end }
hooksecurefunc = function() end
HandleModifiedItemClick = function() end
IsAltKeyDown = function() return false end
IsShiftKeyDown = function() return false end
Enum = { TooltipDataType = { Item = 0 }, BagIndex = { Characterbanktab = -2, CharacterBankTab_1 = 6 }, ItemClass = { Tradegoods = 7 } }
NUM_BAG_SLOTS, NUM_TOTAL_EQUIPPED_BAG_SLOTS, NUM_CHARACTER_BANK_SLOTS = 4, 4, 1
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemInfo = function() return nil end }
GetRealZoneText = function() return "Dun Morogh" end
GetSubZoneText = function() return "Kharanos" end
UnitLevel = function() return 8 end

local starts, stops = 0, 0
local mapID, mapCalls, mapError = 1426, 0, false
C_Map = { GetBestMapForUnit = function() mapCalls = mapCalls + 1; if mapError then error("map unavailable") end return mapID end }

local ns = M.loadAddon(".", "DwarfExplorersBible")
M.fire("PLAYER_LOGIN")
local RM, C, W = ns.RM, ns.Compat, ns.Where

-- Look
local L = RM.LAYOUT
M.check(L.bg[1] == 0.07 and L.bg[2] == 0.08 and L.bg[3] == 0.10 and L.bg[4] == 1, "window background is opaque dark slate")
M.check(RM.COLORS.GOLD[1] == 0.89 and RM.COLORS.GOLD[2] == 0.72, "warm dwarven gold accent")
M.check(RM.COLORS.SLATE and RM.COLORS.SLATE.border[3] == 0.27, "slate palette shared with the other panes")
M.slash("/deb", "")
local win = RM.Frame()
local function watchDrag(f)
  rawset(f, "StartMoving", function(self) self.moving = true; starts = starts + 1 end)
  rawset(f, "StopMovingOrSizing", function(self) self.moving = false; stops = stops + 1 end)
end
watchDrag(win)
M.check(win and win:IsShown(), "guide opens")
M.check(win.tabs.materials.bar and win.tabs.materials.active, "active tab keeps its gold bar")
local flat = 0
for _, f in ipairs(M.frames) do if f.flatFill then flat = flat + 1 end end
M.check(flat >= 15, "template buttons wear the flat slate fill (" .. flat .. ")")
M.check(win.back and win.back.flatFill ~= nil and win.shopBtn.flatFill ~= nil, "Materials buttons are flat")

-- Show and hide still work in combat (the guide is not a protected frame), as before.
M.combat = true
RM.Toggle()
M.check(not win:IsShown(), "toggle closes the guide in combat")
RM.Toggle()
M.check(win:IsShown(), "toggle opens the guide in combat")
M.combat = false

-- Drag
starts = 0
win.scripts.OnDragStart(win)
M.check(starts == 1 and win.debMoving == true, "drag starts out of combat")
M.combat = true
M.fire("PLAYER_REGEN_DISABLED")
M.check(win.moving == false and not win.debMoving, "a drag in progress stops when combat starts")
starts = 0
win.scripts.OnDragStart(win)
M.check(starts == 0 and not win.debMoving, "drag cannot start in combat")
M.combat = false
M.fire("PLAYER_REGEN_ENABLED")
local tracker = ns.Tracker
M.check(tracker ~= nil, "craft tracker module present")

-- Secret-safe combat flag
local secret = {}
M.secret[secret] = true
local savedRestricted = C_RestrictedActions
C_RestrictedActions = nil
InCombatLockdown = function() return secret end
UnitAffectingCombat = function() return false end
local ok, v = pcall(C.InCombat)
M.check(ok and v == false, "a secret combat flag is treated as not in combat, without error")
InCombatLockdown = function() return true end
M.check(C.InCombat() == true, "InCombatLockdown fallback reads combat")
InCombatLockdown = nil
C_RestrictedActions = savedRestricted

-- Secret-safe map read
local _, _, map = W.PlayerZone()
M.check(map == 1426, "player map id read")
M.secret[777] = true
mapID = 777
_, _, map = W.PlayerZone()
M.check(map == nil, "a secret map id is unknown")
mapID = 1426
mapError = true
local ok2
ok2, _, _, map = pcall(W.PlayerZone)
M.check(ok2 and map == nil, "a failing map read is unknown, not an error")
mapError = false

-- Saved data format untouched
M.check(KennyDwarfExplorersBibleDB ~= nil, "SavedVariables table still KennyDwarfExplorersBibleDB")

local toc = io.open("DwarfExplorersBible.toc"):read("*a")
M.check(toc:find("## Interface: 16001, 16002", 1, true) ~= nil, "TOC lists 1.60.1 and 1.60.2")
M.check(toc:find("## Version: 2.2.0", 1, true) ~= nil, "TOC version 2.2.0")
local src = ""
for _, f in ipairs({ "Compat.lua", "Core.lua", "Where.lua", "UI.lua", "UITabs.lua", "Tracker.lua", "Options.lua", "Nav.lua" }) do
  src = src .. io.open(f):read("*a")
end
M.check(not src:find("C_" .. "Navigation", 1, true), "no removed navigation API calls")

M.done("UI polish and 1.60.2 safety (2.2.0)")
