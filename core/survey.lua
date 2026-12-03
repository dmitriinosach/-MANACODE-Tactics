local _, ns = ...
local abs = math.abs
local floor = math.floor
local sort = table.sort
local sqrt = math.sqrt
local STEP = 0.1
local STEP_MAX = 0.5
local SPEED_MIN = 2
local SPEED_JUMP = 0.05
local NEED = 40
local SPREAD = 0.04
local S = {}
ns.Survey = S
local got = {}
local at
local function Reset()
    got, at = {}, nil
end
local function Settled()
    local list = {}
    for i = 1, #got do list[i] = got[i] end
    sort(list)
    local n = #list
    local mid = list[floor(n / 2) + 1]
    local lo, hi = list[floor(n / 4) + 1], list[floor(n * 3 / 4)]
    if mid > 0 and (hi - lo) / mid <= SPREAD then return mid end
    return nil
end
function S.Step(now)
    local W = ns.Where
    local key = W.Key()
    if not key or W.YardsPerPx() then
        if at then Reset() end
        return
    end
    local x, y = W.Unit("player")
    local speed = GetUnitSpeed("player") or 0
    if not x or IsFalling() or speed < SPEED_MIN or UnitOnTaxi("player") or UnitInVehicle("player") then
        at = nil
        return
    end
    if at and at.key ~= key then Reset() end
    if not at then
        at = { key = key, x = x, y = y, t = now, speed = speed }
        return
    end
    local dt = now - at.t
    if dt < STEP then return end
    local px = sqrt((x - at.x) ^ 2 + (y - at.y) ^ 2)
    local steady = abs(speed - at.speed) <= SPEED_JUMP * speed
    if dt <= STEP_MAX and steady and px > 0 then
        got[#got + 1] = speed * dt / px
        if #got > NEED then table.remove(got, 1) end
        if #got == NEED then
            local ypp = Settled()
            if ypp then
                W.SetMeasured(key, ypp)
                Reset()
                return
            end
        end
    end
    at.x, at.y, at.t, at.speed = x, y, now, speed
end
function S.Progress()
    return #got / NEED
end
S.NEED = NEED
