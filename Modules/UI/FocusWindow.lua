local _, ns = ...
local C_QuestLog = ns.QuestLog or C_QuestLog -- never the game's table directly (QuestLogCompat.lua)
local L = ns.L
local T = ns.Theme

-- Focus window: a small floating window for the one quest being focused on (right click on a quest in Tracked Quests,
-- or the Focus button in a quest's details). It shows the quest's status icon ("?" ready to turn in, "..."
-- in progress) and title in its difficulty color, and under it the objectives with their progress
-- ("Boars 0/5"); done ones go grey and struck through. Once every objective is done they are replaced by
-- "Turn in <quest> (<npc>)". The waypoint goes to the step to do next (the nearest objective left, or the
-- turn-in) and moves by itself as objectives are completed. When the quest is turned in (or abandoned) the
-- window stays, saying no quest is focused and how to choose another; its X closes it. It can be dragged
-- ("Focused Quest" title bar; the place is saved; a padlock there locks it in place). Clicking an objective sets the waypoint on it; clicking the
-- rest of the window (or the hint, when no quest is focused) opens the main window on the tracked quests; a
-- right click anywhere on it opens a menu to choose the quest to focus (Auto, or one of the tracked quests by
-- distance; inside a dungeon, only the quests done in it). The button by the padlock does what Auto does: the focus goes back
-- to the nearest tracked quest. In combat the window stops taking the mouse, so clicks reach the world.
-- Under the focused quest, "Also here:" lists the other tracked quests with something to do within a short
-- distance of the step being worked on (the miniboss's quest and the 10 critters beside it), each with all
-- its objectives; clicking one sets the waypoint on it.
local PAD, LINE_H, HEADER_H, ICON = 8, 16, 20, 16
local TITLE_H = 18 -- the title bar
local LOCK_SIZE = 16 -- the padlock in it (and the Auto button beside it)
local BAR_SIDE = 5 + 2 * LOCK_SIZE + 4 -- room the padlock and the Auto button take at the left of the title bar
local TOP = 8 -- where the quest's icon and title start: right at the top, the title bar floats above the window
local ARROW_ROOM = 78 -- the direction arrow and the distance, at the right of the title
local WIDTH_MIN, WIDTH_MAX = 200, 420
local CHECK_W = 16 -- room for the check before a done objective
-- no heavy border: translucent obsidian and a fine brass edge
local BACKDROP = { bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 }
local COLORS = { done = "ff64748b", target = "ffd4af37", todo = "ffe2e8f0", hint = "ff94a3b8" }
-- "Focus window on parchment" (Preferences): a sheet of parchment written in ink, as the main window's side panel,
-- instead of the obsidian. The texts turn to ink, and the difficulty colors are darkened so they still read on
-- the light page. The window is small next to the side panel, so its sheet uses a thinner burnt rim (SHEET_SIZE,
-- vs. the usual 40), and the text sits further in from the edge (PARCHMENT_PAD, PARCHMENT_TOP), clear of that rim:
-- otherwise the ink text would land on the dark burnt texture itself instead of the light page, unreadable.
local INK_SHADE = 0.35 -- a grey/pale difficulty color (trivial quests) still needs to read against the light page
local SHEET_SIZE = 12
local PARCHMENT_PAD, PARCHMENT_TOP = 14, 12
local INK_KINDS = { done = "inkMuted", target = "sienna", todo = "ink", hint = "inkSoft" }
local function onParchment() return ns.char and ns.char.focusParchment and true or false end
-- the margin and top inset in use right now (more of both on parchment; see above)
local function pad() return onParchment() and PARCHMENT_PAD or PAD end
local function topInset() return onParchment() and PARCHMENT_TOP or TOP end
local function lineColor(kind)
    if onParchment() then return T.code(INK_KINDS[kind]):sub(3) end
    return COLORS[kind]
end
-- a difficulty color as it is written on the window
local function inked(r, g, b)
    if onParchment() then return r * INK_SHADE, g * INK_SHADE, b * INK_SHADE end
    return r, g, b
end
local PLUS = "|TInterface\\Buttons\\UI-PlusButton-Up:12:12|t "
local MINUS = "|TInterface\\Buttons\\UI-MinusButton-Up:12:12|t "

local frame, lines = nil, {}
local ready = false   -- the quest log is loaded (see Focus_Init): before, a quest not in it isn't gone yet
local lastSignature   -- what the waypoint was last worked out for
local mouseOn = true  -- false in combat (click-through)
local idle = false    -- no quest focused but the window stays, saying so (the quest was turned in or abandoned)

function ns.Focus_Quest()
    return ns.char and ns.char.focusQuest
end

-- "Quest helpers" off (Preferences, the minimap button or /completao helpers): for those who quest without help and
-- only want the lists of what is left. No focus window, no waypoint, arrow or map pin set on its own, and the
-- target key does no more than the game's own; the main window and its buttons stay as they are.
function ns.HelpersOff()
    return ns.char and ns.char.helpersOff and true or false
end

-- Each helper can also be switched off on its own (Preferences, under "Quest helpers"; all on by default), kept in
-- ns.char.helpersDisabled = { [name] = true }: "focusWindow" (the window; the focus still moves the waypoint),
-- "tomtom" (TomTom's arrow, when TomTom is installed), "gameWaypoint" (the game's own waypoint, when TomTom isn't
-- used) and "mapPin" (the addon's marker on the world map). The waypoint ones apply to every waypoint the addon sets,
-- the ones set by hand too; "Quest helpers" off still turns the focus window and its waypoints off whatever these say.
ns.HELPERS = { "focusWindow", "tomtom", "gameWaypoint", "mapPin" }
function ns.HelperOn(name)
    local off = ns.char and ns.char.helpersDisabled
    return not (off and off[name])
end

local function inCombat()
    if UnitAffectingCombat and UnitAffectingCombat("player") then return true end
    return InCombatLockdown and InCombatLockdown() and true or false
end

-- "Hide the focus window in combat" (Preferences, off unless ticked): between PLAYER_REGEN_DISABLED and _ENABLED the
-- window stays hidden, whatever redraws it meanwhile; leaving combat draws it again. `fighting` follows the events,
-- inCombat() covers a window first drawn during a fight (a /reload in combat).
local fighting = false
local function hiddenForCombat()
    return ns.char and ns.char.focusHideInCombat and (fighting or inCombat()) or false
end

-- The quest as the addon knows it; one only in the game's log (not in the data) gets what the log says.
local function questDef(id)
    local def = ns.FindQuestDef(id)
    if def then return def end
    local q = { id = id, name = C_QuestLog.GetTitleForQuestID(id) or ("Quest " .. id) }
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and info.questID == id then
            q.name, q.level = info.title or q.name, info.level
            break
        end
    end
    return q
end

-- The step to put the waypoint on: the turn-in once the quest is ready, else the nearest objective left
-- that has a spot (the first one when the distance can't be told). nil if none has a spot.
function ns.Focus_PickStep(steps, isReady)
    if isReady then
        local last = #steps
        return ns.CanWaypoint(steps[last].loc) and last or nil
    end
    local best, bestDist
    for i, s in ipairs(steps) do
        if s.kind == "obj" and not s.done and ns.CanWaypoint(s.loc) then
            local d = ns.DistanceTo(s.loc)
            if not best or (d and (not bestDist or d < bestDist)) then best, bestDist = i, d end
        end
    end
    return best
end

-- Click-through in combat: the window, its button and the objectives stop taking the mouse, so clicks reach
-- the game world.
local function applyMouse(combat)
    mouseOn = not combat
    if not frame then return end
    local targets = { frame, frame.close, frame.lock, frame.auto }
    for _, line in ipairs(lines) do targets[#targets + 1] = line.button end
    for _, f in ipairs(targets) do
        f:EnableMouse(mouseOn)
        if combat and GameTooltip:IsOwned(f) then GameTooltip:Hide() end
    end
    if combat then
        frame:StopMovingOrSizing()
        ns.PopupMenu_Hide()
    end
end

local function savePosition()
    local point, _, relPoint, x, y = frame:GetPoint()
    ns.char.focusWindow = { point = point, relPoint = relPoint, x = x, y = y }
end

local function applyPosition()
    if not frame then return end
    local saved = ns.char.focusWindow
    frame:ClearAllPoints()
    if saved then
        frame:SetPoint(saved.point, UIParent, saved.relPoint, saved.x, saved.y)
    else
        frame:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120)
    end
end

-- The padlock's picture says whether the window is locked.
local function updateLock()
    if not (frame and frame.lock) then return end
    local texture = ns.char.focusLocked and "Interface\\Buttons\\LockButton-Locked-Up"
        or "Interface\\Buttons\\LockButton-Unlocked-Up"
    frame.lock:SetNormalTexture(texture)
    frame.lock:SetPushedTexture(texture)
end

-- The background and the colors that go with it (see onParchment).
local function applyStyle()
    if not frame then return end
    local page = onParchment()
    frame.sheet:SetShown(page)
    frame:SetBackdropColor(T.rgba("obsidian", page and 0 or 0.82))
    frame:SetBackdropBorderColor(T.rgba("brass", page and 0 or 0.9))
    -- ink goes without the drop shadow
    local shadow = page and 0 or 1
    frame.title:SetShadowOffset(shadow, -shadow)
    frame.dist:SetShadowOffset(shadow, -shadow)
    frame.dist:SetTextColor(T.rgba(page and "inkSoft" or "muted"))
    if page then frame.arrow:SetVertexColor(T.rgba("sienna")) else frame.arrow:SetVertexColor(1, 0.86, 0.12) end
    for _, line in ipairs(lines) do line.text:SetShadowOffset(shadow, -shadow) end
    -- the icon and the arrow sit clear of the burnt rim too (see pad/topInset)
    frame.icon:ClearAllPoints()
    frame.icon:SetPoint("TOPLEFT", pad(), -topInset())
    frame.arrow:ClearAllPoints()
    frame.arrow:SetPoint("TOPRIGHT", -pad() + 2, -topInset() + 5)
end

function ns.Focus_ApplySettings()
    applyPosition()
    updateLock()
end

-- Preferences: the window on parchment, or on obsidian.
function ns.Focus_SetParchment(on)
    ns.char.focusParchment = on and true or nil
    ns.Focus_Refresh()
end

function ns.Focus_ResetPosition()
    ns.char.focusWindow = nil
    applyPosition()
end

local function create()
    frame = CreateFrame("Frame", "CompletaoFocusFrame", UIParent, "BackdropTemplate")
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetBackdrop(BACKDROP)
    frame:SetBackdropColor(T.rgba("obsidian", 0.82))
    frame:SetBackdropBorderColor(T.rgba("brass", 0.9))
    -- the optional parchment background (see onParchment): its own frame, under everything else, so it can be
    -- shown or hidden without touching the lines and buttons drawn directly on `frame`
    frame.sheet = CreateFrame("Frame", nil, frame)
    frame.sheet:SetAllPoints()
    frame.sheet:SetFrameLevel(frame:GetFrameLevel())
    T.Parchment(frame.sheet, "BACKGROUND", 2, true, SHEET_SIZE)
    frame.sheet:Hide()
    frame:SetMovable(true)
    frame:EnableMouse(true)
    -- the title bar floats above the window: its strip counts as part of it, so it can be dragged by it
    frame:SetHitRectInsets(0, 0, -TITLE_H, 0)
    frame:RegisterForDrag("LeftButton")
    -- a click on the window (not a drag) opens the main window on the tracked quests; dragging also ends in a
    -- mouse-up, so that one doesn't count
    local dragged = false
    frame:SetScript("OnMouseDown", function() dragged = false end)
    frame:SetScript("OnDragStart", function(self)
        dragged = true -- (even locked: trying to drag it isn't a click)
        if not ns.char.focusLocked then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition()
    end)
    frame:SetScript("OnMouseUp", function(_, which)
        if which == "LeftButton" and not dragged then
            ns.PopupMenu_Hide()
            ns.UI_OpenTracked()
            -- with a quest focused, its details are open under the table, as after a click on its row
            local id = ns.Focus_Quest()
            if id then ns.Detail_Show(questDef(id)) end
        elseif which == "RightButton" then
            ns.Focus_ChooseQuest(frame)
        end
    end)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:AddLine(L["Click to open the tracked quests."], 0.5, 0.8, 1)
        GameTooltip:AddLine(L["Right-click to choose the quest to focus."], 0.5, 0.8, 1)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", GameTooltip_Hide)

    -- title bar: what the window is, the padlock, Auto and the close button. It floats above the window and only
    -- shows with the mouse over it (see the fading at the end); the quest is shown straight away.
    frame.bar = frame:CreateTexture(nil, "BACKGROUND")
    frame.bar:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, -1)
    frame.bar:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", 0, -1)
    frame.bar:SetHeight(TITLE_H)
    frame.bar:SetColorTexture(T.rgba("slate", 0.95))
    frame.barText = T.Text(frame, "small", "gold")
    frame.barText:SetPoint("CENTER", frame.bar, "CENTER", 0, 0)
    frame.barText:SetText(L["Focused Quest"])

    frame.icon = frame:CreateTexture(nil, "ARTWORK")
    frame.icon:SetSize(ICON, ICON)
    frame.icon:SetPoint("TOPLEFT", PAD, -TOP)
    frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    frame.title:SetPoint("LEFT", frame.icon, "RIGHT", 4, 0)
    frame.title:SetJustifyH("LEFT")
    frame.title:SetWordWrap(false)

    local close = T.CreateIconButton(frame, "close", TITLE_H - 2, CLOSE or L["Close"])
    close:SetPoint("RIGHT", frame.bar, "RIGHT", -2, 0)
    close:SetScript("OnClick", function() ns.Focus_Clear() end) -- closes the window for good
    frame.close = close

    -- padlock at the top left: locked, the window can't be moved (everything else works as always)
    local lock = CreateFrame("Button", nil, frame)
    lock:SetSize(LOCK_SIZE, LOCK_SIZE)
    lock:SetPoint("LEFT", frame.bar, "LEFT", 4, 0)
    lock:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    lock:SetScript("OnClick", function()
        ns.char.focusLocked = (not ns.char.focusLocked) or nil
        updateLock()
        if GameTooltip:IsOwned(lock) then lock:GetScript("OnEnter")(lock) end
    end)
    lock:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(ns.char.focusLocked and L["Unlock position"] or L["Lock position"], 1, 1, 1)
        GameTooltip:Show()
    end)
    lock:SetScript("OnLeave", GameTooltip_Hide)
    frame.lock = lock
    updateLock()

    -- beside it, Auto: back to the nearest tracked quest, as Auto in the right-click menu
    local auto = CreateFrame("Button", nil, frame)
    auto:SetSize(LOCK_SIZE - 2, LOCK_SIZE - 2)
    auto:SetPoint("LEFT", lock, "RIGHT", 3, 0)
    auto:SetNormalTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
    auto:SetPushedTexture("Interface\\Icons\\INV_Misc_Spyglass_03")
    auto:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    auto:SetScript("OnClick", function()
        ns.PopupMenu_Hide()
        ns.Focus_Auto()
    end)
    auto:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(L["Focus the nearest quest"], 1, 1, 1)
        GameTooltip:Show()
    end)
    auto:SetScript("OnLeave", GameTooltip_Hide)
    frame.auto = auto

    -- and the turn-in route: pick the quests to hand in, Navegao plans the way (TurnInRoute.lua)
    local turnIn = CreateFrame("Button", nil, frame)
    turnIn:SetSize(LOCK_SIZE - 2, LOCK_SIZE - 2)
    turnIn:SetPoint("LEFT", auto, "RIGHT", 3, 0)
    turnIn:SetNormalTexture(ns.ROUTE_ICON)
    turnIn:GetNormalTexture():SetTexCoord(0.08, 0.92, 0.08, 0.92)
    turnIn:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    turnIn:SetScript("OnClick", function() ns.TurnIn_Open() end)
    turnIn:SetScript("OnEnter", function(self) ns.TurnIn_Tooltip(self, "ANCHOR_RIGHT") end)
    turnIn:SetScript("OnLeave", GameTooltip_Hide)
    frame.turnIn = turnIn

    -- the direction to the step the waypoint is on, and how far it is, at the right of the title
    frame.arrow = frame:CreateTexture(nil, "OVERLAY")
    frame.arrow:SetSize(28, 28)
    frame.arrow:SetPoint("TOPRIGHT", -PAD + 2, -TOP + 5)
    frame.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    frame.arrow:SetVertexColor(1, 0.86, 0.12) -- a bright yellow, to see it at a glance
    frame.arrow:Hide()
    frame.dist = T.Text(frame, "data", "muted")
    frame.dist:SetPoint("RIGHT", frame.arrow, "LEFT", -3, 0)
    frame.dist:SetJustifyH("RIGHT")

    -- the title bar fades in with the mouse over the window (or over the bar itself) and out when it leaves; the
    -- arrow turns with the player
    frame.chrome = { frame.bar, frame.barText, close, lock, auto, turnIn }
    local chromeAlpha, sinceArrow = 0, 0
    for _, part in ipairs(frame.chrome) do part:SetAlpha(0) end
    frame:SetScript("OnUpdate", function(self, elapsed)
        local want = (ns.shotsChrome or self:IsMouseOver(TITLE_H + 2, 0, 0, 0)) and 1 or 0
        if chromeAlpha ~= want then
            chromeAlpha = want > chromeAlpha and math.min(want, chromeAlpha + elapsed * 6) or math.max(want, chromeAlpha - elapsed * 3)
            for _, part in ipairs(self.chrome) do part:SetAlpha(chromeAlpha) end
        end
        sinceArrow = sinceArrow + elapsed
        if sinceArrow < 0.05 then return end
        sinceArrow = 0
        ns.Focus_UpdateArrow()
    end)

    applyPosition()
    applyMouse(inCombat())
    frame:Hide()
end

-- The arrow at the right of the title: which way the step the waypoint is on lies from where the player faces, and
-- how far. No arrow where the game doesn't tell the facing (inside instances) or the spot can't be placed.
function ns.Focus_UpdateArrow()
    if not frame then return end
    local loc = frame.targetLoc
    local bearing = loc and ns.BearingTo(loc)
    local facing = GetPlayerFacing and GetPlayerFacing()
    if bearing and facing then
        frame.arrow:SetRotation(bearing - facing)
        frame.arrow:Show()
    else
        frame.arrow:Hide()
    end
    frame.dist:SetText(loc and ns.FormatDistance(ns.DistanceTo(loc)) or "")
end

-- A line of the list (created as needed): a button with the check, the text and the strike-through line over
-- it. Clicking it sets the waypoint on its step (or opens the map on its zone when the spot isn't known).
local function getLine(i)
    local line = lines[i]
    if line then return line end
    line = {}
    local button = CreateFrame("Button", nil, frame)
    button:SetHeight(LINE_H)
    button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    button:EnableMouse(mouseOn)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- the lines cover most of the window: a drag that starts on one moves the window, as on its background
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnDragStart", function() frame:GetScript("OnDragStart")(frame) end)
    button:SetScript("OnDragStop", function() frame:GetScript("OnDragStop")(frame) end)
    button:SetScript("OnClick", function(self, which)
        if which == "RightButton" then ns.Focus_ChooseQuest(frame) return end
        ns.PopupMenu_Hide()
        local step = self.step
        if step and step.toggle then -- "Also here": folds or unfolds the list (remembered)
            ns.char.focusAlsoFolded = (not ns.char.focusAlsoFolded) or nil
            ns.Focus_Refresh()
            return
        end
        if step and step.opens then ns.UI_OpenTracked() return end -- the "no quest focused" hint
        if not (step and step.loc) then return end
        if ns.CanWaypoint(step.loc) then
            ns.GoTo(step.loc, step.label, step.tag)
            ns.Focus_Refresh()
        else
            ns.ShowOnMap(step.loc, step.label)
        end
    end)
    button:SetScript("OnEnter", function(self)
        if not (self.step and self.step.loc) then return end
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        local hint = L["Click to show it on the map."]
        if ns.CanWaypoint(self.step.loc) then
            hint = ns.HasNavegao() and L["Click to navigate there."] or L["Click to set the waypoint."]
        end
        GameTooltip:AddLine(hint, 0.5, 0.8, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    line.button = button
    -- an objective's progress, as a thin translucent bar behind its line (amber; green once done)
    line.fill = button:CreateTexture(nil, "BACKGROUND")
    line.fill:SetHeight(LINE_H - 3)
    line.fill:Hide()
    line.check = button:CreateTexture(nil, "ARTWORK")
    line.check:SetSize(CHECK_W - 4, CHECK_W - 4)
    line.check:SetPoint("LEFT", button, "LEFT", 0, 0)
    line.check:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
    line.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    line.text:SetPoint("LEFT", button, "LEFT", CHECK_W, 0)
    line.text:SetJustifyH("LEFT")
    line.text:SetWordWrap(false)
    line.strike = button:CreateTexture(nil, "OVERLAY")
    line.strike:SetHeight(1)
    line.strike:SetColorTexture(0.5, 0.5, 0.5, 1)
    line.strike:SetPoint("LEFT", line.text, "LEFT", 0, 0)
    lines[i] = line
    return line
end

local function setLine(i, l)
    local line = getLine(i)
    line.button:ClearAllPoints()
    line.button:SetPoint("TOPLEFT", frame, "TOPLEFT", pad(), -(topInset() + HEADER_H + 4 + (i - 1) * LINE_H))
    line.button.step = l
    line.check:SetShown(l.struck)
    -- the "Also here" headers and quest titles start flush left; the objectives leave room for the check
    line.offset = l.flush and 0 or CHECK_W
    line.text:ClearAllPoints()
    line.text:SetPoint("LEFT", line.button, "LEFT", line.offset, 0)
    line.text:SetText(("|c%s%s|r"):format(l.color or lineColor(l.kind), l.text))
    line.strike:SetShown(l.struck)
    line.frac = l.frac
    line.button:Show()
    return line
end

-- The ids of the tracked quests in the log, in log order. Inside a known dungeon or raid only the quests done
-- in it are listed, for autofocus, the menu and "Also here" alike.
local function trackedIds()
    local ids = {}
    local inside = ns.CurrentInstanceEntry()
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and id > 0 and ns.IsQuestTracked(id) and C_QuestLog.IsOnQuest(id)
            and not C_QuestLog.IsQuestFlaggedCompleted(id) and (not inside or ns.QuestDoneInside(id, inside)) then
            ids[#ids + 1] = id
        end
    end
    return ids
end

-- "Also here": the other tracked quests with something to do by the spot `near` (within RELATED_RADIUS yards):
-- an unfinished objective there, or the turn-in when the quest is ready and who takes it is there. Returns a
-- list of { q, steps, indexes = { step indexes } }, in log order: all the quest's objectives (done ones and
-- the ones elsewhere too), or just the turn-in when it is ready. Needs coordinates on both sides, so quests
-- done inside an instance (no coordinates) never match.
-- Wide enough for one area: a kill objective's spot is the middle of where its creatures roam, and a herb of another
-- quest can be 300 yards off it.
local RELATED_RADIUS = 320
local function relatedQuests(focusId, near)
    local out = {}
    if not near then return out end
    for _, id in ipairs(trackedIds()) do
        if id ~= focusId then
            local q = questDef(id)
            local steps = ns.QuestSteps(q)
            local indexes = {}
            local function check(i)
                local d = steps[i].loc and ns.DistanceBetween(near, steps[i].loc)
                if d and d <= RELATED_RADIUS then indexes[#indexes + 1] = i end
            end
            if ns.IsReadyToTurnIn(id) then
                check(#steps)
            else
                for i, s in ipairs(steps) do
                    if s.kind == "obj" and not s.done then check(i) end
                end
                -- the quest is here: it lists all its objectives, the ones elsewhere and the done ones too
                if #indexes > 0 then
                    indexes = {}
                    for i, s in ipairs(steps) do
                        if s.kind == "obj" then indexes[#indexes + 1] = i end
                    end
                end
            end
            if #indexes > 0 then out[#out + 1] = { q = q, steps = steps, indexes = indexes } end
        end
    end
    return out
end

-- Is the player at that spot? ("Also here" says so only then; away from it, "Also there": the quests by the spot
-- of the step being worked on, which may be far from where the player stands.) Unknown distance counts as far.
local relatedSpot, relatedHere -- what the list under the quest was last worked out for, and whether it was "here"
local function isNear(loc)
    local d = loc and ns.DistanceTo(loc)
    return d ~= nil and d <= RELATED_RADIUS
end

local function hexColor(r, g, b)
    return ("ff%02x%02x%02x"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

-- How far along an objective is, 0-1 ("3/7" in its progress; done is all of it), or nil when it doesn't say.
local function progressOf(s)
    if s.done then return 1 end
    local have, need = tostring(s.progress or ""):match("(%d+)%s*/%s*(%d+)")
    have, need = tonumber(have), tonumber(need)
    if have and need and need > 0 then return math.min(1, have / need) end
    return nil
end

-- What the lines say: the objectives, or the turn-in once the quest is ready. Each carries its step, for the
-- click; the one the waypoint is on is in gold. Under them, "Also here:" and the other quests that have
-- something to do by the same spot (`related`, see relatedQuests).
local function buildLines(q, steps, isReady, related, here)
    local out = {}
    local function place(step) return step.loc or (step.area and { area = step.area }) or nil end
    local function canShow(loc) return loc and ns.CanShowMap(loc) and loc or nil end
    local focusTag = ns.FocusTag()
    if isReady then
        local finish = steps[#steps]
        local npc = finish.loc and finish.loc.npc
        local name = ns.QuestTitle(q.id, q.name)
        out[1] = { text = npc and L["Turn in %s (%s)"]:format(name, npc) or L["Turn in %s"]:format(name), kind = "target",
            struck = false, loc = canShow(place(finish)), label = finish.label, tag = q.id .. ":" .. #steps }
    else
        for i, s in ipairs(steps) do
            if s.kind == "obj" then
                local tag = q.id .. ":" .. i
                out[#out + 1] = {
                    text = s.label .. (s.progress and (" " .. s.progress) or ""),
                    kind = s.done and "done" or tag == focusTag and "target" or "todo", struck = s.done and true or false,
                    loc = canShow(place(s)), label = s.label, tag = tag, frac = progressOf(s),
                }
            end
        end
    end
    if related and #related > 0 then
        -- a header that folds the list (remembered); folded, it says how many quests it holds
        local folded = ns.char and ns.char.focusAlsoFolded
        out[#out + 1] = { text = (folded and PLUS or MINUS) .. (here and L["Also here:"] or L["Also there:"])
            .. (folded and (" (" .. #related .. ")") or ""), kind = "hint", struck = false, flush = true, toggle = true }
        for _, e in ipairs(folded and {} or related) do
            local r, g, b = ns.QuestLevelColorRGB(e.q.level or e.q.minLevel)
            out[#out + 1] = { text = ns.QuestPrefix(e.q) .. ns.QuestTitle(e.q.id, e.q.name), kind = "todo", struck = false,
                flush = true, color = hexColor(inked(r, g, b)) }
            for _, i in ipairs(e.indexes) do
                local s = e.steps[i]
                local tag = e.q.id .. ":" .. i
                out[#out + 1] = { text = s.label .. (s.progress and (" " .. s.progress) or ""),
                    kind = s.done and "done" or tag == focusTag and "target" or "todo", struck = s.done and true or false,
                    loc = canShow(place(s)), label = s.label, tag = tag, frac = progressOf(s) }
            end
        end
    end
    return out
end

-- Signature of what the waypoint depends on: which objectives are done, and whether the quest is ready.
local function signatureOf(id, steps, isReady)
    local parts = { id, isReady and "R" or "-" }
    for _, s in ipairs(steps) do parts[#parts + 1] = s.done and "1" or "0" end
    return table.concat(parts)
end

-- Puts the waypoint on the step that comes next; only when it may have changed (an objective done, the quest
-- ready...) or when forced, not as the player moves: the waypoint isn't redone under their feet, and a
-- waypoint they set by hand stays until then.
local function retarget(q, steps, target, force, isReady)
    local signature = signatureOf(q.id, steps, isReady)
    if not force and signature == lastSignature then return end
    lastSignature = signature
    local s = target and steps[target]
    if s and s.loc then ns.SetWaypoint(s.loc, s.label, q.id .. ":" .. target, true) end
end

-- Draws the window: the header (status icon, or none, and the title in a color) and the lines under it.
local function draw(iconKind, title, r, g, b, content)
    if not frame then create() end
    local p, t = pad(), topInset()
    frame.title:ClearAllPoints()
    local indent = 0
    if iconKind then
        indent = ICON + 4
        ns.SetQuestStatusIcon(frame.icon, iconKind)
        frame.title:SetPoint("LEFT", frame.icon, "RIGHT", 4, 0)
    else
        frame.icon:Hide()
        frame.title:SetPoint("LEFT", frame, "TOPLEFT", p, -(t + ICON / 2))
    end
    frame.title:SetText(title)
    frame.title:SetTextColor(inked(r, g, b))

    local width = math.max(indent + frame.title:GetStringWidth() + ARROW_ROOM,
        frame.barText:GetStringWidth() + 2 * math.max(BAR_SIDE, TITLE_H + 6))
    for i, l in ipairs(content) do
        local line = setLine(i, l)
        width = math.max(width, line.offset + line.text:GetStringWidth())
    end
    for i = #content + 1, #lines do lines[i].button:Hide() end
    width = math.max(WIDTH_MIN, math.min(WIDTH_MAX, math.ceil(width) + 2 * p))
    frame:SetSize(width, t + HEADER_H + 4 + #content * LINE_H + p)
    frame.title:SetWidth(width - 2 * p - indent - ARROW_ROOM)
    for i in ipairs(content) do
        local line = lines[i]
        line.button:SetWidth(width - 2 * p)
        line.text:SetWidth(width - 2 * p - line.offset)
        line.strike:SetWidth(math.min(line.text:GetStringWidth(), width - 2 * p - line.offset))
        if line.frac then
            line.fill:ClearAllPoints()
            line.fill:SetPoint("LEFT", line.button, "LEFT", line.offset - 2, 0)
            line.fill:SetWidth(math.max(0.001, (width - 2 * p - line.offset + 2) * line.frac))
            line.fill:SetColorTexture(T.rgba(line.frac >= 1 and "ready" or "active", line.frac >= 1 and 0.16 or 0.3))
            line.fill:SetShown(line.frac > 0)
        else
            line.fill:Hide()
        end
    end
    applyStyle()
    frame:SetShown(not hiddenForCombat())
end

-- Nothing focused: the window says so, and how to choose another quest.
local function drawIdle()
    draw(nil, L["No quest focused"], 0.62, 0.62, 0.62, { { text = L["Click to choose another."], kind = "hint", struck = false, opens = true } })
    frame.targetLoc = nil
    ns.Focus_UpdateArrow()
end

-- Autofocus (Preferences): the focus picks its quest by itself, by how near each tracked quest's next step is
-- (its nearest objective left, or the turn-in once it is ready: the step the waypoint goes to). Only quests
-- whose distance can be told count.
--  * Nothing focused: the tracked quest with the nearest objective or turn-in.
--  * The focused quest is ready to turn in: the tracked quest with the nearest objective or turn-in (its own
--    turn-in too, so it stays when that is the nearest). A quest that was ready when the player focused it by
--    hand is left alone.
--  * The focused quest is still in progress: only a quest just accepted that is a direct turn-in (ready the
--    moment it is taken) and whose turn-in is nearer than what the focused quest needs next takes the focus.
-- Inside a dungeon or raid only its own quests (the ones done inside it) are candidates.
-- Live focus (Preferences) goes further: the focus follows the player to whichever tracked quest's next step is
-- nearest, even in the middle of one (the quests by the same spot stay in sight under "Also here"). So that it
-- doesn't flip between two quests at about the same distance, another quest has to be LIVE_MARGIN yards nearer
-- to take the focus. A quest focused by hand stays until the player gets to it (or it is the nearest anyway), so
-- they can pick one far away and walk there.
-- Looked at when the quest log changes and every few seconds. Closing the window or unfocusing by hand pauses
-- it until the player focuses a quest or switches the setting.
local AUTO_EVERY = 2
local sticky, suspended, picking = {}, false, false
local FRESH_SECONDS = 10 -- how long an accepted quest counts as new (its tracking and state can lag a moment)
local fresh = {}         -- [questId] = GetTime() until which it counts as just accepted
local LIVE_MARGIN = 50
local held               -- the quest focused by hand that live focus leaves be until the player gets to it

-- Every tracked quest in the log, in log order: { id, def, dist, ready }; `dist` (how far its next step is) is
-- nil when it can't be told. Inside a known dungeon or raid only the quests done in it are listed, for
-- autofocus and the menu alike.
local function trackedQuests()
    local list = {}
    for _, id in ipairs(trackedIds()) do
        local q = questDef(id)
        local steps = ns.QuestSteps(q)
        local isReady = ns.IsReadyToTurnIn(id)
        local index = ns.Focus_PickStep(steps, isReady)
        local d = index and ns.DistanceTo(steps[index].loc)
        list[#list + 1] = { id = id, def = q, dist = d, ready = isReady }
    end
    return list
end

-- The tracked quests whose distance can be told.
local function trackedCandidates()
    local list = {}
    for _, e in ipairs(trackedQuests()) do
        if e.dist then list[#list + 1] = e end
    end
    return list
end

-- The nearest of the list.
local function nearest(list)
    local best
    for _, e in ipairs(list) do
        if not best or e.dist < best.dist then best = e end
    end
    return best
end

-- A just accepted quest, tracked and ready to turn in, whose turn-in is nearer than what the focused quest
-- `cur` needs next (or than nothing, if that can't be told): the nearest such one, or nil.
local function freshTurnIn(cur)
    local now, list, best, bestDist = GetTime(), nil, nil, nil
    for id, untilTime in pairs(fresh) do
        if now > untilTime then
            fresh[id] = nil
        elseif id ~= cur and ns.IsQuestTracked(id) and C_QuestLog.IsOnQuest(id) and ns.IsReadyToTurnIn(id) then
            list = list or trackedCandidates()
            local mine, theirs
            for _, e in ipairs(list) do
                if e.id == cur then mine = e.dist elseif e.id == id then theirs = e.dist end
            end
            if theirs and (not mine or theirs < mine) and (not bestDist or theirs < bestDist) then best, bestDist = id, theirs end
        end
    end
    if best then fresh[best] = nil end
    return best
end

-- What live focus would put the focus on now (see above), or nil to leave it as it is.
local function livePick(cur)
    local list = trackedCandidates()
    local best = nearest(list)
    if not best then return nil end
    if not cur then return best.id end
    if not C_QuestLog.IsOnQuest(cur) then return nil end
    if best.id == cur then
        held = nil
        return nil
    end
    local mine
    for _, e in ipairs(list) do
        if e.id == cur then mine = e.dist end
    end
    if held == cur then
        if not (mine and mine <= RELATED_RADIUS) then return nil end
        held = nil
    end
    if not mine or best.dist + LIVE_MARGIN < mine then return best.id end
    return nil
end

-- The quest autofocus would put the focus on now, or nil to leave it as it is.
function ns.Focus_AutoPick()
    local cur = ns.Focus_Quest()
    if ns.char and ns.char.focusLive then return livePick(cur) end
    if cur then
        if not C_QuestLog.IsOnQuest(cur) then return nil end
        if not ns.IsReadyToTurnIn(cur) then return freshTurnIn(cur) end
        if sticky[cur] then return nil end
        local best = nearest(trackedCandidates())
        return best and best.id ~= cur and best.id or nil
    end
    local best = nearest(trackedCandidates())
    return best and best.id
end

-- "Auto" in the menu: the focus goes, once, to the tracked quest nearest to the character (by what each needs
-- next, as autofocus sees it). Done by hand, so autofocus leaves it be; the Autofocus setting isn't touched.
function ns.Focus_Auto()
    local best = nearest(trackedCandidates())
    if not best then
        ns.Print(L["No tracked quest to go to."])
        return false
    end
    return ns.Focus_Set(best.id)
end

-- Right click on the window: a menu with Auto and, under it, the tracked quests by distance (nearest first;
-- the ones whose distance can't be told last), as in the tracker: "[level]" in the difficulty color, with D
-- (dungeon) or + (elite). The focused one is ticked. Picking one focuses it by hand, so autofocus leaves it be.
local MENU_WIDTH = 280
local CHECK = " |TInterface\\Buttons\\UI-CheckBox-Check:14|t"
function ns.Focus_ChooseQuest(anchor)
    local list = trackedQuests()
    for i, e in ipairs(list) do e.order = i end
    table.sort(list, function(a, b)
        if (a.dist ~= nil) ~= (b.dist ~= nil) then return a.dist ~= nil end
        if a.dist and a.dist ~= b.dist then return a.dist < b.dist end
        return a.order < b.order
    end)
    local cur = ns.Focus_Quest()
    local options = { { name = L["Auto"], color = { 1, 0.82, 0 }, auto = true } }
    for _, e in ipairs(list) do
        local q = e.def
        local r, g, b = ns.QuestLevelColorRGB(q.level or q.minLevel)
        options[#options + 1] = {
            name = ns.QuestStatusIconText(ns.IsReadyToTurnIn(e.id) and "ready" or "progress", 14)
                .. ns.QuestPrefix(q) .. ns.QuestTitle(e.id, q.name) .. (e.id == cur and CHECK or ""),
            color = { r, g, b }, id = e.id,
        }
    end
    ns.PopupMenu(anchor, options, function(opt)
        if opt.auto then ns.Focus_Auto() else ns.Focus_Set(opt.id) end
    end, MENU_WIDTH)
end

-- Autofocus or live focus is on.
function ns.Focus_AutoOn()
    return ns.char and (ns.char.focusAuto or ns.char.focusLive) and true or false
end

local function autoFocus()
    if picking or not ready or suspended or not ns.Focus_AutoOn() or ns.HelpersOff() or inCombat() then return false end
    local id = ns.Focus_AutoPick()
    if not id then return false end
    picking = true -- (Focus_Set refreshes, which comes back here)
    local ok = ns.Focus_Set(id, true)
    picking = false
    return ok
end

-- Quest targeting. The game doesn't let addons change the target (TargetUnit is blocked for them, TargetByName is
-- gone), so it is done by a secure button, CompletaoTargetButton, whose macro is kept up to date out of combat:
--  * the NPC who takes a quest that is ready to turn in (the focused one or any tracked one) once the player is
--    within TURNIN_RADIUS yards of him, the nearest first;
--  * then the creatures of the focused quest's unfinished objectives (those to kill, and those that drop the item
--    asked for): the objective the waypoint is on first, then its other objectives, then the objectives of the
--    "Also here" quests.
-- A press of the key (Key Bindings, or Tab itself with the Preferences option, off by default) runs the macro.
-- With a target already, or in combat, it is the normal "target the nearest enemy". Without any quest creature
-- around it falls back on that too, so taking over Tab costs nothing.
local TURNIN_RADIUS = 40
local MACRO_MAX = 1000
local TARGET_BUTTON = "CompletaoTargetButton"
local targetButton, tabBound

-- NPCs who take a ready quest and are close enough to be targeted, nearest first: { name, friendly = true }.
local function turnInTargets(focusId)
    local ids, seen, found = {}, {}, {}
    if focusId then ids[1], seen[focusId] = focusId, true end
    for _, id in ipairs(trackedIds()) do
        if not seen[id] then ids[#ids + 1], seen[id] = id, true end
    end
    for _, id in ipairs(ids) do
        if C_QuestLog.IsOnQuest(id) and ns.IsReadyToTurnIn(id) then
            local steps = ns.QuestSteps(questDef(id))
            local loc = steps[#steps].loc
            local d = loc and loc.npc and ns.DistanceTo(loc)
            if d and d <= TURNIN_RADIUS then found[#found + 1] = { name = loc.npc, dist = d, friendly = true } end
        end
    end
    table.sort(found, function(x, y) return x.dist < y.dist end)
    return found
end

-- The creatures of the focused quest's unfinished objectives (and of the quests that are here too): the ones to
-- kill, and the ones that drop what it asks for.
local function creatureTargets(id)
    local out, seen = {}, {}
    if not (id and C_QuestLog.IsOnQuest(id)) or ns.IsReadyToTurnIn(id) then return out end
    local steps = ns.QuestSteps(questDef(id))
    -- a kill objective names its creature; an item objective, the creatures that drop it (from the data)
    local function add(step)
        if step.kind ~= "obj" or step.done then return end
        for _, name in ipairs(step.creature and { step.creature } or step.mobs or {}) do
            if not seen[name] then
                seen[name] = true
                out[#out + 1] = { name = name }
            end
        end
    end
    local at = ns.Focus_PickStep(steps, false)
    if at then add(steps[at]) end
    for _, s in ipairs(steps) do add(s) end
    for _, e in ipairs(relatedQuests(id, at and steps[at].loc)) do
        for _, i in ipairs(e.indexes) do add(e.steps[i]) end
    end
    return out
end

-- Everything the key would try now, in order: { name, friendly? }.
local function targetList(id)
    local list = turnInTargets(id)
    for _, c in ipairs(creatureTargets(id)) do list[#list + 1] = c end
    return list
end

-- The macro for a list: with a target, or in combat, the normal "target the nearest enemy" and nothing else; with
-- none, each name in turn (the next only while there is still no target; a corpse, or a friend where an enemy is
-- wanted, is let go), then the normal one if nothing was found.
function ns.Focus_TargetMacro(list)
    local out = { "/targetenemy [exists][combat]", "/stopmacro [exists][combat]" }
    local size = #out[1] + #out[2] + 40
    for _, c in ipairs(list) do
        local a = "/targetexact [noexists] " .. c.name
        local b = c.friendly and "/cleartarget [dead]" or "/cleartarget [dead][help]"
        size = size + #a + #b + 2
        if size > MACRO_MAX then break end
        out[#out + 1], out[#out + 2] = a, b
    end
    out[#out + 1] = "/targetenemy [noexists]"
    return table.concat(out, "\n")
end

local function ensureTargetButton()
    if targetButton then return targetButton end
    local ok, button = pcall(CreateFrame, "Button", TARGET_BUTTON, UIParent, "SecureActionButtonTemplate")
    if not ok or not button then return nil end
    targetButton = button
    button:SetAttribute("type", "macro")
    -- on release, whatever the game's key-down setting: a press must run it once
    button:SetAttribute("useOnKeyDown", false)
    button:RegisterForClicks("AnyUp")
    button:SetAttribute("macrotext", ns.Focus_TargetMacro({}))
    return button
end

-- Keeps the macro up to date (and Tab bound to it, or not, as the setting says). Nothing can change in combat:
-- it is done again once it ends.
function ns.Focus_UpdateTargeting()
    if inCombat() then return end
    local button = ensureTargetButton()
    if not button then return end
    local text = ns.Focus_TargetMacro(ready and not ns.HelpersOff() and targetList(ns.Focus_Quest()) or {})
    if button:GetAttribute("macrotext") ~= text then button:SetAttribute("macrotext", text) end
    local wantTab = ns.char and ns.char.tabTarget and true or false
    if wantTab and not tabBound then
        SetOverrideBindingClick(button, false, "TAB", TARGET_BUTTON)
        tabBound = true
    elseif not wantTab and tabBound then
        ClearOverrideBindings(button)
        tabBound = false
    end
end

-- "/completao target": says what the key would do now.
function ns.Focus_TargetReport()
    local function say(...) ns.Print("[target] " .. table.concat({ ... }, " ")) end
    local id = ns.Focus_Quest()
    say("Tab option:", tostring(ns.char.tabTarget), "| Tab bound:", tostring(tabBound), "| log loaded:", tostring(ready),
        "| combat:", tostring(inCombat()), "| focused quest:", tostring(id))
    local list = targetList(id)
    local names = {}
    for i, c in ipairs(list) do names[i] = c.name end
    say("candidates:", #names > 0 and table.concat(names, ", ") or "(none: no creature known for the unfinished objectives, nobody to turn in to nearby)")
    ns.Focus_UpdateTargeting()
    say("macro:", targetButton and tostring(targetButton:GetAttribute("macrotext")):gsub("\n", " / ") or "(no button yet)")
end

-- "/completao here": why each quest does or doesn't join the focused one under "Also here".
function ns.Focus_HereReport()
    local function say(...) ns.Print("[here] " .. table.concat({ ... }, " ")) end
    local id = ns.Focus_Quest()
    local steps = id and ns.QuestSteps(questDef(id))
    local target = steps and ns.Focus_PickStep(steps, ns.IsReadyToTurnIn(id))
    local spot = target and steps[target].loc
    say("focused quest:", tostring(id), "| step:", tostring(target), "| spot:", spot and "yes" or "none",
        "| own tracking:", tostring(ns.UsesOwnTracking()), "| player map:", tostring(C_Map.GetBestMapForUnit("player")))
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        local qid = info and not info.isHeader and info.questID
        if qid and qid > 0 then
            local mine = questDef(qid)
            local list = ns.QuestSteps(mine)
            local objs, located, dists = 0, 0, {}
            for _, s in ipairs(list) do
                if s.kind == "obj" and not s.done then
                    objs = objs + 1
                    if s.loc then
                        located = located + 1
                        local d = spot and ns.DistanceBetween(spot, s.loc)
                        dists[#dists + 1] = d and math.floor(d) or "?"
                    end
                end
            end
            say(qid, mine.name or "?", "| tracked:", tostring(ns.IsQuestTracked(qid)), "| ready:", tostring(ns.IsReadyToTurnIn(qid)),
                "| open objectives:", objs, "| with a spot:", located, "| yards:", #dists > 0 and table.concat(dists, ",") or "-")
        end
    end
end

-- Preferences: the setting was switched.
function ns.Focus_SetAuto(on)
    ns.char.focusAuto = on and true or nil
    suspended = false
    ns.Focus_Refresh()
end

function ns.Focus_SetLive(on)
    ns.char.focusLive = on and true or nil
    suspended = false
    held = nil
    ns.Focus_Refresh()
end

-- Turns the quest helpers on or off. Off, the window and the addon's waypoint go away at once; the focused quest is
-- kept, so turning them on again brings it back as it was.
function ns.Focus_SetHelpers(on)
    ns.char.helpersOff = (not on) or nil
    lastSignature = nil
    if not on then ns.ClearWaypoint() end
    ns.Focus_Refresh(true)
    ns.Focus_UpdateTargeting()
end

-- Switches one helper (ns.HELPERS) on or off. The waypoint is set again at once with what is left on.
function ns.Focus_SetHelper(name, on)
    local off = ns.char.helpersDisabled or {}
    off[name] = (not on) or nil
    ns.char.helpersDisabled = next(off) and off or nil
    lastSignature = nil
    ns.ClearWaypoint()
    ns.Focus_Refresh(true)
end

function ns.Focus_ToggleHelpers()
    local on = ns.HelpersOff()
    ns.Focus_SetHelpers(on)
    ns.Print(on and L["Quest helpers on."] or L["Quest helpers off: no focus window, waypoints or map markers."])
end

function ns.Focus_SetHideInCombat(on)
    ns.char.focusHideInCombat = on or nil
    ns.Focus_Refresh()
end

function ns.Focus_Refresh(force)
    relatedSpot = nil
    if ns.HelpersOff() then
        if frame then frame:Hide() end
        return
    end
    if autoFocus() then return end
    local id = ns.Focus_Quest()
    if not id then
        -- nothing focused: the message stays up (after a turn-in, or with autofocus on and nothing it can pick,
        -- like quests with no known spot) for the player to click and choose
        local autoWaiting = ready and not suspended and ns.Focus_AutoOn()
        if (idle or autoWaiting) and ns.HelperOn("focusWindow") then drawIdle() elseif frame then frame:Hide() end
        return
    end
    if C_QuestLog.IsQuestFlaggedCompleted(id) then
        ns.Focus_Clear(true) -- turned in
        return
    end
    if not C_QuestLog.IsOnQuest(id) then
        -- abandoned, or the log isn't loaded yet
        if ready then ns.Focus_Clear(true) elseif frame then frame:Hide() end
        return
    end

    local q = questDef(id)
    local steps = ns.QuestSteps(q)
    local isReady = ns.IsReadyToTurnIn(id)
    local target = ns.Focus_PickStep(steps, isReady)
    retarget(q, steps, target, force, isReady)
    -- the window switched off on its own: the focus still moves the waypoint
    if not ns.HelperOn("focusWindow") then
        if frame then frame:Hide() end
        return
    end
    local r, g, b = ns.QuestLevelColorRGB(q.level or q.minLevel)
    local spot = target and steps[target].loc
    local related = relatedQuests(id, spot)
    relatedSpot, relatedHere = #related > 0 and spot or nil, isNear(spot)
    draw(isReady and "ready" or "progress", ns.QuestPrefix(q) .. ns.QuestTitle(id, q.name), r, g, b,
        buildLines(q, steps, isReady, related, relatedHere))
    frame.targetLoc = spot
    ns.Focus_UpdateArrow()
end

-- "Focusing here sets Blizzard's tracker" (Preferences, on unless switched off): a quest focused here, by the
-- player or by autofocus, becomes the game's super tracked quest too. Called with the focus already changed
-- here, so the game's change event finds the same quest focused (Focus_FollowBlizzard) and goes no further.
local function tellBlizzard(id)
    if ns.char.setBlizzardFocus == false then return end
    if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID) then return end
    if C_SuperTrack.GetSuperTrackedQuestID and C_SuperTrack.GetSuperTrackedQuestID() == id then return end
    C_SuperTrack.SetSuperTrackedQuestID(id)
end

-- `auto`: chosen by autofocus rather than by the player.
function ns.Focus_Set(id, auto)
    if not (id and C_QuestLog.IsOnQuest(id)) then return false end
    if ns.HelpersOff() then
        if not auto then ns.Print(L["Quest helpers are off: turn them on in the preferences to focus a quest."]) end
        return false
    end
    ns.char.focusQuest = id
    tellBlizzard(id)
    lastSignature = nil
    idle = false
    sticky = {}
    if not auto then
        suspended = false
        sticky[id] = ns.IsReadyToTurnIn(id) or nil
        held = id
    end
    ns.Focus_Refresh(true)
    if ns.Search_Redraw then ns.Search_Redraw() end -- the table's focus mark
    return true
end

-- Stops the focus. The window goes away, unless `keep` (the quest is gone, turned in or abandoned): then it
-- stays, saying there is no quest focused (or autofocus picks the next one).
function ns.Focus_Clear(keep)
    ns.char.focusQuest = nil
    lastSignature = nil
    sticky = {}
    held = nil
    idle = keep and true or false
    suspended = not keep
    ns.Focus_Refresh()
    if ns.Search_Redraw then ns.Search_Redraw() end
end

function ns.Focus_Toggle(id)
    if ns.Focus_Quest() == id then
        ns.Focus_Clear()
    else
        ns.Focus_Set(id)
    end
end

-- "Follow Blizzard's tracker" (Preferences, on unless switched off): focusing a quest in Blizzard's tracker or
-- quest log (the game's super tracked quest) focuses it here too, by hand, so autofocus leaves it be. The
-- other way is tellBlizzard. Nothing happens before the quest log is loaded (the game restores its own choice
-- while logging in) nor when the game clears its choice.
function ns.Focus_FollowBlizzard()
    if not ready or ns.HelpersOff() or (ns.char and ns.char.followBlizzardFocus == false) then return end
    if not (C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID) then return end
    local id = C_SuperTrack.GetSuperTrackedQuestID()
    if not id or id == 0 or id == ns.Focus_Quest() then return end
    ns.Focus_Set(id)
end

-- Events: entering the game (the quest being focused on comes back once the log is loaded), combat, and the
-- autofocus's clock.
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(events.RegisterEvent, events, "PLAYER_REGEN_DISABLED")
pcall(events.RegisterEvent, events, "PLAYER_REGEN_ENABLED")
pcall(events.RegisterEvent, events, "QUEST_ACCEPTED")
pcall(events.RegisterEvent, events, "SUPER_TRACKING_CHANGED")
events:SetScript("OnEvent", function(_, event, arg1, arg2)
    if event == "PLAYER_REGEN_DISABLED" then
        fighting = true
        applyMouse(true)
        if frame and hiddenForCombat() then frame:Hide() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        fighting = false
        applyMouse(false)
        ns.Focus_UpdateTargeting()
        if ns.char and ns.char.focusHideInCombat then ns.Focus_Refresh() end
    elseif event == "SUPER_TRACKING_CHANGED" then
        ns.Focus_FollowBlizzard()
    elseif event == "QUEST_ACCEPTED" then
        -- (log index, quest id) in this client's payload; just the id in others. The main refresh (Completao.lua)
        -- comes a moment after the event, and finds it marked
        local id = arg2 or arg1
        if id then fresh[id] = GetTime() + FRESH_SECONDS end
    else
        lastSignature = nil
        ns.Focus_Refresh(true)
        C_Timer.After(3, function()
            ready = true
            ns.Focus_Refresh()
        end)
    end
end)
local sinceAuto = 0
events:SetScript("OnUpdate", function(_, elapsed)
    sinceAuto = sinceAuto + elapsed
    if sinceAuto < AUTO_EVERY then return end
    sinceAuto = 0
    if ns.Focus_AutoOn() then autoFocus() end
    -- "Also here" turns into "Also there" (and back) as the player walks off from, or to, the spot
    if relatedSpot and frame and frame:IsShown() and isNear(relatedSpot) ~= relatedHere then ns.Focus_Refresh() end
    ns.Focus_UpdateTargeting()
end)
