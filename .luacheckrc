-- luacheck (as in Questie): Lua 5.1, the game's version. Runs in CI; locally:
--   luacheck Completao.lua Localization Modules Data/Classic Data/TBC Data/Forever/Dungeons.lua Data/Forever/Raids.lua Data/Forever/Overrides.lua test setupTests.lua
std = "lua51"
max_line_length = 160
codes = true

exclude_files = {
    "Data/*/Generated/",
    "tools/",
    ".github/",
    "images/",
}

-- what the addon defines as globals
globals = {
    "CompletaoDB", "CompletaoCharDB", "CompletaoAPI",
    "SlashCmdList", "SLASH_COMPLETAO1", "SLASH_COMPLETAO2",
    "BINDING_NAME_COMPLETAO_TOGGLE", "BINDING_NAME_COMPLETAO_PREFS",
    "Completao_Toggle", "Completao_TogglePreferences",
    "UISpecialFrames",
}

-- the game's API and frames it uses
read_globals = {
    "BackdropTemplateMixin", "C_AddOns", "C_GameRules", "RAID_CLASS_COLORS", "C_CreatureInfo", "C_CurrencyInfo", "C_Item", "C_Map", "C_QuestLog", "C_Reputation", "C_SuperTrack",
    "C_Texture", "C_Timer", "C_TradeSkillUI", "time",
    "CLOSE", "CreateFrame", "CreateVector2D", "Enum", "GameFontHighlightSmall", "GameTooltip", "GameTooltip_Hide", "GetAddOnMetadata",
    "GetCoinTextureString", "GetBuildInfo", "AddQuestWatch", "Questie", "QuestieLoader", "IsQuestFlaggedCompleted", "GetQuestLogTitle", "GetNumQuestLogEntries", "GetQuestLogSelection", "SelectQuestLogEntry", "QuestPOIGetIconInfo",
    "GetCursorPosition", "GetCurrentRegion", "GetScreenWidth", "GetScreenHeight", "Screenshot", "GetCVar", "SetCVar", "GetPlayerFacing", "GetFactionInfoByID", "GetInstanceInfo", "GetItemIcon", "GetItemInfo", "GetItemInfoInstant", "GetLocale", "GetQuestID",
    "IsMouseButtonDown", "GetQuestDifficultyColor", "GetQuestGreenRange", "GetQuestLogQuestText", "GetUnitSpeed", "InCombatLockdown", "UnitAffectingCombat", "UnitOnTaxi", "GetProfessions", "GetProfessionInfo", "GetNumSkillLines", "GetSkillLineInfo", "HandleModifiedItemClick",
    "BreakUpLargeNumbers", "IsAltKeyDown", "IsControlKeyDown", "IsShiftKeyDown", "ITEM_QUALITY_COLORS", "LOCALIZED_CLASS_NAMES_MALE",
    "Menu", "Minimap", "OpenQuestLog", "OpenWorldMap", "QuestDifficultyColors", "QuestFrame", "QuestLogFrame", "QuestLog_SetSelection", "QuestLogTitleButton_OnClick",
    "QuestLogListScrollFrame", "FauxScrollFrame_GetOffset", "IsModifiedClick",
    "QuestMapFrame", "QuestMapFrame_OpenToQuestDetails", "QuestMapFrame_ShowQuestDetails", "QuestMapLogTitleButton_OnEnter", "REWARDS", "REWARD_CHOICES", "REWARD_ITEMS",
    "REWARD_ITEMS_ONLY", "ScrollFrame_OnScrollRangeChanged", "ShowUIPanel", "ToggleQuestLog", "TomTom", "NavegaoAPI", "UIParent", "UiMapPoint", "UnitClass",
    "UnitFactionGroup", "UnitLevel", "UnitName", "UnitRace", "WorldMapFrame",
    "GetTime", "SetOverrideBindingClick", "ClearOverrideBindings", "QUEST_MONSTERS_KILLED",
    "hooksecurefunc", "issecretvalue", "strtrim", "tinsert", "wipe",
    "QuestMapQuestOptions_AbandonQuest", "SetAbandonQuest", "StaticPopup_Show", "RemoveQuestWatch",
}

-- tests (busted): they define and change the simulated game's globals on purpose
files["**/*.test.lua"] = { std = "+busted", globals = { "_G" }, allow_defined_top = true, ignore = { "111", "112", "113", "121", "122" } }
files["setupTests.lua"] = { std = "+busted", allow_defined_top = true, ignore = { "111", "112", "113", "121", "122" } }
files["test/"] = { std = "+busted", allow_defined_top = true, ignore = { "111", "112", "113", "121", "122", "131", "212" } }
