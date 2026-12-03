local _, ns = ...
local sqrt = math.sqrt
local ceil = math.ceil
local floor = math.floor
local max = math.max
local min = math.min
local ALPHA_EPS = 1e-4
local MAX_STEPS = 32
local ARC = 1.2
local MAX_DEPTH = 5
local G = {}
ns.Geom = G
local function Copy(pts)
    local out = {}
    for i = 1, #pts do out[i] = pts[i] end
    return out
end
G.Copy = Copy
local function SegDist2(px, py, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local len2 = dx * dx + dy * dy
    if len2 == 0 then
        dx, dy = px - ax, py - ay
        return dx * dx + dy * dy
    end
    local t = ((px - ax) * dx + (py - ay) * dy) / len2
    if t < 0 then t = 0 elseif t > 1 then t = 1 end
    local qx, qy = ax + t * dx - px, ay + t * dy - py
    return qx * qx + qy * qy
end
G.SegDist2 = SegDist2
function G.Simplify(pts, eps)
    local n = floor(#pts / 2)
    if n <= 2 then return Copy(pts) end
    local keep = { [1] = true, [n] = true }
    local stack = { 1, n }
    local eps2 = eps * eps
    while #stack > 0 do
        local b = stack[#stack]
        stack[#stack] = nil
        local a = stack[#stack]
        stack[#stack] = nil
        local ax, ay, bx, by = pts[2 * a - 1], pts[2 * a], pts[2 * b - 1], pts[2 * b]
        local best, idx = -1, nil
        for i = a + 1, b - 1 do
            local d = SegDist2(pts[2 * i - 1], pts[2 * i], ax, ay, bx, by)
            if d > best then best, idx = d, i end
        end
        if idx and best > eps2 then
            keep[idx] = true
            stack[#stack + 1] = a
            stack[#stack + 1] = idx
            stack[#stack + 1] = idx
            stack[#stack + 1] = b
        end
    end
    local out = {}
    for i = 1, n do
        if keep[i] then
            out[#out + 1] = pts[2 * i - 1]
            out[#out + 1] = pts[2 * i]
        end
    end
    return out
end
function G.SimplifyTo(pts, eps, maxN)
    local out = G.Simplify(pts, eps)
    while #out / 2 > maxN do
        eps = eps * 1.5
        out = G.Simplify(pts, eps)
    end
    return out
end
local function Knot(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return max(sqrt(sqrt(dx * dx + dy * dy)), ALPHA_EPS)
end
local function CatmullRom(x0, y0, x1, y1, x2, y2, x3, y3, u)
    local t1 = Knot(x0, y0, x1, y1)
    local t2 = t1 + Knot(x1, y1, x2, y2)
    local t3 = t2 + Knot(x2, y2, x3, y3)
    local t = t1 + u * (t2 - t1)
    local a1x = (t1 - t) / t1 * x0 + t / t1 * x1
    local a1y = (t1 - t) / t1 * y0 + t / t1 * y1
    local a2x = (t2 - t) / (t2 - t1) * x1 + (t - t1) / (t2 - t1) * x2
    local a2y = (t2 - t) / (t2 - t1) * y1 + (t - t1) / (t2 - t1) * y2
    local a3x = (t3 - t) / (t3 - t2) * x2 + (t - t2) / (t3 - t2) * x3
    local a3y = (t3 - t) / (t3 - t2) * y2 + (t - t2) / (t3 - t2) * y3
    local b1x = (t2 - t) / t2 * a1x + t / t2 * a2x
    local b1y = (t2 - t) / t2 * a1y + t / t2 * a2y
    local b2x = (t3 - t) / (t3 - t1) * a2x + (t - t1) / (t3 - t1) * a3x
    local b2y = (t3 - t) / (t3 - t1) * a2y + (t - t1) / (t3 - t1) * a3y
    return (t2 - t) / (t2 - t1) * b1x + (t - t1) / (t2 - t1) * b2x,
        (t2 - t) / (t2 - t1) * b1y + (t - t1) / (t2 - t1) * b2y
end
G.CatmullRom = CatmullRom
local function Fill(out, step, x0, y0, x1, y1, x2, y2, x3, y3, ua, ax, ay, ub, bx, by, depth)
    local dx, dy = bx - ax, by - ay
    if dx * dx + dy * dy <= step * step or depth >= MAX_DEPTH then return end
    local um = (ua + ub) / 2
    local mx, my = CatmullRom(x0, y0, x1, y1, x2, y2, x3, y3, um)
    Fill(out, step, x0, y0, x1, y1, x2, y2, x3, y3, ua, ax, ay, um, mx, my, depth + 1)
    out[#out + 1] = mx
    out[#out + 1] = my
    Fill(out, step, x0, y0, x1, y1, x2, y2, x3, y3, um, mx, my, ub, bx, by, depth + 1)
end
function G.Spline(pts, step)
    local n = floor(#pts / 2)
    if n < 3 then return Copy(pts) end
    local out = { pts[1], pts[2] }
    for i = 1, n - 1 do
        local x1, y1 = pts[2 * i - 1], pts[2 * i]
        local x2, y2 = pts[2 * i + 1], pts[2 * i + 2]
        local x0, y0, x3, y3
        if i > 1 then
            x0, y0 = pts[2 * i - 3], pts[2 * i - 2]
        else
            x0, y0 = 2 * x1 - x2, 2 * y1 - y2
        end
        if i + 2 <= n then
            x3, y3 = pts[2 * i + 3], pts[2 * i + 4]
        else
            x3, y3 = 2 * x2 - x1, 2 * y2 - y1
        end
        local dx, dy = x2 - x1, y2 - y1
        local len = sqrt(dx * dx + dy * dy)
        if len > 0 then
            local steps = min(MAX_STEPS, max(1, ceil(len * ARC / step)))
            local pu, px, py = 0, x1, y1
            for s = 1, steps do
                local u = s / steps
                local x, y
                if s == steps then
                    x, y = x2, y2
                else
                    x, y = CatmullRom(x0, y0, x1, y1, x2, y2, x3, y3, u)
                end
                Fill(out, step, x0, y0, x1, y1, x2, y2, x3, y3, pu, px, py, u, x, y, 0)
                out[#out + 1] = x
                out[#out + 1] = y
                pu, px, py = u, x, y
            end
        end
    end
    return out
end
function G.PathDist2(pts, px, py)
    local n = floor(#pts / 2)
    if n == 0 then return math.huge end
    if n == 1 then
        local dx, dy = pts[1] - px, pts[2] - py
        return dx * dx + dy * dy
    end
    local best = math.huge
    for i = 1, n - 1 do
        local d = SegDist2(px, py, pts[2 * i - 1], pts[2 * i], pts[2 * i + 1], pts[2 * i + 2])
        if d < best then best = d end
    end
    return best
end
