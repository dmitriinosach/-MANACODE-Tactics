local _, ns = ...
local V = ns.BoardView
local T = ns.THEME
local U = ns.UI
local SWATCH = 14
local GAP = 4
local PAD = 6
local STAMP = 24
local STAMP_COLS = 9
local TOOLS = { "curve", "line", "circle", "arrow", "mark" }
local WIDTH_NAME = { "WIDTH_1", "WIDTH_2", "WIDTH_3" }
local KEYS = { { "CTRL-Z", "ManaCodeTacticsUndo" }, { "CTRL-Y", "ManaCodeTacticsRedo" },
    { "CTRL-SHIFT-Z", "ManaCodeTacticsRedo" } }
local Kit
local db
local tools = {}
local swatches = {}
local width, undo, redo, clear, lock, reset, close, picker, grip, ground, swatchBox, own, plate
local mapBtn, opts, leave
local glock
local barFrame
local out = {}
local row = {}
local BAR_H, CLEAR_IN = 28, 16
local EDGE, DROP = 6, 4
local grid
local fight = false
local keysOn = false
local function Me()
    return UnitName("player")
end
local function ToolLines(tool)
    local lines
    if tool == "curve" then
        lines = { { text = ns.T("TIP_CURVE") }, { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_DRAW") } }
    elseif tool == "line" then
        lines = { { text = ns.T("TIP_LINE") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_CORNER") },
            { key = ns.T("KEY_RMB"), text = ns.T("ACT_FINISH") } }
    elseif tool == "circle" then
        lines = { { text = ns.T("TIP_CIRCLE") }, { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_CIRCLE") },
            { key = ns.T("KEY_ALT_WHEEL"), text = ns.T("ACT_RADIUS") } }
    elseif tool == "arrow" then
        lines = { { text = ns.T("TIP_ARROW") }, { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_ARROW") } }
    else
        lines = { { text = ns.T("TIP_MARK_BOARD") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_PLACE") },
            { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_MOVE_MARK") } }
    end
    if not V.CanDraw() then lines[#lines + 1] = { text = ns.T("TIP_NO_RIGHTS"), tone = "bad" } end
    return lines
end
function V.MapTip(map)
    if not db then return end
    local lines = {}
    local can = V.CanDraw()
    if can and db.tool == "curve" then
        lines[#lines + 1] = { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_DRAW") }
    elseif can and db.tool == "line" then
        lines[#lines + 1] = { key = ns.T("KEY_LMB"), text = ns.T("ACT_CORNER") }
    elseif can and db.tool == "circle" then
        lines[#lines + 1] = { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_CIRCLE") }
    elseif can and db.tool == "arrow" then
        lines[#lines + 1] = { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_ARROW") }
    elseif can then
        lines[#lines + 1] = { key = ns.T("KEY_LMB"), text = ns.T("ACT_PLACE") }
    end
    lines[#lines + 1] = { key = ns.T("KEY_RMB"), text = ns.T("ACT_PING") }
    lines[#lines + 1] = { key = ns.T("KEY_RDRAG"), text = ns.T("ACT_PAN") }
    lines[#lines + 1] = { key = ns.T("KEY_ALT_LMB"), text = ns.T("ACT_PAN") }
    if can then lines[#lines + 1] = { key = ns.T("KEY_SHIFT_RMB"), text = ns.T("ACT_ERASE_ANY") } end
    lines[#lines + 1] = { key = ns.T("KEY_WHEEL"), text = ns.T("ACT_ZOOM") }
    if can then lines[#lines + 1] = { key = ns.T("KEY_ALT_WHEEL"), text = ns.T("ACT_RADIUS") } end
    U.Tip(map, ns.T("TOOL_" .. string.upper(db.tool)), lines)
    map.tipAnchor = "ANCHOR_RIGHT"
    Kit.TipShow(map)
end
local function PaintPicker()
    local show = db.tool == "mark" and V.CanDraw() and V.View().key ~= nil
    if not show then
        if picker:IsShown() then picker:Hide() end
        return
    end
    local rows = grid:Fill(ns.StampsFor(V.View().key), db.stamp, PAD, -PAD)
    picker:SetWidth(grid:Width() + PAD * 2)
    picker:SetHeight(grid:Height(rows) + PAD * 2)
    if not picker:IsShown() then picker:Show() end
end
local function UndoTips(can, mine, back)
    local solo = V.Mine()
    local lines = { { text = ns.T(solo and "TIP_UNDO_MINE" or "TIP_UNDO") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_UNDO") },
        { key = "Ctrl+Z", text = ns.T("ACT_UNDO") } }
    if not can then
        lines[#lines + 1] = { text = ns.T("TIP_NO_RIGHTS"), tone = "bad" }
    elseif not mine then
        lines[#lines + 1] = { text = ns.T("TIP_UNDO_NONE"), tone = "bad" }
    end
    U.Tip(undo, ns.T("UNDO"), lines)
    lines = { { text = ns.T(solo and "TIP_REDO_MINE" or "TIP_REDO") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_REDO") },
        { key = "Ctrl+Y", text = ns.T("ACT_REDO") }, { key = "Ctrl+Shift+Z", text = ns.T("ACT_REDO") } }
    if not can then
        lines[#lines + 1] = { text = ns.T("TIP_NO_RIGHTS"), tone = "bad" }
    elseif not back then
        lines[#lines + 1] = { text = ns.T("TIP_REDO_NONE"), tone = "bad" }
    end
    U.Tip(redo, ns.T("REDO"), lines)
end
local function PaintWidth()
    local g = "w" .. db.width
    if width.tacGlyph ~= g then
        width.tacGlyph = g
        width.kitStyle(width)
    end
    U.Tip(width, ns.T("WIDTH") .. ": " .. ns.T(WIDTH_NAME[db.width]),
        { { text = ns.T("TIP_WIDTH") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_WIDTH_UP") },
            { key = ns.T("KEY_RMB"), text = ns.T("ACT_WIDTH_DOWN") } })
end
local function Retip(b)
    if b.hovered then Kit.TipShow(b) end
end
function V.PaintBar()
    if not db then return end
    local can = V.CanDraw()
    for i = 1, #TOOLS do
        local b = tools[TOOLS[i]]
        if b.active ~= (db.tool == TOOLS[i]) then b:SetActive(db.tool == TOOLS[i]) end
        U.Off(b, not can)
        U.Tip(b, ns.T("TOOL_" .. string.upper(TOOLS[i])), ToolLines(TOOLS[i]))
    end
    for i = 1, #swatches do U.SwatchState(swatches[i], db.color == i, not can) end
    U.Off(width, not can)
    PaintWidth()
    local key = V.Ink()
    local mine = key and ns.Board.LastAny(key, Me()) and true or false
    local back = ns.Net.CanRedo(key)
    local any = key and (#ns.Board.Strokes(key) > 0 or #ns.Board.Marks(key) > 0)
    U.Off(undo, not (can and mine))
    U.Off(redo, not (can and back))
    U.Off(clear, not (can and any))
    UndoTips(can, mine, back)
    local cl = { { text = ns.T(V.Mine() and "TIP_CLEAR_MINE" or "TIP_CLEAR") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_CLEAR") } }
    if not can then cl[#cl + 1] = { text = ns.T("TIP_NO_RIGHTS"), tone = "bad" } end
    U.Tip(clear, ns.T("CLEAR"), cl)
    local rl = ns.Rights.CanOpen(Me())
    if rl ~= lock:IsShown() then
        if rl then lock:Show() else lock:Hide() end
    end
    if rl then V.PaintLock(lock) end
    if glock and glock.tacWant ~= rl then
        glock.tacWant = rl
        if V.BarOut() then V.PlaceBar("ground", UIParent, barFrame, 0) end
    end
    if glock and rl then V.PaintLock(glock) end
    if ground and ground.active ~= ns.GroundView.IsOn() then ground:SetActive(ns.GroundView.IsOn()) end
    if opts and opts.active ~= ns.GroundView.PanelShown() then opts:SetActive(ns.GroundView.PanelShown()) end
    local mapOn = V.IsMini() and V.IsShown()
    if mapBtn and mapBtn.active ~= mapOn then mapBtn:SetActive(mapOn) end
    if own.active ~= V.Mine() then own:SetActive(V.Mine()) end
    U.Tip(own, ns.T("MINE_TITLE"), { { text = ns.T("TIP_MINE") },
        { key = ns.T("KEY_LMB"), text = ns.T(V.Mine() and "ACT_MINE_OFF" or "ACT_MINE_ON") } })
    PaintPicker()
end
function V.PaintLock(b)
    local icon = ns.ART .. "panel\\" .. (ns.Rights.all and "unlock" or "lock")
    if b.icon:GetTexture() ~= icon then b.icon:SetTexture(icon) end
    U.Tip(b, ns.T(ns.Rights.all and "UNLOCK" or "LOCK"), { { text = ns.T("TIP_LOCK") },
        { key = ns.T("KEY_LMB"), text = ns.T(ns.Rights.all and "ACT_CLOSE" or "ACT_OPEN") } })
end
function V.ToggleLock(b)
    ns.Net.SetAll(not ns.Rights.all)
    V.PaintBar()
    if b then
        V.PaintLock(b)
        Kit.TipShow(b)
    end
end
function V.SyncKeys(inFight)
    if inFight ~= nil then fight = inFight end
    local win = V.Window()
    if not win then return end
    local want = V.IsShown() and not fight and not InCombatLockdown()
    if want == keysOn or InCombatLockdown() then return end
    if want then
        for i = 1, #KEYS do SetOverrideBindingClick(win, false, KEYS[i][1], KEYS[i][2]) end
    else
        ClearOverrideBindings(win)
    end
    keysOn = want
end
function V.KeysOn()
    return keysOn
end
function V.BuildBar(win, head, bar)
    Kit = ns.Kit
    db = ns.db
    barFrame = bar
    plate = CreateFrame("Frame", nil, bar)
    plate:SetAllPoints(bar)
    plate:SetFrameLevel(bar:GetFrameLevel())
    plate:EnableMouse(true)
    plate:Hide()
    for i = 1, #TOOLS do
        local tool = TOOLS[i]
        local b = ns.Glyphs.ToolButton(bar, tool)
        b.onClick = function()
            if db.tool ~= tool then
                if tool ~= "line" then V.FinishPoly() end
                db.tool = tool
                V.PaintBar()
            end
        end
        tools[tool] = b
        row[#row + 1] = b
    end
    swatchBox = CreateFrame("Frame", nil, bar)
    swatchBox:SetHeight(Kit.Space.tool)
    swatchBox:SetWidth(#T.ink * (SWATCH + GAP) + GAP)
    for i = 1, #T.ink do
        local s = U.Swatch(swatchBox, SWATCH, T.ink[i], function()
            db.color = i
            V.PaintBar()
        end)
        s:SetPoint("LEFT", swatchBox, "LEFT", GAP + (i - 1) * (SWATCH + GAP), 0)
        swatches[i] = s
    end
    row[#row + 1] = swatchBox
    width = ns.Glyphs.ToolButton(bar, "w" .. db.width)
    width:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    width.onClick = function(_, button)
        local step = button == "RightButton" and -1 or 1
        db.width = (db.width - 1 + step) % ns.Wire.WIDTHS + 1
        V.PaintBar()
        Retip(width)
    end
    row[#row + 1] = width
    undo = ns.Glyphs.ToolButton(bar, "undo", "ManaCodeTacticsUndo")
    undo.onClick = function()
        local key = V.Ink()
        if key then ns.Net.Undo(key) end
        Retip(undo)
    end
    row[#row + 1] = undo
    redo = ns.Glyphs.ToolButton(bar, "redo", "ManaCodeTacticsRedo")
    redo.onClick = function()
        local key = V.Ink()
        if key then ns.Net.Redo(key) end
        Retip(redo)
    end
    row[#row + 1] = redo
    clear = Kit.Button(bar, nil)
    clear:SetText(ns.T("CLEAR"))
    clear:SetWidth(ns.UI.TextWidth(clear))
    clear.onClick = function()
        local key = V.Ink()
        if not key then return end
        Kit.Confirm(ns.T(V.Mine() and "CLEAR_ASK_MINE" or "CLEAR_ASK"), ns.T("CLEAR"), function()
            if V.CanDraw() then ns.Net.Clear(key) end
        end)
    end
    if ns.GROUND_ON then
        mapBtn = Kit.Button(bar, nil)
        mapBtn:SetText(ns.T("GROUND_BOARD"))
        mapBtn:SetWidth(ns.UI.TextWidth(mapBtn))
        U.Tip(mapBtn, ns.T("GROUND_BOARD"), { { text = ns.T("GROUND_BOARD_TIP") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_GROUND_BOARD") } })
        mapBtn.onClick = function()
            V.Toggle()
            V.PaintBar()
            Retip(mapBtn)
        end
        out[1] = mapBtn
        opts = Kit.Button(bar, nil)
        opts:SetText(ns.T("GROUND_OPTS"))
        opts:SetWidth(ns.UI.TextWidth(opts))
        U.Tip(opts, ns.T("GROUND_OPTS"), { { text = ns.T("GROUND_OPTS_TIP") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_GROUND_OPTS") } })
        opts.onClick = function()
            ns.GroundView.ShowPanel(not ns.GroundView.PanelShown(), opts)
            Retip(opts)
        end
        out[2] = opts
        glock = Kit.ToolButton(bar, nil, ns.ART .. "panel\\lock")
        glock.onClick = function() V.ToggleLock(glock) end
        glock.tacWant = false
        out[3] = glock
        leave = Kit.CloseButton(bar, function() ns.GroundView.SetOn(false) end)
        U.Tip(leave, ns.T("GROUND"), { { key = ns.T("KEY_LMB"), text = ns.T("ACT_GROUND_OFF") } })
        out[4] = leave
        for i = 1, #out do out[i]:Hide() end
    end
    picker = CreateFrame("Frame", "ManaCodeTacticsStampPicker", win)
    picker:SetFrameLevel(bar:GetFrameLevel() + 3)
    picker:EnableMouse(true)
    Kit.Window(picker)
    picker:Hide()
    grid = ns.StampGrid.New(picker, STAMP, STAMP_COLS, function(id)
        db.stamp = id
        if db.tool ~= "mark" then
            V.FinishPoly()
            db.tool = "mark"
        end
        V.PaintBar()
    end)
    local top = Kit.ToolBar(head, "RIGHT", head, "RIGHT", 0, 0)
    close = Kit.CloseButton(head, function() win:Hide() end)
    U.Tip(close, ns.T("kit.win.close"), { { key = ns.T("KEY_LMB"), text = ns.T("ACT_CLOSE_BOARD") } })
    top:Add(close)
    reset = Kit.ToolButton(head, nil, "Interface\\Minimap\\MinimapArrow")
    U.Tip(reset, ns.T("RESET"), { { text = ns.T("TIP_RESET") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_RESET") } })
    reset.onClick = function()
        V.ResetView()
        V.Render()
    end
    top:Add(reset)
    lock = Kit.ToolButton(head, nil, ns.ART .. "panel\\lock")
    lock.onClick = function() V.ToggleLock(lock) end
    lock:Hide()
    top:Add(lock)
    if ns.GROUND_ON then
        ground = Kit.Button(head)
        ground:SetText(ns.T("GROUND_BTN"))
        ground:SetWidth(U.TextWidth(ground))
        U.Tip(ground, ns.T("GROUND"), { { text = ns.T("GROUND_TIP") }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_GROUND") } })
        ground.onClick = function() ns.GroundView.Toggle() end
        top:Add(ground)
    end
    ns.Scene3D.Buttons(head, top, function() V.Render() end)
    own = Kit.Button(head)
    own:SetText(ns.T("MINE"))
    own:SetWidth(U.TextWidth(own))
    own.onClick = function()
        V.SetMine(not V.Mine())
        V.PaintBar()
        Kit.TipShow(own)
    end
    top:Add(own)
    local frame = V.Frame()
    grip = Kit.Grip(frame, 14)
    grip:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -3, 3)
    grip.onDown = function(_, button) if button == "LeftButton" then V.sizer:Start() end end
    grip.onUp = function() V.sizer:Finish() end
    fight = InCombatLockdown() and true or false
    V.PaintBar()
end
local function Row(bar, x, tight, ground)
    local w = x
    for i = 1, #row do
        local b = row[i]
        b:ClearAllPoints()
        if i == 1 then
            b:SetPoint("LEFT", bar, "LEFT", x, 0)
        else
            b:SetPoint("LEFT", row[i - 1], "RIGHT", Kit.Space.toolGap, 0)
            w = w + Kit.Space.toolGap
        end
        w = w + b:GetWidth()
    end
    clear:ClearAllPoints()
    if tight then
        clear:SetPoint("LEFT", row[#row], "RIGHT", Kit.Space.toolGap + GAP, 0)
        w = w + Kit.Space.toolGap + GAP + clear:GetWidth()
    else
        clear:SetPoint("RIGHT", bar, "RIGHT", -CLEAR_IN, 0)
    end
    local prev = clear
    for i = 1, #out do
        local b = out[i]
        if ground and b.tacWant ~= false then
            local gap = Kit.Space.toolGap + (b == leave and GAP or 0)
            b:ClearAllPoints()
            b:SetPoint("LEFT", prev, "RIGHT", gap, 0)
            w = w + gap + b:GetWidth()
            prev = b
            if not b:IsShown() then b:Show() end
        elseif b:IsShown() then
            b:Hide()
        end
    end
    return w
end
function V.PlaceBar(where, map, bar, size)
    bar:ClearAllPoints()
    picker:ClearAllPoints()
    if where == "ground" then
        local w = Row(bar, PAD, true, true) + PAD
        bar:SetPoint("TOP", map, "TOP", 0, -EDGE)
        bar:SetWidth(w)
        bar:SetHeight(Kit.Space.tool + PAD * 2)
        picker:SetPoint("TOP", bar, "BOTTOM", 0, -DROP)
        if not plate:IsShown() then plate:Show() end
        if plate.tacW ~= w then
            plate.tacW = w
            Kit.Window(plate)
        end
    elseif where == "tab" then
        local w = Row(bar, PAD, true) + PAD
        local side = w + EDGE * 2 > size and "TOPLEFT" or "TOPRIGHT"
        local dx = side == "TOPLEFT" and EDGE or -EDGE
        bar:SetPoint(side, map, side, dx, -EDGE)
        bar:SetWidth(w)
        bar:SetHeight(Kit.Space.tool + PAD * 2)
        picker:SetPoint(side, bar, side == "TOPLEFT" and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, -DROP)
        if not plate:IsShown() then plate:Show() end
        if plate.tacW ~= w then
            plate.tacW = w
            Kit.Window(plate)
        end
        if close:IsShown() then close:Hide() end
    else
        Row(bar, 0, false)
        bar:SetPoint("TOPLEFT", map, "BOTTOMLEFT", 0, -4)
        bar:SetWidth(size)
        bar:SetHeight(BAR_H)
        picker:SetPoint("BOTTOMLEFT", tools.mark, "TOPLEFT", -PAD, 8)
        if plate:IsShown() then plate:Hide() end
        if not close:IsShown() then close:Show() end
    end
    V.PaintBar()
end
function V.Picker()
    return picker
end
function V.ClearButton()
    return clear
end
function V.GroundButtons()
    return mapBtn, opts, leave
end
