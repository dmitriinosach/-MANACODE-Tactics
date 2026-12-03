local _, ns = ...
local cos = math.cos
local sin = math.sin
local sqrt = math.sqrt
local W = {}
ns.Where = W
local place
local indoors
local measured
local function Sync()
    if WorldMapFrame and WorldMapFrame:IsShown() then return false end
    SetMapToCurrentZone()
    return true
end
function W.Refresh()
    if not Sync() and place then return place end
    local area = GetMapInfo()
    if not area or area == "" then
        place = nil
        return nil
    end
    place = { area = area, floor = GetCurrentMapDungeonLevel() or 0 }
    return place
end
function W.Place()
    return place
end
function W.Key()
    return place and ns.Board.Key(place.area, place.floor) or nil
end
function W.Unit(unit)
    local x, y = GetPlayerMapPosition(unit)
    if not x or (x == 0 and y == 0) then return nil, nil end
    return x * ns.CANVAS_W, y * ns.CANVAS_H
end
function W.Bind(saved)
    measured = saved
end
function W.YardsPerPx(p)
    p = p or place
    if not p then return nil end
    local byArea = ns.mapScale[p.area]
    local size = byArea and byArea[p.floor]
    if size then return size.w / ns.CANVAS_W end
    return measured and measured[ns.Board.Key(p.area, p.floor)] or nil
end
function W.SetMeasured(key, ypp)
    if measured then measured[key] = ypp end
end
function W.RoomAt(p, x, y)
    if not p or not x then return nil end
    local best, bestD
    for _, r in pairs(ns.rooms) do
        if r.area == p.area and r.floor == p.floor then
            local dx, dy = x - r.cx, y - r.cy
            local d = sqrt(dx * dx + dy * dy)
            if d <= r.r * 1.3 and (not bestD or d / r.r < bestD) then best, bestD = r, d / r.r end
        end
    end
    return best
end
function W.Indoors()
    if indoors then return indoors end
    local zoom = Minimap:GetZoom()
    if GetCVar("minimapZoom") == GetCVar("minimapInsideZoom") then
        Minimap:SetZoom(zoom < 2 and zoom + 1 or zoom - 1)
    end
    indoors = (tonumber(GetCVar("minimapZoom")) == Minimap:GetZoom()) and "outdoor" or "indoor"
    Minimap:SetZoom(zoom)
    return indoors
end
function W.ForgetIndoors()
    indoors = nil
end
function W.MinimapYards()
    local t = ns.minimapYards[W.Indoors()]
    return t[Minimap:GetZoom()] or t[0]
end
local function Facing()
    if GetCVar("rotateMinimap") == "1" then return GetPlayerFacing() or 0 end
    return 0
end
function W.PingToCanvas(fx, fy)
    local px, py = W.Unit("player")
    local ypp = W.YardsPerPx()
    if not px or not ypp then return nil, nil end
    local yards = W.MinimapYards()
    local ex, ny = fx * yards, fy * yards
    local a = Facing()
    if a ~= 0 then
        local c, s = cos(a), sin(a)
        ex, ny = ex * c - ny * s, ex * s + ny * c
    end
    return px + ex / ypp, py - ny / ypp
end
function W.CanvasToPing(x, y)
    local px, py = W.Unit("player")
    local ypp = W.YardsPerPx()
    if not px or not ypp then return nil, nil end
    local yards = W.MinimapYards()
    local ex, ny = (x - px) * ypp, (py - y) * ypp
    local a = Facing()
    if a ~= 0 then
        local c, s = cos(-a), sin(-a)
        ex, ny = ex * c - ny * s, ex * s + ny * c
    end
    local w = Minimap:GetWidth()
    local dx, dy = ex / yards * w, ny / yards * w
    if dx * dx + dy * dy > (w / 2) * (w / 2) then return nil, nil end
    return dx, dy
end
function W.KeyScale(key)
    if not key then return nil end
    local area, fl = string.match((string.gsub(key, "^[RM]:", "")), "^(%a%w*):(%d+)$")
    if not area then return nil end
    return W.YardsPerPx({ area = area, floor = tonumber(fl) })
end
function W.CircleYards(key, pts)
    local ypp = W.KeyScale(key)
    if not ypp then return nil end
    local r = sqrt((pts[3] - pts[1]) ^ 2 + (pts[4] - pts[2]) ^ 2)
    return math.floor(r * ypp + 0.5)
end
function W.SetCircleYards(key, pts, yards)
    local ypp = W.KeyScale(key)
    if not ypp then return pts end
    if yards < 1 then yards = 1 end
    local dx, dy = pts[3] - pts[1], pts[4] - pts[2]
    local r = sqrt(dx * dx + dy * dy)
    if r < 1e-6 then dx, dy, r = 1, 0, 1 end
    local k = yards / ypp / r
    pts[3], pts[4] = pts[1] + dx * k, pts[2] + dy * k
    return pts
end
