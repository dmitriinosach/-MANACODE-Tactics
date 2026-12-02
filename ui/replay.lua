local _, ns = ...
local cos = math.cos
local floor = math.floor
local max = math.max
local pi = math.pi
local sin = math.sin
local sqrt = math.sqrt
local ID = "tactics"
local ID_CLEAR = "tactics_clear"
local LINE_W = 6
local EDGE_W = LINE_W + 4
local EDGE = { 0, 0, 0, 0.6 }
local STEP = 1.5
local SAMPLE_PX = 3
local CLICK_PX = 5
local SIMPLIFY_PX = 1.2
local HIT_PX = 9
local MARK = 24
local SWATCH = 16
local STAMP = 22
local STAMP_COLS = 8
local GAP = 4
local PAD = 6
local TOOLS = { "curve", "line", "circle", "arrow", "mark" }
local FIGURE = { circle = "O", arrow = "A" }
local RING_SIDES = 64
local YARDS_GAP = 3
local P = { renders = 0 }
ns.ReplayPen = P
local T = ns.THEME
local U = ns.UI
local Ext
local on = false
local layer, catch, panel, ink, live, inkEdge, liveEdge, labels, liveLabels
local splines = setmetatable({}, { __mode = "k" })
local camArea, camFloor
local ALT_TICK = 0.05
local markTex = {}
local marksShown = 0
local camStamp = ""
local drag
local poly
local paths = {}
local toolBtn = {}
local swatches = {}
local grid
local undoBtn, clearBtn, lockBtn
local rowW = 0
local db
local function Me()
    return UnitName("player")
end
local function Floor()
    local area, fl = Ext.Scene()
    if not area then return nil end
    return ns.Board.Key(area, fl)
end
local function Key()
    local k = Floor()
    if not k then return nil end
    if ns.db.mine then return ns.Net.Mine(k) end
    return k
end
P.Key = Key
local function CanDraw()
    if ns.db.mine then return true end
    return ns.Rights.CanDraw(Me())
end
local function Cursor()
    local view = Ext.View()
    local s = view:GetEffectiveScale()
    local x, y = GetCursorPosition()
    local cx, cy = view:GetCenter()
    return x / s - cx, cy - y / s
end
local function CanvasPerPx(sx, sy)
    local ax, ay = Ext.ToCanvas(sx, sy)
    local bx, by = Ext.ToCanvas(sx + 10, sy)
    if not ax or not bx then return 1 end
    local dx, dy = bx - ax, by - ay
    return max(1e-3, sqrt(dx * dx + dy * dy) / 10)
end
local function Screen(pts)
    local out = {}
    for i = 1, #pts - 1, 2 do
        local sx, sy = Ext.ToScreen(pts[i], pts[i + 1])
        if sx then
            out[#out + 1] = sx
            out[#out + 1] = sy
        end
    end
    return out
end
local function MarkTex(i)
    local t = markTex[i]
    if not t then
        t = layer:CreateTexture(nil, "OVERLAY")
        t:SetWidth(MARK)
        t:SetHeight(MARK)
        markTex[i] = t
    end
    return t
end
local function SplineOf(s)
    local c = splines[s]
    if not c or c.src ~= s.pts then
        c = { src = s.pts, pts = ns.Geom.Spline(s.pts, STEP) }
        splines[s] = c
    end
    return c.pts
end
local function RingScreen(pts)
    local cx, cy = pts[1], pts[2]
    local r = sqrt((pts[3] - cx) ^ 2 + (pts[4] - cy) ^ 2)
    local ring = {}
    for i = 0, RING_SIDES do
        local a = i / RING_SIDES * 2 * pi
        ring[#ring + 1] = cx + r * cos(a)
        ring[#ring + 1] = cy + r * sin(a)
    end
    return Screen(ring)
end
local function DrawStroke(kind, pts, c, pool, edge, lab, s)
    if kind == "A" then
        local sp = Screen(pts)
        if #sp == 4 then
            edge:Arrow(sp[1], sp[2], sp[3], sp[4], EDGE_W, EDGE)
            pool:Arrow(sp[1], sp[2], sp[3], sp[4], LINE_W, c)
        end
        return sp
    end
    local sp
    if kind == "O" then
        sp = RingScreen(pts)
    elseif kind == "C" then
        sp = Screen(s and SplineOf(s) or ns.Geom.Spline(pts, STEP))
    else
        sp = Screen(pts)
    end
    edge:Path(sp, EDGE_W, EDGE)
    pool:Path(sp, LINE_W, c)
    if kind == "L" then
        local vp = Screen(pts)
        for j = 1, #vp - 1, 2 do
            edge:Dot(vp[j], vp[j + 1], EDGE_W * 1.4, EDGE)
            pool:Dot(vp[j], vp[j + 1], LINE_W * 1.6, c)
        end
    elseif kind == "O" and #sp >= 2 then
        local yd = ns.Where.CircleYards(Key(), pts)
        if yd then
            local tx, ty = sp[1], sp[2]
            for j = 3, #sp - 1, 2 do
                if sp[j + 1] < ty then tx, ty = sp[j], sp[j + 1] end
            end
            local mx = Ext.ToScreen(pts[1], pts[2])
            lab:Put(mx or tx, ty - EDGE_W / 2 - YARDS_GAP, string.format(ns.T("YARDS"), yd), c)
        end
    end
    return sp
end
function P.Render()
    if not layer then return end
    P.renders = P.renders + 1
    local view = Ext.View()
    local hw, hh = view:GetWidth() / 2, view:GetHeight() / 2
    ink:Begin(hw, hh)
    inkEdge:Begin(hw, hh)
    labels:Begin(hw, hh)
    for i = #paths, 1, -1 do paths[i] = nil end
    local key = Key()
    local shown = 0
    if key then
        local list = ns.Board.Strokes(key)
        for i = 1, #list do
            local s = list[i]
            if ns.Board.Shown(key, s) then
                local sp = DrawStroke(s.kind, s.pts, T.ink[s.color] or T.ink[1], ink, inkEdge, labels, s)
                paths[#paths + 1] = { s = s, pts = sp }
            end
        end
        local marks = ns.Board.Marks(key)
        for i = 1, #marks do
            local m = marks[i]
            local sx, sy = Ext.ToScreen(m.x, m.y)
            if sx and ns.Board.Shown(key, m) and sx > -hw and sx < hw and sy > -hh and sy < hh then
                shown = shown + 1
                local tex = MarkTex(shown)
                ns.StampPaint(tex, m.icon)
                tex:ClearAllPoints()
                tex:SetPoint("CENTER", layer, "CENTER", sx, -sy)
                tex:Show()
                local d = ns.stampDefs[m.icon]
                if d and d.target then ink:Dot(sx, sy, 7, T.ink[2]) end
            end
        end
    end
    ink:End()
    inkEdge:End()
    labels:End()
    for i = shown + 1, marksShown do markTex[i]:Hide() end
    marksShown = shown
end
local function PaintLive()
    local view = Ext.View()
    local hw, hh = view:GetWidth() / 2, view:GetHeight() / 2
    live:Begin(hw, hh)
    liveEdge:Begin(hw, hh)
    liveLabels:Begin(hw, hh)
    local c = T.ink[db.color] or T.ink[1]
    if drag and drag.fig then
        if drag.moved then DrawStroke(drag.fig, drag.raw, c, live, liveEdge, liveLabels) end
    elseif drag and drag.raw then
        local sp = Screen(drag.raw)
        liveEdge:Path(sp, EDGE_W, EDGE)
        live:Path(sp, LINE_W, c)
    elseif poly then
        local sp = Screen(poly)
        liveEdge:Path(sp, EDGE_W, EDGE)
        live:Path(sp, LINE_W, c)
        for j = 1, #sp - 1, 2 do
            liveEdge:Dot(sp[j], sp[j + 1], EDGE_W * 1.4, EDGE)
            live:Dot(sp[j], sp[j + 1], LINE_W * 1.6, c)
        end
        local sx, sy = Cursor()
        if #sp >= 2 then live:Seg(sp[#sp - 1], sp[#sp], sx, sy, LINE_W, c, 0.5) end
    end
    live:End()
    liveEdge:End()
    liveLabels:End()
end
local function FinishPoly()
    local pts, key = poly, Key()
    poly = nil
    if pts and #pts >= 4 and key and CanDraw() then ns.Net.Draw(key, "L", db.color, pts) end
    if not drag then ns.Ticker.Off("pen") end
    PaintLive()
    P.Render()
    P.PaintPanel()
end
P.FinishPoly = FinishPoly
local function LiveTick()
    if not drag then
        if poly then PaintLive() end
        return
    end
    local sx, sy = Cursor()
    local ox, oy = sx - drag.x0, sy - drag.y0
    if ox * ox + oy * oy > CLICK_PX * CLICK_PX then drag.moved = true end
    if drag.mark then
        if drag.moved then
            local x, y = Ext.ToCanvas(sx, sy)
            if x then
                drag.mark.x, drag.mark.y = x, y
                P.Render()
            end
        end
    elseif drag.fig then
        local x, y = Ext.ToCanvas(sx, sy)
        if drag.moved and x then
            drag.raw[3], drag.raw[4] = x, y
            if drag.fig == "O" then
                local yd = ns.Where.CircleYards(Key(), drag.raw)
                if yd then ns.Where.SetCircleYards(Key(), drag.raw, yd) end
            end
            PaintLive()
        end
    elseif drag.raw then
        local raw = drag.raw
        local lx, ly = Ext.ToScreen(raw[#raw - 1], raw[#raw])
        if lx then
            local dx, dy = sx - lx, sy - ly
            if dx * dx + dy * dy < SAMPLE_PX * SAMPLE_PX then return end
        end
        local x, y = Ext.ToCanvas(sx, sy)
        if x then
            raw[#raw + 1] = x
            raw[#raw + 1] = y
            PaintLive()
        end
    end
end
local function HitMark(key, sx, sy)
    local marks = ns.Board.Marks(key)
    for i = #marks, 1, -1 do
        local m = marks[i]
        local mx, my = Ext.ToScreen(m.x, m.y)
        if mx and ns.Board.Shown(key, m) then
            local dx, dy = mx - sx, my - sy
            if dx * dx + dy * dy <= (MARK / 2) * (MARK / 2) then return m end
        end
    end
    return nil
end
local function HitStroke(sx, sy)
    for i = #paths, 1, -1 do
        if ns.Geom.PathDist2(paths[i].pts, sx, sy) <= HIT_PX * HIT_PX then return paths[i].s end
    end
    return nil
end
local function OnDown(_, button)
    local key = Key()
    if not key then return end
    ns.Kit.TipHide()
    local sx, sy = Cursor()
    drag = { button = button, x0 = sx, y0 = sy, moved = false }
    if button == "RightButton" then
        Ext.Down(button)
        return
    end
    if button ~= "LeftButton" then return end
    if IsAltKeyDown() or not CanDraw() then
        drag.cam = true
        Ext.Down(button)
        return
    end
    local m = HitMark(key, sx, sy)
    if m then
        drag.mark = m
    elseif db.tool == "curve" then
        local x, y = Ext.ToCanvas(sx, sy)
        if x then drag.raw = { x, y } end
    elseif FIGURE[db.tool] then
        local x, y = Ext.ToCanvas(sx, sy)
        if x then drag.fig, drag.raw = FIGURE[db.tool], { x, y, x, y } end
    end
    ns.Ticker.On("pen", 0, LiveTick)
end
local function OnUp(_, button)
    local d = drag
    drag = nil
    if not poly then ns.Ticker.Off("pen") end
    if d and d.cam and d.button == button then
        Ext.Up(button)
        return
    end
    local key = Key()
    if not d or d.button ~= button or not key then return end
    local sx, sy = Cursor()
    local ox, oy = sx - d.x0, sy - d.y0
    local moved = d.moved or ox * ox + oy * oy > CLICK_PX * CLICK_PX
    if button == "RightButton" then
        Ext.Up(button)
        if moved then return end
        if poly and not IsShiftKeyDown() then
            FinishPoly()
            return
        end
        if not IsShiftKeyDown() or not CanDraw() then return end
        local m = HitMark(key, sx, sy)
        if m then
            ns.Net.Erase(key, m)
        else
            local s = HitStroke(sx, sy)
            if s then ns.Net.Erase(key, s) end
        end
        P.Render()
        P.PaintPanel()
        return
    end
    if button ~= "LeftButton" then return end
    if d.mark then
        if d.moved then ns.Net.Mark(key, d.mark, d.mark.icon, d.mark.x, d.mark.y) end
        P.Render()
        return
    end
    local x, y = Ext.ToCanvas(sx, sy)
    if d.fig then
        if d.moved then ns.Net.Draw(key, d.fig, db.color, d.raw) end
    elseif d.raw and moved then
        local eps = SIMPLIFY_PX * CanvasPerPx(sx, sy)
        local pts = ns.Geom.SimplifyTo(d.raw, eps, ns.Wire.MAX_POINTS)
        ns.Net.Draw(key, "C", db.color, pts)
    elseif db.tool == "line" and x then
        poly = poly or {}
        poly[#poly + 1] = x
        poly[#poly + 1] = y
        if #poly / 2 >= ns.Wire.MAX_POINTS then
            FinishPoly()
            return
        end
        ns.Ticker.On("pen", 0, LiveTick)
    elseif db.tool == "mark" and x and not moved then
        ns.Net.Mark(key, nil, db.stamp, x, y)
    end
    PaintLive()
    P.Render()
    P.PaintPanel()
end
local function OnWheel(_, delta)
    local key = Key()
    if IsAltKeyDown() and key and CanDraw() then
        local sx, sy = Cursor()
        local x, y = Ext.ToCanvas(sx, sy)
        local tol = HIT_PX * CanvasPerPx(sx, sy)
        local list = ns.Board.Strokes(key)
        for i = x and #list or 0, 1, -1 do
            local s, p = list[i], list[i].pts
            local r = sqrt((p[3] - p[1]) ^ 2 + (p[4] - p[2]) ^ 2)
            if s.kind == "O" and ns.Board.Shown(key, s) and sqrt((x - p[1]) ^ 2 + (y - p[2]) ^ 2) <= r + tol then
                p = { p[1], p[2], p[3], p[4] }
                local yd = ns.Where.CircleYards(key, p)
                if yd then
                    ns.Where.SetCircleYards(key, p, yd + (delta > 0 and 1 or -1))
                else
                    local k = delta > 0 and 1.1 or 1 / 1.1
                    p[3], p[4] = p[1] + (p[3] - p[1]) * k, p[2] + (p[4] - p[2]) * k
                end
                s.pts = p
                ns.Net.Edit(key, s)
                P.Render()
                return
            end
        end
    end
    Ext.Wheel(delta)
end
local function SetHand(want)
    ns.Kit.HandCursor(want or nil)
end
local function AltTick()
    SetHand((drag and drag.cam) and "grab" or (IsAltKeyDown() and "open") or false)
end
local function OnEnter()
    AltTick()
    ns.Ticker.On("penalt", ALT_TICK, AltTick)
end
local function OnLeave()
    ns.Ticker.Off("penalt")
    SetHand(false)
end
local function ToolLines(tool)
    local lines
    if tool == "curve" then
        lines = { { text = ns.T("TIP_CURVE_REPLAY") }, { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_DRAW") } }
    elseif tool == "line" then
        lines = { { text = ns.T("TIP_LINE") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_CORNER") },
            { key = ns.T("KEY_RMB"), text = ns.T("ACT_FINISH") } }
    elseif tool == "circle" then
        lines = { { text = ns.T("TIP_CIRCLE") }, { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_CIRCLE") },
            { key = ns.T("KEY_ALT_WHEEL"), text = ns.T("ACT_RADIUS") } }
    elseif tool == "arrow" then
        lines = { { text = ns.T("TIP_ARROW") }, { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_ARROW") } }
    else
        lines = { { text = ns.T("TIP_MARK") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_PLACE") },
            { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_MOVE_MARK") } }
    end
    lines[#lines + 1] = { key = ns.T("KEY_SHIFT_RMB"), text = ns.T("ACT_ERASE_ANY") }
    lines[#lines + 1] = { key = ns.T("KEY_ALT_LMB"), text = ns.T("ACT_CAMERA_TURN") }
    lines[#lines + 1] = { key = ns.T("KEY_RDRAG"), text = ns.T("ACT_CAMERA") }
    return lines
end
local function Off(b, off)
    if off and not b.btnDisabled then
        b:Disable()
    elseif not off and b.btnDisabled then
        b:Enable()
    end
end
local function LayoutStamps()
    if db.tool ~= "mark" then return grid:Fill({}, db.stamp, 0, 0) end
    return grid:Fill(ns.StampsFor(Floor()), db.stamp, PAD, -(PAD + ns.Kit.Space.tool + GAP))
end
function P.PaintPanel()
    if not panel or not panel:IsShown() then return end
    for i = 1, #TOOLS do
        local b = toolBtn[TOOLS[i]]
        if b.active ~= (db.tool == TOOLS[i]) then b:SetActive(db.tool == TOOLS[i]) end
    end
    for i = 1, #swatches do U.SwatchState(swatches[i], db.color == i, false) end
    local key = Key()
    local can = CanDraw()
    Off(undoBtn, not (can and key and ns.Board.LastAny(key, Me())))
    Off(clearBtn, not (can and key and (#ns.Board.Strokes(key) > 0 or #ns.Board.Marks(key) > 0)))
    local rl = ns.Rights.CanOpen(Me()) and not ns.db.mine
    if lockBtn:IsShown() ~= rl then
        if rl then lockBtn:Show() else lockBtn:Hide() end
    end
    if rl then ns.BoardView.PaintLock(lockBtn) end
    panel:SetWidth(max(rowW + (rl and lockBtn:GetWidth() + GAP or 0) + PAD, PAD * 2 + grid:Width()))
    local rows = LayoutStamps()
    panel:SetHeight(PAD * 2 + ns.Kit.Space.tool + (rows > 0 and (GAP + rows * (STAMP + GAP) - GAP) or 0))
end
local function BuildPanel()
    local nav = Ext.NavGroup()
    panel = CreateFrame("Frame", "ManaCodeTacticsReplayPanel", nav:GetParent())
    panel:SetFrameLevel(nav:GetFrameLevel())
    panel:EnableMouse(true)
    panel:SetPoint("TOPRIGHT", nav, "TOPLEFT", -6, 0)
    ns.Kit.Window(panel)
    local x = PAD
    for i = 1, #TOOLS do
        local tool = TOOLS[i]
        local b = ns.Glyphs.ToolButton(panel, tool)
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -PAD)
        x = x + b:GetWidth() + GAP
        U.Tip(b, ns.T("TOOL_" .. string.upper(tool)), ToolLines(tool))
        b.onClick = function()
            if db.tool ~= tool then
                if poly then FinishPoly() end
                db.tool = tool
                P.PaintPanel()
            end
        end
        toolBtn[tool] = b
    end
    x = x + GAP
    local row = ns.Kit.Space.tool
    for i = 1, #T.ink do
        local s = U.Swatch(panel, SWATCH, T.ink[i], function()
            db.color = i
            P.PaintPanel()
        end)
        s:SetPoint("TOPLEFT", panel, "TOPLEFT", x + 2, -(PAD + (row - SWATCH) / 2))
        x = x + SWATCH + GAP + 2
        swatches[i] = s
    end
    x = x + GAP
    undoBtn = ns.Kit.ToolButton(panel, nil, ns.ART .. "kit\\glyph_back")
    undoBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -PAD)
    x = x + undoBtn:GetWidth() + GAP
    U.Tip(undoBtn, ns.T("UNDO"), { { text = ns.T("TIP_UNDO_REPLAY") } })
    undoBtn.onClick = function()
        local key = Key()
        if key and CanDraw() then ns.Net.Undo(key) end
        P.Render()
        P.PaintPanel()
    end
    clearBtn = ns.Kit.Button(panel, nil, "main")
    clearBtn:SetText(ns.T("CLEAR"))
    clearBtn:SetWidth(U.TextWidth(clearBtn))
    clearBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", x, -PAD)
    x = x + clearBtn:GetWidth()
    U.Tip(clearBtn, ns.T("CLEAR"), { { text = ns.T("TIP_CLEAR_REPLAY") } })
    clearBtn.onClick = P.Clear
    rowW = x
    lockBtn = ns.Kit.ToolButton(panel, nil, ns.ART .. "panel\\lock")
    lockBtn:SetPoint("TOPLEFT", panel, "TOPLEFT", x + GAP, -PAD)
    lockBtn.onClick = function()
        ns.BoardView.ToggleLock(lockBtn)
        P.PaintPanel()
    end
    lockBtn:Hide()
    grid = ns.StampGrid.New(panel, STAMP, STAMP_COLS, function(id)
        db.stamp = id
        P.PaintPanel()
    end)
    panel:SetWidth(max(x + PAD, PAD * 2 + grid:Width()))
    panel:Hide()
end
local function Build()
    local view = Ext.View()
    layer = CreateFrame("Frame", nil, view)
    layer:SetAllPoints(view)
    layer:SetFrameLevel(Ext.Level())
    inkEdge = ns.Ink.New(layer, "BORDER")
    ink = ns.Ink.New(layer, "ARTWORK")
    liveEdge = ns.Ink.New(layer, "BORDER", 600)
    live = ns.Ink.New(layer, "OVERLAY", 600)
    labels = ns.Labels.New(layer)
    liveLabels = ns.Labels.New(layer)
    catch = CreateFrame("Frame", "ManaCodeTacticsReplayCatch", view)
    catch:SetAllPoints(view)
    catch:SetFrameLevel(Ext.Level())
    catch:EnableMouse(true)
    catch:EnableMouseWheel(true)
    catch:SetScript("OnMouseDown", OnDown)
    catch:SetScript("OnMouseUp", OnUp)
    catch:SetScript("OnMouseWheel", OnWheel)
    catch:SetScript("OnEnter", OnEnter)
    catch:SetScript("OnLeave", OnLeave)
    catch:Hide()
    BuildPanel()
end
function P.Place()
    if not layer then
        if not Ext.View() then return end
        Build()
    end
    local st = Ext.Stamp()
    local area, fl = Ext.Scene()
    if st ~= camStamp or area ~= camArea or fl ~= camFloor then
        if area and (area ~= camArea or fl ~= camFloor) then ns.Net.Query(ns.Board.Key(area, fl)) end
        camStamp, camArea, camFloor = st, area, fl
        P.Render()
        if poly or (drag and drag.raw) then PaintLive() end
    end
end
function P.SetOn(want)
    want = want and true or false
    if want and not layer then
        if not Ext.View() then return end
        Build()
    end
    on = want
    Ext.SetOn(ID, on)
    if not layer then return end
    if on then
        catch:Show()
        panel:Show()
        P.PaintPanel()
    else
        if poly then FinishPoly() end
        drag = nil
        ns.Ticker.Off("pen")
        OnLeave()
        catch:Hide()
        panel:Hide()
        ns.Kit.TipHide()
    end
end
function P.IsOn()
    return on
end
function P.Toggle()
    P.SetOn(not on)
end
function P.OnChange(key)
    if not layer or not camArea then return end
    if key ~= "" and key ~= Key() then return end
    P.Render()
    if on then P.PaintPanel() end
end
function P.Clear()
    local key = Ext and Key()
    if not key or not CanDraw() then return end
    if not ns.db.mine and not P.sure then
        ns.Kit.Confirm(ns.T("CLEAR_ASK"), ns.T("CLEAR"), function()
            P.sure = true
            P.Clear()
            P.sure = nil
        end)
        return
    end
    if poly then
        poly = nil
        if not drag then ns.Ticker.Off("pen") end
    end
    ns.Net.Clear(key)
    if not layer then return end
    PaintLive()
    P.Render()
    P.PaintPanel()
end
function P.Hide()
    P.SetOn(false)
    camStamp, camArea, camFloor = "", nil, nil
    if layer then
        for i = #paths, 1, -1 do paths[i] = nil end
        for _, pool in ipairs({ ink, inkEdge, live, liveEdge, labels, liveLabels }) do
            pool:Begin(0, 0)
            pool:End()
        end
        for i = 1, marksShown do markTex[i]:Hide() end
        marksShown = 0
    end
end
function P.Attach()
    local api = ManaCodeRaidHelperReplay
    if type(api) ~= "table" or type(api.Register) ~= "function" or (tonumber(api.VERSION) or 0) < 1 then return false end
    Ext = api
    db = ns.db.pen
    local ok = api.Register({
        id = ID,
        icon = ns.ART .. "pen",
        tip = ns.T("REPLAY_PEN"),
        tipClick = ns.T("REPLAY_PEN_ACT"),
        click = P.Toggle,
        place = P.Place,
        hide = P.Hide,
    })
    if not ok then return false end
    api.Register({
        id = ID_CLEAR,
        icon = ns.ART .. "erase",
        tip = ns.T("CLEAR"),
        tipClick = ns.T("REPLAY_CLEAR_ACT"),
        click = P.Clear,
    })
    return true
end
function P.Catch()
    return catch
end
function P.Panel()
    return panel
end
function P.Pools()
    return ink, inkEdge
end
