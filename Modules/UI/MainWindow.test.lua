dofile("setupTests.lua")

describe("MainWindow", function()
    local ns

    before_each(function()
        WowMock.Reset()
        ns = OpenAddon("vc")
    end)

    it("is a top-level window, so it comes above the other addons' windows when shown or clicked", function()
        assert.is_true(ns.UI._set.SetToplevel[1])
    end)

    it("its header has the turn-in route button, which says where to get Navegao without it", function()
        _G.NavegaoAPI = nil
        local button = ns.UI.turnInButton
        assert.is_not_nil(button)
        button:Click()
        assert.is_true(CompletaoNavegaoNeededFrame:IsShown())
    end)

    it("opens on the saved entry and draws its tree", function()
        assert.is_true(ns.UI:IsShown())
        local _, n = ShownNodes()
        assert.is_true(n > 0)
    end)

    it("the side panel has the search, the log and the sections with their entry count", function()
        for _, label in ipairs({ "Search quests...", "Quest Log", "Tracked Quests", "Quests to Turn In" }) do
            local text = WowMock.FindByText(label)
            assert.is_not_nil(text, label)
            assert.is_not_nil(text:GetParent()._scripts.OnClick, label)
        end
        assert.is_not_nil(WowMock.Find(function(f) return type(f._text) == "string" and f._text:match("Dungeons %(%d+%)") end))
    end)

    it("lists the sections, with battlegrounds, events and miscellaneous after the classic ones", function()
        local seen = {}
        for _, f in ipairs(WowMock.frames) do
            local name = f.cat and f._shown and f.text._text:match("^(%a[%a ]+) %(%d+%)$")
            if name then seen[#seen + 1] = name end
        end
        assert.are.same({ "Dungeons", "Raids", "Battlegrounds", "Zones", "Class Quests", "Professions", "Races",
            "Events", "Miscellaneous" }, seen)
    end)

    it("going to the search or the quest log collapses every section", function()
        local function openSections()
            local n = 0
            for _, f in ipairs(WowMock.frames) do
                if f.cat and f.open and f:IsShown() then n = n + 1 end
            end
            return n
        end
        assert.are.equal(1, openSections())
        ns.UI_SetSearchMode(true, "log")
        assert.are.equal(0, openSections())
        assert.is_false(ns.char.category)
    end)

    describe("hiding categories with nothing left to do", function()
        local function header(id)
            return WowMock.Find(function(f) return f.cat and f.cat.id == id end)
        end
        local function entryButton(id)
            return WowMock.Find(function(f) return f.entry and f.entry.id == id end)
        end
        -- the section's header if it is listed (a header button is reused for the next section when one goes)
        local function listed(id)
            return WowMock.Find(function(f) return f.cat and f.cat.id == id and f:IsShown() end)
        end
        local function finish(entry)
            for _, q in ipairs(entry.quests) do WowMock.done[q.id] = true end
        end
        local function withWork(category, skip)
            for _, d in ipairs(ns.entryList) do
                if d.category == category and d.id ~= skip and ns.EntryHasWork(d) then return d end
            end
        end
        local function look()
            ns.UI_SetSearchMode(true, "log") -- looking at none of them
            header("dungeons"):Click()        -- and dungeons opened
            ns.UI_Refresh()
        end

        it("off (the default): everything is listed, done or not", function()
            finish(ns.entries.vc)
            look()
            assert.is_true(entryButton("vc"):IsShown())
            assert.is_true(header("dungeons"):IsShown())
        end)

        it("on: an entry with everything done, or nothing available, is left out; the others stay", function()
            local other = withWork("dungeons", "vc")
            assert.is_not_nil(other)
            finish(ns.entries.vc)
            ns.char.hideDone = true
            look()
            assert.is_nil(entryButton("vc") and entryButton("vc"):IsShown() and true or nil)
            assert.is_true(entryButton(other.id):IsShown())
            assert.is_true(header("dungeons"):IsShown())
            ns.char.hideDone = nil
            ns.UI_Refresh()
            assert.is_true(entryButton("vc"):IsShown())
        end)

        it("the count of a category is of the entries that are listed", function()
            look()
            local all = tonumber(header("dungeons").text._text:match("%((%d+)%)"))
            finish(ns.entries.vc)
            ns.char.hideDone = true
            ns.UI_Refresh()
            local expected = 0
            for _, d in ipairs(ns.entryList) do
                if d.category == "dungeons" and ns.EntryHasWork(d) then expected = expected + 1 end
            end
            local shown = tonumber(header("dungeons").text._text:match("%((%d+)%)"))
            assert.are.equal(expected, shown)
            assert.is_true(shown < all)
        end)

        it("a category with no entry left goes away, and comes back when something is available", function()
            for _, d in ipairs(ns.entryList) do
                if d.category == "dungeons" then finish(d) end
            end
            ns.char.hideDone = true
            ns.UI_SetSearchMode(true, "log")
            assert.is_nil(listed("dungeons"))
            assert.is_not_nil(listed("zones"))
            for _, q in ipairs(ns.entries.vc.quests) do WowMock.done[q.id] = nil end
            ns.UI_Refresh()
            assert.is_not_nil(listed("dungeons"))
        end)

        -- its quests used to sit in a catch-all "Seasonal" entry, so the event never showed by its name
        it("the Events section lists the Feast of Winter Veil, also when only entries with work left are listed", function()
            ns.char.hideDone = true
            ns.UI_SetSearchMode(true, "log")
            header("events"):Click()
            ns.UI_Refresh()
            local button = entryButton("winterveil")
            assert.is_not_nil(button)
            assert.is_true(button:IsShown())
            assert.are.equal("Feast of Winter Veil", button.name._text)
        end)

        it("the entry you are looking at stays until you leave it", function()
            finish(ns.entries.vc)
            ns.char.hideDone = true
            ns.UI_Refresh()
            assert.is_true(entryButton("vc"):IsShown())
            assert.is_true(header("dungeons"):IsShown())
            look() -- leaving it for the log, with dungeons opened
            local button = entryButton("vc")
            assert.is_false(button ~= nil and button:IsShown() and button.entry.id == "vc")
        end)
    end)

    describe("the collapsed side panel", function()
        local function header(id)
            return WowMock.Find(function(f) return f.cat and f.cat.id == id end)
        end
        local function lastTopLeftX(f)
            local x
            for _, p in ipairs(f._points) do if p[1] == "TOPLEFT" then x = p[#p - 1] end end
            return x
        end

        it("shows the icons of the sections, without their names, and the tree moves to the left", function()
            local wide = lastTopLeftX(ns.UI.treeScroll)
            ns.UI_SetSideCollapsed(true)
            assert.is_true(ns.char.sideCollapsed)
            for _, cat in ipairs(ns.categories) do
                local h = header(cat.id)
                assert.is_true(h:IsShown())
                assert.is_false(h.text:IsShown())
                assert.are.equal(cat.icon, h.icon._set.SetTexture[1])
                assert.is_not_nil(h.label:find(cat.name, 1, true))
            end
            assert.is_true(lastTopLeftX(ns.UI.treeScroll) < wide)
            assert.are.equal(64 + 26 - 22, lastTopLeftX(ns.UI.treeScroll)) -- the icons fit: no scroll bar, no gap for it
        end)

        it("no entry is listed, and expanding brings back the names and the width", function()
            ns.UI_SetSideCollapsed(true)
            assert.is_nil(WowMock.FindByText("Dungeons (%d+)"))
            for _, f in ipairs(WowMock.frames) do
                if f.entry then assert.is_false(f:IsShown()) end
            end
            ns.UI_SetSideCollapsed(false)
            assert.is_false(ns.char.sideCollapsed)
            assert.is_true(header("dungeons").text:IsShown())
            assert.is_nil(header("dungeons").label)
            assert.are.equal(210 + 26, lastTopLeftX(ns.UI.treeScroll))
        end)

        it("a section's icon opens a menu with its entries; picking one goes to it", function()
            ns.UI_SetSideCollapsed(true)
            header("raids"):Click()
            local options = WowMock.FindAll(function(f) return f.text and f._scripts.OnClick and f._shown and f._parent and f._parent.buttons end)
            assert.is_true(#options > 0)
            options[1]:Click()
            assert.are.equal("raids", ns.entries[ns.char.selected].category)
            assert.are.equal("raids", ns.char.category)
        end)

        it("the toggle button collapses and expands, and it is remembered", function()
            local toggle = ns.UI.collapseButton -- the double arrow in the panel's corner, named in its tooltip
            assert.are.equal("Collapse menu", toggle.tip)
            toggle:Click()
            assert.is_true(ns.char.sideCollapsed)
            ns = OpenAddon("vc", { selected = "vc", sideCollapsed = true })
            assert.is_false(header("dungeons").text:IsShown())
            assert.are.equal(64 + 26 - 22, lastTopLeftX(ns.UI.treeScroll))
            -- collapsed, the corner's arrow is gone (under the emblem) and the strip's first icon expands it back
            assert.is_false(ns.UI.collapseButton:IsShown())
            local expand = WowMock.Find(function(f) return f._parent == ns.UI.listChild and f.label == "Expand menu" and f:IsShown() end)
            expand:Click()
            assert.is_false(ns.char.sideCollapsed)
            assert.is_true(ns.UI.collapseButton:IsShown())
        end)
    end)

    describe("the room of the side list's scroll bar", function()
        local function treeX()
            local x
            for _, p in ipairs(ns.UI.treeScroll._points) do if p[1] == "TOPLEFT" then x = p[#p - 1] end end
            return x
        end
        local function headerX()
            local x
            for _, p in ipairs(ns.UI.header._points) do if p[1] == "TOPLEFT" then x = p[#p - 1] end end
            return x
        end

        it("is given back to the main area when the list fits, and taken when it doesn't", function()
            ns.UI_SetSideCollapsed(true) -- a short list of icons
            local fits = treeX()
            ns.UI_SetSideCollapsed(false) -- the full list, longer than the window
            assert.are.equal(210 + 26, treeX())
            assert.are.equal(210 + 30, headerX())
            ns.UI:SetHeight(4000) -- a window tall enough for all of it
            ns.UI_Refresh()
            assert.are.equal(210 + 26 - 22, treeX())
            assert.are.equal(210 + 30 - 22, headerX())
            ns.UI:SetHeight(580)
            ns.UI_Refresh()
            assert.are.equal(210 + 26, treeX())
            assert.is_true(fits < treeX())
        end)
    end)

    describe("the view it opens on", function()
        local function reopen(charDB)
            WowMock.Reset()
            return OpenAddon("vc", charDB)
        end

        it("remembers the view it was left on and saves it as you move around", function()
            ns.UI_SetSearchMode(true, "log")
            assert.are.equal("log", ns.char.view)
            ns.UI_SetSearchMode(true, "search")
            assert.are.equal("search", ns.char.view)
            ns.UI_OpenQuest("vc", ns.entries.vc.quests[1].id)
            assert.are.equal("tree", ns.char.view)
        end)

        it("comes back to the quest log in the next session if it was left there", function()
            ns = reopen({ selected = "vc", view = "log" })
            assert.is_true(ns.UI.searchPanel:IsShown())
            assert.are.equal("log", ns.Search_Mode())
        end)

        it("comes back to the search too, and to the tree of the entry otherwise", function()
            ns = reopen({ selected = "vc", view = "search" })
            assert.are.equal("search", ns.Search_Mode())
            assert.is_true(ns.UI.searchPanel:IsShown())
            ns = reopen({ selected = "vc", view = "tree" })
            assert.is_false(ns.UI.searchPanel:IsShown())
            assert.is_true(ns.UI.treeScroll:IsShown())
        end)

        it("restores it once: later the window is as it was when hidden", function()
            ns = reopen({ selected = "vc", view = "log" })
            ns.UI_OpenQuest("vc", ns.entries.vc.quests[1].id)
            ns.UI:Hide(); ns.UI:Show()
            assert.is_false(ns.UI.searchPanel:IsShown())
        end)

        it("always on the quest log, when asked to, every time it opens", function()
            ns = reopen({ selected = "vc", openOnQuestLog = true })
            assert.are.equal("log", ns.Search_Mode())
            assert.is_true(ns.UI.searchPanel:IsShown())
            ns.UI_OpenQuest("vc", ns.entries.vc.quests[1].id)
            assert.is_false(ns.UI.searchPanel:IsShown())
            ns.UI:Hide(); ns.UI:Show()
            assert.is_true(ns.UI.searchPanel:IsShown())
            assert.are.equal("log", ns.Search_Mode())
            assert.is_nil(ns.Detail_Current())
        end)
    end)

    describe("filters", function()
        local parent, child

        before_each(function()
            -- a two-step chain of the entry
            local inEntry = {}
            for _, q in ipairs(ns.entries.vc.quests) do inEntry[q.id] = q end
            for _, q in ipairs(ns.entries.vc.quests) do
                for _, p in ipairs(q.requires or {}) do
                    if inEntry[p] and not parent and ns.QuestVisible(q, ns.entries.vc) and ns.QuestVisible(inEntry[p], ns.entries.vc) then
                        parent, child = p, q.id
                    end
                end
            end
            for k in pairs(ns.char.filters) do ns.char.filters[k] = nil end
            WowMock.level = 20
        end)

        it("hide completed hides each done quest, even if its chain goes on", function()
            WowMock.done[parent] = true
            ns.char.filters.hideDone = true
            ns.UI_Refresh()
            local nodes = ShownNodes()
            assert.is_nil(nodes[parent])
            assert.is_not_nil(nodes[child])
            ns.char.filters.hideDone = false
            ns.UI_Refresh()
            assert.is_not_nil((ShownNodes())[parent])
        end)

        it("hide repeatable done hides the repeatable quests turned in once, but not the one in the log", function()
            local q = ns.FindQuestDef(parent)
            q.repeatable = true
            ns.char.filters.hideRepeatable = true
            ns.UI_Refresh()
            assert.is_not_nil(ShownNodes()[parent]) -- never done
            ns.Account_MarkDone(parent)
            ns.UI_Refresh()
            assert.is_nil(ShownNodes()[parent])
            WowMock.onQuest[parent] = true
            ns.UI_Refresh()
            assert.is_not_nil(ShownNodes()[parent])
            WowMock.onQuest[parent] = nil
            q.repeatable = nil
        end)

        it("too high hides the chains you can't start yet", function()
            WowMock.level = 5
            ns.char.filters.hideHigh = true
            ns.UI_Refresh()
            local _, n = ShownNodes()
            assert.are.equal(0, n)
        end)

        it("other faction: hidden by default, visible with the checkbox", function()
            ns.UI_OpenQuest("rfc", 5722) -- Ragefire Chasm, a Horde one
            ns.Detail_Hide(); ns.UI_Refresh()
            local _, hidden = ShownNodes()
            ns.char.filters.otherFaction = true
            ns.UI_Refresh()
            local _, shown = ShownNodes()
            assert.are.equal(0, hidden)
            assert.is_true(shown > 0)
        end)
    end)

    describe("the Filters drop-down", function()
        local button, menu, clear
        before_each(function()
            button, menu, clear = ns.UI.filtersButton, ns.UI.filtersMenu, ns.UI.clearFilters
        end)

        it("opens and closes a list with a checkbox for each filter", function()
            assert.are.equal("Filters", button:GetText())
            assert.is_false(menu:IsShown())
            button._scripts.OnClick(button)
            assert.is_true(menu:IsShown())
            for _, label in ipairs({ "Hide low level", "Hide too high", "Hide completed", "Hide repeatable done", "Show other faction" }) do
                local check = WowMock.FindByText(label):GetParent()
                assert.are.equal(menu, check:GetParent(), label)
            end
            button._scripts.OnClick(button)
            assert.is_false(menu:IsShown())
        end)

        it("with a filter on, the button counts them and Clear filters comes first, turning them all off", function()
            assert.is_false(clear:IsShown())
            for _, label in ipairs({ "Hide completed", "Hide low level" }) do
                local check = WowMock.FindByText(label):GetParent()
                check:SetChecked(true)
                check._scripts.OnClick(check)
            end
            assert.is_true(ns.char.filters.hideDone)
            assert.are.equal("Filters (2)", button:GetText())
            assert.is_true(clear:IsShown())
            local _, _, firstY = WowMock.FindByText("Hide low level"):GetParent():GetPoint()
            assert.is_true(firstY < -20) -- the checkboxes go below it
            clear._scripts.OnClick(clear)
            assert.is_false(ns.char.filters.hideDone)
            assert.is_false(ns.char.filters.hideLow)
            assert.is_false(WowMock.FindByText("Hide completed"):GetParent():GetChecked())
            assert.are.equal("Filters", button:GetText())
            assert.is_false(clear:IsShown())
        end)
    end)

    it("a quest in the log with every objective done gets a check in the top-right corner", function()
        local id
        for _, q in ipairs(ns.entries.vc.quests) do
            if ns.QuestVisible(q, ns.entries.vc) then id = q.id break end
        end
        local function check() return (ShownNodes())[id].ready:IsShown() end
        ns.UI_Refresh()
        assert.is_false(check())                 -- not taken
        WowMock.onQuest[id] = true
        ns.UI_Refresh()
        assert.is_false(check())                 -- in the log, objectives pending
        WowMock.readyForTurnIn[id] = true
        ns.UI_Refresh()
        assert.is_true(check())                  -- ready to turn in
        WowMock.done[id], WowMock.onQuest[id] = true, nil
        ns.UI_Refresh()
        assert.is_false(check())                 -- turned in
    end)

    it("a node shows the experience its quest gives, and nothing when it gives none", function()
        local id
        for _, q in ipairs(ns.entries.vc.quests) do
            if ns.QuestVisible(q, ns.entries.vc) then id = q.id break end
        end
        local saved = ns.REWARDS
        ns.REWARDS = { [id] = { xp = 1200 } }
        ns.UI_Refresh()
        assert.matches("^1.?200 XP$", (ShownNodes())[id].xp._text)
        ns.REWARDS = {}
        ns.UI_Refresh()
        assert.are.equal("", (ShownNodes())[id].xp._text)
        ns.REWARDS = saved
    end)

    it("a node shows the money and small icons of the items its quest gives, at the bottom left", function()
        local id
        for _, q in ipairs(ns.entries.vc.quests) do
            if ns.QuestVisible(q, ns.entries.vc) then id = q.id break end
        end
        local saved = ns.REWARDS
        ns.REWARDS = { [id] = { money = 4500, xp = 100, items = { 1652 }, choice = { 2901, { 3334, 2 } } } }
        ns.UI_Refresh()
        local node = (ShownNodes())[id]
        assert.are.equal("4500c", node.money._text)
        local shown = 0
        for _, icon in ipairs(node.icons) do
            if icon:IsShown() then shown = shown + 1 end
        end
        assert.are.equal(3, shown)               -- the two to choose from and the fixed one
        -- hovering an icon shows its item, and a click on it is a click on the box
        local tipped
        GameTooltip.SetItemByID = function(_, itemId) tipped = itemId end
        local first = node.icons[1]
        first._scripts.OnEnter(first)
        assert.are.equal(2901, tipped)
        first._scripts.OnClick(first, "LeftButton")
        assert.are.equal(id, ns.Detail_Current().id)
        ns.REWARDS = {}
        ns.UI_Refresh()
        node = (ShownNodes())[id]
        assert.are.equal("", node.money._text)
        for _, icon in ipairs(node.icons) do assert.is_false(icon:IsShown()) end
        ns.REWARDS = saved
    end)

    it("a dragon badge marks elite quests, in place of the dungeon door", function()
        local id
        for _, q in ipairs(ns.entries.vc.quests) do
            if q.dungeon == "vc" then id = q.id break end
        end
        local function badge() return (ShownNodes())[id].badge end
        ns.UI_Refresh()
        assert.is_true(badge():IsShown())
        assert.matches("Dungeon%.png$", badge():GetTexture())
        WowMock.tagInfo[id] = { 1, "Elite" }
        ns.UI_Refresh()
        assert.is_true(badge():IsShown())
        assert.are.equal("Interface\\Icons\\INV_Misc_Head_Dragon_01", badge():GetTexture())
    end)

    describe("a quest opened from elsewhere (a search result, another addon)", function()
        -- a quest of the entry with a prerequisite, and every quest connected to it by prerequisites
        local function chainOfQuestWithParent()
            local quest
            for _, q in ipairs(ns.entries.vc.quests) do
                if #ns.ParentsOf(q) > 0 then quest = q break end
            end
            assert.is_not_nil(quest)
            local near, set, changed = {}, { [quest.id] = true }, true
            for _, q in ipairs(ns.entries.vc.quests) do near[q.id] = q end
            while changed do
                changed = false
                for _, q in ipairs(ns.entries.vc.quests) do
                    for _, parent in ipairs(ns.ParentsOf(q)) do
                        if near[parent] and (set[q.id] ~= set[parent]) then
                            set[q.id], set[parent] = true, true
                            changed = true
                        end
                    end
                end
            end
            return quest, set
        end

        it("is shown with its whole chain, lit, even when the filters would hide it", function()
            local quest, chain = chainOfQuestWithParent()
            for _, q in ipairs(ns.entries.vc.quests) do WowMock.done[q.id] = true end
            ns.char.filters.hideDone = true
            ns.UI_Refresh()
            local _, hidden = ShownNodes()
            assert.are.equal(0, hidden)

            ns.UI_OpenQuest("vc", quest.id)
            local nodes = ShownNodes()
            assert.are.equal(quest.id, ns.Detail_Current().id)
            local count = 0
            for id in pairs(chain) do
                if ns.FindQuestDef(id) and ns.FindQuestDef(id).entryId == "vc" and ns.QuestVisible(ns.FindQuestDef(id), ns.entries.vc) then
                    count = count + 1
                    assert.is_not_nil(nodes[id], "quest " .. id .. " of the chain")
                    assert.is_true(nodes[id]:GetAlpha() >= 0.5, "quest " .. id .. " is lit")
                end
            end
            assert.is_true(count > 1)
        end)

        it("a filter changed afterwards applies again", function()
            local quest = chainOfQuestWithParent()
            for _, q in ipairs(ns.entries.vc.quests) do WowMock.done[q.id] = true end
            ns.char.filters.hideDone = true
            ns.UI_OpenQuest("vc", quest.id)
            assert.is_not_nil(ShownNodes()[quest.id])
            local check = WowMock.FindByText("Hide completed"):GetParent()
            check:SetChecked(true)
            check._scripts.OnClick(check) -- touching a filter ends the exception
            assert.is_nil(ShownNodes()[quest.id])
        end)
    end)

    it("a node's frame, halo and subtitle follow its state, and the walked path is a rail of runes", function()
        local child, parent
        local vc = ns.entries.vc
        for _, q in ipairs(vc.quests) do
            for _, p in ipairs(ns.ParentsOf(q)) do
                local def = ns.FindQuestDef(p)
                if not child and def and def.entryId == "vc" and ns.QuestVisible(def, vc) and ns.QuestVisible(q, vc) then
                    child, parent = q, p
                end
            end
        end
        ns.char.filters = {} -- every quest of the tree on show
        WowMock.done[parent] = true
        ns.UI_Refresh()
        local nodes = ShownNodes()
        assert.matches("NodeBronze$", nodes[parent].frameFile)
        assert.are.equal("Completed", nodes[parent].sub._text)
        assert.is_true(nodes[parent].glowFrame:IsShown())
        local runes = WowMock.Find(function(f)
            return f._kind == "Texture" and f._shown and f._set.SetTexture and tostring(f._set.SetTexture[1]):find("RailRunes$")
        end)
        assert.is_not_nil(runes)
        WowMock.done[parent] = nil
        ns.UI_Refresh()
        local locked
        for _, b in pairs(ShownNodes()) do
            if b.status == "locked" then locked = b end
        end
        assert.is_not_nil(locked)
        assert.matches("NodeLocked$", locked.frameFile) -- rusty iron in chains, no halo
        assert.is_false(locked.glowFrame:IsShown())
        assert.are.equal("Locked", locked.sub._text)
        ns.Detail_Show(ns.FindQuestDef(parent)) -- the quest whose details are open: gold
        ns.UI_Refresh()
        assert.matches("NodeGold$", ShownNodes()[parent].frameFile)
    end)

    describe("the tree on the whole screen", function()
        it("takes the screen without the side panel, the list or the hint, and goes back as it was", function()
            ns.UI.viewSwitch.list:Click() -- even from the List view: it is always the tree
            local before = ns.UI:GetPoint(1)
            ns.UI.fullButton:Click()
            assert.is_true(ns.UI_IsTreeFullscreen())
            assert.is_true(ns.UI.treeScroll:IsShown())
            assert.is_false(ns.UI.searchPanel:IsShown())
            assert.is_false(ns.UI.listScroll:IsShown())
            assert.is_false(ns.UI.collapseButton:IsShown())
            assert.is_false(ns.UI.viewSwitch:IsShown())
            assert.is_true(ns.UI.filtersButton:IsShown()) -- the toolbar stays
            local x
            for _, p in ipairs(ns.UI.treeScroll._points) do if p[1] == "TOPLEFT" then x = p[#p - 1] end end
            assert.are.equal(10, x) -- the tree starts at the window's left edge
            ns.UI.fullButton:Click()
            assert.is_false(ns.UI_IsTreeFullscreen())
            assert.are.equal(before, (ns.UI:GetPoint(1))) -- where it was
            assert.are.equal(1, ns.UI:GetNumPoints()) -- and one anchor again, not stretched over the screen
            assert.is_true(ns.UI.listScroll:IsShown())
            assert.is_true(ns.UI_IsListMode())
        end)

        it("opening the world map (a pin, \"Map\") puts the window back to normal, or the map would open under it", function()
            ns.UI_SetTreeFullscreen(true)
            ns.Detail_Show(ns.entries.vc.quests[1])
            assert.is_true(ns.UI_IsTreeFullscreen())
            local opened
            _G.OpenWorldMap = function(map) opened = map end
            ns.ResolveZone = function() return 1429 end
            ns.SetWaypoint = function() end
            ns.ShowOnMap({ x = 10, y = 10, map = 1429 }, "Somewhere")
            _G.OpenWorldMap = nil
            assert.are.equal(1429, opened)
            assert.is_false(ns.UI_IsTreeFullscreen())
            assert.is_true(ns.UI.treeScroll:IsShown() or ns.Detail_Current() ~= nil)
            assert.are.equal(1, ns.UI:GetNumPoints()) -- the window at its own place and size, not stretched over the screen
        end)

        it("closing the window leaves the full screen", function()
            ns.UI_SetTreeFullscreen(true)
            ns.UI:Hide()
            assert.is_false(ns.UI_IsTreeFullscreen())
        end)
    end)

    it("a line under the toolbar names the filters that are on, and is not there with none", function()
        local line = ns.UI.filterSummary
        ns.char.filters = {}
        ns.UI_Refresh()
        assert.is_false(line:IsShown())
        local topBefore = ns.TREE_TOP
        ns.char.filters.hideLow, ns.char.filters.hideDone = true, true
        ns.UI_Refresh()
        assert.is_true(line:IsShown())
        assert.matches("Filters: Hide low level  |  Hide completed", line.text._text, 1, true)
        assert.is_true(ns.TREE_TOP > topBefore) -- the tree starts under the line
        ns.UI_SetSearchMode(true, "log")
        assert.is_false(line:IsShown()) -- not over the tables
    end)

    it("a drag that starts on a quest moves the view, and its release is no click", function()
        ns.UI_Refresh()
        local id, node = next((ShownNodes()))
        node._scripts.OnMouseDown(node, "LeftButton")
        node._scripts.OnDragStart(node)
        node._scripts.OnDragStop(node)
        node._scripts.OnClick(node, "LeftButton") -- the release
        assert.is_nil(ns.Detail_Current())
        node._scripts.OnMouseDown(node, "LeftButton") -- a press without moving is a click
        node._scripts.OnClick(node, "LeftButton")
        assert.are.equal(id, ns.Detail_Current().id)
    end)

    it("connections never run over a quest: they go through the gaps between them", function()
        WowMock.level = 60
        ns.char.filters = {}
        local function rect(f)
            local p = f._points[#f._points]
            return p[4], -p[5], f._w or 0, f._h or 0 -- x, y (down), width, height on the canvas
        end
        local checked = 0
        for _, d in ipairs(ns.entryList) do
            if d.category == "zones" or d.category == "dungeons" then
                ns.UI_OpenQuest(d.id, d.quests[1] and d.quests[1].id or 0)
                ns.UI_LeaveChain()
                ns.Detail_Hide()
                ns.UI_Refresh()
                local boxes = {}
                for _, b in pairs((ShownNodes())) do
                    local x, y = rect(b)
                    boxes[#boxes + 1] = { x = x + 6, y = y + 6, w = 204 - 12, h = 80 - 12 } -- inside the frame (a rail ends on its edge)
                end
                for _, t in ipairs(WowMock.FindAll(function(f)
                    return f._kind == "Texture" and f._shown and f._set.SetTexture
                        and tostring(f._set.SetTexture[1]):find("Rail[RI][ur][no]") and f._points and #f._points > 0
                end)) do
                    local x, y, w, h = rect(t)
                    for _, box in ipairs(boxes) do
                        local overlaps = x < box.x + box.w and box.x < x + w and y < box.y + box.h and box.y < y + h
                        assert.is_false(overlaps, ("%s: a rail over a quest at %d,%d"):format(d.id, box.x, box.y))
                    end
                    checked = checked + 1
                end
            end
        end
        assert.is_true(checked > 100)
    end)

    it("a locked node whose requirement is in another zone says which, in red, instead of just Locked", function()
        -- quests of its own: which entries a real one is in changes with QuestieDB's data
        ns.RegisterEntry({ id = "z900a", name = "Zone A", category = "zones" })
        ns.RegisterEntry({ id = "z900b", name = "Zone B", category = "zones" })
        ns.AddQuests("z900a", { { id = 900101, name = "Start" } })
        ns.AddQuests("z900b", { { id = 900102, name = "Continue", requires = { 900101 } } })
        ns.char.filters = {}
        ns.UI_SelectEntry("z900b")
        local node = ShownNodes()[900102]
        assert.is_not_nil(node)
        assert.is_nil(ShownNodes()[900101])
        assert.are.equal("locked", node.status)
        assert.matches("^Requires: Start", node.sub._text)
        WowMock.done[900101] = true
        ns.UI_Refresh()
        assert.are_not.equal("locked", ShownNodes()[900102].status)
        assert.is_nil(ShownNodes()[900102].sub._text:find("Requires", 1, true))
    end)

    it("a tree smaller than the view sits in its middle", function()
        local scroll = ns.UI.treeScroll
        local holder = WowMock.Find(function(f) return f._parent == scroll and f._kind == "Frame" end)
        local canvas = WowMock.Find(function(f) return f._parent == holder and f._kind == "Frame" end)
        scroll:SetSize(800, 600)
        canvas:SetSize(400, 200)
        ns.UI_SetZoom(1)
        assert.are.equal(800, holder:GetWidth())
        local _, _, _, x, y = canvas:GetPoint(1)
        assert.are.equal(200, x)
        assert.are.equal(-200, y)
        canvas:SetSize(1200, 900) -- bigger than the view: from the top-left corner
        ns.UI_SetZoom(1)
        _, _, _, x, y = canvas:GetPoint(1)
        assert.are.equal(0, x)
        assert.are.equal(0, y)
    end)

    describe("Chains only, and the Tree | List switch", function()
        local function loose()
            for _, q in ipairs(ns.entries.vc.quests) do
                if not ns.IsInChain(q) and ns.QuestVisible(q, ns.entries.vc) then return q end
            end
        end
        local function inChain()
            for _, q in ipairs(ns.entries.vc.quests) do
                if ns.IsInChain(q) and ns.QuestVisible(q, ns.entries.vc) then return q end
            end
        end

        it("Chains only hides the loose quests and keeps the chains", function()
            local single, chainQuest = loose(), inChain()
            assert.is_not_nil(single)
            ns.UI_Refresh()
            assert.is_not_nil(ShownNodes()[single.id])
            ns.char.filters.chainsOnly = true
            ns.UI_Refresh()
            assert.is_nil(ShownNodes()[single.id])
            assert.is_not_nil(ShownNodes()[chainQuest.id])
            WowMock.onQuest[single.id] = true -- the ones in the log too: they are not part of a chain
            ns.UI_Refresh()
            assert.is_nil(ShownNodes()[single.id])
        end)

        it("List shows the entry's quests in the table under the toolbar, and it is remembered", function()
            ns.UI.viewSwitch.list:Click()
            assert.are.equal("list", ns.char.entryView)
            assert.is_true(ns.UI_IsListMode())
            assert.is_true(ns.UI.searchPanel:IsShown())
            assert.are.equal("entry", ns.Search_Mode())
            assert.is_false(ns.UI.treeScroll:IsShown())
            assert.is_true(ns.UI.filtersButton:IsShown()) -- the toolbar stays
            local rows = ShownRows()
            assert.is_true(#rows > 0)
            for _, r in ipairs(rows) do assert.are.equal("vc", r.entry.id) end
            ns.UI.viewSwitch.tree:Click()
            assert.is_nil(ns.char.entryView)
            assert.is_true(ns.UI.treeScroll:IsShown())
            assert.is_false(ns.UI.searchPanel:IsShown())
        end)

        it("in the List view the toolbar's search box narrows the list to this entry's quests only", function()
            ns.UI.viewSwitch.list:Click()
            local all = #ShownRows()
            local box = WowMock.Find(function(f) return f._kind == "EditBox" and f.Instructions
                and f.Instructions._text == "Search by title" end)
            local name = ShownRows()[1].quest.name:sub(1, 6):lower()
            box:SetText(name)
            for _, h in ipairs(box._hooks.OnTextChanged) do h(box, true) end
            local rows = ShownRows()
            assert.is_true(#rows >= 1 and #rows <= all)
            for _, r in ipairs(rows) do
                assert.are.equal("vc", r.entry.id) -- never another zone's quests
                assert.matches(name, r.quest.name:lower(), 1, true)
            end
        end)

        it("the List view follows the filters, and the chain view is a tree; Back goes to the list again", function()
            ns.UI.viewSwitch.list:Click()
            ns.char.filters.chainsOnly = true
            ns.UI_Refresh()
            local single = loose()
            for _, r in ipairs(ShownRows()) do assert.are_not.equal(single.id, r.quest.id) end
            ns.char.filters.chainsOnly = nil
            local q
            for _, c in ipairs(ns.entries.vc.quests) do
                if #ns.ParentsOf(c) > 0 and ns.QuestVisible(c, ns.entries.vc) then q = c break end
            end
            ns.UI_OpenQuest("vc", q.id)
            assert.is_true(ns.UI_InChainView())
            assert.is_true(ns.UI.treeScroll:IsShown())
            ns.UI.chainBack:Click()
            assert.is_true(ns.UI_IsListMode())
            assert.is_true(ns.UI.searchPanel:IsShown())
        end)

        it("collapsed, the section you are on is marked on the parchment, with no dark box", function()
            ns.UI_SetSideCollapsed(true)
            local h = WowMock.Find(function(f) return f.cat and f.cat.id == "dungeons" and f:IsShown() end)
            assert.is_true(h.mark:IsShown())
            assert.are.equal(0, select(4, h:GetBackdropBorderColor()))
            local other = WowMock.Find(function(f) return f.cat and f.cat.id == "zones" and f:IsShown() end)
            assert.is_false(other.mark:IsShown())
            assert.are.equal(0, select(4, other:GetBackdropColor()))
        end)
    end)

    describe("the chain view", function()
        local function chained()
            for _, q in ipairs(ns.entries.vc.quests) do
                if #ns.ParentsOf(q) > 0 and ns.QuestVisible(q, ns.entries.vc) then return q end
            end
        end
        local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
        local function topY(b)
            local y
            for _, p in ipairs(b._points) do if p[1] == "TOPLEFT" then y = p[#p] end end
            return y
        end

        it("picking a quest of a chain shows that chain alone, with the way back and its name in the title", function()
            ns.UI_Refresh()
            local all = count((ShownNodes()))
            local q = chained()
            ns.UI_OpenQuest("vc", q.id)
            local nodes = ShownNodes()
            assert.is_true(ns.UI_InChainView())
            assert.is_true(count(nodes) > 1 and count(nodes) < all)
            assert.is_not_nil(nodes[q.id])
            for _, parent in ipairs(ns.ParentsOf(q)) do
                if ns.FindQuestDef(parent) and ns.FindQuestDef(parent).entryId == "vc" then assert.is_not_nil(nodes[parent]) end
            end
            assert.is_true(ns.UI.chainBack:IsShown())
            assert.matches("  %-  ", ns.UI.header:GetText())
        end)

        it("Back shows the whole tree again, the chosen quest's path lit and the rest dimmed", function()
            local q = chained()
            ns.UI_OpenQuest("vc", q.id)
            local inChain = count((ShownNodes()))
            ns.UI.chainBack:Click()
            assert.is_false(ns.UI_InChainView())
            assert.is_false(ns.UI.chainBack:IsShown())
            assert.are.equal(q.id, ns.Detail_Current().id)
            local nodes = ShownNodes()
            assert.is_true(count(nodes) > inChain)
            local dimmed = false
            for id, b in pairs(nodes) do
                if id ~= q.id and b:GetAlpha() < 0.6 then dimmed = true end
            end
            assert.is_true(dimmed)
        end)

        it("a click on a quest of a chain in the tree opens the chain view; another entry leaves it", function()
            ns.UI_Refresh()
            local q = chained()
            local node = (ShownNodes())[q.id]
            node._scripts.OnClick(node, "LeftButton")
            assert.is_true(ns.UI_InChainView())
            assert.are.equal(q.id, ns.Detail_Current().id)
            local other = WowMock.Find(function(f) return f.entry and f.entry.id ~= "vc" and f:IsShown() end)
            other:Click()
            assert.is_false(ns.UI_InChainView())
        end)

        it("survives the late notice of the search box emptied by the addon; typing in it leaves the chain view", function()
            local q = chained()
            ns.UI_OpenQuest("vc", q.id)
            local box = WowMock.Find(function(f) return f._kind == "EditBox" and f.Instructions
                and f.Instructions._text == "Search by title" end)
            for _, h in ipairs(box._hooks.OnTextChanged) do h(box, false) end -- the game tells of SetText("") later
            assert.is_true(ns.UI_InChainView())
            box:SetText("wolf")
            for _, h in ipairs(box._hooks.OnTextChanged) do h(box, true) end
            assert.is_false(ns.UI_InChainView())
        end)

        it("Back sits in the toolbar after the filters, not over the tree", function()
            local q = chained()
            ns.UI_OpenQuest("vc", q.id)
            local _, backTo, _, backX, backY = ns.UI.chainBack:GetPoint(1)
            local _, filtersTo, _, filtersX, filtersY = ns.UI.filtersButton:GetPoint(1)
            assert.are.equal(filtersTo, backTo) -- placed like the toolbar's own controls
            assert.are_not.equal(ns.UI.treeScroll, backTo)
            -- after the filters (and the Tree | List switch): on their line, or on the next one when it doesn't fit
            assert.is_true(backY < filtersY or (backY == filtersY and backX > filtersX))
            ns.UI.chainBack:Click() -- and gone with the chain view
            assert.is_false(ns.UI.chainBack:IsShown())
        end)

        it("reads top to bottom: a quest sits below the quest it requires", function()
            local q = chained()
            ns.UI_OpenQuest("vc", q.id)
            local nodes = ShownNodes()
            for _, parent in ipairs(ns.ParentsOf(q)) do
                if nodes[parent] then assert.is_true(topY(nodes[q.id]) < topY(nodes[parent])) end
            end
        end)

        it("crosses entries: a chain that runs from one zone into another shows whole", function()
            ns.RegisterEntry({ id = "z900a", name = "Zone A", category = "zones" })
            ns.RegisterEntry({ id = "z900b", name = "Zone B", category = "zones" })
            ns.AddQuests("z900a", { { id = 900101, name = "Start" } })
            ns.AddQuests("z900b", { { id = 900102, name = "Continue", requires = { 900101 } } })
            ns.UI_OpenQuest("z900a", 900101)
            assert.is_true(ns.UI_InChainView())
            local nodes = ShownNodes()
            assert.is_not_nil(nodes[900101])
            assert.is_not_nil(nodes[900102])
        end)
    end)

    it("the search replaces the tree and picking an entry closes it", function()
        ns.UI_SetSearchMode(true)
        assert.is_false(ns.UI.treeScroll:IsShown())
        assert.is_true(ns.UI.searchPanel:IsShown())
        ns.UI_OpenQuest("vc", ns.entries.vc.quests[1].id)
        assert.is_true(ns.UI.treeScroll:IsShown())
        assert.is_false(ns.UI.searchPanel:IsShown())
    end)

    it("the wheel changes the zoom and it is saved; SetZoom clamps it", function()
        local scroll = ns.UI.treeScroll
        scroll._scripts.OnMouseWheel(scroll, 1)
        assert.is_true(ns.char.zoom > 1)
        ns.UI_SetZoom(10)
        assert.are.equal(1.6, ns.char.zoom)
        ns.UI_SetZoom(0)
        assert.are.equal(0.35, ns.char.zoom)
    end)

    describe("the nodes' text at each zoom", function()
        local function aNode()
            local byId = ShownNodes()
            local _, b = next(byId)
            return b
        end
        after_each(function() ns.UI_SetZoom(1) end)

        it("shows the whole plate at 100%", function()
            local b = aNode()
            assert.are.equal(11, select(2, b.text:GetFont()))
            assert.is_true(b.sub:IsShown())
            assert.is_true(b.xp:IsShown())
        end)

        it("zoomed out, shows the title alone, bigger and on up to two lines", function()
            ns.UI_SetZoom(0.5)
            local b = aNode()
            assert.are.equal(20, select(2, b.text:GetFont())) -- 10 on screen
            assert.is_false(b.sub:IsShown())
            assert.is_false(b.xp:IsShown())
            assert.is_false(b.money:IsShown())
            for _, icon in ipairs(b.icons) do assert.is_false(icon:IsShown()) end
            assert.is_true(b.text._set.SetWordWrap[1])
            assert.are.equal(2, b.text._set.SetMaxLines[1])
        end)

        it("the title grows only until two lines fill the plate", function()
            assert.are.equal(22, ns.UI_NodeTitleSize(0.35))
            assert.are.equal(11, ns.UI_NodeTitleSize(0.8))
        end)

        it("zooming back in brings the plate back", function()
            ns.UI_SetZoom(0.4)
            ns.UI_SetZoom(1)
            local b = aNode()
            assert.are.equal(11, select(2, b.text:GetFont()))
            assert.is_true(b.sub:IsShown())
            assert.is_false(b.text._set.SetWordWrap[1])
        end)
    end)

    describe("the tree's scroll bar", function()
        local scroll, canvas, holder
        -- where the tree ends on the right: -8 without the bar, -32 with it
        local function right()
            local x
            for _, p in ipairs(scroll._points) do if p[1] == "BOTTOMRIGHT" then x = p[#p - 1] end end
            return x
        end
        local function rangeChanged() for _, h in ipairs(scroll._hooks.OnScrollRangeChanged) do h(scroll) end end

        before_each(function()
            scroll = ns.UI.treeScroll
            holder = WowMock.Find(function(f) return f._parent == scroll and f._kind == "Frame" end)
            canvas = WowMock.Find(function(f) return f._parent == holder and f._kind == "Frame" end)
            scroll:SetHeight(300)
        end)

        it("the scroll child is as big as the scaled canvas, so the client lets the scroll reach the end", function()
            assert.are.equal(holder, scroll._scrollChild)
            canvas:SetSize(1000, 800)
            ns.UI_SetZoom(1.6)
            assert.are.equal(1600, holder:GetWidth())
            assert.are.equal(1280, holder:GetHeight())
            ns.UI_SetZoom(0.5)
            assert.are.equal(500, holder:GetWidth())
            assert.are.equal(400, holder:GetHeight())
        end)

        it("is not there when the tree fits, and the tree takes its room", function()
            canvas:SetHeight(200)
            rangeChanged()
            assert.are.equal(-8, right())
        end)

        it("shows when the tree is taller than the view, and the tree leaves room for it", function()
            canvas:SetHeight(900)
            rangeChanged()
            assert.are.equal(-32, right())
            canvas:SetHeight(200)
            rangeChanged()
            assert.are.equal(-8, right())
        end)

        it("counts the zoom: the client's own range ignores the canvas scale", function()
            canvas:SetHeight(900)
            ns.UI_SetZoom(0.35) -- 900 * 0.35 = 315: still taller than the 300 view
            assert.are.equal(-32, right())
            canvas:SetHeight(500)
            ns.UI_SetZoom(0.35) -- 175: fits
            assert.are.equal(-8, right())
            ns.UI_SetZoom(1.6) -- 800: does not
            assert.are.equal(-32, right())
        end)

        it("the quest drawer sits on the right edge, and the tree ends at its left with or without its bar", function()
            local detail = WowMock.Find(function(f) return f.layoutButtons end)
            local function detailRight()
                local x
                for _, p in ipairs(detail._points) do if p[1] == "BOTTOMRIGHT" then x = p[#p - 1] end end
                return x
            end
            -- Opening a quest lays the tree out again and sizes the canvas from
            -- its real content, so the height is set after it, not before:
            -- how tall the Deadmines tree really is changes with the data.
            ns.UI_OpenQuest("vc", ns.entries.vc.quests[1].id)
            assert.are.equal(340, detail:GetWidth())
            canvas:SetHeight(200)
            rangeChanged()
            assert.are.equal(-8, detailRight())
            assert.are.equal(-(8 + 348), right())
            canvas:SetHeight(900)
            rangeChanged()
            assert.are.equal(-8, detailRight())
            assert.are.equal(-(32 + 348), right())
            ns.Detail_Hide() -- closed, the tree takes the room back
            assert.are.equal(-32, right())
        end)
    end)

    describe("transparency while moving", function()
        local function tick() for _ = 1, 60 do ns.UI._scripts.OnUpdate(ns.UI, 0.1) end end

        it("turns translucent when walking and opaque when stopping", function()
            WowMock.speed = 7
            tick()
            assert.near(0.5, ns.UI:GetAlpha(), 0.02)
            WowMock.speed = 0
            tick()
            assert.near(1, ns.UI:GetAlpha(), 0.02)
        end)

        it("on a flight path it stays opaque: the trip is for reading it", function()
            WowMock.speed, WowMock.onTaxi = 25, true
            tick()
            WowMock.onTaxi = false
            assert.near(1, ns.UI:GetAlpha(), 0.02)
            WowMock.speed = 7 -- and back on foot it fades again
            tick()
            assert.near(0.5, ns.UI:GetAlpha(), 0.02)
            WowMock.speed = 0
        end)

        it("stays opaque with the cursor over it", function()
            WowMock.speed = 7
            ns.UI._mouseOver = true
            tick()
            assert.near(1, ns.UI:GetAlpha(), 0.02)
        end)

        it("with the speed hidden by the game (combat) it doesn't change", function()
            WowMock.speed = 7
            _G.issecretvalue = function() return true end
            tick()
            _G.issecretvalue = nil
            assert.near(1, ns.UI:GetAlpha(), 0.02)
        end)
    end)

    it("the gear sits above the window's border", function()
        local gear = WowMock.Find(function(f) return f._set.SetNormalTexture and tostring(f._set.SetNormalTexture[1]):find("Gear") end)
        assert.is_not_nil(gear)
        gear:Click()
        assert.is_true(_G.CompletaoPreferencesFrame:IsShown())
    end)

    it("a solid backing sits over the template's see-through background", function()
        local backing = WowMock.Find(function(f)
            return f._kind == "Texture" and f._parent == ns.UI and f._set.SetColorTexture and f._set.SetColorTexture[4] == 1
        end)
        assert.is_not_nil(backing)
    end)

    describe("opacity at rest", function()
        local function settle()
            for _ = 1, 60 do ns.UI._scripts.OnUpdate(ns.UI, 0.1) end
        end
        after_each(function()
            ns.char.windowAlpha, ns.char.fadeAlpha, WowMock.speed = nil, nil, 0
            settle()
        end)

        it("the window rests at its own opacity", function()
            ns.char.windowAlpha = 0.6
            settle()
            assert.near(0.6, ns.UI:GetAlpha(), 0.02)
        end)

        it("moving fades from it, never above it", function()
            ns.char.windowAlpha = 0.4
            WowMock.speed = 7
            settle()
            assert.near(0.4, ns.UI:GetAlpha(), 0.02) -- 50 % while moving would be above the resting 40 %
            ns.char.windowAlpha, ns.char.fadeAlpha = 0.9, 0.3
            settle()
            assert.near(0.3, ns.UI:GetAlpha(), 0.02)
        end)

        it("with the cursor over it, it goes back to its resting opacity", function()
            ns.char.windowAlpha, ns.char.fadeAlpha = 0.8, 0.3
            WowMock.speed = 7
            ns.UI._mouseOver = true
            settle()
            assert.near(0.8, ns.UI:GetAlpha(), 0.02)
            ns.UI._mouseOver = false
        end)
    end)

    describe("opacity in combat", function()
        local function settle()
            for _ = 1, 60 do ns.UI._scripts.OnUpdate(ns.UI, 0.1) end
        end
        after_each(function() WowMock.inCombat, WowMock.speed = false, 0 end)

        it("fades to its own setting in combat, and is opaque by default", function()
            WowMock.inCombat = true
            settle()
            assert.near(1, ns.UI:GetAlpha(), 0.02)
            ns.char.fadeAlphaCombat = 0.4
            settle()
            assert.near(0.4, ns.UI:GetAlpha(), 0.02)
            WowMock.inCombat = false
            settle()
            assert.near(1, ns.UI:GetAlpha(), 0.02)
            ns.char.fadeAlphaCombat = nil
        end)

        it("with the mouse over it stays opaque, and moving in combat takes the lower of the two", function()
            ns.char.fadeAlphaCombat, ns.char.fadeAlpha = 0.4, 0.7
            WowMock.inCombat, WowMock.speed = true, 7
            settle()
            assert.near(0.4, ns.UI:GetAlpha(), 0.02)
            ns.UI._mouseOver = true
            settle()
            assert.near(1, ns.UI:GetAlpha(), 0.02)
            ns.UI._mouseOver = false
            ns.char.fadeAlphaCombat, ns.char.fadeAlpha = nil, nil
        end)
    end)

    describe("click-through", function()
        local function tick() ns.UI._scripts.OnUpdate(ns.UI, 0.1) end
        local function anyChild()
            return WowMock.Find(function(f) return f._kind == "Button" and f._parent == ns.UI.headerBar and f._scripts.OnClick end)
        end
        before_each(function()
            ns.UI:EnableMouse(true)
            ns.char.clickThroughCombat, ns.char.clickThroughMoving = nil, nil
            WowMock.inCombat, WowMock.speed = false, 0
        end)
        after_each(function() WowMock.inCombat, WowMock.speed = false, 0 end)

        it("does nothing unless the preference is on", function()
            WowMock.inCombat = true
            tick()
            assert.is_true(ns.UI:IsMouseEnabled())
        end)

        it("in combat, when asked to: the window and what is in it stop taking the mouse, and get it back after", function()
            ns.char.clickThroughCombat = true
            local child = anyChild()
            child:EnableMouse(true)
            WowMock.inCombat = true
            tick()
            assert.is_false(ns.UI:IsMouseEnabled())
            assert.is_false(child:IsMouseEnabled())
            WowMock.inCombat = false
            tick()
            assert.is_true(ns.UI:IsMouseEnabled())
            assert.is_true(child:IsMouseEnabled())
        end)

        it("while moving is a separate setting", function()
            ns.char.clickThroughCombat = true
            WowMock.speed = 7
            tick()
            assert.is_true(ns.UI:IsMouseEnabled())
            ns.char.clickThroughMoving = true
            tick()
            assert.is_false(ns.UI:IsMouseEnabled())
            WowMock.speed = 0
            tick()
            assert.is_true(ns.UI:IsMouseEnabled())
        end)

        it("click-through while moving doesn't apply on a flight path", function()
            ns.char.clickThroughMoving = true
            WowMock.speed, WowMock.onTaxi = 25, true
            tick()
            assert.is_true(ns.UI:IsMouseEnabled())
            WowMock.onTaxi = false
            tick()
            assert.is_false(ns.UI:IsMouseEnabled())
            WowMock.speed = 0
        end)

        it("while click-through the mouse over it doesn't make it opaque", function()
            ns.char.clickThroughCombat, ns.char.fadeAlphaCombat = true, 0.4
            WowMock.inCombat = true
            ns.UI._mouseOver = true
            for _ = 1, 60 do tick() end
            assert.near(0.4, ns.UI:GetAlpha(), 0.02)
            ns.UI._mouseOver = false
            ns.char.fadeAlphaCombat = nil
        end)

        it("closing the window gives the mouse back", function()
            ns.char.clickThroughCombat = true
            WowMock.inCombat = true
            tick()
            ns.UI:Hide()
            assert.is_true(ns.UI:IsMouseEnabled())
        end)
    end)

    describe("open with the quest log", function()
        before_each(function()
            ns.UI:Hide()
            ns.char.openWithQuestLog = true
            _G.QuestLogFrame = WowMock.NewFrame("Frame", "QuestLogFrame")
            QuestLogFrame:Hide()
        end)

        local function logShown(v)
            QuestLogFrame:SetShown(v)
            ns.UI_QuestLogChanged()
        end

        it("turned off does nothing", function()
            ns.char.openWithQuestLog = nil
            logShown(true)
            assert.is_false(ns.UI:IsShown())
        end)

        it("opening the log opens it and closing the log closes it", function()
            logShown(true)
            assert.is_true(ns.UI:IsShown())
            logShown(false)
            assert.is_false(ns.UI:IsShown())
        end)

        it("if it was already opened by hand, closing the log doesn't close it", function()
            ns.UI:Show()
            logShown(true)
            logShown(false)
            assert.is_true(ns.UI:IsShown())
        end)

        it("selecting a known quest in the log opens it in its tree", function()
            ns.UI:Show()
            ns.UI_SetSearchMode(true, "log")
            ns.UI_QuestSelected(ns.entries.vc.quests[1].id)
            assert.are.equal("tree", ns.char.view)
        end)

        it("ignores the game's log echoing our own selection changes, for a while", function()
            ns.UI:Show()
            ns.UI_SetSearchMode(true, "log")
            WowMock.time = 100
            ns.MuteQuestSelect() -- e.g. reading a quest's text from the log
            ns.UI_QuestSelected(ns.entries.vc.quests[1].id)
            assert.are.equal("log", ns.char.view)
            WowMock.time = 102
            ns.UI_QuestSelected(ns.entries.vc.quests[1].id)
            assert.are.equal("tree", ns.char.view)
        end)

        describe("a click on a title of the classic log", function()
            local function button(id) return { GetID = function() return id end } end
            before_each(function()
                ns.UI:Show()
                ns.UI_SetSearchMode(true, "log")
                WowMock.log = { { isHeader = true, title = "Zone" }, { title = "Quest", questID = ns.entries.vc.quests[1].id } }
            end)
            after_each(function()
                WowMock.log = {}
                _G.IsModifiedClick = nil
            end)

            it("opens the quest clicked in its tree", function()
                ns.UI_QuestLogTitleClicked(button(2), "LeftButton")
                assert.are.equal("tree", ns.char.view)
            end)

            it("a header, a right click or a shift click (a chat link) opens nothing", function()
                ns.UI_QuestLogTitleClicked(button(1), "LeftButton")
                ns.UI_QuestLogTitleClicked(button(2), "RightButton")
                _G.IsModifiedClick = function() return true end
                ns.UI_QuestLogTitleClicked(button(2), "LeftButton")
                assert.are.equal("log", ns.char.view)
            end)

            it("the game or another addon changing the selection opens nothing", function()
                _G.C_QuestLog.SetSelectedQuest(ns.entries.vc.quests[1].id)
                if _G.QuestLog_SetSelection then _G.QuestLog_SetSelection(2) end
                assert.are.equal("log", ns.char.view)
            end)
        end)

        it("selecting a quest does nothing when the option is off", function()
            ns.UI:Show()
            ns.UI_SetSearchMode(true, "log")
            ns.char.openWithQuestLog = nil
            ns.UI_QuestSelected(ns.entries.vc.quests[1].id)
            assert.are.equal("log", ns.char.view)
        end)
    end)

    describe("double click on the header bar", function()
        local function click()
            WowMock.Fire(ns.UI, "OnMouseDown", "LeftButton")
            WowMock.Fire(ns.UI, "OnMouseUp", "LeftButton")
        end

        before_each(function() ns.UI.headerBar._mouseOver = true end)

        it("minimizes the window, and again restores it", function()
            WowMock.time = 10
            click()
            assert.is_falsy(ns.UI.minimized)
            WowMock.time = 10.2
            click()
            assert.is_true(ns.UI.minimized)
            WowMock.time = 11
            click()
            WowMock.time = 11.1
            click()
            assert.is_false(ns.UI.minimized)
        end)

        it("two clicks far apart, a drag, or clicks below the bar are no double click", function()
            WowMock.time = 10
            click()
            WowMock.time = 11
            click()
            assert.is_falsy(ns.UI.minimized)
            WowMock.time = 11.1
            WowMock.Fire(ns.UI, "OnMouseDown", "LeftButton")
            WowMock.Fire(ns.UI, "OnDragStart", "LeftButton")
            WowMock.Fire(ns.UI, "OnMouseUp", "LeftButton")
            assert.is_falsy(ns.UI.minimized)
            ns.UI.headerBar._mouseOver = false
            WowMock.time = 12
            click()
            WowMock.time = 12.1
            click()
            assert.is_falsy(ns.UI.minimized)
        end)
    end)
end)
