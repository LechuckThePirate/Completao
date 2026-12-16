dofile("setupTests.lua")

describe("OpenMapBridge", function()
    local ns, om, stitched, toggle, asked, canvas
    local elwynn = { npc = "Marshal", area = 12, x = 42.1, y = 65.9 }

    before_each(function()
        WowMock.Reset()
        WowMock.maps[1429] = { name = "Area12", mapType = Enum.UIMapType.Zone }
        stitched, toggle, asked = true, nil, nil
        -- the world is the map's own coordinates, scaled (continent 0)
        C_Map.GetWorldPosFromMapPos = function(_, v) return 0, { x = v.x * 1000, y = v.y * 1000 } end
        _G.CreateVector2D = _G.CreateVector2D or function(x, y) return { x = x, y = y } end
        om = {
            major = 1, version = 7,
            IsStitched = function() return stitched end,
            CanvasFromWorldPos = function(c, x, y)
                asked = { c, x, y }
                return 0.6, 0.7
            end,
            RegisterMenuToggle = function(owner, t) toggle = { owner = owner, t = t } end,
        }
        _G.OpenMapAPI = om
        _G.OpenWorldMap = function() end
        _G.WorldMapFrame = WowMock.NewFrame("Frame", "WorldMapFrame")
        canvas = WowMock.NewFrame("Frame", nil, _G.WorldMapFrame)
        canvas:SetSize(1000, 1000)
        _G.WorldMapFrame.GetCanvas = function() return canvas end
        _G.WorldMapFrame.GetMapID = function() return 947 end -- the map underneath: not the marker's zone
        ns = LoadAddon()
        StartAddon(ns, nil, {})
        ns.Print = function() end
    end)

    after_each(function()
        _G.OpenMapAPI, _G.OpenWorldMap = nil, nil
        C_Map.GetWorldPosFromMapPos = nil
    end)

    local function holder()
        return WowMock.Find(function(f) return f._scripts.OnUpdate ~= nil and f._parent == canvas end)
    end

    it("under OpenMap's stitched view, places the map marker by where the spot is in the world", function()
        ns.ShowOnMap(elwynn, "Marshal")
        local h = holder()
        h._scripts.OnUpdate(h)
        assert.are.equal(1, h:GetAlpha()) -- shown though the map underneath is another
        assert.are.same({ 0, 421, 659 }, { asked[1], math.floor(asked[2] + 0.5), math.floor(asked[3] + 0.5) })
        assert.are.same({ "CENTER", canvas, "TOPLEFT", 600, -700 }, h._set.SetPoint)
    end)

    it("on the game's own map, only on the marker's zone, as before", function()
        stitched = false
        ns.ShowOnMap(elwynn, "Marshal")
        local h = holder()
        h._scripts.OnUpdate(h)
        assert.are.equal(0, h:GetAlpha())
        _G.WorldMapFrame.GetMapID = function() return 1429 end
        h._scripts.OnUpdate(h)
        assert.are.equal(1, h:GetAlpha())
    end)

    it("has the marker's switch in OpenMap's menu, and right-click opens the window", function()
        assert.are.equal("Completao", toggle.owner)
        assert.are.equal("mapPin", toggle.t.id)
        assert.is_true(toggle.t.get())
        toggle.t.set(false)
        assert.is_false(ns.HelperOn("mapPin"))
        toggle.t.set(true)
        assert.is_true(ns.HelperOn("mapPin"))
        local toggled = false
        ns.UI_Toggle = function() toggled = true end
        toggle.t.onRightClick()
        assert.is_true(toggled)
    end)

    it("ignores an OpenMap of another major version", function()
        om.major = 2
        assert.is_nil(ns.OpenMap())
        assert.is_false(ns.OpenMap_Stitched())
    end)
end)
