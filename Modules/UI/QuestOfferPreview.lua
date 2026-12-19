local _, ns = ...
local L = ns.L
local T = ns.Theme

-- Quest Offer Preview: attaches a compact "is this quest worth it?" card next to Blizzard's
-- QuestFrame when an NPC offers a quest (QUEST_DETAIL). Shows whether the quest is a dead end,
-- a skippable breadcrumb, or the start of a chain, along with total chain XP/money, dungeon/raid
-- unlocks, level range, notable gear rewards, and a button to open the full chain in Completao.

local PANEL_W = 286
local MAX_PANEL_H = 480
local MIN_PANEL_H = 140
local HEADER_H = 26
local BADGE_H = 24
local FOOTER_H = 38
local SCROLL_PAD_TOP = 8
local SCROLL_PAD_BOTTOM = 6
local SCROLL_HINT_H = 14
local MAX_NOTABLE_ITEMS = 3

local QUALITY_COLORS = {
    [0] = "9d9d9d",
    [1] = "ffffff",
    [2] = "1eff00",
    [3] = "0070dd",
    [4] = "a335ee",
    [5] = "ff8000",
}

local IMPORTANT_CATS = {
    dungeons = "Dungeon",
    raids = "Raid",
    classes = "Class",
    battlegrounds = "Battleground",
}

local function getItemInfo(id)
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if f then return f(id) end
end

local function requestItemLoad(id)
    if C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, id)
    elseif GetItemInfo then
        GetItemInfo(id)
    end
end

local function formatNumber(n)
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n or 0)
end

local function areaName(areaId)
    return areaId and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaId) or nil
end

local function sortedKeys(tbl)
    local list = {}
    for k in pairs(tbl) do list[#list + 1] = k end
    table.sort(list)
    return list
end

local function questVisibleForPlayer(q)
    if not q then return false end
    return ns.QuestVisible and ns.QuestVisible(q, nil) or not q.hidden
end

-- Lazily built global indices (static after addon load):
--   childrenOf[parentQuestId] = { childQuestDef, ... }
--   entriesOfQuest[questId]   = { entry, ... } (every entry the quest appears in)
local childrenOf, entriesOfQuest
local function ensureGraphIndex()
    if childrenOf then return end
    childrenOf, entriesOfQuest = {}, {}
    local seen = {}
    for _, e in ipairs(ns.entryList or {}) do
        for _, q in ipairs(e.quests or {}) do
            local eList = entriesOfQuest[q.id]
            if not eList then eList = {}; entriesOfQuest[q.id] = eList end
            eList[#eList + 1] = e

            if not seen[q.id] then
                seen[q.id] = true
                for _, parentId in ipairs(ns.ParentsOf(q)) do
                    local list = childrenOf[parentId]
                    if not list then list = {}; childrenOf[parentId] = list end
                    list[#list + 1] = q
                end
            end
        end
    end
end

-- Keeps one representative (highest XP, tie-broken by lowest id) per mutually exclusive group
-- so branching exclusive paths are not double-counted.
local function collapseExclusive(questDefs)
    if #questDefs <= 1 then return questDefs end
    local byId, excl = {}, {}
    for _, q in ipairs(questDefs) do byId[q.id] = q end
    for _, q in ipairs(questDefs) do
        for _, otherId in ipairs(q.exclusiveTo or {}) do
            if byId[otherId] then
                excl[q.id] = excl[q.id] or {}; excl[q.id][otherId] = true
                excl[otherId] = excl[otherId] or {}; excl[otherId][q.id] = true
            end
        end
    end

    local kept, visited = {}, {}
    for _, q in ipairs(questDefs) do
        if not visited[q.id] then
            visited[q.id] = true
            if not excl[q.id] then
                kept[#kept + 1] = q
            else
                local best, bestXP = q, ns.QuestXP(q.id)
                local queue, head = { q.id }, 1
                while queue[head] do
                    local cur = queue[head]; head = head + 1
                    for nid in pairs(excl[cur] or {}) do
                        if not visited[nid] then
                            visited[nid] = true
                            queue[#queue + 1] = nid
                            local nxp = ns.QuestXP(nid)
                            if nxp > bestXP or (nxp == bestXP and nid < best.id) then
                                best, bestXP = byId[nid], nxp
                            end
                        end
                    end
                end
                kept[#kept + 1] = best
            end
        end
    end
    return kept
end

-- BFS all visible downstream follow-ups of `rootId`, deduplicated across exclusive groups.
local function collectFollowups(rootId)
    local visited = { [rootId] = true }
    local queue, raw, head = { rootId }, {}, 1
    while queue[head] do
        local curId = queue[head]; head = head + 1
        for _, child in ipairs(childrenOf[curId] or {}) do
            if not visited[child.id] and questVisibleForPlayer(child) then
                visited[child.id] = true
                raw[#raw + 1] = child
                queue[#queue + 1] = child.id
            end
        end
    end
    return collapseExclusive(raw), visited
end

local function recordQuestMeta(q, catsOut, namesOut)
    for _, entry in ipairs(entriesOfQuest[q.id] or {}) do
        if IMPORTANT_CATS[entry.category] then
            catsOut[IMPORTANT_CATS[entry.category]] = true
            namesOut[ns.EntryName(entry)] = true
        end
    end
    if q.dungeon then
        local dEntry = ns.entries[q.dungeon]
        catsOut["Dungeon"] = true
        if dEntry then namesOut[ns.EntryName(dEntry)] = true end
    end
end

local function pickVerdict(acc, isBreadcrumb)
    local n = #acc.followups
    if isBreadcrumb and n == 0 then
        return L["SKIPPABLE BREADCRUMB"], "active",
            L["Optional pointer quest. You can pick up the target quest directly when you visit that zone."]
    elseif acc.importantCats["Raid"] then
        return L["RAID CHAIN"], "ready", L["Part of a raid questline."]
    elseif acc.importantCats["Dungeon"] then
        return L["DUNGEON CHAIN"], "ready", L["Leads into or belongs to a dungeon questline."]
    elseif acc.importantCats["Class"] then
        return L["CLASS QUEST"], "ready", L["Class-specific questline."]
    elseif acc.importantCats["Battleground"] then
        return L["BATTLEGROUND CHAIN"], "ready", L["Part of a battleground questline."]
    elseif acc.followupBestQuality >= 4 then
        return L["EPIC REWARD AHEAD"], "ready", L["Follow-up chain rewards an Epic item."]
    elseif acc.followupBestQuality >= 3 then
        return L["RARE REWARD AHEAD"], "ready", L["Follow-up chain rewards a Rare (blue) item."]
    elseif n >= 3 or acc.followupXP >= 4000 then
        return L["BIG CHAIN (%d FOLLOW-UPS)"]:format(n), "ready", L["Longer chain with solid downstream XP."]
    elseif n >= 1 then
        local label = (n == 1) and L["CHAIN (1 FOLLOW-UP)"] or L["CHAIN (%d FOLLOW-UPS)"]:format(n)
        return label, "goldLight", L["Unlocks follow-up quest(s)."]
    elseif acc.crossZone and acc.selfXP < 1200 and acc.bestQuality < 3 then
        return L["CROSS-ZONE DEAD END"], "danger", L["Sends you to another zone for low XP and no follow-up quests."]
    end
    return L["STANDALONE QUEST"], "muted", L["No follow-up quests."]
end

-- Analyzes a proposed quest and its downstream chain (XP, money, notable gear, unlocks, verdict).
local function analyzeQuest(questID)
    ensureGraphIndex()
    local def = ns.FindQuestDef(questID)
    if not def then return nil end

    local pendingItems, seenItems = false, {}
    local acc = {
        def = def,
        selfXP = ns.QuestXP(questID),
        selfMoney = (ns.REWARDS and ns.REWARDS[questID] and ns.REWARDS[questID].money) or 0,
        totalXP = 0,
        totalMoney = 0,
        followupXP = 0,
        bestQuality = 0,
        followupBestQuality = 0,
        items = {},
        importantCats = {},
        importantNames = {},
    }

    local function inspectRewards(q, isFollowup)
        local xp = ns.QuestXP(q.id)
        local r = ns.REWARDS and ns.REWARDS[q.id]
        acc.totalXP = acc.totalXP + xp
        acc.totalMoney = acc.totalMoney + ((r and r.money) or 0)
        if isFollowup then acc.followupXP = acc.followupXP + xp end
        if not r then return end

        for _, itemId in ipairs(ns.RewardItemIds(r)) do
            local name, _, quality = getItemInfo(itemId)
            if not name or not quality then
                pendingItems = true
                requestItemLoad(itemId)
            end
            quality = quality or 0
            if quality > acc.bestQuality then acc.bestQuality = quality end
            if isFollowup and quality > acc.followupBestQuality then acc.followupBestQuality = quality end
            if quality >= 2 then
                local existing = seenItems[itemId]
                if existing then
                    if isFollowup then existing.isFollowup = true end
                else
                    local entry = { id = itemId, name = name, quality = quality, isFollowup = isFollowup }
                    seenItems[itemId] = entry
                    acc.items[#acc.items + 1] = entry
                end
            end
        end
    end

    inspectRewards(def, false)
    recordQuestMeta(def, acc.importantCats, acc.importantNames)

    local followups, visited = collectFollowups(questID)
    acc.followups = followups
    for _, child in ipairs(followups) do
        inspectRewards(child, true)
        recordQuestMeta(child, acc.importantCats, acc.importantNames)
    end

    table.sort(acc.items, function(a, b)
        if a.quality ~= b.quality then return a.quality > b.quality end
        if a.isFollowup ~= b.isFollowup then return a.isFollowup end
        return a.id < b.id
    end)

    -- If this is a breadcrumb, summarize the target quest's chain at the destination
    if def.breadcrumbFor and not visited[def.breadcrumbFor] then
        local tDef = ns.FindQuestDef(def.breadcrumbFor)
        if tDef and questVisibleForPlayer(tDef) then
            local tFollowups = collectFollowups(tDef.id)
            local tXP = ns.QuestXP(tDef.id)
            local tCats, tImportant = {}, {}
            recordQuestMeta(tDef, tCats, tImportant)
            for _, child in ipairs(tFollowups) do
                tXP = tXP + ns.QuestXP(child.id)
                recordQuestMeta(child, tCats, tImportant)
            end
            acc.breadcrumbTarget = {
                id = tDef.id,
                name = ns.QuestTitle(tDef.id, tDef.name),
                chainCount = 1 + #tFollowups,
                chainXP = tXP,
                zone = tDef.start and areaName(tDef.start.area),
                unlocks = sortedKeys(tImportant),
            }
        end
    end

    local startArea = def.start and def.start.area
    local finishArea = def.finish and def.finish.area
    acc.startZone = areaName(startArea)
    acc.finishZone = areaName(finishArea)
    acc.crossZone = (startArea ~= nil and finishArea ~= nil and startArea ~= finishArea)
    acc.pendingItems = pendingItems
    acc.verdict, acc.verdictColor, acc.verdictHint = pickVerdict(acc, def.breadcrumbFor ~= nil)

    return acc
end

ns.AnalyzeQuestOffer = analyzeQuest

-- UI frame attached next to QuestFrame
local panel, currentQuestID, refreshPending
local waitingItems = false
local lastFromQuestFrame = false

local function openInCompletao(id)
    if id and not ns.UI_ShowQuest(id) then
        ns.Print(L["Quest #%d is not available in Completao."]:format(id))
    end
end

local function createPanel()
    if panel then return panel end
    panel = T.CreateStyledFrame(UIParent, "Frame", "obsidian", "brass", nil)
    panel:SetWidth(PANEL_W)
    panel:SetHeight(MIN_PANEL_H)
    panel:SetFrameStrata("HIGH")
    panel:SetClampedToScreen(true)
    panel:Hide()

    local header = T.CreateStyledFrame(panel, "Frame", "slate", false)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER_H)

    local title = T.Text(header, "heading", "gold")
    title:SetPoint("LEFT", 10, 0)
    title:SetText(L["Completao!! Quest Check"])

    local closeBtn = CreateFrame("Button", nil, header)
    closeBtn:SetSize(20, 20)
    closeBtn:SetPoint("RIGHT", -4, 0)
    local closeText = T.Text(closeBtn, "heading", "muted")
    closeText:SetPoint("CENTER")
    closeText:SetText("x")
    closeBtn:SetScript("OnEnter", function() closeText:SetTextColor(T.rgba("text")) end)
    closeBtn:SetScript("OnLeave", function() closeText:SetTextColor(T.rgba("muted")) end)
    closeBtn:SetScript("OnClick", function() panel:Hide() end)

    local div = panel:CreateTexture(nil, "ARTWORK")
    div:SetColorTexture(T.rgba("brass"))
    div:SetHeight(1)
    div:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, 0)
    div:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, 0)

    local badge = T.CreateStyledFrame(panel, "Frame", "card", "brass")
    badge:SetPoint("TOPLEFT", div, "BOTTOMLEFT", 8, -8)
    badge:SetPoint("TOPRIGHT", div, "BOTTOMRIGHT", -8, -8)
    badge:SetHeight(BADGE_H)

    local verdictFS = T.Text(badge, "heading", "goldLight")
    verdictFS:SetPoint("CENTER", 0, 0)
    panel.verdictFS = verdictFS

    local scroll = CreateFrame("ScrollFrame", nil, panel)
    scroll:SetPoint("TOPLEFT", badge, "BOTTOMLEFT", 0, -SCROLL_PAD_TOP)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -9, FOOTER_H + SCROLL_PAD_BOTTOM)
    scroll:EnableMouseWheel(true)
    panel.scroll = scroll

    local content = CreateFrame("Frame", nil, scroll)
    content:SetWidth(PANEL_W - 18)
    content:SetHeight(1)
    scroll:SetScrollChild(content)
    panel.content = content

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxScroll, self:GetVerticalScroll() - delta * 24)))
    end)

    local body = T.Text(content, "body", "text")
    body:SetPoint("TOPLEFT", content, "TOPLEFT", 2, 0)
    body:SetWidth(PANEL_W - 22)
    body:SetJustifyH("LEFT")
    body:SetJustifyV("TOP")
    body:SetWordWrap(true)
    body:SetSpacing(2)
    panel.body = body

    panel.itemRows = {}
    for i = 1, MAX_NOTABLE_ITEMS do
        local row = CreateFrame("Button", nil, content)
        row:SetHeight(16)
        row:EnableMouse(true)
        local fs = T.Text(row, "small", "text")
        fs:SetPoint("LEFT", 0, 0)
        fs:SetPoint("RIGHT", 0, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
        row.fs = fs
        row:SetScript("OnEnter", function(self)
            if self.itemId then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink("item:" .. self.itemId)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        row:Hide()
        panel.itemRows[i] = row
    end

    local footDiv = panel:CreateTexture(nil, "ARTWORK")
    footDiv:SetColorTexture(T.rgba("brass", 0.6))
    footDiv:SetHeight(1)
    footDiv:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 1, FOOTER_H)
    footDiv:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -1, FOOTER_H)

    local scrollHint = T.Text(panel, "small", "muted")
    scrollHint:SetPoint("BOTTOMRIGHT", footDiv, "TOPRIGHT", -8, 2)
    scrollHint:SetText(L["scroll for more"])
    scrollHint:Hide()
    panel.scrollHint = scrollHint

    local showBtn = T.CreateGoldButton(panel, L["Show in Completao"], 130, 24)
    showBtn:SetPoint("BOTTOMLEFT", 8, 7)
    showBtn:SetScript("OnClick", function() openInCompletao(currentQuestID) end)
    panel.showBtn = showBtn

    local targetBtn = T.CreateGhostButton(panel, L["Show Target"], 130, 24)
    targetBtn:SetPoint("BOTTOMRIGHT", -8, 7)
    targetBtn:SetScript("OnClick", function(self) openInCompletao(self.targetQuestID) end)
    targetBtn:Hide()
    panel.targetBtn = targetBtn

    return panel
end

local function anchorPanel(fromQuestFrame)
    if not panel then return end
    panel:ClearAllPoints()
    if QuestFrame and (fromQuestFrame or QuestFrame:IsShown()) then
        panel:SetPoint("TOPLEFT", QuestFrame, "TOPRIGHT", 6, -14)
    else
        panel:SetPoint("CENTER", UIParent, "CENTER", 260, 40)
    end
end

local function renderPreview(questID, fromQuestFrame, preserveScroll)
    currentQuestID = questID
    lastFromQuestFrame = fromQuestFrame == true
    local p = createPanel()
    local prevScroll = preserveScroll and p.scroll:GetVerticalScroll() or 0
    anchorPanel(lastFromQuestFrame)

    local info = analyzeQuest(questID)
    if not info then
        waitingItems = false
        p.verdictFS:SetText(L["NOT IN DATABASE"])
        p.verdictFS:SetTextColor(T.rgba("muted"))
        p.body:SetText(L["Quest #%d is not in Completao's database."]:format(questID or 0))
        for _, row in ipairs(p.itemRows) do row:Hide() end
        p.showBtn:Hide()
        p.targetBtn:Hide()
        p.scrollHint:Hide()
        p.scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -9, FOOTER_H + SCROLL_PAD_BOTTOM)
        p.content:SetHeight(40)
        p.scroll:SetVerticalScroll(0)
        p:SetHeight(MIN_PANEL_H)
        p:Show()
        return
    end

    waitingItems = info.pendingItems == true
    p.verdictFS:SetText(info.verdict)
    p.verdictFS:SetTextColor(T.rgba(info.verdictColor))

    local lines = { T.code("muted") .. info.verdictHint .. "|r" }

    -- This quest summary
    local selfParts = {}
    if info.selfXP > 0 then selfParts[#selfParts + 1] = formatNumber(info.selfXP) .. " XP" end
    if info.selfMoney > 0 then selfParts[#selfParts + 1] = ns.CoinString(info.selfMoney) end
    lines[#lines + 1] = "\n" .. T.code("gold") .. L["This quest:"] .. "|r "
        .. (#selfParts > 0 and table.concat(selfParts, "  ") or "0 XP")

    if info.finishZone then
        if info.crossZone then
            lines[#lines + 1] = T.code("active") .. L["Turn-in:"] .. "|r " .. info.finishZone
                .. (info.startZone and (" " .. T.code("muted") .. "(" .. L["from %s"]:format(info.startZone) .. ")|r") or "")
        else
            lines[#lines + 1] = T.code("muted") .. L["Turn-in:"] .. "|r " .. info.finishZone
        end
    end

    -- Breadcrumb target info
    local bt = info.breadcrumbTarget
    if bt then
        local tLine = ("\n%s%s|r %s"):format(T.code("gold"), L["Points to:"], bt.name)
        if bt.zone then tLine = tLine .. " " .. T.code("muted") .. "(" .. bt.zone .. ")|r" end
        if bt.chainCount > 1 or bt.chainXP > 0 then
            tLine = tLine .. ("\n%s%s|r %s"):format(
                T.code("muted"), L["At destination:"], L["%d quest(s), %s XP"]:format(bt.chainCount, formatNumber(bt.chainXP)))
        end
        if #bt.unlocks > 0 then
            tLine = tLine .. ("\n%s%s|r %s"):format(T.code("ready"), L["Unlocks / Instance:"], table.concat(bt.unlocks, ", "))
        end
        lines[#lines + 1] = tLine
    end

    -- Downstream chain summary
    local n = #info.followups
    if n > 0 then
        local chainParts = { (n == 1) and L["1 follow-up"] or L["%d follow-ups"]:format(n) }
        if info.totalXP > 0 then chainParts[#chainParts + 1] = L["%s total XP"]:format(formatNumber(info.totalXP)) end
        if info.totalMoney > 0 then chainParts[#chainParts + 1] = ns.CoinString(info.totalMoney) end
        lines[#lines + 1] = "\n" .. T.code("gold") .. L["Chain payoff:"] .. "|r " .. table.concat(chainParts, "  ")

        local highlights = sortedKeys(info.importantNames)
        if #highlights > 0 then
            lines[#lines + 1] = T.code("ready") .. L["Unlocks / Instance:"] .. "|r " .. table.concat(highlights, ", ")
        end

        local minLvl = info.def.level or info.def.minLevel
        local maxLvl = minLvl
        for _, q in ipairs(info.followups) do
            local l = q.level or q.minLevel
            if l then
                if not minLvl or l < minLvl then minLvl = l end
                if not maxLvl or l > maxLvl then maxLvl = l end
            end
        end
        if minLvl and maxLvl and maxLvl > minLvl then
            lines[#lines + 1] = T.code("muted") .. L["Chain levels: %d-%d"]:format(minLvl, maxLvl) .. "|r"
        end
    end

    -- Notable items (prefer Rare/Epic, fall back to Uncommon if any)
    local shownItems = {}
    for _, item in ipairs(info.items) do
        if #shownItems < MAX_NOTABLE_ITEMS and (item.quality >= 3 or (info.bestQuality < 3 and item.quality >= 2)) then
            shownItems[#shownItems + 1] = item
        end
    end
    if #shownItems > 0 then
        lines[#lines + 1] = "\n" .. T.code("gold") .. L["Notable rewards:"] .. "|r"
    end

    p.body:SetText(table.concat(lines, "\n"))

    local bodyBottomOffset, prevAnchor = 0, p.body
    for i = 1, MAX_NOTABLE_ITEMS do
        local row, item = p.itemRows[i], shownItems[i]
        if item then
            local hex = QUALITY_COLORS[item.quality] or "ffffff"
            local tag = item.isFollowup and (" (" .. L["follow-up"] .. ")") or (" (" .. L["this quest"] .. ")")
            row.itemId = item.id
            row.fs:SetText(("|cff%s[%s]|r%s%s|r"):format(hex, item.name or ("Item #" .. item.id), T.code("muted"), tag))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", prevAnchor, "BOTTOMLEFT", 0, i == 1 and -4 or -2)
            row:SetPoint("TOPRIGHT", prevAnchor, "BOTTOMRIGHT", 0, i == 1 and -4 or -2)
            row:Show()
            prevAnchor = row
            bodyBottomOffset = bodyBottomOffset + (i == 1 and 20 or 18)
        else
            row.itemId = nil
            row:Hide()
        end
    end

    p.showBtn:Show()
    if bt then
        p.targetBtn.targetQuestID = bt.id
        p.targetBtn:Show()
        p.showBtn:SetText(L["Show Quest"])
        p.showBtn:SetWidth(130)
        p.targetBtn:SetWidth(130)
    else
        p.targetBtn.targetQuestID = nil
        p.targetBtn:Hide()
        p.showBtn:SetText(L["Show in Completao"])
        p.showBtn:SetWidth(PANEL_W - 16)
    end

    -- Show before measuring so FontString height reflects the new text
    p:Show()
    local contentH = math.ceil((p.body:GetStringHeight() or 80) + bodyBottomOffset + 6)
    p.content:SetHeight(contentH)

    local chromeH = HEADER_H + 8 + BADGE_H + SCROLL_PAD_TOP + SCROLL_PAD_BOTTOM + FOOTER_H + 2
    local desiredH = chromeH + contentH
    local needsScroll = desiredH > MAX_PANEL_H
    p:SetHeight(math.max(MIN_PANEL_H, math.min(MAX_PANEL_H, desiredH)))

    local scrollBottom = FOOTER_H + SCROLL_PAD_BOTTOM + (needsScroll and SCROLL_HINT_H or 0)
    p.scroll:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -9, scrollBottom)
    p.scrollHint:SetShown(needsScroll)
    p.scroll:SetVerticalScroll(math.min(prevScroll, math.max(0, contentH - p.scroll:GetHeight())))
end

ns.QuestOfferPreview_Show = renderPreview
ns.QuestOfferPreview_Frame = function() return panel end

local function hidePreview()
    currentQuestID = nil
    waitingItems = false
    if panel then panel:Hide() end
end

local function scheduleRefresh()
    if not waitingItems or refreshPending or not (panel and panel:IsShown() and currentQuestID) then return end
    refreshPending = true
    C_Timer.After(0.15, function()
        refreshPending = false
        if waitingItems and panel and panel:IsShown() and currentQuestID then
            renderPreview(currentQuestID, lastFromQuestFrame, true)
        end
    end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("QUEST_DETAIL")
events:RegisterEvent("QUEST_FINISHED")
events:RegisterEvent("QUEST_GREETING")
events:RegisterEvent("QUEST_PROGRESS")
events:RegisterEvent("QUEST_COMPLETE")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED")
events:SetScript("OnEvent", function(_, event)
    if event == "QUEST_DETAIL" then
        local qid = GetQuestID and GetQuestID()
        if qid and qid > 0 then renderPreview(qid, true) else hidePreview() end
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        scheduleRefresh()
    else
        hidePreview()
    end
end)

if QuestFrame and QuestFrame.HookScript then
    QuestFrame:HookScript("OnHide", hidePreview)
end
