local _, ns = ...
local byte = string.byte
local floor = math.floor
local format = string.format
local gsub = string.gsub
local match = string.match
local sub = string.sub
local concat = table.concat
local ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local Q = 4095
local MAX_LEN = 250
local MAX_AREA = 40
local MAX_FLOOR = 30
local MAX_WHO = 48
local W = { PREFIX = "MCTac", MAX_POINTS = 50, Q = Q, WIDTHS = 3, WIDTH = 2 }
ns.Wire = W
local VAL = {}
for i = 1, #ABC do VAL[byte(ABC, i)] = i - 1 end
local function Pair(v)
    local hi, lo = floor(v / 64), v % 64
    return sub(ABC, hi + 1, hi + 1) .. sub(ABC, lo + 1, lo + 1)
end
local function Unpair(s, i)
    local hi, lo = VAL[byte(s, i)], VAL[byte(s, i + 1)]
    if not hi or not lo then return nil end
    return hi * 64 + lo
end
local function Quant(v, size)
    local q = floor(v / size * Q + 0.5)
    if q < 0 then return 0 end
    if q > Q then return Q end
    return q
end
function W.Num(v)
    if v < 0 then v = 0 elseif v > Q then v = Q end
    return Pair(floor(v))
end
function W.UnNum(s)
    if #s ~= 2 then return nil end
    return Unpair(s, 1)
end
function W.Points(pts)
    local out = {}
    for i = 1, #pts - 1, 2 do
        out[#out + 1] = Pair(Quant(pts[i], ns.CANVAS_W)) .. Pair(Quant(pts[i + 1], ns.CANVAS_H))
    end
    return concat(out)
end
function W.UnPoints(s)
    if #s == 0 or #s % 4 ~= 0 then return nil end
    local out = {}
    for i = 1, #s, 4 do
        local qx, qy = Unpair(s, i), Unpair(s, i + 2)
        if not qx or not qy then return nil end
        out[#out + 1] = qx / Q * ns.CANVAS_W
        out[#out + 1] = qy / Q * ns.CANVAS_H
    end
    return out
end
function W.Round(pts)
    return W.UnPoints(W.Points(pts)) or {}
end
function W.Clean(s)
    return (gsub(gsub(s, "|", ""), "%c", ""))
end
W.KINDS = { C = true, L = true, O = true, A = true }
local TWO = { O = true, A = true }
function W.Stroke(area, fl, n, kind, color, pts, w, who)
    local tw = (w and w ~= W.WIDTH) and tostring(w) or ""
    local msg = format("S;%s;%d;%s;%s%d%s;%s%s", area, fl, W.Num(n), kind, color, tw, W.Points(pts),
        who and (";" .. who) or "")
    if #msg > MAX_LEN then return nil end
    return msg
end
function W.Ping(area, fl, x, y)
    return format("P;%s;%d;%s", area, fl, W.Points({ x, y }))
end
function W.Erase(area, fl, n, who)
    return format("E;%s;%d;%s;%s", area, fl, W.Num(n), who)
end
function W.Clear(area, fl)
    return format("X;%s;%d", area, fl)
end
function W.Mark(area, fl, n, icon, x, y, who)
    return format("M;%s;%d;%s;%s;%s%s", area, fl, W.Num(n), icon, W.Points({ x, y }), who and (";" .. who) or "")
end
function W.Query(area, fl)
    return format("Q;%s;%d", area, fl)
end
function W.View(area, fl, x, y, half, id)
    if not area then return "V;0" end
    if id and not match(id, "^%w+$") then id = nil end
    return format("V;%s;%d;%s%s;%s", area, fl, W.Points({ x, y }), W.Num(half), id or "")
end
function W.Rights(all)
    return all and "A;1" or "A;0"
end
local function Who(who)
    if who == "" or #who > MAX_WHO then return nil end
    return who
end
function W.Parse(raw)
    if type(raw) ~= "string" or #raw > 255 then return nil end
    local s = W.Clean(raw)
    local op = sub(s, 1, 1)
    if op == "A" then
        local v = match(s, "^A;([01])$")
        if not v then return nil end
        return { op = "A", all = v == "1" }
    end
    if s == "V;0" then return { op = "V" } end
    local area, fl, rest = match(s, "^%a;(%a%w*);(%d+);?(.*)$")
    if not area or #area > MAX_AREA or tonumber(fl) > MAX_FLOOR then return nil end
    local m = { op = op, area = area, floor = tonumber(fl) }
    if op == "S" then
        local n, kind, color, w, pts, who = match(rest, "^(..);(%u)(%d)([1-3]?);([^;]+);?([^;]*)$")
        if not n or not W.KINDS[kind] then return nil end
        m.n, m.kind, m.color, m.pts = W.UnNum(n), kind, tonumber(color), W.UnPoints(pts)
        m.w = tonumber(w) or W.WIDTH
        if who ~= "" then
            m.author = Who(who)
            if not m.author then return nil end
        end
        if not m.n or not m.pts or #m.pts < 4 then return nil end
        if TWO[kind] and #m.pts ~= 4 then return nil end
        return m
    elseif op == "P" then
        m.pts = W.UnPoints(rest)
        if not m.pts or #m.pts ~= 2 then return nil end
        return m
    elseif op == "E" then
        local n, who = match(rest, "^(..);([^;]+)$")
        if not n then return nil end
        m.n, m.who = W.UnNum(n), who
        if not m.n then return nil end
        return m
    elseif op == "M" then
        local n, icon, pt, who = match(rest, "^(..);(%a+);(....);?([^;]*)$")
        if not n then return nil end
        m.n, m.icon, m.pts = W.UnNum(n), icon, W.UnPoints(pt)
        if not m.n or not m.pts then return nil end
        if who ~= "" then
            m.author = Who(who)
            if not m.author then return nil end
        end
        return m
    elseif op == "V" then
        local pt, half, id = match(rest, "^(....)(..);(%w*)$")
        if not pt then return nil end
        m.pts, m.half, m.id = W.UnPoints(pt), W.UnNum(half), id ~= "" and id or nil
        if not m.pts or not m.half or m.half < 1 then return nil end
        return m
    elseif op == "Q" then
        if rest ~= "" then return nil end
        return m
    elseif op == "X" then
        if rest ~= "" then return nil end
        return m
    end
    return nil
end
