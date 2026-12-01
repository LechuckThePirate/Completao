local _, ns = ...
local C_QuestLog = ns.QuestLog or C_QuestLog -- never the game's table directly (QuestLogCompat.lua)
local L = ns.L

-- Right click on a quest (a node of a tree, a row of a table): a menu with what is usually done with a quest.
-- The same options, in the same order, as the buttons of the quest details (QuestPanel.lua), but the ones that
-- don't apply are left out here, not greyed out (focus, log, track and abandon need the quest in the log;
-- waypoint and map a place to go to; chain a chain). Track / Untrack has no button in the details. Save /
-- Unsave works on any quest, taken or not, and shares its button with Open quest's old spot in the details.
local WIDTH = 190

-- The game's own "Abandon quest" confirmation, as the quest log asks it.
function ns.AbandonQuest(id)
    if QuestMapQuestOptions_AbandonQuest then
        pcall(QuestMapQuestOptions_AbandonQuest, id)
        return
    end
    local last = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest()
    C_QuestLog.SetSelectedQuest(id)
    if C_QuestLog.SetAbandonQuest then C_QuestLog.SetAbandonQuest() elseif SetAbandonQuest then SetAbandonQuest() end
    if StaticPopup_Show then StaticPopup_Show("ABANDON_QUEST", ns.QuestTitle(id)) end
    if last then C_QuestLog.SetSelectedQuest(last) end
end

local function refresh()
    if ns.UI_Refresh then ns.UI_Refresh() end
end

function ns.QuestMenu(anchor, q)
    local onQuest = C_QuestLog.IsOnQuest(q.id) and true or false
    local steps, current = ns.QuestSteps(q)
    local step = steps[current]
    local loc, isEntrance = ns.StepTarget(q, step)
    local options = {}
    local function add(name, action, opts)
        opts = opts or {}
        if opts.disabled then return end
        options[#options + 1] = { name = name, action = action, color = opts.color }
    end

    local focused = ns.Focus_Quest() == q.id
    add(focused and L["Stop focus"] or L["Focus"], function()
        ns.Focus_Toggle(q.id)
        refresh()
    end, { disabled = not onQuest })
    add(L["Open quest"], function() ns.OpenQuestInLog(q.id) end, { disabled = not onQuest })
    local saved = ns.IsQuestSaved(q.id)
    add(saved and L["Unsave"] or L["Save"], function()
        ns.ToggleSavedQuest(q.id)
        refresh()
    end)
    local ignored = ns.IsQuestIgnored(q.id)
    add(ignored and L["Stop ignoring"] or L["Ignore"], function()
        ns.SetQuestIgnored(q.id, not ignored)
        if ns.UI_ProgressChanged then ns.UI_ProgressChanged() end
        refresh()
    end, { disabled = not ignored and ns.IsQuestDone(q.id) })
    local tracked = onQuest and ns.IsQuestTracked(q.id)
    add(tracked and L["Untrack"] or L["Track"], function()
        if tracked then ns.UntrackQuest(q.id) else ns.TrackQuest(q.id) end
        refresh()
    end, { disabled = not onQuest })
    -- with Navegao!!: a route there, or one more stop on the route (Waypoints.lua)
    local canGo = loc ~= nil and ns.CanWaypoint(loc)
    add(L["Navigate"], function() ns.Navigate(loc, step.label) end, { disabled = not (canGo and ns.HasNavegao()) })
    add(L["Add to route"], function() ns.Navigate(loc, step.label, true) end, { disabled = not (canGo and ns.HasNavegao()) })
    add(L["Set waypoint"], function() ns.SetWaypoint(loc, step.label) end, { disabled = not canGo })
    add(isEntrance and L["Show entrance"] or L["Show on map"], function() ns.ShowStepOnMap(q, step) end,
        { disabled = not (loc and ns.CanShowMap(loc)) })
    add(L["View chain"], function() ns.UI_OpenQuest(q.entryId, q.id) end,
        { disabled = not (q.entryId and ns.IsInChainGlobal(q)) })
    add(L["Abandon quest"], function() ns.AbandonQuest(q.id) end,
        { color = { 1, 0.35, 0.35 }, disabled = not onQuest })

    if #options == 0 then return end

    ns.PopupMenu(anchor, options, function(opt) opt.action() end, WIDTH)
end
