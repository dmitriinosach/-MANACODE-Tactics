local _, ns = ...
local GAP = 6
local PAD = 5
local IN = 6
local KEY_ROLE = { face = "tip.key", side = "tip.keySide", text = "tip.keyText" }
local H = {}
ns.MapHint = H
local frame, keys
local labels = {}
local shownKey
local function KeyColor(role)
    return ns.Kit.RGB(KEY_ROLE[role])
end
function H.Build(map, level)
    frame = CreateFrame("Frame", nil, map)
    frame:SetPoint("BOTTOMLEFT", map, "BOTTOMLEFT", PAD, PAD)
    frame:SetWidth(10)
    frame:SetHeight(10)
    frame:SetFrameLevel(level)
    ns.Kit.Skin(frame, "tip")
    frame:Hide()
    keys = ns.Keycap.New(frame, { color = KeyColor, backdrop = function() return ns.Kit.Theme().button.backdropRound end })
end
function H.Lines(on3d)
    if on3d then
        return { { ns.T("KEY_ALT_LMB"), ns.T("HINT_TURN") }, { ns.T("KEY_RMB"), ns.T("HINT_PAN") } }
    end
    return { { ns.T("KEY_ALT_LMB"), ns.T("HINT_PAN") }, { ns.T("KEY_RMB"), ns.T("HINT_PAN") } }
end
function H.Show(on3d)
    if not frame then return end
    local key = on3d and "3d" or "flat"
    if key ~= shownKey then
        shownKey = key
        local lines = H.Lines(on3d)
        local x, h = IN, 0
        for i = 1, #lines do
            local k = keys:Draw(i, lines[i][1])
            k.box:ClearAllPoints()
            k.box:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", x, IN)
            local fs = labels[i]
            if not fs then
                fs = ns.Kit.Str(frame, "GameFontHighlightSmall")
                ns.Kit.Halo(fs)
                labels[i] = fs
            end
            fs:SetText(lines[i][2])
            fs:ClearAllPoints()
            fs:SetPoint("LEFT", k.box, "RIGHT", keys.gap / 2, 1)
            fs:Show()
            x = x + k.w + keys.gap / 2 + (fs:GetStringWidth() or 0) + GAP * 2
            if k.h > h then h = k.h end
        end
        keys:HideFrom(#lines + 1)
        for i = #lines + 1, #labels do labels[i]:Hide() end
        frame:SetWidth(x - GAP * 2 + IN)
        frame:SetHeight(h + IN * 2)
    end
    if not frame:IsShown() then frame:Show() end
end
function H.Hide()
    if frame and frame:IsShown() then frame:Hide() end
end
function H.IsShown()
    return frame ~= nil and frame:IsShown()
end
function H.Labels()
    return labels
end
