local _, ns = ...
local cos = math.cos
local floor = math.floor
local max = math.max
local min = math.min
local pi = math.pi
local sin = math.sin
local sqrt = math.sqrt
local MAX_PX = 4000
local Ink = {}
Ink.__index = Ink
ns.Ink = Ink
function Ink.New(frame, layer, cap)
    return setmetatable({ frame = frame, layer = layer or "ARTWORK", segs = {}, dots = {}, fills = {}, nSeg = 0, nDot = 0, nFill = 0,
        hw = 0, hh = 0, cap = cap or 3000, over = 0 }, Ink)
end
local function Inverse(ox, oy, ux, uy, vx, vy, x, y)
    local det = ux * vy - uy * vx
    if det == 0 then return 0, 0 end
    local dx, dy = x - ox, y - oy
    return (dx * vy - dy * vx) / det, (ux * dy - uy * dx) / det
end
function Ink:Affine(tex, ox, oy, ux, uy, vx, vy)
    local hw, hh = self.hw, self.hh
    local l = min(ox, ox + ux, ox + vx, ox + ux + vx)
    local r = max(ox, ox + ux, ox + vx, ox + ux + vx)
    local t = min(oy, oy + uy, oy + vy, oy + uy + vy)
    local b = max(oy, oy + uy, oy + vy, oy + uy + vy)
    if r - l > MAX_PX or b - t > MAX_PX then return false end
    l, t, r, b = max(l, -hw), max(t, -hh), min(r, hw), min(b, hh)
    if r - l < 1 or b - t < 1 then return false end
    local ulx, uly = Inverse(ox, oy, ux, uy, vx, vy, l, t)
    local llx, lly = Inverse(ox, oy, ux, uy, vx, vy, l, b)
    local urx, ury = Inverse(ox, oy, ux, uy, vx, vy, r, t)
    local lrx, lry = Inverse(ox, oy, ux, uy, vx, vy, r, b)
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", self.frame, "CENTER", l, -t)
    tex:SetWidth(r - l)
    tex:SetHeight(b - t)
    tex:SetTexCoord(ulx, uly, llx, lly, urx, ury, lrx, lry)
    tex:Show()
    return true
end
function Ink:Begin(hw, hh)
    self.hw, self.hh = hw, hh
    self.nSeg, self.nDot, self.nFill, self.over = 0, 0, 0, 0
end
function Ink:Take(list, n, file)
    if n > self.cap then
        self.over = self.over + 1
        return nil
    end
    local tex = list[n]
    if not tex then
        tex = self.frame:CreateTexture(nil, self.layer)
        tex:SetTexture(file)
        tex:Hide()
        list[n] = tex
    end
    return tex
end
function Ink:Seg(ax, ay, bx, by, w, c, alpha)
    local dx, dy = bx - ax, by - ay
    local d = sqrt(dx * dx + dy * dy)
    if d < 0.5 then return end
    local ux, uy = dx / d, dy / d
    local ext = w * 0.35
    ax, ay, bx, by = ax - ux * ext, ay - uy * ext, bx + ux * ext, by + uy * ext
    local nx, ny = -uy * w * 2, ux * w * 2
    local tex = self:Take(self.segs, self.nSeg + 1, ns.ART .. "line")
    if not tex then return end
    if self:Affine(tex, ax - nx / 2, ay - ny / 2, bx - ax, by - ay, nx, ny) then
        self.nSeg = self.nSeg + 1
        tex:SetVertexColor(c[1], c[2], c[3], (c[4] or 1) * (alpha or 1))
    end
end
function Ink:Path(pts, w, c, alpha)
    for i = 1, #pts - 3, 2 do
        self:Seg(pts[i], pts[i + 1], pts[i + 2], pts[i + 3], w, c, alpha)
    end
end
function Ink:Dot(x, y, size, c, alpha)
    local h = size / 2
    if x + h < -self.hw or x - h > self.hw or y + h < -self.hh or y - h > self.hh then return end
    local tex = self:Take(self.dots, self.nDot + 1, ns.ART .. "disc128")
    if not tex then return end
    self.nDot = self.nDot + 1
    tex:ClearAllPoints()
    tex:SetPoint("CENTER", self.frame, "CENTER", x, -y)
    tex:SetWidth(size)
    tex:SetHeight(size)
    tex:SetVertexColor(c[1], c[2], c[3], (c[4] or 1) * (alpha or 1))
    tex:Show()
end
function Ink:Fill(x, y, size, c, alpha)
    local tex = self:Take(self.fills, self.nFill + 1, ns.ART .. "disc128")
    if not tex then return end
    local h = size / 2
    if self:Affine(tex, x - h, y - h, size, 0, 0, size) then
        self.nFill = self.nFill + 1
        tex:SetVertexColor(c[1], c[2], c[3], (c[4] or 1) * (alpha or 1))
    end
end
function Ink:Spot(x, y, ux, uy, vx, vy, c, alpha)
    local tex = self:Take(self.fills, self.nFill + 1, ns.ART .. "disc128")
    if not tex then return end
    if self:Affine(tex, x - ux - vx, y - uy - vy, 2 * ux, 2 * uy, 2 * vx, 2 * vy) then
        self.nFill = self.nFill + 1
        tex:SetVertexColor(c[1], c[2], c[3], (c[4] or 1) * (alpha or 1))
    end
end
function Ink:Ring(x, y, r, w, c, alpha, step)
    if r < 1 then return end
    local n = max(24, min(96, floor(2 * pi * r / (step or 6))))
    local ax, ay = x + r, y
    for i = 1, n do
        local a = i / n * 2 * pi
        local bx, by = x + r * cos(a), y + r * sin(a)
        self:Seg(ax, ay, bx, by, w, c, alpha)
        ax, ay = bx, by
    end
end
function Ink:Arrow(ax, ay, bx, by, w, c, alpha)
    local dx, dy = bx - ax, by - ay
    local d = sqrt(dx * dx + dy * dy)
    if d < 1 then return end
    self:Seg(ax, ay, bx, by, w, c, alpha)
    local hl = min(9 + w * 2, d * 0.45)
    local ux, uy = dx / d, dy / d
    for side = -1, 1, 2 do
        local wx = -ux * 0.866 + side * uy * 0.5
        local wy = -uy * 0.866 - side * ux * 0.5
        self:Seg(bx, by, bx + wx * hl, by + wy * hl, w, c, alpha)
    end
    self:Dot(bx, by, w * 1.4, c, alpha)
end
function Ink:End()
    for i = self.nSeg + 1, self.shownSeg or 0 do self.segs[i]:Hide() end
    for i = self.nDot + 1, self.shownDot or 0 do self.dots[i]:Hide() end
    for i = self.nFill + 1, self.shownFill or 0 do self.fills[i]:Hide() end
    self.shownSeg, self.shownDot, self.shownFill = self.nSeg, self.nDot, self.nFill
end
function Ink:Count()
    return #self.segs + #self.dots + #self.fills
end
local Labels = {}
Labels.__index = Labels
ns.Labels = Labels
function Labels.New(frame, font)
    return setmetatable({ frame = frame, font = font or "GameFontHighlightSmall", list = {}, n = 0, shown = 0,
        hw = 0, hh = 0 }, Labels)
end
function Labels:Begin(hw, hh)
    self.n, self.hw, self.hh = 0, hw, hh
end
function Labels:Put(x, y, text, c)
    if x < -self.hw or x > self.hw or y < -self.hh or y > self.hh then return end
    self.n = self.n + 1
    local fs = self.list[self.n]
    if not fs then
        fs = self.frame:CreateFontString(nil, "OVERLAY", self.font)
        self.list[self.n] = fs
    end
    if fs.tacText ~= text then
        fs:SetText(text)
        fs.tacText = text
    end
    local px, py = floor(x + 0.5), floor(y + 0.5)
    if fs.tacX ~= px or fs.tacY ~= py then
        fs:ClearAllPoints()
        fs:SetPoint("BOTTOM", self.frame, "CENTER", px, -py)
        fs.tacX, fs.tacY = px, py
    end
    if fs.tacC ~= c then
        ns.TextColor(fs, c)
        fs.tacC = c
    end
    if not fs:IsShown() then fs:Show() end
end
function Labels:End()
    for i = self.n + 1, self.shown do self.list[i]:Hide() end
    self.shown = self.n
end
