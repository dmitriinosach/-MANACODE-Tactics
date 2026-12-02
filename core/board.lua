local _, ns = ...
local format = string.format
local B = { MAX_STROKES = 200, MAX_MARKS = 60 }
ns.Board = B
local boards = {}
local nextN = 0
function B.Bind(saved, n)
    boards = saved or {}
    nextN = n or 0
end
function B.Key(area, fl)
    return format("%s:%d", area, fl)
end
function B.Get(key)
    local b = boards[key]
    if not b then
        b = { strokes = {} }
        boards[key] = b
    end
    return b
end
function B.Strokes(key)
    local b = boards[key]
    return b and b.strokes or {}
end
function B.NextN()
    nextN = nextN % 4095 + 1
    return nextN
end
function B.LastN()
    return nextN
end
function B.Add(key, s)
    if not s.pts or #s.pts < 4 then return false end
    local list = B.Get(key).strokes
    for i = 1, #list do
        if list[i].who == s.who and list[i].n == s.n then
            list[i] = s
            return true
        end
    end
    list[#list + 1] = s
    while #list > B.MAX_STROKES do table.remove(list, 1) end
    return true
end
function B.Erase(key, who, n)
    local list = B.Strokes(key)
    for i = #list, 1, -1 do
        if list[i].who == who and list[i].n == n then
            table.remove(list, i)
            return true
        end
    end
    local marks = B.Marks(key)
    for i = #marks, 1, -1 do
        if marks[i].who == who and marks[i].n == n then
            table.remove(marks, i)
            return true
        end
    end
    return false
end
function B.LastOf(key, who)
    local list = B.Strokes(key)
    for i = #list, 1, -1 do
        if list[i].who == who then return list[i] end
    end
    return nil
end
function B.Clear(key)
    local b = boards[key]
    if b then
        b.strokes = {}
        b.marks = {}
    end
end
function B.Marks(key)
    local b = boards[key]
    return b and b.marks or {}
end
function B.AddMark(key, m)
    local b = B.Get(key)
    b.marks = b.marks or {}
    for i = 1, #b.marks do
        if b.marks[i].who == m.who and b.marks[i].n == m.n then
            b.marks[i] = m
            return
        end
    end
    b.marks[#b.marks + 1] = m
    while #b.marks > B.MAX_MARKS do table.remove(b.marks, 1) end
end
function B.EraseMark(key, m)
    local list = B.Marks(key)
    for i = #list, 1, -1 do
        if list[i] == m then
            table.remove(list, i)
            return true
        end
    end
    return false
end
function B.OwnOf(key, who)
    local s, m = {}, {}
    local list = B.Strokes(key)
    for i = 1, #list do
        if list[i].who == who then s[#s + 1] = list[i] end
    end
    local marks = B.Marks(key)
    for i = 1, #marks do
        if marks[i].who == who then m[#m + 1] = marks[i] end
    end
    return s, m
end
local function Age(n)
    return (nextN - n) % 4095
end
function B.LastAny(key, who)
    local s = B.LastOf(key, who)
    local list = B.Marks(key)
    local m
    for i = #list, 1, -1 do
        if list[i].who == who then
            m = list[i]
            break
        end
    end
    if s and (not m or Age(s.n) < Age(m.n)) then return s, "stroke" end
    if m then return m, "mark" end
    return nil, nil
end
function B.DropOthers(me)
    local dropped = 0
    for key, b in pairs(boards) do
        if not key:find("^R:") then
            for _, list in ipairs({ b.strokes or {}, b.marks or {} }) do
                for i = #list, 1, -1 do
                    if list[i].who ~= me then
                        table.remove(list, i)
                        dropped = dropped + 1
                    end
                end
            end
        end
    end
    return dropped
end
function B.Hit(key, x, y, dist, step)
    local list = B.Strokes(key)
    local d2 = dist * dist
    for i = #list, 1, -1 do
        local s = list[i]
        if s.kind == "O" then
            local p = s.pts
            local r = math.sqrt((p[3] - p[1]) ^ 2 + (p[4] - p[2]) ^ 2)
            local d = math.sqrt((x - p[1]) ^ 2 + (y - p[2]) ^ 2)
            if math.abs(d - r) <= dist then return s end
        else
            local path = s.kind == "C" and ns.Geom.Spline(s.pts, step) or s.pts
            if ns.Geom.PathDist2(path, x, y) <= d2 then return s end
        end
    end
    return nil
end
local R = { all = false }
ns.Rights = R
function R.RankOf(name)
    local n = GetNumRaidMembers()
    for i = 1, n do
        local who, rank = GetRaidRosterInfo(i)
        if who == name then return rank or 0 end
    end
    return -1
end
function R.Group()
    if GetNumRaidMembers() > 0 then return "raid" end
    if GetNumPartyMembers() > 0 then return "party" end
    return "solo"
end
function R.CanDraw(name)
    if R.Group() ~= "raid" then return true end
    if R.all then return true end
    return R.RankOf(name) >= 1
end
function R.Shows(name)
    if R.Group() ~= "raid" or R.all then return true end
    return R.RankOf(name) >= 1
end
function B.Shown(key, it)
    if key:sub(1, 2) == "M:" then return true end
    return R.Shows(it.who)
end
function R.CanOpen(name)
    return R.Group() == "raid" and R.RankOf(name) == 2
end
