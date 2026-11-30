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
local width, undo, redo, clear, lock, reset, close, picker, grip, ground, swatchBox, own
local caps = {}
local ROW, SECTION, CAP_GAP = 24, 10, 8
local BAR_H, CLEAR_IN = 28, 16
local mode = "win"
local colWidth = 0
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
    local show = (mode == "tab" or db.tool == "mark") and V.CanDraw() and V.View().key ~= nil
    if not show then
        if picker:IsShown() then picker:Hide() end
        return
    end
    grid.cols = mode == "tab" and math.max(1, math.floor((colWidth - PAD * 2 + 4) / (STAMP + 4))) or STAMP_COLS
    local rows = grid:Fill(ns.StampsFor(V.View().key), db.stamp, PAD, -PAD)
    picker:SetWidth(mode == "tab" and colWidth or grid:Width() + PAD * 2)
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
    if rl then
        local icon = ns.ART .. "panel\\" .. (ns.Rights.all and "unlock" or "lock")
        if lock.icon:GetTexture() ~= icon then lock.icon:SetTexture(icon) end
        U.Tip(lock, ns.T(ns.Rights.all and "UNLOCK" or "LOCK"),
            { { key = ns.T("KEY_LMB"), text = ns.T(ns.Rights.all and "ACT_CLOSE" or "ACT_OPEN") } })
    end
    if ground and ground.active ~= ns.GroundView.IsOn() then ground:SetActive(ns.GroundView.IsOn()) end
    if own.active ~= V.Mine() then own:SetActive(V.Mine()) end
    U.Tip(own, ns.T("MINE_TITLE"), { { text = ns.T("TIP_MINE") },
        { key = ns.T("KEY_LMB"), text = ns.T(V.Mine() and "ACT_MINE_OFF" or "ACT_MINE_ON") } })
    for b, fs in pairs(caps) do
        local token = b.btnDisabled and "button.textOff" or (b.active and "text.title" or "button.text")
        if fs.tacToken ~= token then
            fs.tacToken = token
            Kit.Text(fs, token)
        end
    end
    if caps[width] then caps[width]:SetText(ns.T("WIDTH") .. ": " .. ns.T(WIDTH_NAME[db.width])) end
    PaintPicker()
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
local function Caption(b, bar, text)
    local fs = Kit.Str(bar, "GameFontHighlightSmall")
    fs:SetPoint("LEFT", b, "RIGHT", CAP_GAP, 0)
    fs:SetJustifyH("LEFT")
    if text then fs:SetText(text) end
    fs:Hide()
    caps[b] = fs
end
function V.BuildBar(win, head, bar)
    Kit = ns.Kit
    db = ns.db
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
        Caption(b, bar, ns.T("TOOL_" .. string.upper(tool)))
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
    width = ns.Glyphs.ToolButton(bar, "w" .. db.width)
    width:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    width.onClick = function(_, button)
        local step = button == "RightButton" and -1 or 1
        db.width = (db.width - 1 + step) % ns.Wire.WIDTHS + 1
        V.PaintBar()
        Retip(width)
    end
    Caption(width, bar, nil)
    undo = ns.Glyphs.ToolButton(bar, "undo", "ManaCodeTacticsUndo")
    undo.onClick = function()
        local key = V.Ink()
        if key then ns.Net.Undo(key) end
        Retip(undo)
    end
    Caption(undo, bar, ns.T("UNDO"))
    redo = ns.Glyphs.ToolButton(bar, "redo", "ManaCodeTacticsRedo")
    redo.onClick = function()
        local key = V.Ink()
        if key then ns.Net.Redo(key) end
        Retip(redo)
    end
    Caption(redo, bar, ns.T("REDO"))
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
    picker = CreateFrame("Frame", "ManaCodeTacticsStampPicker", win)
    picker:SetFrameLevel(win:GetFrameLevel() + 10)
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
    lock.onClick = function()
        ns.Net.SetAll(not ns.Rights.all)
        V.PaintBar()
        Kit.TipShow(lock)
    end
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
local function ColRow(b, bar, y)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -y)
    local fs = caps[b]
    if fs then
        fs:Show()
        b:SetHitRectInsets(0, -(colWidth - b:GetWidth()), 0, 0)
    end
    return y + ROW
end
function V.PlaceBar(where, map, bar, size, colW, gap)
    mode, colWidth = where, colW
    bar:ClearAllPoints()
    if where == "tab" then
        bar:SetPoint("TOPLEFT", map, "TOPRIGHT", gap, 0)
        bar:SetWidth(colW)
        bar:SetHeight(size)
        local y = 0
        for i = 1, #TOOLS do y = ColRow(tools[TOOLS[i]], bar, y) end
        y = ColRow(width, bar, y + SECTION)
        y = ColRow(undo, bar, y + SECTION)
        y = ColRow(redo, bar, y)
        swatchBox:ClearAllPoints()
        swatchBox:SetPoint("TOPLEFT", bar, "TOPLEFT", -GAP, -(y + SECTION))
        y = y + SECTION + Kit.Space.tool
        clear:ClearAllPoints()
        clear:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -(y + SECTION))
        y = y + SECTION + clear:GetHeight()
        picker:ClearAllPoints()
        picker:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -(y + SECTION))
        if close:IsShown() then close:Hide() end
    else
        bar:SetPoint("TOPLEFT", map, "BOTTOMLEFT", 0, -4)
        bar:SetWidth(size)
        bar:SetHeight(BAR_H)
        local items = { tools.curve, tools.line, tools.circle, tools.arrow, tools.mark, swatchBox, width, undo, redo }
        for i = 1, #items do
            local b = items[i]
            b:ClearAllPoints()
            if i == 1 then
                b:SetPoint("LEFT", bar, "LEFT", 0, 0)
            else
                b:SetPoint("LEFT", items[i - 1], "RIGHT", Kit.Space.toolGap, 0)
            end
            if caps[b] then
                caps[b]:Hide()
                b:SetHitRectInsets(0, 0, 0, 0)
            end
        end
        clear:ClearAllPoints()
        clear:SetPoint("RIGHT", bar, "RIGHT", -CLEAR_IN, 0)
        picker:ClearAllPoints()
        picker:SetPoint("BOTTOMLEFT", tools.mark, "TOPLEFT", -PAD, 8)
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
