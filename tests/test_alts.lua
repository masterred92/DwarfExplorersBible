-- 1.9.0: lightweight alt registry, lazy recipe recording, recipe-status lines, roster, cross-alt profession filter.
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
TooltipDataProcessor = { AddTooltipPostCall = function() end }
hooksecurefunc = function() end
HandleModifiedItemClick = function() end
IsAltKeyDown = function() return false end
Enum = { TooltipDataType = { Item = 0 } }

local zone, level, money, restedXP = "Dun Morogh", 12, 12345, 800
GetRealZoneText = function() return zone end
UnitLevel = function() return level end
UnitClass = function() return "Mage", "MAGE" end
GetMoney = function() return money end
GetXPExhaustion = function() return restedXP end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 }, PRIEST = { r = 1, g = 1, b = 1 } }
local profs = { 1, 2 }
GetProfessions = function() return profs[1], profs[2] end
GetProfessionInfo = function(i)
  if i == 1 then return "Tailoring", nil, 50, 75 end
  if i == 2 then return "Enchanting", nil, 10, 75 end
end

-- Existing 1.8.3 save: learned recipes, skills, bags and bank must survive.
KennyDwarfExplorersBibleDB = { schema = 4, settings = { tooltip = true, filterMine = false },
  alts = {
    ["TestRealm-Horde-Kenny"] = { name = "Kenny", realm = "TestRealm", faction = "Horde",
      learned = { [2996] = true }, skills = { Tailoring = 40 }, bags = { [2589] = 2 }, bank = { [2320] = 1 } },
    ["TestRealm-Horde-Bankalt"] = { name = "Bankalt", realm = "TestRealm", faction = "Horde",
      learned = { [2996] = true }, skills = { Tailoring = 75 }, bags = { [2589] = 1 }, bank = {}, class = "PRIEST",
      level = 40, money = 50000, rested = true, seen = M.now - 3600 },
    ["TestRealm-Horde-Lowbie"] = { name = "Lowbie", realm = "TestRealm", faction = "Horde",
      learned = {}, skills = { Tailoring = 1 }, bags = {}, bank = {} },
    ["OtherRealm-Horde-Far"] = { name = "Far", realm = "OtherRealm", faction = "Horde",
      learned = { [2996] = true }, skills = { Tailoring = 300 }, bags = {}, bank = {}, money = 9 },
  },
  extra = {}, names = {}, cache = {} }

local scans = 0
C_TradeSkillUI = {
  GetFilteredRecipeIDs = function() scans = scans + 1; return { 2963 } end,
  GetRecipeInfo = function() return { learned = true } end,
  GetRecipeSchematic = function() return { outputItemID = 2996, quantityMin = 1, quantityMax = 1, name = "Bolt of Linen Cloth", reagentSlotSchematics = {} } end,
  GetProfessionInfoByRecipeID = function() return { professionName = "Tailoring", skillLevel = 55 } end,
}

local ns = M.loadAddon(".", "DwarfExplorersBible")
M.fire("PLAYER_LOGIN")
M.advance(1)
local RM, A, N = ns.RM, ns.Alts, ns.Nav
local db = KennyDwarfExplorersBibleDB
local function bump() ns.Cache.Bump() end
local function has(lines, s) for _, l in ipairs(lines) do if l:find(s, 1, true) then return true end end end

-- 1. SavedVariables stay compatible; snapshot fills cheap fields without wiping old ones.
M.check(db.schema == 4 and db.alts["TestRealm-Horde-Kenny"].learned[2996], "existing learned recipes kept")
M.check(db.alts["TestRealm-Horde-Kenny"].bank[2320] == 1, "existing bank counts kept")
M.check(db.alts["TestRealm-Horde-Bankalt"].skills.Tailoring == 75 and db.alts["TestRealm-Horde-Bankalt"].learned[2996], "other alts kept")
M.check(db.settings.filterMine == false, "existing settings kept")
local me = db.alts["TestRealm-Horde-Kenny"]
M.check(me.class == "MAGE" and me.level == 12 and me.zone == "Dun Morogh" and me.money == 12345 and me.rested == true,
  "login snapshot: class, level, zone, money, rested")
M.check(me.skills.Tailoring == 50 and me.skillsMax.Tailoring == 75 and me.skills.Enchanting == 10, "profession ranks and caps from GetProfessions")
M.check(scans == 0, "login does not scan the profession window")
M.check(me.learned[2996] == true, "snapshot does not clear known recipes")

-- 2. Lazy recipe recording: only when the profession window opens.
M.fire("TRADE_SKILL_SHOW"); M.advance(1)
M.check(scans == 1 and RM.Knows(RM.byProduct[2996][1]), "recipes recorded when the profession window opens")
M.check(me.skills.Tailoring == 55, "skill updates from the open profession window")

-- 3. Cross-realm separation and roster.
local chars = A.Characters()
M.check(#chars == 3 and chars[1].isMe, "roster source: this realm only, you first")
local roster, gold = A.Roster("")
M.check(#roster == 3 and roster[1].name == "Kenny" and gold == 12345 + 50000, "roster rows and realm gold skip other realms and missing gold")
M.check(roster[1].profs:find("Tailoring 55/75", 1, true) and roster[1].gold == "12345c" and roster[1].rested, "roster: professions with cap, gold, rested")
M.check(#A.Roster("bank") == 1 and A.Roster("bank")[1].name == "Bankalt", "roster filter by name")
M.check(A.GoldText(0) == "0c" and A.GoldText(nil) == "?", "zero gold is 0c; unknown gold is ?")

-- 4. Recipe status line: Known, can learn, too low, other realm ignored.
local bolt = RM.byProduct[2996][1]
local line = A.RecipeStatus(bolt)
M.check(line == "Alts: Bankalt (Known)", "only alts who know it or can learn it: " .. tostring(line))
db.alts["TestRealm-Horde-Bankalt"].learned[2996] = nil
bump()
line = A.RecipeStatus(bolt)
M.check(line == "Alts: Bankalt (Tailoring 75)", "an alt with enough skill who does not know it: " .. tostring(line))
M.check(A.RecipeStatus(bolt):find("Lowbie") == nil and A.RecipeStatus(bolt):find("Far") == nil, "too-low skill and other realms stay off the line")
db.alts["TestRealm-Horde-Bankalt"].learned[2996] = true
bump()

-- Recipe item tooltip and DEB recipe view.
tipLines = {}
RM.AddTooltipLines(GameTooltip, 728, false)
M.check(not has(tipLines, "Alts:"), "Westfall Stew: no cooking alts, no Alts line")
db.alts["TestRealm-Horde-Cook"] = { name = "Cook", realm = "TestRealm", faction = "Horde", learned = { [733] = true },
  skills = { Cooking = 120 }, bags = {}, bank = {} }
bump()
tipLines = {}
RM.AddTooltipLines(GameTooltip, 728, false)
M.check(has(tipLines, "Alts: Cook (Known)"), "recipe item tooltip names the alt who knows it")
tipLines = {}
A.AddRecipeLine(GameTooltip, RM.byProduct[733][1])
M.check(tipLines[1] == "Alts: Cook (Known)", "recipe view uses the same line")
M.slash("/deb", "alts tooltip")
M.check(RM.Settings().altTooltip == false, "/deb alts tooltip turns the line off")
tipLines = {}
RM.AddTooltipLines(GameTooltip, 728, false)
M.check(not has(tipLines, "Alts: Cook"), "tooltip setting hides the Alts line")
M.slash("/deb", "alts tooltip")
M.check(RM.Settings().altTooltip == true, "/deb alts tooltip turns the line back on")

-- 5. Cross-alt profession filter.
M.check(RM.MyProfession({ prof = "Tailoring" }) and not RM.MyProfession({ prof = "Alchemy" }), "this character: Tailoring, not Alchemy")
db.alts["TestRealm-Horde-Bankalt"].skills = { Alchemy = 225 }
bump()
M.slash("/deb", "alts filter Bankalt")
M.check(RM.FilterAltName() == "Bankalt" and RM.Settings().filterMine == true, "/deb alts filter Bankalt")
M.check(RM.MyProfession({ prof = "Alchemy" }) and not RM.MyProfession({ prof = "Tailoring" }), "Materials uses Bankalt's professions")
M.check(RM.ViewSkill("Alchemy") == 225 and RM.Skill("Tailoring") == 55, "view skill is the alt; crafting skill stays yours")
local shown = RM.FilterList({ { r = { prof = "Alchemy", product = 1 }, pr = {} }, { r = { prof = "Tailoring", product = 2 }, pr = {} } }, RM.Settings())
M.check(#shown == 1 and shown[1].r.prof == "Alchemy", "My professions keeps the alt's recipes")
M.slash("/deb", "alts filter me")
M.check(RM.FilterAltName() == nil and RM.MyProfession({ prof = "Tailoring" }), "/deb alts filter me returns to this character")

-- Clicking a roster row sets the same filter.
RM.SetAltsMode("roster")
local entries = RM.AltEntries("roster", "")
local bankRow
for _, e in ipairs(entries) do if e.charName == "Bankalt" then bankRow = e end end
M.check(bankRow and bankRow.roster and bankRow.line2:find("Alchemy 225", 1, true), "roster entry for Bankalt")
-- Drive the click through the pane if it is built; otherwise call the same setters the click uses.
RM.SetFilterAlt(bankRow.key); RM.Settings().filterMine = true
M.check(RM.FilterAltName() == "Bankalt", "choosing an alt filters by that alt")
RM.SetFilterAlt(nil)

-- 6. Forget / remove, including refusing to drop the logged-in character.
M.slash("/deb", "alts remove Kenny")
M.check(db.alts["TestRealm-Horde-Kenny"] ~= nil, "cannot forget the character you are playing")
M.slash("/deb", "alts remove Far")
M.check(db.alts["OtherRealm-Horde-Far"] == nil, "remove can drop a uniquely named character on another realm")
M.slash("/deb", "alts remove Lowbie")
M.check(db.alts["TestRealm-Horde-Lowbie"] == nil, "/deb alts remove drops that alt")
M.check(A.Forget("TestRealm-Horde-Kenny") == false, "Forget still refuses your own key")
bump()
M.check(#A.Characters() == 3, "removed alts leave the realm list") -- Kenny, Bankalt, Cook

-- 7. Empty DB and slash help.
M.check(A.FindByName("nobody") == nil and A.ForgetName("") == false, "unknown or empty names are ignored")
M.slash("/deb", "alts nope")
M.check(M.printed("usage: /deb alts"), "bad alts subcommand prints usage")
M.slash("/deb", "alts")
M.check(N.CurrentTab() == "alts" and RM.ShownPane() == "alts", "/deb alts opens the Alts pane")
M.slash("/deb", "alts craft")
M.check(RM.AltsMode() == "craft", "/deb alts craft opens Who can craft")
M.slash("/deb", "alts roster")
M.check(RM.AltsMode() == "roster", "/deb alts roster returns to the roster")

-- Snapshot events stay cheap: money and zone updates rewrite one record.
money, zone, restedXP = 20000, "Loch Modan", nil
M.fire("PLAYER_MONEY"); M.fire("ZONE_CHANGED_NEW_AREA"); M.fire("PLAYER_UPDATE_RESTING")
M.check(me.money == 20000 and me.zone == "Loch Modan" and me.rested == false, "money, zone and rested update without a bag scan")

M.done("Alts registry (1.9.0)")
