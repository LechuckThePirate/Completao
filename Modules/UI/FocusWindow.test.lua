dofile("setupTests.lua")

describe("FocusWindow", function()
    local ns, frame
    local boars = { name = "Boars", area = 12, x = 10, y = 11 }
    local wolves = { name = "Wolves", area = 12, x = 60, y = 61 }

    -- lines of the window that are showing, in order (color codes and all)
    local function isLine(button)
        return button and button._parent == frame and button._kind == "Button" and button ~= frame.close
    end
    local function shownTexts()
        local out = {}
        for _, f in ipairs(WowMock.frames) do
            if f._kind == "FontString" and isLine(f._parent) and f:IsVisible() then out[#out + 1] = f._text end
        end
        return out
    end
    -- the clickable line showing that text
    local function lineWith(text)
        return WowMock.Find(function(f) return isLine(f) and f:IsVisible() and f.step and f.step.text:find(text, 1, true) end)
    end

    local function objectives(boarsDone, wolvesDone)
        WowMock.objectives[999001] = {
            { text = "Boars: " .. (boarsDone and 5 or 0) .. "/5", finished = boarsDone, numFulfilled = boarsDone and 5 or 0, numRequired = 5 },
            { text = "Wolves: " .. (wolvesDone and 3 or 1) .. "/3", finished = wolvesDone, numFulfilled = wolvesDone and 3 or 1, numRequired = 3 },
        }
    end

    before_each(function()
        WowMock.Reset()
        WowMock.inCombat = false
        WowMock.maps[1429] = { name = "Area12", mapType = Enum.UIMapType.Zone }
        ns = LoadAddon()
        ns.RegisterEntry({ id = "z", name = "Zone", category = "zones" })
        ns.AddQuests("z", { { id = 999001, name = "Pest Control", level = 20,
            start = { npc = "Giver", area = 12, x = 5, y = 5 }, finish = { npc = "Farmer Bob", area = 12, x = 20, y = 21 },
            steps = { boars, wolves } },
            { id = 999002, name = "Cave", level = 20, steps = { { name = "Find the cave", area = 12 } } },
            { id = 999003, name = "Fox Hunt", level = 20, finish = { npc = "Hunter Ann", area = 12, x = 31, y = 32 },
                steps = { { name = "Foxes", area = 12, x = 30, y = 31 } } },
            { id = 999004, name = "Owl Watch", level = 20, finish = { npc = "Watcher Bo", area = 12, x = 81, y = 82 },
                steps = { { name = "Owls", area = 12, x = 80, y = 81 } } } })
        WowMock.titles[999001] = "Pest Control"
        WowMock.onQuest[999001] = true
        objectives(false, false)
        -- the player stands by the wolves: they are the nearest
        ns.DistanceTo = function(loc) return loc.x == wolves.x and 10 or 200 end
        WowMock.chatted = nil
        ns.Print = function() WowMock.chatted = true end
        StartAddon(ns, nil, {})
        frame = nil
    end)

    local function focus()
        assert.is_true(ns.Focus_Set(999001))
        frame = CompletaoFocusFrame
    end

    it("only quests in the log can be focused on", function()
        WowMock.onQuest[999001] = nil
        assert.is_false(ns.Focus_Set(999001))
        assert.is_nil(ns.Focus_Quest())
        assert.is_nil(CompletaoFocusFrame)
    end)

    it("its title bar shows only with the mouse over the window, and the quest starts right at the top", function()
        focus()
        local tick = function() for _ = 1, 30 do frame._scripts.OnUpdate(frame, 0.05) end end
        tick()
        assert.are.equal(0, frame.barText:GetAlpha())
        assert.are.equal(0, frame.close:GetAlpha())
        frame._mouseOver = true
        tick()
        assert.are.equal(1, frame.barText:GetAlpha())
        assert.are.equal(1, frame.lock:GetAlpha())
        frame._mouseOver = false
        tick()
        assert.are.equal(0, frame.bar:GetAlpha())
    end)

    it("a thin bar behind each objective shows how far along it is", function()
        focus()
        local button = lineWith("Wolves 1/3")
        local fill = WowMock.Find(function(f) return f._kind == "Texture" and f._parent == button and f._h == 16 - 3 end)
        assert.is_true(fill:IsShown())
        local width = fill:GetWidth() -- a third of the line
        assert.are.equal(0.3, fill._set.SetColorTexture[4]) -- amber, translucent
        objectives(false, true) -- wolves done: the bar fills, in a faint green
        FireEvent("QUEST_LOG_UPDATE")
        assert.is_true(fill:GetWidth() > width * 2.5)
        assert.are.equal(0.16, fill._set.SetColorTexture[4])
        local boarFill = WowMock.Find(function(f) return f._kind == "Texture" and f._parent == lineWith("Boars 0/5") and f._h == 16 - 3 end)
        assert.is_false(boarFill:IsShown()) -- nothing done yet: no bar
    end)

    it("an arrow at the right of the title points to the waypoint's step, while the game tells the facing", function()
        focus()
        assert.is_false(frame.arrow:IsShown()) -- the mock gives no position: no arrow
        ns.BearingTo = function() return 1.0 end
        _G.GetPlayerFacing = function() return 0.25 end
        ns.Focus_UpdateArrow()
        assert.is_true(frame.arrow:IsShown())
        assert.near(0.75, frame.arrow._set.SetRotation[1], 1e-9)
        _G.GetPlayerFacing = function() return nil end -- inside an instance
        ns.Focus_UpdateArrow()
        assert.is_false(frame.arrow:IsShown())
        _G.GetPlayerFacing = nil
    end)

    it("shows the title in its difficulty color, the status icon and the objectives with their progress", function()
        focus()
        assert.is_true(frame:IsShown())
        assert.matches("Pest Control", frame.title._text)
        assert.are.same({ ns.QuestLevelColorRGB(20) }, { frame.title:GetTextColor() })
        assert.matches("IncompleteQuestIcon", frame.icon._set.SetTexture[1])
        local texts = shownTexts()
        assert.are.equal(2, #texts)
        assert.matches("Boars 0/5", texts[1])
        assert.matches("Wolves 1/3", texts[2])
    end)

    it("has a title bar saying what it is", function()
        focus()
        assert.are.equal("Focused Quest", frame.barText._text)
        assert.is_true(frame.barText:IsVisible())
    end)

    it("clicking an objective puts the waypoint on it, and the gold follows", function()
        focus()
        assert.are.equal("999001:3", ns.FocusTag()) -- the nearest: the wolves
        lineWith("Boars"):Click()
        assert.are.equal("999001:2", ns.FocusTag())
        assert.near(0.1, WowMock.userWaypoint.x, 1e-9)
        assert.is_true(WowMock.chatted) -- a click of the player's says so, unlike the automatic one
        assert.matches("d4af37", shownTexts()[1])
        assert.matches("e2e8f0", shownTexts()[2])
    end)

    it("a click on the window opens the main window on the tracked quests, with the focused quest's details open", function()
        focus()
        assert.is_nil(ns.UI)
        frame._scripts.OnMouseDown(frame, "LeftButton")
        frame._scripts.OnMouseUp(frame, "RightButton") -- only the normal click
        assert.is_nil(ns.UI)
        frame._scripts.OnMouseUp(frame, "LeftButton")
        assert.is_true(ns.UI:IsShown())
        assert.are.equal("tracked", ns.Search_Mode())
        assert.are.equal(ns.Focus_Quest(), ns.Detail_Current().id)
    end)

    it("with no quest focused a click opens the tracked quests with no details", function()
        focus()
        WowMock.onQuest[999001] = nil
        FireEvent("QUEST_REMOVED", 999001)
        assert.is_nil(ns.Focus_Quest())
        frame._scripts.OnMouseDown(frame, "LeftButton")
        frame._scripts.OnMouseUp(frame, "LeftButton")
        assert.are.equal("tracked", ns.Search_Mode())
        assert.is_nil(ns.Detail_Current())
    end)

    it("the mouse-up that ends a drag doesn't open it", function()
        focus()
        frame._scripts.OnMouseDown(frame, "LeftButton")
        frame._scripts.OnDragStart(frame)
        frame._scripts.OnDragStop(frame)
        frame._scripts.OnMouseUp(frame, "LeftButton")
        assert.is_nil(ns.UI)
        frame._scripts.OnMouseDown(frame, "LeftButton") -- and the next plain click does
        frame._scripts.OnMouseUp(frame, "LeftButton")
        assert.is_true(ns.UI:IsShown())
    end)

    it("it can be dragged by an objective's line and by the strip of its floating title bar", function()
        focus()
        -- the title bar sits above the window: that strip is part of the window for the mouse
        assert.are.same({ 0, 0, -18, 0 }, frame._set.SetHitRectInsets)
        local started, stopped = 0, 0
        frame.StartMoving = function() started = started + 1 end
        frame.StopMovingOrSizing = function() stopped = stopped + 1 end
        local line = lineWith("Boars")
        assert.is_not_nil(line._scripts.OnDragStart)
        line._scripts.OnDragStart(line)
        line._scripts.OnDragStop(line)
        assert.are.equal(1, started)
        assert.are.equal(1, stopped)
        assert.is_not_nil(ns.char.focusWindow) -- its place is saved
        assert.is_nil(ns.UI) -- and the drag was no click: the main window stays closed
        ns.char.focusLocked = true -- locked: no moving
        line._scripts.OnDragStart(line)
        assert.are.equal(1, started)
    end)

    it("an objective only sets its waypoint, it doesn't open the main window", function()
        focus()
        lineWith("Boars"):Click()
        assert.is_nil(ns.UI)
        assert.are.equal("999001:2", ns.FocusTag())
    end)

    it("clicking the turn-in puts the waypoint on who takes it", function()
        focus()
        WowMock.readyForTurnIn[999001] = true
        FireEvent("QUEST_LOG_UPDATE")
        lineWith("Turn in"):Click()
        assert.near(0.2, WowMock.userWaypoint.x, 1e-9)
    end)

    it("an objective with only a zone opens the map on it", function()
        local opened
        ns.ShowOnMap = function(loc) opened = loc end
        WowMock.onQuest[999002] = true
        assert.is_true(ns.Focus_Set(999002))
        frame = CompletaoFocusFrame
        lineWith("Find the cave"):Click()
        assert.are.equal(12, opened.area)
    end)

    it("puts the waypoint on the nearest objective, quietly, and marks it in gold", function()
        focus()
        assert.are.equal(1429, WowMock.userWaypoint.mapID)
        assert.near(0.6, WowMock.userWaypoint.x, 1e-9)
        assert.are.equal("999001:3", ns.FocusTag())
        assert.is_nil(WowMock.chatted)
        assert.matches("d4af37", shownTexts()[2])
        assert.matches("e2e8f0", shownTexts()[1])
    end)

    it("a done objective goes grey and struck through, and the waypoint moves to the one left", function()
        -- the lines drawn over the text (1 px tall; the progress bars behind them are plain color too)
        local function strikes()
            return #WowMock.FindAll(function(f)
                return f._kind == "Texture" and isLine(f._parent) and f._set.SetColorTexture ~= nil and f._h == 1 and f:IsVisible()
            end)
        end
        focus()
        assert.are.equal(0, strikes())
        objectives(false, true)
        FireEvent("QUEST_LOG_UPDATE")
        local texts = shownTexts()
        assert.matches("64748b", texts[2])
        assert.matches("Wolves 3/3", texts[2])
        assert.are.equal(1, strikes())
        assert.are.equal("999001:2", ns.FocusTag())
        assert.near(0.1, WowMock.userWaypoint.x, 1e-9)
    end)

    it("the waypoint isn't redone while nothing changes (the player's own one stays)", function()
        focus()
        WowMock.userWaypoint = nil
        ns.DistanceTo = function(loc) return loc.x == boars.x and 10 or 200 end -- the player moved
        FireEvent("QUEST_LOG_UPDATE")
        assert.is_nil(WowMock.userWaypoint)
    end)

    it("with every objective done, the turn-in replaces them, with the waypoint on the one who takes it", function()
        focus()
        objectives(true, true)
        WowMock.readyForTurnIn[999001] = true
        FireEvent("QUEST_LOG_UPDATE")
        local texts = shownTexts()
        assert.are.equal(1, #texts)
        assert.matches("Turn in Pest Control %(Farmer Bob%)", texts[1])
        assert.matches("ActiveQuestIcon", frame.icon._set.SetTexture[1])
        assert.are.equal("999001:4", ns.FocusTag())
        assert.near(0.2, WowMock.userWaypoint.x, 1e-9)
    end)

    it("a quest with no objectives (deliver, speak to) shows the turn-in, with the waypoint on who takes it", function()
        ns.AddQuests("z", { { id = 999005, name = "Letter", level = 10,
            finish = { npc = "Mennet Carkad", area = 12, x = 40, y = 41 } } })
        WowMock.onQuest[999005] = true
        WowMock.objectives[999005] = {}
        assert.is_true(ns.Focus_Set(999005))
        frame = CompletaoFocusFrame
        local texts = shownTexts()
        assert.are.equal(1, #texts)
        assert.matches("Turn in Letter %(Mennet Carkad%)", texts[1])
        assert.matches("ActiveQuestIcon", frame.icon._set.SetTexture[1])
        assert.near(0.4, WowMock.userWaypoint.x, 1e-9)
    end)

    it("turning the quest in forgets the focus, and the window says no quest is focused", function()
        focus()
        WowMock.onQuest[999001], WowMock.done[999001] = nil, true
        FireEvent("QUEST_TURNED_IN", 999001)
        assert.is_nil(ns.Focus_Quest())
        assert.is_true(frame:IsShown())
        assert.are.equal("No quest focused", frame.title._text)
        assert.is_false(frame.icon:IsShown())
        local texts = shownTexts()
        assert.are.equal(1, #texts)
        assert.matches("Click to choose another", texts[1])
    end)

    it("abandoning it does the same", function()
        focus()
        WowMock.onQuest[999001] = nil
        FireEvent("QUEST_REMOVED", 999001)
        assert.is_nil(ns.Focus_Quest())
        assert.is_true(frame:IsShown())
        assert.are.equal("No quest focused", frame.title._text)
    end)

    it("the message window opens the tracked quests on a click, and a new focus takes its place", function()
        focus()
        WowMock.onQuest[999001], WowMock.done[999001] = nil, true
        FireEvent("QUEST_TURNED_IN", 999001)
        frame._scripts.OnMouseUp(frame, "LeftButton")
        assert.are.equal("tracked", ns.Search_Mode())
        ns.UI_SetSearchMode(true, "log")
        lineWith("Click to choose"):Click() -- and so does its hint
        assert.are.equal("tracked", ns.Search_Mode())
        assert.is_false(ns.Focus_Set(999002)) -- not in the log
        WowMock.onQuest[999002] = true
        assert.is_true(ns.Focus_Set(999002))
        assert.matches("Cave", frame.title._text)
        assert.is_true(frame.icon:IsShown())
        assert.matches("Find the cave", shownTexts()[1])
    end)

    it("the close button closes the window and stops the focus", function()
        focus()
        frame.close:Click()
        assert.is_false(frame:IsShown())
        assert.is_nil(ns.Focus_Quest())
        FireEvent("QUEST_LOG_UPDATE")
        assert.is_false(frame:IsShown())
    end)

    it("the X also closes the message window, and unfocusing by hand doesn't leave one", function()
        focus()
        ns.Focus_Toggle(999001) -- from the tracked list
        assert.is_false(frame:IsShown())
        focus()
        WowMock.done[999001], WowMock.onQuest[999001] = true, nil
        FireEvent("QUEST_TURNED_IN", 999001)
        assert.is_true(frame:IsShown())
        frame.close:Click()
        assert.is_false(frame:IsShown())
        FireEvent("QUEST_LOG_UPDATE")
        assert.is_false(frame:IsShown())
    end)

    it("can be dragged, and its place is saved", function()
        focus()
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 30, -40)
        frame._scripts.OnDragStop(frame)
        assert.are.same({ point = "TOPLEFT", relPoint = "TOPLEFT", x = 30, y = -40 }, ns.char.focusWindow)
        ns.Focus_ResetPosition()
        assert.is_nil(ns.char.focusWindow)
    end)

    describe("the parchment background (Preferences)", function()
        it("is off by default: obsidian, with the usual difficulty color", function()
            focus()
            assert.is_false(frame.sheet:IsShown())
            local r, g, b = ns.QuestLevelColorRGB(999001 and 20)
            assert.are.same({ r, g, b }, { frame.title:GetTextColor() })
            assert.are.equal(1, frame.title._set.SetShadowOffset[1]) -- a drop shadow on obsidian
        end)

        it("on, shows the sheet and darkens the difficulty color and the lines to read as ink", function()
            focus()
            ns.Focus_SetParchment(true)
            assert.is_true(ns.char.focusParchment)
            assert.is_true(frame.sheet:IsShown())
            assert.are.equal(0, frame.title._set.SetShadowOffset[1]) -- ink has no drop shadow
            local r, g, b = ns.QuestLevelColorRGB(20)
            assert.are.same({ r * 0.35, g * 0.35, b * 0.35 }, { frame.title:GetTextColor() })
            assert.are.equal(0, frame._set.SetBackdropColor[4]) -- the obsidian panel is hidden behind the sheet
        end)

        it("switching it off puts the window back on obsidian", function()
            focus()
            ns.Focus_SetParchment(true)
            ns.Focus_SetParchment(false)
            assert.is_nil(ns.char.focusParchment)
            assert.is_false(frame.sheet:IsShown())
            assert.are.equal(1, frame.title._set.SetShadowOffset[1])
        end)
    end)

    describe("the padlock", function()
        local function moved()
            local started = false
            frame.StartMoving = function() started = true end
            frame._scripts.OnMouseDown(frame, "LeftButton")
            frame._scripts.OnDragStart(frame)
            frame._scripts.OnDragStop(frame)
            frame._scripts.OnMouseUp(frame, "LeftButton")
            return started
        end

        it("starts unlocked, and locks the window in place", function()
            focus()
            assert.matches("Unlocked", frame.lock._set.SetNormalTexture[1])
            assert.is_true(moved())
            frame.lock:Click()
            assert.is_true(ns.char.focusLocked)
            assert.matches("Locked", frame.lock._set.SetNormalTexture[1])
            assert.is_false(moved())
            frame.lock:Click()
            assert.is_nil(ns.char.focusLocked)
            assert.matches("Unlocked", frame.lock._set.SetNormalTexture[1])
            assert.is_true(moved())
        end)

        it("everything else works locked: a click opens the tracked quests, an objective sets its waypoint", function()
            focus()
            frame.lock:Click()
            moved() -- a failed drag isn't a click
            assert.is_nil(ns.UI)
            frame._scripts.OnMouseDown(frame, "LeftButton")
            frame._scripts.OnMouseUp(frame, "LeftButton")
            assert.is_true(ns.UI:IsShown())
            lineWith("Boars"):Click()
            assert.are.equal("999001:2", ns.FocusTag())
            frame.close:Click()
            assert.is_false(frame:IsShown())
        end)

        it("is remembered, and is click-through in combat like the rest", function()
            ns.char.focusLocked = true
            focus()
            assert.matches("Locked", frame.lock._set.SetNormalTexture[1])
            FireEvent("PLAYER_REGEN_DISABLED")
            assert.is_false(frame.lock:IsMouseEnabled())
            FireEvent("PLAYER_REGEN_ENABLED")
            assert.is_true(frame.lock:IsMouseEnabled())
        end)
    end)

    it("with Navegao!!, clicking an objective plans a route there instead of a waypoint", function()
        local calls = {}
        _G.NavegaoAPI = { NavigateTo = function(_, _, _, title) calls[#calls + 1] = title return true end }
        focus()
        WowMock.userWaypoint = nil
        local wolvesLine = lineWith("Wolves")
        wolvesLine._scripts.OnClick(wolvesLine, "LeftButton")
        _G.NavegaoAPI = nil
        assert.are.equal(1, #calls)
        assert.matches("Wolves", calls[1], 1, true)
        assert.is_nil(WowMock.userWaypoint)
    end)

    it("takes the mouse only out of combat", function()
        focus()
        assert.is_true(frame:IsMouseEnabled())
        FireEvent("PLAYER_REGEN_DISABLED")
        assert.is_false(frame:IsMouseEnabled())
        assert.is_false(frame.close:IsMouseEnabled())
        assert.is_false(lineWith("Boars"):IsMouseEnabled()) -- the objectives too: clicks go through
        FireEvent("PLAYER_REGEN_ENABLED")
        assert.is_true(frame:IsMouseEnabled())
        assert.is_true(frame.close:IsMouseEnabled())
        assert.is_true(lineWith("Boars"):IsMouseEnabled())
    end)

    it("objectives that appear during combat are click-through too", function()
        focus()
        FireEvent("PLAYER_REGEN_DISABLED")
        WowMock.objectives[999001][3] = { text = "Bears: 0/2", finished = false, numFulfilled = 0, numRequired = 2 }
        FireEvent("QUEST_LOG_UPDATE")
        local bears = lineWith("Bears")
        assert.is_not_nil(bears)
        assert.is_false(bears:IsMouseEnabled())
    end)

    describe("hide in combat (off by default)", function()
        it("off, the window stays up in combat", function()
            focus()
            FireEvent("PLAYER_REGEN_DISABLED")
            assert.is_true(frame:IsShown())
        end)

        it("on, it hides as combat starts, stays hidden whatever redraws it, and comes back after", function()
            focus()
            ns.Focus_SetHideInCombat(true)
            assert.is_true(frame:IsShown())
            WowMock.inCombat = true
            FireEvent("PLAYER_REGEN_DISABLED")
            assert.is_false(frame:IsShown())
            objectives(true, false)
            FireEvent("QUEST_LOG_UPDATE")
            ns.Focus_Refresh(true)
            assert.is_false(frame:IsShown())
            WowMock.inCombat = false
            FireEvent("PLAYER_REGEN_ENABLED")
            assert.is_true(frame:IsShown())
            assert.are.equal(999001, ns.Focus_Quest())
        end)

        it("ticked or unticked during a fight, it applies at once", function()
            focus()
            WowMock.inCombat = true
            FireEvent("PLAYER_REGEN_DISABLED")
            ns.Focus_SetHideInCombat(true)
            assert.is_false(frame:IsShown())
            ns.Focus_SetHideInCombat(false)
            assert.is_true(frame:IsShown())
            assert.is_nil(ns.char.focusHideInCombat)
        end)

        it("a window first drawn in combat starts hidden", function()
            ns.char.focusHideInCombat = true
            WowMock.inCombat = true
            assert.is_true(ns.Focus_Set(999001))
            assert.is_false(CompletaoFocusFrame:IsShown())
        end)
    end)

    it("a window made during combat is click-through from the start", function()
        WowMock.inCombat = true
        focus()
        assert.is_false(frame:IsMouseEnabled())
    end)

    it("comes back after a reload while the quest is still in the log", function()
        local ns2 = LoadAddon()
        ns2.RegisterEntry({ id = "z", name = "Zone", category = "zones" })
        ns2.AddQuests("z", { { id = 999001, name = "Pest Control", level = 20, steps = { boars } } })
        StartAddon(ns2, nil, { focusQuest = 999001 })
        assert.is_true(CompletaoFocusFrame:IsShown())
        assert.are.equal(999001, ns2.Focus_Quest())
    end)

    it("a focus on a quest that is gone is dropped when the game starts", function()
        WowMock.onQuest[999001] = nil
        local ns2 = LoadAddon()
        StartAddon(ns2, nil, { focusQuest = 999001 })
        assert.is_nil(ns2.Focus_Quest())
    end)

    describe("autofocus", function()
        local tracked, distance
        -- distances by the x of the spot: Pest Control's boars 10 (200 yd), wolves 60 (10 yd) and turn-in 20;
        -- Fox Hunt's foxes 30 and turn-in 31; Owl Watch's owls 80 and turn-in 81
        local function ready(id) WowMock.readyForTurnIn[id] = true end
        local events
        local function tick() events._scripts.OnUpdate(events, 2) end
        local function turnIn(id)
            WowMock.onQuest[id], WowMock.done[id] = nil, true
            FireEvent("QUEST_TURNED_IN", id)
        end
        before_each(function()
            distance = { [boars.x] = 200, [wolves.x] = 10, [20] = 300, [30] = 40, [31] = 60, [80] = 900, [81] = 950 }
            ns.DistanceTo = function(loc) return distance[loc.x] end
            tracked = { [999001] = true, [999003] = true, [999004] = true }
            WowMock.log = { { isHeader = true, title = "Zone" } }
            for _, id in ipairs({ 999001, 999003, 999004 }) do
                WowMock.onQuest[id] = true
                WowMock.log[#WowMock.log + 1] = { questID = id, title = "Quest " .. id, level = 20 }
            end
            WowMock.titles[999003], WowMock.titles[999004] = "Fox Hunt", "Owl Watch"
            C_QuestLog.GetQuestWatchType = function(id) return tracked[id] and 0 or nil end
            events = WowMock.Find(function(f) return f._scripts.OnUpdate and f._events and f._events.PLAYER_ENTERING_WORLD end)
            ns.char.focusAuto = true
            frame = nil
        end)
        after_each(function() C_QuestLog.GetQuestWatchType = nil end)

        local function update() FireEvent("QUEST_LOG_UPDATE") frame = CompletaoFocusFrame end

        describe("inside a dungeon", function()
            -- only Fox Hunt is done inside it (the nearest objective in the log is still Pest Control's wolves)
            before_each(function()
                ns.RegisterEntry({ id = "dng", name = "Test Dungeon", instanceId = 777 })
                ns.FindQuestDef(999003).dungeon = "dng"
            end)
            after_each(function() _G.GetInstanceInfo = nil end)
            local function enter(instanceType) _G.GetInstanceInfo = function() return "Test Dungeon", instanceType or "party", 1, "", 5, 0, false, 777 end end

            it("only picks a quest that is done in it", function()
                enter()
                update()
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("with none of them tracked, picks nothing", function()
                enter()
                tracked[999003] = nil
                update()
                assert.is_nil(ns.Focus_Quest())
            end)

            it("outside it, or in another instance, all the tracked quests count", function()
                update()
                assert.are.equal(999001, ns.Focus_Quest())
                ns.Focus_Clear()
                _G.GetInstanceInfo = function() return "Elsewhere", "party", 1, "", 5, 0, false, 1 end
                ns.Focus_SetAuto(true)
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            it("Auto in the menu goes by the same quests", function()
                enter()
                ns.Focus_Auto()
                assert.are.equal(999003, ns.Focus_Quest())
            end)
        end)

        describe("with nothing focused", function()
            it("focuses the quest with the nearest objective", function()
                update()
                assert.are.equal(999001, ns.Focus_Quest()) -- the wolves, 10 yd
                assert.is_true(frame:IsShown())
                assert.near(0.6, WowMock.userWaypoint.x, 1e-9)
            end)

            it("sets Blizzard's tracker to the quest it picks, unless that is switched off", function()
                update()
                assert.are.equal(999001, ns.Focus_Quest())
                assert.are.equal(999001, WowMock.superTrackedQuest)
                assert.are.equal(1, WowMock.superTrackCalls)
                ns.Focus_Clear()
                WowMock.superTrackedQuest, WowMock.superTrackCalls = 0, 0
                ns.char.setBlizzardFocus = false
                ns.Focus_SetAuto(true)
                assert.are.equal(999001, ns.Focus_Quest())
                assert.are.equal(0, WowMock.superTrackCalls)
            end)

            it("takes a turn-in that is nearer than any objective", function()
                ready(999003)
                distance[31] = 1
                update()
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("takes an objective that is nearer than any turn-in", function()
                ready(999003)
                distance[31] = 500
                update()
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            it("with no objectives left anywhere, the nearest turn-in", function()
                objectives(true, true)
                ready(999001); ready(999003); ready(999004)
                update()
                assert.are.equal(999003, ns.Focus_Quest()) -- the foxes' turn-in, 60 yd (the others: 300, 950)
                distance[20] = 30
                ns.Focus_Clear(true) -- (turned in, say)
                assert.are.equal(999001, ns.Focus_Quest())
                assert.matches("Turn in Pest Control", shownTexts()[1])
            end)

            it("skips the quests whose distance isn't known, and leaves the window empty if none is", function()
                distance = {}
                update()
                assert.is_nil(ns.Focus_Quest())
                assert.is_true(frame:IsShown()) -- it says so, for the player to choose
                assert.are.equal("No quest focused", frame.title._text)
                assert.matches("Click to choose another", shownTexts()[1])
                ns.DistanceTo = function(loc) return loc.x == 80 and 900 or nil end
                update()
                assert.are.equal(999004, ns.Focus_Quest())
            end)

            it("only looks at the tracked quests", function()
                tracked = { [999004] = true }
                update()
                assert.are.equal(999004, ns.Focus_Quest())
            end)

            it("does nothing with the setting off", function()
                ns.char.focusAuto = nil
                update()
                assert.is_nil(ns.Focus_Quest())
            end)

            it("picks up again when the focused quest is turned in or abandoned", function()
                assert.is_true(ns.Focus_Set(999004))
                turnIn(999004)
                assert.are.equal(999001, ns.Focus_Quest())
                WowMock.onQuest[999001] = nil
                FireEvent("QUEST_REMOVED", 999001)
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("catches up as the clock ticks, when the distances become known", function()
                local real = ns.DistanceTo
                ns.DistanceTo = function() return nil end
                update()
                assert.is_nil(ns.Focus_Quest())
                ns.DistanceTo = real
                tick()
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            it("closing the window, or unfocusing by hand, pauses it until a quest is focused or the setting is switched", function()
                update()
                frame.close:Click()
                assert.is_nil(ns.Focus_Quest())
                tick(); update()
                assert.is_nil(ns.Focus_Quest())
                assert.is_false(frame:IsShown())
                ns.Focus_SetAuto(true)
                assert.are.equal(999001, ns.Focus_Quest())
                ns.Focus_Toggle(999001) -- unfocused from the list
                tick()
                assert.is_nil(ns.Focus_Quest())
                assert.is_true(ns.Focus_Set(999003)) -- by hand: it is back on
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("is quiet in combat", function()
                WowMock.inCombat = true
                update()
                assert.is_nil(ns.Focus_Quest())
                WowMock.inCombat = false
                tick()
                assert.are.equal(999001, ns.Focus_Quest())
            end)
        end)

        describe("with the focused quest ready to turn in", function()
            local function finish()
                objectives(true, true)
                ready(999001)
                update()
            end
            before_each(function()
                assert.is_true(ns.Focus_Set(999001, true))
                frame = CompletaoFocusFrame
            end)

            it("goes to the quest with the nearest objective or turn-in", function()
                finish() -- its turn-in: 300 yd; the foxes are at 40
                assert.are.equal(999003, ns.Focus_Quest())
                assert.near(0.3, WowMock.userWaypoint.x, 1e-9)
            end)

            it("a turn-in counts too", function()
                ready(999004)
                distance[81] = 5
                finish()
                assert.are.equal(999004, ns.Focus_Quest())
            end)

            it("stays when its own turn-in is the nearest", function()
                distance[20] = 5
                finish()
                assert.are.equal(999001, ns.Focus_Quest())
                assert.matches("Turn in Pest Control", shownTexts()[1])
            end)

            it("goes on when its own distance isn't known", function()
                distance[20] = nil
                finish()
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("stays when no other quest has a known distance", function()
                distance[30], distance[80], distance[10], distance[60] = nil, nil, nil, nil
                finish()
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            it("keeps following the nearest while it is ready", function()
                distance[30] = 500
                distance[20] = 100
                finish()
                assert.are.equal(999001, ns.Focus_Quest())
                distance[30] = 1 -- now the foxes are by the player
                tick()
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("does nothing with the setting off", function()
                ns.char.focusAuto = nil
                finish()
                assert.are.equal(999001, ns.Focus_Quest())
            end)
        end)

        describe("when a quest is accepted", function()
            local function accept(id, x)
                distance[x] = 1 -- its objective is right here
                tracked[id] = true
                WowMock.onQuest[id] = true
                WowMock.log[#WowMock.log + 1] = { questID = id, title = "New " .. id, level = 20 }
                FireEvent("QUEST_ACCEPTED", 1, id)
                frame = CompletaoFocusFrame
            end

            it("is looked at, but the focus stays on a quest still in progress", function()
                assert.is_true(ns.Focus_Set(999001, true))
                accept(999004, 80)
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            it("the focus goes to it when the focused quest is ready and the new one has objectives nearer", function()
                assert.is_true(ns.Focus_Set(999001, true))
                objectives(true, true)
                ready(999001)
                distance[20] = 5 -- its own turn-in is 5 yd away: it stays
                FireEvent("QUEST_LOG_UPDATE")
                assert.are.equal(999001, ns.Focus_Quest())
                accept(999004, 80) -- the new one's objective: 1 yd
                assert.are.equal(999004, ns.Focus_Quest())
            end)

            it("not when the new one is farther than the ready quest's turn-in", function()
                assert.is_true(ns.Focus_Set(999001, true))
                objectives(true, true)
                ready(999001)
                distance[20] = 0.5
                FireEvent("QUEST_LOG_UPDATE")
                accept(999004, 80) -- 1 yd, against a turn-in 0.5 yd away
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            describe("a direct turn-in", function()
                -- Owl Watch (999004) is the one just accepted; Pest Control (999001) is focused, its wolves 10 yd away
                local function acceptTurnIn(turnInX, turnInDist)
                    tracked = { [999001] = true }
                    WowMock.log = { { isHeader = true, title = "Zone" }, { questID = 999001, title = "Pest", level = 20 } }
                    WowMock.onQuest[999004] = nil
                    assert.is_true(ns.Focus_Set(999001))
                    distance[turnInX] = turnInDist
                    tracked[999004] = true
                    WowMock.onQuest[999004] = true
                    WowMock.log[#WowMock.log + 1] = { questID = 999004, title = "Owl Watch", level = 20 }
                    ready(999004) -- ready the moment it is taken
                    FireEvent("QUEST_ACCEPTED", 2, 999004)
                    frame = CompletaoFocusFrame
                end

                it("takes the focus from a quest in progress when its turn-in is nearer", function()
                    acceptTurnIn(81, 3) -- 3 yd, against the wolves at 10
                    assert.are.equal(999004, ns.Focus_Quest())
                    assert.matches("Turn in Owl Watch", shownTexts()[1])
                end)

                it("not when its turn-in is farther than what the focused quest needs next", function()
                    acceptTurnIn(81, 50)
                    assert.are.equal(999001, ns.Focus_Quest())
                end)

                it("takes it when the focused quest has no known spot to go to", function()
                    distance[wolves.x], distance[boars.x] = nil, nil
                    acceptTurnIn(81, 50)
                    assert.are.equal(999004, ns.Focus_Quest())
                end)

                it("only counts in the moments after it is accepted, not when it becomes ready much later", function()
                    tracked = { [999001] = true, [999004] = true }
                    WowMock.log = { { isHeader = true, title = "Zone" }, { questID = 999001, title = "Pest", level = 20 },
                        { questID = 999004, title = "Owl Watch", level = 20 } }
                    assert.is_true(ns.Focus_Set(999001))
                    FireEvent("QUEST_ACCEPTED", 2, 999004) -- accepted with objectives to do
                    WowMock.time = 100
                    distance[81] = 1
                    ready(999004) -- and finished ages later
                    FireEvent("QUEST_LOG_UPDATE")
                    assert.are.equal(999001, ns.Focus_Quest())
                    WowMock.time = 0
                end)

                it("does nothing with autofocus off, or when the new quest isn't tracked", function()
                    ns.char.focusAuto = nil
                    acceptTurnIn(81, 3)
                    assert.are.equal(999001, ns.Focus_Quest())
                    ns.char.focusAuto = true
                    ns.Focus_Set(999001)
                    tracked[999004] = nil
                    FireEvent("QUEST_ACCEPTED", 2, 999004)
                    assert.are.equal(999001, ns.Focus_Quest())
                end)
            end)

            it("is chosen when nothing is focused, if it is the nearest", function()
                tracked = {}
                WowMock.log = { { isHeader = true, title = "Zone" } }
                ns.Focus_Clear(true)
                assert.is_nil(ns.Focus_Quest()) -- "No quest focused": nothing tracked
                accept(999004, 80)
                assert.are.equal(999004, ns.Focus_Quest())
            end)

            it("when nothing is focused and another tracked quest is nearer, that one stays the pick", function()
                ns.Focus_Clear(true)
                assert.are.equal(999001, ns.Focus_Quest()) -- the wolves, 10 yd
                ns.Focus_Clear(true)
                distance[60] = 0.5
                ns.Focus_Clear(true)
                accept(999004, 80) -- 1 yd: farther than the wolves now
                assert.are.equal(999001, ns.Focus_Quest())
            end)
        end)

        describe("with the focused quest still in progress", function()
            it("stays, however near the other quests are", function()
                assert.is_true(ns.Focus_Set(999001))
                distance[30] = 1
                update(); tick()
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            it("a quest that was ready when focused by hand is left alone", function()
                objectives(true, true)
                ready(999001)
                assert.is_true(ns.Focus_Set(999001))
                update(); tick()
                assert.are.equal(999001, ns.Focus_Quest())
                assert.is_true(ns.Focus_Set(999001, true)) -- but one chosen by autofocus is not
                update()
                assert.are.equal(999003, ns.Focus_Quest())
            end)
        end)

        describe("live focus", function()
            -- wolves 10 yd (Pest Control), foxes 40 (Fox Hunt), owls 900 (Owl Watch)
            before_each(function()
                ns.char.focusAuto = nil
                ns.char.focusLive = true
            end)

            it("follows the player to the nearest quest, even in the middle of one", function()
                update()
                assert.are.equal(999001, ns.Focus_Quest())
                distance[wolves.x], distance[boars.x] = 500, 600 -- walked off
                tick()
                assert.are.equal(999003, ns.Focus_Quest())
                assert.near(0.3, WowMock.userWaypoint.x, 1e-9) -- the foxes
            end)

            it("works with Autofocus off, and stops when switched off", function()
                ns.char.focusLive = nil
                update()
                assert.is_nil(ns.Focus_Quest())
                ns.Focus_SetLive(true)
                assert.are.equal(999001, ns.Focus_Quest())
                ns.Focus_SetLive(false)
                assert.is_nil(ns.char.focusLive)
                distance[wolves.x], distance[boars.x] = 500, 600
                tick()
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            it("only switches to a quest clearly nearer, so it doesn't flip between two", function()
                update()
                assert.are.equal(999001, ns.Focus_Quest())
                distance[30] = 1 -- the foxes, 9 yd nearer than the wolves
                tick()
                assert.are.equal(999001, ns.Focus_Quest())
                distance[wolves.x] = 60
                tick()
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("a quest focused by hand stays until the player gets to it", function()
                update()
                assert.is_true(ns.Focus_Set(999004)) -- the owls, 900 yd off
                tick()
                assert.are.equal(999004, ns.Focus_Quest())
                distance[80] = 5 -- there
                tick()
                assert.are.equal(999004, ns.Focus_Quest())
                distance[80] = 500 -- and off again
                tick()
                assert.are.equal(999001, ns.Focus_Quest())
            end)

            it("doesn't switch in combat", function()
                update()
                WowMock.inCombat = true
                FireEvent("PLAYER_REGEN_DISABLED")
                distance[wolves.x], distance[boars.x] = 500, 600
                tick()
                assert.are.equal(999001, ns.Focus_Quest())
                WowMock.inCombat = false
                FireEvent("PLAYER_REGEN_ENABLED")
                tick()
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("closing the window pauses it", function()
                update()
                ns.Focus_Clear()
                tick()
                assert.is_nil(ns.Focus_Quest())
            end)
        end)
    end)

    describe("following Blizzard's quest tracker", function()
        -- the player focuses `id` in Blizzard's tracker (or its quest log)
        local function blizzardFocuses(id)
            WowMock.superTrackedQuest = id
            FireEvent("SUPER_TRACKING_CHANGED")
        end

        before_each(function()
            WowMock.onQuest[999003] = true
        end)

        it("focuses here the quest the player focuses there, on by default", function()
            blizzardFocuses(999003)
            assert.are.equal(999003, ns.Focus_Quest())
            blizzardFocuses(999001)
            assert.are.equal(999001, ns.Focus_Quest())
        end)

        it("is by hand: autofocus leaves the quest be", function()
            ns.char.focusAuto = true
            blizzardFocuses(999003)
            ns.DistanceTo = function(loc) return loc.x == wolves.x and 1 or 200 end
            FireEvent("QUEST_LOG_UPDATE")
            assert.are.equal(999003, ns.Focus_Quest())
        end)

        it("ignores what isn't a quest in the log, and the game clearing its choice", function()
            blizzardFocuses(999001)
            blizzardFocuses(999004) -- not in the log
            assert.are.equal(999001, ns.Focus_Quest())
            blizzardFocuses(0)
            assert.are.equal(999001, ns.Focus_Quest())
        end)

        it("does nothing when switched off", function()
            ns.char.followBlizzardFocus = false
            blizzardFocuses(999003)
            assert.is_nil(ns.Focus_Quest())
        end)

        describe("and the other way: focusing here sets Blizzard's tracker", function()
            it("a quest focused by hand becomes Blizzard's focused quest, once", function()
                WowMock.superTrackedQuest = 999001
                assert.is_true(ns.Focus_Set(999003))
                assert.are.equal(999003, WowMock.superTrackedQuest)
                assert.are.equal(999003, ns.Focus_Quest()) -- the game's change event doesn't bounce back
                assert.are.equal(1, WowMock.superTrackCalls)
                assert.is_true(ns.Focus_Set(999003))
                assert.are.equal(1, WowMock.superTrackCalls) -- already there
            end)

            it("so does one chosen by autofocus", function()
                assert.is_true(ns.Focus_Set(999003, true))
                assert.are.equal(999003, WowMock.superTrackedQuest)
                assert.are.equal(1, WowMock.superTrackCalls)
            end)

            it("toggling the focus on does it", function()
                ns.Focus_Toggle(999003)
                assert.are.equal(999003, WowMock.superTrackedQuest)
            end)

            it("a quest Blizzard focused is not told back to Blizzard", function()
                blizzardFocuses(999003)
                assert.are.equal(0, WowMock.superTrackCalls)
            end)

            it("does nothing when switched off", function()
                ns.char.setBlizzardFocus = false
                assert.is_true(ns.Focus_Set(999003))
                assert.is_true(ns.Focus_Set(999001, true))
                assert.are.equal(0, WowMock.superTrackCalls)
                assert.are.equal(999001, ns.Focus_Quest())
            end)
        end)

        it("switching it on in the Preferences takes the quest Blizzard has focused now", function()
            ns.char.followBlizzardFocus = false
            WowMock.superTrackedQuest = 999003
            ns.Prefs_Toggle()
            local checks = WowMock.FindAll(function(f)
                return f._kind == "CheckButton" and f._parent and f._parent._parent == CompletaoPreferencesFrame -- (on the tabs' pages)
            end)
            local check = checks[10] -- (see Preferences.test.lua for the order)
            assert.is_false(check:GetChecked())
            check:SetChecked(true); check:Click()
            assert.are.equal(999003, ns.Focus_Quest())
        end)
    end)

    describe("right click: the menu to choose the quest", function()
        local tracked, distance
        local function ready(id) WowMock.readyForTurnIn[id] = true end
        local function rightClick() frame._scripts.OnMouseUp(frame, "RightButton") end
        -- the options of the menu that is showing, in order
        local function menu()
            return WowMock.FindAll(function(f)
                return f.text and f._scripts.OnClick and f._parent and f._parent.buttons and f:IsVisible()
            end)
        end
        local function names()
            local out = {}
            for i, b in ipairs(menu()) do out[i] = b.text._text end
            return out
        end
        local function pick(text)
            for _, b in ipairs(menu()) do
                if b.text._text:find(text, 1, true) then b:Click() return end
            end
            error("no option " .. text)
        end
        before_each(function()
            -- Pest Control's wolves 10 yd (boars 200); Fox Hunt's foxes 40; Owl Watch's owls 900
            distance = { [boars.x] = 200, [wolves.x] = 10, [30] = 40, [80] = 900, [81] = 950, [31] = 60 }
            ns.DistanceTo = function(loc) return distance[loc.x] end
            tracked = { [999001] = true, [999003] = true, [999004] = true }
            WowMock.log = { { isHeader = true, title = "Zone" } }
            for _, id in ipairs({ 999001, 999003, 999004 }) do
                WowMock.onQuest[id] = true
                WowMock.log[#WowMock.log + 1] = { questID = id, title = "Quest " .. id, level = 20 }
            end
            WowMock.titles[999003], WowMock.titles[999004] = "Fox Hunt", "Owl Watch"
            C_QuestLog.GetQuestWatchType = function(id) return tracked[id] and 0 or nil end
            focus()
        end)
        after_each(function() C_QuestLog.GetQuestWatchType = nil end)

        it("opens Auto and the tracked quests by distance, with level and the focused one ticked", function()
            rightClick()
            local list = names()
            assert.are.equal(4, #list)
            assert.are.equal("Auto", list[1])
            assert.matches("|t %[20%] Pest Control", list[2])
            assert.matches("UI%-CheckBox%-Check", list[2]) -- the focused one
            assert.matches("|t %[20%] Fox Hunt$", list[3])
            assert.matches("|t %[20%] Owl Watch$", list[4])
        end)

        it("shows the quest's status icon: ? when ready to turn in, ... while in progress", function()
            ready(999004)
            rightClick()
            local list = names()
            assert.are.equal("Auto", list[1]) -- no icon
            assert.matches("IncompleteQuestIcon", list[2])
            assert.matches("IncompleteQuestIcon", list[3])
            assert.matches("ActiveQuestIcon", list[4])
        end)

        it("colors each quest by its difficulty", function()
            rightClick()
            assert.are.same({ ns.QuestLevelColorRGB(20) }, { menu()[3].text:GetTextColor() })
        end)

        it("marks dungeon and elite quests with D and +", function()
            ns.FindQuestDef(999003).dungeon = true
            C_QuestLog.GetQuestTagInfo = function(id) return id == 999004 and 1 or 0 end
            rightClick()
            C_QuestLog.GetQuestTagInfo = nil
            local list = names()
            assert.matches("|t %[20D%] Fox Hunt$", list[3])
            assert.matches("|t %[20%+%] Owl Watch$", list[4])
        end)

        it("puts the quests whose distance can't be told last", function()
            distance[30] = nil -- the foxes
            rightClick()
            local list = names()
            assert.matches("Pest Control", list[2])
            assert.matches("Owl Watch", list[3])
            assert.matches("Fox Hunt", list[4])
        end)

        it("a turn-in counts by the distance to whoever takes it in", function()
            ready(999004)
            distance[81] = 5
            rightClick()
            assert.matches("Owl Watch", names()[2])
        end)

        it("only the tracked quests are in it", function()
            tracked[999003] = nil
            rightClick()
            assert.are.equal(3, #names())
        end)

        it("inside a dungeon, only the quests done in it", function()
            ns.RegisterEntry({ id = "dng", name = "Test Dungeon", instanceId = 777 })
            ns.FindQuestDef(999003).dungeon = "dng"
            _G.GetInstanceInfo = function() return "Test Dungeon", "party", 1, "", 5, 0, false, 777 end
            rightClick()
            _G.GetInstanceInfo = nil
            local list = names()
            assert.are.equal(2, #list)
            assert.are.equal("Auto", list[1])
            assert.matches("Fox Hunt", list[2])
        end)

        it("picking a quest focuses it, with its waypoint", function()
            rightClick()
            pick("Fox Hunt")
            assert.are.equal(999003, ns.Focus_Quest())
            assert.matches("Fox Hunt", frame.title._text)
            assert.near(0.3, WowMock.userWaypoint.x, 1e-9)
        end)

        it("also from an objective line", function()
            lineWith("Boars"):Click("RightButton")
            assert.are.equal(4, #names())
            pick("Owl Watch")
            assert.are.equal(999004, ns.Focus_Quest())
        end)

        it("with nothing focused it still lists the quests", function()
            ns.Focus_Clear()
            rightClick()
            assert.are.equal(4, #names())
            pick("Fox Hunt")
            assert.are.equal(999003, ns.Focus_Quest())
        end)

        it("is by hand: a quest ready to turn in stays under autofocus", function()
            ns.char.focusAuto = true
            distance[31], distance[30] = 1, 1000 -- the foxes' turn-in is very near
            ready(999003)
            rightClick()
            pick("Fox Hunt")
            assert.are.equal(999003, ns.Focus_Quest())
            distance[81], distance[31] = 0.1, 500
            ready(999004)
            FireEvent("QUEST_LOG_UPDATE")
            assert.are.equal(999003, ns.Focus_Quest())
        end)

        describe("Auto", function()
            it("focuses the nearest tracked quest, and leaves the Autofocus setting as it was", function()
                for _, setting in ipairs({ true, false }) do
                    ns.char.focusAuto = setting or nil
                    ns.Focus_Set(999004)
                    rightClick()
                    pick("Auto")
                    assert.are.equal(999001, ns.Focus_Quest()) -- the wolves, 10 yd
                    assert.are.equal(setting or nil, ns.char.focusAuto)
                end
            end)

            it("counts a turn-in by the distance to whoever takes it in", function()
                ready(999004)
                distance[81] = 5
                rightClick()
                pick("Auto")
                assert.are.equal(999004, ns.Focus_Quest())
            end)

            it("is by hand: a quest ready to turn in stays under autofocus", function()
                ns.char.focusAuto = true
                distance[31], distance[30] = 1, 1000 -- the foxes' turn-in is very near
                ready(999003)
                rightClick()
                pick("Auto")
                assert.are.equal(999003, ns.Focus_Quest())
                distance[81], distance[31] = 0.1, 500
                ready(999004)
                FireEvent("QUEST_LOG_UPDATE")
                assert.are.equal(999003, ns.Focus_Quest())
            end)

            it("the button by the padlock does the same, and takes no clicks in combat", function()
                ns.Focus_Set(999004)
                frame.auto:Click()
                assert.are.equal(999001, ns.Focus_Quest())
                assert.is_true(frame.auto:IsMouseEnabled())
                FireEvent("PLAYER_REGEN_DISABLED")
                assert.is_false(frame.auto:IsMouseEnabled())
            end)

            it("with no quest it can go to, says so", function()
                for id in pairs(tracked) do tracked[id] = nil end
                rightClick()
                pick("Auto")
                assert.is_true(WowMock.chatted)
            end)
        end)

        it("the same click again closes the menu", function()
            rightClick()
            rightClick()
            assert.are.equal(0, #menu())
        end)

        it("a left click on the window closes it", function()
            rightClick()
            frame._scripts.OnMouseDown(frame, "LeftButton")
            frame._scripts.OnMouseUp(frame, "LeftButton")
            assert.are.equal(0, #menu())
        end)

        it("does nothing in combat, where the window takes no clicks", function()
            rightClick()
            FireEvent("PLAYER_REGEN_DISABLED")
            assert.is_false(frame:IsMouseEnabled())
            assert.are.equal(0, #menu())
        end)
    end)

    describe("the step for the waypoint", function()
        local function steps(list) return list end
        before_each(function() ns.DistanceTo = function(loc) return loc.d end end)

        it("is the nearest objective left with a spot", function()
            local list = steps({
                { kind = "start" },
                { kind = "obj", loc = { area = 12, x = 1, y = 1, d = 50 } },
                { kind = "obj", loc = { area = 12, x = 2, y = 2, d = 20 } },
                { kind = "obj", loc = { area = 12, x = 3, y = 3, d = 5 }, done = true },
                { kind = "obj", area = 12 },
                { kind = "finish", loc = { area = 12, x = 9, y = 9, d = 1 } },
            })
            assert.are.equal(3, ns.Focus_PickStep(list, false))
        end)

        it("is the first one when the distance can't be told", function()
            ns.DistanceTo = function() return nil end
            local list = steps({
                { kind = "obj", loc = { area = 12, x = 1, y = 1 } },
                { kind = "obj", loc = { area = 12, x = 2, y = 2 } },
                { kind = "finish" },
            })
            assert.are.equal(1, ns.Focus_PickStep(list, false))
        end)

        it("is the turn-in when ready, or none if it has no spot", function()
            local list = steps({
                { kind = "obj", done = true, loc = { area = 12, x = 1, y = 1 } },
                { kind = "finish", loc = { area = 12, x = 9, y = 9 } },
            })
            assert.are.equal(2, ns.Focus_PickStep(list, true))
            list[2].loc = nil
            assert.is_nil(ns.Focus_PickStep(list, true))
        end)

        it("is none when no objective has a spot", function()
            assert.is_nil(ns.Focus_PickStep({ { kind = "obj", area = 12 }, { kind = "finish" } }, false))
        end)
    end)

    describe("from the tracked quests", function()
        local tracked
        before_each(function()
            WowMock.log = { { isHeader = true, title = "Zone" }, { questID = 999001, title = "Pest Control", level = 20 } }
            tracked = { [999001] = true }
            C_QuestLog.GetQuestWatchType = function(id) return tracked[id] and 0 or nil end
            ns.UI_Toggle()
            ns.UI_SetSearchMode(true, "tracked")
        end)
        after_each(function() C_QuestLog.GetQuestWatchType = nil end)

        it("right click on a quest opens its menu, where Focus focuses it and then stops", function()
            local function choose(label)
                local option = WowMock.Find(function(f)
                    return f.text and f.text._text == label and f._scripts.OnClick and f._shown and f._parent and f._parent.buttons
                end)
                option:Click()
            end
            local row = ShownRows()[1]
            row:Click("RightButton")
            choose("Focus")
            assert.are.equal(999001, ns.Focus_Quest())
            assert.is_true(CompletaoFocusFrame:IsShown())
            row:Click("RightButton")
            choose("Stop focus")
            assert.is_nil(ns.Focus_Quest())
        end)

        it("left click still opens the details, with a Focus button for it", function()
            ShownRows()[1]:Click("LeftButton")
            assert.are.equal(999001, ns.Detail_Current().id)
            local button = WowMock.FindButton("Focus")
            assert.is_not_nil(button)
            button:Click()
            assert.are.equal(999001, ns.Focus_Quest())
            assert.is_not_nil(WowMock.FindButton("Stop focus"))
        end)
    end)

    describe("Also here: other tracked quests by the same spot", function()
        local tracked
        before_each(function()
            -- near: within 25 map units of the step being worked on (the wolves, x 60): the owls (80), not the foxes (30)
            ns.DistanceBetween = function(a, b)
                local d = math.abs(a.x - b.x)
                return d <= 25 and d or 1000
            end
            tracked = { [999001] = true, [999003] = true, [999004] = true }
            WowMock.log = { { isHeader = true, title = "Zone" } }
            for _, id in ipairs({ 999001, 999003, 999004 }) do
                WowMock.onQuest[id] = true
                WowMock.log[#WowMock.log + 1] = { questID = id, title = "Quest " .. id, level = 20 }
            end
            WowMock.titles[999003], WowMock.titles[999004] = "Fox Hunt", "Owl Watch"
            WowMock.objectives[999004] = { { text = "Owls: 2/10", finished = false, numFulfilled = 2, numRequired = 10 } }
            C_QuestLog.GetQuestWatchType = function(id) return tracked[id] and 0 or nil end
        end)
        after_each(function() C_QuestLog.GetQuestWatchType = nil end)

        it("lists the objectives of the quests whose spot is near the one being worked on, under a header", function()
            focus()
            local texts = shownTexts()
            assert.are.equal(5, #texts)
            assert.matches("Wolves 1/3", texts[2])
            assert.matches("Also here:", texts[3])
            assert.matches("Owl Watch", texts[4])
            assert.matches("Owls 2/10", texts[5])
            assert.is_nil(lineWith("Fox"))
        end)

        it("the header folds the list (remembered), saying how many quests it holds, and unfolds it again", function()
            focus()
            local header = lineWith("Also here:")
            header:GetScript("OnClick")(header, "LeftButton")
            assert.is_true(ns.char.focusAlsoFolded)
            local texts = shownTexts()
            assert.are.equal(3, #texts)
            assert.matches("Also here: %(1%)", texts[3])
            assert.is_nil(lineWith("Owl Watch"))
            header = lineWith("Also here:")
            header:GetScript("OnClick")(header, "LeftButton")
            assert.is_nil(ns.char.focusAlsoFolded)
            assert.are.equal(5, #shownTexts())
        end)

        it("leaves out untracked quests and the focused one's own objectives", function()
            tracked[999004] = nil
            focus()
            assert.are.equal(2, #shownTexts())
        end)

        it("shows nothing extra when no other quest is near", function()
            ns.DistanceBetween = function() return nil end
            focus()
            assert.are.equal(2, #shownTexts())
        end)

        it("counts a quest 300 yards off as in the same area, and one 340 yards off as not", function()
            ns.DistanceBetween = function() return 300 end
            focus()
            assert.matches("Owl Watch", table.concat(shownTexts(), "\n"))
            ns.DistanceBetween = function() return 340 end
            ns.Focus_Refresh(true)
            assert.are.equal(2, #shownTexts())
        end)

        it("clicking one of its objectives puts the waypoint on it", function()
            focus()
            lineWith("Owls"):Click()
            assert.are.equal("999004:2", ns.FocusTag())
            assert.near(0.8, WowMock.userWaypoint.x, 1e-9)
        end)

        it("lists all of such a quest's objectives, done and far ones too, and they work like the focused quest's", function()
            local owl = ns.FindQuestDef(999004)
            owl.steps = { { name = "Owls", area = 12, x = 80, y = 81 }, { name = "Bats", area = 12, x = 95, y = 96 },
                { name = "Moths", area = 12, x = 81, y = 82 } }
            WowMock.objectives[999004] = {
                { text = "Owls: 2/10", finished = false, numFulfilled = 2, numRequired = 10 },
                { text = "Bats: 0/4", finished = false, numFulfilled = 0, numRequired = 4 },
                { text = "Moths: 6/6", finished = true, numFulfilled = 6, numRequired = 6 },
            }
            focus()
            local texts = shownTexts()
            assert.are.equal(7, #texts)
            assert.matches("Owls 2/10", texts[5])
            assert.matches("Bats 0/4", texts[6]) -- far from the wolves, but its quest is here
            assert.matches("Moths 6/6", texts[7])
            assert.matches("64748b", texts[7]) -- done: grey...
            assert.is_true(lineWith("Moths").step.struck) -- ...and struck through
            lineWith("Bats"):Click()
            assert.are.equal("999004:3", ns.FocusTag())
            assert.near(0.95, WowMock.userWaypoint.x, 1e-9)
            assert.matches("d4af37", shownTexts()[6]) -- and the gold follows
        end)

        it("says 'Also there:' while the player is away from the spot, and 'Also here:' once there", function()
            ns.DistanceTo = function() return 900 end -- far from everything
            focus()
            local all = table.concat(shownTexts(), "\n")
            assert.matches("Also there:", all)
            assert.is_nil(all:find("Also here:", 1, true))
            ns.DistanceTo = function() return 10 end -- the player walks up to it
            local events = WowMock.Find(function(f) return f._scripts.OnUpdate and f._events and f._events.PLAYER_ENTERING_WORLD end)
            events._scripts.OnUpdate(events, 2)
            all = table.concat(shownTexts(), "\n")
            assert.matches("Also here:", all)
            assert.is_nil(all:find("Also there:", 1, true))
            ns.DistanceTo = function() return 900 end -- and away again
            events._scripts.OnUpdate(events, 2)
            assert.matches("Also there:", table.concat(shownTexts(), "\n"))
        end)

        it("an unknown distance counts as away", function()
            ns.DistanceTo = function() return nil end
            focus()
            assert.matches("Also there:", table.concat(shownTexts(), "\n"))
        end)

        it("a quest ready to turn in shows its turn-in when who takes it is near", function()
            WowMock.readyForTurnIn[999004] = true
            focus()
            local texts = shownTexts()
            assert.are.equal(5, #texts)
            assert.matches("Turn in: Watcher Bo", texts[5])
        end)

        it("follows the focused quest's next step as it changes", function()
            objectives(false, true) -- the wolves are done: the boars (x 10) are what's left, and the foxes (30) are by them
            focus()
            local texts = shownTexts()
            assert.are.equal(5, #texts)
            assert.matches("Fox Hunt", texts[4])
            assert.is_nil(lineWith("Owls"))
        end)
    end)

    describe("targeting: the secure button and its macro", function()
        local events, button
        local function tick() events._scripts.OnUpdate(events, 2) end
        local function macro() return button:GetAttribute("macrotext") end
        before_each(function()
            -- Pest Control's creatures: Wolf (the wolves, the nearest) and Boar
            WowMock.objectives[999001] = {
                { text = "Boar slain: 0/5", type = "monster", finished = false, numFulfilled = 0, numRequired = 5 },
                { text = "Wolf slain: 1/3", type = "monster", finished = false, numFulfilled = 1, numRequired = 3 },
            }
            events = WowMock.Find(function(f) return f._scripts.OnUpdate and f._events and f._events.PLAYER_ENTERING_WORLD end)
            focus()
            FireEvent("PLAYER_ENTERING_WORLD") -- (the quest log counts as loaded after a moment)
            tick()
            button = CompletaoTargetButton
        end)

        it("is a secure button that runs a macro once, on release", function()
            assert.is_not_nil(button)
            assert.are.equal("macro", button:GetAttribute("type"))
            assert.is_false(button:GetAttribute("useOnKeyDown"))
        end)

        it("targets, by name, the creature of the objective the waypoint is on first, then the others", function()
            local m = macro()
            assert.matches("^/targetenemy %[exists%]%[combat%]\n/stopmacro %[exists%]%[combat%]\n", m)
            local wolf, boar = m:find("/targetexact [noexists] Wolf", 1, true), m:find("/targetexact [noexists] Boar", 1, true)
            assert.is_true(wolf ~= nil and boar ~= nil and wolf < boar)
            assert.matches("/targetexact %[noexists%] Wolf\n/cleartarget %[dead%]%[help%]\n", m) -- not a corpse, not a friend
            assert.matches("\n/targetenemy %[noexists%]$", m) -- nothing around: the normal key
        end)

        it("is just the normal key when there is nothing to target", function()
            WowMock.objectives[999001] = {
                { text = "Wolf Pelts: 1/3", type = "item", finished = false, numFulfilled = 1, numRequired = 3 },
            }
            tick()
            assert.is_nil(macro():find("targetexact", 1, true))
            assert.matches("/targetenemy %[noexists%]$", macro())
        end)

        it("an item objective brings the creatures that drop it (from the data)", function()
            ns.FindQuestDef(999001).steps[2] = { name = wolves.name, area = wolves.area, x = wolves.x, y = wolves.y,
                mobs = { "Gray Wolf", "Dire Wolf" } }
            WowMock.objectives[999001] = {
                { text = "Boar Tusk: 5/5", type = "item", finished = true, numFulfilled = 5, numRequired = 5 },
                { text = "Wolf Pelt: 1/3", type = "item", finished = false, numFulfilled = 1, numRequired = 3 },
            }
            tick()
            assert.matches("targetexact %[noexists%] Gray Wolf\n.-targetexact %[noexists%] Dire Wolf\n", macro())
            assert.is_nil(macro():find("Boar", 1, true)) -- done
        end)

        it("skips finished objectives", function()
            WowMock.objectives[999001][1] = { text = "Boar slain: 5/5", type = "monster", finished = true, numFulfilled = 5, numRequired = 5 }
            tick()
            assert.is_nil(macro():find("Boar", 1, true))
            assert.is_not_nil(macro():find("Wolf", 1, true))
        end)

        it("adds the creatures of the quests that are here too", function()
            ns.DistanceBetween = function() return 10 end
            local tracked = { [999004] = true }
            WowMock.onQuest[999004] = true
            WowMock.log = { { isHeader = true, title = "Zone" }, { questID = 999004, title = "Owl Watch", level = 20 } }
            WowMock.objectives[999004] = { { text = "Owl slain: 0/10", type = "monster", finished = false, numRequired = 10 } }
            C_QuestLog.GetQuestWatchType = function(id) return tracked[id] and 0 or nil end
            tick()
            C_QuestLog.GetQuestWatchType = nil
            assert.matches("Wolf\n.-Boar\n.-Owl\n", macro())
        end)

        describe("turn-in NPCs", function()
            local near
            before_each(function()
                near = true
                WowMock.readyForTurnIn[999001] = true
                -- Farmer Bob (x 20) is close to the player or not
                ns.DistanceTo = function(loc) return loc.x == 20 and (near and 12 or 300) or 200 end
            end)

            it("the one who takes the ready quest is targeted once the player is close, and a friend isn't let go", function()
                tick()
                assert.matches("/targetexact %[noexists%] Farmer Bob\n/cleartarget %[dead%]\n", macro())
                assert.is_nil(macro():find("Wolf", 1, true)) -- the quest is ready: no creatures
            end)

            it("not before he is close", function()
                near = false
                tick()
                assert.is_nil(macro():find("Farmer Bob", 1, true))
            end)

            it("also for another tracked quest that is ready, before the creatures of the focused one", function()
                WowMock.readyForTurnIn[999001] = nil
                local tracked = { [999003] = true }
                WowMock.onQuest[999003] = true
                WowMock.readyForTurnIn[999003] = true
                WowMock.log = { { isHeader = true, title = "Zone" }, { questID = 999003, title = "Fox Hunt", level = 20 } }
                C_QuestLog.GetQuestWatchType = function(id) return tracked[id] and 0 or nil end
                ns.DistanceTo = function(loc) return loc.x == 31 and 20 or 200 end
                tick()
                C_QuestLog.GetQuestWatchType = nil
                assert.matches("Hunter Ann\n.-Wolf\n", macro())
            end)

            it("works with no quest focused", function()
                ns.Focus_Clear()
                local tracked = { [999001] = true }
                WowMock.log = { { isHeader = true, title = "Zone" }, { questID = 999001, title = "Pest Control", level = 20 } }
                C_QuestLog.GetQuestWatchType = function(id) return tracked[id] and 0 or nil end
                tick()
                C_QuestLog.GetQuestWatchType = nil
                assert.matches("Farmer Bob", macro())
            end)
        end)

        it("the macro is never longer than the game takes, however many creatures", function()
            local list = {}
            for i = 1, 60 do list[i] = { name = "Some Quite Long Creature Name " .. i } end
            local m = ns.Focus_TargetMacro(list)
            assert.is_true(#m <= 1000)
            assert.matches("/targetenemy %[noexists%]$", m)
        end)

        it("is left alone in combat, and brought up to date when it ends", function()
            local before = macro()
            WowMock.inCombat = true
            WowMock.objectives[999001] = { { text = "Wolf Pelts: 1/3", type = "item", finished = false, numRequired = 3 } }
            tick()
            assert.are.equal(before, macro())
            WowMock.inCombat = false
            FireEvent("PLAYER_REGEN_ENABLED")
            assert.is_nil(macro():find("targetexact", 1, true))
        end)

        describe("Tab", function()
            it("is the player's own key unless the setting is on", function()
                tick()
                assert.is_nil(WowMock.overrideBindings.TAB)
            end)

            it("the setting binds Tab to the button, and switching it off gives Tab back", function()
                ns.char.tabTarget = true
                ns.Focus_UpdateTargeting()
                assert.are.equal(button, WowMock.overrideBindings.TAB.owner)
                assert.are.equal("CompletaoTargetButton", WowMock.overrideBindings.TAB.button)
                ns.char.tabTarget = nil
                ns.Focus_UpdateTargeting()
                assert.is_nil(WowMock.overrideBindings.TAB)
            end)

            it("it is bound once, and not changed in combat", function()
                ns.char.tabTarget = true
                WowMock.inCombat = true
                ns.Focus_UpdateTargeting()
                assert.is_nil(WowMock.overrideBindings.TAB)
                WowMock.inCombat = false
                FireEvent("PLAYER_REGEN_ENABLED")
                assert.is_not_nil(WowMock.overrideBindings.TAB)
            end)
        end)

        it("/completao target says what it would do", function()
            local said = {}
            ns.Print = function(text) said[#said + 1] = text end
            ns.Focus_TargetReport()
            local all = table.concat(said, "\n")
            assert.matches("focused quest: 999001", all)
            assert.matches("candidates: Wolf, Boar", all)
            assert.matches("macro: /targetenemy", all)
        end)

        it("/completao here says what the focused quest's spot is and how the tracking works", function()
            local said = {}
            ns.Print = function(text) said[#said + 1] = text end
            ns.Focus_HereReport()
            assert.matches("%[here%] focused quest: 999001 | step: %d+ | spot: yes | own tracking: false", table.concat(said, "\n"))
        end)
    end)

    describe("with the quest helpers off", function()
        it("turning them off hides the window and takes the waypoint away, but keeps the focused quest", function()
            focus()
            assert.is_not_nil(WowMock.userWaypoint)
            ns.Focus_SetHelpers(false)
            assert.is_true(ns.char.helpersOff)
            assert.is_false(frame:IsShown())
            assert.is_nil(WowMock.userWaypoint)
            assert.is_nil(ns.FocusTag())
            assert.are.equal(999001, ns.Focus_Quest())
        end)

        it("a waypoint the player set by hand since is left alone", function()
            focus()
            WowMock.userWaypoint = { mapID = 1429, x = 0.5, y = 0.5 }
            ns.Focus_SetHelpers(false)
            assert.are.equal(0.5, WowMock.userWaypoint.x)
        end)

        it("nothing pops up: refreshes, the quest log and Blizzard's tracker leave it hidden", function()
            ns.Focus_SetHelpers(false)
            WowMock.chatted = nil
            assert.is_false(ns.Focus_Set(999001))
            assert.is_true(WowMock.chatted) -- says why, when the player asked for it
            WowMock.superTrackedQuest = 999001
            FireEvent("SUPER_TRACKING_CHANGED")
            FireEvent("QUEST_LOG_UPDATE")
            ns.Focus_Refresh(true)
            assert.is_nil(ns.Focus_Quest())
            assert.is_true(CompletaoFocusFrame == nil or not CompletaoFocusFrame:IsShown())
            assert.is_nil(WowMock.userWaypoint)
        end)

        it("autofocus picks nothing", function()
            ns.char.focusAuto = true
            ns.Focus_SetHelpers(false)
            FireEvent("QUEST_LOG_UPDATE")
            ns.Focus_SetAuto(true)
            assert.is_nil(ns.Focus_Quest())
            assert.is_nil(WowMock.userWaypoint)
        end)

        it("the target key does only the game's own targeting", function()
            focus()
            ns.Focus_SetHelpers(false)
            assert.are.equal(ns.Focus_TargetMacro({}), _G.CompletaoTargetButton:GetAttribute("macrotext"))
        end)

        it("turning them on again brings the window and the waypoint back", function()
            focus()
            ns.Focus_SetHelpers(false)
            ns.Focus_SetHelpers(true)
            assert.is_nil(ns.char.helpersOff)
            assert.is_true(frame:IsShown())
            assert.near(0.6, WowMock.userWaypoint.x, 1e-9)
        end)

        it("the focus window off on its own: hidden, but the focus still moves the waypoint", function()
            focus()
            ns.Focus_SetHelper("focusWindow", false)
            assert.is_true(ns.char.helpersDisabled.focusWindow)
            assert.is_false(frame:IsShown())
            assert.near(0.6, WowMock.userWaypoint.x, 1e-9)
            assert.are.equal(999001, ns.Focus_Quest())
            ns.Focus_SetHelper("focusWindow", true)
            assert.is_nil(ns.char.helpersDisabled) -- nothing left off: no table kept
            assert.is_true(frame:IsShown())
        end)

        it("the game's waypoint off on its own: taken away at once, the window stays", function()
            focus()
            ns.Focus_SetHelper("gameWaypoint", false)
            assert.is_nil(WowMock.userWaypoint)
            assert.is_true(frame:IsShown())
            assert.is_false(ns.HelperOn("gameWaypoint"))
            assert.is_true(ns.HelperOn("mapPin"))
        end)

        it("/completao helpers switches them off and on, saying so", function()
            local said = {}
            ns.Print = function(text) said[#said + 1] = text end
            SlashCmdList.COMPLETAO("helpers")
            assert.is_true(ns.HelpersOff())
            assert.matches("off", said[1])
            SlashCmdList.COMPLETAO("helpers")
            assert.is_false(ns.HelpersOff())
            assert.matches("on", said[2])
        end)
    end)

end)
