local ADDON, ns = ...

-- A location is { npc = "Name", area = <AreaTable id>, x = 44.4, y = 42.8 } (coordinates 0-100), or, when the game
-- itself gave the spot, { map = <uiMapID>, x, y }.
-- The area id is turned into the client's map by zone name, the first time it is needed.
local mapByName
-- Highest map id looked at: Forever has maps past 2500 (Zephras Isle is 2521), so a bound that is too tight
-- leaves a whole zone with no waypoints.
local MAP_ID_MAX = 4000

local function buildMapIndex()
    mapByName = {}
    for id = 1, MAP_ID_MAX do
        local info = C_Map.GetMapInfo(id)
        if info and info.name and info.mapType == Enum.UIMapType.Zone and not mapByName[info.name] then
            mapByName[info.name] = id
        end
    end
end

-- Map of the location's zone (no coordinates needed: enough to open the map on the zone).
function ns.ResolveZone(loc)
    if not loc then return nil end
    if loc.map then return loc.map end
    if not loc.area then return nil end
    local name = C_Map.GetAreaInfo(loc.area)
    if not name then return nil end
    if not mapByName then buildMapIndex() end
    loc.map = mapByName[name]
    return loc.map
end

local function hasCoords(loc)
    return loc and loc.x and loc.x > 0
end

-- Map to put a point on: needs a zone and coordinates.
function ns.ResolveMap(loc)
    if not hasCoords(loc) then return nil end
    return ns.ResolveZone(loc)
end

function ns.CanWaypoint(loc)
    return ns.ResolveMap(loc) ~= nil
end

function ns.CanShowMap(loc)
    return ns.ResolveZone(loc) ~= nil
end

local function worldPos(map, x, y)
    if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local continent, pos = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y))
    if continent and pos then return continent, pos.x, pos.y end
end

-- Where a location is in the world: continent, x (north), y (west) in yards; nil when it can't be placed.
function ns.WorldPos(loc)
    local map = ns.ResolveMap(loc)
    if not map then return nil end
    local c, x, y = worldPos(map, loc.x / 100, loc.y / 100)
    if not c or x ~= x or y ~= y then return nil end
    return c, x, y
end

-- The player's map and position on it (0-1), or nil.
function ns.PlayerPosition()
    local map = C_Map.GetBestMapForUnit("player")
    local p = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
    if not p then return nil end
    local x, y = p:GetXY()
    return map, x, y
end

-- The player's place in the world (as ns.WorldPos), or nil.
function ns.PlayerWorldPos()
    local map, px, py = ns.PlayerPosition()
    if not map then return nil end
    local c, x, y = worldPos(map, px, py)
    if not c or x ~= x or y ~= y then return nil end
    return c, x, y
end

-- Distance in yards from the player to a location, or nil when it can't be told (no coordinates, the
-- player's position unknown, or another continent).
function ns.DistanceTo(loc)
    local map = ns.ResolveMap(loc)
    if not map then return nil end
    local playerMap, px, py = ns.PlayerPosition()
    if not playerMap then return nil end
    local c1, x1, y1 = worldPos(playerMap, px, py)
    local c2, x2, y2 = worldPos(map, loc.x / 100, loc.y / 100)
    if not (c1 and c2 and c1 == c2) then return nil end
    local d = math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
    if d ~= d or d == math.huge then return nil end -- the client gave no real position (e.g. a city map)
    return d
end

-- (math.atan2 is the game's Lua 5.1; later ones, where the tests may run, take both arguments in math.atan)
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end -- luacheck: ignore 143

-- Which way a location lies from the player: radians counterclockwise from north, as the game counts the player's
-- facing (GetPlayerFacing), so (bearing - facing) is how far to turn. nil when it can't be told. The world's
-- coordinates grow to the north (x) and to the west (y).
function ns.BearingTo(loc)
    local map = ns.ResolveMap(loc)
    if not map then return nil end
    local playerMap, px, py = ns.PlayerPosition()
    if not playerMap then return nil end
    local c1, x1, y1 = worldPos(playerMap, px, py)
    local c2, x2, y2 = worldPos(map, loc.x / 100, loc.y / 100)
    if not (c1 and c2 and c1 == c2) then return nil end
    local north, west = x2 - x1, y2 - y1
    if north == 0 and west == 0 then return nil end
    return atan2(west, north)
end

-- Distance in yards between two locations, or nil when it can't be told (no coordinates for one, or they are
-- on different continents).
function ns.DistanceBetween(a, b)
    local mapA, mapB = ns.ResolveMap(a), ns.ResolveMap(b)
    if not (mapA and mapB) then return nil end
    local c1, x1, y1 = worldPos(mapA, a.x / 100, a.y / 100)
    local c2, x2, y2 = worldPos(mapB, b.x / 100, b.y / 100)
    if not (c1 and c2 and c1 == c2) then return nil end
    local d = math.sqrt((x1 - x2) ^ 2 + (y1 - y2) ^ 2)
    if d ~= d or d == math.huge then return nil end
    return d
end

-- The game gives distances in yards. They are shown in meters except in the US region (as the game does with its own
-- waypoint, and as TomTom does in Europe); where the client can't tell the region, by its language (US and UK English
-- read in yards). The preferences' "Distance units" forces one: ns.char.distanceUnit = "yd" | "m"; nil is automatic.
local YARD = 0.9144
local REGION_US = 1
function ns.UseMetric()
    local unit = ns.char and ns.char.distanceUnit
    if unit then return unit == "m" end
    local region = GetCurrentRegion and GetCurrentRegion()
    if region and region > 0 then return region ~= REGION_US end
    local locale = GetLocale()
    return locale ~= "enUS" and locale ~= "enGB"
end

function ns.FormatDistance(yards)
    if not yards then return "" end
    local metric = ns.UseMetric()
    local d = metric and yards * YARD or yards
    local small, big = metric and "%d m" or "%d yd", metric and "%.1f km" or "%.1fk yd"
    return d < 1000 and small:format(math.floor(d)) or big:format(d / 1000)
end

-- Our own marker on the world map: a bouncing navigation-style pin with the addon's icon in its head. It
-- hangs from the map's canvas (moves and zooms with it) and is counter-scaled to keep its size. Shown only
-- while the visible map is the location's (under OpenMap's stitched view, wherever the view shows it: placed by
-- world position, OpenMapBridge.lua), and cleared when the map closes.
local pinState, pinHolder, pinFrame

local function mapCanvas()
    if not WorldMapFrame then return nil end
    return (WorldMapFrame.GetCanvas and WorldMapFrame:GetCanvas())
        or (WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child)
end

local function ensurePin()
    if pinHolder then return true end
    local canvas = mapCanvas()
    if not canvas then return false end

    pinHolder = CreateFrame("Frame", nil, canvas)
    pinHolder:SetSize(1, 1)
    pinHolder:SetFrameStrata("DIALOG")
    -- a map pin with the addon's icon in its head: the point of the pin is on the spot
    pinFrame = CreateFrame("Frame", nil, pinHolder)
    pinFrame:SetSize(44, 44)
    pinFrame:SetPoint("BOTTOM", pinHolder, "CENTER", 0, 0)

    local base = pinFrame:CreateTexture(nil, "ARTWORK")
    base:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Icons\\PinBase.png")
    base:SetAllPoints()

    local icon = pinFrame:CreateTexture(nil, "OVERLAY")
    icon:SetTexture("Interface\\AddOns\\" .. ADDON .. "\\Icons\\" .. ADDON .. ".png")
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", pinFrame, "TOP", 0, -18)

    local hop = pinFrame:CreateAnimationGroup()
    hop:SetLooping("BOUNCE")
    local move = hop:CreateAnimation("Translation")
    move:SetOffset(0, 8)
    move:SetDuration(0.45)
    move:SetSmoothing("IN_OUT")
    hop:Play()

    pinHolder:SetScript("OnUpdate", function(self)
        local st = pinState
        local canvasNow = mapCanvas()
        local stitched = st and canvasNow and ns.OpenMap_Stitched and ns.OpenMap_Stitched()
        if not (st and canvasNow and (stitched or WorldMapFrame:GetMapID() == st.map)) then
            self:SetAlpha(0)
            return
        end
        local w, h = canvasNow:GetWidth(), canvasNow:GetHeight()
        if stitched then
            -- the map underneath follows the view: placed again every frame, by where the spot is in the world
            if st.world == nil then
                local c, wx, wy = worldPos(st.map, st.x / 100, st.y / 100)
                st.world = c and { c, wx, wy } or false
            end
            local mx, my
            if st.world then mx, my = ns.OpenMap_CanvasPos(st.world[1], st.world[2], st.world[3]) end
            if not mx then
                self:SetAlpha(0)
                return
            end
            self:SetAlpha(1)
            self:ClearAllPoints()
            self:SetPoint("CENTER", canvasNow, "TOPLEFT", mx * w, -my * h)
            self.st = nil -- (placed again as below once back on the game's own map)
        else
            self:SetAlpha(1)
            if w ~= self.w or h ~= self.h or st ~= self.st then
                self.w, self.h, self.st = w, h, st
                self:ClearAllPoints()
                self:SetPoint("CENTER", canvasNow, "TOPLEFT", st.x / 100 * w, -st.y / 100 * h)
            end
        end
        local scale = WorldMapFrame.GetCanvasScale and WorldMapFrame:GetCanvasScale() or 1
        if scale and scale > 0 and scale ~= self.scale then
            self.scale = scale
            pinFrame:SetScale(1 / scale)
        end
    end)
    WorldMapFrame:HookScript("OnHide", function() pinState = nil end)
    return true
end

function ns.SetMapPin(map, x, y)
    pinState = { map = map, x = x, y = y }
    ensurePin()
end

function ns.ClearMapPin()
    pinState = nil
end

-- Opens the world map on the location's zone and, with coordinates, leaves the spot marked.
function ns.ShowOnMap(loc, title)
    local map = ns.ResolveZone(loc)
    if not map then
        ns.Print(ns.L["No map location available for this quest giver."])
        return false
    end
    -- the map opens under our window when this covers the screen (the tree on the whole screen, a maximized quest page):
    -- put it back to its normal size so the map is seen
    if ns.UI_RestoreForMap then ns.UI_RestoreForMap() end
    if hasCoords(loc) then
        ns.SetWaypoint(loc, title)
        -- asked for by hand: the spot is marked on the map even with the map marker switched off
        ns.SetMapPin(ns.ResolveMap(loc), loc.x, loc.y)
    else
        ns.ClearMapPin()
    end
    local opened = false
    if OpenWorldMap then
        opened = pcall(OpenWorldMap, map)
    end
    if not opened and WorldMapFrame then
        opened = pcall(function()
            if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
            WorldMapFrame:SetMapID(map)
        end)
    end
    ensurePin()
    return opened
end

-- What the waypoint is for (the optional tag given to SetWaypoint, e.g. a quest step), so the tables can
-- mark it. It is forgotten when the game's waypoint is moved or cleared by something else.
local focus
function ns.FocusTag()
    return focus and focus.tag
end

local function focusChanged()
    if ns.Search_Refresh then ns.Search_Refresh() end
end

local function checkFocus()
    if not (focus and focus.blizzard) then return end
    local p = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
    local pos = p and p.position
    if not (pos and p.uiMapID == focus.map and math.abs(pos.x - focus.x) < 1e-3 and math.abs(pos.y - focus.y) < 1e-3) then
        focus = nil
        focusChanged()
    end
end

local focusEvents = CreateFrame("Frame")
pcall(focusEvents.RegisterEvent, focusEvents, "USER_WAYPOINT_UPDATED")
focusEvents:SetScript("OnEvent", checkFocus)

-- Navegao!! (a separate addon, optional): with it, what the player sends somewhere by hand (the details' Navigate,
-- an objective clicked in the focus window, the quest menu) becomes a route there, flights, boats and hearthstone
-- included, instead of a straight-line waypoint; the quest menu can also add the spot to the route as one more stop.
-- The waypoints the focus window moves on its own as objectives are done stay as they are, so they never undo a route
-- the player planned. Read when used, so the order the two addons load in doesn't matter.
function ns.HasNavegao()
    return type(NavegaoAPI) == "table" and type(NavegaoAPI.NavigateTo) == "function"
end

-- A route to the spot (or, with `asStop`, one more stop on the route). false without Navegao or a place for it.
function ns.Navigate(loc, title, asStop)
    local map = ns.ResolveMap(loc)
    if not (map and ns.HasNavegao()) then return false end
    local call = asStop and NavegaoAPI.AddStop or NavegaoAPI.NavigateTo
    local ok, done = pcall(call, map, loc.x / 100, loc.y / 100, title)
    if not (ok and done) then return false end
    ns.Print((asStop and ns.L["Added to the route: %s"] or ns.L["On the way to %s"]):format(title or ""))
    return true
end

-- Sends the player to a spot they chose: a route with Navegao, the usual waypoint without it.
function ns.GoTo(loc, title, tag)
    if ns.HasNavegao() and ns.Navigate(loc, title) then return true end
    return ns.SetWaypoint(loc, title, tag)
end

-- `quiet`: no chat message (the focus window moves the waypoint on its own as objectives are done).
function ns.SetWaypoint(loc, title, tag, quiet)
    local map = ns.ResolveMap(loc)
    if not map then
        if not quiet then ns.Print(ns.L["No map location available for this quest giver."]) end
        return false
    end
    local x, y = loc.x / 100, loc.y / 100
    -- each kind of marker can be switched off on its own (ns.HelperOn): TomTom's arrow, or the game's waypoint when
    -- TomTom isn't used, and our pin on the world map
    local helperOn = ns.HelperOn or function() return true end
    local pin = helperOn("mapPin")
    local useTomTom = TomTom and TomTom.AddWaypoint and helperOn("tomtom")
    local useGame = not useTomTom and C_Map.SetUserWaypoint and UiMapPoint and helperOn("gameWaypoint")
    if pin then ns.SetMapPin(map, loc.x, loc.y) else ns.ClearMapPin() end
    -- TomTom keeps every waypoint it is given: the one we set before goes away, so they don't pile up
    if focus and focus.uid and TomTom and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, focus.uid) end
    -- set before the game's call: it fires the event that checks it
    focus = { tag = tag, map = map, x = x, y = y, blizzard = useGame and true or false }
    if useTomTom then
        focus.uid = TomTom:AddWaypoint(map, x, y, { title = title, persistent = false, minimap = true, world = true, crazy = true })
    elseif useGame then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(map, x, y))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
    elseif not pin then
        focus = nil
        if not quiet then ns.Print(ns.L["Waypoints are off: turn on TomTom's arrow, the game's waypoint or the map marker in the preferences."]) end
        return false
    end
    if not quiet then ns.Print(ns.L["Waypoint set: %s"]:format(title)) end
    return true
end

-- Takes away the waypoint the addon set (its map pin, TomTom's arrow, the game's own waypoint), if it is still
-- the one there: a waypoint the player set by hand since is left alone.
function ns.ClearWaypoint()
    ns.ClearMapPin()
    if not focus then return end
    if focus.uid and TomTom and TomTom.RemoveWaypoint then pcall(TomTom.RemoveWaypoint, TomTom, focus.uid) end
    if focus.blizzard and C_Map.ClearUserWaypoint then
        local p = C_Map.GetUserWaypoint and C_Map.GetUserWaypoint()
        local pos = p and p.position
        if pos and p.uiMapID == focus.map and math.abs(pos.x - focus.x) < 1e-3 and math.abs(pos.y - focus.y) < 1e-3 then
            C_Map.ClearUserWaypoint()
        end
    end
    focus = nil
    focusChanged()
end
