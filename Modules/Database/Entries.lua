local ADDON, ns = ...
local C_QuestLog = ns.QuestLog or C_QuestLog -- never the game's table directly (QuestLogCompat.lua)

-- Entries (a dungeon, a zone, a class...) and their quests. The Data/ files register them while loading:
-- ns.RegisterEntry, ns.AddQuests, ns.SetEntrance; Data/Forever/Overrides.lua fixes them with ns.PatchQuest.
ns.entries = {}
ns.entryList = {}

-- Sections of the side panel, in order. To add one: add it here and register entries with
-- category = "<id>". The icon is what the side panel shows when it is collapsed.
local ICONS = "Interface\\Icons\\"
ns.categories = {
    { id = "dungeons", name = ns.L["Dungeons"], sortByLevel = true, icon = "Interface\\AddOns\\" .. ADDON .. "\\Icons\\Dungeon.png" },
    { id = "raids",    name = ns.L["Raids"], sortByLevel = true, icon = ICONS .. "INV_Misc_Head_Dragon_01" },
    { id = "battlegrounds", name = ns.L["Battlegrounds"], icon = ICONS .. "INV_BannerPVP_02" },
    { id = "zones",    name = ns.L["Zones"], icon = ICONS .. "INV_Misc_Map_01" },
    { id = "classes",  name = ns.L["Class Quests"], icon = ICONS .. "INV_Misc_Book_09" },
    { id = "professions", name = ns.L["Professions"], icon = ICONS .. "Trade_Blacksmithing" },
    { id = "races",    name = ns.L["Races"], icon = ICONS .. "INV_Misc_Head_Human_01" },
    { id = "events",   name = ns.L["Events"], icon = ICONS .. "INV_Misc_Gift_01" },
    { id = "misc",     name = ns.L["Miscellaneous"], icon = ICONS .. "INV_Misc_QuestionMark" },
}

-- Name shown for an entry: classes, zones, races and professions use the client's name (its language), and so do
-- the dungeons and raids with a `nameArea` (the AreaTable id of the instance); the rest are looked up in the
-- translations by their English name.
function ns.EntryName(d)
    if d.classFile and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[d.classFile] then
        return LOCALIZED_CLASS_NAMES_MALE[d.classFile]
    end
    if (d.category == "zones" or d.category == "battlegrounds") and d.area and C_Map and C_Map.GetAreaInfo then
        return C_Map.GetAreaInfo(d.area) or d.name
    end
    if d.nameArea and C_Map and C_Map.GetAreaInfo then
        local name = C_Map.GetAreaInfo(d.nameArea)
        if name and name ~= "" then return name end
    end
    if d.skillLine and C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName then
        local ok, name = pcall(C_TradeSkillUI.GetTradeSkillDisplayName, d.skillLine)
        if ok and name and name ~= "" then return name end
    end
    if d.raceId and C_CreatureInfo and C_CreatureInfo.GetRaceInfo then
        local info = C_CreatureInfo.GetRaceInfo(d.raceId)
        if info and info.raceName then return info.raceName end
    end
    return ns.L[d.name]
end

-- Shape of an entry (dungeon, raid...):
-- { id = "deadmines", name = "...", category = "dungeons" (default), minLevel = 15, maxLevel = 20,
--   quests = { { id = 123, name = "fallback", level = 17, minLevel = 15,
--                requires = { 122 }, faction = "Alliance"|"Horde"|nil,
--                giver = "NPC (zone)", note = "free text" }, ... } }
-- An entry is registered once: two generated files can both register the same one (a zone the quest database
-- now has, and the new quests of Forever that registered it while the database did not). The first one stays,
-- with its quests, and only takes the fields it lacks (the "new" flag, say) from the later ones.
function ns.RegisterEntry(d)
    local old = ns.entries[d.id]
    if old then
        for k, v in pairs(d) do
            if old[k] == nil then old[k] = v end
        end
        return
    end
    d.quests = d.quests or {}
    d.category = d.category or "dungeons"
    ns.entries[d.id] = d
    ns.entryList[#ns.entryList + 1] = d
end

-- The same quest can be in several entries (e.g. its zone and the dungeon): every copy is kept by id
-- to find it fast and patch them all together.
local copies = {}

-- A quest is added to an entry once: the generated files come from different
-- sources (the quest database, and the new quests of Forever that it did not
-- have yet), and when the database catches up with a new quest both list it.
-- The first one loaded wins, which is the database's. The same quest in
-- another entry (a zone and a class, say) is a copy of its own, as before.
local inEntry = {}

function ns.AddQuests(entryId, list)
    local e = ns.entries[entryId]
    if not e then return end
    local seen = inEntry[entryId]
    if not seen then
        seen = {}
        inEntry[entryId] = seen
    end
    for _, q in ipairs(list) do
        if not seen[q.id] then
            seen[q.id] = true
            q.entryId = q.entryId or entryId
            e.quests[#e.quests + 1] = q
            local c = copies[q.id]
            if c then c[#c + 1] = q else copies[q.id] = { q } end
        end
    end
end

-- Where the instance's door is: { area = <AreaTable id>, x = , y = } (x, y optional).
function ns.SetEntrance(entryId, loc)
    local e = ns.entries[entryId]
    if e then e.entrance = loc end
end

-- Hand fixes over generated data (Data/Forever/Overrides.lua): ns.PatchQuest(id, { requires = {...} }).
-- A false value removes the field.
function ns.PatchQuest(id, fields)
    for _, q in ipairs(copies[id] or {}) do
        for k, v in pairs(fields) do
            q[k] = (v ~= false) and v or nil
        end
    end
end

-- Data from a second source (Data/Forever/Generated/WorldOfTools.lua): only what the quest lacks. `steps` only
-- when it has none; `start` / `finish` only when it has no spot on the map (a bare NPC name, or nothing).
-- The quest's own data wins whatever the load order, so a later refresh of the first source never loses to it.
function ns.FillQuest(id, fields)
    for _, q in ipairs(copies[id] or {}) do
        for k, v in pairs(fields) do
            local cur = q[k]
            if cur == nil or ((k == "start" or k == "finish") and type(cur) == "table" and cur.x == nil) then
                q[k] = v
            end
        end
    end
end

function ns.FindQuestDef(id)
    local c = copies[id]
    return c and c[1]
end

-- The breadcrumbs (lead-ins) that lead to the quest: the quests whose `breadcrumbFor` is its id. Looked up when
-- asked (a quest's details, its tooltip), not kept: the overrides can still change them after loading.
function ns.BreadcrumbsTo(id)
    local out = {}
    for otherId, c in pairs(copies) do
        if c[1].breadcrumbFor == id then out[#out + 1] = otherId end
    end
    table.sort(out)
    return out
end

-- Whether the quest is also listed in an entry of that section (a quest can sit in several entries).
function ns.QuestIsIn(id, category)
    for _, q in ipairs(copies[id] or {}) do
        local e = ns.entries[q.entryId]
        if e and e.category == category then return true end
    end
    return false
end

-- Skill lines (the client's profession ids) that the character has learned, as a set; nil when the client can't
-- tell. The retail-style API gives the ids; the classic one only the names, compared with the skill's name.
local function knownSkillLines()
    if GetProfessions and GetProfessionInfo then
        local set, list = {}, { GetProfessions() }
        for i = 1, 6 do
            if list[i] then
                local skillLine = select(7, GetProfessionInfo(list[i]))
                if skillLine then set[skillLine] = true end
            end
        end
        return set
    end
end

-- true / false: the character has / lacks that profession; nil when it can't be told (then nothing is hidden).
function ns.HasProfession(skillLine)
    local set = knownSkillLines()
    if set then return set[skillLine] or false end
    if GetNumSkillLines and GetSkillLineInfo and C_TradeSkillUI and C_TradeSkillUI.GetTradeSkillDisplayName then
        local ok, name = pcall(C_TradeSkillUI.GetTradeSkillDisplayName, skillLine)
        if not (ok and name) then return nil end
        for i = 1, GetNumSkillLines() do
            local lineName, isHeader = GetSkillLineInfo(i)
            if not isHeader and lineName == name then return true end
        end
        return false
    end
    return nil
end

-- Professions whose items the crafting writs ask for (Forever's "Crafting" entry has no skill line of its own):
-- alchemy, blacksmithing, enchanting, engineering, leatherworking, tailoring, cooking.
local CRAFTING_SKILLS = { 171, 164, 333, 202, 165, 197, 185 }

-- The race of the character, or of another one of the account with "Consolidate alts" on, or (with the "Show other
-- faction" filter) one of the other faction's.
local function isOwnRace(raceId)
    for _, c in ipairs(ns.Characters and ns.Characters() or { { raceId = select(3, UnitRace("player")) } }) do
        if c.raceId == raceId then return true end
    end
    local otherFaction = ns.char and ns.char.filters and ns.char.filters.otherFaction
    return otherFaction and ns.QuestFaction({ races = 2 ^ (raceId - 1) }) ~= UnitFactionGroup("player") or false
end

-- A profession's quests are for those who have it (the character, or another one with "Consolidate alts" on): true /
-- false, nil when it can't be told.
local function hasSkill(skillLine)
    local has = ns.HasProfession(skillLine)
    if not has and ns.AltHasProfession and ns.AltHasProfession(skillLine) then return true end
    return has
end

local function canDoProfession(d)
    if d.skillLine then return hasSkill(d.skillLine) end
    local unknown = true
    for _, skillLine in ipairs(CRAFTING_SKILLS) do
        local has = hasSkill(skillLine)
        if has then return true end
        if has ~= nil then unknown = false end
    end
    if unknown then return nil end
    return false
end

-- The class of the character, or of another one of the account with "Consolidate alts" on.
local function isOwnClass(classFile)
    for _, c in ipairs(ns.Characters and ns.Characters() or { { classFile = select(2, UnitClass("player")) } }) do
        if c.classFile == classFile then return true end
    end
    return false
end

-- Instances are entered some levels before their own (a quest, or the pre-quest, can come earlier): a quest of a
-- dungeon, raid or battleground isn't "to do" for someone this many levels under the instance's minimum. It
-- catches the ones open from level 1 that can only be taken inside (Alterac Valley's "Launch the Attack!").
local INSTANCE_CATEGORIES = { dungeons = true, raids = true, battlegrounds = true }
local INSTANCE_SLACK = 10

-- The dungeon, raid or battleground entry the player is inside right now, or nil (outside, or an instance that
-- isn't registered). Matched by the instance's id (`instanceId` in the entry) and, for the ones without it, by
-- the instance's name as the entry shows it.
function ns.CurrentInstanceEntry()
    if not GetInstanceInfo then return nil end
    local name, instanceType, _, _, _, _, _, instanceId = GetInstanceInfo()
    if not instanceType or instanceType == "none" then return nil end
    local lower, byName = name and name:lower(), nil
    for _, d in ipairs(ns.entryList) do
        if INSTANCE_CATEGORIES[d.category] then
            if instanceId and d.instanceId == instanceId then return d end
            if lower and not byName and (ns.EntryName(d):lower() == lower or d.name:lower() == lower) then byName = d end
        end
    end
    return byName
end

-- Whether a quest is done inside that instance entry: the data marks those `dungeon = <entry id>`, in every
-- entry where they show.
function ns.QuestDoneInside(id, entry)
    for _, q in ipairs(copies[id] or {}) do
        if q.dungeon == entry.id then return true end
    end
    return false
end

-- Whether an entry has anything left to do for the character: a quest they can see that is in their log or
-- available now (not done, not locked by level or by quests they lack). Stops at the first one. Out of it:
--  * holiday quests outside the events section: the ones also listed there (the Lunar Festival elders stand in
--    instances: level 60, but from level 1) and the ones marked `holiday` in Data/Forever/Overrides.lua;
--  * the quests of an instance far above the character's level;
--  * a profession's quests, without that profession;
--  * the class and race entries of the others: the side panel lists every class and race so they can be looked
--    at, but only the character's own have something to do (and the other characters' of the account, with
--    "Consolidate alts" on; a race of the other faction too, with "Show other faction" on);
--  * repeatable quests already turned in once, with "Hide repeatable done" on.
--  * the ignored quests (QuestState.lua).
function ns.EntryHasWork(d)
    if d.category == "professions" and canDoProfession(d) == false then return false end
    if d.category == "classes" and d.classFile and not isOwnClass(d.classFile) then return false end
    if d.category == "races" and d.raceId and not isOwnRace(d.raceId) then return false end
    if INSTANCE_CATEGORIES[d.category] and UnitLevel("player") < (d.minLevel or 0) - INSTANCE_SLACK then return false end
    local isEvents = d.category == "events"
    local noRepeatable = ns.char and ns.char.filters and ns.char.filters.hideRepeatable
    for _, q in ipairs(d.quests) do
        if ns.QuestVisible(q, d) and ns.IsQuestAvailable(q) and not ns.IsQuestIgnored(q.id)
            and (isEvents or not (q.holiday or ns.QuestIsIn(q.id, "events")))
            and not (noRepeatable and q.repeatable and not C_QuestLog.IsOnQuest(q.id) and ns.RepeatableDone and ns.RepeatableDone(q.id)) then
            return true
        end
    end
    return false
end

-- Progress of an entry: quests done / quests the character can see. Repeatable quests don't count (the game
-- never marks them done), nor do the ones that can't be taken any more because another quest was taken first.
-- Nor do the ignored ones (QuestState.lua) not done yet.
function ns.EntryProgress(d)
    local done, total = 0, 0
    for _, q in ipairs(d.quests) do
        local isDone = ns.IsQuestDone(q.id)
        if ns.QuestVisible(q, d) and not q.repeatable and (isDone or not (ns.QuestLostTo(q) or ns.IsQuestIgnored(q.id))) then
            total = total + 1
            if isDone then done = done + 1 end
        end
    end
    return done, total
end

-- Whether an entry has any quest the character can see, repeatable ones included: an entry made only of
-- repeatable quests (the Darkmoon Faire) has no progress to count but still has quests to show.
function ns.EntryHasQuests(d)
    for _, q in ipairs(d.quests) do
        if ns.QuestVisible(q, d) and (q.repeatable or ns.IsQuestDone(q.id)
            or not (ns.QuestLostTo(q) or ns.IsQuestIgnored(q.id))) then
            return true
        end
    end
    return false
end
