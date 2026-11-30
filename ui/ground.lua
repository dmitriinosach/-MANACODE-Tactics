local _, ns = ...
local cos = math.cos
local floor = math.floor
local max = math.max
local min = math.min
local pi = math.pi
local sin = math.sin
local CIRCLE_SIDES = 48
local FEET_YARDS = 1.5
local ARROW_YARDS = 10
local CIRCLE_YARDS = 5
local HEAD_YARDS = 1.2
local DOT_PX = 10
local PANEL_W = 250
local ROW = 24
local PAD = 10
local STEP_CANVAS = 2
local ZOOM_MAX = 50
local RANGE = 60
local PITCH_STEP = 5
local FADE = 0.35
local KEY_GAP = 4
local KEY_ROLE = { face = "tip.key", side = "tip.keySide", text = "tip.keyText" }
local GRID_RINGS = { 5, 10, 20 }
local GRID_CROSS = 20
local ALLY_YARDS = 1
local GRID_C = { 0.6, 0.95, 1, 0.9 }
local ALLY_C = { 0.4, 1, 0.45, 1 }
local DRAG_PX = 4
local STEP_YARDS = 0.5
local SIMPLIFY_YARDS = 0.3
local FIGURE = { circle = "O", arrow = "A" }
local V = { renders = 0 }
ns.GroundView = V
local G = ns.Ground
local T = ns.THEME
local Cam = ns.GroundCam
local layer, ink, labels, panel, status, camLine, gridBtn, catch
local lastCam
local lastYpp, lastKey
local pen
local poly
local values = {}
local shifts = {}
local db
local keys
local px0, py0 = 0, 0
local alpha
local PARAMS = {
    { key = "dist", label = "GROUND_DIST", step = 1, lo = 0, hi = ZOOM_MAX, fmt = "%.0f", cam = true },
    { key = "pitch", label = "GROUND_PITCH", step = PITCH_STEP, lo = 0, hi = 90, fmt = "%.0f", cam = true },
    { key = "top", label = "GROUND_TOP_STOP", step = 0.5, lo = 80, hi = 90, fmt = "%.1f" },
    { key = "height", label = "GROUND_HEIGHT", step = 0.1, lo = 0, hi = 5, fmt = "%.1f" },
}
function V.Bind(saved)
    db = saved
    Cam.Bind(saved)
end
function V.IsOn()
    return db ~= nil and db.on == true
end
local function ShowValue(p)
    for i = 1, #PARAMS do
        local fs = values[p]
        if PARAMS[i].key == p and fs then
            local text = string.format(PARAMS[i].fmt, db[p])
            if fs.tacText ~= text then
                fs.tacText = text
                fs:SetText(text)
            end
        end
    end
end
function V.Line()
    if not camLine then return end
    local text
    if Cam.Live() then
        text = string.format(ns.T("GROUND_CAM_LIVE"), db.pitch, db.dist, Cam.Yaw())
    else
        text = string.format(ns.T("GROUND_CAM_POSE"), Cam.Speed())
    end
    if camLine.msg ~= text then
        camLine.msg = text
        camLine:SetText(text)
    end
end
local function PaintShifts()
    local off = Cam.Live()
    for i = 1, #PARAMS do
        local p = PARAMS[i]
        local b = shifts[p.key]
        if b and p.cam and b.off ~= off then
            b.off = off
            ns.UI.Off(b[1], off)
            ns.UI.Off(b[2], off)
        end
    end
end
local function Alpha(a)
    if alpha ~= a then
        alpha = a
        layer:SetAlpha(a)
    end
end
local function Seg(cam, ax, ay, bx, by, w, c)
    ax, ay, bx, by = G.ClipRange(ax, ay, bx, by, px0, py0, RANGE)
    if not ax then return end
    local x1, y1, x2, y2 = G.Segment(cam, ax, ay, bx, by)
    if x1 then ink:Seg(x1, y1, x2, y2, w, c) end
end
local function Path(cam, pts, w, c)
    for i = 1, #pts - 3, 2 do Seg(cam, pts[i], pts[i + 1], pts[i + 2], pts[i + 3], w, c) end
end
local function Circle(cam, X, Y, r, w, c)
    local px, py = X + r, Y
    for i = 1, CIRCLE_SIDES do
        local a = i / CIRCLE_SIDES * 2 * pi
        local nx, ny = X + r * cos(a), Y + r * sin(a)
        Seg(cam, px, py, nx, ny, w, c)
        px, py = nx, ny
    end
end
local function Label(cam, X, Y, text, c)
    local sx, sy = G.Project(cam, X, Y)
    if sx then labels:Put(sx, sy, text, c) end
end
local function ToWorld(pts, ypp)
    local out = {}
    for i = 1, #pts - 1, 2 do
        out[i], out[i + 1] = G.World(pts[i], pts[i + 1], ypp)
    end
    return out
end
local function Width(s)
    return 2 + (s.w or ns.Wire.WIDTH) * 1.5
end
local function Status(msg)
    if not status then return end
    if status.msg ~= msg then
        status.msg = msg
        status:SetText(msg or "")
    end
end
local function PaintGrid(cam, px, py, ypp)
    for i = 1, #GRID_RINGS do
        Circle(cam, px, py, GRID_RINGS[i], 1, GRID_C)
        Label(cam, px + GRID_RINGS[i], py, tostring(GRID_RINGS[i]), GRID_C)
    end
    local dirs = { { 0, 1, "GROUND_N" }, { 0, -1, "GROUND_S" }, { -1, 0, "GROUND_W" }, { 1, 0, "GROUND_E" } }
    for i = 1, #dirs do
        local d = dirs[i]
        local ex, ey = px + d[1] * GRID_CROSS, py + d[2] * GRID_CROSS
        Seg(cam, px, py, ex, ey, 1, GRID_C)
        Label(cam, ex, ey, ns.T(d[3]), GRID_C)
    end
    local n = GetNumRaidMembers()
    local units = n > 0 and n or GetNumPartyMembers()
    for i = 1, units do
        local unit = (n > 0 and "raid" or "party") .. i
        if not UnitIsUnit(unit, "player") then
            local x, y = ns.Where.Unit(unit)
            if x then
                local X, Y = G.World(x, y, ypp)
                if G.Dist(X, Y, px, py) <= RANGE then
                    Circle(cam, X, Y, ALLY_YARDS, 2, ALLY_C)
                    Label(cam, X, Y, UnitName(unit) or "", ALLY_C)
                end
            end
        end
    end
end
local function CursorGround()
    if not lastCam or not catch then return nil end
    local s = catch:GetEffectiveScale()
    local mx, my = GetCursorPosition()
    local cx, cy = catch:GetCenter()
    local sx, sy = mx / s - cx, cy - my / s
    local X, Y = G.Unproject(lastCam, sx, sy)
    if not X or G.Dist(X, Y, px0, py0) > RANGE then return nil end
    local x, y = G.Canvas(X, Y, lastYpp)
    return x, y, sx, sy
end
local function FinishPoly()
    local pts = poly
    poly = nil
    if pts and #pts >= 4 and lastKey then ns.Net.Draw(lastKey, "L", ns.db.color, pts, ns.db.width) end
end
local function FinishPen()
    local d = pen
    pen = nil
    if not d or not lastKey then return end
    local b = ns.db
    if d.fig and d.moved then
        ns.Net.Draw(lastKey, d.fig, b.color, d.raw, b.width)
    elseif d.curve and d.moved and #d.raw >= 4 then
        local pts = ns.Geom.SimplifyTo(d.raw, SIMPLIFY_YARDS / lastYpp, ns.Wire.MAX_POINTS)
        ns.Net.Draw(lastKey, "C", b.color, pts, b.width)
    elseif b.tool == "line" then
        poly = poly or {}
        local n = #poly
        poly[n + 1], poly[n + 2] = d.raw[1], d.raw[2]
        if #poly / 2 >= ns.Wire.MAX_POINTS then FinishPoly() end
    else
        ns.Net.Mark(lastKey, nil, b.stamp, d.raw[1], d.raw[2])
    end
end
local function Track()
    if not pen then return end
    local x, y, sx, sy = CursorGround()
    if not x then return end
    if not pen.moved and (sx - pen.sx) ^ 2 + (sy - pen.sy) ^ 2 >= DRAG_PX * DRAG_PX then pen.moved = true end
    local r = pen.raw
    if pen.fig then
        r[3], r[4] = x, y
    elseif pen.curve and pen.moved then
        local n = #r
        if ((x - r[n - 1]) ^ 2 + (y - r[n]) ^ 2) * lastYpp * lastYpp >= STEP_YARDS * STEP_YARDS then
            r[n + 1], r[n + 2] = x, y
        end
    end
end
local function Arm()
    if not catch then return end
    local want = IsAltKeyDown() and lastCam ~= nil and ns.Rights.CanDraw(UnitName("player")) and true or false
    if catch.armed ~= want then
        catch.armed = want
        catch:EnableMouse(want)
        catch:EnableMouseWheel(want)
    end
    if want then
        Track()
        return
    end
    if pen then FinishPen() end
    if poly then FinishPoly() end
end
function V.PenDown(button)
    if button == "RightButton" then
        if poly then FinishPoly() end
        return
    end
    if button ~= "LeftButton" then return end
    local x, y, sx, sy = CursorGround()
    if not x then return end
    local tool = ns.db.tool
    local fig = FIGURE[tool]
    pen = { raw = fig and { x, y, x, y } or { x, y }, fig = fig, curve = tool == "curve", moved = false, sx = sx, sy = sy }
end
function V.PenUp(button)
    if button ~= "LeftButton" or not pen then return end
    Track()
    FinishPen()
    V.Paint()
end
local function PaintPen(cam, ypp)
    local c = T.ink[ns.db.color] or T.ink[1]
    if pen and pen.moved then
        local wp = ToWorld(pen.raw, ypp)
        if pen.fig == "O" then
            Circle(cam, wp[1], wp[2], G.Dist(wp[1], wp[2], wp[3], wp[4]), 3, c)
        else
            Path(cam, wp, 3, c)
        end
    end
    if poly then Path(cam, ToWorld(poly, ypp), 3, c) end
end
local function Blank(msg)
    Status(msg)
    Alpha(1)
    lastCam = nil
    Arm()
    ink:End()
    labels:End()
end
function V.Paint()
    if not layer or not layer:IsShown() then return end
    V.renders = V.renders + 1
    Cam.Tick()
    db.pitch = Cam.Pitch()
    ShowValue("pitch")
    ShowValue("dist")
    ShowValue("top")
    PaintShifts()
    V.Line()
    local w, h = WorldFrame:GetWidth(), WorldFrame:GetHeight()
    ink:Begin(w / 2, h / 2)
    labels:Begin(w / 2, h / 2)
    local key = ns.Where.Key()
    local ypp = ns.Where.YardsPerPx()
    local cx, cy = ns.Where.Unit("player")
    if not key or not ypp or not cx then return Blank(ns.T("GROUND_NOSCALE")) end
    local state = Cam.State()
    if state == "none" then return Blank(ns.T("GROUND_POSE_NEED")) end
    if state == "wait" then return Blank(ns.T("GROUND_POSE_WAIT")) end
    if state == "look" then return Blank(ns.T("GROUND_FREE")) end
    Status(nil)
    Alpha(state == "fade" and FADE or 1)
    local px, py = G.World(cx, cy, ypp)
    px0, py0 = px, py
    local cam = G.Camera(px, py, GetPlayerFacing() or 0, Cam.View(), h, Cam.Lift())
    if lastKey ~= key then pen, poly = nil, nil end
    lastCam, lastYpp, lastKey = cam, ypp, key
    Arm()
    Circle(cam, px, py, FEET_YARDS, 2, T.me)
    if db.grid then PaintGrid(cam, px, py, ypp) end
    PaintPen(cam, ypp)
    local list = ns.Board.Strokes(key)
    for i = 1, #list do
        local s = list[i]
        local c = T.ink[s.color] or T.ink[1]
        local wd = Width(s)
        if s.kind == "O" then
            local X, Y = G.World(s.pts[1], s.pts[2], ypp)
            local EX, EY = G.World(s.pts[3], s.pts[4], ypp)
            Circle(cam, X, Y, G.Dist(X, Y, EX, EY), wd, c)
        elseif s.kind == "A" then
            local wp = ToWorld(s.pts, ypp)
            Path(cam, wp, wd, c)
            local ax, ay, bx, by = wp[1], wp[2], wp[3], wp[4]
            local len = G.Dist(ax, ay, bx, by)
            if len > 0.1 then
                local ux, uy = (bx - ax) / len, (by - ay) / len
                local hx, hy = bx - ux * HEAD_YARDS, by - uy * HEAD_YARDS
                Seg(cam, bx, by, hx - uy * HEAD_YARDS * 0.6, hy + ux * HEAD_YARDS * 0.6, wd, c)
                Seg(cam, bx, by, hx + uy * HEAD_YARDS * 0.6, hy - ux * HEAD_YARDS * 0.6, wd, c)
            end
        elseif s.kind == "C" then
            Path(cam, ToWorld(ns.Geom.Spline(s.pts, STEP_CANVAS), ypp), wd, c)
        else
            Path(cam, ToWorld(s.pts, ypp), wd, c)
        end
    end
    local marks = ns.Board.Marks(key)
    for i = 1, #marks do
        local m = marks[i]
        local X, Y = G.World(m.x, m.y, ypp)
        if G.Dist(X, Y, px, py) <= RANGE then
            local sx, sy = G.Project(cam, X, Y)
            if sx then ink:Dot(sx, sy, DOT_PX, T.ping) end
            Circle(cam, X, Y, 1, 2, T.ping)
        end
    end
    ink:End()
    labels:End()
end
local function Here()
    local key, ypp = ns.Where.Key(), ns.Where.YardsPerPx()
    local x, y = ns.Where.Unit("player")
    if not key or not ypp or not x or not ns.Rights.CanDraw(UnitName("player")) then return nil end
    return key, x, y, ypp
end
function V.CircleHere()
    local key, x, y, ypp = Here()
    if not key then return end
    ns.Net.Draw(key, "O", ns.db.color, { x, y, x + CIRCLE_YARDS / ypp, y })
end
function V.DotHere()
    local key, x, y = Here()
    if not key then return end
    ns.Net.Mark(key, nil, "target", x, y)
end
function V.ArrowAhead()
    local key, x, y, ypp = Here()
    if not key then return end
    local a = GetPlayerFacing() or 0
    local d = ARROW_YARDS / ypp
    ns.Net.Draw(key, "A", ns.db.color, { x, y, x - sin(a) * d, y - cos(a) * d })
end
local function SavePos()
    local x, y = panel:GetLeft(), panel:GetTop()
    if x and y then db.x, db.y = x, y end
end
local function Shift(p, dir)
    if p.cam and Cam.Live() then return end
    if p.key == "dist" then
        if dir > 0 then CameraZoomOut(p.step) else CameraZoomIn(p.step) end
    elseif p.key == "pitch" then
        Cam.Step(dir * p.step)
    else
        local v = db[p.key] + dir * p.step
        if v < p.lo then v = p.lo elseif v > p.hi then v = p.hi end
        db[p.key] = floor(v * 10 + 0.5) / 10
    end
    V.Paint()
end
function V.Pose(target)
    if not db then return end
    if not V.IsOn() then V.SetOn(true) end
    Cam.Pose(target)
    V.Paint()
end
function V.TopView()
    V.Pose(nil)
end
function V.Grid()
    if not db then return end
    db.grid = not db.grid
    if gridBtn then gridBtn:SetActive(db.grid) end
    V.Paint()
end
local function BuildPanel()
    local Kit = ns.Kit
    panel = CreateFrame("Frame", "ManaCodeTacticsGroundPanel", UIParent)
    panel:SetFrameStrata(ns.LAYER.window)
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", function(self) self:StartMoving() end)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePos()
    end)
    Kit.Window(panel)
    panel:SetWidth(PANEL_W)
    local title = Kit.Str(panel, "GameFontNormal")
    Kit.Title(title)
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD)
    title:SetText(ns.T("GROUND"))
    local close = Kit.CloseButton(panel, function() V.SetOn(false) end)
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, -4)
    local y = -PAD - 22
    for i = 1, #PARAMS do
        local p = PARAMS[i]
        local label = Kit.Str(panel, "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 5)
        label:SetText(ns.T(p.label))
        local plus = Kit.Button(panel)
        plus:SetText("+")
        plus:SetWidth(ROW)
        plus:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, y)
        plus.onClick = function() Shift(p, 1) end
        local value = Kit.Str(panel, "GameFontHighlight")
        value:SetPoint("RIGHT", plus, "LEFT", -8, 0)
        value:SetWidth(40)
        value:SetJustifyH("CENTER")
        values[p.key] = value
        ShowValue(p.key)
        local minus = Kit.Button(panel)
        minus:SetText("-")
        minus:SetWidth(ROW)
        minus:SetPoint("RIGHT", value, "LEFT", -8, 0)
        minus.onClick = function() Shift(p, -1) end
        shifts[p.key] = { minus, plus }
        y = y - ROW - 4
    end
    y = y - 4
    local poses = { { "GROUND_POSE_TOP" }, { "GROUND_POSE_60", 60 }, { "GROUND_POSE_45", 45 } }
    local bw = (PANEL_W - PAD * 2 - 8) / #poses
    for i = 1, #poses do
        local b = Kit.Button(panel)
        b:SetText(ns.T(poses[i][1]))
        b:SetWidth(bw)
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + (i - 1) * (bw + 4), y)
        local target = poses[i][2]
        b.onClick = function() V.Pose(target) end
    end
    y = y - ROW - 4
    local acts = { { "GROUND_GRID", V.Grid }, { "GROUND_CIRCLE", V.CircleHere },
        { "GROUND_DOT", V.DotHere }, { "GROUND_ARROW", V.ArrowAhead } }
    for i = 1, #acts do
        local b = Kit.Button(panel)
        b:SetText(ns.T(acts[i][1]))
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y)
        b:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, y)
        b.onClick = acts[i][2]
        if acts[i][2] == V.Grid then
            gridBtn = b
            b:SetActive(db.grid == true)
        end
        y = y - ROW - 4
    end
    keys = ns.Keycap.New(panel, { color = function(role) return ns.Kit.RGB(KEY_ROLE[role]) end,
        backdrop = function() return Kit.Theme().button.backdropRound end })
    local hints = { { "KEY_ALT_LMB", "GROUND_KEY_DRAW" }, { "KEY_ALT_WHEEL", "GROUND_KEY_PITCH" } }
    for i = 1, #hints do
        local k = keys:Draw(i, ns.T(hints[i][1]))
        k.box:ClearAllPoints()
        k.box:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 2)
        local fs = Kit.Str(panel, "GameFontHighlightSmall")
        fs:SetPoint("LEFT", k.box, "RIGHT", keys.gap / 2, 1)
        fs:SetPoint("RIGHT", panel, "RIGHT", -PAD, 0)
        fs:SetJustifyH("LEFT")
        fs:SetText(ns.T(hints[i][2]))
        y = y - k.h - KEY_GAP
    end
    y = y - 4
    camLine = Kit.Str(panel, "GameFontHighlightSmall")
    Kit.Text(camLine, "text.secondary")
    camLine:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 2)
    camLine:SetWidth(PANEL_W - PAD * 2)
    camLine:SetJustifyH("LEFT")
    y = y - 30
    status = Kit.Str(panel, "GameFontHighlightSmall")
    Kit.Text(status, "text.warn")
    status:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 2)
    status:SetWidth(PANEL_W - PAD * 2)
    status:SetJustifyH("LEFT")
    panel:SetHeight(-y + PAD + 30)
    if db.x and db.y then
        panel:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.x, db.y)
    else
        panel:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -220)
    end
end
local function Build()
    layer = CreateFrame("Frame", "ManaCodeTacticsGround", WorldFrame)
    layer:SetAllPoints(WorldFrame)
    layer:SetFrameStrata("BACKGROUND")
    layer:EnableMouse(false)
    ink = ns.Ink.New(layer, "ARTWORK", 4000)
    labels = ns.Labels.New(layer)
    catch = CreateFrame("Frame", "ManaCodeTacticsGroundCatch", layer)
    catch:SetAllPoints(layer)
    catch:EnableMouse(false)
    catch:SetScript("OnMouseDown", function(_, button) V.PenDown(button) end)
    catch:SetScript("OnMouseUp", function(_, button) V.PenUp(button) end)
    catch:SetScript("OnMouseWheel", function(_, delta) Cam.Step(delta > 0 and PITCH_STEP or -PITCH_STEP) end)
    layer:Hide()
    BuildPanel()
    panel:Hide()
end
function V.SetOn(on)
    on = on and true or false
    if not db then return end
    db.on = on
    if on and not layer then Build() end
    if not layer then return end
    if on then
        layer:Show()
        panel:Show()
        ns.Ticker.On("ground", 0, V.Paint)
        V.Paint()
    else
        ns.Ticker.Off("ground")
        Cam.Off()
        pen, poly, lastCam = nil, nil, nil
        catch.armed = false
        catch:EnableMouse(false)
        catch:EnableMouseWheel(false)
        layer:Hide()
        panel:Hide()
    end
    if ns.BoardView.PaintBar then ns.BoardView.PaintBar() end
end
function V.Toggle()
    V.SetOn(not V.IsOn())
end
function V.Hook()
    Cam.Hook()
end
function V.Cam()
    return lastCam
end
function V.Layer()
    return layer
end
function V.Panel()
    return panel
end
