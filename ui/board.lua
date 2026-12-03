local _, ns = ...
local cos = math.cos
local floor = math.floor
local max = math.max
local min = math.min
local pi = math.pi
local sin = math.sin
local sqrt = math.sqrt
local HEAD = 26
local BAR = 34
local PAD = 8
local TAB_MAP, BAR_LEVEL = 300, 6
local MIN_MAP = 400
local MAX_MAP = 900
local DEF_MAP = 440
local MINI_MIN, MINI_MAX, MINI_DEF, MINI_HEAD = 160, 400, 240, 22
local AROUND_YARDS = 60
local TILE = 256
local MIN_HALF = 6
local MAX_HALF = 600
local MAX_ZOOM = 4
local ROOM_TEXELS, ROOM_RIM, ROOM_TEXEL, MAX_ROOM_ZOOM = 1024, 0.45, 2, 20
local LINE_W = { 2, 4, 7 }
local RIM_PX = 6
local ZONE_A = 0.14
local YARDS_GAP = 2
local FIGURE = { circle = "O", arrow = "A" }
local CLICK_PX = 5
local SAMPLE_PX = 3
local SIMPLIFY_PX = 1.2
local SPLINE_PX = 6
local HIT_PX = 8
local PING_LIFE = 3
local DOT = 9
local ARROW = 22
local MARK = 24
local RAID_UNDER = 0.35
local SCENE_LEVELS = 7
local FADE_NEAR, FADE_FAR, FADE_MIN = 1.3, 2.4, 0.01
local ROW_PX, FLOOR_ROWS = 4, 110
local V = { renders = 0, inks = 0 }
ns.BoardView = V
local T = ns.THEME
local Ink = ns.Ink
local win, body, map, ink, live, marks, head, ctx, bar
local host = "win"
local opened = false
local barOut = false
local tabW, tabH = 0, 0
local tiles = {}
local tileFile = {}
local inkPool, livePool, markPool, inkLabels, liveLabels
local splines = setmetatable({}, { __mode = "k" })
local markTex = {}
local marksShown = 0
local arrow
local view = { key = nil, cx = ns.CANVAS_W / 2, cy = ns.CANVAS_H / 2, half = ns.CANVAS_H / 2 }
local size, wide = DEF_MAP, DEF_MAP
local miniHead
local miniOn = false
local db
local pin
local drag
local poly
local pings = {}
local pingLabels = {}
local classTone = {}
local function ClassTone(class)
    local t = class and classTone[class]
    if t then return t end
    local cc = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if not cc then return T.me end
    t = { cc.r, cc.g, cc.b, 1 }
    classTone[class] = t
    return t
end
local arrowCos, arrowSin = 1, 0
local function ArrowCorner(x, y)
    return 0.5 + x * arrowCos - y * arrowSin, 0.5 + x * arrowSin + y * arrowCos
end
local function Scale()
    return size / (2 * view.half)
end
local Scene = ns.Scene3D
local FAR = 1e6
local function ToScreen(x, y)
    if Scene.on then
        local sx, sy = Scene.ToScreen(x, y)
        if not sx then return FAR, FAR end
        return sx, sy
    end
    local k = Scale()
    return (x - view.cx) * k, (y - view.cy) * k
end
V.ToScreen = ToScreen
function V.MarkPool()
    return markPool
end
local function FloorDot(pool, x, y, sx, sy, size, c, alpha)
    if not Scene.on then return pool:Dot(sx, sy, size, c, alpha) end
    local ax, ay = ToScreen(x + 1, y)
    local bx, by = ToScreen(x, y + 1)
    if ax == FAR or bx == FAR then return end
    local ux, uy, vx, vy = ax - sx, ay - sy, bx - sx, by - sy
    local len = math.max(sqrt(ux * ux + uy * uy), sqrt(vx * vx + vy * vy))
    if len <= 0 then return end
    local k = size / 2 / len
    pool:Spot(sx, sy, ux * k, uy * k, vx * k, vy * k, c, alpha)
end
local function Unshift(dx, dy)
    if Scene.on then return Scene.Delta(dx, dy) end
    local k = Scale()
    return dx / k, dy / k
end
local function Cursor()
    local s = map:GetEffectiveScale()
    local x, y = GetCursorPosition()
    local mx, my = map:GetCenter()
    if not mx then return nil, nil, 0, 0 end
    local sx, sy = x / s - mx, my - y / s
    if Scene.on then
        local cx, cy = Scene.ToCanvas(sx, sy)
        return cx, cy, sx, sy
    end
    local k = Scale()
    return view.cx + sx / k, view.cy + sy / k, sx, sy
end
V.Cursor = Cursor
local function Me()
    return UnitName("player")
end
local function CanDraw()
    if db and db.mine then return true end
    return ns.Rights.CanDraw(Me())
end
V.CanDraw = CanDraw
local function InkKey()
    if view.key and db and db.mine then return ns.Net.Mine(view.key) end
    return view.key
end
V.Ink = InkKey
local leadWait
local function Place()
    if pin then return pin end
    return ns.Where.Place()
end
local function Own()
    return view.key ~= nil and view.key == ns.Where.Key()
end
V.Own = Own
local function MinHalf()
    local zoom = MAX_ZOOM
    local p = Place()
    local room = p and ns.Where.RoomAt(p, view.cx, view.cy)
    if room and (Scene.zal or Scene.Flat(p, view.cx, view.cy, pin and pin.id)) then
        zoom = max(MAX_ZOOM, min(MAX_ROOM_ZOOM, ROOM_TEXEL * ROOM_TEXELS * ROOM_RIM / room.r))
    end
    return max(MIN_HALF, size / (2 * zoom))
end
V.MinHalf = MinHalf
local function TileBase(p)
    local level = p.floor
    if ns.mapTerrain[p.area] then level = level - 1 end
    return "Interface\\WorldMap\\" .. p.area .. "\\" .. p.area .. ((level > 0) and (level .. "_") or "")
end
local roomTex, roomFile
local function PaintRoom(f, k, vl, vt, vr, vb)
    if not f then
        roomTex:Hide()
        return false
    end
    if roomFile ~= f.path then
        if not roomTex:SetTexture(f.path) then
            roomTex:Hide()
            return false
        end
        roomFile = f.path
    end
    local side = 2 * f.half
    local L, Tp = f.cx - f.half, f.cy - f.half
    local pl, pr = max(L, vl), min(L + side, vr)
    local pt, pb = max(Tp, vt), min(Tp + side, vb)
    if pl >= pr or pt >= pb then
        roomTex:Hide()
        return true
    end
    local c = f.coords
    local function At(fx, fy)
        return c[1] + fx * (c[5] - c[1]) + fy * (c[3] - c[1]), c[2] + fx * (c[6] - c[2]) + fy * (c[4] - c[2])
    end
    local x0, x1, y0, y1 = (pl - L) / side, (pr - L) / side, (pt - Tp) / side, (pb - Tp) / side
    local ulx, uly = At(x0, y0)
    local llx, lly = At(x0, y1)
    local urx, ury = At(x1, y0)
    local lrx, lry = At(x1, y1)
    roomTex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
    roomTex:ClearAllPoints()
    roomTex:SetPoint("TOPLEFT", map, "TOPLEFT", (pl - vl) * k, -(pt - vt) * k)
    roomTex:SetWidth((pr - pl) * k)
    roomTex:SetHeight((pb - pt) * k)
    roomTex:Show()
    return true
end
local function RoomFade(p)
    local room = p and ns.Where.RoomAt(p, view.cx, view.cy)
    if not room then return 0 end
    local z = view.half / room.r
    if z <= FADE_NEAR then return 1 end
    if z >= FADE_FAR then return 0 end
    local u = (FADE_FAR - z) / (FADE_FAR - FADE_NEAR)
    return u * u * (3 - 2 * u)
end
V.RoomFade = RoomFade
local floorPieces = {}
local pieceFile = {}
local floorUsed = 0
local cuts = {}
local function TileUV(x, y, L, Tp)
    local cx, cy = Scene.ToCanvas(x, y)
    if not cx then return 0, 0 end
    return min(1, max(0, (cx - L) / TILE)), min(1, max(0, (cy - Tp) / TILE))
end
local function PaintFloor3D(base)
    local used = 0
    if base then
        local hw, hh = wide / 2, size / 2
        local rowPx = max(ROW_PX, floor(size / FLOOR_ROWS))
        local ya = -hh
        while ya < hh do
            local yb = min(hh, ya + rowPx)
            local yc = (ya + yb) / 2
            local ax, ay = Scene.ToCanvas(-hw, yc)
            local bx, by = Scene.ToCanvas(hw, yc)
            if ax and bx then
                local dx, dy = bx - ax, by - ay
                local n = 2
                cuts[1], cuts[2] = 0, 1
                for g = 0, 4 do
                    local t = dx ~= 0 and (g * TILE - ax) / dx or -1
                    if t > 0 and t < 1 then n = n + 1 cuts[n] = t end
                end
                for g = 0, 3 do
                    local t = dy ~= 0 and (g * TILE - ay) / dy or -1
                    if t > 0 and t < 1 then n = n + 1 cuts[n] = t end
                end
                for i = 2, n do
                    local v, j = cuts[i], i - 1
                    while j >= 1 and cuts[j] > v do
                        cuts[j + 1] = cuts[j]
                        j = j - 1
                    end
                    cuts[j + 1] = v
                end
                for j = 1, n - 1 do
                    local t0, t1 = cuts[j], cuts[j + 1]
                    local x0, x1 = -hw + t0 * wide, -hw + t1 * wide
                    if x1 - x0 >= 1 then
                        local tm = (t0 + t1) / 2
                        local col, row = floor((ax + dx * tm) / TILE), floor((ay + dy * tm) / TILE)
                        if col >= 0 and col < 4 and row >= 0 and row < 3 then
                            used = used + 1
                            local tex = floorPieces[used]
                            if not tex then
                                tex = map:CreateTexture(nil, "ARTWORK")
                                floorPieces[used] = tex
                            end
                            local file = base .. (row * 4 + col + 1)
                            if pieceFile[used] ~= file then
                                tex:SetTexture(file)
                                pieceFile[used] = file
                            end
                            local L, Tp = col * TILE, row * TILE
                            local ulu, ulv = TileUV(x0, ya, L, Tp)
                            local llu, llv = TileUV(x0, yb, L, Tp)
                            local uru, urv = TileUV(x1, ya, L, Tp)
                            local lru, lrv = TileUV(x1, yb, L, Tp)
                            tex:SetTexCoord(ulu, ulv, llu, llv, uru, urv, lru, lrv)
                            tex:ClearAllPoints()
                            tex:SetPoint("TOPLEFT", map, "CENTER", x0, -ya)
                            tex:SetWidth(x1 - x0)
                            tex:SetHeight(yb - ya)
                            tex:Show()
                        end
                    end
                end
            end
            ya = yb
        end
    end
    for i = used + 1, floorUsed do floorPieces[i]:Hide() end
    floorUsed = used
end
V.FloorPieces = function() return floorUsed end
local function ReleaseArt()
    for i = 1, #tiles do
        if tileFile[i] then
            tiles[i]:SetTexture(nil)
            tileFile[i] = nil
        end
        tiles[i]:Hide()
    end
    for i = 1, #floorPieces do
        if pieceFile[i] then
            floorPieces[i]:SetTexture(nil)
            pieceFile[i] = nil
        end
        floorPieces[i]:Hide()
    end
    floorUsed = 0
    if roomFile then
        roomTex:SetTexture(nil)
        roomFile = nil
    end
    roomTex:Hide()
end
V.ReleaseArt = ReleaseArt
local function PaintTiles()
    local p = Place()
    local k = Scale()
    local across = view.half * wide / size
    local vl, vt = view.cx - across, view.cy - view.half
    local vr, vb = view.cx + across, view.cy + view.half
    local floorBase = Scene.FloorBase(p)
    PaintFloor3D(Scene.on and Scene.floor or nil)
    local flat = false
    if Scene.on then
        roomTex:Hide()
    else
        local fade = floorBase and RoomFade(p) or 1
        if fade > FADE_MIN then
            flat = PaintRoom(Scene.Flat(p, view.cx, view.cy, pin and pin.id), k, vl, vt, vr, vb)
            if flat and roomTex:GetAlpha() ~= fade then roomTex:SetAlpha(fade) end
        else
            roomTex:Hide()
        end
    end
    local base = not Scene.on and (floorBase or (not flat and p and TileBase(p)))
    for row = 0, 2 do
        for col = 0, 3 do
            local i = row * 4 + col + 1
            local tex = tiles[i]
            local L, Tp = col * TILE, row * TILE
            local pl, pr = max(L, vl, 0), min(L + TILE, vr, ns.CANVAS_W)
            local pt, pb = max(Tp, vt, 0), min(Tp + TILE, vb, ns.CANVAS_H)
            if base and pl < pr and pt < pb then
                local file = base .. i
                if tileFile[i] ~= file then
                    tex:SetTexture(file)
                    tileFile[i] = file
                end
                tex:SetTexCoord((pl - L) / TILE, (pr - L) / TILE, (pt - Tp) / TILE, (pb - Tp) / TILE)
                tex:ClearAllPoints()
                tex:SetPoint("TOPLEFT", map, "TOPLEFT", (pl - vl) * k, -(pt - vt) * k)
                tex:SetWidth((pr - pl) * k)
                tex:SetHeight((pb - pt) * k)
                tex:Show()
            else
                tex:Hide()
            end
        end
    end
end
local function ScreenPath(pts)
    local out = {}
    for i = 1, #pts - 1, 2 do
        out[i], out[i + 1] = ToScreen(pts[i], pts[i + 1])
    end
    return out
end
local function MarkTex(i)
    local t = markTex[i]
    if not t then
        t = ink:CreateTexture(nil, "OVERLAY")
        t:SetWidth(MARK)
        t:SetHeight(MARK)
        markTex[i] = t
    end
    return t
end
local function LineW(w)
    return LINE_W[w or ns.Wire.WIDTH] or LINE_W[ns.Wire.WIDTH]
end
local function SplineOf(s, step)
    local c = splines[s]
    if not c or c.step ~= step or c.src ~= s.pts then
        c = { step = step, src = s.pts, pts = ns.Geom.Spline(s.pts, step) }
        splines[s] = c
    end
    return c.pts
end
local function DrawStroke(pool, kind, pts, px, c, alpha, s, labels)
    if kind == "C" then
        local step = SPLINE_PX / Scale()
        pool:Path(ScreenPath(s and SplineOf(s, step) or ns.Geom.Spline(pts, step)), px, c, alpha)
    elseif kind == "O" and Scene.on then
        local R = sqrt((pts[3] - pts[1]) ^ 2 + (pts[4] - pts[2]) ^ 2)
        local ax, ay = ToScreen(pts[1] + R, pts[2])
        local tx, ty = ax, ay
        local n = max(24, min(96, floor(2 * pi * R * Scale() / RIM_PX)))
        for i = 1, n do
            local a = i / n * 2 * pi
            local bx, by = ToScreen(pts[1] + R * cos(a), pts[2] + R * sin(a))
            pool:Seg(ax, ay, bx, by, px, c, alpha)
            ax, ay = bx, by
            if by < ty then tx, ty = bx, by end
        end
        local yd = labels and ns.Where.CircleYards(view.key, pts)
        local mx = ToScreen(pts[1], pts[2])
        if yd then labels:Put(mx or tx, ty - px / 2 - YARDS_GAP, string.format(ns.T("YARDS"), yd), c) end
    elseif kind == "O" then
        local cx, cy = ToScreen(pts[1], pts[2])
        local ex, ey = ToScreen(pts[3], pts[4])
        local r = sqrt((ex - cx) ^ 2 + (ey - cy) ^ 2)
        if r < 1 then return end
        pool:Fill(cx, cy, r * 2, c, ZONE_A * (alpha or 1))
        pool:Ring(cx, cy, r, px, c, alpha, RIM_PX)
        local yd = labels and ns.Where.CircleYards(view.key, pts)
        if yd then labels:Put(cx, cy - r - px / 2 - YARDS_GAP, string.format(ns.T("YARDS"), yd), c) end
    elseif kind == "A" then
        local ax, ay = ToScreen(pts[1], pts[2])
        local bx, by = ToScreen(pts[3], pts[4])
        pool:Arrow(ax, ay, bx, by, px, c, alpha)
    else
        local sp = ScreenPath(pts)
        pool:Path(sp, px, c, alpha)
        for j = 1, #sp - 1, 2 do pool:Dot(sp[j], sp[j + 1], px * 1.6, c, alpha) end
    end
end
local function PaintBoard(key, alpha, shown)
    local hw, hh = wide / 2, size / 2
    local marks = ns.Board.Marks(key)
    for i = 1, #marks do
        local m = marks[i]
        local sx, sy = ToScreen(m.x, m.y)
        if ns.Board.Shown(key, m) and sx > -hw and sx < hw and sy > -hh and sy < hh then
            shown = shown + 1
            local tex = MarkTex(shown)
            ns.StampPaint(tex, m.icon)
            tex:SetAlpha(alpha or 1)
            tex:ClearAllPoints()
            tex:SetPoint("CENTER", ink, "CENTER", sx, -sy)
            tex:Show()
            local d = ns.stampDefs[m.icon]
            if d and d.target then FloorDot(inkPool, m.x, m.y, sx, sy, 7, T.ink[2], alpha) end
        end
    end
    local list = ns.Board.Strokes(key)
    for i = 1, #list do
        local s = list[i]
        if ns.Board.Shown(key, s) then
            DrawStroke(inkPool, s.kind, s.pts, LineW(s.w), T.ink[s.color] or T.ink[1], alpha, s, inkLabels)
        end
    end
    return shown
end
local function PaintInk()
    V.inks = V.inks + 1
    local hw, hh = wide / 2, size / 2
    inkPool:Begin(hw, hh)
    inkLabels:Begin(hw, hh)
    local shown = 0
    if view.key then
        if db.mine then shown = PaintBoard(view.key, RAID_UNDER, shown) end
        shown = PaintBoard(InkKey(), nil, shown)
    end
    inkPool:End()
    inkLabels:End()
    for i = shown + 1, marksShown do markTex[i]:Hide() end
    marksShown = shown
end
local function PaintLive()
    local hw, hh = wide / 2, size / 2
    livePool:Begin(hw, hh)
    liveLabels:Begin(hw, hh)
    local c = T.ink[db.color] or T.ink[1]
    local px = LineW(db.width)
    if drag and drag.fig then
        if drag.moved then DrawStroke(livePool, drag.fig, drag.raw, px, c, nil, nil, liveLabels) end
    elseif drag and drag.raw then
        livePool:Path(ScreenPath(drag.raw), px, c)
    elseif poly then
        local sp = ScreenPath(poly)
        livePool:Path(sp, px, c)
        for j = 1, #sp - 1, 2 do livePool:Dot(sp[j], sp[j + 1], px * 1.6, c) end
        local x, y = Cursor()
        if x then
            local ax, ay = ToScreen(poly[#poly - 1], poly[#poly])
            local bx, by = ToScreen(x, y)
            livePool:Seg(ax, ay, bx, by, px, c, 0.5)
        end
    end
    livePool:End()
    liveLabels:End()
end
local function PingLabel(i)
    local fs = pingLabels[i]
    if not fs then
        fs = marks:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        pingLabels[i] = fs
    end
    return fs
end
local function PaintMarks()
    local hw, hh = wide / 2, size / 2
    markPool:Begin(hw, hh)
    local now = GetTime()
    local own = Own()
    if own then
        local n = GetNumRaidMembers()
        local units = n > 0 and n or GetNumPartyMembers()
        for i = 1, units do
            local unit = (n > 0 and "raid" or "party") .. i
            if not UnitIsUnit(unit, "player") then
                local x, y = ns.Where.Unit(unit)
                if x then
                    local _, class = UnitClass(unit)
                    local sx, sy = ToScreen(x, y)
                    FloorDot(markPool, x, y, sx, sy, DOT, ClassTone(class))
                end
            end
        end
    end
    local li = 0
    for who, m in pairs(pings) do
        local age = now - m.t
        if age > PING_LIFE then
            pings[who] = nil
        else
            local sx, sy = ToScreen(m.x, m.y)
            local phase = (age % 1) / 1
            local a = 1 - age / PING_LIFE
            FloorDot(markPool, m.x, m.y, sx, sy, 10 + 26 * phase, T.ping, a * (1 - phase))
            FloorDot(markPool, m.x, m.y, sx, sy, 8, T.ping, a)
            li = li + 1
            local fs = PingLabel(li)
            if sx > -hw and sx < hw and sy > -hh and sy < hh then
                fs:ClearAllPoints()
                fs:SetPoint("TOP", map, "CENTER", sx, -sy - 8)
                fs:SetText(who)
                ns.TextColor(fs, T.ping)
                fs:SetAlpha(a)
                fs:Show()
            else
                fs:Hide()
            end
        end
    end
    for i = li + 1, #pingLabels do pingLabels[i]:Hide() end
    markPool:End()
    local px, py
    if own then px, py = ns.Where.Unit("player") end
    if px then
        local sx, sy = ToScreen(px, py)
        if sx > -hw and sx < hw and sy > -hh and sy < hh then
            local a = GetPlayerFacing() or 0
            if Scene.on then a = Scene.Facing(px, py, a) end
            arrowCos, arrowSin = cos(a), sin(a)
            local ulx, uly = ArrowCorner(-0.5, -0.5)
            local llx, lly = ArrowCorner(-0.5, 0.5)
            local urx, ury = ArrowCorner(0.5, -0.5)
            local lrx, lry = ArrowCorner(0.5, 0.5)
            arrow:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
            arrow:ClearAllPoints()
            arrow:SetPoint("CENTER", map, "CENTER", sx, -sy)
            arrow:Show()
        else
            arrow:Hide()
        end
    else
        arrow:Hide()
    end
    if not next(pings) then ns.Ticker.Off("pings") end
end
local resyncAt = 0
function V.Tick()
    if not ns.Where.Unit("player") and GetTime() - resyncAt > 1 then
        resyncAt = GetTime()
        local before = ns.Where.Key()
        ns.Where.Refresh()
        if ns.Where.Key() ~= before then
            V.Refresh()
            return
        end
    end
    PaintMarks()
end
local function PaintScene()
    if Scene.Sync(Place(), view.cx, view.cy, pin and pin.id) then Scene.Draw(view.cx, view.cy, Scale(), wide, size, RoomFade(Place())) end
    if ns.MapHint.IsShown() then ns.MapHint.Show(Scene.on) end
end
local function Render()
    V.renders = V.renders + 1
    if view.half < MinHalf() then view.half = MinHalf() end
    PaintScene()
    PaintTiles()
    PaintInk()
    PaintLive()
    PaintMarks()
end
V.Render = Render
local function SelfView()
    local p = ns.Where.Place()
    view.key = ns.Where.Key()
    local x, y = ns.Where.Unit("player")
    local room = ns.Where.RoomAt(p, x, y)
    if room then
        view.cx, view.cy, view.half = room.cx, room.cy, room.r * 1.15
    else
        view.cx, view.cy, view.half = ns.CANVAS_W / 2, ns.CANVAS_H / 2, ns.CANVAS_H / 2
    end
end
local function Mini()
    return host == "win" and ns.GroundView.IsOn()
end
local function AroundView()
    SelfView()
    local x, y = ns.Where.Unit("player")
    local ypp = ns.Where.YardsPerPx()
    if not x or not ypp then return end
    view.cx, view.cy, view.half = x, y, AROUND_YARDS / ypp
end
function V.Pings()
    return pings
end
function V.View()
    return view
end
function V.Pin()
    return pin
end
local function PlaceText()
    if pin then
        local def, raid = ns.PlaceDef(pin.id)
        local text = def and (ns.T(raid.name) .. ", " .. ns.T(def.name)) or pin.area
        if pin.lead then text = string.format(ns.T("PLACE_LEAD"), text) end
        return text
    end
    if not ns.Where.Place() then return ns.T("NO_MAP") end
    local zone, sub = GetRealZoneText() or "", GetSubZoneText() or ""
    return (sub ~= "" and sub ~= zone) and (zone .. ", " .. sub) or zone
end
V.PlaceText = PlaceText
local function Context()
    if not ctx then return end
    ns.Places.SetText(ctx, PlaceText(), wide - 90)
    ns.Places.Paint()
end
local function Moved(before)
    if view.key ~= before then
        V.DropDraft()
        for who in pairs(pings) do pings[who] = nil end
        if view.key then ns.Net.Query(view.key) end
    end
    if not opened then return end
    Context()
    V.PaintBar()
    Render()
end
local function PlaceView()
    if pin then
        view.key, view.cx, view.cy, view.half = pin.key, pin.cx, pin.cy, pin.half
    else
        SelfView()
    end
end
function V.ResetView()
    local before, had = view.key, pin
    pin = nil
    SelfView()
    if had and not had.lead and not db.mine then ns.Net.View(nil) end
    Moved(before)
end
function V.Pick(id)
    local def = ns.PlaceDef(id)
    local room = def and ns.rooms[def.room]
    if not room then return end
    local before = view.key
    local key = ns.Board.Key(room.area, room.floor)
    pin = { key = key, area = room.area, floor = room.floor, id = id, cx = room.cx, cy = room.cy, half = room.r * 1.15 }
    PlaceView()
    if not db.mine then ns.Net.View(key, pin.cx, pin.cy, pin.half, id) end
    Moved(before)
end
function V.OnLeadView(key, pts, half, id)
    if db and db.mine then
        leadWait = { key, pts, half, id }
        return
    end
    leadWait = nil
    local before = view.key
    if key == "" then
        if not pin or not pin.lead then return end
        pin = nil
    else
        local area, fl = ns.Net.Split(key)
        if not area or not pts then return end
        if not ns.PlaceDef(id) then id = nil end
        pin = { key = key, area = area, floor = fl, id = id, cx = pts[1], cy = pts[2], half = half, lead = true }
    end
    if not opened or Mini() then return end
    PlaceView()
    Moved(before)
end
function V.SetMine(on)
    on = on and true or false
    if (db.mine or false) == on then return end
    if poly and #poly >= 4 and view.key and CanDraw() then ns.Net.Draw(InkKey(), "L", db.color, poly, db.width) end
    V.DropDraft()
    db.mine = on or nil
    local wait = leadWait
    leadWait = nil
    if not on and wait then
        V.OnLeadView(wait[1], wait[2], wait[3], wait[4])
        if opened then return end
    end
    if not opened then return end
    V.PaintBar()
    Render()
end
function V.Mine()
    return db ~= nil and db.mine == true
end
function V.AddPing(key, who, x, y)
    if not opened or key ~= view.key then return end
    local m = pings[who]
    if not m then
        m = {}
        pings[who] = m
    end
    m.x, m.y, m.t = x, y, GetTime()
    if not ns.Ticker.Has("pings") then ns.Ticker.On("pings", 0, PaintMarks) end
    PaintMarks()
end
local addonPingAt = {}
function V.Ping(x, y)
    if not view.key then return end
    local me = Me()
    addonPingAt[me] = GetTime()
    V.AddPing(view.key, me, x, y)
    ns.Net.Ping(view.key, x, y)
    local dx, dy
    if Own() then dx, dy = ns.Where.CanvasToPing(x, y) end
    if dx then
        Minimap:PingLocation(dx, dy)
    else
        PlaySound("MapPing")
    end
end
function V.OnMinimapPing(unit, fx, fy)
    local who = UnitName(unit)
    if not who or not Own() then return end
    local at = addonPingAt[who]
    if at and GetTime() - at < 1.5 then return end
    local x, y = ns.Where.PingToCanvas(fx, fy)
    if x then V.AddPing(view.key, who, x, y) end
end
function V.OnAddonPing(key, who, pts)
    addonPingAt[who] = GetTime()
    if not V.IsShown() or key ~= view.key then return end
    if not Own() or not ns.Where.CanvasToPing(pts[1], pts[2]) then PlaySound("MapPing") end
    V.AddPing(key, who, pts[1], pts[2])
end
local function StopLive()
    ns.Ticker.Off("live")
end
local function HitMark(sx, sy)
    if not view.key then return nil end
    local marks = ns.Board.Marks(InkKey())
    for i = #marks, 1, -1 do
        local m = marks[i]
        local mx, my = ToScreen(m.x, m.y)
        local dx, dy = mx - sx, my - sy
        if dx * dx + dy * dy <= (MARK / 2) * (MARK / 2) then return m end
    end
    return nil
end
local function LiveTick()
    if drag and drag.mark then
        local x, y, sx, sy = Cursor()
        local ox, oy = sx - drag.x0, sy - drag.y0
        if x and (drag.moved or ox * ox + oy * oy > CLICK_PX * CLICK_PX) then
            drag.moved = true
            drag.mark.x, drag.mark.y = x, y
            PaintInk()
        end
        return
    end
    if drag and drag.turn then
        local _, _, sx, sy = Cursor()
        local dx, dy = sx - drag.x0, sy - drag.y0
        if drag.moved or dx * dx + dy * dy > CLICK_PX * CLICK_PX then
            drag.moved = true
            Scene.Turn(sx - drag.lx, sy - drag.ly)
            drag.lx, drag.ly = sx, sy
            Render()
        end
        return
    end
    if drag and drag.pan then
        local _, _, sx, sy = Cursor()
        local dx, dy = sx - drag.x0, sy - drag.y0
        if drag.moved or dx * dx + dy * dy > CLICK_PX * CLICK_PX then
            drag.moved = true
            local ux, uy = Unshift(dx, dy)
            view.cx, view.cy = drag.cx - ux, drag.cy - uy
            Render()
        end
        return
    end
    if drag and drag.fig then
        local x, y, sx, sy = Cursor()
        if not x then return end
        local ox, oy = sx - drag.x0, sy - drag.y0
        if drag.moved or ox * ox + oy * oy > CLICK_PX * CLICK_PX then
            drag.moved = true
            drag.raw[3], drag.raw[4] = x, y
            if drag.fig == "O" then
                local yd = ns.Where.CircleYards(view.key, drag.raw)
                if yd then ns.Where.SetCircleYards(view.key, drag.raw, yd) end
            end
            PaintLive()
        end
        return
    end
    if drag and drag.raw then
        local x, y, sx, sy = Cursor()
        if not x then return end
        local raw = drag.raw
        local lx, ly = ToScreen(raw[#raw - 1], raw[#raw])
        local dx, dy = sx - lx, sy - ly
        if dx * dx + dy * dy >= SAMPLE_PX * SAMPLE_PX then
            local ox, oy = sx - drag.x0, sy - drag.y0
            if ox * ox + oy * oy > CLICK_PX * CLICK_PX then drag.moved = true end
            raw[#raw + 1] = x
            raw[#raw + 1] = y
            PaintLive()
        end
        return
    end
    if poly then PaintLive() end
end
local function StartLive()
    ns.Ticker.On("live", 0, LiveTick)
end
local function HandTick()
    if drag and drag.pan and drag.button == "LeftButton" then
        ns.Kit.HandCursor("grab")
    elseif IsAltKeyDown() then
        ns.Kit.HandCursor("open")
    else
        ns.Kit.HandCursor(nil)
    end
end
local function HandOn()
    ns.Ticker.On("hand", 0, HandTick)
    HandTick()
end
local function HandOff()
    ns.Ticker.Off("hand")
    ns.Kit.HandCursor(nil)
end
local function FinishPoly()
    local pts = poly
    poly = nil
    if pts and #pts >= 4 and view.key then ns.Net.Draw(InkKey(), "L", db.color, pts, db.width) end
    if not drag then StopLive() end
    Render()
end
V.FinishPoly = FinishPoly
local function OnDown(_, button)
    local x, y, sx, sy = Cursor()
    if not x then return end
    ns.Kit.TipHide()
    drag = { button = button, x0 = sx, y0 = sy, moved = false, cx = view.cx, cy = view.cy }
    if button == "LeftButton" and IsAltKeyDown() and Scene.on then
        drag.turn, drag.pan, drag.lx, drag.ly = true, true, sx, sy
    elseif button == "RightButton" or (button == "LeftButton" and IsAltKeyDown()) then
        drag.pan = true
    elseif button == "LeftButton" and CanDraw() then
        local m = HitMark(sx, sy)
        if m then
            drag.mark = m
        elseif db.tool == "curve" then
            drag.raw = { x, y }
        elseif FIGURE[db.tool] then
            drag.fig, drag.raw = FIGURE[db.tool], { x, y, x, y }
        end
    end
    StartLive()
end
local function OnUp(_, button)
    local d = drag
    drag = nil
    if not poly then StopLive() end
    if not d or d.button ~= button then return end
    local x, y, sx, sy = Cursor()
    if button == "LeftButton" and d.pan then
        return
    elseif button == "LeftButton" then
        local can = CanDraw()
        if d.mark then
            if d.moved and view.key then
                ns.Net.Mark(InkKey(), d.mark, d.mark.icon, d.mark.x, d.mark.y)
            end
        elseif d.fig and d.moved and view.key then
            ns.Net.Draw(InkKey(), d.fig, db.color, d.raw, db.width)
        elseif d.raw and d.moved and view.key then
            local pts = ns.Geom.SimplifyTo(d.raw, SIMPLIFY_PX / Scale(), ns.Wire.MAX_POINTS)
            ns.Net.Draw(InkKey(), "C", db.color, pts, db.width)
        elseif can and db.tool == "line" and x then
            poly = poly or {}
            poly[#poly + 1] = x
            poly[#poly + 1] = y
            if #poly / 2 >= ns.Wire.MAX_POINTS then FinishPoly() else StartLive() end
        elseif can and db.tool == "mark" and x and not d.moved and view.key then
            ns.Net.Mark(InkKey(), nil, db.stamp, x, y)
        elseif not d.moved and x then
            V.Ping(x, y)
        end
        Render()
    elseif button == "RightButton" and not d.moved then
        if IsShiftKeyDown() and CanDraw() and x and view.key then
            local hit = HitMark(sx, sy) or ns.Board.Hit(InkKey(), x, y, HIT_PX / Scale(), SPLINE_PX / Scale())
            if hit then ns.Net.Erase(InkKey(), hit) end
        elseif poly then
            FinishPoly()
        elseif x then
            V.Ping(x, y)
        end
    end
end
local function HitCircle(x, y)
    if not view.key then return nil end
    local list = ns.Board.Strokes(InkKey())
    local tol = HIT_PX / Scale()
    for i = #list, 1, -1 do
        local s = list[i]
        if s.kind == "O" then
            local p = s.pts
            local r = sqrt((p[3] - p[1]) ^ 2 + (p[4] - p[2]) ^ 2)
            if sqrt((x - p[1]) ^ 2 + (y - p[2]) ^ 2) <= r + tol then return s end
        end
    end
    return nil
end
local function WheelCircle(x, y, delta)
    local s = HitCircle(x, y)
    if not s then return false end
    local pts = { s.pts[1], s.pts[2], s.pts[3], s.pts[4] }
    local yd = ns.Where.CircleYards(view.key, pts)
    if yd then
        ns.Where.SetCircleYards(view.key, pts, yd + (delta > 0 and 1 or -1))
    else
        local k = delta > 0 and 1.1 or 1 / 1.1
        pts[3], pts[4] = pts[1] + (pts[3] - pts[1]) * k, pts[2] + (pts[4] - pts[2]) * k
    end
    s.pts = pts
    ns.Net.Edit(InkKey(), s)
    return true
end
local function OnWheel(_, delta)
    local x, y = Cursor()
    if not x then return end
    if IsAltKeyDown() and CanDraw() and WheelCircle(x, y, delta) then return end
    local half = view.half * (delta > 0 and 0.8 or 1.25)
    if half < MinHalf() then half = MinHalf() elseif half > MAX_HALF then half = MAX_HALF end
    local r = half / view.half
    view.cx, view.cy, view.half = x - (x - view.cx) * r, y - (y - view.cy) * r, half
    Render()
end
local function WinSize()
    if Mini() then return db.win.mini or MINI_DEF end
    return db.win.size or DEF_MAP
end
local function Chrome()
    if Mini() then return MINI_HEAD, MINI_MIN, MINI_MAX end
    return HEAD + BAR, MIN_MAP, MAX_MAP
end
local function Layout(mapSize)
    if host == "tab" then
        size = floor(max(TAB_MAP, tabH - HEAD - 2))
        wide = floor(max(TAB_MAP, tabW))
    else
        size = floor(mapSize)
        wide = size
        win:SetWidth(size + PAD * 2)
        win:SetHeight(size + Chrome() + PAD * 2)
    end
    head:SetWidth(wide)
    map:SetWidth(wide)
    map:SetHeight(size)
    local mini = Mini()
    if mini ~= miniOn then
        miniOn = mini
        map:ClearAllPoints()
        win:ClearAllPoints()
        if mini then
            head:Hide()
            miniHead:Show()
            map:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -MINI_HEAD)
            if db.win.mx and db.win.my then
                win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.win.mx, db.win.my)
            else
                win:SetPoint("LEFT", UIParent, "LEFT", 20, 0)
            end
        else
            head:Show()
            miniHead:Hide()
            map:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
            if db.win.x and db.win.y then
                win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.win.x, db.win.y)
            else
                win:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
            end
        end
    end
    if not barOut then V.PlaceBar(host, map, bar, wide) end
    Context()
end
local function Remember(f, base, strata, out)
    local kids = { f:GetChildren() }
    for i = 1, #kids do
        local k = kids[i]
        local own = k:GetFrameStrata()
        out[#out + 1] = { k, k:GetFrameLevel() - base, own ~= strata and own or nil, f }
        Remember(k, k:GetFrameLevel(), strata, out)
    end
end
local function Attach(mode, parent)
    if host == mode and body:GetParent() == parent then return end
    local saved = {}
    Remember(body, body:GetFrameLevel(), body:GetFrameStrata(), saved)
    host = mode
    body:SetParent(parent)
    body:ClearAllPoints()
    if mode == "tab" then
        body:SetAllPoints(parent)
    else
        body:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -PAD + 2)
        body:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -PAD, PAD)
    end
    local strata = parent:GetFrameStrata()
    body:SetFrameStrata(strata)
    body:SetFrameLevel(parent:GetFrameLevel() + 1)
    for i = 1, #saved do
        local k, off, own, up = saved[i][1], saved[i][2], saved[i][3], saved[i][4]
        k:SetFrameStrata(own or strata)
        k:SetFrameLevel(up:GetFrameLevel() + off)
    end
    if mode == "tab" then Layout() else Layout(WinSize()) end
    if V.onHost then V.onHost(mode) end
end
function V.Size()
    return size
end
function V.Wide()
    return wide
end
local function Build()
    win = CreateFrame("Frame", "ManaCodeTacticsBoard", UIParent)
    win:SetFrameStrata(ns.LAYER.window)
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:Hide()
    ns.Kit.Window(win)
    tinsert(UISpecialFrames, "ManaCodeTacticsBoard")
    body = CreateFrame("Frame", nil, win)
    body:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -PAD + 2)
    body:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -PAD, PAD)
    head = CreateFrame("Frame", nil, body)
    head:SetPoint("TOPLEFT", body, "TOPLEFT", 0, 0)
    head:SetWidth(size)
    head:SetHeight(HEAD)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() if host == "win" then win:StartMoving() end end)
    head:SetScript("OnDragStop", function()
        if host ~= "win" then return end
        win:StopMovingOrSizing()
        local x, y = win:GetLeft(), win:GetTop()
        if x and y then db.win.x, db.win.y = x, y end
    end)
    ctx = ns.Places.Button(head)
    ctx:SetPoint("LEFT", head, "LEFT", 0, 1)
    map = CreateFrame("Frame", "ManaCodeTacticsMap", body)
    map:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    map:EnableMouse(true)
    map:EnableMouseWheel(true)
    local void = map:CreateTexture(nil, "BACKGROUND")
    void:SetAllPoints(map)
    void:SetTexture("Interface\\Buttons\\WHITE8X8")
    ns.Tint(void, T.void)
    for i = 1, 12 do tiles[i] = map:CreateTexture(nil, "ARTWORK") end
    roomTex = map:CreateTexture(nil, "ARTWORK")
    roomTex:Hide()
    Scene.Build(map)
    local base = map:GetFrameLevel() + SCENE_LEVELS
    ink = CreateFrame("Frame", nil, map)
    ink:SetAllPoints(map)
    ink:SetFrameLevel(base + 1)
    live = CreateFrame("Frame", nil, map)
    live:SetAllPoints(map)
    live:SetFrameLevel(base + 2)
    marks = CreateFrame("Frame", nil, map)
    marks:SetAllPoints(map)
    marks:SetFrameLevel(base + 3)
    ns.MapHint.Build(map, base + 4)
    inkPool = Ink.New(ink, "ARTWORK")
    livePool = Ink.New(live, "ARTWORK", 600)
    inkLabels = ns.Labels.New(ink)
    liveLabels = ns.Labels.New(live)
    markPool = Ink.New(marks, "ARTWORK", 200)
    arrow = marks:CreateTexture(nil, "OVERLAY")
    arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    arrow:SetWidth(ARROW)
    arrow:SetHeight(ARROW)
    arrow:Hide()
    map:SetScript("OnMouseDown", OnDown)
    map:SetScript("OnMouseUp", OnUp)
    map:SetScript("OnMouseWheel", OnWheel)
    map:SetScript("OnEnter", function(self)
        V.MapTip(self)
        HandOn()
        if not miniOn then ns.MapHint.Show(Scene.on) end
    end)
    map:SetScript("OnLeave", function()
        ns.Kit.TipHide()
        HandOff()
        ns.MapHint.Hide()
    end)
    bar = CreateFrame("Frame", nil, body)
    bar:SetFrameLevel(base + BAR_LEVEL)
    win:SetScript("OnHide", function()
        if host == "win" then V.Closed() end
    end)
    win:SetScript("OnShow", function()
        Attach("win", win)
        Layout(WinSize())
        V.Opened()
    end)
    miniHead = CreateFrame("Frame", nil, win)
    miniHead:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, -PAD + 2)
    miniHead:SetPoint("TOPRIGHT", win, "TOPRIGHT", -PAD, -PAD + 2)
    miniHead:SetHeight(MINI_HEAD)
    miniHead:SetFrameLevel(body:GetFrameLevel() + 2)
    miniHead:EnableMouse(true)
    miniHead:RegisterForDrag("LeftButton")
    miniHead:SetScript("OnDragStart", function() win:StartMoving() end)
    miniHead:SetScript("OnDragStop", function()
        win:StopMovingOrSizing()
        local x, y = win:GetLeft(), win:GetTop()
        if x and y then db.win.mx, db.win.my = x, y end
    end)
    local miniTitle = ns.Kit.Str(miniHead, "GameFontHighlightSmall")
    miniTitle:SetPoint("LEFT", miniHead, "LEFT", 2, 0)
    miniTitle:SetText(ns.T("GROUND_BOARD"))
    ns.Kit.Text(miniTitle, "text.secondary")
    local miniClose = ns.Kit.CloseButton(miniHead, function() win:Hide() end)
    miniClose:SetPoint("RIGHT", miniHead, "RIGHT", 2, 0)
    miniHead:Hide()
    V.BuildBar(body, head, bar)
    if db.win.x and db.win.y then
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", db.win.x, db.win.y)
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
    end
    Layout(WinSize())
    V.sizer = ns.Sizer.New(win, {
        limits = function()
            local hd, lo, hi = Chrome()
            return lo + PAD * 2, lo + hd + PAD * 2, hi + PAD * 2, hi + hd + PAD * 2
        end,
        snap = function(w, h)
            local hd, lo, hi = Chrome()
            local s = max(lo, min(hi, min(w - PAD * 2, h - hd - PAD * 2)))
            return s + PAD * 2, s + hd + PAD * 2
        end,
        apply = function(w)
            Layout(w - PAD * 2)
            if Mini() then db.win.mini = size else db.win.size = size end
            Render()
        end,
        paint = function(tex, role)
            local r, g, b = ns.Kit.RGB("text.title")
            tex:SetTexture(r, g, b, role == "fill" and 0.08 or 0.9)
        end,
    })
end
function V.Bind(saved)
    db = saved
end
local rosterCan, rosterLead
function V.Refresh()
    if not opened then return end
    ns.Where.Refresh()
    if not pin and ns.Where.Key() ~= view.key then
        SelfView()
        V.DropDraft()
        ns.Net.Query(view.key)
    end
    Context()
    rosterCan, rosterLead = CanDraw(), ns.Rights.CanOpen(Me())
    if not rosterCan then poly = nil end
    V.PaintBar()
    Render()
end
function V.OnRoster()
    if not opened then return end
    local can, lead = CanDraw(), ns.Rights.CanOpen(Me())
    if can == rosterCan and lead == rosterLead then return end
    rosterCan, rosterLead = can, lead
    if not can then V.DropDraft() end
    V.PaintBar()
    PaintLive()
end
function V.DropDraft()
    poly, drag = nil, nil
    StopLive()
end
local function FlushInk()
    ns.Ticker.Off("ink")
    if not opened then return end
    PaintInk()
    V.PaintBar()
end
function V.OnChange(key)
    if not opened then return end
    if key == "" then
        V.Refresh()
    elseif key == view.key or key == InkKey() then
        if ns.Net.remote then
            if not ns.Ticker.Has("ink") then ns.Ticker.On("ink", 0, FlushInk) end
        else
            FlushInk()
        end
    end
end
function V.BarToGround(on)
    on = on and true or false
    if on == barOut or (on and opened) then return end
    if not win then Build() end
    barOut = on
    local picker = V.Picker()
    if on then
        ns.Where.Refresh()
        AroundView()
        bar:SetParent(UIParent)
        bar:SetFrameStrata(ns.LAYER.window)
        picker:SetParent(UIParent)
        picker:SetFrameStrata(ns.LAYER.window)
        picker:SetFrameLevel(bar:GetFrameLevel() + 3)
        V.PlaceBar("ground", UIParent, bar, 0)
        bar:Show()
    else
        bar:SetParent(body)
        bar:SetFrameStrata(body:GetFrameStrata())
        bar:SetFrameLevel(ink:GetFrameLevel() - 1 + BAR_LEVEL)
        picker:SetParent(body)
        picker:SetFrameStrata(body:GetFrameStrata())
        picker:SetFrameLevel(bar:GetFrameLevel() + 3)
        if host == "tab" then Layout() else Layout(WinSize()) end
    end
end
function V.Moved()
    if opened then
        V.Refresh()
    elseif barOut then
        V.DropDraft()
        AroundView()
        V.PaintBar()
    end
end
function V.BarOut()
    return barOut
end
function V.IsMini()
    return miniOn
end
function V.Opened()
    if opened then return end
    opened = true
    if not Mini() then V.BarToGround(false) end
    ns.Where.Refresh()
    if Mini() then AroundView() else PlaceView() end
    ns.Ticker.On("board", 0.1, V.Tick)
    V.Refresh()
    ns.Net.Query(view.key)
    V.SyncKeys()
end
function V.Closed()
    if not opened then return end
    opened = false
    if poly and #poly >= 4 and view.key and CanDraw() then ns.Net.Draw(InkKey(), "L", db.color, poly, db.width) end
    drag, poly = nil, nil
    StopLive()
    HandOff()
    ns.Ticker.Off("board")
    ns.Ticker.Off("pings")
    ns.Kit.TipHide()
    ns.Places.Close()
    Scene.Hide()
    ReleaseArt()
    if V.sizer then V.sizer:Cancel() end
    V.SyncKeys()
    if ns.GroundView.IsOn() then V.BarToGround(true) end
end
function V.Toggle()
    if not win then Build() end
    if win:IsShown() then
        win:Hide()
        return
    end
    if host == "tab" then V.Closed() end
    win:Show()
end
function V.ShowInTab(p)
    if not win then Build() end
    if win:IsShown() then win:Hide() end
    Attach("tab", p)
    V.Opened()
end
function V.HideTab()
    if host == "tab" then V.Closed() end
end
function V.TabSize(w, h)
    tabW, tabH = floor(w), floor(h)
    if body and host == "tab" then
        Layout()
        if opened then Render() end
    end
end
function V.Host()
    return host
end
function V.IsShown()
    return opened
end
function V.Map()
    return map
end
function V.PlaceButton()
    return ctx
end
function V.Window()
    return body
end
function V.Bar()
    return bar
end
function V.Frame()
    return win
end
function V.Labels()
    return inkLabels
end
