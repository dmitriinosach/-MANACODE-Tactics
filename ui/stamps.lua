local _, ns = ...
local floor = math.floor
local max = math.max
local GAP = 4
local Grid = {}
Grid.__index = Grid
ns.StampGrid = Grid
function ns.StampPaint(tex, id)
    local file = ns.StampTexture(id)
    if tex.tacFile == file then return end
    ns.Kit.RoundPic(tex, file)
    tex:SetVertexColor(1, 1, 1, 1)
    tex.tacFile = file
end
function Grid.New(parent, size, cols, onPick)
    return setmetatable({ parent = parent, size = size, cols = cols, btns = {}, onPick = onPick }, Grid)
end
function Grid:Fill(ids, selected, x0, y0)
    local rows = 0
    local s = self.size
    for i = 1, max(#ids, #self.btns) do
        local id = ids[i]
        local b = self.btns[i]
        if id then
            if not b then
                b = ns.Kit.ToolButton(self.parent, nil, nil)
                b:SetWidth(s)
                b:SetHeight(s)
                b.face = b:CreateTexture(nil, "OVERLAY")
                b.face:SetPoint("CENTER", b, "CENTER", 0, 0)
                b.face:SetWidth(s - 6)
                b.face:SetHeight(s - 6)
                b.onClick = function(btn) self.onPick(btn.stampId) end
                self.btns[i] = b
            end
            if b.stampId ~= id then
                b.stampId = id
                ns.UI.Tip(b, ns.StampName(id), nil)
            end
            ns.StampPaint(b.face, id)
            local row, col = floor((i - 1) / self.cols), (i - 1) % self.cols
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", self.parent, "TOPLEFT", x0 + col * (s + GAP), y0 - row * (s + GAP))
            if b.active ~= (selected == id) then b:SetActive(selected == id) end
            if not b:IsShown() then b:Show() end
            rows = row + 1
        elseif b and b:IsShown() then
            b:Hide()
        end
    end
    return rows
end
function Grid:Width()
    return self.cols * (self.size + GAP) - GAP
end
function Grid:Height(rows)
    if rows <= 0 then return 0 end
    return rows * (self.size + GAP) - GAP
end
