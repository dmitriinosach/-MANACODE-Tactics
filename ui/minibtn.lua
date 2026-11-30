local _, ns = ...
local atan2 = math.atan2
local cos = math.cos
local deg = math.deg
local max = math.max
local min = math.min
local rad = math.rad
local sin = math.sin
local sqrt = math.sqrt
local SIZE = 20
local OUT = 14
local T = ns.THEME
local SHAPES = {
    ROUND = { true, true, true, true },
    SQUARE = { false, false, false, false },
    ["CORNER-TOPLEFT"] = { false, false, false, true },
    ["CORNER-TOPRIGHT"] = { false, false, true, false },
    ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
    ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
    ["SIDE-LEFT"] = { false, true, false, true },
    ["SIDE-RIGHT"] = { true, false, true, false },
    ["SIDE-TOP"] = { false, false, true, true },
    ["SIDE-BOTTOM"] = { true, true, false, false },
    ["TRICORNER-TOPLEFT"] = { false, true, true, true },
    ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
    ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
    ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}
local M = {}
ns.MiniButton = M
local btn, ink, db
function M.Offset(angle)
    local a = rad(angle)
    local x, y, q = cos(a), sin(a), 1
    if x < 0 then q = q + 1 end
    if y > 0 then q = q + 2 end
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    local quad = SHAPES[shape] or SHAPES.ROUND
    local w = Minimap:GetWidth() / 2 + OUT
    local h = Minimap:GetHeight() / 2 + OUT
    if quad[q] then return x * w, y * h end
    local dw, dh = sqrt(2 * w * w) - 10, sqrt(2 * h * h) - 10
    return max(-w, min(x * dw, w)), max(-h, min(y * dh, h))
end
local function Place()
    local x, y = M.Offset(db.angle)
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end
local function Paint(state)
    local c = ns.Kit.GameColor(state == "hover" and "window.gripLit" or "text.title")
    ink:Begin(SIZE / 2, SIZE / 2)
    ink:Path(ns.Geom.Spline({ -5, 3, -2, -3, 2, 3, 5, -3 }, 1.2), 2, c)
    ink:End()
    ns.Tint(btn.ring, c)
end
local function Follow()
    local s = Minimap:GetEffectiveScale()
    local x, y = GetCursorPosition()
    local mx, my = Minimap:GetCenter()
    db.angle = deg(atan2(y / s - my, x / s - mx)) % 360
    Place()
end
local function Tip(self)
    local lines = { { key = ns.T("KEY_LMB"), text = ns.T(ns.Tab.On() and "ACT_OPEN_TAB" or "ACT_OPEN_BOARD") } }
    if ns.Tab.On() then lines[#lines + 1] = { key = ns.T("key.shift"), text = ns.T("ACT_OPEN_WINDOW") } end
    lines[#lines + 1] = { key = ns.T("KEY_LDRAG"), text = ns.T("ACT_MOVE_BTN") }
    lines[#lines + 1] = { key = ns.T("KEY_RMB"), text = ns.T("ACT_HIDE_BTN") }
    ns.UI.Tip(self, ns.T("TITLE"), lines)
    self.tipAnchor = "ANCHOR_LEFT"
    ns.Kit.TipShow(self)
end
local function Build()
    btn = CreateFrame("Button", "ManaCodeTacticsMinimapButton", Minimap)
    btn:SetFrameStrata(ns.LAYER.minimap)
    btn:SetFrameLevel(8)
    btn:SetWidth(SIZE)
    btn:SetHeight(SIZE)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(btn)
    bg:SetTexture(ns.ART .. "disc128")
    ns.Kit.Paint(bg, "surface.page")
    btn.ring = btn:CreateTexture(nil, "BORDER")
    btn.ring:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.ring:SetWidth(SIZE + 2)
    btn.ring:SetHeight(SIZE + 2)
    btn.ring:SetTexture(ns.ART .. "ring128")
    ink = ns.Ink.New(btn, "OVERLAY", 32)
    btn:SetScript("OnClick", function(_, button)
        if button == "RightButton" then
            ns.Kit.TipHide()
            ns.Kit.Confirm(ns.T("MINI_HIDE_ASK"), ns.T("MINI_HIDE"), function()
                db.show = false
                M.Apply()
            end)
        elseif IsShiftKeyDown() then
            ns.BoardView.Toggle()
        else
            ns.Tab.Toggle()
        end
    end)
    btn:SetScript("OnEnter", function(self)
        Paint("hover")
        Tip(self)
    end)
    btn:SetScript("OnLeave", function()
        Paint("idle")
        ns.Kit.TipHide()
    end)
    btn:SetScript("OnDragStart", function()
        ns.Kit.TipHide()
        ns.Ticker.On("minidrag", 0, Follow)
    end)
    btn:SetScript("OnDragStop", function()
        ns.Ticker.Off("minidrag")
        Follow()
    end)
    Paint("idle")
end
function M.Bind(saved)
    db = saved
end
function M.Apply()
    if db.show then
        if not btn then Build() end
        Place()
        btn:Show()
    elseif btn then
        btn:Hide()
    end
end
function M.Button()
    return btn
end
