local _, ns = ...
local L = ns.L
local T = ns.Theme

-- Quest Log Quick Open (works with both modern QuestMapFrame and Classic QuestLogFrame):
-- 1. Adds "Show in Completao!!" to the QuestMapFrame right-click menu with a chain summary tooltip.
-- 2. Appends a compact one-line verdict to the quest row hover tooltip in QuestMapFrame.
-- 3. Alt+Click any quest in the Quest Log to jump straight to that quest in Completao.

local function formatNumber(n)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n or 0)
end

local function sortedKeys(tbl)
    local list = {}
    for k in pairs(tbl) do list[#list + 1] = k end
    table.sort(list)
    return list
end

local function openQuest(questID)
    if not questID or questID <= 0 then return end
    if not ns.UI_ShowQuest(questID) then
        ns.Print(L["Not in Completao!!'s data."])
    end
end

local function isAltOnly()
    return (IsAltKeyDown and IsAltKeyDown())
        and not (IsShiftKeyDown and IsShiftKeyDown())
        and not (IsControlKeyDown and IsControlKeyDown())
end

local function addTooltipLine(tooltip, text, color, wrap)
    local c = T.colors[color]
    tooltip:AddLine(text, c[1], c[2], c[3], wrap)
end

local function addTooltipDouble(tooltip, left, right, leftColor, rightColor)
    local lc, rc = T.colors[leftColor], T.colors[rightColor]
    tooltip:AddDoubleLine(left, right, lc[1], lc[2], lc[3], rc[1], rc[2], rc[3])
end

-- Cached per questID (invalidated when visibility-affecting filters change) so hovering rows in
-- QuestMapFrame does not re-walk the prerequisite graph on every mouseover.
local summaryCache, cachedStateKey = {}, nil
local function questSummary(qid)
    local otherFaction = (ns.char and ns.char.filters and ns.char.filters.otherFaction) == true
    local consolidated = (ns.Consolidated and ns.Consolidated()) == true
    local stateKey = (otherFaction and "1" or "0") .. (consolidated and "1" or "0")
    if cachedStateKey ~= stateKey then
        summaryCache = {}
        cachedStateKey = stateKey
    end
    local cached = summaryCache[qid]
    if cached ~= nil then
        return cached ~= false and cached or nil
    end

    local info = ns.AnalyzeQuestOffer(qid)
    -- Don't cache incomplete results while reward item metadata is still loading
    if not (info and info.pendingItemIds and next(info.pendingItemIds) ~= nil) then
        summaryCache[qid] = info or false
    end
    return info
end

-- Full chain summary tooltip (shown when hovering "Show in Completao!!" in the right-click menu)
local function fillTooltip(tooltip, qid)
    addTooltipLine(tooltip, L["Completao!!"], "gold")

    if not qid then
        addTooltipLine(tooltip, L["Select a quest in your log."], "muted")
        return
    end

    local info = questSummary(qid)
    if not info then
        addTooltipLine(tooltip, L["Not in Completao!!'s data."], "muted")
        return
    end

    addTooltipLine(tooltip, info.verdict, info.verdictColor)
    addTooltipLine(tooltip, info.verdictHint, "muted", true)

    local n = #info.followups
    if n > 0 then
        local parts = { (n == 1) and L["1 follow-up"] or L["%d follow-ups"]:format(n) }
        if info.totalXP > 0 then parts[#parts + 1] = L["%s total XP"]:format(formatNumber(info.totalXP)) end
        if info.totalMoney > 0 then parts[#parts + 1] = ns.CoinString(info.totalMoney) end
        tooltip:AddLine(" ")
        addTooltipDouble(tooltip, L["Chain payoff:"], table.concat(parts, "  "), "gold", "text")

        local highlights = sortedKeys(info.importantNames)
        if #highlights > 0 then
            addTooltipDouble(tooltip, L["Unlocks / Instance:"], table.concat(highlights, ", "), "ready", "text")
        end

        if info.minLevel and info.maxLevel and info.maxLevel > info.minLevel then
            addTooltipLine(tooltip, L["Chain levels: %d-%d"]:format(info.minLevel, info.maxLevel), "muted")
        end
    elseif info.breadcrumbTarget then
        local bt = info.breadcrumbTarget
        tooltip:AddLine(" ")
        addTooltipDouble(tooltip, L["Points to:"], bt.name, "gold", "text")
        if #bt.unlocks > 0 then
            addTooltipDouble(tooltip, L["Unlocks / Instance:"], table.concat(bt.unlocks, ", "), "ready", "text")
        end
    end

    tooltip:AddLine(" ")
    addTooltipLine(tooltip, L["Click to open in Completao!! (or Alt+Click any quest)"], "muted")
end

-- Modern World Map Quest Log (QuestMapFrame, used by WoW Forever / Retail)
local function onMapShowDetails(questID)
    if not isAltOnly() then return end
    -- Avoid double-opening when "Sync with Blizzard Quest Log" already opens it
    if ns.char and ns.char.openWithQuestLog and ns.UI and ns.UI:IsShown() then return end
    openQuest(questID)
end
ns.QuestLogQuickOpen_OnMapDetails = onMapShowDetails
if QuestMapFrame_ShowQuestDetails then
    hooksecurefunc("QuestMapFrame_ShowQuestDetails", onMapShowDetails)
end

-- Compact 1-line verdict on quest hover in the World Map quest log
local function onMapTitleEnter(self)
    local qid = self and self.questID
    if not (qid and qid > 0) then return end
    if GameTooltip.GetOwner and GameTooltip:GetOwner() ~= self then return end
    local info = questSummary(qid)
    if not info then return end
    GameTooltip:AddLine(" ")
    addTooltipDouble(GameTooltip, L["Completao!!"], info.verdict, "gold", info.verdictColor)
    GameTooltip:Show()
end
ns.QuestLogQuickOpen_OnMapTitleEnter = onMapTitleEnter
if QuestMapLogTitleButton_OnEnter then
    hooksecurefunc("QuestMapLogTitleButton_OnEnter", onMapTitleEnter)
end

-- Right-click context menu on quests in the World Map quest log (MENU_QUEST_MAP_LOG_TITLE)
local function modifyQuestMapMenu(owner, root)
    local qid = owner and owner.questID
    if not (qid and qid > 0) then return end
    local btn = root:CreateButton(L["Show in Completao!!"], function()
        openQuest(qid)
    end)
    if btn and btn.SetTooltip then
        btn:SetTooltip(function(tooltip)
            fillTooltip(tooltip, qid)
        end)
    end
end
ns.QuestLogQuickOpen_ModifyMenu = modifyQuestMapMenu
if Menu and Menu.ModifyMenu then
    Menu.ModifyMenu("MENU_QUEST_MAP_LOG_TITLE", modifyQuestMapMenu)
end

-- Classic standalone Quest Log (QuestLogFrame, used by Classic Era / TBC)
local function onClassicTitleClick(button, mouseButton)
    if mouseButton and mouseButton ~= "LeftButton" then return end
    if not isAltOnly() then return end
    local questID = ns.QuestLogButtonQuestID and ns.QuestLogButtonQuestID(button)
    if questID then openQuest(questID) end
end
ns.QuestLogQuickOpen_OnClassicClick = onClassicTitleClick
if QuestLogTitleButton_OnClick then
    hooksecurefunc("QuestLogTitleButton_OnClick", onClassicTitleClick)
end
