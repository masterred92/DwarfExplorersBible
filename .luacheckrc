std = "lua51"
max_line_length = false
exclude_files = { "tests/**", "tools/**", ".release/**", ".lua/**", ".luarocks/**", "wow-ui/**", "wow-ui-ptr/**", "index/**", "hosts/**" }
-- Our own globals.
globals = { "KennyDwarfExplorersBible", "KennyDwarfExplorersBibleDB", "SLASH_KENNYDWARFEXPLORERSBIBLE1", "SLASH_KENNYDWARFEXPLORERSBIBLE2", "SlashCmdList" }
-- WoW API (checked against Blizzard's UI source by tools/verify_api.py) and host-addon globals (tools/host_api.py).
read_globals = { "Settings", "Minimap", "GetCursorPosition", "PlaySoundFile", "C_LootHistory", "C_Item", "C_Spell", "C_MerchantFrame", "GetMerchantNumItems", "GetMerchantItemID", "GetMerchantItemInfo", "C_AuctionHouse", "C_Timer", "C_Container", "C_TooltipInfo", "C_AddOns", "C_RestrictedActions", "C_TradeSkillUI",
  "CreateFrame", "UIParent", "GameTooltip", "ItemRefTooltip", "TooltipDataProcessor", "Enum", "UISpecialFrames", "tinsert",
  "GetMoneyString", "GetMoney", "GetTime", "GetRealZoneText", "GetBuildInfo", "GetLocale", "GetRealmName", "UnitName",
  "UnitFactionGroup", "UnitAffectingCombat", "issecretvalue", "NUM_BAG_SLOTS", "NUM_TOTAL_EQUIPPED_BAG_SLOTS", "time", "date",
  "hooksecurefunc", "HandleModifiedItemClick", "IsAltKeyDown", "C_ChatInfo", "IsInGroup", "IsInRaid", "IsInGuild", "InCombatLockdown",
  "GetProfessions", "GetProfessionInfo", "JoinPermanentChannel", "LeaveChannelByName", "GetChannelName", "ChatFrame_RemoveChannel", "ChatFrame_AddMessageEventFilter", "NUM_CHAT_WINDOWS", "IsInInstance", "GetNumLootItems", "GetLootSlotInfo", "GetLootSlotLink", "GetLootSlotType", "GetLootSourceInfo", "IsFishingLoot", "UnitGUID", "UnitIsDead",
  "FauxScrollFrame_Update", "FauxScrollFrame_GetOffset", "FauxScrollFrame_SetOffset", "FauxScrollFrame_OnVerticalScroll",
  "IsShiftKeyDown", "UnitFullName", "GetNormalizedRealmName", "GetSubZoneText", "C_Map", "UnitLevel", "NUM_CHARACTER_BANK_SLOTS",
  "GetInventoryItemID", "GetInventoryItemLink", "UnitClass", "GetXPExhaustion", "IsResting", "RAID_CLASS_COLORS",
  "AuctionHouseFrame", "ProfessionsFrame", "unpack",
  "ClassTrainerFrame", "GetNumTrainerServices", "GetTrainerServiceInfo", "GetTrainerServiceSkillReq", "GetTrainerServiceSkillLine",
  "DropTablesData", "KennyPriceLog", "KennyMatTooltip", "LibStub", "Auctionator", "TSM_API", "AucAdvanced" }
