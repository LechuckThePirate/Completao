local _, ns = ...
local C_QuestLog = ns.QuestLog or C_QuestLog -- never the game's table directly (QuestLogCompat.lua)

-- Which quests are tracked, on the clients that aren't Forever (Classic Era, TBC): their game has no usable
-- list (the tracker of Blizzard, when there is one, can't take a quest with no objectives, and Questie's has a list
-- of its own). The addon keeps the list itself: a quest in the log is tracked unless it was untracked on purpose
-- (so a quest is tracked as it is taken, as in those clients), and the list is the character's.
-- When Questie's tracker is on, Questie's list is the one that counts, and tracking or untracking here does it there
-- too, so the two trackers never disagree.
-- Forever has the game's own watch list, which is read as always (Search.lua).
function ns.UsesOwnTracking()
    return ns.flavor == "vanilla" or ns.flavor == "tbc"
end

-- Questie's modules, when its tracker is the one in use: { quest = QuestieQuest, tracker = QuestieTracker }.
local function questie()
    local q = _G.Questie
    if not (type(q) == "table" and type(q.db) == "table" and q.db.profile and q.db.profile.trackerEnabled and q.db.char
        and _G.QuestieLoader) then
        return nil
    end
    local ok, quest, tracker = pcall(function()
        return _G.QuestieLoader:ImportModule("QuestieQuest"), _G.QuestieLoader:ImportModule("QuestieTracker")
    end)
    if ok and type(quest) == "table" and type(tracker) == "table" then return { q = q, quest = quest, tracker = tracker } end
    return nil
end

local function untracked()
    ns.char.untrackedQuests = ns.char.untrackedQuests or {}
    return ns.char.untrackedQuests
end

-- Whether the quest is tracked (the addon's own answer; see Search.lua for the one of every client).
function ns.IsOwnTracked(id)
    if not C_QuestLog.IsOnQuest(id) then return false end
    local m = questie()
    if m and m.quest.IsQuestTracked then
        local ok, tracked = pcall(m.quest.IsQuestTracked, m.quest, id)
        if ok then return tracked and true or false end
    end
    return not untracked()[id]
end

-- Puts the quest back on the tracker.
function ns.TrackQuest(id)
    if ns.UsesOwnTracking() then
        untracked()[id] = nil
        local m = questie()
        if m then
            -- Questie keeps either the quests that were untracked (auto track) or the ones that are tracked
            if m.q.db.profile.autoTrackQuests then
                if m.q.db.char.AutoUntrackedQuests then m.q.db.char.AutoUntrackedQuests[id] = nil end
            else
                m.q.db.char.TrackedQuests = m.q.db.char.TrackedQuests or {}
                m.q.db.char.TrackedQuests[id] = true
            end
            if m.tracker.Update then pcall(m.tracker.Update, m.tracker) end
        end
    elseif C_QuestLog.AddQuestWatch then
        C_QuestLog.AddQuestWatch(id)
    elseif AddQuestWatch and C_QuestLog.GetLogIndexForQuestID then
        local index = C_QuestLog.GetLogIndexForQuestID(id)
        if index then AddQuestWatch(index) end
    end
end

-- Takes the quest off the tracker (it stays in the log). Retail style first; the Classic clients
-- only have the global one, which wants the log index.
function ns.UntrackQuest(id)
    if ns.UsesOwnTracking() then
        untracked()[id] = true
        local m = questie()
        if m and m.tracker.UntrackQuestId then pcall(m.tracker.UntrackQuestId, m.tracker, id) end
    elseif C_QuestLog.RemoveQuestWatch then
        C_QuestLog.RemoveQuestWatch(id)
    elseif RemoveQuestWatch and C_QuestLog.GetLogIndexForQuestID then
        local index = C_QuestLog.GetLogIndexForQuestID(id)
        if index then RemoveQuestWatch(index) end
    end
end

-- Track what is untracked and the other way round (shift-click on a quest, as in the game's log); returns whether
-- it is tracked now.
function ns.ToggleTrackedQuest(id)
    if ns.IsQuestTracked(id) then
        ns.UntrackQuest(id)
        return false
    end
    ns.TrackQuest(id)
    return true
end

-- The quest left the log (turned in or abandoned): its mark goes too, so taking it again tracks it.
function ns.ForgetTrackedQuest(id)
    if id and ns.char and ns.char.untrackedQuests then ns.char.untrackedQuests[id] = nil end
end

-- "Saved Quests": quests kept on purpose to look up at any time, taken or not (the character's own list,
-- unlike tracking there's no game list to follow). The quest detail panel's Save button and the right-click
-- menu (QuestMenu.lua) both go through this.
local function savedQuests()
    ns.char.savedQuests = ns.char.savedQuests or {}
    return ns.char.savedQuests
end

function ns.IsQuestSaved(id)
    return savedQuests()[id] and true or false
end

function ns.SaveQuest(id)
    savedQuests()[id] = true
end

function ns.UnsaveQuest(id)
    savedQuests()[id] = nil
end

-- Save / unsave; returns whether it is saved now.
function ns.ToggleSavedQuest(id)
    if ns.IsQuestSaved(id) then
        ns.UnsaveQuest(id)
        return false
    end
    ns.SaveQuest(id)
    return true
end

-- Every saved quest's id (Search.lua's "Saved Quests" view, and the side panel's badge count).
function ns.SavedQuestIds()
    return ns.char and ns.char.savedQuests or {}
end

-- "Questie's tracker opens quests here" (Preferences, off unless ticked): the click on a quest in Questie's tracker
-- (and its menu's "Show in Quest Log") ends in TrackerUtils:ShowQuestLog, so that method is wrapped; a quest the
-- addon knows opens in the main window, any other goes on to Questie's own code. Questie's callers look the method
-- up on the module each time, so replacing it on the table is enough. Wrapped once (on entering the world, when
-- Questie is surely loaded) and the option is read on every click; if Questie renames the method nothing happens.
local questieWrapped = false
function ns.HookQuestieTracker()
    if questieWrapped or type(_G.QuestieLoader) ~= "table" then return false end
    local ok, utils = pcall(_G.QuestieLoader.ImportModule, _G.QuestieLoader, "TrackerUtils")
    if not (ok and type(utils) == "table" and type(utils.ShowQuestLog) == "function") then return false end
    local original = utils.ShowQuestLog
    utils.ShowQuestLog = function(self, quest, ...)
        local id = type(quest) == "table" and quest.Id
        if id and ns.char and ns.char.questieOpensHere and ns.UI_ShowQuest and ns.UI_ShowQuest(id) then return end
        return original(self, quest, ...)
    end
    questieWrapped = true
    return true
end
