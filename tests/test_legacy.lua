-- 1.9.1: Legacy milestones, craft-vs-buy spread, Master Chef yield, combat guards, class and skill-rank advice.
package.path = "./tests/?.lua;" .. package.path
local M = require("mock_wow")
M.install()
M.installLDB()
local tipLines = {}
GameTooltip = M.frameObj("GameTooltip")
rawset(GameTooltip, "AddLine", function(_, t) tipLines[#tipLines + 1] = t end)
rawset(GameTooltip, "AddDoubleLine", function(_, a, b) tipLines[#tipLines + 1] = a .. " = " .. b end)
UISpecialFrames, tinsert = {}, table.insert
GetMoneyString = function(c) return c .. "c" end
local postCalls, hooks = {}, {}
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) postCalls[#postCalls + 1] = fn end }
hooksecurefunc = function(name, fn) hooks[name] = fn end
HandleModifiedItemClick = function() end
local altDown = false
IsAltKeyDown = function() return altDown end
Enum = { TooltipDataType = { Item = 0 } }

UnitClass = function() return "Mage", "MAGE" end
UnitLevel = function() return 40 end
GetRealZoneText = function() return "Dun Morogh" end
GetMoney = function() return 1000 end

local plPrices = { [2589] = 25, [2996] = 200, [729] = 10, [730] = 10, [731] = 10, [733] = 80 }
KennyPriceLog = { GetLatest = function(id) local p = plPrices[id]; return p and { p = p, t = M.now - 60 } or nil end }

KennyDwarfExplorersBibleDB = { schema = 4, settings = { tooltip = true, filterMine = false, altClick = true },
  alts = {
    ["TestRealm-Horde-Kenny"] = { name = "Kenny", realm = "TestRealm", faction = "Horde", class = "MAGE",
      learned = { [2996] = true }, skills = { Tailoring = 140, Cooking = 120 }, bags = {}, bank = {} },
    ["TestRealm-Horde-Smith"] = { name = "Smith", realm = "TestRealm", faction = "Horde", class = "WARRIOR",
      learned = {}, skills = { Blacksmithing = 220, Tailoring = 80 }, bags = {}, bank = {} },
    ["TestRealm-Horde-Sneak"] = { name = "Sneak", realm = "TestRealm", faction = "Horde", class = "ROGUE",
      learned = { [5530] = true }, skills = { Poisons = 180 }, bags = {}, bank = {} },
    ["TestRealm-Horde-Reader"] = { name = "Reader", realm = "TestRealm", faction = "Horde", class = "MAGE",
      learned = {}, skills = { Comprehension = 50 }, bags = {}, bank = {} },
    ["OtherRealm-Horde-Far"] = { name = "Far", realm = "OtherRealm", faction = "Horde", class = "PRIEST",
      learned = {}, skills = { Alchemy = 300 }, bags = {}, bank = {} },
  },
  extra = {}, names = {}, cache = {} }

local ns = M.loadAddon(".", "DwarfExplorersBible")
M.fire("PLAYER_LOGIN")
M.advance(1)
local RM, A, P, S = ns.RM, ns.Alts, ns.Prices, ns.Shopping
local db = KennyDwarfExplorersBibleDB
local function bump() ns.Cache.Bump() end
local function has(lines, s) for _, l in ipairs(lines) do if tostring(l):find(s, 1, true) then return true end end end

-- 1. Login and reload stay quiet: no chat line, no pop-up window.
M.check(#M.prints == 0, "login prints nothing")
local shownWindows = 0
for _, f in ipairs(M.frames) do
  if f.name and tostring(f.name):find("Window") and f.shown then shownWindows = shownWindows + 1 end
end
M.check(shownWindows == 0, "login opens no text window")
M.check(db.schema == 4 and db.alts["TestRealm-Horde-Kenny"].learned[2996] and db.settings.filterMine == false,
  "existing KennyDwarfExplorersBibleDB save kept")
M.check(RM.Settings().masterChef == 0, "Master Chef starts off")

-- 2. Legacy milestone math.
local done, nxt = A.ProfMilestones(149)
M.check(#done == 0 and nxt == 150, "149: next 150")
done, nxt = A.ProfMilestones(150)
M.check(#done == 1 and done[1] == 150 and nxt == 225, "150: Journeyman done, next 225")
done, nxt = A.ProfMilestones(225)
M.check(#done == 2 and done[2] == 225 and nxt == 300, "225: Expert done, next 300")
done, nxt = A.ProfMilestones(300)
M.check(#done == 3 and nxt == nil, "300: all three marks done")
M.check(A.CharLegacyText(db.alts["TestRealm-Horde-Kenny"]) == "", "below 150: no completed mark on that character")
M.check(A.CharLegacyText({ skills = { Tailoring = 150, Alchemy = 230 } }) == "Alchemy 225 · Tailoring 150",
  "per-character completed marks")
local acc = A.AccountLegacy()
M.check(acc.done == 4 and acc.total == 18, "account counts Alchemy 300 and Blacksmithing 150: " .. acc.done)
M.check(acc.next and acc.next.prof == "Blacksmithing" and acc.next.mark == 225 and acc.next.need == 5 and acc.next.name == "Smith",
  "closest next is Smith Blacksmithing 225: " .. tostring(acc.next and acc.next.prof))
M.check(A.LegacySummary():find("Legacy 4/18", 1, true) and A.LegacySummary():find("Smith Blacksmithing 225", 1, true),
  "compact summary: " .. A.LegacySummary())
local roster = A.Roster("")
local smith
for _, row in ipairs(roster) do if row.name == "Smith" then smith = row end end
M.check(smith and smith.legacy == "Blacksmithing 150", "roster row carries completed marks")
local _, context = RM.AltEntries("roster", "")
M.check(context:find("Legacy 4/18", 1, true) and context:find("next Smith Blacksmithing 225", 1, true),
  "Alts roster context shows the summary")

-- 3. Craft-vs-buy spread and Master Chef yield.
local bolt = RM.byProduct[2996][1]
local stew = RM.byProduct[733][1]
M.check(RM.ExpectedYield(bolt) == 1, "bolt expected yield 1")
M.check(RM.ExpectedYield(stew) == 1, "stew yield 1 while Master Chef is off")
local spread = RM.CraftVsBuy(bolt)
M.check(spread and not spread.incomplete and spread.cost == 50 and spread.unit == 50 and spread.buy == 200 and spread.spread == 150,
  "bolt: craft 50 vs buy 200, craft saves 150")
M.check(RM.SpreadText(spread):find("Craft 50c vs buy 200c", 1, true) and RM.SpreadText(spread):find("craft saves 150c", 1, true),
  "spread text: " .. tostring(RM.SpreadText(spread)))
M.slash("/deb", "chef 5")
M.check(RM.ChefRank() == 5 and RM.ProcBonus(stew) == 0.5 and RM.ExpectedYield(stew) == 1.5, "Master Chef rank 5: cooking yield x1.5")
M.check(RM.ExpectedYield(bolt) == 1, "Master Chef does not change Tailoring yield")
local stewSpread = RM.CraftVsBuy(stew)
M.check(stewSpread and stewSpread.cost == 30 and stewSpread.unit == math.ceil(30 / 1.5) and stewSpread.proc == 0.5,
  "stew unit craft cost uses 1.5x yield: " .. tostring(stewSpread and stewSpread.unit))
M.check(RM.SpreadText(stewSpread):find("yield x1.5", 1, true), "spread text names the yield bonus")
local pr = RM.Profit(stew)
M.check(pr.value == math.floor(80 * 1.5 * 0.95), "cooking sell value uses the same expected yield")
M.slash("/deb", "chef off")
M.check(RM.ChefRank() == 0 and RM.ExpectedYield(stew) == 1, "/deb chef off restores recipe yield")
M.slash("/deb", "chef on")
M.check(RM.ChefRank() == 5, "/deb chef on sets rank 5")
M.slash("/deb", "chef off")

-- Price bridge: PriceLog, then MatTooltip, else no-op.
M.check(P.BridgePrice(2589) == 25, "bridge reads PriceLog")
KennyPriceLog = nil
M.check(P.BridgePrice(2589) == nil, "no PriceLog and no MatTooltip: bridge is a no-op")
KennyMatTooltip = { GetPriceRecord = function(id) if id == 2589 then return { p = 41, t = M.now } end end }
M.check(P.BridgePrice(2589) == 41, "bridge reads MatTooltip when PriceLog is absent")
KennyMatTooltip.GetPriceRecord = function() error("boom") end
M.check(P.BridgePrice(2589) == nil, "MatTooltip error is a no-op")
KennyMatTooltip = nil
KennyPriceLog = { GetLatest = function(id) local p = plPrices[id]; return p and { p = p, t = M.now - 60 } or nil end }
plPrices[999001] = nil
local missing = RM.CraftVsBuy({ product = 2996, min = 1, max = 1, prof = "Tailoring", reagents = { { id = 999001, n = 1 } } })
M.check(missing and missing.incomplete and RM.SpreadText(missing) == nil, "missing reagent price: no spread, never 0g")

S.AddItem(2996, 1)
local row = S.Row(2996)
M.check(row.spread and row.spread.unit == 50 and row.spread.buy == 200, "shopping row carries craft-vs-buy for a crafted item")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 2996, true)
M.check(has(tipLines, "Craft 50c vs buy 200c"), "expanded craft tooltip shows the spread")

-- 4. Combat lockdown: alt-click and shopping search wait; window OnUpdate skips work.
M.combat = true
altDown = true
local opened
local oldOpen = RM.Open
RM.Open = function() opened = true end
hooks.HandleModifiedItemClick("|Hitem:2589::::::::|h[Linen Cloth]|h")
M.check(opened == nil, "alt-click does not open the guide in combat")
M.combat = false
hooks.HandleModifiedItemClick("|Hitem:2589::::::::|h[Linen Cloth]|h")
M.check(opened == true, "alt-click opens the guide out of combat")
RM.Open = oldOpen
altDown = false
AuctionHouseFrame = { IsShown = function() return true end, SetSearchText = function() return true end, SearchBar = { StartSearch = function() end } }
ns.Prices.ahOpen = true
M.combat = true
local ok, why = S.SearchAH(2589)
M.check(ok == false and why == "combat", "AH click-search refuses in combat")
M.combat = false
M.check(ns.Compat.InCombat() == false, "combat flag clears")
local refreshed = 0
local oldRefresh = RM.RefreshCurrent
RM.RefreshCurrent = function() refreshed = refreshed + 1; if oldRefresh then oldRefresh() end end
RM.Open()
local win = RM.Frame()
M.check(win and win.scripts.OnUpdate, "guide window has the throttled OnUpdate")
ns.Cache.Bump()
M.combat = true
win.scripts.OnUpdate(win, 2)
M.check(refreshed == 0, "OnUpdate does no refresh work in combat")
M.combat = false
win.scripts.OnUpdate(win, 2)
M.check(refreshed >= 1, "OnUpdate refreshes after combat")
RM.RefreshCurrent = oldRefresh

-- 5. Class, profession and skill-rank guardrails.
local powder = RM.byProduct[5530][1]
local study = RM.byProduct[277651][1]
M.check(powder.prof == "Poisons" and study.prof == "Comprehension", "class recipes found")
M.check(A.CanUseProf({ class = "MAGE", skills = {} }, "Poisons") == false, "Mage cannot use Poisons")
M.check(A.CanUseProf({ class = "ROGUE", skills = {} }, "Poisons") == true, "Rogue can use Poisons")
M.check(A.CanUseProf({ class = "MAGE", skills = {} }, "Comprehension") == true, "Mage can use Comprehension")
M.check(A.CanUseProf({ skills = { Poisons = 100 } }, "Poisons") == true, "old save with Poisons skill still allowed")
M.check(A.CanUseProf({ skills = {} }, "Poisons") == false, "unknown class and no skill: no Poisons advice")
M.check(A.RecipeStatus(powder) == "Alts: Sneak (Known)", "Poisons line names the Rogue only: " .. tostring(A.RecipeStatus(powder)))
M.check(A.RecipeStatus(study) == "Alts: Reader (Comprehension 50)", "Comprehension line names the Mage: " .. tostring(A.RecipeStatus(study)))
local who = A.WhoCanCraft(powder)
M.check(#who == 1 and who[1].name == "Sneak", "Who can craft Poisons lists only the Rogue")
db.alts["TestRealm-Horde-Smith"].skills.Poisons = 200
db.alts["TestRealm-Horde-Smith"].learned[5530] = true
bump()
M.check(A.RecipeStatus(powder):find("Smith") == nil, "a Warrior with a stray Poisons record is not named")
M.check(RM.CanAdvise(bolt) == true, "Tailoring 140 can advise Bolt of Linen Cloth")
db.alts["TestRealm-Horde-Kenny"].skills.Tailoring = 10
bump()
M.check(RM.CanAdvise(bolt) == false, "Tailoring 10 cannot advise a skill-25 recipe")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 2589, false)
M.check(not has(tipLines, "best Bolt of Linen Cloth"), "tooltip best-use skips a recipe above your skill")
db.alts["TestRealm-Horde-Kenny"].skills.Tailoring = 140
bump()
M.check(RM.MyProfession(powder) == false, "My professions hides Poisons on a Mage")
M.check(RM.MyProfession(study) == false, "this Mage has no Comprehension recorded yet")
RM.SetFilterAlt("TestRealm-Horde-Reader")
M.check(RM.MyProfession(study) == true, "My professions keeps Comprehension on a Mage alt")
RM.SetFilterAlt(nil)

M.done("Legacy, craft-vs-buy, combat and guardrails (1.9.1)")
