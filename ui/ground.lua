local _, ns = ...
local abs = math.abs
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
local STAMP_YARDS = 3
local RAID_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local PANEL_W = 250
local ROW = 24
local PAD = 10
local STEP_CANVAS = 2
local ZOOM_MAX = 50
local ZOOM_STEP = 2
local START_PITCH = 45
local RANGE = 60
local PITCH_STEP = 2
local PANEL_PITCH_STEP = 1
local PANEL_DROP = 6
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
local RAID_UNDER = 0.35
local RESYNC = 1
local NOTE_DROP = 6
local NOTE_PAD = 8
local FIGURE = { circle = "O", arrow = "A" }
local V = { renders = 0 }
ns.GroundView = V
local G = ns.Ground
local T = ns.THEME
local Cam = ns.GroundCam
local stampTex = {}
local stampShown = 0
local layer, ink, labels, panel, content, foldBtn, status, camLine, gridBtn, followBtn, catch, note, noteText
local zoneDirty = false
local resyncAt = 0
local HEAD_H = 34
local fullH = 0
local turn
local lastCam
local lastYpp, lastKey
local pen
local poly
local values = {}
local db
local keys
local px0, py0 = 0, 0
local alpha
local PARAMS = {
    { key = "dist", label = "GROUND_DIST", step = 1, lo = 0, hi = ZOOM_MAX, fmt = "%.0f" },
    { key = "pitch", label = "GROUND_PITCH", step = PANEL_PITCH_STEP, lo = 0, hi = 90, fmt = "%.0f" },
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
    local text = string.format(ns.T("GROUND_CAM_POSE"), Cam.Speed())
    if camLine.msg ~= text then
        camLine.msg = text
        camLine:SetText(text)
    end
end
local function Alpha(a)
    if alpha ~= a then
        alpha = a
        layer:SetAlpha(a)
    end
end
local function Seg(cam, ax, ay, bx, by, w, c, alpha)
    ax, ay, bx, by = G.ClipRange(ax, ay, bx, by, px0, py0, RANGE)
    if not ax then return end
    local x1, y1, x2, y2 = G.Segment(cam, ax, ay, bx, by)
    if x1 then ink:Seg(x1, y1, x2, y2, w, c, alpha) end
end
local function Path(cam, pts, w, c, alpha)
    for i = 1, #pts - 3, 2 do Seg(cam, pts[i], pts[i + 1], pts[i + 2], pts[i + 3], w, c, alpha) end
end
local function Circle(cam, X, Y, r, w, c, alpha)
    local px, py = X + r, Y
    for i = 1, CIRCLE_SIDES do
        local a = i / CIRCLE_SIDES * 2 * pi
        local nx, ny = X + r * cos(a), Y + r * sin(a)
        Seg(cam, px, py, nx, ny, w, c, alpha)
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
    if status and status.msg ~= msg then
        status.msg = msg
        status:SetText(msg or "")
    end
    if not note or note.msg == msg then return end
    note.msg = msg
    if not msg then
        note:Hide()
        return
    end
    noteText:SetText(msg)
    note:SetWidth(noteText:GetStringWidth() + NOTE_PAD * 2)
    note:SetHeight(noteText:GetStringHeight() + NOTE_PAD * 2)
    local bar = ns.BoardView.Bar()
    note:ClearAllPoints()
    if bar and ns.BoardView.BarOut() then
        note:SetPoint("TOP", bar, "BOTTOM", 0, -NOTE_DROP)
    else
        note:SetPoint("TOP", UIParent, "TOP", 0, -60)
    end
    note:Show()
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
local function Cursor()
    local s = catch:GetEffectiveScale()
    local mx, my = GetCursorPosition()
    local cx, cy = catch:GetCenter()
    return mx / s - cx, cy - my / s
end
local function CursorGround()
    if not lastCam or not catch then return nil end
    local sx, sy = Cursor()
    local X, Y = G.Unproject(lastCam, sx, sy)
    if not X or G.Dist(X, Y, px0, py0) > RANGE then return nil end
    local x, y = G.Canvas(X, Y, lastYpp)
    return x, y, sx, sy
end
local function InkOf(key)
    if ns.db.mine then return ns.Net.Mine(key) end
    return key
end
local function FinishPoly()
    local pts = poly
    poly = nil
    if pts and #pts >= 4 and lastKey then ns.Net.Draw(InkOf(lastKey), "L", ns.db.color, pts, ns.db.width) end
end
local function FinishPen()
    local d = pen
    pen = nil
    if not d or not lastKey then return end
    local b = ns.db
    if d.fig and d.moved then
        ns.Net.Draw(InkOf(lastKey), d.fig, b.color, d.raw, b.width)
    elseif d.curve and d.moved and #d.raw >= 4 then
        local pts = ns.Geom.SimplifyTo(d.raw, SIMPLIFY_YARDS / lastYpp, ns.Wire.MAX_POINTS)
        ns.Net.Draw(InkOf(lastKey), "C", b.color, pts, b.width)
    elseif b.tool == "line" then
        poly = poly or {}
        local n = #poly
        poly[n + 1], poly[n + 2] = d.raw[1], d.raw[2]
        if #poly / 2 >= ns.Wire.MAX_POINTS then FinishPoly() end
    else
        ns.Net.Mark(InkOf(lastKey), nil, b.stamp, d.raw[1], d.raw[2])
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
local function Turn()
    if not turn then return end
    local x, y = Cursor()
    local dx, dy = x - turn.x, y - turn.y
    if dx == 0 and dy == 0 then return end
    turn.x, turn.y = x, y
    turn.far = turn.far + abs(dx) + abs(dy)
    Cam.Drag(dx, dy)
end
function V.PenDown(button)
    if button == "RightButton" then
        local x, y = Cursor()
        turn = { x = x, y = y, far = 0 }
        Cam.DragStart()
        return
    end
    if button ~= "LeftButton" or not ns.BoardView.CanDraw() then return end
    local x, y, sx, sy = CursorGround()
    if not x then return end
    local tool = ns.db.tool
    local fig = FIGURE[tool]
    pen = { raw = fig and { x, y, x, y } or { x, y }, fig = fig, curve = tool == "curve", moved = false, sx = sx, sy = sy }
end
function V.PenUp(button)
    if button == "RightButton" then
        local d = turn
        turn = nil
        Cam.DragStop()
        if d and d.far < DRAG_PX and poly then FinishPoly() end
        return
    end
    if button ~= "LeftButton" or not pen then return end
    Track()
    FinishPen()
    V.Paint()
end
function V.Wheel(delta)
    if IsAltKeyDown() then
        Cam.Step(delta > 0 and PITCH_STEP or -PITCH_STEP)
    elseif delta > 0 then
        CameraZoomIn(ZOOM_STEP)
    else
        CameraZoomOut(ZOOM_STEP)
    end
end
local function HideStamps(shown)
    for i = shown + 1, stampShown do stampTex[i]:Hide() end
    stampShown = shown
end
local function GroundStamp(cam, n, X, Y, id, alpha)
    local d = ns.stampDefs[id]
    if not d then return false end
    local r = STAMP_YARDS / 2
    local rx, ry = cam.rx, cam.ry
    local fx, fy = -ry, rx
    local ax, ay = G.Project(cam, X - r * rx + r * fx, Y - r * ry + r * fy)
    local bx, by = G.Project(cam, X + r * rx + r * fx, Y + r * ry + r * fy)
    local cx, cy = G.Project(cam, X - r * rx - r * fx, Y - r * ry - r * fy)
    if not ax or not bx or not cx then return false end
    local tex = stampTex[n]
    if not tex then
        tex = layer:CreateTexture(nil, "OVERLAY")
        stampTex[n] = tex
    end
    local file = d.mark and (RAID_ICON .. d.mark) or ns.StampTexture(id)
    if tex.tacFile ~= file then
        tex:SetTexture(file)
        tex.tacFile = file
    end
    alpha = alpha or 1
    if tex.tacAlpha ~= alpha then
        tex.tacAlpha = alpha
        tex:SetAlpha(alpha)
    end
    return ink:Affine(tex, ax, ay, bx - ax, by - ay, cx - ax, cy - ay)
end
local function RingLabel(cam, key, pts, X, Y, R, c)
    local yd = ns.Where.CircleYards(key, pts)
    if not yd then return end
    Label(cam, X - cam.ry * R, Y + cam.rx * R, string.format(ns.T("YARDS"), yd), c)
end
local function PaintPen(cam, ypp)
    local c = T.ink[ns.db.color] or T.ink[1]
    if pen and pen.moved then
        local wp = ToWorld(pen.raw, ypp)
        if pen.fig == "O" then
            local R = G.Dist(wp[1], wp[2], wp[3], wp[4])
            Circle(cam, wp[1], wp[2], R, 3, c)
            RingLabel(cam, lastKey, pen.raw, wp[1], wp[2], R, c)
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
    ink:End()
    labels:End()
    HideStamps(0)
end
local function PaintBoard(cam, inkKey, key, ypp, px, py, alpha, shown)
    local list = ns.Board.Strokes(inkKey)
    for i = 1, #list do
        local s = list[i]
        if ns.Board.Shown(inkKey, s) then
            local c = T.ink[s.color] or T.ink[1]
            local wd = Width(s)
            if s.kind == "O" then
                local X, Y = G.World(s.pts[1], s.pts[2], ypp)
                local EX, EY = G.World(s.pts[3], s.pts[4], ypp)
                local R = G.Dist(X, Y, EX, EY)
                Circle(cam, X, Y, R, wd, c, alpha)
                if not alpha and G.Dist(X, Y, px, py) <= RANGE then RingLabel(cam, key, s.pts, X, Y, R, c) end
            elseif s.kind == "A" then
                local wp = ToWorld(s.pts, ypp)
                Path(cam, wp, wd, c, alpha)
                local ax, ay, bx, by = wp[1], wp[2], wp[3], wp[4]
                local len = G.Dist(ax, ay, bx, by)
                if len > 0.1 then
                    local ux, uy = (bx - ax) / len, (by - ay) / len
                    local hx, hy = bx - ux * HEAD_YARDS, by - uy * HEAD_YARDS
                    Seg(cam, bx, by, hx - uy * HEAD_YARDS * 0.6, hy + ux * HEAD_YARDS * 0.6, wd, c, alpha)
                    Seg(cam, bx, by, hx + uy * HEAD_YARDS * 0.6, hy - ux * HEAD_YARDS * 0.6, wd, c, alpha)
                end
            elseif s.kind == "C" then
                Path(cam, ToWorld(ns.Geom.Spline(s.pts, STEP_CANVAS), ypp), wd, c, alpha)
            else
                Path(cam, ToWorld(s.pts, ypp), wd, c, alpha)
            end
        end
    end
    local marks = ns.Board.Marks(inkKey)
    for i = 1, #marks do
        local m = marks[i]
        local X, Y = G.World(m.x, m.y, ypp)
        if ns.Board.Shown(inkKey, m) and G.Dist(X, Y, px, py) <= RANGE
            and GroundStamp(cam, shown + 1, X, Y, m.icon, alpha) then
            shown = shown + 1
            local d = ns.stampDefs[m.icon]
            if d and d.target then
                local sx, sy = G.Project(cam, X, Y)
                if sx then ink:Dot(sx, sy, DOT_PX, T.ink[2], alpha) end
            end
        end
    end
    return shown
end
local function Resync(now)
    if WorldMapFrame and WorldMapFrame:IsShown() then return end
    zoneDirty, resyncAt = false, now
    local before = ns.Where.Key()
    ns.Where.Refresh()
    local key = ns.Where.Key()
    if key == before then return end
    if key then ns.Net.Query(key) end
    ns.BoardView.Moved()
end
function V.Paint()
    if not layer or not layer:IsShown() then return end
    V.renders = V.renders + 1
    Turn()
    Cam.Tick()
    db.pitch = Cam.Pitch()
    ShowValue("pitch")
    ShowValue("dist")
    V.Line()
    local now = GetTime()
    if zoneDirty or (not ns.Where.Unit("player") and now - resyncAt > RESYNC) then Resync(now) end
    local w, h = WorldFrame:GetWidth(), WorldFrame:GetHeight()
    ink:Begin(w / 2, h / 2)
    labels:Begin(w / 2, h / 2)
    local key = ns.Where.Key()
    if not key then return Blank(ns.T("GROUND_NOSCALE")) end
    local cx, cy = ns.Where.Unit("player")
    if not cx then return Blank(ns.T("GROUND_NOPOS")) end
    local ypp = ns.Where.YardsPerPx()
    if not ypp then
        ns.Survey.Step(now)
        ypp = ns.Where.YardsPerPx()
        if not ypp then return Blank(string.format(ns.T("GROUND_MEASURE"), floor(ns.Survey.Progress() * 100))) end
    end
    Status(Cam.Drift() and ns.T("GROUND_DRIFT") or nil)
    Alpha(Cam.State() == "fade" and FADE or 1)
    local px, py = G.World(cx, cy, ypp)
    px0, py0 = px, py
    local cam = G.Camera(px, py, GetPlayerFacing() or 0, Cam.View(), h, Cam.Lift())
    if lastKey ~= key then pen, poly = nil, nil end
    lastCam, lastYpp, lastKey = cam, ypp, key
    Track()
    Circle(cam, px, py, FEET_YARDS, 2, T.me)
    if db.grid then PaintGrid(cam, px, py, ypp) end
    PaintPen(cam, ypp)
    local inkKey = InkOf(key)
    local shown = 0
    if inkKey ~= key then shown = PaintBoard(cam, key, key, ypp, px, py, RAID_UNDER, shown) end
    shown = PaintBoard(cam, inkKey, key, ypp, px, py, nil, shown)
    HideStamps(shown)
    ink:End()
    labels:End()
end
function V.OnZone()
    zoneDirty = true
end
local function Here()
    local key, ypp = ns.Where.Key(), ns.Where.YardsPerPx()
    local x, y = ns.Where.Unit("player")
    if not key or not ypp or not x or not ns.BoardView.CanDraw() then return nil end
    return InkOf(key), x, y, ypp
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
    if not V.IsOn() then return end
    Cam.Aim(target)
    V.Paint()
end
function V.Follow()
    if not db then return end
    db.follow = not db.follow or nil
    if followBtn then followBtn:SetActive(db.follow == true) end
end
function V.Fold(on)
    if not db then return end
    db.fold = on and true or nil
    if not panel then return end
    panel:SetHeight(on and HEAD_H or fullH)
    if on then content:Hide() else content:Show() end
    foldBtn:SetText(ns.T(on and "GROUND_UNFOLD" or "GROUND_FOLD"))
    foldBtn:SetWidth(ns.UI.TextWidth(foldBtn))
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
    title:SetText(ns.T("GROUND_BTN"))
    local close = Kit.CloseButton(panel, function() V.ShowPanel(false) end)
    close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, -4)
    foldBtn = Kit.Button(panel)
    foldBtn:SetText(ns.T(db.fold and "GROUND_UNFOLD" or "GROUND_FOLD"))
    foldBtn:SetWidth(ns.UI.TextWidth(foldBtn))
    foldBtn:SetPoint("RIGHT", close, "LEFT", -4, 0)
    foldBtn.onClick = function() V.Fold(not db.fold) end
    content = CreateFrame("Frame", nil, panel)
    content:SetAllPoints(panel)
    local y = -PAD - 26
    for i = 1, #PARAMS do
        local p = PARAMS[i]
        local label = Kit.Str(content, "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 5)
        label:SetText(ns.T(p.label))
        local plus = Kit.Button(content)
        plus:SetText("+")
        plus:SetWidth(ROW)
        plus:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, y)
        plus.onClick = function() Shift(p, 1) end
        local value = Kit.Str(content, "GameFontHighlight")
        value:SetPoint("RIGHT", plus, "LEFT", -8, 0)
        value:SetWidth(40)
        value:SetJustifyH("CENTER")
        values[p.key] = value
        ShowValue(p.key)
        local minus = Kit.Button(content)
        minus:SetText("-")
        minus:SetWidth(ROW)
        minus:SetPoint("RIGHT", value, "LEFT", -8, 0)
        minus.onClick = function() Shift(p, -1) end
        y = y - ROW - 4
    end
    y = y - 4
    local poses = { { "GROUND_POSE_TOP" }, { "GROUND_POSE_60", 60 }, { "GROUND_POSE_45", 45 } }
    local bw = (PANEL_W - PAD * 2 - 8) / #poses
    for i = 1, #poses do
        local b = Kit.Button(content)
        b:SetText(ns.T(poses[i][1]))
        b:SetWidth(bw)
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + (i - 1) * (bw + 4), y)
        local target = poses[i][2]
        b.onClick = function() V.Pose(target) end
    end
    y = y - ROW - 4
    local acts = { { "GROUND_FOLLOW", V.Follow }, { "GROUND_GRID", V.Grid }, { "GROUND_CIRCLE", V.CircleHere },
        { "GROUND_DOT", V.DotHere }, { "GROUND_ARROW", V.ArrowAhead } }
    for i = 1, #acts do
        local b = Kit.Button(content)
        b:SetText(ns.T(acts[i][1]))
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y)
        b:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, y)
        b.onClick = acts[i][2]
        if acts[i][2] == V.Grid then
            gridBtn = b
            b:SetActive(db.grid == true)
        elseif acts[i][2] == V.Follow then
            followBtn = b
            b:SetActive(db.follow == true)
        end
        y = y - ROW - 4
    end
    keys = ns.Keycap.New(content, { color = function(role) return ns.Kit.RGB(KEY_ROLE[role]) end,
        backdrop = function() return Kit.Theme().button.backdropRound end })
    local hints = { { "KEY_LMB", "GROUND_KEY_DRAW" }, { "KEY_RMB", "GROUND_KEY_CAM" }, { "KEY_WHEEL", "GROUND_KEY_ZOOM" },
        { "KEY_ALT_WHEEL", "GROUND_KEY_PITCH" } }
    for i = 1, #hints do
        local k = keys:Draw(i, ns.T(hints[i][1]))
        k.box:ClearAllPoints()
        k.box:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 2)
        local fs = Kit.Str(content, "GameFontHighlightSmall")
        fs:SetPoint("LEFT", k.box, "RIGHT", keys.gap / 2, 1)
        fs:SetPoint("RIGHT", panel, "RIGHT", -PAD, 0)
        fs:SetJustifyH("LEFT")
        fs:SetText(ns.T(hints[i][2]))
        y = y - k.h - KEY_GAP
    end
    y = y - 4
    camLine = Kit.Str(content, "GameFontHighlightSmall")
    Kit.Text(camLine, "text.secondary")
    camLine:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 2)
    camLine:SetWidth(PANEL_W - PAD * 2)
    camLine:SetJustifyH("LEFT")
    y = y - 30
    status = Kit.Str(content, "GameFontHighlightSmall")
    Kit.Text(status, "text.warn")
    status:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 2)
    status:SetWidth(PANEL_W - PAD * 2)
    status:SetJustifyH("LEFT")
    fullH = -y + PAD + 30
    V.Fold(db.fold == true)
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
    catch:EnableMouse(true)
    catch:EnableMouseWheel(true)
    catch:SetScript("OnMouseDown", function(_, button) V.PenDown(button) end)
    catch:SetScript("OnMouseUp", function(_, button) V.PenUp(button) end)
    catch:SetScript("OnMouseWheel", function(_, delta) V.Wheel(delta) end)
    layer:Hide()
    note = CreateFrame("Frame", nil, UIParent)
    note:SetFrameStrata(ns.LAYER.window)
    ns.Kit.Window(note)
    noteText = ns.Kit.Str(note, "GameFontHighlight")
    ns.Kit.Text(noteText, "text.warn")
    noteText:SetPoint("CENTER", note, "CENTER", 0, 0)
    note:EnableMouse(true)
    note:SetScript("OnMouseUp", function(_, button)
        if button == "LeftButton" and note.msg == ns.T("GROUND_DRIFT") then V.Pose(nil) end
    end)
    note:Hide()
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
        panel:Hide()
        Cam.On(START_PITCH)
        ns.Ticker.On("ground", 0, V.Paint)
        ns.Tab.Close()
        ns.BoardView.BarToGround(true)
        zoneDirty, resyncAt = false, GetTime()
        ns.Net.Query(ns.Where.Key())
        V.Paint()
    else
        ns.Ticker.Off("ground")
        if poly then FinishPoly() end
        Cam.Off()
        pen, poly, turn, lastCam = nil, nil, nil, nil
        layer:Hide()
        panel:Hide()
        Status(nil)
        if ns.BoardView.IsMini() then ns.BoardView.Frame():Hide() end
        ns.BoardView.BarToGround(false)
    end
    if ns.BoardView.PaintBar then ns.BoardView.PaintBar() end
end
function V.Toggle()
    V.SetOn(not V.IsOn())
end
function V.ShowPanel(on, near)
    if not panel or not V.IsOn() then return end
    if on then
        if near and not (db.x and db.y) then
            panel:ClearAllPoints()
            panel:SetPoint("TOP", near, "BOTTOM", 0, -PANEL_DROP)
        end
        panel:Show()
    else
        panel:Hide()
    end
    if ns.BoardView.PaintBar then ns.BoardView.PaintBar() end
end
function V.PanelShown()
    return panel ~= nil and panel:IsShown() and true or false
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
function V.Note()
    return note
end
