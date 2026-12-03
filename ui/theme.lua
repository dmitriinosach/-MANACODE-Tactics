local ADDON, ns = ...
local ART = "Interface\\AddOns\\" .. ADDON .. "\\art\\"
ns.ART = ART
ns.LAYER = {
    window = "MEDIUM",
    minimap = "MEDIUM",
}
ns.THEME = {
    void = { 0.015, 0.02, 0.025, 1 },
    ping = { 1, 0.85, 0.2, 1 },
    me = { 1, 1, 1, 1 },
    ink = {
        { 1, 0.82, 0.1, 1 },
        { 1, 0.27, 0.22, 1 },
        { 0.33, 0.9, 0.38, 1 },
        { 0.35, 0.68, 1, 1 },
        { 0.95, 0.95, 0.95, 1 },
    },
}
function ns.Tint(tex, c)
    tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
end
function ns.TextColor(fs, c)
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end
