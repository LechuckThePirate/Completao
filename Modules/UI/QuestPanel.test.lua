dofile("setupTests.lua")

describe("QuestPanel", function()
    local ns, waypoints, maps

    local function panelText()
        -- what the panel says, before it is inked for the parchment
        local d = WowMock.Find(function(f) return f.layoutButtons end)
        return d and d.rawText or ""
    end
    local function wayButton()
        return WowMock.Find(function(f) return type(f.tip) == "string" and f.tip:find("^Waypoint: ") and f._scripts.OnClick end)
    end

    before_each(function()
        WowMock.Reset()
        ns = OpenAddon("vc")
        waypoints, maps = {}, {}
        ns.SetWaypoint = function(loc, title) waypoints[#waypoints + 1] = title .. "@" .. tostring(loc.x) end
        ns.ShowOnMap = function(loc, title) maps[#maps + 1] = title .. "@" .. tostring(loc.x) end
        ns.CanWaypoint = function(loc) return loc ~= nil and loc.x ~= nil end
        ns.CanShowMap = ns.CanWaypoint
    end)

    for _, toc in ipairs({ "Completao_TBC.toc", "Completao_Vanilla.toc" }) do
        it("shows the reward items of the data of " .. toc, function()
            WowMock.Reset()
            ns = LoadAddon({ toc = toc })
            StartAddon(ns, nil, { selected = "vc" })
            ns.UI_Toggle()
            ns.Detail_Show(ns.FindQuestDef(166))
            local shown = {}
            for _, f in ipairs(WowMock.frames) do if f.itemID and f._shown and f.count then shown[f.itemID] = true end end
            assert.are.same({ [6087] = true, [2041] = true, [2042] = true }, shown)
        end)
    end

    describe("rewards", function()
        before_each(function()
            WowMock.items[159] = { name = "Refreshing Spring Water", quality = 1 }
            ns.REWARDS = { [166] = { choice = { { 4604, 5 }, 159, 2041 }, items = { 6087 }, money = 25, xp = 1050,
                rep = { { 72, 100 }, { 999, -25 } } } }
            ns.Detail_Show(ns.FindQuestDef(166))
        end)

        local function itemButtons()
            local list = {}
            for _, f in ipairs(WowMock.frames) do if f.itemID and f._shown and f.count then list[f.itemID] = f end end
            return list
        end

        it("one button per item, with count and the client's name", function()
            local items = itemButtons()
            assert.is_not_nil(items[4604]); assert.is_not_nil(items[159]); assert.is_not_nil(items[2041]); assert.is_not_nil(items[6087])
            assert.are.equal(5, items[4604].count:GetText())
            assert.are.equal("", items[159].count:GetText())
            assert.are.equal("Refreshing Spring Water", items[159].name:GetText())
        end)

        it("asks the client for the items it doesn't know yet", function()
            assert.are.equal("Item 4604", itemButtons()[4604].name:GetText())
            assert.is_true((WowMock.requestedItems or 0) >= 3)
        end)

        it("item tooltip and Shift-click to link it", function()
            local b = itemButtons()[159]
            local shown
            GameTooltip.SetItemByID = function(_, id) shown = id end
            b._scripts.OnEnter(b)
            b:Click()
            assert.are.equal(159, shown)
            assert.matches("item:159", WowMock.linked)
        end)

        it("money, experience and reputation (with an unknown faction)", function()
            local texts = {}
            for _, f in ipairs(WowMock.frames) do if type(f._text) == "string" then texts[#texts + 1] = f._text end end
            local all = table.concat(texts, "\n")
            assert.matches("Money: 25c", all)
            assert.matches("Experience: 1050", all)
            assert.matches("Reputation: %+100 Stormwind", all)
            assert.matches("Reputation: %-25 Faction 999", all)
        end)

        describe("an item in both the choices and the fixed rewards", function()
            local function shownItems()
                local n = {}
                for _, f in ipairs(WowMock.frames) do
                    if f.itemID and f.count and f._shown then n[f.itemID] = (n[f.itemID] or 0) + 1 end
                end
                return n
            end
            local function shownText(pattern)
                for _, f in ipairs(WowMock.frames) do
                    if f._shown ~= false and type(f._text) == "string" and f._text:find(pattern) then return true end
                end
                return false
            end

            it("is listed once, among the choices", function()
                ns.REWARDS[166] = { choice = { 918, 6480 }, items = { 918, 6480 }, money = 1800, xp = 1600 }
                ns.Detail_Show(ns.FindQuestDef(166))
                local n = shownItems()
                assert.are.equal(1, n[918])
                assert.are.equal(1, n[6480])
                assert.is_true(shownText("choose one of these rewards"))
                assert.is_false(shownText("also receive"))
            end)

            it("keeps the fixed rewards that are not among the choices", function()
                ns.REWARDS[166] = { choice = { { 4741, 1 }, 270056 }, items = { 4741, 6087 }, xp = 10 }
                ns.Detail_Show(ns.FindQuestDef(166))
                local n = shownItems()
                assert.are.equal(1, n[4741])
                assert.are.equal(1, n[6087])
                assert.is_true(shownText("also receive"))
            end)
        end)

        it("experience is always listed, 0 when the quest gives none or has no row", function()
            local function allText()
                local texts = {}
                for _, f in ipairs(WowMock.frames) do
                    if f._shown ~= false and type(f._text) == "string" then texts[#texts + 1] = f._text end
                end
                return table.concat(texts, "\n")
            end
            ns.Detail_Show({ id = 171, name = "No row at all" })
            assert.matches("Experience: 0", allText())
        end)
    end)

    describe("quests lost by taking another first", function()
        it("a lead-in warns under Careful before, and says why once it is lost", function()
            local q = { id = 900010, name = "Lead-in", breadcrumbFor = 900011 }
            ns.Detail_Show(q)
            assert.matches("Careful", panelText())
            assert.matches("Lead%-in to Quest 900011", panelText())
            WowMock.done[900011] = true
            ns.Detail_Show(q)
            assert.matches("No longer available: you took Quest 900011", panelText())
            assert.is_nil(panelText():find("Lead-in to", 1, true))
        end)

        it("a plain quest has no Careful section, and a repeatable one says so", function()
            ns.Detail_Show({ id = 900012, name = "Plain" })
            assert.is_nil(panelText():find("Careful", 1, true))
            ns.Detail_Show({ id = 900013, name = "Daily", repeatable = true, level = 30 })
            assert.is_not_nil(WowMock.Find(function(f) return type(f._text) == "string" and f._text:find("Repeatable", 1, true) end))
        end)
    end)

    describe("steps and waypoint", function()
        local q

        before_each(function()
            ns.entries.vc.entrance = { area = 40, x = 42.5, y = 71.7 }
            q = { id = 900001, name = "Test Quest", entryId = "z12", dungeon = "vc", requires = { 900000 },
                start = { npc = "Giver", area = 12, x = 10, y = 11 }, finish = { npc = "Ender", area = 12, x = 20, y = 21 },
                steps = { { name = "Tough Wolf Meat", area = 12, x = 30, y = 31 }, { name = "Head of VanCleef", area = 1581 } } }
        end)

        it("the steps list goes after the objective", function()
            q.objective = "Do things."
            ns.Detail_Show(q)
            local text = panelText()
            assert.is_truthy(text:find("Objective", 1, true) < text:find("Steps", 1, true))
            assert.matches("Start: Giver", text)
        end)

        it("with the quest in the log, shows the client's objective text instead of the data's", function()
            q.objective = "Do things."
            WowMock.onQuest[900001] = true
            _G.GetQuestLogQuestText = function() return "Game description", "Game objective" end
            ns.Detail_Show(q)
            assert.matches("Game objective", panelText())
            assert.is_nil(panelText():find("Do things.", 1, true))
        end)

        it("not started: the button goes to the missing requirement", function()
            ns.Detail_Show(q)
            assert.are.equal("Waypoint: Requirement: Quest 900000", wayButton().tip)
        end)

        it("in progress: to the first unfinished objective, with progress in the list", function()
            WowMock.done[900000] = true
            WowMock.onQuest[900001] = true
            WowMock.objectives[900001] = { { text = "Tough Wolf Meat: 3/8", finished = false, numFulfilled = 3, numRequired = 8 } }
            ns.Detail_Show(q)
            assert.are.equal("Waypoint: Tough Wolf Meat", wayButton().tip)
            assert.matches("Tough Wolf Meat  3/8", panelText())
            wayButton():Click()
            assert.are.equal("Tough Wolf Meat@30", waypoints[#waypoints])
        end)

        it("Show on map follows the step chosen for the waypoint, not the quest giver", function()
            WowMock.done[900000] = true
            WowMock.onQuest[900001] = true
            WowMock.objectives[900001] = { { text = "Tough Wolf Meat: 3/8", finished = false, numFulfilled = 3, numRequired = 8 } }
            ns.Detail_Show(q)
            WowMock.FindButton("Show on map"):Click()
            assert.are.equal("Tough Wolf Meat@30", maps[#maps])
            -- picking the start in the dropdown makes the map follow it
            local arrow = WowMock.Find(function(f) return f.stepsMenu and f._scripts.OnClick end)
            arrow:Click()
            local option = WowMock.Find(function(f)
                return f.text and type(f.text._text) == "string" and f.text._text:find("Start: Giver", 1, true) and f._scripts.OnClick
            end)
            option:Click()
            WowMock.FindButton("Show on map"):Click()
            assert.are.equal("Start: Giver@10", maps[#maps])
        end)

        it("a step inside a dungeon goes to its entrance", function()
            WowMock.done[900000] = true
            WowMock.onQuest[900001] = true
            WowMock.objectives[900001] = {
                { text = "Tough Wolf Meat: 8/8", finished = true, numFulfilled = 8, numRequired = 8 },
                { text = "Head of VanCleef: 0/1", finished = false, numFulfilled = 0, numRequired = 1 },
            }
            ns.Detail_Show(q)
            wayButton():Click()
            assert.are.equal("Head of VanCleef@42.5", waypoints[#waypoints])
            assert.is_not_nil(WowMock.FindButton("Show entrance"))
        end)

        it("picking another step in the dropdown sets the waypoint and survives a refresh", function()
            ns.Detail_Show(q)
            local arrow = WowMock.Find(function(f) return f.stepsMenu and f._scripts.OnClick end)
            arrow:Click()
            local option = WowMock.Find(function(f)
                return f.text and type(f.text._text) == "string" and f.text._text:find("Start: Giver", 1, true) and f._scripts.OnClick
            end)
            option:Click()
            assert.are.equal("Start: Giver@10", waypoints[#waypoints])
            ns.Detail_Refresh()
            assert.are.equal("Waypoint: Start: Giver", wayButton().tip)
        end)
    end)

    it("the Focus button is there always, enabled only with the quest in the log", function()
        local q = ns.FindQuestDef(166)
        ns.Detail_Show(q)
        assert.is_true(WowMock.FindButton("Focus"):IsShown())
        assert.is_false(WowMock.FindButton("Focus"):IsEnabled())
        WowMock.onQuest[166] = true
        ns.Detail_Refresh()
        assert.is_true(WowMock.FindButton("Focus"):IsShown())
        assert.is_true(WowMock.FindButton("Focus"):IsEnabled())
    end)

    it("Save keeps the quest in Saved Quests, whether it is in the log or not", function()
        local q = ns.FindQuestDef(166)
        ns.Detail_Show(q)
        assert.is_true(WowMock.FindButton("Save"):IsShown())
        assert.is_true(WowMock.FindButton("Save"):IsEnabled()) -- unlike Focus, it works without the quest in the log
        WowMock.FindButton("Save"):Click()
        assert.is_true(ns.IsQuestSaved(166))
        local button = WowMock.FindButton("Unsave")
        assert.is_not_nil(button)
        button:Click()
        assert.is_false(ns.IsQuestSaved(166))
        assert.is_not_nil(WowMock.FindButton("Save"))
    end)

    it("Save updates the side panel's Saved Quests badge right away, without opening that view", function()
        local badge = WowMock.FindByText("Saved Quests"):GetParent().badge
        assert.is_false(badge:IsShown())
        ns.Detail_Show(ns.FindQuestDef(166))
        WowMock.FindButton("Save"):Click()
        assert.is_true(badge:IsShown())
        assert.are.equal("1", badge.text:GetText())
    end)

    it("all the buttons are shown for any quest, the ones that don't apply disabled", function()
        ns.Detail_Show({ id = 999999, name = "Unknown quest" })
        for _, text in ipairs({ "Save", "Focus", "View chain", "Waypoint", "Show on map", "Abandon quest" }) do
            local button = WowMock.FindButton(text)
            assert.is_not_nil(button, text)
            assert.is_true(button:IsShown(), text)
        end
        assert.is_false(WowMock.FindButton("View chain"):IsEnabled())
        assert.is_false(WowMock.FindButton("Abandon quest"):IsEnabled())
        assert.is_true(WowMock.FindButton("Save"):IsEnabled())
    end)

    it("Abandon quest asks the game's confirmation for a quest in the log", function()
        local asked
        _G.QuestMapQuestOptions_AbandonQuest = function(id) asked = id end
        WowMock.onQuest[166] = true
        ns.Detail_Show(ns.FindQuestDef(166))
        assert.is_true(WowMock.FindButton("Abandon quest"):IsEnabled())
        WowMock.FindButton("Abandon quest"):Click()
        _G.QuestMapQuestOptions_AbandonQuest = nil
        assert.are.equal(166, asked)
    end)

    it("requirements show the required and the recommended level", function()
        ns.Detail_Show({ id = 2, name = "y", level = 22, minLevel = 11 })
        local text = panelText()
        assert.matches("Level 11 required", text)
        assert.matches("Level 22 recommended", text)
    end)

    it("the recommended level is colored like the game does for this character", function()
        WowMock.level = 19
        ns.Detail_Show({ id = 3, name = "z", level = 18 })
        assert.matches("|cffffff00Level 18 recommended|r", panelText())
        ns.Detail_Show({ id = 4, name = "w", level = 5 })
        assert.matches("|cff808080Level 5 recommended|r", panelText())
    end)

    it("elite quests get a note recommending a group, in the requirements", function()
        WowMock.tagInfo[5] = { 1, "Elite" }
        ns.Detail_Show({ id = 5, name = "v" })
        assert.matches("Elite: recommended with a group", panelText())
    end)

    it("the page keeps its burnt rim: a 9-slice, and the wide parchment while it is wider than tall", function()
        local detail = WowMock.Find(function(f) return f.layoutButtons end)
        local page = detail.page
        page:SetSize(320, 500) -- the drawer
        WowMock.Fire(page, "OnSizeChanged")
        assert.is_false(page.parchmentWide)
        page:SetSize(1000, 500) -- maximized
        WowMock.Fire(page, "OnSizeChanged")
        assert.is_true(page.parchmentWide)
        local wide = WowMock.FindAll(function(f)
            return f._parent == page and f._kind == "Texture" and f._shown and tostring(f._set.SetTexture and f._set.SetTexture[1]):find("ParchmentPageWide$")
        end)
        assert.are.equal(9, #wide) -- corners, edges and middle
    end)

    it("a quest that needs another one (of another zone) says so in red, with a link to it that opens its tree", function()
        WowMock.faction = "Horde"
        local plague = ns.FindQuestDef(95216) -- The New Plague, in Ruins of Lordaeron; needs A Recipe For Death (3/3)
        assert.is_not_nil(plague)
        assert.are.same({ 451 }, plague.requires)
        local status, reasons = ns.QuestStatus(plague)
        assert.are.equal("locked", status)
        assert.matches("^Requires: A Recipe For Death %(3/3%)", reasons[1])
        ns.Detail_Show(plague)
        assert.is_truthy(panelText():find("|cffff5555Requires: |Hcompletao:quest:451|hA Recipe For Death (3/3)", 1, true))
        -- the link, with quests of its own: which entries a real one is in changes with QuestieDB's data
        ns.RegisterEntry({ id = "z900a", name = "Zone A", category = "zones" })
        ns.RegisterEntry({ id = "z900b", name = "Zone B", category = "zones" })
        ns.AddQuests("z900a", { { id = 900101, name = "Start" } })
        ns.AddQuests("z900b", { { id = 900102, name = "Continue", requires = { 900101 } } })
        local continue = ns.FindQuestDef(900102)
        ns.Detail_Show(continue)
        assert.is_truthy(panelText():find("|cffff5555Requires: |Hcompletao:quest:900101|hStart", 1, true))
        local content = WowMock.Find(function(f) return f._scripts.OnHyperlinkClick and f._parent and f._parent._kind == "ScrollFrame" end)
        content._scripts.OnHyperlinkClick(content, "completao:quest:900101")
        assert.are.equal(900101, ns.Detail_Current().id)
        assert.are.equal("z900a", ns.char.selected) -- its own zone's tree, the chain
        assert.is_true(ns.UI_InChainView())
        -- done: green, no "Requires"
        WowMock.done[900101] = true
        ns.Detail_Show(continue)
        assert.is_truthy(panelText():find("|cff33cc33|Hcompletao:quest:900101|hStart", 1, true))
        assert.is_nil(panelText():find("Requires: |Hcompletao", 1, true))
    end)

    it("a quest of a chain has a chain icon after its title, a link that opens the chain's tree", function()
        local chained, loose
        for _, q in ipairs(ns.entries.vc.quests) do
            if ns.IsInChain(q) then chained = chained or q else loose = loose or q end
        end
        local detail = WowMock.Find(function(f) return f.layoutButtons end)
        local function title()
            return WowMock.Find(function(f) return f._parent == detail.page and f._kind == "FontString" and f._set.SetWordWrap end)._text
        end
        if loose then
            ns.Detail_Show(loose)
            assert.is_nil(title():find("|Hcompletao:chain|h", 1, true))
        end
        ns.Detail_Show(chained)
        assert.matches("|Hcompletao:chain|h", title(), 1, true)
        detail.page._scripts.OnHyperlinkClick(detail.page, "completao:chain")
        assert.is_true(ns.UI_InChainView())
        assert.are.equal(chained.id, ns.Detail_Current().id)
    end)

    it("has the chain icon even when its only link is to a quest of another entry", function()
        ns.RegisterEntry({ id = "z900a", name = "Zone A", category = "zones" })
        ns.RegisterEntry({ id = "z900b", name = "Zone B", category = "zones" })
        ns.AddQuests("z900a", { { id = 900101, name = "Start" } })
        ns.AddQuests("z900b", { { id = 900102, name = "Continue", requires = { 900101 } } })
        local q = ns.FindQuestDef(900101)
        assert.is_false(ns.IsInChain(q)) -- no chain-mate in its own entry
        assert.is_true(ns.IsInChainGlobal(q)) -- but one in the next zone over
        ns.Detail_Show(q)
        local detail = WowMock.Find(function(f) return f.layoutButtons end)
        local function title()
            return WowMock.Find(function(f) return f._parent == detail.page and f._kind == "FontString" and f._set.SetWordWrap end)._text
        end
        assert.matches("|Hcompletao:chain|h", title(), 1, true)
        assert.is_true(detail.btnChain:IsEnabled())
    end)

    it("where it starts and ends: a pin instead of the coordinates, and a click on it marks the spot on the map", function()
        local q = ns.FindQuestDef(166)
        assert.is_true(q.start.x > 0)
        ns.Detail_Show(q)
        local text = panelText()
        assert.is_nil(text:find(("(%.1f, %.1f)"):format(q.start.x, q.start.y), 1, true))
        assert.matches("|Hcompletao:pin:1|h", text, 1, true)
        local content = WowMock.Find(function(f) return f._scripts.OnHyperlinkClick and f._parent and f._parent._kind == "ScrollFrame" end)
        content._scripts.OnHyperlinkClick(content, "completao:pin:1")
        assert.are.equal((q.start.npc or "Starts") .. "@" .. tostring(q.start.x), maps[#maps])
    end)

    it("on the parchment every color is a dark ink: the section titles in sienna, no light color left", function()
        local q = ns.FindQuestDef(166)
        WowMock.level = 30 -- below the quest's level range, so the recommended level gets a color too
        ns.Detail_Show(q)
        local detail = WowMock.Find(function(f) return f.layoutButtons end)
        local shown = detail.text._text
        assert.matches("|cff7a3510", shown) -- the headings
        for code in shown:gmatch("|c%x%x(%x%x%x%x%x%x)") do
            local r, g, b = tonumber(code:sub(1, 2), 16), tonumber(code:sub(3, 4), 16), tonumber(code:sub(5, 6), 16)
            assert.is_true(0.3 * r + 0.59 * g + 0.11 * b < 120, code) -- dark enough to read on parchment
        end
        assert.are_not.equal(shown, detail.rawText) -- what it says is the same, only its colors change
    end)

    it("the long description goes last, when there is one", function()
        ns.Detail_Show({ id = 1, name = "x", desc = "Long story" })
        local text = panelText()
        assert.is_truthy(text:find("Description", 1, true))
        assert.are.equal(#text - #"Long story" + 1, text:find("Long story", 1, true))
    end)

    it("with Navegao!!, the waypoint plate navigates there", function()
        local went = {}
        ns.GoTo = function(_, title) went[#went + 1] = title end
        _G.NavegaoAPI = { NavigateTo = function() return true end }
        ns.Detail_Show(ns.FindQuestDef(166))
        local plate = WowMock.Find(function(f) return type(f.tip) == "string" and f.tip:find("^Navigate: ") and f._scripts.OnClick end)
        _G.NavegaoAPI = nil
        assert.is_not_nil(plate)
        assert.are.equal("Navigate", plate._text)
        plate:Click()
        assert.are.equal(1, #went)
    end)
end)
