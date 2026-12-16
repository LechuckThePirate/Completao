local _, ns = ...
local C_QuestLog = ns.QuestLog or C_QuestLog -- never the game's table directly (QuestLogCompat.lua)

-- "Turn-in route": the quests in the log that are ready to turn in, nearest first; the player ticks the ones to
-- hand in and Navegao!! (optional, a separate addon) gets one route through all their turn-ins, flights, boats and
-- hearthstone included. Opened from the focus window's title bar and from the main window's header. Without
-- Navegao the button is still there: it tells where to get it.

local T = ns.Theme
local L = ns.L

local NAVEGAO_URL = "https://www.curseforge.com/wow/addons/navegao-forever"
local WIDTH, ROW_H, VISIBLE_ROWS = 440, 38, 9
local PAD = 16
local LIST_TOP, FOOTER_H = 52, 54

local dialog, install

-- The quest as the addon knows it, or what the log says of one the data lacks.
local function questDef(id, info)
    local def = ns.FindQuestDef(id)
    if def then return def end
    return { id = id, name = (info and info.title) or C_QuestLog.GetTitleForQuestID(id) or ("Quest " .. id),
        level = info and info.level }
end

local function zoneName(loc)
    local map = ns.ResolveZone(loc)
    local info = map and C_Map.GetMapInfo(map)
    return info and info.name or nil
end

-- The quests ready to turn in: { id, q, loc (the turn-in), npc, zone, dist, canRoute }, the nearest first, then
-- the ones whose distance can't be told (another continent) by zone, then those with no place for the turn-in.
function ns.TurnIn_List()
    local out, seen = {}, {}
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and id > 0 and not seen[id] and ns.IsReadyToTurnIn(id) then
            seen[id] = true
            local q = questDef(id, info)
            local steps = ns.QuestSteps(q)
            local loc = steps[#steps].loc
            local canRoute = loc and ns.CanWaypoint(loc) or false
            out[#out + 1] = { id = id, q = q, loc = loc, npc = loc and loc.npc, zone = zoneName(loc),
                dist = canRoute and ns.DistanceTo(loc) or nil, canRoute = canRoute, order = #out + 1 }
        end
    end
    local function rank(e) return e.dist and 1 or e.canRoute and 2 or 3 end
    table.sort(out, function(a, b)
        local ra, rb = rank(a), rank(b)
        if ra ~= rb then return ra < rb end
        if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
        if (a.zone or "") ~= (b.zone or "") then return (a.zone or "") < (b.zone or "") end
        return a.order < b.order
    end)
    return out
end

-- The stops for the chosen entries: one per NPC (two quests for the same NPC are one stop), in the order to go:
-- from the player, always the nearest stop left on the same continent; when none is left there, the first one
-- left in the list's order (the list puts the nearest first), and on from it.
function ns.TurnIn_Stops(entries)
    local stops, byKey = {}, {}
    for _, e in ipairs(entries) do
        if e.canRoute then
            local map = ns.ResolveMap(e.loc)
            local key = (e.npc or "") .. "|" .. map .. "|" .. math.floor(e.loc.x) .. "|" .. math.floor(e.loc.y)
            local stop = byKey[key]
            if not stop then
                stop = { loc = e.loc, npc = e.npc, titles = {} }
                stop.c, stop.x, stop.y = ns.WorldPos(e.loc)
                byKey[key] = stop
                stops[#stops + 1] = stop
            end
            stop.titles[#stop.titles + 1] = ns.QuestTitle(e.id, e.q.name)
        end
    end
    local ordered, left = {}, stops
    local c, x, y = ns.PlayerWorldPos()
    while #left > 0 do
        local best, bestD
        for i, s in ipairs(left) do
            if c and s.c == c then
                local d = (s.x - x) ^ 2 + (s.y - y) ^ 2
                if not bestD or d < bestD then best, bestD = i, d end
            end
        end
        best = best or 1
        local s = table.remove(left, best)
        ordered[#ordered + 1] = s
        if s.c then c, x, y = s.c, s.x, s.y end
    end
    for _, s in ipairs(ordered) do
        local quests = table.concat(s.titles, ", ")
        -- Navegao says "Go to <title>": the NPC and what is handed in to them
        s.title = s.npc and (s.npc .. ": " .. quests) or quests
    end
    return ordered
end

-- Hands the stops to Navegao: the first replaces the route, the rest follow it. Returns how many went in.
function ns.TurnIn_Route(entries)
    if not ns.HasNavegao() then return 0 end
    local stops = ns.TurnIn_Stops(entries)
    local added = 0
    for _, s in ipairs(stops) do
        local map = ns.ResolveMap(s.loc)
        local call = added == 0 and NavegaoAPI.NavigateTo or NavegaoAPI.AddStop
        local ok, done = pcall(call, map, s.loc.x / 100, s.loc.y / 100, s.title)
        if ok and done then added = added + 1 end
    end
    if added > 0 then
        ns.Print(L["Turn-in route: %d stops planned in Navegao!!."]:format(added))
        if NavegaoAPI.ShowPanel then pcall(NavegaoAPI.ShowPanel) end
    end
    return added
end

----------------------------------------------------------------------------------------------- the window

local function styledWindow(name, w, h, titleText)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetSize(w, h)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    T.Style(f, "slate", "brass")
    local art = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    art:SetTexture(T.MEDIA .. "BgMain")
    art:SetAllPoints()
    art:SetAlpha(0.35)
    T.ApplyGoldBorder(f, 16, 3)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    tinsert(UISpecialFrames, name)
    f.close = T.CreateIconButton(f, "close", 20, CLOSE or L["Close"])
    f.close:SetPoint("TOPRIGHT", -10, -10)
    f.close:SetScript("OnClick", function() f:Hide() end)
    f.title = T.Text(f, "title", "gold", "ARTWORK")
    f.title:SetPoint("TOP", 0, -14)
    f.title:SetText(titleText)
    return f
end

local function updateFooter()
    local n = 0
    for _, e in ipairs(dialog.entries) do if e.checked then n = n + 1 end end
    dialog.count:SetText(L["%d selected"]:format(n))
    dialog.go:SetEnabled(n > 0)
end

local function getRow(i)
    local row = dialog.rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, dialog.child)
    row:SetSize(WIDTH - 2 * PAD - 14, ROW_H)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(24, 24)
    row.check:SetPoint("LEFT", 0, 0)
    row.name = T.Text(row, "body", "text", "ARTWORK")
    row.name:SetPoint("TOPLEFT", row.check, "TOPRIGHT", 4, 4)
    row.name:SetPoint("RIGHT", row, "RIGHT", -70, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.where = T.Text(row, "small", "muted", "ARTWORK")
    row.where:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
    row.where:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    row.where:SetJustifyH("LEFT")
    row.where:SetWordWrap(false)
    row.dist = T.Text(row, "data", "muted", "ARTWORK")
    row.dist:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -4)
    row.dist:SetJustifyH("RIGHT")
    local function toggle()
        local e = row.entry
        if not (e and e.canRoute) then return end
        e.checked = not e.checked
        row.check:SetChecked(e.checked)
        updateFooter()
    end
    row:SetScript("OnClick", toggle)
    row.check:SetScript("OnClick", function()
        -- the box has already flipped itself: keep it as the entry says, toggle() sets both
        row.check:SetChecked(row.entry and row.entry.checked)
        toggle()
    end)
    dialog.rows[i] = row
    return row
end

local function fill()
    local entries = dialog.entries
    for i, e in ipairs(entries) do
        local row = getRow(i)
        row.entry = e
        local r, g, b = ns.QuestLevelColorRGB(e.q.level or e.q.minLevel)
        row.name:SetText(ns.QuestStatusIconText("ready", 14) .. ns.QuestPrefix(e.q) .. ns.QuestTitle(e.id, e.q.name))
        row.name:SetTextColor(r, g, b)
        local where = {}
        if e.npc then where[#where + 1] = e.npc end
        if e.zone then where[#where + 1] = e.zone end
        if not e.canRoute then where[#where + 1] = L["no place known for the turn-in"] end
        row.where:SetText(table.concat(where, " - "))
        row.dist:SetText(e.dist and ns.FormatDistance(e.dist) or "")
        row.check:SetChecked(e.checked)
        row.check:SetEnabled(e.canRoute)
        row:SetAlpha(e.canRoute and 1 or 0.5)
        row:Show()
    end
    for i = #entries + 1, #dialog.rows do dialog.rows[i]:Hide() end
    dialog.child:SetHeight(math.max(1, #entries * ROW_H))
    dialog.scroll:SetVerticalScroll(0)
    dialog.empty:SetShown(#entries == 0)
    updateFooter()
end

local function setAll(on)
    for _, e in ipairs(dialog.entries) do e.checked = on and e.canRoute or false end
    fill()
end

local function createDialog()
    local listH = VISIBLE_ROWS * ROW_H
    dialog = styledWindow("CompletaoTurnInFrame", WIDTH, LIST_TOP + listH + FOOTER_H + 8, L["Turn-in route"])
    dialog.rows = {}

    local hint = T.Text(dialog, "small", "muted", "ARTWORK")
    hint:SetPoint("TOP", dialog.title, "BOTTOM", 0, -4)
    hint:SetText(L["Tick the quests to turn in: Navegao!! plans the way through all of them."])

    dialog.scroll = CreateFrame("ScrollFrame", nil, dialog)
    dialog.scroll:SetPoint("TOPLEFT", PAD, -LIST_TOP)
    dialog.scroll:SetSize(WIDTH - 2 * PAD, listH)
    dialog.child = CreateFrame("Frame", nil, dialog.scroll)
    dialog.child:SetSize(WIDTH - 2 * PAD, 1)
    dialog.scroll:SetScrollChild(dialog.child)
    dialog.scroll:EnableMouseWheel(true)
    dialog.scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = math.max(0, #dialog.entries * ROW_H - listH)
        local v = math.min(max, math.max(0, (self:GetVerticalScroll() or 0) - delta * ROW_H * 2))
        self:SetVerticalScroll(v)
    end)

    dialog.empty = T.Text(dialog, "body", "muted", "ARTWORK")
    dialog.empty:SetPoint("CENTER", dialog.scroll, "CENTER", 0, 0)
    dialog.empty:SetText(L["No quests ready to turn in."])

    local all = T.CreateGhostButton(dialog, L["All"], 70, 24)
    all:SetPoint("BOTTOMLEFT", PAD, 18)
    all:SetScript("OnClick", function() setAll(true) end)
    dialog.all = all
    local none = T.CreateGhostButton(dialog, L["None"], 70, 24)
    none:SetPoint("LEFT", all, "RIGHT", 6, 0)
    none:SetScript("OnClick", function() setAll(false) end)
    dialog.none = none
    dialog.count = T.Text(dialog, "small", "muted", "ARTWORK")
    dialog.count:SetPoint("LEFT", none, "RIGHT", 10, 0)

    local go = T.CreateGoldButton(dialog, L["Plan route"], 130, 26)
    go:SetPoint("BOTTOMRIGHT", -PAD, 16)
    go:SetScript("OnClick", function()
        local chosen = {}
        for _, e in ipairs(dialog.entries) do if e.checked then chosen[#chosen + 1] = e end end
        if ns.TurnIn_Route(chosen) > 0 then dialog:Hide() end
    end)
    dialog.go = go
    dialog:Hide()
end

local function createInstall()
    install = styledWindow("CompletaoNavegaoNeededFrame", 420, 170, L["Navegao!! needed"])
    local text = T.Text(install, "body", "text", "ARTWORK")
    text:SetPoint("TOPLEFT", PAD, -46)
    text:SetPoint("TOPRIGHT", -PAD, -46)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)
    text:SetText(L["Install Navegao!! to plan a route through the quests you want to turn in, flights, boats and hearthstone included."])
    install.text = text

    local box = CreateFrame("EditBox", nil, install, "BackdropTemplate")
    box:SetSize(420 - 2 * PAD, 24)
    box:SetPoint("BOTTOMLEFT", PAD, 40)
    T.Style(box, "obsidian", "brass")
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetTextInsets(6, 6, 0, 0)
    box:SetText(NAVEGAO_URL)
    -- read-only: whatever is typed goes back to the address, still selected to copy
    box:SetScript("OnTextChanged", function(self, userInput)
        if userInput then
            self:SetText(NAVEGAO_URL)
            self:HighlightText()
        end
    end)
    box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
    box:SetScript("OnEscapePressed", function() install:Hide() end)
    box:SetScript("OnEnterPressed", function() install:Hide() end)
    install.box = box

    local copy = T.Text(install, "small", "muted", "ARTWORK")
    copy:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -4)
    copy:SetText(L["Press Ctrl+C to copy the address."])
    install:Hide()
end

function ns.TurnIn_ShowInstall()
    if not install then createInstall() end
    install:Show()
    install.box:SetText(NAVEGAO_URL)
    install.box:SetFocus()
    install.box:HighlightText()
end

-- The button's action: the list with Navegao, where to get it without.
function ns.TurnIn_Open()
    if ns.PopupMenu_Hide then ns.PopupMenu_Hide() end
    if not ns.HasNavegao() then return ns.TurnIn_ShowInstall() end
    if not dialog then createDialog() end
    if dialog:IsShown() then
        dialog:Hide()
        return
    end
    dialog.entries = ns.TurnIn_List()
    fill()
    dialog:Show()
end

-- The tooltip of the buttons that open it.
function ns.TurnIn_Tooltip(owner, anchor)
    GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
    GameTooltip:AddLine(L["Turn-in route"], 1, 1, 1)
    GameTooltip:AddLine(L["Pick the quests to turn in and get one route through them all."], 0.5, 0.8, 1, true)
    if not ns.HasNavegao() then GameTooltip:AddLine(L["Needs Navegao!!."], 1, 0.5, 0.25) end
    GameTooltip:Show()
end
