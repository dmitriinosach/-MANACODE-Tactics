local _, ns = ...
local U = {}
ns.UI = U
function U.Tip(f, title, lines)
    local desc, bad, feet
    for i = 1, lines and #lines or 0 do
        local l = lines[i]
        if l.key then
            feet = feet or {}
            feet[#feet + 1] = { kind = "foot", key = l.key, left = l.text }
        elseif l.tone == "bad" then
            bad = l.text
        elseif not desc then
            desc = l.text
        end
    end
    if bad then
        f.tip, f.tipTone, f.tipDim = bad, "text.bad", desc
    else
        f.tip, f.tipTone, f.tipDim = desc, nil, nil
    end
    f.tipTitle, f.tipFoot = title, feet
end
function U.Off(b, off)
    off = off and true or nil
    if b.btnDisabled == off then return end
    b.btnDisabled = off
    b.pressed = nil
    b.kitStyle(b)
end
function U.TextWidth(b)
    local w = b.text and b.text:GetStringWidth() or 0
    return math.max(70, math.ceil(w) + 24)
end
function U.Hover(f)
    f:SetScript("OnEnter", function(self)
        if self.tipFn then self.tipFn(self) end
        ns.Kit.TipShow(self)
    end)
    f:SetScript("OnLeave", function() ns.Kit.TipHide() end)
end
function U.Swatch(parent, size, c, onClick)
    local s = CreateFrame("Button", nil, parent)
    s:SetWidth(size)
    s:SetHeight(size)
    s:SetHitRectInsets(-3, -3, -3, -3)
    s.ring = s:CreateTexture(nil, "BORDER")
    s.ring:SetPoint("CENTER", s, "CENTER", 0, 0)
    s.ring:SetWidth(size + 6)
    s.ring:SetHeight(size + 6)
    s.ring:SetTexture(ns.ART .. "ring128")
    s.fill = s:CreateTexture(nil, "ARTWORK")
    s.fill:SetAllPoints(s)
    s.fill:SetTexture(ns.ART .. "disc128")
    ns.Tint(s.fill, c)
    s:SetScript("OnClick", onClick)
    U.Tip(s, ns.T("COLOR"), nil)
    U.Hover(s)
    return s
end
function U.SwatchState(s, on, off)
    local key = (on and "1" or "0") .. (off and "1" or "0") .. ns.Kit.Key()
    if s.state == key then return end
    s.state = key
    s.fill:SetAlpha(off and 0.3 or 1)
    if on then
        ns.Kit.Tint(s.ring, "text.title")
        s.ring:Show()
    else
        s.ring:Hide()
    end
end
