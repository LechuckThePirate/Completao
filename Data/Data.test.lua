dofile("setupTests.lua")

-- Data integrity (Data/ and Data/<Flavor>/Generated/): what the tools generate must have the shape the addon expects,
-- for the data of every client.
local FLAVORS = {
    { id = "forever", toc = "Completao.toc", overrides = { "Data/Classic/Overrides.lua", "Data/Forever/Overrides.lua" } },
    { id = "vanilla", toc = "Completao_Vanilla.toc", overrides = { "Data/Classic/Overrides.lua" } },
    { id = "tbc", toc = "Completao_TBC.toc", overrides = { "Data/Classic/Overrides.lua", "Data/TBC/Overrides.lua" } },
}

for _, flavor in ipairs(FLAVORS) do
    describe("Data of " .. flavor.id, function()
        local ns

        setup(function()
            WowMock.Reset()
            ns = LoadAddon({ toc = flavor.toc })
        end)

        -- a location can be just the NPC (inside an instance there is no zone or coordinates)
        local function isLoc(loc)
            return type(loc) == "table" and (loc.area == nil or type(loc.area) == "number")
                and (loc.x == nil or (type(loc.area) == "number" and type(loc.x) == "number" and type(loc.y) == "number"))
        end

        it("every entry has an id, a name and a known section", function()
            local known = {}
            for _, c in ipairs(ns.categories) do known[c.id] = true end
            for _, d in ipairs(ns.entryList) do
                assert.is_truthy(type(d.id) == "string" and d.id ~= "", "id")
                assert.is_truthy(type(d.name) == "string" and d.name ~= "", d.id)
                assert.is_true(known[d.category] == true, d.id .. ": section " .. tostring(d.category))
            end
        end)

        it("every entry is listed once, even when two generated files register it", function()
            local seen = {}
            for _, d in ipairs(ns.entryList) do
                assert.is_nil(seen[d.id], d.id)
                seen[d.id] = true
                assert.are.equal(d, ns.entries[d.id], d.id)
            end
        end)

        it("every quest has the expected shape", function()
            for _, d in ipairs(ns.entryList) do
                local seen = {}
                for _, q in ipairs(d.quests) do
                    local where = d.id .. "/" .. tostring(q.id)
                    assert.is_truthy(type(q.id) == "number" and q.id > 0, where)
                    assert.is_nil(seen[q.id], where .. ": repeated in the entry")
                    seen[q.id] = true
                    assert.is_truthy(type(q.name) == "string" and q.name ~= "", where)
                    for _, k in ipairs({ "level", "minLevel", "races", "classes" }) do
                        assert.is_truthy(q[k] == nil or type(q[k]) == "number", where .. ": " .. k)
                    end
                    for _, k in ipairs({ "requires", "requiresAny" }) do
                        for _, id in ipairs(q[k] or {}) do assert.are.equal("number", type(id), where .. ": " .. k) end
                    end
                    assert.is_truthy(q.faction == nil or q.faction == "Alliance" or q.faction == "Horde", where)
                    if q.start then assert.is_true(isLoc(q.start), where .. ": start") end
                    if q.finish then assert.is_true(isLoc(q.finish), where .. ": finish") end
                    for _, s in ipairs(q.steps or {}) do
                        assert.is_true(isLoc(s) and type(s.name) == "string", where .. ": steps")
                    end
                    if q.dungeon then assert.is_not_nil(ns.entries[q.dungeon], where .. ": dungeon " .. q.dungeon) end
                end
            end
        end)

        -- Forever's rewards come from the web, the others' from open databases
        it("rewards have the expected shape and belong to the addon's quests", function()
            local function itemList(list, where)
                for _, e in ipairs(list or {}) do
                    if type(e) == "table" then
                        assert.is_truthy(type(e[1]) == "number" and type(e[2]) == "number" and e[2] > 1, where)
                    else
                        assert.are.equal("number", type(e), where)
                    end
                end
            end
            local n, orphans = 0, {}
            for id, r in pairs(ns.REWARDS) do
                n = n + 1
                local where = "rewards/" .. id
                -- a quest the quest database dropped or re-filed since the last rewards refresh keeps its row until the
                -- next refresh prunes it, so the daily quest-data job is not blocked by data it cannot regenerate
                if not ns.FindQuestDef(id) then orphans[#orphans + 1] = id end
                itemList(r.items, where); itemList(r.choice, where)
                assert.is_truthy(r.money == nil or (type(r.money) == "number" and r.money > 0), where)
                assert.is_truthy(r.xp == nil or (type(r.xp) == "number" and r.xp > 0), where)
                for _, rep in ipairs(r.rep or {}) do assert.is_truthy(type(rep[1]) == "number" and type(rep[2]) == "number", where) end
            end
            assert.is_true(n > 1000)
            table.sort(orphans)
            -- many unknown ids would mean the rewards and the quests come from different builds, not a stray quest
            assert.is_true(#orphans <= 25, "rewards of unknown quests: " .. table.concat(orphans, ", "))
        end)

        it("the Classic raids, Deeprun Tram and the battlegrounds have quests and a known section", function()
            for _, id in ipairs({ "zg", "aq20", "mc", "bwl", "aq40", "naxx" }) do
                assert.are.equal("raids", ns.entries[id].category, id)
                assert.is_true(#ns.entries[id].quests > 0, id)
            end
            for _, id in ipairs({ "av", "wsg", "ab" }) do
                assert.are.equal("battlegrounds", ns.entries[id].category, id)
                assert.is_true(#ns.entries[id].quests > 0, id)
            end
            assert.is_true(#ns.entries.dt.quests > 0)
        end)

        if flavor.id == "tbc" then it("the Burning Crusade dungeons, raids and battleground have quests and a known section", function()
            for _, id in ipairs({ "sp", "mt", "seth", "sl", "arc", "mgt" }) do
                assert.are.equal("dungeons", ns.entries[id].category, id)
                assert.is_true(#ns.entries[id].quests > 0, id)
            end
            for _, id in ipairs({ "kara", "mag", "ssc", "tk", "bt", "za" }) do
                assert.are.equal("raids", ns.entries[id].category, id)
                assert.is_true(#ns.entries[id].quests > 0, id)
            end
            assert.are.equal("battlegrounds", ns.entries.eots.category)
            assert.is_true(#ns.entries.eots.quests > 0)
        end) end

        if flavor.id == "tbc" then it("has the rewards of the Outland quests", function()
            assert.are.same({ 29942, 29937, 29929, 29944 }, ns.REWARDS[10129].choice)
        end) end

        it("has the rewards of the classic quests", function()
            assert.are.same({ 6087, 2041, 2042 }, ns.REWARDS[166].choice)
            local withItems = 0
            for _, r in pairs(ns.REWARDS) do
                if #ns.RewardItemIds(r) > 0 then withItems = withItems + 1 end
            end
            assert.is_true(withItems > 1500)
        end)

        if flavor.id == "tbc" then it("has the Blood Elf and Draenei races, each of its own faction", function()
            assert.are.equal(10, ns.entries.r_10.raceId)
            assert.are.equal(11, ns.entries.r_11.raceId)
            assert.is_true(#ns.entries.r_10.quests > 0)
            assert.is_true(#ns.entries.r_11.quests > 0)
            for _, q in ipairs(ns.entries.r_10.quests) do assert.are_not.equal("Alliance", ns.QuestFaction(q), q.id) end
            for _, q in ipairs(ns.entries.r_11.quests) do assert.are_not.equal("Horde", ns.QuestFaction(q), q.id) end
        end) end

        it("the events and miscellaneous entries exist and have quests", function()
            for _, id in ipairs({ "lunar", "darkmoon", "winterveil", "hallowsend", "loveair", "harvest", "aq_war", "invasion" }) do
                assert.are.equal("events", ns.entries[id].category, id)
                assert.is_true(#ns.entries[id].quests > 0, id)
            end
            assert.are.equal("misc", ns.entries.reputation.category)
        end)

        -- Questie files them all under one catch-all "Seasonal" sort: each holiday gets its own entry instead
        it("each holiday has an entry of its own, with its quests, and none is left in a catch-all one", function()
            local function has(entry, id)
                for _, q in ipairs(ns.entries[entry].quests) do
                    if q.id == id then return true end
                end
                return false
            end
            for entry, ids in pairs({ winterveil = { 7061, 7063, 6964, 8827, 8828 }, hallowsend = { 1657, 8311 },
                    loveair = { 8897, 9029 }, harvest = { 8149, 8150 } }) do
                for _, id in ipairs(ids) do assert.is_true(has(entry, id), entry .. " " .. id) end
            end
            assert.are.equal("Feast of Winter Veil", ns.entries.winterveil.name)
            assert.is_nil(ns.entries.seasonal)
        end)

        if flavor.id == "forever" then it("the books have an entry of their own, with the library quests no zone files", function()
            local books = {}
            assert.are.equal("misc", ns.entries.books.category)
            for _, q in ipairs(ns.entries.books.quests) do books[q.id] = true end
            -- 78148 and 82208 are library quests Questie files under "Special": the books still take them
            for _, id in ipairs({ 78124, 79091, 84396, 78148, 82208 }) do assert.is_true(books[id], id) end
            -- and they are not repeated in "Special", which keeps only its event quests
            local special = {}
            for _, q in ipairs(ns.entries.special.quests) do
                special[q.id] = true
                assert.is_nil(books[q.id], q.id)
            end
            assert.is_true(special[172])
        end) end

        -- their maps and area ids lie past the classic ones (Riverglades: map 2548, area 16591)
        if flavor.id == "forever" then it("the zones Forever adds have an entry with their quests", function()
            for area, name in pairs({ [16591] = "Riverglades", [16593] = "Zephras Isle", [16606] = "Darkspear Islands",
                    [16651] = "Shen'dralas", [616] = "Mount Hyjal" }) do
                local e = ns.entries["z" .. area]
                assert.is_truthy(e, name)
                assert.are.equal(name, e.name)
                assert.are.equal("zones", e.category, name)
                assert.are.equal(area, e.area, name)
                assert.is_true(#e.quests > 10, name)
            end
            local riverglades = {}
            for _, q in ipairs(ns.entries.z16591.quests) do riverglades[q.id] = true end
            assert.is_true(riverglades[93786]) -- A Message in Blood
        end) end

        local function entriesOf(id)
            local found = {}
            for _, d in ipairs(ns.entryList) do
                for _, q in ipairs(d.quests) do if q.id == id then found[#found + 1] = d.id end end
            end
            table.sort(found)
            return table.concat(found, " ")
        end

        if flavor.id == "forever" then it("quests the database files under no zone go to their giver's zone", function()
            assert.are.equal("z616", entriesOf(90487))  -- Ancient Allies, Mount Hyjal
            assert.are.equal("z16591", entriesOf(94961)) -- Biting the Hand, Riverglades
            assert.are.equal("z36", entriesOf(96603))   -- Unstable Magic: its area has no zone, its giver is in Alterac
            -- one the new quests file already puts in an entry stays only there
            assert.are.equal("p_crafting", entriesOf(94004)) -- Craftsman's Writ: Elixir of Ogre's Strength
        end) end

        -- the database files the quests of Forever's new dungeons under the dungeon; the City of Dalaran is also
        -- a city, whose own quests (above the dungeon's levels) stay in Alterac
        if flavor.id == "forever" then it("the new dungeons of Forever have their quests", function()
            for _, id in ipairs({ "dc", "kds", "alc", "bmh", "sht" }) do
                assert.is_true(#ns.entries[id].quests >= 5, id)
            end
            assert.are.equal("sht", entriesOf(95790))  -- Digestible Research, The Shaper's Terrace
            assert.are.equal("dc", entriesOf(95775))   -- The Drowned City
            assert.are.equal("z36", entriesOf(96603))  -- Unstable Magic: level 60, given in the City of Dalaran
            for _, q in ipairs(ns.entries.dal.quests) do assert.is_true(q.level <= 35, q.name) end
        end) end

        it("raid quests are marked as done inside their raid", function()
            local inside = 0
            for _, q in ipairs(ns.entries.naxx.quests) do if q.dungeon == "naxx" then inside = inside + 1 end end
            assert.is_true(inside > 10)
        end)

        -- Forever redrew the maps of four zones: Stormwind (1519) has Harry Burlguard at 74.3/37.2 in Era and 77.1/53.3 in
        -- Forever, and no point of the data of a client may be in the other's
        it("points are in the map coordinates of the client in the zones Forever redrew", function()
            local x, y = 74.3, 37.2
            if flavor.id == "forever" then x, y = 77.2, 53.2 end
            local seen = 0
            for _, d in ipairs(ns.entryList) do
                for _, q in ipairs(d.quests) do
                    if q.start and q.start.area == 1519 and q.start.npc == "Harry Burlguard" then
                        seen = seen + 1
                        assert.near(x, q.start.x, 0.3)
                        assert.near(y, q.start.y, 0.3)
                    end
                end
            end
            assert.is_true(seen > 0)
        end)

        it("instance entries have their door", function()
            for _, d in ipairs(ns.entryList) do
                if d.entrance then assert.is_true(isLoc(d.entrance), d.id) end
            end
            assert.is_not_nil(ns.entries.vc.entrance)
        end)

        it("Altered Beings' step is at the Stagnant Oasis, not the other pond the Oasis Snapjaw spawns in", function()
            local q = ns.FindQuestDef(880)
            assert.near(55.6, q.steps[1].x, 0.5)
            assert.near(42.6, q.steps[1].y, 0.5)
        end)

        local function stepNamed(id, name)
            for _, s in ipairs(ns.FindQuestDef(id).steps or {}) do if s.name == name then return s end end
        end

        it("an item that is only sold has a step where it is sold, in the quest's own zone when it is sold there", function()
            local brazier = stepNamed(8961, "Hallowed Brazier") -- Three Kings of Flame: a vendor at Chillwind Camp
            assert.are.equal(28, brazier.area)
            assert.near(42.8, brazier.x, 0.5)
            assert.near(83.7, brazier.y, 0.5)
            assert.is_nil(brazier.mobs) -- vendors are not for the targeting macro
            local thread = stepNamed(769, "Coarse Thread") -- Kodo Hide Bag: Thunder Bluff's trade supplier, not Booty Bay's
            assert.are.equal(1638, thread.area)
            assert.near(43.8, thread.x, 0.5)
        end)

        it("an item that comes out of another one has a step where that one drops", function()
            local card = stepNamed(8903, "Stormwind Guard's Card") -- Dangerous Love
            assert.are.equal(1519, card.area)
            assert.are.same({ "Stormwind City Guard", "Stormwind City Patroller" }, card.mobs)
        end)

        it("a quest with no objective to place takes the spot the quest database adds by hand", function()
            local s = ns.FindQuestDef(1579).steps -- Gaffer Jacks
            assert.are.equal(1, #s)
            assert.are.same({ "Fish for Gaffer Jacks", 148 }, { s[1].name, s[1].area })
            assert.near(35.7, s[1].x, 0.5)
            assert.near(44.7, s[1].y, 0.5)
        end)

        if flavor.id == "forever" then it("Forever's new quests take the objective spots the quest database has for them", function()
            -- The Great Outdoors: one campfire, the one by its giver in Elwynn (campfires are everywhere, one per zone)
            local s = ns.FindQuestDef(95998).steps
            assert.are.equal(1, #s)
            assert.are.same({ "Basic Campfire", 12 }, { s[1].name, s[1].area })
            assert.near(44.9, s[1].x, 0.5)
            assert.near(63.2, s[1].y, 0.5)
            -- The Restless Dead (Hall of Thanes): inside the instance, so a zone and no coordinates
            local names = {}
            for _, step in ipairs(ns.FindQuestDef(96394).steps) do names[#names + 1] = step.name end
            assert.are.same({ "Enraged Apparition", "Tormented Soul" }, names)
        end) end

        it("hand fixes point at quests that exist", function()
            for _, file in ipairs(flavor.overrides) do -- the client's own
                local code = io.open(file):read("*a"):gsub("%-%-[^\n]*", "") -- without the commented examples
                for id in code:gmatch("PatchQuest%((%d+)") do
                    assert.is_not_nil(ns.FindQuestDef(tonumber(id)), file .. ": quest " .. id)
                end
            end
        end)

        it("generated quest text carries no page script, markup or source name", function()
            local function bad(text)
                local t = text:lower()
                return t:find("wow" .. "head", 1, true) or t:find("%f[%w]wh%.") or t:find("$(", 1, true)
                    or t:find("<script", 1, true) or t:find("</", 1, true) or t:find("&nbsp;", 1, true)
                    or t:find("isquestflagged", 1, true) or t:find("already completed this by typing", 1, true)
                    or t:find("%f[%w_]const%s+[%w_]+%s*=") or t:find("%f[%w_]function%s*%(")
            end
            for _, d in ipairs(ns.entryList) do
                for _, q in ipairs(d.quests) do
                    local fields = { name = q.name, giver = q.giver, objective = q.objective, desc = q.desc }
                    for i, s in ipairs(q.steps or {}) do fields["step " .. i] = s.name end
                    for _, k in ipairs({ "start", "finish" }) do
                        if q[k] then fields[k] = q[k].npc end
                    end
                    for k, text in pairs(fields) do
                        assert.is_falsy(bad(text), d.id .. "/" .. q.id .. ": " .. k .. " has page residue")
                    end
                end
            end
        end)
    end)
end
