dofile("setupTests.lua")

describe("TurnInRoute", function()
    local ns, calls

    -- where each quest's turn-in NPC stands in the world (continent, x, y), by NPC
    local world = {
        ["Farmer Bob"] = { 1, 100, 0 },
        ["Hunter Ann"] = { 1, 30, 0 },
        ["Watcher Bo"] = { 1, 300, 0 },
        ["Sailor Sue"] = { 2, 0, 0 },
    }

    local function inLog(id, ready)
        WowMock.onQuest[id] = true
        WowMock.readyForTurnIn[id] = ready or nil
        WowMock.objectives[id] = { { text = "Thing: 1/1", finished = ready, numFulfilled = 1, numRequired = 1 } }
        WowMock.log[#WowMock.log + 1] = { questID = id, title = "Quest " .. id, level = 20 }
    end

    local function withNavegao()
        calls = {}
        _G.NavegaoAPI = {
            NavigateTo = function(map, x, y, title) calls[#calls + 1] = { "go", map, x, y, title } return true end,
            AddStop = function(map, x, y, title) calls[#calls + 1] = { "add", map, x, y, title } return true end,
            ShowPanel = function() calls.shown = true end,
        }
    end

    before_each(function()
        WowMock.Reset()
        _G.NavegaoAPI, _G.CompletaoTurnInFrame = nil, nil
        WowMock.maps[1429] = { name = "Area12", mapType = Enum.UIMapType.Zone }
        ns = LoadAddon()
        ns.RegisterEntry({ id = "z", name = "Zone", category = "zones" })
        ns.AddQuests("z", {
            { id = 999001, name = "Pest Control", level = 20, finish = { npc = "Farmer Bob", area = 12, x = 20, y = 21 },
                steps = { { name = "Thing", area = 12, x = 10, y = 10 } } },
            { id = 999002, name = "Fox Hunt", level = 20, finish = { npc = "Hunter Ann", area = 12, x = 31, y = 32 },
                steps = { { name = "Thing", area = 12, x = 10, y = 10 } } },
            { id = 999003, name = "Owl Watch", level = 20, finish = { npc = "Watcher Bo", area = 12, x = 81, y = 82 },
                steps = { { name = "Thing", area = 12, x = 10, y = 10 } } },
            { id = 999004, name = "Fish Tale", level = 20, finish = { npc = "Sailor Sue", area = 12, x = 50, y = 50 },
                steps = { { name = "Thing", area = 12, x = 10, y = 10 } } },
            { id = 999005, name = "Lost Letter", level = 20, finish = { npc = "Farmer Bob", area = 12, x = 20, y = 21 },
                steps = { { name = "Thing", area = 12, x = 10, y = 10 } } },
            { id = 999006, name = "Nowhere", level = 20, finish = { npc = "Ghost" },
                steps = { { name = "Thing", area = 12, x = 10, y = 10 } } },
        })
        ns.Print = function(msg) WowMock.chatted = msg end
        -- the player stands at (1, 0, 0)
        ns.PlayerWorldPos = function() return 1, 0, 0 end
        ns.WorldPos = function(loc) local w = world[loc.npc] if w then return w[1], w[2], w[3] end end
        ns.DistanceTo = function(loc)
            local w = world[loc.npc]
            if w and w[1] == 1 then return math.abs(w[2]) end
        end
        StartAddon(ns, nil, {})
    end)

    local function ids(list)
        local out = {}
        for i, e in ipairs(list) do out[i] = e.id end
        return out
    end

    it("lists the quests ready to turn in, nearest first, then other continents, then those with no place", function()
        inLog(999006, true)
        inLog(999004, true)
        inLog(999001, true)
        inLog(999002, true)
        assert.are.same({ 999002, 999001, 999004, 999006 }, ids(ns.TurnIn_List()))
        local list = ns.TurnIn_List()
        assert.are.equal("Hunter Ann", list[1].npc)
        assert.are.equal("Area12", list[1].zone)
        assert.are.equal(30, list[1].dist)
        assert.is_false(list[4].canRoute)
    end)

    it("lists the quests not done yet too, going to their nearest objective left", function()
        inLog(999003, false)
        inLog(999001, true)
        local list = ns.TurnIn_List()
        assert.are.same({ 999001, 999003 }, ids(list)) -- the objective's spot has no NPC: no distance in this world
        local e = list[2]
        assert.is_false(e.ready)
        assert.are.equal("Thing", e.objective)
        assert.is_nil(e.npc)
        assert.are.equal(10, e.loc.x)
        assert.is_true(e.canRoute)
        local stops = ns.TurnIn_Stops({ e })
        assert.are.equal("Thing (Owl Watch)", stops[1].title)
    end)

    it("filters: only the tracked, only the completed, both or neither", function()
        local list = {
            { id = 1, tracked = true, ready = true }, { id = 2, tracked = true, ready = false },
            { id = 3, tracked = false, ready = true }, { id = 4, tracked = false, ready = false },
        }
        assert.are.same({ 1, 2, 3, 4 }, ids(ns.TurnIn_Filter(list)))
        assert.are.same({ 1, 2 }, ids(ns.TurnIn_Filter(list, true)))
        assert.are.same({ 1, 3 }, ids(ns.TurnIn_Filter(list, false, true)))
        assert.are.same({ 1 }, ids(ns.TurnIn_Filter(list, true, true)))
    end)

    it("the window's filters are kept for the character, and ticks survive them", function()
        withNavegao()
        inLog(999001, true)
        inLog(999003, false)
        ns.TurnIn_Open()
        local dialog = CompletaoTurnInFrame
        assert.are.equal(2, #dialog.entries)
        dialog.rows[2]:Click() -- the one not done
        dialog.completed:SetChecked(true)
        dialog.completed:Click()
        assert.are.equal(1, #dialog.entries)
        assert.is_true(ns.char.routeFilters.completed)
        dialog.completed:SetChecked(false)
        dialog.completed:Click()
        assert.are.equal(2, #dialog.entries)
        assert.is_true(dialog.rows[2].check:GetChecked())
    end)

    it("makes one stop per NPC and goes always to the nearest one left, other continents after", function()
        for _, id in ipairs({ 999004, 999003, 999001, 999002, 999005 }) do inLog(id, true) end
        local stops = ns.TurnIn_Stops(ns.TurnIn_List())
        local npcs = {}
        for i, s in ipairs(stops) do npcs[i] = s.npc end
        assert.are.same({ "Hunter Ann", "Farmer Bob", "Watcher Bo", "Sailor Sue" }, npcs)
        assert.are.equal("Farmer Bob: Pest Control, Lost Letter", stops[2].title)
    end)

    it("hands the stops to Navegao: the first is the route, the rest are added", function()
        withNavegao()
        inLog(999001, true)
        inLog(999003, true)
        assert.are.equal(2, ns.TurnIn_Route(ns.TurnIn_List()))
        assert.are.same({ "go", 1429, 0.2, 0.21, "Farmer Bob: Pest Control" }, calls[1])
        assert.are.same({ "add", 1429, 0.81, 0.82, "Watcher Bo: Owl Watch" }, calls[2])
        assert.is_true(calls.shown)
        assert.are.equal("Quest route: 2 stops planned in Navegao!!.", WowMock.chatted)
    end)

    it("hands all the stops at once to a Navegao that takes them so", function()
        withNavegao()
        local through
        NavegaoAPI.NavigateThrough = function(list) through = list return #list end
        inLog(999001, true)
        inLog(999003, true)
        assert.are.equal(2, ns.TurnIn_Route(ns.TurnIn_List()))
        assert.are.same({ { 1429, 0.2, 0.21, "Farmer Bob: Pest Control" }, { 1429, 0.81, 0.82, "Watcher Bo: Owl Watch" } },
            through)
        assert.are.equal(0, #calls) -- not a stop at a time
        assert.is_true(calls.shown)
    end)

    it("without Navegao plans nothing and the button says where to get it", function()
        inLog(999001, true)
        assert.are.equal(0, ns.TurnIn_Route(ns.TurnIn_List()))
        ns.TurnIn_Open()
        local install = CompletaoNavegaoNeededFrame
        assert.is_true(install:IsShown())
        assert.are.equal("https://www.curseforge.com/wow/addons/navegao-forever", install.box:GetText())
        assert.is_true(install.box._highlighted)
        assert.is_nil(CompletaoTurnInFrame)
        -- typing in the box doesn't change the address
        install.box:SetText("oops")
        install.box._scripts.OnTextChanged(install.box, true)
        assert.are.equal("https://www.curseforge.com/wow/addons/navegao-forever", install.box:GetText())
    end)

    it("with Navegao opens the list: nothing ticked, ticking quests and planning the route", function()
        withNavegao()
        inLog(999001, true)
        inLog(999002, true)
        inLog(999006, true)
        ns.TurnIn_Open()
        local dialog = CompletaoTurnInFrame
        assert.is_true(dialog:IsShown())
        assert.is_false(dialog.go:IsEnabled())
        assert.are.equal("0 selected", dialog.count:GetText())
        -- rows in the list's order: Hunter Ann (999002), Farmer Bob (999001), the one with no place
        dialog.rows[2]:Click()
        assert.is_true(dialog.rows[2].check:GetChecked())
        assert.is_true(dialog.go:IsEnabled())
        dialog.rows[3]:Click() -- no place for its turn-in: can't be ticked
        assert.is_false(dialog.rows[3].check:GetChecked())
        assert.are.equal("1 selected", dialog.count:GetText())
        dialog.go:Click()
        assert.are.same({ { "go", 1429, 0.2, 0.21, "Farmer Bob: Pest Control" } }, { calls[1] })
        assert.are.equal(1, #calls)
        assert.is_false(dialog:IsShown())
    end)

    it("All ticks every quest that can be routed and None clears them", function()
        withNavegao()
        inLog(999001, true)
        inLog(999006, true)
        ns.TurnIn_Open()
        local dialog = CompletaoTurnInFrame
        dialog.all:Click()
        assert.are.equal("1 selected", dialog.count:GetText())
        dialog.none:Click()
        assert.are.equal("0 selected", dialog.count:GetText())
    end)

    it("says so when no quest matches", function()
        withNavegao()
        inLog(999003, false)
        ns.char.routeFilters = { completed = true }
        ns.TurnIn_Open()
        assert.is_true(CompletaoTurnInFrame.empty:IsShown())
    end)

    it("the focus window's title bar has the button", function()
        inLog(999001, false)
        assert.is_true(ns.Focus_Set(999001))
        local button = CompletaoFocusFrame.turnIn
        assert.are.equal("Interface\\Icons\\INV_Misc_Map_01", button._set.SetNormalTexture[1])
        button:Click()
        assert.is_true(CompletaoNavegaoNeededFrame:IsShown())
    end)
end)
