local _, ns = ...
local L = ns.L

-- OpenMap (a seamless world map addon for Forever, optional) through its public OpenMapAPI (docs/api.md in its
-- repository; major 1). Its stitched map shows the zones round the one under the view, so the map marker is placed by
-- world position (CanvasFromWorldPos) instead of only on WorldMapFrame:GetMapID(); and the marker gets a switch in
-- its menu and button tray (right-click opens the main window). Nothing is copied from it.

local registered = false

-- OpenMapAPI when it is there and speaks major 1 (version `min` or later), else nil.
function ns.OpenMap(min)
    local om = rawget(_G, "OpenMapAPI")
    if type(om) ~= "table" or om.major ~= 1 or (om.version or 0) < (min or 1) then return nil end
    return om
end

-- Whether the world map shows OpenMap's stitched map now (placing by world position needs version 2).
function ns.OpenMap_Stitched()
    local om = ns.OpenMap(2)
    if not om then return false end
    local ok, stitched = pcall(om.IsStitched)
    return ok and stitched and true or false
end

-- Where a point of the world (continent, yards as UnitPosition gives them) falls on the world map's canvas under the
-- stitched view: 0-1 of it, outside where the view shows past the map underneath. nil off the stitched world.
function ns.OpenMap_CanvasPos(c, x, y)
    local om = ns.OpenMap(2)
    if not (om and c and x and y) then return nil end
    local ok, mx, my = pcall(om.CanvasFromWorldPos, c, x, y)
    if ok and mx and my then return mx, my end
    return nil
end

-- Once OpenMap is there (PLAYER_ENTERING_WORLD): the marker's switch in its menu and tray.
function ns.OpenMap_Setup()
    local om = ns.OpenMap()
    if registered or not (om and om.RegisterMenuToggle) then return end
    registered = true
    pcall(om.RegisterMenuToggle, "Completao", {
        id = "mapPin",
        label = L["Marker on the world map"],
        get = function() return ns.HelperOn("mapPin") end,
        set = function(on) ns.Focus_SetHelper("mapPin", on and true or false) end,
        icon = "Interface\\AddOns\\Completao\\Icons\\Completao.png",
        tab = "show",
        section = "Completao!!",
        onRightClick = function() ns.UI_Toggle() end,
        rightClickTip = L["open Completao!!'s window"],
    })
end
