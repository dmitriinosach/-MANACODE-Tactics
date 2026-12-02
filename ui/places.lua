local _, ns = ...
local ceil = math.ceil
local max = math.max
local min = math.min
local ARROW = "Interface\\Buttons\\Arrow-Up-Up"
local ARROW_COORD = { 0, 0.9375, 0.9375, 0.4375 }
local ARROW_W, ARROW_H = 11, 6
local PLUS = "Interface\\Buttons\\UI-PlusButton-Up"
local MINUS = "Interface\\Buttons\\UI-MinusButton-Up"
local FOLD = 12
local ROW_H, ROW_GAP, PAD = 20, 1, 6
local INDENT = 22
local MIN_W = 180
local CLEAR = { 0, 0, 0, 0 }
local P = {}
ns.Places = P
local Kit = ns.Kit
local catcher, list, owner
local pool = {}
local used = 0
local open = { ICC = true }
function P.Bind(saved)
    open = saved
end
local function StyleRow(b)
    local base = Kit.Theme().button
    local bg, t = CLEAR, base.text
    if b.active then
        bg, t = Kit.C["row.bgOn"], base.textActive
    elseif b.hovered then
        bg, t = Kit.C["row.bgHover"], base.textHover
    elseif b.item and b.item.kind == "raid" then
        t = Kit.C["text.title"] or t
    end
    b:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    b:SetBackdropBorderColor(0, 0, 0, 0)
    b.text:SetTextColor(t[1], t[2], t[3])
    b.glow:Hide()
end
function P.Items()
    local pin = ns.BoardView.Pin()
    local cur = pin and pin.id
    local out = { { kind = "home", text = ns.T("PLACE_HOME"), on = pin == nil } }
    for i = 1, #ns.raids do
        local raid = ns.raids[i]
        local isOpen = open[raid.id] and true or false
        out[#out + 1] = { kind = "raid", id = raid.id, text = ns.T(raid.name), open = isOpen }
        if isOpen then
            for j = 1, #raid.places do
                local def = raid.places[j]
                out[#out + 1] = { kind = "place", id = def.id, text = ns.T(def.name), on = cur == def.id }
            end
        end
    end
    return out
end
local function Pick(item)
    if item.kind == "raid" then
        open[item.id] = not open[item.id]
        P.Paint()
        return
    end
    P.Close()
    if item.kind == "home" then
        ns.BoardView.ResetView()
    else
        ns.BoardView.Pick(item.id)
    end
end
local function Acquire()
    used = used + 1
    local b = pool[used]
    if not b then
        b = Kit.Button(list)
        b.kitStyle = StyleRow
        b:SetHeight(ROW_H)
        b.text:ClearAllPoints()
        b.text:SetJustifyH("LEFT")
        b.fold = b:CreateTexture(nil, "OVERLAY")
        b.fold:SetWidth(FOLD)
        b.fold:SetHeight(FOLD)
        b.fold:SetPoint("LEFT", b, "LEFT", 5, 0)
        b.tipTitle = false
        b.onClick = function(self) Pick(self.item) end
        pool[used] = b
    end
    b:Show()
    return b
end
local function Build()
    catcher = CreateFrame("Frame", nil, ns.BoardView.Window())
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:EnableMouse(true)
    catcher:SetScript("OnMouseDown", function() P.Close() end)
    catcher:Hide()
    list = CreateFrame("Frame", "ManaCodeTacticsPlaces", catcher)
    list:SetFrameLevel(catcher:GetFrameLevel() + 10)
    list:SetClampedToScreen(true)
    list:EnableMouse(true)
    Kit.Backdrop(list, Kit.Theme().list)
    Kit.OnTheme(function() if list then Kit.Backdrop(list, Kit.Theme().list) end end)
end
function P.Paint()
    if not P.IsOpen() then return end
    used = 0
    local items = P.Items()
    local w = max(MIN_W, owner and owner:GetWidth() or 0)
    for i = 1, #items do
        local it = items[i]
        local b = Acquire()
        b.item = it
        b.text:ClearAllPoints()
        local left = it.kind == "place" and INDENT or (it.kind == "raid" and FOLD + 10 or 8)
        b.text:SetPoint("LEFT", b, "LEFT", left, 0)
        b:SetText(it.text)
        if it.kind == "raid" then
            b.fold:SetTexture(it.open and MINUS or PLUS)
            b.fold:Show()
        else
            b.fold:Hide()
        end
        b.active = it.on and true or false
        b.kitStyle(b)
        w = max(w, ceil(b.text:GetStringWidth() or 0) + left + 12)
    end
    for i = used + 1, #pool do pool[i]:Hide() end
    local y = PAD
    for i = 1, used do
        local b = pool[i]
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", list, "TOPLEFT", PAD, -y)
        y = y + ROW_H + ROW_GAP
    end
    list:SetWidth(w + PAD * 2)
    list:SetHeight(y - ROW_GAP + PAD)
end
function P.Open(anchor)
    if not list then Build() end
    owner = anchor
    list:ClearAllPoints()
    list:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    catcher:Show()
    owner:SetActive(true)
    P.Paint()
end
function P.Close()
    if catcher then catcher:Hide() end
    if owner then owner:SetActive(false) end
end
function P.IsOpen()
    return catcher ~= nil and catcher:IsShown()
end
function P.Rows()
    local out = {}
    for i = 1, used do out[i] = pool[i] end
    return out
end
function P.Button(parent)
    local b = Kit.Button(parent)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", b, "LEFT", 8, 0)
    b.text:SetPoint("RIGHT", b, "RIGHT", -(ARROW_W + 10), 0)
    b.text:SetJustifyH("LEFT")
    b.arrow = b:CreateTexture(nil, "OVERLAY")
    b.arrow:SetTexture(ARROW)
    b.arrow:SetTexCoord(ARROW_COORD[1], ARROW_COORD[2], ARROW_COORD[3], ARROW_COORD[4])
    b.arrow:SetWidth(ARROW_W)
    b.arrow:SetHeight(ARROW_H)
    b.arrow:SetPoint("RIGHT", b, "RIGHT", -7, 0)
    b.clickSfx = "open"
    b.onClick = function(self)
        if P.IsOpen() then P.Close() else P.Open(self) end
    end
    return b
end
function P.SetText(b, text, room)
    b:SetText(text)
    local w = ceil(b.text:GetStringWidth() or 0) + ARROW_W + 26
    b:SetWidth(max(60, min(w, room)))
    local body = ns.T("TIP_PLACE_BODY")
    if ns.Net.Leads() then body = body .. "\n" .. ns.T("TIP_PLACE_RL") end
    ns.UI.Tip(b, ns.T("TIP_PLACE"), { { text = body }, { key = ns.T("KEY_LMB"), text = ns.T("ACT_PICK") } })
end
