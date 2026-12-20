dofile("setupTests.lua")

describe("Preferences", function()
    local ns, prefs

    before_each(function()
        WowMock.Reset()
        ns = OpenAddon("vc")
        ns.Prefs_Toggle()
        prefs = _G.CompletaoPreferencesFrame
    end)

    it("the first click on the gear opens it (no second click needed)", function()
        assert.is_true(prefs:IsShown())
        ns.Prefs_Toggle()
        assert.is_false(prefs:IsShown())
    end)

    -- the checkboxes of every tab's page, in the order they were made
    local function allChecks()
        return WowMock.FindAll(function(f) return f._kind == "CheckButton" and f._parent and f._parent._parent == prefs end)
    end

    it("has four tabs, each showing its own page", function()
        assert.are.equal(4, #prefs.tabs)
        assert.are.equal("General", prefs.tabs[1].text._text)
        assert.are.equal("Interface & Opacity", prefs.tabs[2].text._text)
        assert.are.equal("Tracker & Waypoints", prefs.tabs[3].text._text)
        assert.are.equal("Profile / Data", prefs.tabs[4].text._text)
        assert.is_true(prefs.pages[1]:IsShown())
        prefs.tabs[3]:Click()
        assert.is_false(prefs.pages[1]:IsShown())
        assert.is_true(prefs.pages[3]:IsShown())
        assert.are.equal(3, prefs.tab)
        -- the sliders are on the Interface page, the per-character choice on Profile
        for _, s in ipairs(WowMock.FindAll(function(f) return f._kind == "Slider" end)) do
            assert.are.equal(prefs.pages[2], s._parent)
        end
        assert.are.equal(prefs.pages[4], allChecks()[1]._parent)
    end)

    it("the checkboxes reflect and change the settings", function()
        local checks = allChecks()
        -- order: per character, minimap, messages, sync with the quest log, always open on the quest log,
        -- click-through in combat, click-through while moving, autofocus tracked quests, live focus, follow
        -- Blizzard's tracker, focusing here also sets Blizzard's tracker, hide categories with nothing to do, hide
        -- Blizzard's tracker, Tab targets quest creatures first, focus window on parchment, quest helpers
        assert.are.equal(24, #checks) -- (then same filters, focus in combat, Questie opens here, the four helpers, quest offer preview)
        assert.is_true(checks[16]:GetChecked()) -- the quest helpers are on by default
        checks[16]:SetChecked(false); checks[16]:Click()
        assert.is_true(ns.char.helpersOff)
        checks[16]:SetChecked(true); checks[16]:Click()
        assert.is_nil(ns.char.helpersOff)
        table.remove(checks, 16)
        assert.is_false(checks[9]:GetChecked()) -- live focus is off by default
        checks[9]:SetChecked(true); checks[9]:Click()
        assert.is_true(ns.char.focusLive)
        checks[9]:SetChecked(false); checks[9]:Click()
        assert.is_nil(ns.char.focusLive)
        table.remove(checks, 9) -- the rest as before
        assert.is_true(checks[1]:GetChecked())
        checks[3]:SetChecked(false); checks[3]:Click()
        assert.is_true(ns.char.quiet)
        checks[4]:SetChecked(true); checks[4]:Click()
        assert.is_true(ns.char.openWithQuestLog)
        checks[5]:SetChecked(true); checks[5]:Click()
        assert.is_true(ns.char.openOnQuestLog)
        checks[5]:SetChecked(false); checks[5]:Click()
        assert.is_nil(ns.char.openOnQuestLog)
        checks[6]:SetChecked(true); checks[6]:Click()
        assert.is_true(ns.char.clickThroughCombat)
        checks[7]:SetChecked(true); checks[7]:Click()
        assert.is_true(ns.char.clickThroughMoving)
        checks[8]:SetChecked(true); checks[8]:Click()
        assert.is_true(ns.char.focusAuto)
        checks[8]:SetChecked(false); checks[8]:Click()
        assert.is_nil(ns.char.focusAuto)
        assert.is_true(checks[9]:GetChecked()) -- on by default
        checks[9]:SetChecked(false); checks[9]:Click()
        assert.is_false(ns.char.followBlizzardFocus)
        checks[9]:SetChecked(true); checks[9]:Click()
        assert.is_true(ns.char.followBlizzardFocus)
        assert.is_true(checks[10]:GetChecked()) -- on by default
        checks[10]:SetChecked(false); checks[10]:Click()
        assert.is_false(ns.char.setBlizzardFocus)
        checks[10]:SetChecked(true); checks[10]:Click()
        assert.is_true(ns.char.setBlizzardFocus)
        checks[11]:SetChecked(true); checks[11]:Click()
        assert.is_true(ns.char.hideDone)
        checks[11]:SetChecked(false); checks[11]:Click()
        assert.is_nil(ns.char.hideDone)
        assert.is_false(checks[12]:GetChecked()) -- the game's tracker stays by default
        checks[12]:SetChecked(true); checks[12]:Click()
        assert.is_true(ns.char.hideBlizzardTracker)
        checks[12]:SetChecked(false); checks[12]:Click()
        assert.is_nil(ns.char.hideBlizzardTracker)
        assert.is_false(checks[13]:GetChecked()) -- Tab stays the player's own by default
        checks[13]:SetChecked(true); checks[13]:Click()
        assert.is_true(ns.char.tabTarget)
        checks[13]:SetChecked(false); checks[13]:Click()
        assert.is_nil(ns.char.tabTarget)
        assert.is_false(checks[14]:GetChecked()) -- the focus window is on obsidian by default
        checks[14]:SetChecked(true); checks[14]:Click()
        assert.is_true(ns.char.focusParchment)
        checks[14]:SetChecked(false); checks[14]:Click()
        assert.is_nil(ns.char.focusParchment)
        checks[2]:SetChecked(false); checks[2]:Click()
        assert.is_false(ns.Minimap_IsShown())
    end)

    it("hide the focus window in combat and Questie's tracker opening quests here: both off by default", function()
        local checks = allChecks()
        assert.is_false(checks[18]:GetChecked())
        checks[18]:SetChecked(true); checks[18]:Click()
        assert.is_true(ns.char.focusHideInCombat)
        checks[18]:SetChecked(false); checks[18]:Click()
        assert.is_nil(ns.char.focusHideInCombat)
        assert.is_false(checks[19]:GetChecked())
        checks[19]:SetChecked(true); checks[19]:Click()
        assert.is_true(ns.char.questieOpensHere)
        assert.is_true(checks[24]:GetChecked()) -- quest offer preview is on by default
        checks[24]:SetChecked(false); checks[24]:Click()
        assert.is_false(ns.char.questOfferPreview)
        checks[24]:SetChecked(true); checks[24]:Click()
        assert.is_true(ns.char.questOfferPreview)
        checks[19]:SetChecked(false); checks[19]:Click()
        assert.is_nil(ns.char.questieOpensHere)
        -- the four helpers under "Quest helpers", each on its own and on by default
        for i, name in ipairs({ "focusWindow", "tomtom", "gameWaypoint", "mapPin" }) do
            local check = checks[19 + i]
            assert.is_true(check:GetChecked(), name)
            check:SetChecked(false); check:Click()
            assert.is_false(ns.HelperOn(name), name)
            check:SetChecked(true); check:Click()
            assert.is_true(ns.HelperOn(name), name)
        end
        assert.is_nil(ns.char.helpersDisabled)
    end)

    it("the helpers sit in two columns under \"Quest helpers\", their texts clear of each other", function()
        local checks = allChecks()
        local master, first, second = checks[16]._points[1], checks[20]._points[1], checks[21]._points[1]
        assert.is_true(first[2] > master[2]) -- indented
        assert.are.equal(first[3], second[3]) -- same row
        local label = WowMock.Find(function(f) return f._kind == "FontString" and f._text == "Focus window" end)
        assert.is_true(first[2] + 28 + label._w <= second[2])
    end)

    it("the checkboxes' texts stay inside the window, wrapping if they are long", function()
        local labels = WowMock.FindAll(function(f)
            return f._kind == "FontString" and f._parent and f._parent._parent == prefs and f._set.SetWordWrap and f._w ~= nil
        end)
        assert.is_true(#labels >= 14)
        for _, label in ipairs(labels) do
            assert.is_true(20 + 28 + label._w <= prefs._w - 20, label._text)
            assert.is_true(label._set.SetWordWrap[1])
        end
    end)

    it("on every page: everything inside it, nothing on top of anything else", function()
        assert.is_true(prefs._w > prefs._h) -- wider than tall
        local total = 0
        for _, page in ipairs(prefs.pages) do
            local W, H = page._w, page._h
            local boxes = {}
            for _, f in ipairs(WowMock.frames) do
                local pt = f._parent == page and f._points and f._points[1]
                if pt and pt[1] == "TOPLEFT" and (f._kind == "CheckButton" or f._kind == "Slider") then
                    boxes[#boxes + 1] = { x = pt[2], top = -pt[3], w = f._w, h = f._h or 24 }
                end
            end
            total = total + #boxes
            for _, b in ipairs(boxes) do
                assert.is_true(b.x + b.w <= W, "right edge")
                assert.is_true(b.top + b.h <= H, "bottom edge")
            end
            for i, b in ipairs(boxes) do
                for j = i + 1, #boxes do
                    local c = boxes[j]
                    local apart = b.top + b.h <= c.top or c.top + c.h <= b.top or b.x + b.w <= c.x or c.x + c.w <= b.x
                    assert.is_true(apart, "overlap at " .. b.x .. "," .. b.top .. " and " .. c.x .. "," .. c.top)
                end
            end
        end
        assert.are.equal(27, total) -- 24 checkboxes and 3 sliders
    end)

    it("the opacity while moving comes from the slider", function()
        local sliders = WowMock.FindAll(function(f) return f._kind == "Slider" end)
        sliders[2]._scripts.OnValueChanged(sliders[2], 0.3)
        assert.are.equal(0.3, ns.char.fadeAlpha)
    end)

    it("distance units: automatic by default, and a drop-down forces meters or yards", function()
        local button = prefs.unitButton
        assert.matches("^Distance units: Automatic %(%a+%)$", button:GetText())
        button:Click()
        WowMock.Find(function(f) return f.text and f.text._text == "Yards" and f._scripts.OnClick end):Click()
        assert.are.equal("yd", ns.char.distanceUnit)
        assert.are.equal("Distance units: Yards", button:GetText())
        assert.are.equal("350 yd", ns.FormatDistance(350))
        button:Click()
        WowMock.Find(function(f) return f.text and f.text._text == "Meters" and f._scripts.OnClick end):Click()
        assert.are.equal("320 m", ns.FormatDistance(350))
        button:Click()
        WowMock.Find(function(f) return f.text and f.text._text == "Automatic" and f._scripts.OnClick end):Click()
        assert.is_nil(ns.char.distanceUnit)
    end)

    it("the window's opacity comes from the first slider, and is opaque by default", function()
        local slider = WowMock.Find(function(f) return f._kind == "Slider" end)
        assert.is_not_nil(WowMock.FindByText("Opacity: 100%"))
        slider._scripts.OnValueChanged(slider, 0.7)
        assert.are.equal(0.7, ns.char.windowAlpha)
        ns.char.windowAlpha = nil
    end)

    it("switching to shared settings changes the text at the bottom", function()
        local checks = allChecks()
        checks[1]:SetChecked(false); checks[1]:Click()
        assert.is_false(ns.IsPerCharacter())
        assert.is_not_nil(WowMock.FindByText("Settings are shared by all your characters."))
    end)

    it("reset zoom, filters and window", function()
        ns.char.zoom = 1.4
        ns.char.filters.hideLow = true
        ns.char.window = { point = "CENTER", w = 700, h = 500 }
        WowMock.FindButton("Reset zoom"):Click()
        WowMock.FindButton("Reset filters"):Click()
        WowMock.FindButton("Reset window position"):Click()
        assert.are.equal(1, ns.char.zoom)
        assert.is_nil(ns.char.filters.hideLow)
        assert.is_nil(ns.char.window)
    end)
end)
