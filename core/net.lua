local _, ns = ...
local Wire, Board, Rights = ns.Wire, ns.Board, ns.Rights
local CPS = 800
local BURST = 1000
local OVERHEAD = 30
local PUMP_EVERY = 0.05
local PING_GAP = 0.5
local PEND_MAX = 300
local PEND_LIFE = 30
local N = { sent = 0, got = 0, dropped = 0 }
ns.Net = N
local queue = {}
local budget, pumpAt = BURST, nil
local redo = {}
local REDO_MAX = 50
local function Forget(key)
    redo[key] = nil
end
local function Channel()
    local g = Rights.Group()
    if g == "raid" then return "RAID" end
    if g == "party" then return "PARTY" end
    return nil
end
N.Channel = Channel
local function Pump()
    local now = GetTime()
    budget = math.min(BURST, budget + (now - (pumpAt or now)) * CPS)
    pumpAt = now
    local ch = Channel()
    while ch and queue[1] and budget >= #queue[1] + OVERHEAD do
        local msg = table.remove(queue, 1)
        SendAddonMessage(Wire.PREFIX, msg, ch)
        budget = budget - #msg - OVERHEAD
        N.sent = N.sent + 1
    end
    if #queue == 0 or not ch then
        for i = #queue, 1, -1 do queue[i] = nil end
        ns.Ticker.Off("net")
    end
end
function N.Send(msg, urgent)
    if not msg or not Channel() then return end
    if urgent then
        for i = #queue, 1, -1 do
            if queue[i]:sub(1, 2) == "P;" then table.remove(queue, i) end
        end
        table.insert(queue, 1, msg)
    else
        queue[#queue + 1] = msg
    end
    if not ns.Ticker.Has("net") then ns.Ticker.On("net", PUMP_EVERY, Pump) end
end
function N.Queued()
    return #queue
end
N.onChange = nil
local function Changed(key, what, a, b)
    if N.onChange then N.onChange(key, what, a, b) end
end
N.Changed = Changed
local pend = {}
local pingAt = {}
local function Apply(key, m, sender)
    local who = m.author or sender
    if m.op == "S" then
        Board.Add(key, { who = who, n = m.n, kind = m.kind, color = m.color, w = m.w, pts = m.pts })
        Changed(key, "stroke")
    else
        Board.AddMark(key, { who = who, n = m.n, icon = m.icon, x = m.pts[1], y = m.pts[2] })
        Changed(key, "mark")
    end
end
local function FlushPend()
    local now = GetTime()
    local list = pend
    pend = {}
    for i = 1, #list do
        local p = list[i]
        if now - p.t <= PEND_LIFE and Rights.CanDraw(p.sender) then Apply(p.key, p.m, p.sender) end
    end
end
local function Receive(prefix, raw, channel, sender)
    if prefix ~= Wire.PREFIX or not sender or sender == UnitName("player") then return end
    local m = Wire.Parse(raw)
    if not m or (m.op == "M" and not ns.stampDefs[m.icon]) then
        N.dropped = N.dropped + 1
        return
    end
    N.got = N.got + 1
    if m.op == "A" then
        if Rights.RankOf(sender) == 2 then
            Rights.all = m.all
            if m.all then FlushPend() else pend = {} end
            Changed("", "rights")
        end
        return
    end
    if m.op == "V" then
        if Rights.RankOf(sender) == 2 then
            Changed(m.area and Board.Key(m.area, m.floor) or "", "view", m)
        end
        return
    end
    local key = Board.Key(m.area, m.floor)
    if m.op == "P" then
        local now = GetTime()
        if pingAt[sender] and now - pingAt[sender] < PING_GAP then
            N.dropped = N.dropped + 1
            return
        end
        pingAt[sender] = now
        Changed(key, "ping", sender, m.pts)
        return
    end
    if m.op == "Q" then
        N.Answer(key)
        return
    end
    if not Rights.CanDraw(sender) then
        N.dropped = N.dropped + 1
        if (m.op == "S" or m.op == "M") and Rights.RankOf(sender) >= 0 then
            pend[#pend + 1] = { t = GetTime(), key = key, m = m, sender = sender }
            if #pend > PEND_MAX then table.remove(pend, 1) end
        end
        return
    end
    if m.op == "S" or m.op == "M" then
        Apply(key, m, sender)
    elseif m.op == "E" then
        if Board.Erase(key, m.who, m.n) then Changed(key, "erase") end
    elseif m.op == "X" then
        Board.Clear(key)
        Forget(key)
        Changed(key, "clear")
    end
end
function N.OnAddon(prefix, raw, channel, sender)
    N.remote = true
    local ok, err = pcall(Receive, prefix, raw, channel, sender)
    N.remote = false
    if not ok then error(err, 0) end
end
local function Split(key)
    local mine = key:sub(1, 2) == "M:"
    local area, fl = string.match(mine and key:sub(3) or key, "^(%a%w*):(%d+)$")
    return area, tonumber(fl), mine
end
N.Split = Split
function N.Mine(key)
    return "M:" .. key
end
local function StrokeMsg(area, fl, s)
    return Wire.Stroke(area, fl, s.n, s.kind, s.color, s.pts, s.w)
end
function N.Draw(key, kind, color, raw, w)
    local area, fl, mine = Split(key)
    if not area or not Wire.KINDS[kind] then return nil end
    if #raw / 2 > Wire.MAX_POINTS then raw = ns.Geom.SimplifyTo(raw, 0.5, Wire.MAX_POINTS) end
    local pts = Wire.Round(raw)
    if w and (w < 1 or w > Wire.WIDTHS) then w = nil end
    local s = { who = UnitName("player"), n = Board.NextN(), kind = kind, color = color, w = w or Wire.WIDTH, pts = pts }
    if not Board.Add(key, s) then return nil end
    Forget(key)
    if not mine then N.Send(StrokeMsg(area, fl, s)) end
    Changed(key, "stroke")
    return s
end
function N.Mark(key, m, icon, x, y)
    local area, fl, mine = Split(key)
    if not area or not ns.stampDefs[icon] then return nil end
    local p = Wire.Round({ x, y })
    local me = UnitName("player")
    m = m or { who = me, n = Board.NextN() }
    m.icon, m.x, m.y = icon, p[1], p[2]
    Board.AddMark(key, m)
    Forget(key)
    if not mine then N.Send(Wire.Mark(area, fl, m.n, icon, m.x, m.y, m.who ~= me and m.who or nil)) end
    Changed(key, "mark")
    return m
end
function N.Edit(key, s)
    local area, fl, mine = Split(key)
    local me = UnitName("player")
    if not area or not (mine or Rights.CanDraw(me)) then return end
    s.pts = Wire.Round(s.pts)
    Board.Add(key, s)
    Forget(key)
    if mine then
        Changed(key, "stroke")
        return
    end
    N.Send(Wire.Stroke(area, fl, s.n, s.kind, s.color, s.pts, s.w, s.who ~= me and s.who or nil))
    Changed(key, "stroke")
end
function N.Undo(key)
    local me = UnitName("player")
    local area, _, mine = Split(key)
    if not area or not (mine or Rights.CanDraw(me)) then return nil end
    local it = Board.LastAny(key, me)
    if not it then return nil end
    local list = redo[key] or {}
    redo[key] = list
    list[#list + 1] = it
    if #list > REDO_MAX then table.remove(list, 1) end
    N.Erase(key, it)
    return it
end
function N.Redo(key)
    local area, fl, mine = Split(key)
    local list = redo[key]
    if not area or not list or #list == 0 or not (mine or Rights.CanDraw(UnitName("player"))) then return nil end
    local it = table.remove(list)
    if it.pts then
        Board.Add(key, it)
        if not mine then N.Send(StrokeMsg(area, fl, it)) end
        Changed(key, "stroke")
    else
        Board.AddMark(key, it)
        if not mine then N.Send(Wire.Mark(area, fl, it.n, it.icon, it.x, it.y)) end
        Changed(key, "mark")
    end
    return it
end
function N.CanRedo(key)
    local list = key and redo[key]
    return list ~= nil and #list > 0
end
function N.Erase(key, s)
    local area, fl, mine = Split(key)
    if not area or not Board.Erase(key, s.who, s.n) then return end
    if not mine then N.Send(Wire.Erase(area, fl, s.n, s.who)) end
    Changed(key, "erase")
end
function N.Clear(key)
    local area, fl, mine = Split(key)
    if not area then return end
    Board.Clear(key)
    Forget(key)
    if not mine then N.Send(Wire.Clear(area, fl)) end
    Changed(key, "clear")
end
local answered, asked = {}, {}
local QUIET = 5
function N.Answer(key)
    local area, fl, mine = Split(key)
    local me = UnitName("player")
    if not area or mine or not Rights.CanDraw(me) then return end
    local now = GetTime()
    if answered[key] and now - answered[key] < QUIET then return end
    local strokes, marks = Board.OwnOf(key, me)
    local rl = Rights.CanOpen(me)
    if #strokes == 0 and #marks == 0 and not rl then return end
    answered[key] = now
    if rl then N.Send(Wire.Rights(Rights.all)) end
    for i = 1, #strokes do N.Send(StrokeMsg(area, fl, strokes[i])) end
    for i = 1, #marks do
        local mk = marks[i]
        N.Send(Wire.Mark(area, fl, mk.n, mk.icon, mk.x, mk.y))
    end
end
function N.Query(key)
    local area, fl, mine
    if key then area, fl, mine = Split(key) end
    if not area or mine or not Channel() then return end
    local now = GetTime()
    if asked[key] and now - asked[key] < QUIET then return end
    asked[key] = now
    N.Send(Wire.Query(area, fl))
end
function N.Ping(key, x, y)
    local area, fl = Split(key)
    if not area then return end
    N.Send(Wire.Ping(area, fl, x, y), true)
end
function N.Leads()
    return Rights.Group() == "raid" and Rights.RankOf(UnitName("player")) == 2
end
function N.View(key, x, y, half, id)
    if not N.Leads() then return end
    if not key then
        N.Send(Wire.View())
        return
    end
    local area, fl = Split(key)
    if area then N.Send(Wire.View(area, fl, x, y, half, id)) end
end
function N.SetAll(all)
    Rights.all = all
    if ns.db then ns.db.all = all end
    N.Send(Wire.Rights(all))
    Changed("", "rights")
end
function N.Restore()
    if not Rights.CanOpen(UnitName("player")) then return end
    Rights.all = ns.db and ns.db.all or false
    N.Send(Wire.Rights(Rights.all))
    Changed("", "rights")
end
