dofile("setupTests.lua")

describe("QuestOfferPreview", function()
    local ns

    local function loadWithFixtures()
        WowMock.Reset()
        ns = LoadAddon({
            files = {
                "Modules/Core/Flavor.lua",
                "Modules/Core/QuestLogCompat.lua",
                "Modules/Database/Entries.lua",
                "Modules/Settings/Settings.lua",
                "Modules/Quest/AccountProgress.lua",
                "Modules/Quest/QuestState.lua",
                "Modules/Graph/Graph.lua",
                "Modules/UI/Theme.lua",
                "Modules/UI/QuestOfferPreview.lua",
            },
        })
        ns.UI_ShowQuest = function() return true end
        ns.Print = function() end
        ns.REWARDS = {
            [101] = { xp = 470 },
            [102] = { xp = 2500 },
            [201] = { xp = 710 },
            [202] = { xp = 1800 },
            [203] = { xp = 3200, items = { 5001 } },
            [301] = { xp = 1000, items = { 5002 } },
            [302] = { xp = 2000, items = { 5002 } },
            [303] = { xp = 3500 },
            [401] = { xp = 500 },
            [501] = { xp = 1500 },
            [601] = { xp = 1500, items = { 9999 } },
        }
        WowMock.items[5001] = { name = "Blue Blade", quality = 3 }
        WowMock.items[5002] = { name = "Green Boots", quality = 2 }

        ns.RegisterEntry({ id = "z1", name = "Ironforge", category = "zones" })
        ns.AddQuests("z1", {
            { id = 101, name = "Long Delivery", level = 15, start = { area = 1537 }, finish = { area = 1657 } },
            { id = 102, name = "Local Task", level = 15, start = { area = 1537 }, finish = { area = 1537 } },
            { id = 201, name = "Breadcrumb", level = 35, breadcrumbFor = 202, start = { area = 1537 }, finish = { area = 38 } },
            { id = 202, name = "Target Start", level = 38, start = { area = 38 }, finish = { area = 38 } },
            { id = 203, name = "Dungeon Finale", level = 42, requires = { 202 }, start = { area = 38 }, finish = { area = 38 } },
            { id = 301, name = "Branch Root", level = 20, start = { area = 1 }, finish = { area = 1 } },
            { id = 302, name = "Choice A", level = 21, requires = { 301 }, exclusiveTo = { 303 } },
            { id = 303, name = "Choice B", level = 21, requires = { 301 }, exclusiveTo = { 302 } },
            { id = 401, name = "Horde Breadcrumb", level = 20, breadcrumbFor = 402 },
            { id = 402, name = "Horde Target", level = 20, faction = "Horde" },
            { id = 501, name = "Warsong Mission", level = 25, dungeon = "wsg" },
            { id = 601, name = "Uncached Reward", level = 20 },
        })

        -- Register quest 203 in a dungeon entry *after* the zone entry to verify multi-entry detection
        ns.RegisterEntry({ id = "ulda", name = "Uldaman", category = "dungeons" })
        ns.AddQuests("ulda", {
            { id = 203, name = "Dungeon Finale", level = 42, requires = { 202 } },
        })

        ns.RegisterEntry({ id = "wsg", name = "Warsong Gulch", category = "battlegrounds" })
        return ns
    end

    it("flags a low-XP cross-zone quest with no follow-ups as a cross-zone dead end", function()
        loadWithFixtures()
        local info = ns.AnalyzeQuestOffer(101)
        assert.are.equal("CROSS-ZONE DEAD END", info.verdict)
        assert.is_true(info.crossZone)
        assert.are.equal(0, #info.followups)
    end)

    it("flags a same-zone quest with no follow-ups as standalone", function()
        loadWithFixtures()
        local info = ns.AnalyzeQuestOffer(102)
        assert.are.equal("STANDALONE QUEST", info.verdict)
        assert.is_false(info.crossZone)
    end)

    it("detects skippable breadcrumbs and summarizes destination chain and dungeon unlocks", function()
        loadWithFixtures()
        local info = ns.AnalyzeQuestOffer(201)
        assert.are.equal("SKIPPABLE BREADCRUMB", info.verdict)
        assert.is_not_nil(info.breadcrumbTarget)
        assert.are.equal(202, info.breadcrumbTarget.id)
        assert.are.equal(2, info.breadcrumbTarget.chainCount)
        assert.are.equal(5000, info.breadcrumbTarget.chainXP)
        assert.are.same({ "Uldaman" }, info.breadcrumbTarget.unlocks)
    end)

    it("hides breadcrumb targets belonging to the opposite faction", function()
        loadWithFixtures()
        local info = ns.AnalyzeQuestOffer(401)
        assert.are.equal("SKIPPABLE BREADCRUMB", info.verdict)
        assert.is_nil(info.breadcrumbTarget)
    end)

    it("detects dungeon chains even when the zone copy is registered first", function()
        loadWithFixtures()
        local info = ns.AnalyzeQuestOffer(202)
        assert.are.equal("DUNGEON CHAIN", info.verdict)
        assert.is_true(info.importantNames["Uldaman"])
        assert.are.equal(1, #info.followups)
        assert.are.equal(5000, info.totalXP)
        assert.are.equal(38, info.minLevel)
        assert.are.equal(42, info.maxLevel)
    end)

    it("respects battleground category when q.dungeon points to a battleground entry", function()
        loadWithFixtures()
        local info = ns.AnalyzeQuestOffer(501)
        assert.are.equal("BATTLEGROUND CHAIN", info.verdict)
        assert.is_true(info.importantNames["Warsong Gulch"])
    end)

    it("collapses mutually exclusive follow-ups instead of double-counting them", function()
        loadWithFixtures()
        local info = ns.AnalyzeQuestOffer(301)
        assert.are.equal(1, #info.followups)
        assert.are.equal(303, info.followups[1].id)
        assert.are.equal(4500, info.totalXP)
    end)

    it("deduplicates identical reward items across chain steps", function()
        loadWithFixtures()
        ns.FindQuestDef(302).exclusiveTo = nil
        ns.FindQuestDef(303).exclusiveTo = nil
        local info = ns.AnalyzeQuestOffer(301)
        local count = 0
        for _, item in ipairs(info.items) do
            if item.id == 5002 then count = count + 1 end
        end
        assert.are.equal(1, count)
    end)

    it("shows on QUEST_DETAIL and hides on QUEST_FINISHED", function()
        loadWithFixtures()
        _G.GetQuestID = function() return 202 end
        FireEvent("QUEST_DETAIL")
        local panel = ns.QuestOfferPreview_Frame()
        assert.is_not_nil(panel)
        assert.is_true(panel:IsShown())
        assert.are.equal("DUNGEON CHAIN", panel.verdictFS:GetText())

        FireEvent("QUEST_FINISHED")
        assert.is_false(panel:IsShown())
    end)

    it("only refreshes on GET_ITEM_INFO_RECEIVED for pending reward item ids", function()
        loadWithFixtures()
        _G.GetQuestID = function() return 601 end
        FireEvent("QUEST_DETAIL")
        local panel = ns.QuestOfferPreview_Frame()
        local before = WowMock.requestedItems
        -- Unrelated item event should not trigger a re-render or extra item request
        FireEvent("GET_ITEM_INFO_RECEIVED", 12345)
        assert.are.equal(before, WowMock.requestedItems)
        -- Failed item load should not trigger an extra request
        FireEvent("GET_ITEM_INFO_RECEIVED", 9999, false)
        assert.are.equal(before, WowMock.requestedItems)
        -- Resolving the actual pending item updates the panel
        WowMock.items[9999] = { name = "Resolved Ring", quality = 3 }
        FireEvent("GET_ITEM_INFO_RECEIVED", 9999, true)
        assert.is_true(panel.itemRows[1]:IsShown())
    end)

    it("does not show on QUEST_DETAIL when disabled in preferences", function()
        loadWithFixtures()
        ns.char = { questOfferPreview = false }
        _G.GetQuestID = function() return 202 end
        FireEvent("QUEST_DETAIL")
        local panel = ns.QuestOfferPreview_Frame()
        assert.is_true(panel == nil or not panel:IsShown())
    end)
end)
