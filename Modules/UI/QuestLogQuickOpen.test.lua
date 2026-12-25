dofile("setupTests.lua")

describe("QuestLogQuickOpen", function()
    local ns, opened

    local function loadModule()
        WowMock.Reset()
        opened = nil
        _G.IsAltKeyDown = function() return false end
        _G.IsShiftKeyDown = function() return false end
        _G.IsControlKeyDown = function() return false end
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
                "Modules/UI/QuestLogQuickOpen.lua",
            },
        })
        ns.UI_ShowQuest = function(id) opened = id; return true end
        ns.Print = function() end
        ns.REWARDS = {
            [101] = { xp = 1000 },
            [102] = { xp = 2500 },
            [103] = { xp = 1200 },
            [104] = { xp = 1500, items = { 9999 } },
        }
        ns.RegisterEntry({ id = "z1", name = "Ironforge", category = "zones" })
        ns.AddQuests("z1", {
            { id = 101, name = "Chain Start", level = 20 },
            { id = 102, name = "Chain Follow-up", level = 21, requires = { 101 } },
            { id = 103, name = "Solo Quest", level = 20 },
            { id = 104, name = "Pending Item Quest", level = 20 },
        })
        return ns
    end

    it("opens Completao on Alt+Click in QuestMapFrame, and ignores plain clicks", function()
        loadModule()
        ns.QuestLogQuickOpen_OnMapDetails(101)
        assert.is_nil(opened)

        _G.IsAltKeyDown = function() return true end
        ns.QuestLogQuickOpen_OnMapDetails(101)
        assert.are.equal(101, opened)
    end)

    it("ignores Alt+Shift+Click so modified clicks do not conflict", function()
        loadModule()
        _G.IsAltKeyDown = function() return true end
        _G.IsShiftKeyDown = function() return true end
        ns.QuestLogQuickOpen_OnMapDetails(101)
        assert.is_nil(opened)
    end)

    it("appends a one-line verdict to the quest row hover tooltip only when owned by the row", function()
        loadModule()
        local doubles = {}
        local row1, row3, other = { questID = 101 }, { questID = 103 }, {}
        local currentOwner = other
        GameTooltip.GetOwner = function() return currentOwner end
        GameTooltip.AddDoubleLine = function(_, left, right) doubles[#doubles + 1] = { left, right } end

        -- Tooltip belongs to another frame: do not append
        ns.QuestLogQuickOpen_OnMapTitleEnter(row1)
        assert.are.same({}, doubles)

        currentOwner = row1
        ns.QuestLogQuickOpen_OnMapTitleEnter(row1)
        assert.are.same({ { "Completao!!", "CHAIN (1 FOLLOW-UP)" } }, doubles)

        doubles = {}
        currentOwner = row3
        ns.QuestLogQuickOpen_OnMapTitleEnter(row3)
        assert.are.same({ { "Completao!!", "STANDALONE QUEST" } }, doubles)
    end)

    it("adds Show in Completao!! to the QuestMapFrame right-click menu with click and tooltip", function()
        loadModule()
        local created
        local root = {
            CreateButton = function(_, label, onClick)
                local btn = { label = label, onClick = onClick }
                btn.SetTooltip = function(_, fn) btn.tooltipFn = fn end
                created = btn
                return btn
            end,
        }

        ns.QuestLogQuickOpen_ModifyMenu({ questID = 101 }, root)
        assert.is_not_nil(created)
        assert.are.equal("Show in Completao!!", created.label)

        created.onClick()
        assert.are.equal(101, opened)

        local lines = {}
        local tip = {
            AddLine = function(_, text) lines[#lines + 1] = text end,
            AddDoubleLine = function(_, left, right) lines[#lines + 1] = left .. " " .. right end,
        }
        created.tooltipFn(tip)
        assert.are.equal("Completao!!", lines[1])
        assert.are.equal("CHAIN (1 FOLLOW-UP)", lines[2])
    end)

    it("caches hover lookups, resets when filters change, and skips caching while items are pending", function()
        loadModule()
        local calls = 0
        local realAnalyze = ns.AnalyzeQuestOffer
        ns.AnalyzeQuestOffer = function(id)
            calls = calls + 1
            return realAnalyze(id)
        end

        local row1, row4 = { questID = 101 }, { questID = 104 }
        local currentOwner = row1
        GameTooltip.GetOwner = function() return currentOwner end
        GameTooltip.AddDoubleLine = function() end

        -- Cached across repeated hovers
        ns.QuestLogQuickOpen_OnMapTitleEnter(row1)
        ns.QuestLogQuickOpen_OnMapTitleEnter(row1)
        assert.are.equal(1, calls)

        -- Cache invalidates when otherFaction or Consolidated changes
        ns.char = { filters = { otherFaction = true } }
        ns.QuestLogQuickOpen_OnMapTitleEnter(row1)
        assert.are.equal(2, calls)

        ns.Consolidated = function() return true end
        ns.QuestLogQuickOpen_OnMapTitleEnter(row1)
        assert.are.equal(3, calls)

        -- Quest with uncached reward item is not cached until item resolves
        currentOwner = row4
        ns.QuestLogQuickOpen_OnMapTitleEnter(row4)
        ns.QuestLogQuickOpen_OnMapTitleEnter(row4)
        assert.are.equal(5, calls)

        WowMock.items[9999] = { name = "Loaded Blade", quality = 3 }
        ns.QuestLogQuickOpen_OnMapTitleEnter(row4)
        ns.QuestLogQuickOpen_OnMapTitleEnter(row4)
        assert.are.equal(6, calls)
    end)

    it("opens Completao on Alt+Click in the classic Quest Log via ns.QuestLogButtonQuestID", function()
        loadModule()
        ns.QuestLogButtonQuestID = function(btn) return btn and btn.questID end
        local btn = { questID = 101 }

        ns.QuestLogQuickOpen_OnClassicClick(btn, "LeftButton")
        assert.is_nil(opened)

        _G.IsAltKeyDown = function() return true end
        ns.QuestLogQuickOpen_OnClassicClick(btn, "RightButton")
        assert.is_nil(opened)

        ns.QuestLogQuickOpen_OnClassicClick(btn, "LeftButton")
        assert.are.equal(101, opened)
    end)
end)
