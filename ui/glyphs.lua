local _, ns = ...
local cos = math.cos
local pi = math.pi
local sin = math.sin
local Gl = {}
ns.Glyphs = Gl
local WIDTH_GLYPH = { 1.2, 2.4, 4 }
local function Turn(ink, sx, c)
    local pts = {}
    for i = 0, 8 do
        local a = i / 8 * pi
        pts[#pts + 1] = sx * (1 + 5.5 * cos(a))
        pts[#pts + 1] = 1 - 5.5 * sin(a)
    end
    ink:Path(pts, 2, c)
    ink:Path({ sx * -7.5, 0.5, sx * -4.5, 3.5, sx * -1.5, 0.5 }, 2, c)
end
function Gl.Tool(ink, glyph, size, c)
    ink:Begin(size / 2, size / 2)
    local w = tonumber(string.match(glyph, "^w(%d)$"))
    if w then
        ink:Seg(-6, 5, 6, -5, WIDTH_GLYPH[w] or WIDTH_GLYPH[2], c)
    elseif glyph == "curve" then
        ink:Path(ns.Geom.Spline({ -7, 5, -3, -5, 3, 5, 7, -5 }, 1.5), 2.5, c)
    elseif glyph == "line" then
        local pts = { -7, 5, -2, -5, 2, 4, 7, -5 }
        ink:Path(pts, 2.5, c)
        for i = 1, #pts - 1, 2 do ink:Dot(pts[i], pts[i + 1], 5, c) end
    elseif glyph == "circle" then
        local pts = {}
        for i = 0, 20 do
            local a = i / 20 * 2 * pi
            pts[#pts + 1] = 6.5 * cos(a)
            pts[#pts + 1] = 6.5 * sin(a)
        end
        ink:Dot(0, 0, 13, c, 0.25)
        ink:Path(pts, 2, c)
    elseif glyph == "arrow" then
        ink:Seg(-6, 6, 6, -6, 2.2, c)
        ink:Path({ -0.5, -6.5, 6, -6, 6.5, 0.5 }, 2.2, c)
    elseif glyph == "undo" then
        Turn(ink, 1, c)
    elseif glyph == "redo" then
        Turn(ink, -1, c)
    else
        ink:Dot(0, 0, 16, c, 0.45)
        ink:Dot(0, 0, 10, ns.THEME.void)
        ink:Dot(0, 0, 5, c)
    end
    ink:End()
end
function Gl.ToolButton(parent, glyph, name)
    local Kit = ns.Kit
    local b = Kit.ToolButton(parent, name, nil)
    b.ink = ns.Ink.New(b, "OVERLAY", 64)
    b.tacGlyph = glyph
    local style = b.kitStyle
    b.kitStyle = function(self)
        style(self)
        local token = self.btnDisabled and "button.textOff" or ((self.active or self.hovered) and "text.title" or "button.text")
        local c = Kit.GameColor(token)
        local key = token .. Kit.Key() .. self.tacGlyph
        if self.glyphTone ~= key then
            self.glyphTone = key
            Gl.Tool(self.ink, self.tacGlyph, self:GetHeight(), c)
        end
    end
    b.kitStyle(b)
    return b
end
